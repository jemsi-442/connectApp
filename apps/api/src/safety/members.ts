import {
  BadRequestException, Body, ConflictException, Controller, Delete, Get, Header, HttpCode,
  HttpException, HttpStatus, NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { Prisma, ReportReason } from '@prisma/client';
import { Database } from '../database';
import { Fields, flag, object, page, paging, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { lockMemberPair } from './contact';

const uuid = new ParseUUIDPipe({ version: '4' });
const blockFields = { id: true, createdAt: true, target: { select: { memberId: true, displayName: true } } } as const;
const reportReceipt = { id: true, createdAt: true } as const;

async function resolveTarget(tx: Prisma.TransactionClient, ownerUid: string, memberId: string) {
  const members = await tx.$queryRaw<{ marker: number }[]>`
    SELECT 1 AS marker FROM profiles WHERE firebase_uid = ${ownerUid} FOR NO KEY UPDATE`;
  if (!members.length) throw new ConflictException('Open your profile first.');
  const target = await tx.profile.findUnique({ where: { memberId }, select: { firebaseUid: true } });
  if (!target) throw new NotFoundException('Profile unavailable.');
  if (target.firebaseUid === ownerUid) throw new BadRequestException('Choose another member.');
  return target.firebaseUid;
}

function saveBlock(tx: Prisma.TransactionClient, ownerUid: string, targetUid: string) {
  return tx.memberBlock.upsert({ where: { ownerUid_targetUid: { ownerUid, targetUid } },
    create: { ownerUid, targetUid }, update: {}, select: blockFields });
}

@Controller('me')
@UseGuards(MemberGuard)
export class MemberSafetyController {
  constructor(private readonly db: Database) {}

  @Get('blocks')
  @Header('Cache-Control', 'private, no-store')
  async blocks(@Req() req: MemberRequest, @Query() query: Fields) {
    const { limit, before } = paging(query);
    const rows = await this.db.memberBlock.findMany({ where: { ownerUid: req.uid, id: { lt: before } },
      select: blockFields, orderBy: { id: 'desc' }, take: limit + 1 });
    return page(rows, limit);
  }

  @Put('blocks/:memberId')
  @Header('Cache-Control', 'private, no-store')
  block(@Req() req: MemberRequest, @Param('memberId', uuid) memberId: string) {
    return this.db.$transaction(async tx => {
      const targetUid = await resolveTarget(tx, req.uid, memberId);
      await lockMemberPair(tx, req.uid, targetUid);
      return saveBlock(tx, req.uid, targetUid);
    });
  }

  @Delete('blocks/:memberId')
  @HttpCode(204)
  async unblock(@Req() req: MemberRequest, @Param('memberId', uuid) memberId: string) {
    await this.db.$transaction(async tx => {
      const targetUid = await resolveTarget(tx, req.uid, memberId);
      await lockMemberPair(tx, req.uid, targetUid);
      await tx.memberBlock.deleteMany({ where: { ownerUid: req.uid, targetUid } });
    });
  }

  @Put('reports/:key')
  @Header('Cache-Control', 'private, no-store')
  async report(@Req() req: MemberRequest, @Param('key', uuid) clientKey: string, @Body() body: unknown) {
    const data = object(body);
    if (typeof data.memberId !== 'string') throw new BadRequestException('Supply a member ID.');
    const memberId = await uuid.transform(data.memberId, { type: 'body' });
    const reason = Object.values(ReportReason).find(value => value === data.reason);
    if (!reason) throw new BadRequestException('Choose a report reason.');
    const details = data.details == null ? null : text(data.details, 'report details', 1000);
    const blockAlso = data.blockAlso === undefined ? false : flag(data.blockAlso, 'blockAlso');
    const reporterUid = req.uid;
    return this.db.$transaction(async tx => {
      const targetUid = await resolveTarget(tx, reporterUid, memberId);
      const prior = await tx.memberReport.findUnique({ where: { reporterUid_clientKey: { reporterUid, clientKey } },
        select: { ...reportReceipt, targetUid: true, reason: true, details: true, blockAlso: true } });
      if (prior) {
        if (prior.targetUid !== targetUid || prior.reason !== reason || prior.details !== details || prior.blockAlso !== blockAlso) {
          throw new ConflictException('This key identifies another report.');
        }
        return { id: prior.id, createdAt: prior.createdAt };
      }
      const count = await tx.memberReport.count({ where: { reporterUid, createdAt: { gt: new Date(Date.now() - 86400000) } } });
      if (count >= 5) throw new HttpException('Daily report limit reached.', HttpStatus.TOO_MANY_REQUESTS);
      if (blockAlso) {
        await lockMemberPair(tx, reporterUid, targetUid);
        await saveBlock(tx, reporterUid, targetUid);
      }
      return tx.memberReport.create({ data: { clientKey, reporterUid, targetUid, reason, details, blockAlso }, select: reportReceipt });
    });
  }
}
