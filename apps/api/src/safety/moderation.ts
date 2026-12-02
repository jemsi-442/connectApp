import {
  BadRequestException, Body, CanActivate, ConflictException, Controller, ExecutionContext, ForbiddenException,
  Get, Header, Injectable, NotFoundException, Param, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { ReportStatus } from '@prisma/client';
import { Database } from '../database';
import { Fields, object, page, paging, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';

@Injectable()
export class ModeratorGuard implements CanActivate {
  canActivate(context: ExecutionContext) {
    if (!context.switchToHttp().getRequest<MemberRequest>().moderator) throw new ForbiddenException();
    return true;
  }
}

const member = { select: { memberId: true, displayName: true } } as const;
const fields = { id: true, createdAt: true, status: true, reason: true, reporter: member, target: member } as const;
const detail = { ...fields, details: true, decisionNote: true, reviewedAt: true } as const;

function reviewable(uid: string) {
  return { reporterUid: { not: uid }, targetUid: { not: uid } };
}

@Controller('moderation/reports')
@UseGuards(MemberGuard, ModeratorGuard)
export class ModerationController {
  constructor(private readonly db: Database) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async list(@Req() req: MemberRequest, @Query() query: Fields) {
    const { before, limit } = paging(query);
    const status = Object.values(ReportStatus).find(value => value === (query.status ?? 'OPEN'));
    if (!status) throw new BadRequestException('Choose a valid report status.');
    const rows = await this.db.memberReport.findMany({ where: { ...reviewable(req.uid), status, id: { lt: before } },
      select: fields, orderBy: { id: 'desc' }, take: limit + 1 });
    return page(rows, limit);
  }

  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  async read(@Req() req: MemberRequest, @Param('id') id: string) {
    const report = await this.db.memberReport.findFirst({ where: { ...reviewable(req.uid), id: positiveInt(id, 'report id') }, select: detail });
    if (!report) throw new NotFoundException('Report unavailable.');
    return report;
  }

  @Put(':id/decision')
  @Header('Cache-Control', 'private, no-store')
  decide(@Req() req: MemberRequest, @Param('id') rawId: string, @Body() body: unknown) {
    const id = positiveInt(rawId, 'report id');
    const { status, note } = object(body);
    if (status !== 'RESOLVED' && status !== 'DISMISSED') throw new BadRequestException('Choose RESOLVED or DISMISSED.');
    const decisionNote = text(note, 'decision note', 1000);
    return this.db.$transaction(async tx => {
      const where = { ...reviewable(req.uid), id };
      await tx.memberReport.updateMany({ where: { ...where, status: 'OPEN' },
        data: { status, decisionNote, reviewerUid: req.uid, reviewedAt: new Date() } });
      const row = await tx.memberReport.findFirst({ where, select: { ...detail, reviewerUid: true } });
      if (!row) throw new NotFoundException('Report unavailable.');
      const { reviewerUid, ...report } = row;
      if (reviewerUid !== req.uid || report.status !== status || report.decisionNote !== decisionNote) {
        throw new ConflictException('This report already has a decision.');
      }
      return report;
    });
  }
}
