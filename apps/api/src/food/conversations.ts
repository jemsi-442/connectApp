import { BadRequestException, Body, ConflictException, Controller, Get, Header, HttpCode, NotFoundException, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { FoodMessage } from '@prisma/client';
import { Database } from '../database';
import { Fields, object, page, paging, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { lockMessageSender, messageTime } from '../message-limit';
import { requireContact } from '../safety/contact';

const memberFields = { memberId: true, displayName: true } as const;
const messageFields = { id: true, createdAt: true, text: true, senderUid: true } as const;

function participant(orderId: number, uid: string) {
  return { id: orderId, OR: [
    { buyerUid: uid, merchantUid: { not: uid } },
    { merchantUid: uid, buyerUid: { not: uid } },
  ] };
}

function present({ senderUid, ...message }: Pick<FoodMessage, keyof typeof messageFields>, uid: string) {
  return { ...message, sentByMe: senderUid === uid };
}

@Controller('me/food/conversations')
@UseGuards(MemberGuard)
export class FoodConversationsController {
  constructor(private readonly db: Database) {}

  @Get(':orderId')
  @Header('Cache-Control', 'private, no-store')
  async history(@Req() req: MemberRequest, @Param('orderId') id: string, @Query() query: Fields) {
    const orderId = positiveInt(id, 'order id');
    const { before, limit } = paging(query);
    const after = query.after === undefined ? undefined : query.after === '0' ? 0 : positiveInt(query.after, 'after');
    if (before !== undefined && after !== undefined) throw new BadRequestException('Choose one cursor direction.');
    const [order] = await this.db.$transaction([this.db.foodOrder.findFirst({
      where: participant(orderId, req.uid),
      select: {
        restaurantName: true, status: true, buyerUid: true, buyer: { select: memberFields }, merchant: { select: memberFields },
        messages: { where: { id: { lt: before, gt: after } }, select: messageFields,
          orderBy: { id: after === undefined ? 'desc' : 'asc' }, take: limit + 1 },
      },
    })], { isolationLevel: 'RepeatableRead' });
    if (!order) throw new NotFoundException('Order conversation unavailable.');
    const isBuyer = order.buyerUid === req.uid;
    return { orderId, restaurantName: order.restaurantName, status: order.status, viewerRole: isBuyer ? 'BUYER' : 'MERCHANT',
      member: isBuyer ? order.merchant : order.buyer, ...page(order.messages.map(row => present(row, req.uid)), limit) };
  }

  @Put(':orderId/messages/:key')
  @Header('Cache-Control', 'private, no-store')
  send(@Req() req: MemberRequest, @Param('orderId') id: string, @Param('key', new ParseUUIDPipe({ version: '4' })) clientKey: string,
       @Body() body: unknown) {
    const orderId = positiveInt(id, 'order id');
    const content = text(object(body).text, 'message', 2000);
    const senderUid = req.uid;
    return this.db.$transaction(async tx => {
      await lockMessageSender(tx, senderUid);
      const order = await tx.foodOrder.findFirst({ where: participant(orderId, senderUid), select: { buyerUid: true, merchantUid: true } });
      if (!order) throw new NotFoundException('Order conversation unavailable.');
      const saved = await tx.foodMessage.findUnique({
        where: { orderId_senderUid_clientKey: { orderId, senderUid, clientKey } }, select: messageFields,
      });
      if (saved) {
        if (saved.text !== content) throw new ConflictException('This key already identifies a different message.');
        return present(saved, senderUid);
      }
      const recipientUid = senderUid === order.buyerUid ? order.merchantUid : order.buyerUid;
      await requireContact(tx, senderUid, recipientUid);
      const createdAt = await messageTime(tx, senderUid);
      const message = await tx.foodMessage.create({ data: {
        orderId, senderUid, clientKey, createdAt, text: content,
        notification: { create: { type: 'FOOD_MESSAGE_RECEIVED', recipientUid, createdAt } },
      }, select: messageFields });
      return present(message, senderUid);
    }, { isolationLevel: 'ReadCommitted' });
  }

  @Put(':orderId/read/:messageId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async read(@Req() req: MemberRequest, @Param('orderId') id: string, @Param('messageId') rawMessageId: string) {
    const orderId = positiveInt(id, 'order id');
    const messageId = positiveInt(rawMessageId, 'message id');
    await this.db.$transaction(async tx => {
      const anchor = await tx.foodMessage.findFirst({
        where: { id: messageId, order: participant(orderId, req.uid) }, select: { id: true },
      });
      if (!anchor) throw new NotFoundException('Message unavailable.');
      await tx.foodMessage.updateMany({ where: { orderId, senderUid: { not: req.uid }, id: { lte: messageId }, unread: true },
        data: { unread: false } });
    });
  }
}
