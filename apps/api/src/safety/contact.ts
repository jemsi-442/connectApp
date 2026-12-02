import { ForbiddenException } from '@nestjs/common';
import { Prisma } from '@prisma/client';

// Both directions share one transaction lock so contact and changes to either block serialize.
export async function lockMemberPair(tx: Prisma.TransactionClient, first: string, second: string) {
  const key = JSON.stringify(['member-contact', ...[first, second].sort()]);
  await tx.$queryRaw`SELECT 1 FROM pg_advisory_xact_lock(hashtextextended(${key}, 0))`;
}

export async function contactIsBlocked(tx: Prisma.TransactionClient, first: string, second: string) {
  await lockMemberPair(tx, first, second);
  const block = await tx.memberBlock.findFirst({ where: { OR: [
    { ownerUid: first, targetUid: second }, { ownerUid: second, targetUid: first },
  ] }, select: { id: true } });
  return block !== null;
}

export async function requireContact(tx: Prisma.TransactionClient, first: string, second: string) {
  if (await contactIsBlocked(tx, first, second)) throw new ForbiddenException('Contact is unavailable.');
}
