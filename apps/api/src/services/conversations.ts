import {
  BadRequestException, Body, ConflictException, Controller, Get, Header, HttpCode,
  NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { ServiceMessage } from '@prisma/client';
import { reviewFields } from './reviews';
import { recordServiceContact } from '../notifications/service-events';
import { Database } from '../database';
import { Fields, object, page, paging, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';

import { lockMessageSender, messageTime } from '../message-limit';
import { lockParticipant } from './participants';

const messageFields = { id: true, text: true, createdAt: true, senderUid: true } as const;


function presentMessage(message: Pick<ServiceMessage, keyof typeof messageFields>, customerUid: string) {
  const { senderUid, ...content } = message;
  return { ...content, senderRole: senderUid === customerUid ? 'CUSTOMER' : 'PROVIDER' };
}

@Controller('me/services/conversations')
@UseGuards(MemberGuard)
export class ServiceConversationsController {
  constructor(private readonly db: Database) {}

  @Get(':id')
  @Header('Cache-Control', 'private, no-store')
  async read(@Req() req: MemberRequest, @Param('id') id: string, @Query() query: Fields) {
    const requestId = positiveInt(id, 'request id');
    const { before, limit } = paging(query);
    const after = query.after === undefined ? undefined : query.after === '0' ? 0 : positiveInt(query.after, 'after');
    if (after !== undefined && before !== undefined) {
      throw new BadRequestException('Choose one cursor direction per request.');
    }
    const [thread] = await this.db.$transaction([this.db.serviceRequest.findFirst({
      where: { id: requestId, OR: [{ customerUid: req.uid }, { provider: { ownerUid: req.uid } }] },
      select: { id: true, customerUid: true, customer: { select: { memberId: true } },
        provider: { select: { owner: { select: { memberId: true } } } }, providerId: true, providerName: true, serviceName: true,
        title: true, description: true, preferredTime: true, status: true, createdAt: true,
        completedAt: true, workSummary: true, review: { select: reviewFields },
        visitProposals: { orderBy: { revision: 'desc' }, take: 2 },
        messages: { select: messageFields, where: { id: { lt: before, gt: after } },
          orderBy: { id: after === undefined ? 'desc' : 'asc' }, take: limit + 1 } },
    })], { isolationLevel: 'RepeatableRead' });
    if (!thread) throw new NotFoundException('Service conversation unavailable.');
    const { messages, customerUid, customer, provider, ...request } = thread;
    const otherMemberId = customerUid === req.uid ? provider.owner.memberId : customer.memberId;
    return { request, otherMemberId, viewerRole: customerUid === req.uid ? 'CUSTOMER' : 'PROVIDER',
      ...page(messages.map(message => presentMessage(message, customerUid)), limit) };
  }

  @Put(':id/read/:messageId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async markRead(@Req() req: MemberRequest, @Param('id') id: string, @Param('messageId') rawMessageId: string) {
    const requestId = positiveInt(id, 'request id');
    const messageId = positiveInt(rawMessageId, 'message id');
    await this.db.$transaction(async tx => {
      await lockParticipant(tx, requestId, req.uid);
      const anchor = await tx.serviceMessage.findFirst({ where: { id: messageId, requestId }, select: { id: true } });
      if (!anchor) throw new NotFoundException('Message unavailable.');
      await tx.serviceMessage.updateMany({
        where: { requestId, senderUid: { not: req.uid }, id: { lte: messageId }, unread: true }, data: { unread: false },
      });
    });
  }

  @Put(':id/messages/:key')
  @Header('Cache-Control', 'private, no-store')
  send(@Req() req: MemberRequest, @Param('id') id: string,
       @Param('key', new ParseUUIDPipe({ version: '4' })) clientKey: string, @Body() body: unknown) {
    const requestId = positiveInt(id, 'request id');
    const content = text(object(body).text, 'message', 2000);
    const senderUid = req.uid;
    return this.db.$transaction(async tx => {
      const customerUid = await lockParticipant(tx, requestId, senderUid);

      const saved = await tx.serviceMessage.findUnique({
        where: { requestId_senderUid_clientKey: { requestId, senderUid, clientKey } }, select: messageFields,
      });
      if (saved) {
        if (saved.text !== content) throw new ConflictException('This key already identifies a different message.');
        return presentMessage(saved, customerUid);
      }

      await lockMessageSender(tx, senderUid);
      const createdAt = await messageTime(tx, senderUid);
      const message = await tx.serviceMessage.create({ data: {
        requestId, senderUid, clientKey, text: content, createdAt,
      }, select: messageFields });
      await recordServiceContact(tx, requestId, senderUid, 'SERVICE_MESSAGE_RECEIVED', message.id, message.createdAt);
      return presentMessage(message, customerUid);
    }, { isolationLevel: 'ReadCommitted' });
  }
}
