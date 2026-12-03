import { ConflictException, Controller, Get, Header, NotFoundException, Param, Put, Req, UseGuards } from '@nestjs/common';
import { FoodOrderStatus, FoodSandboxPayment, Prisma } from '@prisma/client';
import { randomUUID } from 'node:crypto';
import { Database } from '../database';
import { positiveInt } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';

type Order = { total: Prisma.Decimal, currency: string, status: FoodOrderStatus };

function closed(order: Order) {
  return order.status === 'REJECTED' || order.status === 'DELIVERED';
}

function receipt(order: Order, payment: FoodSandboxPayment) {
  const unpaidStatus = closed(order) ? 'VOID' : 'PENDING';
  return { mode: 'sandbox', status: payment.confirmedAt ? 'CONFIRMED' : unpaidStatus,
    amount: order.total, currency: order.currency, ...payment };
}

@Controller('me/food/orders/:id/sandbox-payment')
@UseGuards(MemberGuard)
export class SandboxPaymentsController {
  constructor(private readonly db: Database) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async read(@Req() req: MemberRequest, @Param('id') id: string) {
    const order = await this.db.foodOrder.findFirst({
      where: { id: positiveInt(id, 'order id'), buyerUid: req.uid },
      select: { total: true, currency: true, status: true, sandboxPayment: true },
    });
    if (!order?.sandboxPayment) throw new NotFoundException('Sandbox payment unavailable.');
    return receipt(order, order.sandboxPayment);
  }

  @Put()
  @Header('Cache-Control', 'private, no-store')
  start(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.update(req.uid, positiveInt(id, 'order id'), 'start');
  }

  @Put('confirmation')
  @Header('Cache-Control', 'private, no-store')
  confirm(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.update(req.uid, positiveInt(id, 'order id'), 'confirm');
  }

  private update(buyerUid: string, orderId: number, action: 'start' | 'confirm') {
    return this.db.$transaction(async tx => {
      // Fulfilment updates take the same row lock. Recheck eligibility after a concurrent retry or rejection.
      const [order] = await tx.$queryRaw<Order[]>`
        SELECT total, currency, status::text FROM food_orders
        WHERE id = ${orderId} AND buyer_uid = ${buyerUid} FOR UPDATE`;
      if (!order) throw new NotFoundException('Order unavailable.');
      const prior = await tx.foodSandboxPayment.findUnique({ where: { orderId } });
      if (prior && (action === 'start' || prior.confirmedAt)) return receipt(order, prior);
      if (action === 'confirm' && !prior) throw new NotFoundException('Sandbox payment unavailable.');
      if (order.currency !== 'TZS' || closed(order)) {
        throw new ConflictException('Sandbox payments require an active TZS order.');
      }
      const payment = action === 'start'
        ? await tx.foodSandboxPayment.create({ data: { orderId, reference: randomUUID() } })
        : await tx.foodSandboxPayment.update({ where: { orderId }, data: { confirmedAt: new Date() } });
      return receipt(order, payment);
    }, { isolationLevel: 'ReadCommitted' });
  }
}
