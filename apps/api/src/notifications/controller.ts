import { BadRequestException, Controller, Get, Header, HttpCode, NotFoundException, Param, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Database } from '../database';
import { Fields, page, paging, positiveInt } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';

@UseGuards(MemberGuard)
@Controller('me/notifications')
export class NotificationsController {
  constructor(private readonly db: Database) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async list(@Req() req: MemberRequest, @Query() query: Fields) {
    const { before, limit } = paging(query);
    if (query.unread !== undefined && query.unread !== 'true' && query.unread !== 'false') {
      throw new BadRequestException('Use true or false for unread.');
    }
    const recipientUid = req.uid;
    const [rows, unreadCount, lastDelivery] = await this.db.$transaction([
      this.db.memberNotification.findMany({
        where: { recipientUid, delivered: true, id: { lt: before }, readAt: query.unread === 'true' ? null : undefined },
        select: { id: true, type: true, readAt: true, createdAt: true, requestId: true, reference: true,
          directMessage: { select: { id: true, sender: { select: { memberId: true } } } },
          assetMessage: { select: { id: true, conversationId: true } },
          foodMessage: { select: { id: true, orderId: true } },
          foodEvent: { select: { orderId: true, status: true } } },
        take: limit + 1, orderBy: { id: 'desc' },
      }),
      this.db.memberNotification.count({ where: { recipientUid, delivered: true, readAt: null } }),
      this.db.memberNotification.findFirst({
        where: { recipientUid, deliveryOrder: { not: null } }, orderBy: { deliveryOrder: 'desc' }, select: { id: true },
      }),
    ], { isolationLevel: 'RepeatableRead' });
    const items = rows.map(({ directMessage, assetMessage, foodMessage, foodEvent, requestId, reference, ...entry }) => {
      if (directMessage) return { ...entry, messageId: directMessage.id, memberId: directMessage.sender.memberId };
      if (assetMessage) return { ...entry, messageId: assetMessage.id, conversationId: assetMessage.conversationId };
      if (foodMessage) return { ...entry, messageId: foodMessage.id, orderId: foodMessage.orderId };
      if (foodEvent) return { ...entry, ...foodEvent };
      const service = { ...entry, requestId };
      switch (entry.type) {
        case 'SERVICE_MESSAGE_RECEIVED': return { ...service, messageId: reference };
        case 'SERVICE_VISIT_PROPOSED':
        case 'SERVICE_VISIT_CONFIRMED': return { ...service, revision: reference };
        case 'SERVICE_REVIEW_RECEIVED': return { ...service, reviewId: reference };
        default: return service;
      }
    });
    return { ...page(items, limit), unreadCount, readThroughId: lastDelivery?.id ?? null };
  }

  @Put(':id/read-through')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async markAllRead(@Req() req: MemberRequest, @Param('id') id: string) {
    const notificationId = positiveInt(id, 'notification id');
    await this.db.$transaction(async tx => {
      // Serialize overlapping bulk updates for this member. Other members can proceed independently.
      const [boundary] = await tx.$queryRaw<{ delivery_order: bigint }[]>`
        SELECT n.delivery_order FROM member_notifications n JOIN profiles p ON p.firebase_uid = n.recipient_uid
        WHERE n.id = ${notificationId} AND n.recipient_uid = ${req.uid} AND n.delivered
        FOR NO KEY UPDATE OF p`;
      if (!boundary) throw new NotFoundException('Notification unavailable.');
      await tx.$executeRaw`
        UPDATE member_notifications SET read_at = statement_timestamp() AT TIME ZONE 'UTC'
        WHERE recipient_uid = ${req.uid} AND delivery_order <= ${boundary.delivery_order} AND read_at IS NULL`;
    });
  }

  @Put(':id/read')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async markRead(@Req() req: MemberRequest, @Param('id') id: string) {
    const notificationId = positiveInt(id, 'notification id');
    const count = await this.db.$executeRaw`
      UPDATE member_notifications SET read_at = COALESCE(read_at, clock_timestamp() AT TIME ZONE 'UTC')
      WHERE recipient_uid = ${req.uid} AND delivered AND id = ${notificationId}`;
    if (count === 0) throw new NotFoundException('Notification unavailable.');
  }
}
