import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { NotificationCategory } from '@prisma/client';
import { CacheService } from '../common/cache.service';
import { JobQueueService } from '../common/job-queue.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser, isPrivilegedRole } from '../auth/auth.types';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class LeadsService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
    private readonly cache: CacheService,
    private readonly jobQueue: JobQueueService,
  ) {}

  private invalidateSummaryCache(orgId: string) {
    this.cache.delByPrefix(`leads:summary:${orgId}`);
  }

  private serialize(lead: any) {
    return {
      id: lead.id,
      code: lead.code,
      name: lead.name,
      businessName: lead.businessName,
      phone: lead.phone,
      email: lead.email,
      city: lead.city,
      state: lead.state,
      source: lead.source,
      status: lead.status,
      metadata: lead.metadata ?? null,
      assignedUserId: lead.assignedToId,
      assignedUserName: lead.assignedTo?.fullName ?? null,
      createdAt: lead.createdAt,
      updatedAt: lead.updatedAt,
    };
  }

  async list(
    user: AuthUser,
    params: {
      status?: string;
      source?: string;
      assignedUserId?: string;
      unassignedOnly?: boolean;
      search?: string;
      page?: number;
      limit?: number;
    },
  ) {
    const page = Math.max(1, Number(params.page) || 1);
    const limit = Math.min(100, Math.max(1, Number(params.limit) || 25));
    const q = params.search?.trim();

    const where: any = {
      orgId: user.orgId,
      ...(isPrivilegedRole(user.role)
        ? params.unassignedOnly
          ? { assignedToId: null }
          : params.assignedUserId
            ? { assignedToId: params.assignedUserId }
            : {}
        : { assignedToId: user.sub }),
      ...(params.status ? { status: params.status } : {}),
      ...(params.source ? { source: params.source } : {}),
      ...(q
        ? {
            OR: [
              { name: { contains: q, mode: 'insensitive' } },
              { businessName: { contains: q, mode: 'insensitive' } },
              { phone: { contains: q, mode: 'insensitive' } },
              { email: { contains: q, mode: 'insensitive' } },
              { city: { contains: q, mode: 'insensitive' } },
              { state: { contains: q, mode: 'insensitive' } },
              { code: { contains: q, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const [rows, total] = await this.prisma.$transaction([
      this.prisma.lead.findMany({
        where,
        include: {
          assignedTo: { select: { id: true, fullName: true, department: true } },
        },
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * limit,
        take: limit,
      }),
      this.prisma.lead.count({ where }),
    ]);

    return {
      items: rows.map((r) => this.serialize(r)),
      total,
      page,
      limit,
    };
  }

  async summary(user: AuthUser) {
    const privileged = isPrivilegedRole(user.role);
    const cacheKey = privileged
      ? `leads:summary:${user.orgId}:all`
      : `leads:summary:${user.orgId}:user:${user.sub}`;

    return this.cache.getOrSet(cacheKey, 15, async () => {
      const scope = privileged
        ? { orgId: user.orgId }
        : { orgId: user.orgId, assignedToId: user.sub };

      const [totalLeads, assignedLeads, unassignedLeads, byStatus] =
        await this.prisma.$transaction([
          this.prisma.lead.count({ where: scope }),
          this.prisma.lead.count({
            where: { ...scope, assignedToId: { not: null } },
          }),
          this.prisma.lead.count({ where: { ...scope, assignedToId: null } }),
          this.prisma.lead.groupBy({
            by: ['status'],
            where: scope,
            _count: { _all: true },
          } as any),
        ]);

      const statusCounts: Record<string, number> = {};
      for (const row of byStatus as any[]) {
        const key = row.status ?? 'Unstaged';
        statusCounts[key] = row._count._all;
      }

      return {
        totalLeads,
        assignedLeads,
        unassignedLeads,
        statusCounts,
      };
    });
  }

  async assignees(user: AuthUser) {
    return this.prisma.user.findMany({
      where: { orgId: user.orgId, isActive: true },
      select: {
        id: true,
        fullName: true,
        email: true,
        department: true,
        role: true,
      },
      orderBy: { fullName: 'asc' },
    });
  }

  async findOne(user: AuthUser, id: string) {
    const lead = await this.prisma.lead.findFirst({
      where: { id, orgId: user.orgId },
      include: {
        assignedTo: { select: { id: true, fullName: true, department: true } },
        comments: {
          include: { author: { select: { id: true, fullName: true } } },
          orderBy: { createdAt: 'desc' },
        },
        callActivities: {
          orderBy: { createdAt: 'desc' },
          take: 25,
        },
      },
    });
    if (!lead) throw new NotFoundException('Lead not found');
    if (!isPrivilegedRole(user.role) && lead.assignedToId !== user.sub) {
      throw new ForbiddenException('You do not have access to this lead');
    }
    return {
      ...this.serialize(lead),
      comments: lead.comments,
      callActivities: lead.callActivities,
    };
  }

  async create(
    user: AuthUser,
    dto: {
      name?: string;
      businessName?: string;
      phone?: string;
      email?: string;
      city?: string;
      state?: string;
      source?: string;
      status?: string;
      metadata?: Record<string, any>;
      assignedToId?: string;
    },
  ) {
    const code = `LD-${Date.now().toString().slice(-6)}-${Math.floor(10 + Math.random() * 89)}`;
    const lead = await this.prisma.lead.create({
      data: {
        orgId: user.orgId,
        code,
        name: dto.name,
        businessName: dto.businessName,
        phone: dto.phone,
        email: dto.email,
        city: dto.city,
        state: dto.state,
        source: dto.source ?? 'manual',
        status: dto.status ?? 'New',
        metadata: dto.metadata,
        assignedToId: isPrivilegedRole(user.role)
          ? dto.assignedToId ?? null
          : user.sub,
        createdById: user.sub,
      },
      include: { assignedTo: { select: { id: true, fullName: true } } },
    });

    await this.prisma.auditLog.create({
      data: {
        orgId: user.orgId,
        actorId: user.sub,
        entityType: 'LEAD',
        entityId: lead.id,
        action: 'CREATE',
        metadata: { code: lead.code, assignedToId: lead.assignedToId },
      },
    });
    this.invalidateSummaryCache(user.orgId);

    return this.serialize(lead);
  }

  async update(
    user: AuthUser,
    id: string,
    dto: {
      name?: string;
      businessName?: string;
      phone?: string;
      email?: string;
      city?: string;
      state?: string;
      source?: string;
      status?: string;
      metadata?: Record<string, any>;
    },
  ) {
    await this.findOne(user, id);
    const updated = await this.prisma.lead.update({
      where: { id },
      data: {
        ...(dto.name !== undefined ? { name: dto.name } : {}),
        ...(dto.businessName !== undefined
          ? { businessName: dto.businessName }
          : {}),
        ...(dto.phone !== undefined ? { phone: dto.phone } : {}),
        ...(dto.email !== undefined ? { email: dto.email } : {}),
        ...(dto.city !== undefined ? { city: dto.city } : {}),
        ...(dto.state !== undefined ? { state: dto.state } : {}),
        ...(dto.source !== undefined ? { source: dto.source } : {}),
        ...(dto.status !== undefined ? { status: dto.status } : {}),
        ...(dto.metadata !== undefined ? { metadata: dto.metadata } : {}),
      },
      include: { assignedTo: { select: { id: true, fullName: true } } },
    });
    this.invalidateSummaryCache(user.orgId);
    return this.serialize(updated);
  }

  async assign(user: AuthUser, id: string, assigneeId: string) {
    if (!isPrivilegedRole(user.role)) {
      throw new ForbiddenException('Only managers or admins can assign leads');
    }
    const lead = await this.findOne(user, id);
    const updated = await this.prisma.lead.update({
      where: { id },
      data: { assignedToId: assigneeId },
      include: { assignedTo: { select: { id: true, fullName: true } } },
    });
    this.invalidateSummaryCache(user.orgId);
    await this.prisma.auditLog.create({
      data: {
        orgId: user.orgId,
        actorId: user.sub,
        entityType: 'LEAD',
        entityId: id,
        action: 'ASSIGN',
        metadata: { from: lead.assignedUserId, to: assigneeId },
      },
    });
    if (assigneeId !== user.sub) {
      this.jobQueue.enqueue('notify-lead-assign', async () => {
        await this.notifications.create({
          orgId: user.orgId,
          recipientUserId: assigneeId,
          title: `New Lead Assigned: ${updated.code}`,
          body: `${user.fullName} assigned lead "${updated.name || updated.businessName || updated.code}" to you.`,
          category: NotificationCategory.LEAD,
          referenceType: 'LEAD',
          referenceId: id,
        });
      });
    }
    return this.serialize(updated);
  }

  async assignBulk(user: AuthUser, leadIds: string[], assigneeId: string) {
    if (!isPrivilegedRole(user.role)) {
      throw new ForbiddenException('Only managers or admins can assign leads');
    }
    const result = await this.prisma.lead.updateMany({
      where: { orgId: user.orgId, id: { in: leadIds } },
      data: { assignedToId: assigneeId },
    });
    this.invalidateSummaryCache(user.orgId);
    await this.prisma.auditLog.create({
      data: {
        orgId: user.orgId,
        actorId: user.sub,
        entityType: 'LEAD',
        entityId: 'BULK',
        action: 'BULK_ASSIGN',
        metadata: { count: result.count, assigneeId },
      },
    });
    return { updatedCount: result.count };
  }

  async addComment(user: AuthUser, id: string, message: string) {
    await this.findOne(user, id);
    return this.prisma.leadComment.create({
      data: {
        orgId: user.orgId,
        leadId: id,
        authorId: user.sub,
        message,
      },
      include: { author: { select: { id: true, fullName: true } } },
    });
  }

  async remove(user: AuthUser, id: string) {
    if (!isPrivilegedRole(user.role)) {
      throw new ForbiddenException('Only managers or admins can delete leads');
    }
    const lead = await this.findOne(user, id);
    await this.prisma.$transaction([
      this.prisma.auditLog.create({
        data: {
          orgId: user.orgId,
          actorId: user.sub,
          entityType: 'LEAD',
          entityId: id,
          action: 'DELETE_LEAD',
          metadata: { code: lead.code, name: lead.name },
        },
      }),
      this.prisma.lead.delete({ where: { id } }),
    ]);
    this.invalidateSummaryCache(user.orgId);
    return { deleted: true, id };
  }
}
