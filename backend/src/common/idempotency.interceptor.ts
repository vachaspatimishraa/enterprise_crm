import {
  CallHandler,
  ExecutionContext,
  Injectable,
  NestInterceptor,
} from '@nestjs/common';
import { Observable, of } from 'rxjs';
import { tap } from 'rxjs/operators';

interface StoredResponse {
  value: unknown;
  expiresAt: number;
}

/**
 * Server-side Idempotency-Key deduplication interceptor (item #25).
 * Matches the Flutter client's `IdempotencyInterceptor` header on write methods.
 */
@Injectable()
export class IdempotencyInterceptor implements NestInterceptor {
  private readonly responses = new Map<string, StoredResponse>();
  private readonly ttlMs = 5 * 60_000;

  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const req = context.switchToHttp().getRequest();
    const res = context.switchToHttp().getResponse();
    const method = String(req.method || '').toUpperCase();

    if (!['POST', 'PUT', 'PATCH'].includes(method)) {
      return next.handle();
    }

    const key = req.headers?.['idempotency-key'];
    if (!key || typeof key !== 'string' || key.trim().length < 6) {
      return next.handle();
    }

    const actor = req.user?.sub || req.ip || 'anon';
    const path = req.originalUrl || req.url || '';
    const cacheKey = `${actor}:${method}:${path}:${key.trim()}`;

    const existing = this.responses.get(cacheKey);
    if (existing && Date.now() < existing.expiresAt) {
      res.setHeader('X-Idempotent-Replay', 'true');
      return of(existing.value);
    }

    return next.handle().pipe(
      tap((data) => {
        if (this.responses.size > 5000) {
          const oldest = this.responses.keys().next().value;
          if (oldest) this.responses.delete(oldest);
        }
        this.responses.set(cacheKey, {
          value: data,
          expiresAt: Date.now() + this.ttlMs,
        });
      }),
    );
  }
}
