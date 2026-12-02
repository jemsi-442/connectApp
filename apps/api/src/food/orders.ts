import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { FoodOrderStatus, Prisma } from '@prisma/client';
import { createHash } from 'node:crypto';
import { requireContact } from '../safety/contact';
import { Database } from '../database';
import { page } from '../input';
import { priceBasket } from './catalog';
import { orderHistoryInput, orderQueueInput, orderInput, orderListInput, serviceArea } from './inputs';

const summary = {
  id: true, restaurantId: true, restaurantName: true, marketCode: true, area: true,
  currency: true, subtotal: true, deliveryFee: true, total: true, status: true, createdAt: true,
} as const;
const receipt = {
  ...summary, deliveryAddress: true, buyer: { select: { memberId: true } }, merchant: { select: { memberId: true } },
  items: { orderBy: { itemId: 'asc' },
    select: { itemId: true, name: true, quantity: true, unitPrice: true, lineTotal: true } },
} as const;
type Participant = { buyerUid: string } | { merchantUid: string };
type Checkout = ReturnType<typeof orderInput>;

const nextStatuses: Record<FoodOrderStatus, FoodOrderStatus[]> = {
  PLACED: ['CONFIRMED', 'REJECTED'],
  CONFIRMED: ['PREPARING'],
  PREPARING: ['OUT_FOR_DELIVERY'],
  OUT_FOR_DELIVERY: ['DELIVERED'],
  REJECTED: [],
  DELIVERED: [],
};
const activeStatuses = Object.values(FoodOrderStatus).filter(status => nextStatuses[status].length > 0);

function fulfilmentActions(participant: Participant, status: FoodOrderStatus) {
  return 'merchantUid' in participant ? { allowedNextStatuses: nextStatuses[status] } : {};
}

async function readTracking(db: Prisma.TransactionClient, participant: Participant, id: number) {
  const history = await db.foodOrderEvent.findMany({
    where: { orderId: id, order: participant },
    select: { status: true, occurredAt: true }, orderBy: { id: 'asc' },
  });
  const latest = history.at(-1);
  if (!latest) throw new NotFoundException('Order unavailable.');
  return { orderId: id, status: latest.status, history, ...fulfilmentActions(participant, latest.status) };
}

function fingerprint(input: Checkout) {
  const items = [...input.quantities].sort(([a], [b]) => a - b);
  const canonical = [input.restaurantId, input.marketCode, input.areaKey, input.deliveryAddress,
    input.currency, input.expectedTotal.toString(), items];
  return createHash('sha256').update(JSON.stringify(canonical)).digest('hex');
}

@Injectable()
export class FoodOrders {
  constructor(private readonly db: Database) {}

  place(buyerUid: string, clientKey: string, input: Checkout) {
    const requestHash = fingerprint(input);
    return this.db.$transaction(async tx => {
      // Serialize this buyer's submissions. A retry sees the first committed receipt.
      const buyer = await tx.$queryRaw<{ firebase_uid: string }[]>
        `SELECT firebase_uid FROM profiles WHERE firebase_uid = ${buyerUid} FOR NO KEY UPDATE`;
      if (!buyer.length) throw new ConflictException('Open your profile before placing an order.');
      const prior = await tx.foodOrder.findUnique({
        where: { buyerUid_clientKey: { buyerUid, clientKey } }, select: { ...receipt, requestHash: true },
      });
      if (prior) {
        const { requestHash: stored, ...saved } = prior;
        if (stored !== requestHash) throw new ConflictException('This key already identifies a different order.');
        return saved;
      }

      // Menu edits lock the restaurant row. Hold it and the market until the receipt commits.
      const [restaurant] = await tx.$queryRaw<{ owner_uid: string, name: string, area: string }[]>`
        SELECT r.owner_uid, r.name, r.area FROM food_restaurants r
        JOIN markets m ON m.country_code = r.market_code
        WHERE r.id = ${input.restaurantId} AND r.market_code = ${input.marketCode}
          AND r.area_key = ${input.areaKey} AND r.open AND m.active
        FOR SHARE OF r, m`;
      if (!restaurant) throw new NotFoundException('Restaurant unavailable in this area.');
      await requireContact(tx, buyerUid, restaurant.owner_uid);
      const currentQuote = await priceBasket(tx, input.restaurantId, input);
      if (currentQuote.currency !== input.currency || !currentQuote.total.equals(input.expectedTotal)) {
        throw new ConflictException({
          statusCode: 409, error: 'Conflict', code: 'BASKET_PRICE_CHANGED',
          message: 'Review the current basket price before placing the order.', currentQuote,
        });
      }
      const { items, total, subtotal, deliveryFee, currency } = currentQuote;
      return tx.foodOrder.create({
        data: {
          buyerUid, merchantUid: restaurant.owner_uid, clientKey, requestHash,
          restaurantId: input.restaurantId, restaurantName: restaurant.name, marketCode: input.marketCode,
          area: restaurant.area, deliveryAddress: input.deliveryAddress, currency, subtotal, deliveryFee, total,
          items: { create: items },
        }, select: receipt,
      });
    }, { isolationLevel: 'ReadCommitted' });
  }

