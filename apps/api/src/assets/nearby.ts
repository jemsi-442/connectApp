import { Prisma } from '@prisma/client';
import { Database } from '../database';
import type { PublicListing } from './listings';
import { nearbyInput } from './inputs';
import { escapeLike } from '../input';

export async function nearbyListings(db: Database, input: ReturnType<typeof nearbyInput>) {
  const { marketCode, category, terms, area, term, latitude, longitude, radiusMeters, after, limit } = input;
  const origin = Prisma.sql`ST_SetSRID(ST_MakePoint(${longitude}::float8, ${latitude}::float8), 4326)::geography`;
  const predicates = [
    Prisma.sql`l.status = 'PUBLISHED'`,
    Prisma.sql`l.market_code = ${marketCode}`,
    Prisma.sql`ST_DWithin(l.location, ${origin}, ${radiusMeters}::float8)`,
  ];
  if (category?.length) {
    predicates.push(Prisma.sql`l.category IN (${Prisma.join(category.map(value => Prisma.sql`${value}::"AssetCategory"`))})`);
  }
  if (terms) predicates.push(Prisma.sql`l.terms = ${terms}::"AssetTerms"`);
  if (area) predicates.push(Prisma.sql`l.area ILIKE ${`%${escapeLike(area)}%`}`);
  if (term) {
    const pattern = `%${term}%`;
    predicates.push(Prisma.sql`(l.title ILIKE ${pattern} OR l.description ILIKE ${pattern})`);
  }

  const rows = await db.$queryRaw<(PublicListing & { distanceMeters: number })[]>(Prisma.sql`
    WITH matches AS (
      SELECT l.id, l.cover_id AS "coverId", l.market_code AS "marketCode",
             l.area, l.category::text, l.terms::text, l.title, l.description, l.price, l.currency,
             l.created_at AS "createdAt", l.updated_at AS "updatedAt",
             json_build_object('memberId', p.member_id, 'displayName', p.display_name) AS owner,
             round(ST_Distance(l.location, ${origin}))::int AS "distanceMeters"
      FROM asset_listings l
      JOIN markets m ON m.country_code = l.market_code AND m.active
      JOIN profiles p ON p.firebase_uid = l.owner_uid
      WHERE ${Prisma.join(predicates, ' AND ')}
    )
    SELECT * FROM matches
    ${after ? Prisma.sql`WHERE ("distanceMeters", id) > (${after.meters}::int, ${after.id}::int)` : Prisma.empty}
    ORDER BY "distanceMeters", id LIMIT ${limit + 1}
  `);
  const items = rows.slice(0, limit);
  const last = items.at(-1);
  return { items, nextCursor: rows.length > limit && last ? `${last.distanceMeters}:${last.id}` : null };
}
