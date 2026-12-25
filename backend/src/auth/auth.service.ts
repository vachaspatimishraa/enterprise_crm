import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  Logger,
  NotFoundException,
  OnModuleInit,
  ServiceUnavailableException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { hash as argon2Hash, verify as argon2Verify } from '@node-rs/argon2';
import { UserRole } from '@prisma/client';
import * as bcrypt from 'bcryptjs';
import * as crypto from 'crypto';
import { CacheService } from '../common/cache.service';
import { CircuitBreaker } from '../common/circuit-breaker';
import { JobQueueService } from '../common/job-queue.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser, isAdminRole } from './auth.types';

const ARGON2ID_OPTIONS = {
  memoryCost: 19456, // 19 MiB (OWASP baseline)
  timeCost: 2,
  parallelism: 1,
  outputLen: 32,
};

function isBcryptHash(stored: string): boolean {
  return /^\$2[aby]\$/.test(stored);
}

async function hashPasswordArgon2id(plain: string): Promise<string> {
  return argon2Hash(plain, ARGON2ID_OPTIONS);
}

async function verifyPasswordWithLegacy(
  plain: string,
  storedHash: string,
): Promise<{ valid: boolean; needsUpgrade: boolean }> {
  if (isBcryptHash(storedHash)) {
    const valid = await bcrypt.compare(plain, storedHash);
    return { valid, needsUpgrade: valid };
  }
  const valid = await argon2Verify(storedHash, plain);
  return { valid, needsUpgrade: false };
}

function hashToken(raw: string): string {
  return crypto.createHash('sha256').update(raw).digest('hex');
}

function maskEmail(email: string): string {
  const [local, domain] = email.split('@');
  if (!domain) return '***';
  const visible = local.slice(0, Math.min(2, local.length));
  return `${visible}***@${domain}`;
}

