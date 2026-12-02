import { contactIsBlocked, requireContact } from '../safety/contact';
import { NotificationType, Prisma } from '@prisma/client';

type ServiceEvent = Extract<NotificationType, `SERVICE_${string}`>;

// The caller has already authorized the participant and saved a new action in this transaction.
export async function recordServiceContact(tx: Prisma.TransactionClient, requestId: number, senderUid: string,
                                            type: ServiceEvent, reference = 0, createdAt?: Date) {
  const request = await tx.serviceRequest.findUniqueOrThrow({ where: { id: requestId },
    select: { customerUid: true, provider: { select: { ownerUid: true } } } });
  const recipientUid = senderUid === request.customerUid ? request.provider.ownerUid : request.customerUid;
  if (type === 'SERVICE_REVIEW_RECEIVED') {
    // A customer can still publish feedback on completed work without notifying the blocked pair.
    if (await contactIsBlocked(tx, senderUid, recipientUid)) return;
  } else {
    await requireContact(tx, senderUid, recipientUid);
  }
  await tx.memberNotification.create({ data: { type, requestId, recipientUid, reference, createdAt }, select: { id: true } });
}
