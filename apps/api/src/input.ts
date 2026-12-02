import { Prisma } from '@prisma/client';
import { BadRequestException } from '@nestjs/common';

export type Fields = Record<string, unknown>;

export function text(value: unknown, field: string, max: number) {
  if (typeof value !== 'string' || !value.trim() || value.trim().length > max || value.includes('\0')) {
    throw new BadRequestException(`Enter a valid ${field} (up to ${max} characters).`);
  }
  return value.trim();
}

export function escapeLike(value: string) {
  return value.replace(/[\\%_]/g, '\\$&');
}

export function market(value: unknown) {
  if (typeof value !== 'string' || !/^[a-z]{2}$/i.test(value)) {
    throw new BadRequestException('Supply a two-letter market code.');
  }
  return value.toUpperCase();
}

export function positiveInt(value: unknown, field: string, max = 2147483647) {
  if (typeof value !== 'string' || !/^[1-9]\d*$/.test(value) || Number(value) > max) {
    throw new BadRequestException(`Invalid ${field}.`);
  }
  return Number(value);
}

export function paging(query: Fields) {
  return {
    limit: query.limit === undefined ? 20 : positiveInt(query.limit, 'limit', 50),
    before: query.before === undefined ? undefined : positiveInt(query.before, 'before'),
  };
}

export function messagePaging(query: Fields) {
  const { limit, before } = paging(query);
  const after = query.after === undefined ? undefined : query.after === '0' ? 0 : positiveInt(query.after, 'after');
  const from = query.from === undefined ? undefined : positiveInt(query.from, 'from');
  if ([before, after, from].filter(value => value !== undefined).length > 1) {
    throw new BadRequestException('Choose one of before, after or from.');
  }
  const order = after === undefined && from === undefined ? Prisma.SortOrder.desc : Prisma.SortOrder.asc;
  const search = query.q === undefined ? undefined : {
    contains: escapeLike(text(query.q, 'message search', 120)), mode: Prisma.QueryMode.insensitive,
  };
  return { limit, where: { id: { lt: before, gt: after, gte: from }, text: search }, order };
}

export function page<T extends { id: number }>(rows: T[], limit: number) {
  const items = rows.slice(0, limit);
  return { items, nextCursor: rows.length > limit ? items[items.length - 1].id : null };
}

export function object(value: unknown): Fields {
  if (!value || typeof value !== 'object' || Array.isArray(value)) {
    throw new BadRequestException('Supply a JSON object.');
  }
  return value as Fields;
}

export function flag(value: unknown, field: string) {
  if (typeof value !== 'boolean') throw new BadRequestException(`Supply ${field} as a boolean.`);
  return value;
}

export function amount(value: unknown, field: string, allowZero = false) {
  if (typeof value !== 'string' || !/^\d{1,12}(\.\d{1,4})?$/.test(value) || (!allowZero && !/[1-9]/.test(value))) {
    throw new BadRequestException(`Invalid ${field}. Use a decimal string with up to four fractional digits.`);
  }
  return new Prisma.Decimal(value);
}
