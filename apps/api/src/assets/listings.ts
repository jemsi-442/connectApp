import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Database } from '../database';
import { filters, listingInput, nearbyInput } from './inputs';
import { escapeLike, page, paging } from '../input';

import { nearbyListings } from './nearby';

export const publicFields = {
  id: true, coverId: true, marketCode: true, area: true, category: true, terms: true, title: true,
  description: true, price: true, currency: true, createdAt: true, updatedAt: true,
  owner: { select: { memberId: true, displayName: true } },
} satisfies Prisma.AssetListingSelect;

export type PublicListing = Prisma.AssetListingGetPayload<{ select: typeof publicFields }>;

const ownerFields = { ...publicFields, latitude: true, longitude: true, clientKey: true, status: true } as const;

export const published = {
  status: 'PUBLISHED', market: { active: true },
} satisfies Prisma.AssetListingWhereInput;

type Page = ReturnType<typeof paging>;

@Injectable()
export class Listings {
  constructor(private readonly db: Database) {}

  async browse({ marketCode, category, terms, area, term }: ReturnType<typeof filters>, { limit, before }: Page) {
    const rows = await this.db.assetListing.findMany({
      where: {
        ...published, marketCode, terms, id: { lt: before },
        category: category === undefined ? undefined : { in: category },
        area: area === undefined ? undefined : { contains: escapeLike(area), mode: 'insensitive' },
        OR: term === undefined ? undefined : [
          { title: { contains: term, mode: 'insensitive' } },
          { description: { contains: term, mode: 'insensitive' } },
        ],
      },
      orderBy: { id: 'desc' }, take: limit + 1, select: publicFields,
    });
    return page(rows, limit);
  }

  nearby(input: ReturnType<typeof nearbyInput>) {
    return nearbyListings(this.db, input);
  }

  async detail(id: number) {
    const listing = await this.db.assetListing.findFirst({ where: { id, ...published }, select: publicFields });
    if (!listing) throw new NotFoundException('Listing unavailable.');
    return listing;
  }

  async mine(ownerUid: string, { limit, before }: Page) {
    const rows = await this.db.assetListing.findMany({
      where: { ownerUid, id: { lt: before } },
      orderBy: { id: 'desc' }, take: limit + 1, select: ownerFields,
    });
    return page(rows, limit);
  }

  async checkOwnerCover(ownerUid: string, clientKey: string, coverId: string) {
    const listing = await this.db.assetListing.findFirst({
      where: { ownerUid, clientKey, coverId }, select: { id: true },
    });
    if (!listing) throw new NotFoundException();
  }

  save(ownerUid: string, clientKey: string, input: ReturnType<typeof listingInput>, coverId?: string | null) {
    return this.db.$transaction(async tx => {
      // Concurrent submissions with the same owner and key must return one listing.
      const profile = await tx.$queryRaw<{ firebase_uid: string }[]>
        `SELECT firebase_uid FROM profiles WHERE firebase_uid = ${ownerUid} FOR UPDATE`;
      if (!profile.length) throw new ConflictException('Create your profile before adding a listing.');
      const market = await tx.market.findFirst({
        where: { countryCode: input.marketCode, active: true }, select: { currency: true },
      });
      if (!market) throw new BadRequestException('Choose an active market.');
      const where = { ownerUid_clientKey: { ownerUid, clientKey } };
      const data = { ...input, coverId, currency: market.currency };
      // A text-only edit from an older client can relocate a listing.
      if (input.latitude === undefined) {
        const previous = await tx.assetListing.findUnique({
          where, select: { area: true, marketCode: true },
        });
        if (previous && (previous.area !== input.area || previous.marketCode !== input.marketCode)) {
          data.latitude = null;
          data.longitude = null;
        }
      }
      return tx.assetListing.upsert({
        where,
        create: { ...data, ownerUid, clientKey }, update: data, select: ownerFields,
      });
    });
  }

  async remove(ownerUid: string, clientKey: string) {
    await this.db.assetListing.deleteMany({ where: { ownerUid, clientKey } });
  }
}
