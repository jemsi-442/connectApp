import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { Database } from '../database';
import { page, paging } from '../input';
import { basketInput, catalogFilters, menuInput, ownerMenuInput, publicMenuInput, restaurantFilters, restaurantInput, restaurantListInput, serviceArea } from './inputs';

const restaurantFields = {
  owner: { select: { memberId: true } }, id: true, name: true, area: true, marketCode: true, currency: true, deliveryFee: true,
} as const;
const dishFields = { id: true, name: true, description: true, section: true, price: true } as const;

type RestaurantBrowseRow = Omit<Prisma.FoodRestaurantGetPayload<{ select: typeof restaurantFields }>, 'owner'> & {
  memberId: string, dishId: number, dishName: string, section: string, price: Prisma.Decimal, matches: boolean,
};

type Area = ReturnType<typeof serviceArea>;
type Page = ReturnType<typeof paging>;

type CatalogFilters = ReturnType<typeof catalogFilters>;

function withDelivery<T extends { price: Prisma.Decimal }>(dish: T, deliveryFee: Prisma.Decimal) {
  return { ...dish, totalWithDelivery: dish.price.plus(deliveryFee) };
}

function dishTextMatches(search: CatalogFilters['search']) {
  return search ? [{ name: search }, { description: search }, { section: search }] : undefined;
}

function availableDishes({ price, search, maxTotalWithDelivery }: CatalogFilters, deliveryFee: Prisma.Decimal) {
  const budget = maxTotalWithDelivery?.minus(deliveryFee);
  const lte = budget && price.lte ? Prisma.Decimal.min(budget, price.lte) : budget ?? price.lte;
  return { available: true, price: { gte: price.gte, lte }, OR: dishTextMatches(search) };
}

function discoveryConditions({ marketCode, areaKey, search, price, maxTotalWithDelivery, maxDeliveryFee }: ReturnType<typeof restaurantFilters>) {
  const pattern = search && `%${search.contains}%`;
  const dishMatch = pattern ? Prisma.sql`(i.name ILIKE ${pattern} OR i.description ILIKE ${pattern} OR i.section ILIKE ${pattern})` : Prisma.sql`TRUE`;
  const nameMatch = pattern ? Prisma.sql`r.name ILIKE ${pattern}` : Prisma.sql`FALSE`;
  const dishWhere = Prisma.sql`i.available
    ${price.gte ? Prisma.sql`AND i.price >= ${price.gte}` : Prisma.empty}
    ${price.lte ? Prisma.sql`AND i.price <= ${price.lte}` : Prisma.empty}
    ${maxTotalWithDelivery ? Prisma.sql`AND i.price + r.delivery_fee <= ${maxTotalWithDelivery}` : Prisma.empty}`;
  const restaurantWhere = Prisma.sql`r.open AND r.market_code = ${marketCode} AND r.area_key = ${areaKey}
    ${maxDeliveryFee ? Prisma.sql`AND r.delivery_fee <= ${maxDeliveryFee}` : Prisma.empty}`;
  return { dishMatch, nameMatch, dishWhere, restaurantWhere };
}

function openIn(area: Area) {
  return { marketCode: area.marketCode, areaKey: area.areaKey, open: true, market: { active: true } };
}

async function lockOwnedRestaurant(tx: Prisma.TransactionClient, ownerUid: string, key: string) {
  const [restaurant] = await tx.$queryRaw<{ id: number }[]>
    `SELECT id FROM food_restaurants WHERE owner_uid = ${ownerUid} AND client_key = ${key}::uuid FOR UPDATE`;
  if (!restaurant) throw new NotFoundException('Restaurant unavailable.');
  return restaurant.id;
}

export async function priceBasket(tx: Prisma.TransactionClient, id: number, input: ReturnType<typeof basketInput>) {
  const row = await tx.foodRestaurant.findFirst({
    where: { id, ...openIn(input) }, select: { ...restaurantFields, menu: {
      where: { available: true, id: { in: [...input.quantities.keys()] } },
      select: { id: true, name: true, price: true }, orderBy: { id: 'asc' },
    } },
  });
  if (!row) throw new NotFoundException('Restaurant unavailable in this area.');
  const items = row.menu.map(dish => {
    const quantity = input.quantities.get(dish.id)!;
    return { itemId: dish.id, name: dish.name, quantity, unitPrice: dish.price,
      lineTotal: dish.price.times(quantity) };
  });
  const subtotal = items.reduce((sum, item) => sum.plus(item.lineTotal), new Prisma.Decimal(0));
  const quote = { restaurantId: id, currency: row.currency, items, subtotal, deliveryFee: row.deliveryFee,
    total: subtotal.plus(row.deliveryFee) };
  if (items.length !== input.quantities.size) {
    const availableIds = new Set(items.map(item => item.itemId));
    const unavailableItemIds = [...input.quantities.keys()].filter(itemId => !availableIds.has(itemId)).sort((a, b) => a - b);
    throw new ConflictException({
      statusCode: 409, error: 'Conflict', message: 'One or more dishes are unavailable.',
      code: 'DISHES_UNAVAILABLE', unavailableItemIds, availableItemsQuote: items.length ? quote : null,
    });
  }
  return quote;
}

