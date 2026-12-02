import { PrismaClient } from '@prisma/client';
import { Queue, Worker } from 'bullmq';

const db = new PrismaClient();
const connection = {
  host: process.env.REDIS_HOST ?? '127.0.0.1',
  port: Number(process.env.REDIS_PORT ?? 6379),
  password: process.env.REDIS_PASSWORD,
};
const queueName = 'jaytrix-member-notifications';
const queue = new Queue<{ notificationId: number }>(queueName, { connection });

async function deliver(notificationId: number) {
  await db.memberNotification.updateMany({ where: { id: notificationId, delivered: false }, data: { delivered: true } });
}

const worker = new Worker<{ notificationId: number }>(queueName, job => deliver(job.data.notificationId), {
  connection, concurrency: 4,
});
queue.on('error', error => console.error('Notification queue:', error.message));
worker.on('error', error => console.error('Notification worker:', error.message));
worker.on('failed', (job, error) => console.error('Notification job failed:', job?.id, error.message));

let stopping = false;
let timer: NodeJS.Timeout;
let dispatching: Promise<void>;

async function enqueuePending() {
  const pending = await db.memberNotification.findMany({ where: { delivered: false }, select: { id: true }, take: 100, orderBy: { id: 'asc' } });
  if (pending.length) {
    await queue.addBulk(pending.map(({ id: notificationId }) => ({
      name: 'deliver', data: { notificationId }, opts: {
        jobId: `event-${notificationId}`, attempts: 3, backoff: { type: 'exponential', delay: 500 },
        removeOnComplete: true, removeOnFail: true,
      },
    })));
  }
}

function poll() {
  dispatching = enqueuePending()
    .catch(error => console.error('Notification dispatch:', error.message))
    .finally(() => { if (!stopping) timer = setTimeout(poll, 2000); });
}

async function stop() {
  if (stopping) return;
  stopping = true;
  clearTimeout(timer);
  await dispatching;
  await worker.close();
  await queue.close();
  await db.$disconnect();
}

process.once('SIGINT', stop);
process.once('SIGTERM', stop);
poll();
