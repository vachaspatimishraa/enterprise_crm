import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import * as crypto from 'crypto';
import { Observable } from 'rxjs';
import { tap } from 'rxjs/operators';

/**
 * Rolling latency tracker (item #32) exposing p50 / p95 / p99 and error rate.
 */
@Injectable()
export class MetricsService {
  private readonly maxSamples = 1000;
  private readonly samples: number[] = [];
  private totalRequests = 0;
  private totalErrors = 0;

  record(durationMs: number, statusCode: number) {
    this.totalRequests += 1;
    if (statusCode >= 500) this.totalErrors += 1;
    this.samples.push(durationMs);
    if (this.samples.length > this.maxSamples) {
      this.samples.shift();
    }
  }

  private percentile(sorted: number[], p: number): number {
    if (sorted.length === 0) return 0;
    const idx = Math.min(
      sorted.length - 1,
      Math.max(0, Math.ceil((p / 100) * sorted.length) - 1),
    );
    return Math.round(sorted[idx] * 10) / 10;
  }

  snapshot() {
    const sorted = [...this.samples].sort((a, b) => a - b);
    return {
      totalRequests: this.totalRequests,
      totalErrors: this.totalErrors,
      errorRate:
        this.totalRequests === 0
          ? 0
          : Math.round((this.totalErrors / this.totalRequests) * 10000) / 100,
      sampleCount: sorted.length,
      p50Ms: this.percentile(sorted, 50),
      p95Ms: this.percentile(sorted, 95),
      p99Ms: this.percentile(sorted, 99),
    };
  }
}

/**
 * Structured JSON logging (#27), request trace correlation (#28),
 * and rolling API latency tracking (#32).
 */
@Injectable()
export class ObservabilityInterceptor implements NestInterceptor {
  constructor(private readonly metrics: MetricsService) {}

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const http = context.switchToHttp();
    const req = http.getRequest();
    const res = http.getResponse();

    const traceId =
      (req.headers?.['x-trace-id'] as string | undefined) ||
      (req.headers?.['x-request-id'] as string | undefined) ||
      crypto.randomUUID();

    res.setHeader('X-Trace-Id', traceId);
    const start = process.hrtime.bigint();

    const emitLog = (level: 'INFO' | 'WARN' | 'ERROR', status: number, err?: string) => {
      const durationMs = Number(process.hrtime.bigint() - start) / 1_000_000;
      this.metrics.record(durationMs, status);
      const entry = {
        timestamp: new Date().toISOString(),
        level,
        traceId,
        method: req.method,
        path: req.originalUrl || req.url,
        status,
        durationMs: Math.round(durationMs * 10) / 10,
        userId: req.user?.sub ?? null,
        orgId: req.user?.orgId ?? null,
        ...(err ? { error: err } : {}),
      };
      // Machine-parsable structured JSON log
      console.log(JSON.stringify(entry));
    };

    return next.handle().pipe(
      tap({
        next: () => emitLog('INFO', res.statusCode || 200),
        error: (err: any) => {
          const status = err?.status || 500;
          emitLog(status >= 500 ? 'ERROR' : 'WARN', status, err?.message);
        },
      }),
    );
  }
}