@Injectable()
export class FoodCatalog {
  constructor(private readonly db: Database) {}

  async browse(input: ReturnType<typeof restaurantListInput>) {
    const { limit, before, after, totalAscending } = input;
    const { dishMatch, nameMatch, dishWhere, restaurantWhere } = discoveryConditions(input);
    const rows = await this.db.$queryRaw<RestaurantBrowseRow[]>`
      SELECT r.id, r.name, r.area, r.market_code AS "marketCode", r.currency, r.delivery_fee AS "deliveryFee",
        p.member_id AS "memberId", d.id AS "dishId", d.name AS "dishName", d.section, d.price, d.matches
      FROM food_restaurants r
      JOIN markets m ON m.country_code = r.market_code AND m.active
      JOIN profiles p ON p.firebase_uid = r.owner_uid
      JOIN LATERAL (
        SELECT i.id, i.name, i.section, i.price, ${dishMatch} AS matches
        FROM food_menu_items i
        WHERE i.restaurant_id = r.id AND ${dishWhere}
          ${input.section ? Prisma.sql`AND i.section = ${input.section}` : Prisma.empty}
        ORDER BY matches DESC, i.price, i.id LIMIT 1
      ) d ON true
      WHERE ${restaurantWhere}
        AND (d.matches OR ${nameMatch})
        ${before ? Prisma.sql`AND r.id < ${before}` : Prisma.empty}
        ${after ? Prisma.sql`AND (d.price + r.delivery_fee, r.id) > (${after.total}::numeric, ${after.id}::int)` : Prisma.empty}
      ORDER BY ${totalAscending ? Prisma.sql`d.price + r.delivery_fee, r.id` : Prisma.sql`r.id DESC`}
      LIMIT ${limit + 1}`;
    const { items, nextCursor } = page(rows, limit);
    const restaurants = items.map(({ memberId, dishId, dishName, section, price, matches, ...restaurant }) => {
      const dish = withDelivery({ id: dishId, name: dishName, section, price }, restaurant.deliveryFee);
      return { ...restaurant, owner: { memberId }, matchingDish: matches ? dish : null, fallbackDish: matches ? null : dish };
    });
    const last = items.at(-1);
    return { items: restaurants, nextCursor: totalAscending && nextCursor && last
      ? `${last.price.plus(last.deliveryFee).toFixed()}:${last.id}` : nextCursor };
  }

  async areaSections(input: ReturnType<typeof restaurantFilters>) {
    const { dishMatch, nameMatch, dishWhere, restaurantWhere } = discoveryConditions(input);
    const items = await this.db.$queryRaw<{
      section: string, restaurantCount: number, minTotalWithDelivery: Prisma.Decimal, currency: string
    }[]>`
      WITH restaurant_totals AS (
        SELECT r.id, r.currency, i.section, r.delivery_fee + COALESCE(
          MIN(i.price) FILTER (WHERE ${dishMatch}), MIN(i.price)
        ) AS total
        FROM food_restaurants r
        JOIN markets m ON m.country_code = r.market_code AND m.active
        JOIN food_menu_items i ON i.restaurant_id = r.id
        WHERE ${restaurantWhere} AND ${dishWhere} AND (${dishMatch} OR ${nameMatch})
        GROUP BY i.section, r.id
      )
      SELECT DISTINCT ON (section) section, (COUNT(*) OVER (PARTITION BY section))::int AS "restaurantCount",
        total AS "minTotalWithDelivery", currency
      FROM restaurant_totals ORDER BY section, total, id`;
    return { items };
  }

  async menu(id: number, input: ReturnType<typeof publicMenuInput>) {
    const { limit, before, after, priceAscending, section } = input;
    const { restaurant, menu } = await this.db.$transaction(async tx => {
      const restaurant = await tx.foodRestaurant.findFirst({ where: { id, ...openIn(input) }, select: restaurantFields });
      if (!restaurant) throw new NotFoundException('Restaurant unavailable in this area.');
      const menu = await tx.foodMenuItem.findMany({
        where: { restaurantId: id, ...availableDishes(input, restaurant.deliveryFee), section, id: { lt: before }, AND: after ? {
          OR: [{ price: { gt: after.price } }, { price: after.price, id: { gt: after.id } }],
        } : undefined },
        select: dishFields, orderBy: priceAscending ? [{ price: 'asc' }, { id: 'asc' }] : { id: 'desc' }, take: limit + 1,
      });
      return { restaurant, menu };
    }, { isolationLevel: 'RepeatableRead' });
    const { items, nextCursor } = page(menu, limit);
    const last = items.at(-1);
    return { restaurant, items: items.map(item => withDelivery(item, restaurant.deliveryFee)),
      nextCursor: priceAscending && nextCursor && last ? `${last.price.toFixed()}:${last.id}` : nextCursor };
  }

