const test = require('node:test');
const assert = require('node:assert/strict');
const { of, lastValueFrom } = require('rxjs');

// Load compiled dist modules (run after `npm run build`)
const { CacheService } = require('../dist/src/common/cache.service');
const { CircuitBreaker } = require('../dist/src/common/circuit-breaker');
const { RateLimitGuard } = require('../dist/src/common/rate-limit.guard');
const {
  IdempotencyInterceptor,
} = require('../dist/src/common/idempotency.interceptor');
const {
  MetricsService,
} = require('../dist/src/common/observability.interceptor');
const { JobQueueService } = require('../dist/src/common/job-queue.service');

test('CacheService: caches entries, expires TTL, and invalidates by prefix', async () => {
  const cache = new CacheService();
  let calls = 0;

  const first = await cache.getOrSet('leads:summary:org1:all', 5, async () => {
    calls += 1;
    return { totalLeads: 10 };
  });
  const second = await cache.getOrSet('leads:summary:org1:all', 5, async () => {
    calls += 1;
    return { totalLeads: 99 };
  });

  assert.equal(calls, 1);
  assert.deepEqual(first, second);

  cache.delByPrefix('leads:summary:org1');
  assert.equal(cache.get('leads:summary:org1:all'), null);

  cache.set('short-ttl', 'val', 0.02);
  await new Promise((r) => setTimeout(r, 40));
  assert.equal(cache.get('short-ttl'), null);
});

test('CircuitBreaker: opens after failure threshold and recovers after cooldown', async () => {
  const breaker = new CircuitBreaker('test-downstream', 2, 50);

  await assert.rejects(() =>
    breaker.execute(async () => {
      throw new Error('boom 1');
    }),
  );
  assert.equal(breaker.currentState, 'CLOSED');

  await assert.rejects(() =>
    breaker.execute(async () => {
      throw new Error('boom 2');
    }),
  );
  assert.equal(breaker.currentState, 'OPEN');

  await assert.rejects(
    () => breaker.execute(async () => 'should-not-run'),
    /OPEN/,
  );

  await new Promise((r) => setTimeout(r, 70));
  assert.equal(breaker.currentState, 'HALF_OPEN');

  const recovered = await breaker.execute(async () => 'ok');
  assert.equal(recovered, 'ok');
  assert.equal(breaker.currentState, 'CLOSED');
});

test('RateLimitGuard: returns HTTP 429 on auth endpoints after 15 requests/min', () => {
  const guard = new RateLimitGuard();
  const headers = {};
  const ctx = {
    switchToHttp: () => ({
      getRequest: () => ({
        path: '/api/v1/auth/login',
        ip: '203.0.113.10',
        headers: {},
      }),
      getResponse: () => ({
        setHeader: (k, v) => {
          headers[k] = v;
        },
      }),
    }),
  };

  for (let i = 0; i < 15; i += 1) {
    assert.equal(guard.canActivate(ctx), true);
  }

  assert.throws(
    () => guard.canActivate(ctx),
    (err) => err.getStatus && err.getStatus() === 429,
  );
  assert.ok(headers['Retry-After']);
});

test('IdempotencyInterceptor: replays identical response for duplicate Idempotency-Key', async () => {
  const interceptor = new IdempotencyInterceptor();
  const headers = {};
  let execCount = 0;

  const ctx = {
    switchToHttp: () => ({
      getRequest: () => ({
        method: 'POST',
        originalUrl: '/api/v1/tasks',
        user: { sub: 'u-1' },
        headers: { 'idempotency-key': 'idem-key-12345' },
      }),
      getResponse: () => ({
        setHeader: (k, v) => {
          headers[k] = v;
        },
      }),
    }),
  };

  const next = {
    handle: () => {
      execCount += 1;
      return of({ createdId: `task-${execCount}` });
    },
  };

  const first = await lastValueFrom(interceptor.intercept(ctx, next));
  const second = await lastValueFrom(interceptor.intercept(ctx, next));

  assert.equal(execCount, 1);
  assert.deepEqual(first, second);
  assert.equal(headers['X-Idempotent-Replay'], 'true');
});

test('MetricsService: computes accurate p50 / p95 / p99 and errorRate', () => {
  const metrics = new MetricsService();
  for (let i = 1; i <= 100; i += 1) {
    metrics.record(i, i === 100 ? 500 : 200);
  }
  const snap = metrics.snapshot();
  assert.equal(snap.totalRequests, 100);
  assert.equal(snap.totalErrors, 1);
  assert.equal(snap.errorRate, 1);
  assert.equal(snap.p50Ms, 50);
  assert.equal(snap.p95Ms, 95);
  assert.equal(snap.p99Ms, 99);
});

test('JobQueueService: executes async job with retry recovery', async () => {
  const queue = new JobQueueService();
  let attempts = 0;

  await new Promise((resolve) => {
    queue.enqueue(
      'retry-job',
      async () => {
        attempts += 1;
        if (attempts < 2) throw new Error('transient');
        resolve();
      },
      2,
    );
  });

  // Give counter a tick to increment
  await new Promise((r) => setTimeout(r, 20));
  assert.equal(attempts, 2);
  assert.equal(queue.stats().processed, 1);
  assert.equal(queue.stats().failed, 0);
});
