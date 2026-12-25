import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import {
  AttendanceSource,
  AttendanceStatus,
  LeaveStatus,
  NotificationCategory,
  UserRole,
} from '@prisma/client';
import { CacheService } from '../common/cache.service';
import { JobQueueService } from '../common/job-queue.service';
import { PrismaService } from '../prisma/prisma.service';
import { AuthUser, isAdminRole, isPrivilegedRole } from '../auth/auth.types';
import { NotificationsService } from '../notifications/notifications.service';

function formatMinutes(total: number): string {
  const h24 = Math.floor(total / 60) % 24;
  const m = total % 60;
  const ampm = h24 >= 12 ? 'PM' : 'AM';
  const h12 = h24 % 12 === 0 ? 12 : h24 % 12;
  return `${h12}:${String(m).padStart(2, '0')} ${ampm}`;
}

function haversineMeters(
  lat1: number,
  lon1: number,
  lat2: number,
  lon2: number,
): number {
  const R = 6371000;
  const toRad = (deg: number) => (deg * Math.PI) / 180;
  const dLat = toRad(lat2 - lat1);
  const dLon = toRad(lon2 - lon1);
  const a =
    Math.sin(dLat / 2) * Math.sin(dLat / 2) +
    Math.cos(toRad(lat1)) *
      Math.cos(toRad(lat2)) *
      Math.sin(dLon / 2) *
      Math.sin(dLon / 2);
  return R * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

function getLocalDateAndMinutes(now: Date, timeZone: string) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  }).formatToParts(now);

  const pick = (type: string) =>
    parts.find((p) => p.type === type)?.value ?? '00';
  const year = pick('year');
  const month = pick('month');
  const day = pick('day');
  const rawHour = Number(pick('hour'));
  const hour = rawHour === 24 ? 0 : rawHour;
  const minute = Number(pick('minute'));

  return {
    dateStr: `${year}-${month}-${day}`,
    minutesOfDay: hour * 60 + minute,
  };
}