  async dish(restaurantId: number, itemId: number, area: Area) {
    const row = await this.db.$transaction(tx => tx.foodMenuItem.findFirst({
      where: { id: itemId, restaurantId, available: true, restaurant: openIn(area) },
      select: { ...dishFields, restaurant: { select: restaurantFields } },
    }), { isolationLevel: 'RepeatableRead' });
    if (!row) throw new NotFoundException('Dish unavailable in this area.');
    const { restaurant, ...item } = row;
    return { restaurant, item: withDelivery(item, restaurant.deliveryFee) };
  }

  sections(id: number, filters: CatalogFilters) {
    return this.db.$transaction(async tx => {
      const restaurant = await tx.foodRestaurant.findFirst({
        where: { id, ...openIn(filters) }, select: { deliveryFee: true, currency: true },
      });
      if (!restaurant) throw new NotFoundException('Restaurant unavailable in this area.');
      const groups = await tx.foodMenuItem.groupBy({
        by: ['section'], where: { restaurantId: id, ...availableDishes(filters, restaurant.deliveryFee) },
        orderBy: { section: 'asc' }, _count: { _all: true }, _min: { price: true },
      });
      return { items: groups.map(group => ({
        section: group.section, count: group._count._all,
        minTotalWithDelivery: group._min.price!.plus(restaurant.deliveryFee), currency: restaurant.currency,
      })) };
    }, { isolationLevel: 'RepeatableRead' });
  }

  quote(id: number, input: ReturnType<typeof basketInput>) {
    return this.db.$transaction(tx => priceBasket(tx, id, input), { isolationLevel: 'RepeatableRead' });
  }

  async mine(ownerUid: string, { limit, before }: Page) {
    const rows = await this.db.foodRestaurant.findMany({
      where: { ownerUid, id: { lt: before } }, select: { ...restaurantFields, open: true, clientKey: true },
      orderBy: { id: 'desc' }, take: limit + 1,
    });
    return page(rows, limit);
  }

  saveRestaurant(ownerUid: string, clientKey: string, input: ReturnType<typeof restaurantInput>) {
    return this.db.$transaction(async tx => {
      const profiles = await tx.$queryRaw<{ firebase_uid: string }[]>
        `SELECT firebase_uid FROM profiles WHERE firebase_uid = ${ownerUid} FOR NO KEY UPDATE`;
      if (!profiles.length) throw new ConflictException('Open your profile before creating a restaurant.');
      const market = await tx.market.findFirst({
        where: { countryCode: input.marketCode, active: true }, select: { currency: true },
      });
      if (!market) throw new BadRequestException('Choose an active market.');
      const where = { ownerUid_clientKey: { ownerUid, clientKey } };
      const existing = await tx.foodRestaurant.findUnique({ where, select: { marketCode: true, currency: true } });
      if (existing && (existing.marketCode !== input.marketCode || existing.currency !== market.currency)) {
        throw new ConflictException('Create a separate restaurant catalog for the new market or currency.');
      }
      return tx.foodRestaurant.upsert({
        where, create: { ...input, clientKey, ownerUid, currency: market.currency }, update: input,
        select: { ...restaurantFields, open: true, clientKey: true },
      });
    });
  }

  async updateRestaurant(ownerUid: string, clientKey: string, data: { open: boolean } | { deliveryFee: Prisma.Decimal }) {
    const { count } = await this.db.foodRestaurant.updateMany({ where: { ownerUid, clientKey }, data });
    if (!count) throw new NotFoundException('Restaurant unavailable.');
  }

  async ownerMenu(ownerUid: string, clientKey: string, input: ReturnType<typeof ownerMenuInput>, available?: boolean) {
    const { limit, before, section, search } = input;
    const row = await this.db.foodRestaurant.findUnique({
      where: { ownerUid_clientKey: { ownerUid, clientKey } },
      select: { menu: { where: { available, section, OR: dishTextMatches(search), id: { lt: before } }, orderBy: { id: 'desc' }, take: limit + 1,
        select: { ...dishFields, clientKey: true, available: true } } },
    });
    if (!row) throw new NotFoundException('Restaurant unavailable.');
    return page(row.menu, limit);
  }

  saveDish(ownerUid: string, key: string, clientKey: string, input: ReturnType<typeof menuInput>) {
    return this.db.$transaction(async tx => {
      const restaurantId = await lockOwnedRestaurant(tx, ownerUid, key);
      return tx.foodMenuItem.upsert({
        where: { restaurantId_clientKey: { restaurantId, clientKey } },
        create: { ...input, clientKey, restaurantId }, update: input,
        select: { ...dishFields, clientKey: true, available: true },
      });
    });
  }

  updateDish(ownerUid: string, key: string, clientKey: string, data: { available: boolean } | { price: Prisma.Decimal }) {
    return this.db.$transaction(async tx => {
      const restaurantId = await lockOwnedRestaurant(tx, ownerUid, key);
      const { count } = await tx.foodMenuItem.updateMany({ where: { restaurantId, clientKey }, data });
      if (!count) throw new NotFoundException('Dish unavailable.');
    });
  }

  async remove(ownerUid: string, clientKey: string) {
    await this.db.foodRestaurant.deleteMany({ where: { ownerUid, clientKey } });
  }
}
