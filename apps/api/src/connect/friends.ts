import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Database } from '../database';
import { page, paging } from '../input';
import { friendsInput } from './profile-input';

const card = {
  member: { select: { memberId: true, displayName: true } }, marketCode: true, area: true,
  occupation: true, birthDate: true, interests: true,
} as const;
const detail = { ...card, about: true, skills: true } as const;
const own = { ...detail, discoverable: true } as const;

function ageOn(date: Date, today: Date) {
  const beforeBirthday = today.getUTCMonth() < date.getUTCMonth() ||
    (today.getUTCMonth() === date.getUTCMonth() && today.getUTCDate() < date.getUTCDate());
  return today.getUTCFullYear() - date.getUTCFullYear() - Number(beforeBirthday);
}

type Card = Prisma.FriendsProfileGetPayload<{ select: typeof card }>;
function present<T extends Card>({ member, birthDate, ...fields }: T, today: Date) {
  return { ...member, ...fields, age: birthDate ? ageOn(birthDate, today) : null };
}

type OwnProfile = Prisma.FriendsProfileGetPayload<{ select: typeof own }>;
function presentOwn({ member, birthDate, ...fields }: OwnProfile) {
  return { ...member, ...fields, birthDate: birthDate?.toISOString().slice(0, 10) ?? null };
}

async function discoveryScope(tx: Prisma.TransactionClient, ownerUid: string) {
  const viewer = await tx.friendsProfile.findFirst({
    where: { ownerUid, discoverable: true, market: { active: true } }, select: { marketCode: true, areaKey: true },
  });
  if (!viewer) throw new ForbiddenException('Enable your Friends profile in an active market to discover people.');
  return {
    ...viewer, discoverable: true, ownerUid: { not: ownerUid },
    member: { blocks: { none: { targetUid: ownerUid } }, blockedBy: { none: { ownerUid } } },
  };
}

@Injectable()
export class Friends {
  constructor(private readonly db: Database) {}

  async mine(ownerUid: string) {
    const row = await this.db.friendsProfile.findUnique({ where: { ownerUid }, select: own });
    if (!row) throw new NotFoundException('Friends profile unavailable.');
    return presentOwn(row);
  }

  save(ownerUid: string, input: ReturnType<typeof friendsInput>) {
    return this.db.$transaction(async tx => {
      const members = await tx.$queryRaw<{ found: number }[]>`
        SELECT 1 AS found FROM profiles WHERE firebase_uid = ${ownerUid} FOR NO KEY UPDATE`;
      if (!members.length) throw new ConflictException('Open your member profile first.');
      const markets = await tx.$queryRaw<{ active: boolean }[]>`
        SELECT active FROM markets WHERE country_code = ${input.marketCode} FOR SHARE`;
      if (!markets.length || (input.discoverable && !markets[0].active)) {
        throw new BadRequestException('Choose an active market for discovery.');
      }
      const row = await tx.friendsProfile.upsert({ where: { ownerUid }, create: { ownerUid, ...input }, update: input, select: own });
      return presentOwn(row);
    });
  }

  async remove(ownerUid: string) {
    await this.db.friendsProfile.deleteMany({ where: { ownerUid } });
  }

  browse(ownerUid: string, interestKey: string | undefined, { before, limit }: ReturnType<typeof paging>) {
    return this.db.$transaction(async tx => {
      const scope = await discoveryScope(tx, ownerUid);
      const rows = await tx.friendsProfile.findMany({
        where: { ...scope, id: { lt: before }, interestKeys: interestKey ? { has: interestKey } : undefined },
        select: { ...card, id: true }, orderBy: { id: 'desc' }, take: limit + 1,
      });
      const { items, nextCursor } = page(rows, limit);
      const today = new Date();
      return { items: items.map(({ id, ...profile }) => present(profile, today)), nextCursor };
    }, { isolationLevel: 'RepeatableRead' });
  }

  profile(ownerUid: string, memberId: string) {
    return this.db.$transaction(async tx => {
      const scope = await discoveryScope(tx, ownerUid);
      const row = await tx.friendsProfile.findFirst({
        where: { ...scope, member: { ...scope.member, memberId } }, select: detail,
      });
      if (!row) throw new NotFoundException('Friends profile unavailable.');
      return present(row, new Date());
    }, { isolationLevel: 'RepeatableRead' });
  }
}
