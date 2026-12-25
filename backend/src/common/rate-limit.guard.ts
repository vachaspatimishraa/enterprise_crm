import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
} from '@nestjs/common';

interface WindowBucket {
  count: number;
  resetAt: number;
}

/**
 * Sliding-window Rate Limiter (item #18) returning HTTP 429 Too Many Requests.
 * - Sensitive auth endpoints (/auth/login, /auth/forgot-password/*): 15 req/min per IP
 * - General API endpoints: 120 req/min per IP
 */
@Injectable()
export class RateLimitGuard implements CanActivate {
  private readonly buckets = new Map<string, WindowBucket>();
  private readonly windowMs = 60_000;
  private lastCleanup = Date.now();

  canActivate(context: ExecutionContext): boolean {
    const http = context.switchToHttp();
    const req = http.getRequest();
    const res = http.getResponse();

    const path: string = req.path || req.url || '';
    if (path.includes('/health')) return true;

    const now = Date.now();
    if (now - this.lastCleanup > 60_000) {
      for (const [k, v] of this.buckets.entries()) {
        if (now >= v.resetAt) this.buckets.delete(k);
      }
      this.lastCleanup = now;
    }

    const ip =
      (req.headers?.['x-forwarded-for'] as string | undefined)
        ?.split(',')[0]
        ?.trim() ||
      req.ip ||
      'unknown';

    const isAuthSensitive =
      path.includes('/auth/login') || path.includes('/auth/forgot-password');
    const limit = isAuthSensitive ? 15 : 120;
    const key = `${isAuthSensitive ? 'auth' : 'api'}:${ip}`;

    let bucket = this.buckets.get(key);
    if (!bucket || now >= bucket.resetAt) {
      bucket = { count: 0, resetAt: now + this.windowMs };
      this.buckets.set(key, bucket);
    }

    bucket.count += 1;
    const remaining = Math.max(0, limit - bucket.count);
    res.setHeader('X-RateLimit-Limit', String(limit));
    res.setHeader('X-RateLimit-Remaining', String(remaining));

    if (bucket.count > limit) {
      const retryAfter = Math.max(1, Math.ceil((bucket.resetAt - now) / 1000));
      res.setHeader('Retry-After', String(retryAfter));
      throw new HttpException(
        `Too many requests. Please retry in ${retryAfter}s.`,
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }

    return true;
  }
}