  reorderQuote(buyerUid: string, id: number, area: ReturnType<typeof serviceArea>) {
    return this.db.$transaction(async tx => {
      const order = await tx.foodOrder.findFirst({
        where: { id, buyerUid }, select: { restaurantId: true, items: { select: { itemId: true, quantity: true } } },
      });
      if (!order) throw new NotFoundException('Order unavailable.');
      const quantities = new Map(order.items.map(item => [item.itemId, item.quantity]));
      return priceBasket(tx, order.restaurantId, { ...area, quantities });
    }, { isolationLevel: 'RepeatableRead' });
  }

  tracking(participant: Participant, id: number) {
    return readTracking(this.db, participant, id);
  }

  updateStatus(merchantUid: string, id: number, target: FoodOrderStatus) {
    return this.db.$transaction(async tx => {
      const [order] = await tx.$queryRaw<{ status: FoodOrderStatus }[]>`
        SELECT status::text FROM food_orders
        WHERE id = ${id} AND merchant_uid = ${merchantUid} FOR UPDATE`;
      if (!order) throw new NotFoundException('Order unavailable.');
      if (target !== order.status) {
        if (!nextStatuses[order.status].includes(target)) {
          throw new ConflictException(`Cannot change an order from ${order.status} to ${target}.`);
        }
        await tx.foodOrder.update({ where: { id }, data: { status: target }, select: { id: true } });
      }
      return readTracking(tx, { merchantUid }, id);
    }, { isolationLevel: 'ReadCommitted' });
  }

  async list(participant: Participant, { limit, before, status, restaurantId }: ReturnType<typeof orderListInput>) {
    const rows = await this.db.foodOrder.findMany({
      where: { ...participant, status, restaurantId, id: { lt: before } }, select: summary,
      orderBy: { id: 'desc' }, take: limit + 1,
    });
    const { items, nextCursor } = page(rows, limit);
    return { items: items.map(row => ({ ...row, ...fulfilmentActions(participant, row.status) })), nextCursor };
  }

  async activePurchases(buyerUid: string, { restaurantId, limit, before }: ReturnType<typeof orderHistoryInput>) {
    // Keep the selected status and its tracking timestamp consistent during a merchant update.
    const [rows] = await this.db.$transaction([this.db.foodOrder.findMany({
      where: { buyerUid, restaurantId, status: { in: activeStatuses }, id: { lt: before } },
      select: { ...summary, events: { select: { occurredAt: true }, orderBy: { id: 'desc' }, take: 1 } },
      orderBy: { id: 'desc' }, take: limit + 1,
    })], { isolationLevel: 'RepeatableRead' });
    const { items, nextCursor } = page(rows, limit);
    return { items: items.map(({ events: [latest], ...order }) => ({ ...order, statusChangedAt: latest.occurredAt })), nextCursor };
  }

  async kitchenQueue(merchantUid: string, { restaurantId, limit, after }: ReturnType<typeof orderQueueInput>) {
    const rows = await this.db.foodOrder.findMany({
      where: { merchantUid, restaurantId, status: { in: ['CONFIRMED', 'PREPARING'] }, id: { gt: after } },
      select: { id: true, restaurantId: true, restaurantName: true, status: true, createdAt: true,
        items: { orderBy: { itemId: 'asc' }, select: { itemId: true, name: true, quantity: true } } },
      orderBy: { id: 'asc' }, take: limit + 1,
    });
    const { items, nextCursor } = page(rows, limit);
    return { items: items.map(row => ({ ...row, allowedNextStatuses: nextStatuses[row.status] })), nextCursor };
  }

  async deliveryQueue(merchantUid: string, { restaurantId, limit, after }: ReturnType<typeof orderQueueInput>) {
    const rows = await this.db.foodOrderEvent.findMany({
      where: { id: { gt: after }, status: 'OUT_FOR_DELIVERY', order: { merchantUid, restaurantId, status: 'OUT_FOR_DELIVERY' } },
      select: { id: true, status: true, occurredAt: true, order: { select: {
        id: true, restaurantId: true, restaurantName: true, area: true,
      } } },
      orderBy: { id: 'asc' }, take: limit + 1,
    });
    const { items, nextCursor } = page(rows, limit);
    return { items: items.map(({ order, status, occurredAt }) => ({
      ...order, status, dispatchedAt: occurredAt, allowedNextStatuses: nextStatuses[status],
    })), nextCursor };
  }

  async salesSummary(merchantUid: string, restaurantId?: number) {
    const groups = await this.db.foodOrder.groupBy({
      by: ['status'], where: { merchantUid, restaurantId }, _count: { _all: true },
    });
    const byStatus: Record<FoodOrderStatus, number> = {
      PLACED: 0, CONFIRMED: 0, PREPARING: 0, OUT_FOR_DELIVERY: 0, DELIVERED: 0, REJECTED: 0,
    };
    let total = 0;
    let active = 0;
    for (const { status, _count } of groups) {
      byStatus[status] = _count._all;
      total += _count._all;
      if (activeStatuses.includes(status)) active += _count._all;
    }
    return { total, active, byStatus };
  }

  async detail(participant: Participant, id: number) {
    const order = await this.db.foodOrder.findFirst({ where: { ...participant, id }, select: receipt });
    if (!order) throw new NotFoundException('Order unavailable.');
    return { ...order, ...fulfilmentActions(participant, order.status) };
  }
}
