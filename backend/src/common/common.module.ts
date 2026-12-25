import { Global, Module } from '@nestjs/common';
import { CacheService } from './cache.service';
import { IdempotencyInterceptor } from './idempotency.interceptor';
import { JobQueueService } from './job-queue.service';
import {
  MetricsService,
  ObservabilityInterceptor,
} from './observability.interceptor';
import { RateLimitGuard } from './rate-limit.guard';

@Global()
@Module({
  providers: [
    CacheService,
    JobQueueService,
    MetricsService,
    ObservabilityInterceptor,
    IdempotencyInterceptor,
    RateLimitGuard,
  ],
  exports: [
    CacheService,
    JobQueueService,
    MetricsService,
    ObservabilityInterceptor,
    IdempotencyInterceptor,
    RateLimitGuard,
  ],
})
export class CommonModule {}
