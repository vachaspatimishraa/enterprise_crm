import { Injectable } from '@nestjs/common';
import { NotificationCategory, UserRole } from '@prisma/client';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser } from '../auth/auth.types';

@Injectable()
export class NotificationsService {
  constructor(private readonly prisma: PrismaService) {}

  async create(params: {
    orgId: string;
    recipientUserId: string;
    title: string;
    body: string;
    category?: NotificationCategory;
    referenceType?: string;
    referenceId?: string;
  }) {
    return this.prisma.notification.create({
      data: {
        orgId: params.orgId,
        recipientUserId: params.recipientUserId,
        title: params.title,
        body: params.body,
        category: params.category ?? NotificationCategory.SYSTEM,
        referenceType: params.referenceType,
        referenceId: params.referenceId,
      },
    });
  }

  async notifyAdminsAndManagers(params: {
    orgId: string;
    excludeUserId?: string;
    title: string;
    body: string;
    category?: NotificationCategory;
    referenceType?: string;
    referenceId?: string;
  }) {
    const recipients = await this.prisma.user.findMany({
      where: {
        orgId: params.orgId,
        isActive: true,
        role: { in: [UserRole.SUPER_ADMIN, UserRole.ADMIN, UserRole.MANAGER] },
        ...(params.excludeUserId ? { id: { not: params.excludeUserId } } : {}),
      },
      select: { id: true },
    });
    if (recipients.length === 0) return;
    await this.prisma.notification.createMany({
      data: recipients.map((r) => ({
        orgId: params.orgId,
        recipientUserId: r.id,
        title: params.title,
        body: params.body,
        category: params.category ?? NotificationCategory.SYSTEM,
        referenceType: params.referenceType,
        referenceId: params.referenceId,
      })),
    });
  }

  async list(user: AuthUser, unreadOnly = false, sinceIso?: string) {
    const sinceDate = sinceIso ? new Date(sinceIso) : undefined;
    return this.prisma.notification.findMany({
      where: {
        orgId: user.orgId,
        recipientUserId: user.sub,
        ...(unreadOnly ? { isRead: false } : {}),
        ...(sinceDate && !isNaN(sinceDate.getTime())
          ? { createdAt: { gt: sinceDate } }
          : {}),
      },
      orderBy: { createdAt: 'desc' },
      take: 60,
    });
  }

  async unreadCount(user: AuthUser) {
    const count = await this.prisma.notification.count({
      where: { orgId: user.orgId, recipientUserId: user.sub, isRead: false },
    });
    return { unreadCount: count };
  }

  async markRead(user: AuthUser, id: string) {
    await this.prisma.notification.updateMany({
      where: { id, orgId: user.orgId, recipientUserId: user.sub },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }

  async markAllRead(user: AuthUser) {
    await this.prisma.notification.updateMany({
      where: { orgId: user.orgId, recipientUserId: user.sub, isRead: false },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }

  async sendMessage(
    sender: AuthUser,
    dto: { recipientUserId: string; title?: string; body: string },
  ) {
    return this.create({
      orgId: sender.orgId,
      recipientUserId: dto.recipientUserId,
      title: dto.title?.trim() || `Message from ${sender.fullName}`,
      body: dto.body.trim(),
      category: NotificationCategory.MESSAGE,
      referenceType: 'MESSAGE',
      referenceId: sender.sub,
    });
  }
}
