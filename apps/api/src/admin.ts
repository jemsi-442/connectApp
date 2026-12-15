import {
  BadRequestException, Body, ConflictException, Controller, ForbiddenException, Get, Header,
  NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { Database } from './database';
import { Fields, flag, market, object, page, paging, text } from './input';
import { AdminGuard, Administrators, MemberGuard, MemberRequest } from './member-guard';

const accessFields = { memberId: true, displayName: true, suspended: true, moderatorOverride: true } as const;

@Controller('admin')
@UseGuards(MemberGuard, AdminGuard)
export class AdminController {
  constructor(private readonly db: Database, private readonly admins: Administrators) {}

  @Get('members/:id')
  @Header('Cache-Control', 'private, no-store')
  async member(@Param('id', ParseUUIDPipe) memberId: string) {
    const member = await this.db.profile.findUnique({ where: { memberId }, select: accessFields });
    if (!member) throw new NotFoundException('Member not found.');
    return member;
  }

  @Put('members/:id/moderator')
  moderator(@Req() req: MemberRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: unknown) {
    return this.changeMember(req.uid, id, 'moderatorOverride', flag(object(body).enabled, 'enabled'));
  }

  @Put('members/:id/suspension')
  suspension(@Req() req: MemberRequest, @Param('id', ParseUUIDPipe) id: string, @Body() body: unknown) {
    return this.changeMember(req.uid, id, 'suspended', flag(object(body).enabled, 'enabled'));
  }

  private changeMember(actorUid: string, memberId: string, field: 'moderatorOverride' | 'suspended', enabled: boolean) {
    return this.db.$transaction(async tx => {
      const [row] = await tx.$queryRaw<{ firebase_uid: string; suspended: boolean; moderator_override: boolean | null }[]>
        `SELECT firebase_uid, suspended, moderator_override FROM profiles WHERE member_id = ${memberId}::uuid FOR UPDATE`;
      if (!row) throw new NotFoundException('Member not found.');
      if (this.admins.includes(row.firebase_uid)) throw new ForbiddenException('Administrator accounts are protected.');
      const previous = field === 'suspended' ? row.suspended : row.moderator_override;
      if (previous === enabled) {
        return tx.profile.findUniqueOrThrow({ where: { memberId }, select: accessFields });
      }
      const member = await tx.profile.update({ where: { memberId }, data: { [field]: enabled }, select: accessFields });
      await tx.adminAction.create({ data: { actorUid, target: member.memberId, previous, enabled,
        action: field === 'suspended' ? 'ACCOUNT_SUSPENSION' : 'MODERATOR_ACCESS' } });
      return member;
    });
  }

  @Put('markets/:code')
  activateMarket(@Req() req: MemberRequest, @Param('code') code: string, @Body() body: unknown) {
    const countryCode = market(code);
    const values = object(body);
    const name = text(values.name, 'market name', 100);
    if (typeof values.currency !== 'string' || !/^[A-Za-z]{3}$/.test(values.currency)) {
      throw new BadRequestException('Supply a three-letter currency code.');
    }
    const currency = values.currency.toUpperCase();
    return this.db.$transaction(async tx => {
      const created = await tx.market.createMany({ data: [{ countryCode, name, currency, active: true }], skipDuplicates: true });
      const current = await tx.market.findUniqueOrThrow({ where: { countryCode } });
      if (name !== current.name || currency !== current.currency) throw new ConflictException('Market details already exist.');
      const activated = created.count || (await tx.market.updateMany({ where: { countryCode, active: false }, data: { active: true } })).count;
      if (activated) await tx.adminAction.create({ data: { actorUid: req.uid, target: countryCode, action: 'MARKET_ACTIVATION',
        previous: created.count ? null : false, enabled: true } });
      return { ...current, active: true };
    });
  }

  @Get('audit')
  @Header('Cache-Control', 'private, no-store')
  async audit(@Query() query: Fields) {
    const { before, limit } = paging(query);
    return page(await this.db.adminAction.findMany({ where: { id: { lt: before } },
      orderBy: { id: 'desc' }, take: limit + 1 }), limit);
  }
}
