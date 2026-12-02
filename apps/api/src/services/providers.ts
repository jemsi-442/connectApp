import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { ServiceCategory } from '@prisma/client';
import { Database } from '../database';
import { page, paging } from '../input';
import { ratingsFor, visibleIn } from './reviews';
import { coverage, providerInput } from './inputs';

const card = { id: true, name: true, category: true, marketCode: true, currency: true } as const;
const optionFields = { key: true, name: true, startingPrice: true } as const;
const profile = { ...card, owner: { select: { memberId: true } }, description: true,
  areas: { select: { name: true }, orderBy: { areaKey: 'asc' } },
  services: { select: optionFields, orderBy: { key: 'asc' } },
} as const;
type Area = ReturnType<typeof coverage>;

@Injectable()
export class ServiceProviders {
  constructor(private readonly db: Database) {}

  async browse(area: Area, category: ServiceCategory | undefined, { limit, before }: ReturnType<typeof paging>) {
    return this.db.$transaction(async tx => {
      const rows = await tx.serviceProvider.findMany({
        where: { ...visibleIn(area), category, id: { lt: before } },
        select: { ...card, services: { select: { startingPrice: true }, orderBy: { startingPrice: 'asc' }, take: 1 } },
        orderBy: { id: 'desc' }, take: limit + 1,
      });
      const { items, nextCursor } = page(rows, limit);
      const ratings = await ratingsFor(tx, items.map(row => row.id));
      return { items: items.map(({ services, ...provider }) => ({ ...provider,
        startingPrice: services[0].startingPrice, ratings: ratings.get(provider.id) })), nextCursor };
    }, { isolationLevel: 'RepeatableRead' });
  }

  async detail(id: number, area: Area) {
    return this.db.$transaction(async tx => {
      const row = await tx.serviceProvider.findFirst({ where: { id, ...visibleIn(area) }, select: profile });
      if (!row) throw new NotFoundException('Provider unavailable in this area.');
      const ratings = await ratingsFor(tx, [id]);
      return { ...row, ratings: ratings.get(id) };
    }, { isolationLevel: 'RepeatableRead' });
  }

  async mine(ownerUid: string) {
    const [row] = await this.db.$transaction([this.db.serviceProvider.findUnique({
      where: { ownerUid }, select: { ...profile, available: true },
    })], { isolationLevel: 'RepeatableRead' });
    if (!row) throw new NotFoundException('Provider profile unavailable.');
    return row;
  }

  save(ownerUid: string, { areas, services, ...input }: ReturnType<typeof providerInput>) {
    return this.db.$transaction(async tx => {
      const members = await tx.$queryRaw<{ marker: number }[]>`SELECT 1 AS marker FROM profiles WHERE firebase_uid = ${ownerUid} FOR NO KEY UPDATE`;
      if (!members.length) throw new ConflictException('Open your member profile first.');
      const [market] = await tx.$queryRaw<{ currency: string }[]>`
        SELECT currency FROM markets WHERE country_code = ${input.marketCode} AND active FOR SHARE`;
      if (!market) throw new BadRequestException('Choose an active market.');
      const existing = await tx.serviceProvider.findUnique({ where: { ownerUid }, select: { marketCode: true, currency: true } });
      if (existing && (existing.marketCode !== input.marketCode || existing.currency !== market.currency)) {
        throw new ConflictException('The provider market and currency are fixed.');
      }
      const { id } = await tx.serviceProvider.upsert({ where: { ownerUid }, select: { id: true },
        create: { ...input, currency: market.currency, ownerUid }, update: input });
      await tx.serviceArea.deleteMany({ where: { providerId: id } });
      await tx.serviceOption.deleteMany({ where: { providerId: id } });
      await tx.serviceArea.createMany({ data: areas.map(area => ({ ...area, providerId: id })) });
      await tx.serviceOption.createMany({ data: services.map(option => ({ ...option, providerId: id })) });
      return tx.serviceProvider.findUniqueOrThrow({ where: { id }, select: { ...profile, available: true } });
    });
  }
}
