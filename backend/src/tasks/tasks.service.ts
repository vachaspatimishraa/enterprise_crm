import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { TaskPriority, TaskStatus, NotificationCategory } from '@prisma/client';
import { JobQueueService } from '../common/job-queue.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser, isPrivilegedRole } from '../auth/auth.types';
import { NotificationsService } from '../notifications/notifications.service';

@Injectable()
export class TasksService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
    private readonly jobQueue: JobQueueService,
  ) {}

  async list(
    user: AuthUser,
    params: {
      status?: TaskStatus;
      search?: string;
      linkedModule?: string;
      page?: number;
      limit?: number;
    },
  ) {
    const q = params.search?.trim();
    const where: any = {
      orgId: user.orgId,
      ...(isPrivilegedRole(user.role) ? {} : { assignedToId: user.sub }),
      ...(params.status ? { status: params.status } : {}),
      ...(params.linkedModule ? { linkedModule: params.linkedModule } : {}),
      ...(q
        ? {
            OR: [
              { code: { contains: q, mode: 'insensitive' } },
              { title: { contains: q, mode: 'insensitive' } },
              { category: { contains: q, mode: 'insensitive' } },
            ],
          }
        : {}),
    };

    const include = {
      assignedTo: {
        select: { id: true, fullName: true, department: true, email: true },
      },
      createdBy: { select: { id: true, fullName: true } },
      _count: { select: { comments: true } },
    };

    // Optional pagination (#5) — preserves backward-compatible array response when omitted
    if (params.page !== undefined || params.limit !== undefined) {
      const page = Math.max(1, Number(params.page) || 1);
      const limit = Math.min(100, Math.max(1, Number(params.limit) || 25));
      const [items, total] = await this.prisma.$transaction([
        this.prisma.task.findMany({
          where,
          include,
          orderBy: { dueDate: 'asc' },
          skip: (page - 1) * limit,
          take: limit,
        }),
        this.prisma.task.count({ where }),
      ]);
      return { items, total, page, limit };
    }

    return this.prisma.task.findMany({
      where,
      include,
      orderBy: { dueDate: 'asc' },
      take: 200,
    });
  }

  async findOne(user: AuthUser, id: string) {
    const task = await this.prisma.task.findFirst({
      where: { id, orgId: user.orgId },
      include: {
        assignedTo: {
          select: { id: true, fullName: true, department: true, email: true },
        },
        createdBy: { select: { id: true, fullName: true } },
        comments: {
          include: { author: { select: { id: true, fullName: true } } },
          orderBy: { createdAt: 'asc' },
        },
      },
    });
    if (!task) throw new NotFoundException('Task not found');
    if (!isPrivilegedRole(user.role) && task.assignedToId !== user.sub) {
      throw new ForbiddenException('You do not have access to this task');
    }
    return task;
  }

  async create(
    user: AuthUser,
    dto: {
      title: string;
      description?: string;
      category?: string;
      linkedModule?: string;
      linkedEntityRef?: string;
      priority?: TaskPriority;
      dueDate: string;
      assignedToId: string;
    },
  ) {
    const assignee = await this.prisma.user.findFirst({
      where: { id: dto.assignedToId, orgId: user.orgId, isActive: true },
    });
    if (!assignee) {
      throw new NotFoundException('Assigned employee not found in organization');
    }

    const code = `TSK-${Date.now().toString().slice(-6)}`;
    const task = await this.prisma.task.create({
      data: {
        orgId: user.orgId,
        code,
        title: dto.title,
        description: dto.description ?? '',
        category: dto.category ?? 'General',
        linkedModule: dto.linkedModule ?? 'Leads',
        linkedEntityRef: dto.linkedEntityRef,
        priority: dto.priority ?? TaskPriority.MEDIUM,
        dueDate: new Date(dto.dueDate),
        assignedToId: assignee.id,
        createdById: user.sub,
      },
      include: {
        assignedTo: { select: { id: true, fullName: true, department: true } },
      },
    });

    await this.prisma.auditLog.create({
      data: {
        orgId: user.orgId,
        actorId: user.sub,
        entityType: 'TASK',
        entityId: task.id,
        action: 'CREATE',
        metadata: { code: task.code, assignedToId: assignee.id },
      },
    });

    if (assignee.id !== user.sub) {
      this.jobQueue.enqueue('notify-task-create', async () => {
        await this.notifications.create({
          orgId: user.orgId,
          recipientUserId: assignee.id,
          title: `New Task Assigned: ${task.code}`,
          body: `${user.fullName} assigned "${task.title}" to you.`,
          category: NotificationCategory.TASK,
          referenceType: 'TASK',
          referenceId: task.id,
        });
      });
    }

    return task;
  }

  async updateStatus(
    user: AuthUser,
    id: string,
    status: TaskStatus,
    completionNote?: string,
  ) {
    const task = await this.findOne(user, id);
    return this.prisma.task.update({
      where: { id: task.id },
      data: {
        status,
        ...(completionNote !== undefined ? { completionNote } : {}),
      },
    });
  }

  async reassign(user: AuthUser, id: string, assignedToId: string) {
    const task = await this.findOne(user, id);
    const assignee = await this.prisma.user.findFirst({
      where: { id: assignedToId, orgId: user.orgId, isActive: true },
    });
    if (!assignee) {
      throw new NotFoundException('Target employee not found in organization');
    }

    const [updated] = await this.prisma.$transaction([
      this.prisma.task.update({
        where: { id: task.id },
        data: { assignedToId: assignee.id },
        include: {
          assignedTo: { select: { id: true, fullName: true, department: true } },
        },
      }),
      this.prisma.taskComment.create({
        data: {
          orgId: user.orgId,
          taskId: task.id,
          authorId: user.sub,
          message: `Reassigned task from ${task.assignedTo.fullName} to ${assignee.fullName} (${assignee.department}).`,
        },
      }),
      this.prisma.auditLog.create({
        data: {
          orgId: user.orgId,
          actorId: user.sub,
          entityType: 'TASK',
          entityId: task.id,
          action: 'REASSIGN',
          metadata: { from: task.assignedToId, to: assignee.id },
        },
      }),
    ]);

    if (assignee.id !== user.sub) {
      this.jobQueue.enqueue('notify-task-reassign', async () => {
        await this.notifications.create({
          orgId: user.orgId,
          recipientUserId: assignee.id,
          title: `Task Reassigned: ${task.code}`,
          body: `${user.fullName} reassigned "${task.title}" to you.`,
          category: NotificationCategory.TASK,
          referenceType: 'TASK',
          referenceId: task.id,
        });
      });
    }

    return updated;
  }

  async addComment(user: AuthUser, id: string, message: string) {
    const task = await this.findOne(user, id);
    return this.prisma.taskComment.create({
      data: {
        orgId: user.orgId,
        taskId: task.id,
        authorId: user.sub,
        message,
      },
      include: { author: { select: { id: true, fullName: true } } },
    });
  }

  async remove(user: AuthUser, id: string) {
    const task = await this.findOne(user, id);
    if (!isPrivilegedRole(user.role) && task.createdById !== user.sub) {
      throw new ForbiddenException(
        'Only managers, admins, or the task creator can delete this task',
      );
    }
    await this.prisma.$transaction([
      this.prisma.auditLog.create({
        data: {
          orgId: user.orgId,
          actorId: user.sub,
          entityType: 'TASK',
          entityId: id,
          action: 'DELETE_TASK',
          metadata: { code: task.code, title: task.title },
        },
      }),
      this.prisma.task.delete({ where: { id } }),
    ]);
    return { deleted: true, id };
  }
}
