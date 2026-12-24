import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { CallDirection, FollowUpEventType, FollowUpStatus } from '@prisma/client';
import * as crypto from 'crypto';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser, isPrivilegedRole } from '../auth/auth.types';

@Injectable()
export class CallingService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly config: ConfigService,
  ) {}

  async getActivitiesForLead(user: AuthUser, leadId: string) {
    return this.prisma.leadCallActivity.findMany({
      where: {
        orgId: user.orgId,
        leadId,
        ...(isPrivilegedRole(user.role) ? {} : { performedByUserId: user.sub }),
      },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getScheduledActivities(user: AuthUser, leadIds: string[]) {
    if (leadIds.length === 0) return [];
    return this.prisma.leadCallActivity.findMany({
      where: {
        orgId: user.orgId,
        leadId: { in: leadIds },
        rescheduleAt: { not: null },
        ...(isPrivilegedRole(user.role) ? {} : { performedByUserId: user.sub }),
      },
      orderBy: { rescheduleAt: 'asc' },
    });
  }

  async recordActivity(
    user: AuthUser,
    dto: {
      leadId: string;
      outcome: string;
      direction?: CallDirection;
      durationSeconds?: number;
      notes?: string;
      recordingUrl?: string;
      providerCallId?: string;
      rescheduleAt?: string;
    },
  ) {
    return this.prisma.leadCallActivity.create({
      data: {
        orgId: user.orgId,
        leadId: dto.leadId,
        performedByUserId: user.sub,
        outcome: dto.outcome,
        direction: dto.direction ?? CallDirection.OUTBOUND,
        durationSeconds: dto.durationSeconds ?? 0,
        notes: dto.notes,
        recordingUrl: dto.recordingUrl,
        providerCallId: dto.providerCallId,
        rescheduleAt: dto.rescheduleAt ? new Date(dto.rescheduleAt) : null,
      },
    });
  }

  async createFollowUp(
    user: AuthUser,
    dto: { leadId: string; sourceCallActivityId: string; scheduledAt: string },
  ) {
    const existing = await this.prisma.leadFollowUp.findUnique({
      where: { sourceCallActivityId: dto.sourceCallActivityId },
    });
    if (existing) {
      throw new ConflictException(
        'A follow-up already exists for this call activity',
      );
    }

    const scheduledAt = new Date(dto.scheduledAt);
    return this.prisma.$transaction(async (tx) => {
      const fu = await tx.leadFollowUp.create({
        data: {
          orgId: user.orgId,
          leadId: dto.leadId,
          sourceCallActivityId: dto.sourceCallActivityId,
          scheduledAt,
          status: FollowUpStatus.PENDING,
        },
      });
      await tx.followUpEvent.create({
        data: {
          orgId: user.orgId,
          followUpId: fu.id,
          type: FollowUpEventType.CREATED,
          performedByUserId: user.sub,
          newScheduledAt: scheduledAt,
        },
      });
      return fu;
    });
  }

  async getFollowUps(user: AuthUser, leadIds: string[]) {
    if (leadIds.length === 0) return [];
    return this.prisma.leadFollowUp.findMany({
      where: { orgId: user.orgId, leadId: { in: leadIds } },
      orderBy: { scheduledAt: 'asc' },
    });
  }

  async getFollowUpById(user: AuthUser, id: string) {
    const fu = await this.prisma.leadFollowUp.findFirst({
      where: { id, orgId: user.orgId },
    });
    if (!fu) throw new NotFoundException('Follow-up not found');
    return fu;
  }

  async completeFollowUp(user: AuthUser, id: string) {
    const fu = await this.getFollowUpById(user, id);
    if (fu.status !== FollowUpStatus.PENDING) {
      throw new BadRequestException('Only pending follow-ups can be completed');
    }
    const now = new Date();
    const [updated] = await this.prisma.$transaction([
      this.prisma.leadFollowUp.update({
        where: { id: fu.id },
        data: { status: FollowUpStatus.COMPLETED, completedAt: now },
      }),
      this.prisma.followUpEvent.create({
        data: {
          orgId: user.orgId,
          followUpId: fu.id,
          type: FollowUpEventType.COMPLETED,
          performedByUserId: user.sub,
        },
      }),
    ]);
    return updated;
  }

  async cancelFollowUp(user: AuthUser, id: string) {
    const fu = await this.getFollowUpById(user, id);
    if (fu.status !== FollowUpStatus.PENDING) {
      throw new BadRequestException('Only pending follow-ups can be cancelled');
    }
    const now = new Date();
    const [updated] = await this.prisma.$transaction([
      this.prisma.leadFollowUp.update({
        where: { id: fu.id },
        data: { status: FollowUpStatus.CANCELLED, cancelledAt: now },
      }),
      this.prisma.followUpEvent.create({
        data: {
          orgId: user.orgId,
          followUpId: fu.id,
          type: FollowUpEventType.CANCELLED,
          performedByUserId: user.sub,
        },
      }),
    ]);
    return updated;
  }

  async rescheduleFollowUp(user: AuthUser, id: string, scheduledAtIso: string) {
    const fu = await this.getFollowUpById(user, id);
    if (fu.status !== FollowUpStatus.PENDING) {
      throw new BadRequestException(
        'Only pending follow-ups can be rescheduled',
      );
    }
    const next = new Date(scheduledAtIso);
    if (next <= new Date()) {
      throw new BadRequestException('Scheduled time must be in the future');
    }
    const [updated] = await this.prisma.$transaction([
      this.prisma.leadFollowUp.update({
        where: { id: fu.id },
        data: { scheduledAt: next },
      }),
      this.prisma.followUpEvent.create({
        data: {
          orgId: user.orgId,
          followUpId: fu.id,
          type: FollowUpEventType.RESCHEDULED,
          performedByUserId: user.sub,
          previousScheduledAt: fu.scheduledAt,
          newScheduledAt: next,
        },
      }),
    ]);
    return updated;
  }

  async getFollowUpEvents(user: AuthUser, followUpId: string) {
    return this.prisma.followUpEvent.findMany({
      where: { orgId: user.orgId, followUpId },
      orderBy: { createdAt: 'asc' },
    });
  }

  verifyWebhookSignature(rawBody: string, signature?: string) {
    const secret = this.config.get<string>('CALLING_WEBHOOK_SECRET');
    if (!secret || !signature) {
      throw new UnauthorizedException('Missing webhook signature or secret');
    }
    const expected = crypto
      .createHmac('sha256', secret)
      .update(rawBody)
      .digest('hex');

    if (
      signature.length !== expected.length ||
      !crypto.timingSafeEqual(Buffer.from(signature), Buffer.from(expected))
    ) {
      throw new UnauthorizedException('Invalid webhook HMAC signature');
    }
  }
}
