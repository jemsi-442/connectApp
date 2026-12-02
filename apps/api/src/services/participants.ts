import { NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';

// All conversation and scheduling writes take the same request lock before inspecting its state.
export async function lockParticipant(tx: Prisma.TransactionClient, requestId: number, uid: string) {
  const [row] = await tx.$queryRaw<{ customer_uid: string }[]>`
    SELECT r.customer_uid FROM service_requests r JOIN service_providers p ON p.id = r.provider_id
    WHERE r.id = ${requestId} AND (r.customer_uid = ${uid} OR p.owner_uid = ${uid})
    FOR NO KEY UPDATE OF r`;
  if (!row) throw new NotFoundException('Service conversation unavailable.');
  return row.customer_uid;
}
