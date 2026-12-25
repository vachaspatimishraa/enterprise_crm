import { Injectable, Logger } from '@nestjs/common';

/**
 * Non-blocking background job queue service (item #21) with bounded retries.
 * Offloads slow side-effects (notifications, audit fan-outs) so API calls
 * return immediately. Swap internals with BullMQ + Redis when REDIS_URL is live.
 */
@Injectable()
export class JobQueueService {
  private readonly logger = new Logger(JobQueueService.name);
  private queuedCount = 0;
  private processedCount = 0;
  private failedCount = 0;

  enqueue(name: string, task: () => Promise<void>, retries = 2): void {
    this.queuedCount += 1;
    setImmediate(() => this.runWithRetry(name, task, retries));
  }

  private async runWithRetry(
    name: string,
    task: () => Promise<void>,
    retriesLeft: number,
  ): Promise<void> {
    try {
      await task();
      this.processedCount += 1;
    } catch (err) {
      if (retriesLeft > 0) {
        setTimeout(() => {
          void this.runWithRetry(name, task, retriesLeft - 1);
        }, 1500);
        return;
      }
      this.failedCount += 1;
      this.logger.error(
        `Background job "${name}" failed after retries: ${(err as Error).message}`,
      );
    }
  }

  stats() {
    return {
      queued: this.queuedCount,
      processed: this.processedCount,
      failed: this.failedCount,
    };
  }
}
