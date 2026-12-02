import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Database } from '../database';
import { page, paging } from '../input';
import { lockMessageSender, messageTime } from '../message-limit';
import { contactIsBlocked } from '../safety/contact';

const messageFields = { id: true, conversationId: true, senderUid: true, text: true, createdAt: true } as const;
const memberFields = { memberId: true, displayName: true } as const;
type Message = Prisma.AssetMessageGetPayload<{ select: typeof messageFields }>;
type Destination = { listingId: number } | { conversationId: number };

function present({ senderUid, ...message }: Message, uid: string) {
  return { ...message, sentByMe: senderUid === uid };
}

function participation(id: number, uid: string) {
  return { id, OR: [{ buyerUid: uid }, { sellerUid: uid }] };
}

@Injectable()
export class AssetMessages {
  constructor(private readonly db: Database) {}

  send(uid: string, to: Destination, clientKey: string, content: string) {
    return this.db.$transaction(async tx => {
      if (!await lockMessageSender(tx, uid)) throw new ConflictException('Create your profile before sending a message.');
      let thread = 'listingId' in to
        ? await tx.assetConversation.findUnique({ where: { listingId_buyerUid: { listingId: to.listingId, buyerUid: uid } } })
        : await tx.assetConversation.findFirst({ where: participation(to.conversationId, uid) });
      if ('conversationId' in to && !thread) throw new NotFoundException('Conversation unavailable.');
      if (thread) {
        const saved = await tx.assetMessage.findUnique({
          where: { conversationId_senderUid_clientKey: { conversationId: thread.id, senderUid: uid, clientKey } }, select: messageFields,
        });
        if (saved) {
          if (saved.text !== content) throw new ConflictException('This key already identifies a different message.');
          return present(saved, uid);
        }
      }
      const listingId = 'listingId' in to ? to.listingId : thread!.listingId;
      let sellerUid = thread?.sellerUid;
      if (!sellerUid) {
        // Listing edits lock the owner's profile first. Acquire the FK lock in the same order.
        const [owner] = await tx.$queryRaw<{ firebase_uid: string }[]>`
          SELECT p.firebase_uid FROM profiles p JOIN asset_listings l ON l.owner_uid = p.firebase_uid
          WHERE l.id = ${listingId} FOR KEY SHARE OF p`;
        if (!owner || owner.firebase_uid === uid) throw new NotFoundException('Listing contact unavailable.');
        sellerUid = owner.firebase_uid;
      }
      const peer = uid === sellerUid ? thread!.buyerUid : sellerUid;
      if (await contactIsBlocked(tx, uid, peer)) throw new NotFoundException('Listing contact unavailable.');
      const [listing] = await tx.$queryRaw<{ title: string }[]>`
        SELECT l.title FROM asset_listings l JOIN markets m ON m.country_code = l.market_code
        WHERE l.id = ${listingId} AND l.owner_uid = ${sellerUid} AND l.status = 'PUBLISHED' AND m.active
        FOR SHARE OF l, m`;
      if (!listing) throw new NotFoundException('Listing contact unavailable.');
      const createdAt = await messageTime(tx, uid);
      thread ??= await tx.assetConversation.create({ data: { listingId, listingTitle: listing.title, sellerUid, buyerUid: uid } });
      const message = await tx.assetMessage.create({
        data: { conversationId: thread.id, senderUid: uid, clientKey, text: content, createdAt,
          notification: { create: { type: 'ASSET_MESSAGE_RECEIVED', recipientUid: peer, createdAt } },
        }, select: messageFields,
      });
      return present(message, uid);
    }, { isolationLevel: 'ReadCommitted' });
  }

  history(uid: string, id: number, { limit, before }: ReturnType<typeof paging>, after?: number) {
    return this.db.$transaction(async tx => {
      const thread = await tx.assetConversation.findFirst({
        where: participation(id, uid), include: { buyer: { select: memberFields }, seller: { select: memberFields } },
      });
      if (!thread) throw new NotFoundException('Conversation unavailable.');
      const messages = await tx.assetMessage.findMany({
        where: { conversationId: id, id: { lt: before, gt: after } }, select: messageFields,
        orderBy: { id: after === undefined ? 'desc' : 'asc' }, take: limit + 1,
      });
      return { conversationId: id, listingId: thread.listingId, listingTitle: thread.listingTitle,
        member: uid === thread.buyerUid ? thread.seller : thread.buyer, ...page(messages.map(row => present(row, uid)), limit) };
    }, { isolationLevel: 'RepeatableRead' });
  }

  async markRead(uid: string, conversationId: number, through: number) {
    await this.db.$transaction(async tx => {
      const anchor = await tx.assetMessage.findFirst({
        where: { id: through, conversation: participation(conversationId, uid) }, select: { id: true },
      });
      if (!anchor) throw new NotFoundException('Message unavailable.');
      await tx.assetMessage.updateMany({
        where: { conversationId, id: { lte: through }, senderUid: { not: uid }, unread: true }, data: { unread: false },
      });
    });
  }
}
