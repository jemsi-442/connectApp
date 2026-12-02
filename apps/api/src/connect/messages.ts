import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { friendsThreads, preview, ThreadRow } from '../messages/threads';
import { Database } from '../database';
import { page, paging } from '../input';
import { lockMessageSender, messageTime } from '../message-limit';
import { contactIsBlocked } from '../safety/contact';

const summary = { id: true, senderUid: true, text: true, createdAt: true } as const;
type Message = Prisma.DirectMessageGetPayload<{ select: typeof summary }>;
type Page = ReturnType<typeof paging>;

function present({ senderUid, ...message }: Message, uid: string) {
  return { ...message, sentByMe: senderUid === uid };
}

function between(uid: string, peer: string) {
  return { OR: [{ senderUid: uid, recipientUid: peer }, { senderUid: peer, recipientUid: uid }] };
}

async function participant(tx: Prisma.TransactionClient, uid: string, memberId: string) {
  const peer = await tx.profile.findFirst({
    where: { memberId, OR: [
      { sentDirectMessages: { some: { recipientUid: uid } } },
      { receivedDirectMessages: { some: { senderUid: uid } } },
    ] }, select: { firebaseUid: true, displayName: true, memberId: true },
  });
  if (!peer) throw new NotFoundException('Conversation unavailable.');
  return peer;
}

@Injectable()
export class DirectMessages {
  constructor(private readonly db: Database) {}

  send(uid: string, memberId: string, clientKey: string, content: string) {
    return this.db.$transaction(async tx => {
      const peer = await tx.profile.findUnique({ where: { memberId }, select: { firebaseUid: true } });
      if (!peer || uid === peer.firebaseUid) throw new NotFoundException('Contact unavailable.');
      const recipientUid = peer.firebaseUid;
      await lockMessageSender(tx, uid);
      const saved = await tx.directMessage.findUnique({
        where: { senderUid_recipientUid_clientKey: { senderUid: uid, recipientUid, clientKey } }, select: summary,
      });
      if (saved) {
        if (saved.text !== content) throw new ConflictException('This key already identifies a different message.');
        return present(saved, uid);
      }

      if (await contactIsBlocked(tx, uid, recipientUid)) throw new NotFoundException('Contact unavailable.');
      // Keep both visibility choices and the active market stable until the insert commits.
      const eligible = await tx.$queryRaw<{ eligible: number }[]>`
        SELECT 1 AS eligible FROM friends_profiles viewer
        JOIN friends_profiles peer ON peer.market_code = viewer.market_code AND peer.area_key = viewer.area_key
        JOIN markets m ON m.country_code = viewer.market_code
        WHERE viewer.owner_uid = ${uid} AND peer.owner_uid = ${recipientUid}
          AND viewer.discoverable AND peer.discoverable AND m.active FOR SHARE OF viewer, peer, m`;
      if (!eligible.length) throw new NotFoundException('Contact unavailable.');
      const createdAt = await messageTime(tx, uid);
      const message = await tx.directMessage.create({ data: {
        senderUid: uid, recipientUid, clientKey, text: content, createdAt,
        notification: { create: { type: 'FRIENDS_MESSAGE_RECEIVED', recipientUid, createdAt } },
      }, select: summary });
      return present(message, uid);
    }, { isolationLevel: 'ReadCommitted' });
  }

  async inbox(uid: string, unreadOnly: boolean, { limit, before }: Page) {
    const rows = await this.db.$queryRaw<ThreadRow[]>`
      SELECT * FROM (${friendsThreads(uid)}) threads
      WHERE (NOT ${unreadOnly} OR unread_count > 0)
        ${before === undefined ? Prisma.empty : Prisma.sql`AND id < ${before}`}
      ORDER BY id DESC LIMIT ${limit + 1}`;
    const { items, nextCursor } = page(rows, limit);
    return { items: items.map(preview), nextCursor };
  }

  history(uid: string, memberId: string, { limit, before }: Page, after?: number) {
    return this.db.$transaction(async tx => {
      const { firebaseUid, ...member } = await participant(tx, uid, memberId);
      const messages = await tx.directMessage.findMany({
        where: { ...between(uid, firebaseUid), id: { lt: before, gt: after } },
        select: summary, orderBy: { id: after === undefined ? 'desc' : 'asc' }, take: limit + 1,
      });
      return { member, ...page(messages.map(row => present(row, uid)), limit) };
    }, { isolationLevel: 'RepeatableRead' });
  }

  async markRead(uid: string, memberId: string, through: number) {
    await this.db.$transaction(async tx => {
      const peer = await participant(tx, uid, memberId);
      const anchor = await tx.directMessage.findFirst({ where: { ...between(uid, peer.firebaseUid), id: through }, select: { id: true } });
      if (!anchor) throw new NotFoundException('Message unavailable.');
      await tx.directMessage.updateMany({ where: { recipientUid: uid, senderUid: peer.firebaseUid, id: { lte: through }, readAt: null },
        data: { readAt: new Date() } });
    });
  }
}