@Injectable()
export class AttendanceService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
    private readonly cache: CacheService,
    private readonly jobQueue: JobQueueService,
  ) {}

  async getPolicy(orgId: string) {
    return this.cache.getOrSet(`attendance:policy:${orgId}`, 60, async () => {
      let policy = await this.prisma.attendancePolicy.findUnique({
        where: { orgId },
      });
      if (!policy) {
        policy = await this.prisma.attendancePolicy.create({
          data: { orgId },
        });
      }
      return {
        ...policy,
        punchInWindowLabel: `${formatMinutes(policy.punchInStartMinutes)} – ${formatMinutes(policy.punchInEndMinutes)}`,
        punchOutWindowLabel: `${formatMinutes(policy.punchOutStartMinutes)} – ${formatMinutes(policy.punchOutEndMinutes)}`,
      };
    });
  }

  async updatePolicy(
    user: AuthUser,
    dto: {
      officeName?: string;
      officeLat?: number;
      officeLng?: number;
      geofenceRadiusMeters?: number;
      timeZone?: string;
      punchInStartMinutes?: number;
      punchInEndMinutes?: number;
      punchOutStartMinutes?: number;
      punchOutEndMinutes?: number;
    },
  ) {
    if (!isAdminRole(user.role)) {
      throw new ForbiddenException(
        'Only Admin / Super Admin can adjust office attendance policy',
      );
    }
    const existing = await this.getPolicy(user.orgId);
    const inStart = dto.punchInStartMinutes ?? existing.punchInStartMinutes;
    const inEnd = dto.punchInEndMinutes ?? existing.punchInEndMinutes;
    const outStart = dto.punchOutStartMinutes ?? existing.punchOutStartMinutes;
    const outEnd = dto.punchOutEndMinutes ?? existing.punchOutEndMinutes;

    if (inStart >= inEnd || outStart >= outEnd) {
      throw new BadRequestException(
        'Window start time must be earlier than end time.',
      );
    }

    const updated = await this.prisma.attendancePolicy.update({
      where: { orgId: user.orgId },
      data: {
        officeName: dto.officeName?.trim() ?? existing.officeName,
        officeLat: dto.officeLat ?? existing.officeLat,
        officeLng: dto.officeLng ?? existing.officeLng,
        geofenceRadiusMeters:
          dto.geofenceRadiusMeters ?? existing.geofenceRadiusMeters,
        timeZone: dto.timeZone ?? existing.timeZone,
        punchInStartMinutes: inStart,
        punchInEndMinutes: inEnd,
        punchOutStartMinutes: outStart,
        punchOutEndMinutes: outEnd,
        updatedById: user.sub,
      },
    });
    this.cache.del(`attendance:policy:${user.orgId}`);

    await this.prisma.auditLog.create({
      data: {
        orgId: user.orgId,
        actorId: user.sub,
        entityType: 'ATTENDANCE_POLICY',
        entityId: updated.id,
        action: 'UPDATE_POLICY',
        metadata: {
          inStart,
          inEnd,
          outStart,
          outEnd,
          radius: updated.geofenceRadiusMeters,
        },
      },
    });

    return {
      ...updated,
      punchInWindowLabel: `${formatMinutes(updated.punchInStartMinutes)} – ${formatMinutes(updated.punchInEndMinutes)}`,
      punchOutWindowLabel: `${formatMinutes(updated.punchOutStartMinutes)} – ${formatMinutes(updated.punchOutEndMinutes)}`,
    };
  }

  async punch(
    user: AuthUser,
    dto: {
      type: 'IN' | 'OUT';
      latitude: number;
      longitude: number;
      isMockLocation?: boolean;
    },
  ) {
    if (user.role === UserRole.SUPER_ADMIN) {
      throw new ForbiddenException(
        'Super Admin accounts do not punch in or out.',
      );
    }
    if (dto.isMockLocation) {
      throw new BadRequestException(
        'Mock / spoofed GPS location detected. Punch rejected.',
      );
    }

    const policy = await this.getPolicy(user.orgId);
    const now = new Date();
    const { dateStr, minutesOfDay } = getLocalDateAndMinutes(
      now,
      policy.timeZone,
    );

    const distance = Math.round(
      haversineMeters(
        dto.latitude,
        dto.longitude,
        policy.officeLat,
        policy.officeLng,
      ),
    );
    const insideGeofence = distance <= policy.geofenceRadiusMeters;
    if (!insideGeofence) {
      throw new BadRequestException(
        `Outside office geofence (${distance}m away, allowed ${Math.round(policy.geofenceRadiusMeters)}m from ${policy.officeName}).`,
      );
    }

    if (dto.type === 'IN') {
      if (
        minutesOfDay < policy.punchInStartMinutes ||
        minutesOfDay > policy.punchInEndMinutes
      ) {
        throw new BadRequestException(
          `Punch-in allowed only between ${policy.punchInWindowLabel} (${policy.timeZone}). Current server time: ${formatMinutes(minutesOfDay)}.`,
        );
      }

      const existing = await this.prisma.attendanceLog.findUnique({
        where: {
          orgId_userId_date: {
            orgId: user.orgId,
            userId: user.sub,
            date: dateStr,
          },
        },
      });
      if (existing?.punchInAt) {
        throw new BadRequestException('You have already punched in today.');
      }

      return this.prisma.attendanceLog.upsert({
        where: {
          orgId_userId_date: {
            orgId: user.orgId,
            userId: user.sub,
            date: dateStr,
          },
        },
        update: {
          punchInAt: now,
          status: AttendanceStatus.PRESENT,
          latitude: dto.latitude,
          longitude: dto.longitude,
          distanceMeters: distance,
          insideGeofence: true,
          isMockLocation: false,
          source: AttendanceSource.GEOFENCE,
        },
        create: {
          orgId: user.orgId,
          userId: user.sub,
          date: dateStr,
          punchInAt: now,
          status: AttendanceStatus.PRESENT,
          latitude: dto.latitude,
          longitude: dto.longitude,
          distanceMeters: distance,
          insideGeofence: true,
          isMockLocation: false,
          source: AttendanceSource.GEOFENCE,
        },
      });
    }

    // Punch OUT
    if (
      minutesOfDay < policy.punchOutStartMinutes ||
      minutesOfDay > policy.punchOutEndMinutes
    ) {
      throw new BadRequestException(
        `Punch-out allowed only between ${policy.punchOutWindowLabel} (${policy.timeZone}). Current server time: ${formatMinutes(minutesOfDay)}.`,
      );
    }

    const today = await this.prisma.attendanceLog.findUnique({
      where: {
        orgId_userId_date: {
          orgId: user.orgId,
          userId: user.sub,
          date: dateStr,
        },
      },
    });
    if (!today?.punchInAt) {
      throw new BadRequestException(
        'Cannot punch out without punching in first today.',
      );
    }
    if (today.punchOutAt) {
      throw new BadRequestException('You have already punched out today.');
    }

    return this.prisma.attendanceLog.update({
      where: { id: today.id },
      data: {
        punchOutAt: now,
        distanceMeters: distance,
      },
    });
  }

  async getMyAttendance(user: AuthUser, from?: string, to?: string) {
    const policy = await this.getPolicy(user.orgId);
    const { dateStr: todayStr } = getLocalDateAndMinutes(
      new Date(),
      policy.timeZone,
    );

    const monthStart = `${todayStr.slice(0, 7)}-01`;
    const fromDate = from && /^\d{4}-\d{2}-\d{2}$/.test(from) ? from : monthStart;
    const toDate = to && /^\d{4}-\d{2}-\d{2}$/.test(to) ? to : todayStr;

    const logs = await this.prisma.attendanceLog.findMany({
      where: {
        orgId: user.orgId,
        userId: user.sub,
        date: { gte: fromDate, lte: toDate },
      },
      orderBy: { date: 'desc' },
    });

    const leaves = await this.prisma.leaveRequest.findMany({
      where: {
        orgId: user.orgId,
        userId: user.sub,
        status: LeaveStatus.APPROVED,
        startDate: { lte: toDate },
        endDate: { gte: fromDate },
      },
    });

    const byDate = new Map(logs.map((l) => [l.date, l]));
    const leaveDaysSet = new Set<string>();
    for (const lv of leaves) {
      const cur = new Date(`${lv.startDate}T00:00:00Z`);
      const end = new Date(`${lv.endDate}T00:00:00Z`);
      while (cur <= end) {
        const key = cur.toISOString().slice(0, 10);
        if (key >= fromDate && key <= toDate) leaveDaysSet.add(key);
        cur.setUTCDate(cur.getUTCDate() + 1);
      }
    }

    let presentDays = 0;
    let halfDays = 0;
    let lateDays = 0;
    let leaveDays = 0;
    let absentDays = 0;

    const cur = new Date(`${fromDate}T00:00:00Z`);
    const capEndStr = toDate < todayStr ? toDate : todayStr;
    const end = new Date(`${capEndStr}T00:00:00Z`);
    while (cur <= end) {
      const key = cur.toISOString().slice(0, 10);
      const isSunday = cur.getUTCDay() === 0;
      const log = byDate.get(key);
      if (log) {
        if (log.status === AttendanceStatus.PRESENT) presentDays++;
        else if (log.status === AttendanceStatus.HALF_DAY) halfDays++;
        else if (log.status === AttendanceStatus.LATE) lateDays++;
        else if (log.status === AttendanceStatus.ON_LEAVE) leaveDays++;
        else if (log.status === AttendanceStatus.ABSENT && !isSunday) {
          absentDays++;
        }
      } else if (leaveDaysSet.has(key)) {
        leaveDays++;
      } else if (!isSunday) {
        absentDays++;
      }
      cur.setUTCDate(cur.getUTCDate() + 1);
    }

    return {
      from: fromDate,
      to: toDate,
      todayDate: todayStr,
      todayLog: byDate.get(todayStr) ?? null,
      policy,
      summary: {
        presentDays,
        absentDays,
        halfDays,
        lateDays,
        leaveDays,
      },
      records: logs,
    };
  }

  async requestLeave(
    user: AuthUser,
    dto: {
      leaveType: string;
      startDate: string;
      endDate: string;
      reason: string;
    },
  ) {
    if (dto.startDate > dto.endDate) {
      throw new BadRequestException('Start date must be on or before end date');
    }
    const created = await this.prisma.leaveRequest.create({
      data: {
        orgId: user.orgId,
        userId: user.sub,
        leaveType: dto.leaveType,
        startDate: dto.startDate,
        endDate: dto.endDate,
        reason: dto.reason.trim(),
        status: LeaveStatus.PENDING,
      },
    });

    this.jobQueue.enqueue('notify-leave-request', async () => {
      await this.notifications.notifyAdminsAndManagers({
        orgId: user.orgId,
        excludeUserId: user.sub,
        title: `Leave Request: ${user.fullName}`,
        body: `${dto.leaveType} (${dto.startDate} to ${dto.endDate}) — ${dto.reason.trim()}`,
        category: NotificationCategory.LEAVE,
        referenceType: 'LEAVE',
        referenceId: created.id,
      });
    });

    return created;
  }

  async getMyLeaves(user: AuthUser) {
    return this.prisma.leaveRequest.findMany({
      where: { orgId: user.orgId, userId: user.sub },
      orderBy: { createdAt: 'desc' },
    });
  }

  async getPendingLeaves(user: AuthUser) {
    if (!isPrivilegedRole(user.role)) {
      throw new ForbiddenException(
        'Only HR / Management can view pending leave approvals',
      );
    }
    return this.prisma.leaveRequest.findMany({
      where: { orgId: user.orgId, status: LeaveStatus.PENDING },
      include: {
        user: {
          select: { id: true, fullName: true, department: true, email: true },
        },
      },
      orderBy: { createdAt: 'asc' },
    });
  }

  async decideLeave(
    user: AuthUser,
    id: string,
    decision: 'APPROVED' | 'REJECTED',
    reviewNote?: string,
  ) {
    if (!isPrivilegedRole(user.role)) {
      throw new ForbiddenException(
        'Only HR / Management can approve or reject leaves',
      );
    }
    const req = await this.prisma.leaveRequest.findFirst({
      where: { id, orgId: user.orgId },
    });
    if (!req) throw new NotFoundException('Leave request not found');

    const status =
      decision === 'APPROVED' ? LeaveStatus.APPROVED : LeaveStatus.REJECTED;
    const updated = await this.prisma.leaveRequest.update({
      where: { id },
      data: {
        status,
        reviewedById: user.sub,
        reviewedAt: new Date(),
        reviewNote: reviewNote?.trim(),
      },
    });

    this.jobQueue.enqueue('notify-leave-decision', async () => {
      await this.notifications.create({
        orgId: user.orgId,
        recipientUserId: req.userId,
        title: `Leave ${decision === 'APPROVED' ? 'Approved' : 'Rejected'}`,
        body: `Your ${req.leaveType} (${req.startDate} to ${req.endDate}) was ${status.toLowerCase()} by ${user.fullName}.`,
        category: NotificationCategory.LEAVE,
        referenceType: 'LEAVE',
        referenceId: req.id,
      });
    });

    return updated;
  }
}
