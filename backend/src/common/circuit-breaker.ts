export type BreakerState = 'CLOSED' | 'OPEN' | 'HALF_OPEN';

/**
 * Lightweight 3-state Circuit Breaker (item #24) for external downstream calls
 * (e.g., Brevo OTP API, telephony webhooks). Prevents cascading stalls when an
 * external provider degrades.
 */
export class CircuitBreaker {
  private state: BreakerState = 'CLOSED';
  private failures = 0;
  private openedAt = 0;

  constructor(
    public readonly name: string,
    private readonly failureThreshold = 3,
    private readonly cooldownMs = 30_000,
  ) {}

  get currentState(): BreakerState {
    if (this.state === 'OPEN' && Date.now() - this.openedAt >= this.cooldownMs) {
      this.state = 'HALF_OPEN';
    }
    return this.state;
  }

  async execute<T>(fn: () => Promise<T>): Promise<T> {
    const state = this.currentState;
    if (state === 'OPEN') {
      const waitSec = Math.ceil(
        (this.cooldownMs - (Date.now() - this.openedAt)) / 1000,
      );
      throw new Error(
        `Circuit breaker "${this.name}" is OPEN. Retry in ${Math.max(1, waitSec)}s.`,
      );
    }

    try {
      const result = await fn();
      this.failures = 0;
      this.state = 'CLOSED';
      return result;
    } catch (err) {
      this.failures += 1;
      if (this.failures >= this.failureThreshold || state === 'HALF_OPEN') {
        this.state = 'OPEN';
        this.openedAt = Date.now();
      }
      throw err;
    }
  }
}
