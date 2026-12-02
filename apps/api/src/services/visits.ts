import { BadRequestException, Body, ConflictException, Controller, Header, Param, Put, Req, UseGuards } from '@nestjs/common';
import { recordServiceContact } from '../notifications/service-events';
import { Database } from '../database';
import { object, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { lockParticipant } from './participants';

function proposalInput(body: unknown) {
  const data = object(body);
  const stamp = data.startsAt;
  if (typeof stamp !== 'string' || !/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d{3})?Z$/.test(stamp)) {
    throw new BadRequestException('Supply startsAt as a UTC timestamp ending in Z.');
  }
  const startsAt = new Date(stamp);
  if (!Number.isFinite(startsAt.getTime()) || startsAt.toISOString() !== stamp.replace(/(\d\d:\d\d:\d\d)Z$/, '$1.000Z')) {
    throw new BadRequestException('Supply a valid calendar date and time.');
  }
  const zone = text(data.timeZone, 'service location time zone', 100);
  if (zone !== 'UTC' && !zone.includes('/')) throw new BadRequestException('Supply an IANA time zone or UTC.');
  let timeZone: string;
  try {
    timeZone = new Intl.DateTimeFormat('en', { timeZone: zone }).resolvedOptions().timeZone;
  } catch {
    throw new BadRequestException('Unknown service location time zone.');
  }
  return { startsAt, timeZone, note: data.note == null ? null : text(data.note, 'visit note', 500) };
}

@Controller('me/services/conversations/:id/visit-proposals')
@UseGuards(MemberGuard)
export class ServiceVisitsController {
  constructor(private readonly db: Database) {}

  @Put(':revision')
  @Header('Cache-Control', 'private, no-store')
  propose(@Req() req: MemberRequest, @Param('id') id: string, @Param('revision') version: string, @Body() body: unknown) {
    const requestId = positiveInt(id, 'request id');
    const revision = positiveInt(version, 'proposal revision');
    const input = proposalInput(body);
    return this.db.$transaction(async tx => {
      const customerUid = await lockParticipant(tx, requestId, req.uid);
      const proposedBy = customerUid === req.uid ? 'CUSTOMER' : 'PROVIDER';
      const saved = await tx.visitProposal.findUnique({ where: { requestId_revision: { requestId, revision } } });
      if (saved) {
        if (proposedBy === saved.proposedBy && +saved.startsAt === +input.startsAt &&
            input.timeZone === saved.timeZone && input.note === saved.note) return saved;
        throw new ConflictException('This revision already identifies a different proposal.');
      }
      const latest = await tx.visitProposal.findFirst({ where: { requestId }, orderBy: { revision: 'desc' } });
      if (latest?.confirmedAt) throw new ConflictException('This visit has already been confirmed.');
      if (revision !== (latest?.revision ?? 0) + 1) throw new ConflictException('Refresh the current visit proposal.');
      if (!latest && proposedBy !== 'PROVIDER') throw new ConflictException('The provider proposes the first visit.');
      if (latest && latest.timeZone !== input.timeZone) throw new ConflictException('Use the service location time zone.');
      if (input.startsAt.getTime() <= Date.now()) throw new ConflictException('Choose a future visit time.');

      const proposal = await tx.visitProposal.create({ data: { requestId, revision, proposedBy, ...input } });
      await tx.serviceRequest.update({ where: { id: requestId },
        data: { status: proposedBy === 'PROVIDER' ? 'AWAITING_CUSTOMER' : 'AWAITING_PROVIDER' } });
      await recordServiceContact(tx, requestId, req.uid, 'SERVICE_VISIT_PROPOSED', revision);
      return proposal;
    });
  }

  @Put(':revision/confirmation')
  @Header('Cache-Control', 'private, no-store')
  confirm(@Req() req: MemberRequest, @Param('id') id: string, @Param('revision') version: string, @Body() body: unknown) {
    const requestId = positiveInt(id, 'request id');
    const revision = positiveInt(version, 'proposal revision');
    const { note } = object(body ?? {});
    const confirmationNote = note == null ? null : text(note, 'confirmation note', 500);
    return this.db.$transaction(async tx => {
      const customerUid = await lockParticipant(tx, requestId, req.uid);
      const role = customerUid === req.uid ? 'CUSTOMER' : 'PROVIDER';
      const latest = await tx.visitProposal.findFirst({ where: { requestId }, orderBy: { revision: 'desc' } });
      if (latest?.revision !== revision) throw new ConflictException('Only the current proposal can be confirmed.');
      if (latest.proposedBy === role) throw new ConflictException('The other participant must confirm the proposal.');
      if (latest.confirmedAt) {
        if (latest.confirmationNote === confirmationNote) return latest;
        throw new ConflictException('This visit already has a confirmation.');
      }
      const confirmedAt = new Date();
      if (latest.startsAt <= confirmedAt) throw new ConflictException('The proposed visit time has passed.');
      const confirmed = await tx.visitProposal.update({ where: { requestId_revision: { requestId, revision } },
        data: { confirmedAt, confirmationNote } });
      await tx.serviceRequest.update({ where: { id: requestId }, data: { status: 'VISIT_CONFIRMED' } });
      await recordServiceContact(tx, requestId, req.uid, 'SERVICE_VISIT_CONFIRMED', revision, confirmedAt);
      return confirmed;
    });
  }
}
