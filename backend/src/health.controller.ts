import { Controller, Get } from '@nestjs/common';
import { ApiTags } from '@nestjs/swagger';
import { CacheService } from './common/cache.service';
import { JobQueueService } from './common/job-queue.service';
import { MetricsService } from './common/observability.interceptor';
import { PrismaService } from './prisma/prisma.service';

@ApiTags('Health & Metrics')
@Controller('health')
export class HealthController {
  constructor(
    private readonly prisma: PrismaService,
    private readonly metrics: MetricsService,
    private readonly cache: CacheService,
    private readonly jobs: JobQueueService,
  ) {}

  @Get()
  async check() {
    let db = 'disconnected';
    try {
      await this.prisma.$queryRaw`SELECT 1`;
      db = 'connected';
    } catch {
      db = 'disconnected';
    }
    return {
      status: 'ok',
      db,
      timestamp: new Date().toISOString(),
    };
  }

  @Get('metrics')
  getMetrics() {
    return {
      status: 'ok',
      latency: this.metrics.snapshot(),
      cache: this.cache.stats(),
      jobs: this.jobs.stats(),
      uptimeSeconds: Math.round(process.uptime()),
      timestamp: new Date().toISOString(),
    };
  }
}
