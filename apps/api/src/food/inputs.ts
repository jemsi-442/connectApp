import { BadRequestException } from '@nestjs/common';
import { FoodOrderStatus, Prisma } from '@prisma/client';
import { amount, escapeLike, Fields, flag, market, object, paging, positiveInt, text } from '../input';

export function serviceArea(fields: Fields) {
  const area = text(fields.area, 'delivery area', 120);
  return { marketCode: market(fields.market), areaKey: area.toLowerCase() };
}

function catalogSearch(value: unknown) {
  return value === undefined ? undefined : {
    contains: escapeLike(text(value, 'search term', 120)), mode: Prisma.QueryMode.insensitive,
  };
}

function menuSection(value: unknown) {
  return value === undefined ? undefined : text(value, 'section', 60);
}

function deliveredTotal(value: unknown) {
  // Adding a unit price and delivery fee can produce a 13-digit whole amount.
  if (typeof value !== 'string' || !/^\d{1,13}(\.\d{1,4})?$/.test(value)) {
    throw new BadRequestException('Supply a nonnegative total with up to four fractional digits.');
  }
  return new Prisma.Decimal(value);
}

export function ownerMenuInput(query: Fields) {
  return { ...paging(query), search: catalogSearch(query.q), section: menuSection(query.section) };
}

export function catalogFilters(query: Fields) {
  const minPrice = query.minPrice === undefined ? undefined : amount(query.minPrice, 'minimum dish price', true);
  const maxPrice = query.maxPrice === undefined ? undefined : amount(query.maxPrice, 'maximum dish price', true);
  if (minPrice && maxPrice && minPrice.gt(maxPrice)) {
    throw new BadRequestException('Minimum dish price must be at or below maximum dish price.');
  }
  const maxTotalWithDelivery = query.maxTotalWithDelivery === undefined ? undefined : deliveredTotal(query.maxTotalWithDelivery);
  return { ...serviceArea(query), search: catalogSearch(query.q), price: { gte: minPrice, lte: maxPrice }, maxTotalWithDelivery };
}

export function restaurantFilters(query: Fields) {
  const maxDeliveryFee = query.maxDeliveryFee === undefined ? undefined : amount(query.maxDeliveryFee, 'maximum delivery fee', true);
  return { ...catalogFilters(query), maxDeliveryFee };
}

export function restaurantListInput(query: Fields) {
  const sort = query.sort ?? 'newest';
  if (sort !== 'newest' && sort !== 'total_asc') throw new BadRequestException('Choose newest or total_asc.');
  if (sort === 'total_asc' && query.before !== undefined) throw new BadRequestException('Use after for total ordering.');
  let after;
  if (query.after !== undefined) {
    const parts = typeof query.after === 'string' ? query.after.split(':') : [];
    if (sort !== 'total_asc' || parts.length !== 2) throw new BadRequestException('Invalid restaurant cursor.');
    after = { total: deliveredTotal(parts[0]), id: positiveInt(parts[1], 'restaurant cursor id') };
  }
  return { ...restaurantFilters(query), ...paging(query), section: menuSection(query.section),
    totalAscending: sort === 'total_asc', after };
}

export function publicMenuInput(query: Fields) {
  const sort = query.sort ?? 'newest';
  if (sort !== 'newest' && sort !== 'price_asc') throw new BadRequestException('Choose newest or price_asc.');
  if (sort === 'price_asc' && query.before !== undefined) throw new BadRequestException('Use after for price ordering.');
  const input = { ...catalogFilters(query), ...paging(query) };
  let after;
  if (query.after !== undefined) {
    const parts = typeof query.after === 'string' ? query.after.split(':') : [];
    if (sort !== 'price_asc' || parts.length !== 2) throw new BadRequestException('Invalid menu cursor.');
    after = { price: amount(parts[0], 'menu cursor price'), id: positiveInt(parts[1], 'menu cursor id') };
  }
  return { ...input, section: menuSection(query.section), priceAscending: sort === 'price_asc', after };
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
