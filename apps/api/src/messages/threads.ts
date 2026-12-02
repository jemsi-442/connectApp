import { Prisma } from '@prisma/client';

function matchingMessageId(query?: string) {
  return query ? Prisma.sql`max(m.id) FILTER (WHERE strpos(lower(m.text), lower(${query})) > 0)` : Prisma.sql`NULL::int`;
}

function unreadSummary(incomingUnread: Prisma.Sql) {
  return Prisma.sql`count(*) FILTER (WHERE ${incomingUnread})::int AS unread_count,
    min(m.id) FILTER (WHERE ${incomingUnread}) AS first_unread_message_id`;
}

// Apply inbox filters only after finding each conversation's latest message.
export function friendsThreads(uid: string, query?: string) {
  return Prisma.sql`
    WITH activity AS (
      SELECT recipient_uid AS peer, id, text, false AS unread FROM direct_messages WHERE sender_uid = ${uid}
      UNION ALL
      SELECT sender_uid, id, text, read_at IS NULL FROM direct_messages WHERE recipient_uid = ${uid}
    ), grouped AS (
      SELECT peer, max(id) AS latest, ${unreadSummary(Prisma.sql`m.unread`)},
        ${matchingMessageId(query)} AS matched_message_id
      FROM activity m GROUP BY peer
    )
    SELECT 'FRIENDS'::text AS kind, m.id, m.text, m.created_at, (m.sender_uid = ${uid}) AS sent_by_me,
      p.member_id, p.display_name, t.unread_count, t.first_unread_message_id, t.matched_message_id,
      CASE WHEN m.sender_uid = ${uid} THEN m.sender_archived ELSE m.recipient_archived END AS archived,
      NULL::int AS request_id, NULL::text AS service_name, NULL::text AS provider_name,
      NULL::int AS conversation_id, NULL::int AS listing_id, NULL::text AS listing_title,
      NULL::int AS order_id, NULL::text AS restaurant_name
    FROM grouped t JOIN profiles p ON p.firebase_uid = t.peer JOIN direct_messages m ON m.id = t.latest`;
}

export function serviceThreads(uid: string, query?: string) {
  return Prisma.sql`
    WITH participating AS (
      SELECT r.id, r.customer_uid, p.owner_uid, r.service_name, r.provider_name
      FROM service_requests r JOIN service_providers p ON p.id = r.provider_id
      WHERE r.customer_uid = ${uid} OR p.owner_uid = ${uid}
    ), grouped AS (
      SELECT m.request_id, max(m.id) AS latest,
        ${unreadSummary(Prisma.sql`m.unread AND m.sender_uid <> ${uid}`)},
        ${matchingMessageId(query)} AS matched_message_id
      FROM service_messages m JOIN participating r ON r.id = m.request_id GROUP BY m.request_id
    )
    SELECT 'SERVICE'::text AS kind, m.id, m.text, m.created_at AT TIME ZONE 'UTC' AS created_at,
      (m.sender_uid = ${uid}) AS sent_by_me, peer.member_id, peer.display_name, t.unread_count, t.first_unread_message_id, t.matched_message_id,
      CASE WHEN m.sender_uid = ${uid} THEN m.sender_archived ELSE m.recipient_archived END AS archived,
      r.id AS request_id, r.service_name, r.provider_name,
      NULL::int AS conversation_id, NULL::int AS listing_id, NULL::text AS listing_title,
      NULL::int AS order_id, NULL::text AS restaurant_name
    FROM grouped t JOIN service_messages m ON m.id = t.latest JOIN participating r ON r.id = t.request_id
    JOIN profiles peer ON peer.firebase_uid = CASE WHEN r.customer_uid = ${uid} THEN r.owner_uid ELSE r.customer_uid END`;
}

export function assetThreads(uid: string, query?: string) {
  return Prisma.sql`
    WITH participating AS (
      SELECT id, listing_id, listing_title, CASE WHEN buyer_uid = ${uid} THEN seller_uid ELSE buyer_uid END AS peer
      FROM asset_conversations WHERE buyer_uid = ${uid} OR seller_uid = ${uid}
    ), grouped AS (
      SELECT m.conversation_id, max(m.id) AS latest,
        ${unreadSummary(Prisma.sql`m.unread AND m.sender_uid <> ${uid}`)},
        ${matchingMessageId(query)} AS matched_message_id
      FROM asset_messages m JOIN participating c ON c.id = m.conversation_id GROUP BY m.conversation_id
    )
    SELECT 'ASSET'::text AS kind, m.id, m.text, m.created_at, (m.sender_uid = ${uid}) AS sent_by_me,
      p.member_id, p.display_name, t.unread_count, t.first_unread_message_id, t.matched_message_id,
      CASE WHEN m.sender_uid = ${uid} THEN m.sender_archived ELSE m.recipient_archived END AS archived,
      NULL::int AS request_id, NULL::text AS service_name, NULL::text AS provider_name,
      c.id AS conversation_id, c.listing_id, c.listing_title,
      NULL::int AS order_id, NULL::text AS restaurant_name
    FROM grouped t JOIN asset_messages m ON m.id = t.latest JOIN participating c ON c.id = t.conversation_id
    JOIN profiles p ON p.firebase_uid = c.peer`;
}

export function foodThreads(uid: string, query?: string) {
  return Prisma.sql`
    WITH participating AS (
      SELECT id, restaurant_name, CASE WHEN buyer_uid = ${uid} THEN merchant_uid ELSE buyer_uid END AS peer
      FROM food_orders WHERE buyer_uid = ${uid} OR merchant_uid = ${uid}
    ), grouped AS (
      SELECT m.order_id, max(m.id) AS latest,
        ${unreadSummary(Prisma.sql`m.unread AND m.sender_uid <> ${uid}`)},
        ${matchingMessageId(query)} AS matched_message_id
      FROM food_messages m JOIN participating o ON o.id = m.order_id GROUP BY m.order_id
    )
    SELECT 'FOOD'::text AS kind, m.id, m.text, m.created_at, (m.sender_uid = ${uid}) AS sent_by_me,
      p.member_id, p.display_name, t.unread_count, t.first_unread_message_id, t.matched_message_id,
      CASE WHEN m.sender_uid = ${uid} THEN m.sender_archived ELSE m.recipient_archived END AS archived,
      NULL::int AS request_id, NULL::text AS service_name, NULL::text AS provider_name,
      NULL::int AS conversation_id, NULL::int AS listing_id, NULL::text AS listing_title,
      o.id AS order_id, o.restaurant_name
    FROM grouped t JOIN food_messages m ON m.id = t.latest JOIN participating o ON o.id = t.order_id
    JOIN profiles p ON p.firebase_uid = o.peer`;
}

export const threadKinds = ['FRIENDS', 'SERVICE', 'ASSET', 'FOOD'] as const;

export type ThreadRow = {
  kind: typeof threadKinds[number], id: number, text: string, created_at: Date, sent_by_me: boolean,
  first_unread_message_id: number | null, matched_message_id: number | null,
  member_id: string, display_name: string, unread_count: number, archived: boolean,
  conversation_id: number | null, listing_id: number | null, listing_title: string | null,
  order_id: number | null, restaurant_name: string | null,
  request_id: number | null, service_name: string | null, provider_name: string | null,
};

export function preview(row: ThreadRow) {
  return {
    member: { memberId: row.member_id, displayName: row.display_name },
    latestMessage: { id: row.id, text: row.text, createdAt: row.created_at, sentByMe: row.sent_by_me },
    unreadCount: row.unread_count,
  };
}