@Injectable()
export class AuthService implements OnModuleInit {
  private readonly logger = new Logger(AuthService.name);
  private readonly brevoBreaker = new CircuitBreaker('brevo-otp', 3, 30_000);

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwtService: JwtService,
    private readonly config: ConfigService,
    private readonly cache: CacheService,
    private readonly jobQueue: JobQueueService,
  ) {}

  private invalidateEmployeeCache(orgId: string) {
    this.cache.delByPrefix(`employees:${orgId}`);
  }

  async onModuleInit() {
    await this.ensureSeedAdmin();
  }

  /// Auto-provisions the default Organization and first Super Admin on startup
  /// when SEED_ADMIN_EMAIL and SEED_ADMIN_PASSWORD are set in Render env vars.
  /// Never overwrites an existing admin's password on restarts.
  private async ensureSeedAdmin() {
    const adminEmail = this.config
      .get<string>('SEED_ADMIN_EMAIL')
      ?.trim()
      .toLowerCase();
    const adminPassword = this.config.get<string>('SEED_ADMIN_PASSWORD')?.trim();
    if (!adminEmail || !adminPassword) return;

    if (adminPassword.length < 8) {
      this.logger.warn(
        'SEED_ADMIN_PASSWORD is shorter than 8 characters — skipping auto-seed.',
      );
      return;
    }

    try {
      const orgSlug = (
        this.config.get<string>('DEFAULT_ORG_SLUG') || 'tve'
      )
        .trim()
        .toLowerCase();
      const orgName =
        this.config.get<string>('DEFAULT_ORG_NAME')?.trim() || 'TVE Enterprise';

      const org = await this.prisma.organization.upsert({
        where: { slug: orgSlug },
        update: { name: orgName, isActive: true },
        create: { slug: orgSlug, name: orgName, isActive: true },
      });

      const existing = await this.prisma.user.findUnique({
        where: { orgId_email: { orgId: org.id, email: adminEmail } },
      });
      if (existing) {
        return; // Already seeded — never reset password on restart
      }

      const adminUserId = (
        this.config.get<string>('SEED_ADMIN_USER_ID') || adminEmail
      )
        .trim()
        .toLowerCase();
      const adminName =
        this.config.get<string>('SEED_ADMIN_NAME')?.trim() || 'Super Admin';
      const passwordHash = await hashPasswordArgon2id(adminPassword);

      await this.prisma.user.create({
        data: {
          orgId: org.id,
          userId: adminUserId,
          email: adminEmail,
          fullName: adminName,
          department: 'Administration',
          role: UserRole.SUPER_ADMIN,
          modules: [
            'leadManagement',
            'calling',
            'inventory',
            'dispatch',
            'purchase',
            'hrPayroll',
            'approvalsNotifications',
            'vendorManagement',
          ],
          permissions: [],
          passwordHash,
          mustChangePassword: false,
          isActive: true,
        },
      });
      this.logger.log(
        `Auto-seeded Super Admin "${adminEmail}" (userId: "${adminUserId}") in org "${org.slug}".`,
      );
    } catch (err) {
      this.logger.warn(
        `Auto-seed skipped (database may not be reachable or migrated yet): ${(err as Error).message}`,
      );
    }
  }

  private toAuthUser(user: {
    id: string;
    orgId: string;
    userId: string;
    email: string;
    fullName: string;
    role: UserRole;
    department: string;
    modules: string[];
    permissions: string[];
  }): AuthUser {
    return {
      sub: user.id,
      orgId: user.orgId,
      userId: user.userId,
      email: user.email,
      fullName: user.fullName,
      role: user.role,
      department: user.department,
      modules: user.modules,
      permissions: user.permissions,
    };
  }

  private async issueSession(user: {
    id: string;
    orgId: string;
    userId: string;
    email: string;
    fullName: string;
    role: UserRole;
    department: string;
    modules: string[];
    permissions: string[];
    mustChangePassword: boolean;
  }) {
    const payload = this.toAuthUser(user);
    const accessToken = await this.jwtService.signAsync(payload);

    const refreshToken = crypto.randomBytes(48).toString('base64url');
    const expiresAt = new Date(Date.now() + 7 * 24 * 60 * 60 * 1000);
    await this.prisma.refreshToken.create({
      data: {
        orgId: user.orgId,
        userId: user.id,
        tokenHash: hashToken(refreshToken),
        expiresAt,
      },
    });

    return {
      accessToken,
      refreshToken,
      mustChangePassword: user.mustChangePassword,
      user: payload,
    };
  }

  async login(identifier: string, password: string, orgSlug?: string) {
    const slug = (
      orgSlug ||
      this.config.get<string>('DEFAULT_ORG_SLUG') ||
      'tve'
    )
      .trim()
      .toLowerCase();
    const org = await this.prisma.organization.findUnique({
      where: { slug },
    });
    if (!org || !org.isActive) {
      throw new UnauthorizedException('Invalid credentials');
    }

    const normalized = identifier.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: {
        orgId: org.id,
        OR: [{ email: normalized }, { userId: normalized }],
      },
    });
    if (!user || !user.isActive) {
      throw new UnauthorizedException('Invalid credentials');
    }

    const { valid, needsUpgrade } = await verifyPasswordWithLegacy(
      password,
      user.passwordHash,
    );
    if (!valid) {
      throw new UnauthorizedException('Invalid credentials');
    }

    // Transparently upgrade legacy bcrypt hashes to Argon2id on login (#14)
    if (needsUpgrade) {
      const upgradedHash = await hashPasswordArgon2id(password);
      this.jobQueue.enqueue('upgrade-password-argon2id', async () => {
        await this.prisma.user.update({
          where: { id: user.id },
          data: { passwordHash: upgradedHash },
        });
      });
    }

    // Non-blocking audit log write (#21)
    this.jobQueue.enqueue('audit-login', async () => {
      await this.prisma.auditLog.create({
        data: {
          orgId: user.orgId,
          actorId: user.id,
          entityType: 'USER',
          entityId: user.id,
          action: 'LOGIN',
        },
      });
    });

    return this.issueSession(user);
  }

  async refresh(refreshToken: string) {
    if (!refreshToken) {
      throw new UnauthorizedException('Missing refresh token');
    }
    const tokenHash = hashToken(refreshToken);
    const existing = await this.prisma.refreshToken.findUnique({
      where: { tokenHash },
      include: { user: true },
    });

    if (
      !existing ||
      existing.revokedAt ||
      existing.expiresAt < new Date() ||
      !existing.user.isActive
    ) {
      throw new UnauthorizedException('Refresh token is invalid or expired');
    }

    await this.prisma.refreshToken.update({
      where: { id: existing.id },
      data: { revokedAt: new Date() },
    });

    return this.issueSession(existing.user);
  }

  async logout(refreshToken?: string) {
    if (!refreshToken) return { ok: true };
    await this.prisma.refreshToken.updateMany({
      where: { tokenHash: hashToken(refreshToken), revokedAt: null },
      data: { revokedAt: new Date() },
    });
    return { ok: true };
  }

  async changePassword(
    user: AuthUser,
    currentPassword: string,
    newPassword: string,
  ) {
    const dbUser = await this.prisma.user.findFirst({
      where: { id: user.sub, orgId: user.orgId },
    });
    if (!dbUser) throw new NotFoundException('User not found');

    const { valid: ok } = await verifyPasswordWithLegacy(
      currentPassword,
      dbUser.passwordHash,
    );
    if (!ok) throw new BadRequestException('Current password is incorrect');

    const passwordHash = await hashPasswordArgon2id(newPassword);
    await this.prisma.user.update({
      where: { id: dbUser.id },
      data: { passwordHash, mustChangePassword: false },
    });
    await this.prisma.refreshToken.updateMany({
      where: { userId: dbUser.id, revokedAt: null },
      data: { revokedAt: new Date() },
    });
    await this.prisma.auditLog.create({
      data: {
        orgId: dbUser.orgId,
        actorId: dbUser.id,
        entityType: 'USER',
        entityId: dbUser.id,
        action: 'CHANGE_PASSWORD',
      },
    });
    return { ok: true };
  }

  private async sendBrevoOtpEmail(toEmail: string, fullName: string, otp: string) {
    const apiKey = this.config.get<string>('BREVO_API_KEY')?.trim();
    const senderEmail = this.config.get<string>('BREVO_SENDER_EMAIL')?.trim();
    const senderName =
      this.config.get<string>('BREVO_SENDER_NAME')?.trim() ||
      'TVE Enterprise CRM';

    if (!apiKey || !senderEmail || apiKey.startsWith('CHANGE_ME')) {
      this.logger.error(
        `Brevo not configured (missing BREVO_API_KEY or BREVO_SENDER_EMAIL) for ${maskEmail(toEmail)}.`,
      );
      throw new BadRequestException(
        'Email OTP service is not configured on the server. Set BREVO_API_KEY and BREVO_SENDER_EMAIL in Render.',
      );
    }

    let res: Response;
    try {
      res = await this.brevoBreaker.execute(() =>
        fetch('https://api.brevo.com/v3/smtp/email', {
          method: 'POST',
          signal: AbortSignal.timeout(8000),
          headers: {
            'api-key': apiKey,
            'Content-Type': 'application/json',
            Accept: 'application/json',
          },
          body: JSON.stringify({
            sender: { email: senderEmail, name: senderName },
            to: [{ email: toEmail, name: fullName }],
            subject: 'Your TVE CRM Password Reset OTP',
            htmlContent: `
          <div style="font-family:Arial,sans-serif;max-width:480px;margin:0 auto;padding:24px;border:1px solid #e4e4e7;border-radius:12px;">
            <h2 style="color:#15803D;margin-top:0;">TVE Enterprise CRM</h2>
            <p>Hi ${fullName},</p>
            <p>Use this one-time verification code to reset your password:</p>
            <div style="font-size:28px;font-weight:800;letter-spacing:6px;background:#f0fdf4;color:#15803D;padding:14px;text-align:center;border-radius:8px;margin:16px 0;">
              ${otp}
            </div>
            <p style="color:#52525b;font-size:13px;">This code expires in 10 minutes. If you did not request this, you can safely ignore this email.</p>
          </div>
        `,
          }),
        }),
      );
    } catch (err) {
      const msg = (err as Error).message || 'Email provider unavailable';
      this.logger.error(`Brevo OTP transport error: ${msg}`);
      if (msg.includes('Circuit breaker')) {
        throw new ServiceUnavailableException(
          'Email OTP service is temporarily paused after repeated failures. Please retry shortly.',
        );
      }
      throw new ServiceUnavailableException(
        'Email OTP service timed out or is unreachable. Please retry.',
      );
    }

    if (!res.ok) {
      const raw = await res.text();
      this.logger.error(`Brevo OTP email failed (${res.status}): ${raw}`);
      let detail = '';
      try {
        const parsed = JSON.parse(raw) as { message?: string; code?: string };
        detail = [parsed.code, parsed.message].filter(Boolean).join(': ');
      } catch {
        detail = raw.slice(0, 140);
      }
      throw new BadRequestException(
        detail
          ? `Brevo (${res.status}): ${detail}`
          : `Brevo rejected email request (${res.status}).`,
      );
    }
  }

  async sendPasswordResetOtp(identifier: string, orgSlug?: string) {
    const slug = (
      orgSlug ||
      this.config.get<string>('DEFAULT_ORG_SLUG') ||
      'tve'
    )
      .trim()
      .toLowerCase();
    const org = await this.prisma.organization.findUnique({ where: { slug } });
    if (!org || !org.isActive) {
      throw new NotFoundException('Account not found');
    }

    const normalized = identifier.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: {
        orgId: org.id,
        isActive: true,
        OR: [{ email: normalized }, { userId: normalized }],
      },
    });
    if (!user) throw new NotFoundException('Account not found or disabled');

    const otp = crypto.randomInt(100000, 999999).toString();
    const otpHash = await bcrypt.hash(otp, 10);
    const expiresAt = new Date(Date.now() + 10 * 60 * 1000);

    await this.prisma.user.update({
      where: { id: user.id },
      data: {
        passwordResetOtpHash: otpHash,
        passwordResetOtpExpiresAt: expiresAt,
        passwordResetAttempts: 0,
      },
    });

    await this.sendBrevoOtpEmail(user.email, user.fullName, otp);

    return {
      identifier: user.userId,
      maskedEmail: maskEmail(user.email),
      expiresAt: expiresAt.toISOString(),
      cooldownSeconds: 60,
    };
  }

  async verifyPasswordResetOtp(
    identifier: string,
    otpCode: string,
    orgSlug?: string,
  ) {
    const slug = (
      orgSlug ||
      this.config.get<string>('DEFAULT_ORG_SLUG') ||
      'tve'
    )
      .trim()
      .toLowerCase();
    const org = await this.prisma.organization.findUnique({ where: { slug } });
    if (!org) throw new BadRequestException('Invalid or expired OTP');

    const normalized = identifier.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: {
        orgId: org.id,
        isActive: true,
        OR: [{ email: normalized }, { userId: normalized }],
      },
    });

    if (
      !user ||
      !user.passwordResetOtpHash ||
      !user.passwordResetOtpExpiresAt ||
      user.passwordResetOtpExpiresAt < new Date() ||
      user.passwordResetAttempts >= 5
    ) {
      throw new BadRequestException('Invalid or expired OTP');
    }

    const match = await bcrypt.compare(otpCode.trim(), user.passwordResetOtpHash);
    if (!match) {
      await this.prisma.user.update({
        where: { id: user.id },
        data: { passwordResetAttempts: { increment: 1 } },
      });
      throw new BadRequestException('Invalid OTP code');
    }

    return { valid: true };
  }

  async completePasswordResetWithOtp(
    identifier: string,
    otpCode: string,
    newPassword: string,
    orgSlug?: string,
  ) {
    await this.verifyPasswordResetOtp(identifier, otpCode, orgSlug);

    const slug = (
      orgSlug ||
      this.config.get<string>('DEFAULT_ORG_SLUG') ||
      'tve'
    )
      .trim()
      .toLowerCase();
    const org = await this.prisma.organization.findUnique({ where: { slug } });
    const normalized = identifier.trim().toLowerCase();
    const user = await this.prisma.user.findFirst({
      where: {
        orgId: org!.id,
        OR: [{ email: normalized }, { userId: normalized }],
      },
    });

    const passwordHash = await hashPasswordArgon2id(newPassword);
    await this.prisma.$transaction([
      this.prisma.user.update({
        where: { id: user!.id },
        data: {
          passwordHash,
          mustChangePassword: false,
          passwordResetOtpHash: null,
          passwordResetOtpExpiresAt: null,
          passwordResetAttempts: 0,
        },
      }),
      this.prisma.refreshToken.updateMany({
        where: { userId: user!.id, revokedAt: null },
        data: { revokedAt: new Date() },
      }),
      this.prisma.auditLog.create({
        data: {
          orgId: user!.orgId,
          actorId: user!.id,
          entityType: 'USER',
          entityId: user!.id,
          action: 'PASSWORD_RESET_OTP',
        },
      }),
    ]);

    return { ok: true };
  }

  async listEmployees(orgId: string, search?: string) {
    const q = search?.trim();
    const loader = () =>
      this.prisma.user.findMany({
        where: {
          orgId,
          isActive: true,
          ...(q
            ? {
                OR: [
                  { fullName: { contains: q, mode: 'insensitive' } },
                  { email: { contains: q, mode: 'insensitive' } },
                  { userId: { contains: q, mode: 'insensitive' } },
                  { phone: { contains: q, mode: 'insensitive' } },
                  { department: { contains: q, mode: 'insensitive' } },
                ],
              }
            : {}),
        },
        select: {
          id: true,
          userId: true,
          fullName: true,
          email: true,
          phone: true,
          department: true,
          role: true,
          isActive: true,
        },
        orderBy: { fullName: 'asc' },
        take: 200,
      });

    if (q) return loader();
    return this.cache.getOrSet(`employees:${orgId}:all`, 30, loader);
  }

  // --- Admin User & Access CRUD (Single Source of Truth) ---

  private assertAdmin(actor: AuthUser) {
    if (!isAdminRole(actor.role)) {
      throw new ForbiddenException('Admin access required');
    }
  }

  private userSelect() {
    return {
      id: true,
      userId: true,
      email: true,
      fullName: true,
      phone: true,
      department: true,
      role: true,
      modules: true,
      permissions: true,
      isActive: true,
      mustChangePassword: true,
      createdAt: true,
      updatedAt: true,
    };
  }

  async listUsers(actor: AuthUser) {
    this.assertAdmin(actor);
    return this.prisma.user.findMany({
      where: { orgId: actor.orgId },
      select: this.userSelect(),
      orderBy: { createdAt: 'desc' },
    });
  }

  async getUserById(actor: AuthUser, id: string) {
    this.assertAdmin(actor);
    const user = await this.prisma.user.findFirst({
      where: { id, orgId: actor.orgId },
      select: this.userSelect(),
    });
    if (!user) throw new NotFoundException('User not found');
    return user;
  }

  async createUser(
    actor: AuthUser,
    dto: {
      userId?: string;
      email: string;
      fullName: string;
      phone?: string;
      department?: string;
      role?: UserRole;
      modules?: string[];
      permissions?: string[];
      temporaryPassword: string;
    },
  ) {
    this.assertAdmin(actor);
    const email = dto.email.trim().toLowerCase();
    const userId = (dto.userId || email).trim().toLowerCase();

    const exists = await this.prisma.user.findFirst({
      where: { orgId: actor.orgId, OR: [{ email }, { userId }] },
    });
    if (exists) {
      throw new ConflictException('A user with this email or userId already exists');
    }

    const passwordHash = await hashPasswordArgon2id(dto.temporaryPassword);
    const created = await this.prisma.user.create({
      data: {
        orgId: actor.orgId,
        userId,
        email,
        fullName: dto.fullName.trim(),
        phone: dto.phone?.trim(),
        department: dto.department?.trim() || 'General',
        role: dto.role ?? UserRole.EMPLOYEE,
        modules: dto.modules ?? [],
        permissions: dto.permissions ?? [],
        passwordHash,
        mustChangePassword: true,
        isActive: true,
      },
      select: this.userSelect(),
    });
    this.invalidateEmployeeCache(actor.orgId);

    await this.prisma.auditLog.create({
      data: {
        orgId: actor.orgId,
        actorId: actor.sub,
        entityType: 'USER',
        entityId: created.id,
        action: 'CREATE_USER',
        metadata: { userId: created.userId, role: created.role },
      },
    });

    return created;
  }

  async updateUser(
    actor: AuthUser,
    id: string,
    dto: {
      fullName?: string;
      phone?: string;
      department?: string;
      role?: UserRole;
      modules?: string[];
      permissions?: string[];
    },
  ) {
    this.assertAdmin(actor);
    await this.getUserById(actor, id);
    const updated = await this.prisma.user.update({
      where: { id },
      data: {
        ...(dto.fullName !== undefined ? { fullName: dto.fullName.trim() } : {}),
        ...(dto.phone !== undefined ? { phone: dto.phone.trim() } : {}),
        ...(dto.department !== undefined
          ? { department: dto.department.trim() }
          : {}),
        ...(dto.role !== undefined ? { role: dto.role } : {}),
        ...(dto.modules !== undefined ? { modules: dto.modules } : {}),
        ...(dto.permissions !== undefined
          ? { permissions: dto.permissions }
          : {}),
      },
      select: this.userSelect(),
    });
    this.invalidateEmployeeCache(actor.orgId);

    await this.prisma.auditLog.create({
      data: {
        orgId: actor.orgId,
        actorId: actor.sub,
        entityType: 'USER',
        entityId: id,
        action: 'UPDATE_USER',
      },
    });

    return updated;
  }

  async setUserStatus(actor: AuthUser, id: string, isActive: boolean) {
    this.assertAdmin(actor);
    await this.getUserById(actor, id);
    const updated = await this.prisma.user.update({
      where: { id },
      data: { isActive },
      select: this.userSelect(),
    });
    this.invalidateEmployeeCache(actor.orgId);

    if (!isActive) {
      await this.prisma.refreshToken.updateMany({
        where: { userId: id, revokedAt: null },
        data: { revokedAt: new Date() },
      });
    }

    await this.prisma.auditLog.create({
      data: {
        orgId: actor.orgId,
        actorId: actor.sub,
        entityType: 'USER',
        entityId: id,
        action: isActive ? 'ENABLE_USER' : 'DISABLE_USER',
      },
    });

    return updated;
  }

  async adminResetPassword(actor: AuthUser, id: string, newPassword: string) {
    this.assertAdmin(actor);
    await this.getUserById(actor, id);
    const passwordHash = await hashPasswordArgon2id(newPassword);

    await this.prisma.$transaction([
      this.prisma.user.update({
        where: { id },
        data: { passwordHash, mustChangePassword: true },
      }),
      this.prisma.refreshToken.updateMany({
        where: { userId: id, revokedAt: null },
        data: { revokedAt: new Date() },
      }),
      this.prisma.auditLog.create({
        data: {
          orgId: actor.orgId,
          actorId: actor.sub,
          entityType: 'USER',
          entityId: id,
          action: 'ADMIN_RESET_PASSWORD',
        },
      }),
    ]);

    return { ok: true };
  }

  async deleteUser(actor: AuthUser, id: string) {
    this.assertAdmin(actor);
    if (actor.sub === id) {
      throw new ForbiddenException('You cannot delete your own account.');
    }
    const target = await this.prisma.user.findFirst({
      where: { id, orgId: actor.orgId },
    });
    if (!target) throw new NotFoundException('User not found');
    if (target.role === UserRole.SUPER_ADMIN) {
      throw new ForbiddenException('Super Admin accounts cannot be deleted.');
    }

    // Check if the user has historical records with required FK constraints
    const [createdLeads, createdTasks, leadComments, taskComments, callActs, fuEvents] =
      await Promise.all([
        this.prisma.lead.count({ where: { createdById: id } }),
        this.prisma.task.count({ where: { createdById: id } }),
        this.prisma.leadComment.count({ where: { authorId: id } }),
        this.prisma.taskComment.count({ where: { authorId: id } }),
        this.prisma.leadCallActivity.count({ where: { performedByUserId: id } }),
        this.prisma.followUpEvent.count({ where: { performedByUserId: id } }),
      ]);

    const hasHistory =
      createdLeads + createdTasks + leadComments + taskComments + callActs + fuEvents > 0;

    if (hasHistory) {
      // Soft-remove so historical CRM/Audit records stay intact
      await this.prisma.$transaction([
        this.prisma.lead.updateMany({
          where: { orgId: actor.orgId, assignedToId: id },
          data: { assignedToId: null },
        }),
        this.prisma.refreshToken.updateMany({
          where: { userId: id, revokedAt: null },
          data: { revokedAt: new Date() },
        }),
        this.prisma.user.update({
          where: { id },
          data: {
            isActive: false,
            userId: `deleted_${Date.now()}_${target.userId}`.slice(0, 60),
            email: `deleted_${Date.now()}_${target.email}`,
            modules: [],
            permissions: [],
          },
        }),
        this.prisma.auditLog.create({
          data: {
            orgId: actor.orgId,
            actorId: actor.sub,
            entityType: 'USER',
            entityId: id,
            action: 'ARCHIVE_DELETE_USER',
            metadata: { originalUserId: target.userId, originalEmail: target.email },
          },
        }),
      ]);
      this.invalidateEmployeeCache(actor.orgId);
      return { deleted: true, mode: 'archived' };
    }

    await this.prisma.$transaction([
      this.prisma.lead.updateMany({
        where: { orgId: actor.orgId, assignedToId: id },
        data: { assignedToId: null },
      }),
      this.prisma.task.deleteMany({
        where: { orgId: actor.orgId, assignedToId: id },
      }),
      this.prisma.auditLog.create({
        data: {
          orgId: actor.orgId,
          actorId: actor.sub,
          entityType: 'USER',
          entityId: id,
          action: 'DELETE_USER',
          metadata: { originalUserId: target.userId, originalEmail: target.email },
        },
      }),
      this.prisma.user.delete({ where: { id } }),
    ]);
    this.invalidateEmployeeCache(actor.orgId);

    return { deleted: true, mode: 'hard' };
  }
}
