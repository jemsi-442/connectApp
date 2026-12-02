import { BadRequestException } from '@nestjs/common';
import { FoodOrderStatus, Prisma } from '@prisma/client';
import { amount, escapeLike, Fields, flag, market, object, paging, positiveInt, text } from '../input';

export function serviceArea(fields: Fields) {
  const area = text(fields.area, 'delivery area', 120);
  return { marketCode: market(fields.market), areaKey: area.toLowerCase() };
}

export function catalogInput(query: Fields) {
  const search = query.q === undefined ? undefined : {
    contains: escapeLike(text(query.q, 'search term', 120)), mode: Prisma.QueryMode.insensitive,
  };
  return { ...serviceArea(query), ...paging(query), search };
}

export function restaurantInput(body: unknown) {
  const data = object(body);
  return { ...serviceArea(data), area: text(data.area, 'delivery area', 120),
    name: text(data.name, 'restaurant name', 120), deliveryFee: amount(data.deliveryFee, 'delivery fee', true),
    open: flag(data.open, 'open') };
}

export function menuInput(body: unknown) {
  const data = object(body);
  return { name: text(data.name, 'dish name', 120), section: text(data.section, 'section', 60),
    description: text(data.description, 'description', 600), price: amount(data.price, 'price'),
    available: flag(data.available, 'available') };
}

export function basketInput(body: unknown) {
  const data = object(body);
  if (!Array.isArray(data.items) || data.items.length < 1 || data.items.length > 30) {
    throw new BadRequestException('Include between 1 and 30 distinct dishes.');
  }
  const quantities = new Map<number, number>();
  for (const item of data.items) {
    const { itemId, quantity } = object(item);
    if (typeof itemId !== 'number' || !Number.isInteger(itemId) || itemId < 1 || itemId > 2147483647 ||
        typeof quantity !== 'number' || !Number.isInteger(quantity) || quantity < 1 || quantity > 99 ||
        quantities.has(itemId)) {
      throw new BadRequestException('Each dish needs a unique itemId and a quantity between 1 and 99.');
    }
    quantities.set(itemId, quantity);
  }
  return { ...serviceArea(data), quantities };
}

export function orderInput(body: unknown) {
  const data = object(body);
  const { restaurantId, expectedTotal, currency } = data;
  if (typeof restaurantId !== 'number' || !Number.isInteger(restaurantId) || restaurantId < 1 || restaurantId > 2147483647) {
    throw new BadRequestException('Supply a numeric restaurantId.');
  }
  if (typeof expectedTotal !== 'string' || !/^\d{1,16}(\.\d{1,4})?$/.test(expectedTotal) ||
      typeof currency !== 'string' || !/^[A-Z]{3}$/.test(currency)) {
    throw new BadRequestException('Supply the currency and decimal total from the basket quote.');
  }
  return { ...basketInput(data), restaurantId, expectedTotal: new Prisma.Decimal(expectedTotal),
    currency, deliveryAddress: text(data.deliveryAddress, 'delivery address', 400) };
}

export function orderHistoryInput(query: Fields) {
  const restaurantId = query.restaurantId === undefined ? undefined : positiveInt(query.restaurantId, 'restaurant id');
  return { ...paging(query), restaurantId };
}

export function orderListInput(query: Fields) {
  const status = Object.values(FoodOrderStatus).find(value => value === query.status);
  if (query.status !== undefined && !status) throw new BadRequestException('Choose a valid food order status.');
  return { ...orderHistoryInput(query), status };
}

export function orderQueueInput(query: Fields) {
  return {
    restaurantId: query.restaurantId === undefined ? undefined : positiveInt(query.restaurantId, 'restaurant id'),
    after: query.after === undefined ? undefined : positiveInt(query.after, 'after'),
    limit: query.limit === undefined ? 20 : positiveInt(query.limit, 'limit', 50),
  };
}

export function fulfilmentStatus(body: unknown): FoodOrderStatus {
  const { status } = object(body);
  const target = Object.values(FoodOrderStatus).find(value => value === status && value !== 'PLACED');
  if (!target) throw new BadRequestException('Supply a valid restaurant fulfilment status.');
  return target;
}
