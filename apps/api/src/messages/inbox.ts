import { BadRequestException, Body, Controller, Get, Header, HttpCode, NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Database } from '../database';
import { Fields, flag, object, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { assetThreads, foodThreads, friendsThreads, preview, serviceThreads, threadKinds, ThreadRow } from './threads';

function cursor(value: unknown) {
  if (value === undefined) return;
  const parts = typeof value === 'string' && /^(\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z)~(FRIENDS|SERVICE|ASSET|FOOD)~([1-9]\d{0,9})$/.exec(value);
  if (!parts) throw new BadRequestException('Invalid inbox cursor.');
  const at = new Date(parts[1]);
  if (!Number.isFinite(at.getTime()) || at.toISOString() !== parts[1]) throw new BadRequestException('Invalid inbox cursor.');
  return { at, kind: parts[2], id: positiveInt(parts[3], 'inbox cursor') };
}

function marketplaceThreads(uid: string, q?: string) {
  return Prisma.sql`SELECT * FROM (${serviceThreads(uid, q)}) services
    UNION ALL SELECT * FROM (${assetThreads(uid, q)}) assets
    UNION ALL SELECT * FROM (${foodThreads(uid, q)}) food`;
}

@Controller('me/messages')
@UseGuards(MemberGuard)
export class MessageInboxController {
  constructor(private readonly db: Database) {}

  @Get('marketplace/unread-count')
  @Header('Cache-Control', 'private, no-store')
  async marketplaceUnread(@Req() req: MemberRequest) {
    const [result] = await this.db.$queryRaw<{ count: number }[]>`
      SELECT count(*)::int AS count FROM (${marketplaceThreads(req.uid)}) threads
      WHERE NOT archived AND unread_count > 0`;
    return { unreadThreads: result.count };
  }

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async list(
    @Req() req: MemberRequest,
    @Query() query: Fields,
    @Query('memberId', new ParseUUIDPipe({ version: '4', optional: true })) memberId?: string,
  ) {
    const folder = query.folder ?? 'all';
    if (!['all', 'unread', 'archive'].some(value => value === folder)) throw new BadRequestException('Unknown inbox folder.');
    const kind = threadKinds.find(value => value === query.kind);
    const marketplace = query.kind === 'MARKETPLACE';
    if (query.kind !== undefined && !kind && !marketplace) throw new BadRequestException('Unknown conversation kind.');
    const before = cursor(query.before);
    const limit = query.limit === undefined ? 20 : positiveInt(query.limit, 'limit', 50);
    const q = query.q === undefined ? undefined : text(query.q, 'conversation search', 120);
    const orderId = query.orderId === undefined ? undefined : positiveInt(query.orderId, 'order id');
    const requestId = query.requestId === undefined ? undefined : positiveInt(query.requestId, 'request id');
    const listingId = query.listingId === undefined ? undefined : positiveInt(query.listingId, 'listing id');
    if ([orderId, requestId, listingId].filter(id => id !== undefined).length > 1) {
      throw new BadRequestException('Choose one of orderId, requestId or listingId.');
    }
    const rows = await this.db.$queryRaw<((ThreadRow | { id: null }) & { unread_threads: number })[]>`
      WITH threads AS (
        SELECT * FROM (${friendsThreads(req.uid, q)}) friends
        UNION ALL
        ${marketplaceThreads(req.uid, q)}
      ), page AS (
        SELECT * FROM threads
        WHERE archived = ${folder === 'archive'}
          ${kind ? Prisma.sql`AND kind = ${kind}` : Prisma.empty}
          ${marketplace ? Prisma.sql`AND kind IN ('SERVICE', 'ASSET', 'FOOD')` : Prisma.empty}
          ${memberId ? Prisma.sql`AND member_id = ${memberId}::uuid` : Prisma.empty}
          ${orderId ? Prisma.sql`AND order_id = ${orderId}` : Prisma.empty}
          ${requestId ? Prisma.sql`AND request_id = ${requestId}` : Prisma.empty}
          ${listingId ? Prisma.sql`AND listing_id = ${listingId}` : Prisma.empty}
          ${folder === 'unread' ? Prisma.sql`AND unread_count > 0` : Prisma.empty}
          ${q ? Prisma.sql`AND (matched_message_id IS NOT NULL OR strpos(lower(display_name), lower(${q})) > 0
                              OR strpos(lower(service_name), lower(${q})) > 0
                              OR strpos(lower(restaurant_name), lower(${q})) > 0
                              OR strpos(lower(listing_title), lower(${q})) > 0
                              OR strpos(lower(provider_name), lower(${q})) > 0)` : Prisma.empty}
          ${before ? Prisma.sql`AND (created_at, kind, id) < (${before.at}::timestamptz, ${before.kind}::text, ${before.id}::int)` : Prisma.empty}
        ORDER BY created_at DESC, kind DESC, id DESC LIMIT ${limit + 1}
      )
      SELECT page.*, totals.unread_threads FROM
        (SELECT count(*)::int AS unread_threads FROM threads WHERE NOT archived AND unread_count > 0) totals
        LEFT JOIN page ON true ORDER BY created_at DESC, kind DESC, id DESC`;
    const entries = rows.filter((row): row is ThreadRow & { unread_threads: number } => row.id !== null);
    const selected = entries.slice(0, limit);
    const last = selected.at(-1);
    const nextCursor = entries.length > limit && last ? `${last.created_at.toISOString()}~${last.kind}~${last.id}` : null;
    return { items: selected.map(row => ({
      kind: row.kind, ...preview(row), archived: row.archived,
      ...(row.first_unread_message_id !== null ? { firstUnreadMessageId: row.first_unread_message_id } : {}),
      ...(row.matched_message_id !== null ? { matchedMessageId: row.matched_message_id } : {}),
      ...(row.kind === 'FOOD' ? { orderId: row.order_id, restaurantName: row.restaurant_name } : {}),
      ...(row.kind === 'ASSET' ? { conversationId: row.conversation_id, listingId: row.listing_id, listingTitle: row.listing_title } : {}),
      ...(row.kind === 'SERVICE' ? { requestId: row.request_id, serviceName: row.service_name, providerName: row.provider_name } : {}),
    })), nextCursor, unreadThreads: rows[0].unread_threads };
  }

  @Put(':kind/:messageId/archive')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async archive(@Req() req: MemberRequest, @Param('kind') kind: string, @Param('messageId') rawId: string, @Body() body: unknown) {
    const id = positiveInt(rawId, 'message id');
    const archived = flag(object(body).archived, 'archived');
    const uid = req.uid;
    // The displayed message is the archive boundary. A later message starts with both archive flags off.
    let changed: number;
    if (kind === 'friends') {
      changed = await this.db.$executeRaw`
        UPDATE direct_messages SET
          sender_archived = CASE WHEN sender_uid = ${uid} THEN ${archived} ELSE sender_archived END,
          recipient_archived = CASE WHEN recipient_uid = ${uid} THEN ${archived} ELSE recipient_archived END
        WHERE id = ${id} AND (sender_uid = ${uid} OR recipient_uid = ${uid})`;
    } else if (kind === 'service') {
      changed = await this.db.$executeRaw`
        UPDATE service_messages m SET
          sender_archived = CASE WHEN m.sender_uid = ${uid} THEN ${archived} ELSE m.sender_archived END,
          recipient_archived = CASE WHEN m.sender_uid <> ${uid} THEN ${archived} ELSE m.recipient_archived END
        FROM service_requests r JOIN service_providers p ON p.id = r.provider_id
        WHERE m.id = ${id} AND m.request_id = r.id AND (r.customer_uid = ${uid} OR p.owner_uid = ${uid})`;
    } else if (kind === 'asset') {
      changed = await this.db.$executeRaw`
        UPDATE asset_messages m SET
          sender_archived = CASE WHEN m.sender_uid = ${uid} THEN ${archived} ELSE m.sender_archived END,
          recipient_archived = CASE WHEN m.sender_uid <> ${uid} THEN ${archived} ELSE m.recipient_archived END
        FROM asset_conversations c WHERE m.id = ${id} AND m.conversation_id = c.id
          AND (c.buyer_uid = ${uid} OR c.seller_uid = ${uid})`;
    } else if (kind === 'food') {
      changed = await this.db.$executeRaw`
        UPDATE food_messages m SET
          sender_archived = CASE WHEN m.sender_uid = ${uid} THEN ${archived} ELSE m.sender_archived END,
          recipient_archived = CASE WHEN m.sender_uid <> ${uid} THEN ${archived} ELSE m.recipient_archived END
        FROM food_orders o WHERE m.id = ${id} AND m.order_id = o.id
          AND (o.buyer_uid = ${uid} OR o.merchant_uid = ${uid})`;
    } else {
      throw new BadRequestException('Choose friends, service, asset or food.');
    }
    if (!changed) throw new NotFoundException('Message unavailable.');
  }
}
