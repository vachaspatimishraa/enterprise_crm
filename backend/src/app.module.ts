import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { APP_GUARD, APP_INTERCEPTOR } from '@nestjs/core';
import { AttendanceModule } from './attendance/attendance.module';
import { AuthModule } from './auth/auth.module';
import { CallingModule } from './calling/calling.module';
import { CommonModule } from './common/common.module';
import { IdempotencyInterceptor } from './common/idempotency.interceptor';
import { ObservabilityInterceptor } from './common/observability.interceptor';
import { RateLimitGuard } from './common/rate-limit.guard';
import { HealthController } from './health.controller';
import { LeadsModule } from './leads/leads.module';
import { NotificationsModule } from './notifications/notifications.module';
import { PrismaModule } from './prisma/prisma.module';
import { TasksModule } from './tasks/tasks.module';

@Module({
  imports: [
    ConfigModule.forRoot({ isGlobal: true }),
    CommonModule,
    PrismaModule,
    NotificationsModule,
    AuthModule,
    LeadsModule,
    CallingModule,
    TasksModule,
    AttendanceModule,
  ],
  controllers: [HealthController],
  providers: [
    { provide: APP_GUARD, useClass: RateLimitGuard },
    { provide: APP_INTERCEPTOR, useClass: ObservabilityInterceptor },
    { provide: APP_INTERCEPTOR, useClass: IdempotencyInterceptor },
  ],
})
export class AppModule {}
