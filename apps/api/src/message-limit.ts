import { HttpException, HttpStatus } from '@nestjs/common';
import { Prisma } from '@prisma/client';

// Take this before the member-pair lock. Block writes acquire locks in the same order.
export async function lockMessageSender(tx: Prisma.TransactionClient, uid: string) {
  const rows = await tx.$queryRaw<unknown[]>`SELECT 1 FROM profiles WHERE firebase_uid = ${uid} FOR NO KEY UPDATE`;
  return rows.length > 0;
}

// Call under the sender lock, after checking for a saved retry.
export async function messageTime(tx: Prisma.TransactionClient, uid: string) {
  const [window] = await tx.$queryRaw<{ sent: number, now: Date }[]>`
    SELECT statement_timestamp() AS now, (
      (SELECT count(*) FROM service_messages WHERE sender_uid = ${uid}
        AND created_at > (statement_timestamp() AT TIME ZONE 'UTC') - interval '1 minute') +
      (SELECT count(*) FROM food_messages WHERE sender_uid = ${uid}
        AND created_at > statement_timestamp() - interval '1 minute') +
      (SELECT count(*) FROM asset_messages WHERE sender_uid = ${uid}
        AND created_at > statement_timestamp() - interval '1 minute') +
      (SELECT count(*) FROM direct_messages WHERE sender_uid = ${uid}
        AND created_at > statement_timestamp() - interval '1 minute')
    )::int AS sent`;
  if (window.sent >= 30) {
    throw new HttpException('Message limit reached. Try again in a minute.', HttpStatus.TOO_MANY_REQUESTS);
  }
  return window.now;
}
