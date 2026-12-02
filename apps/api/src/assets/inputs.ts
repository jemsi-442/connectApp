import { BadRequestException } from '@nestjs/common';
import { AssetCategory, AssetTerms, ListingStatus, Prisma } from '@prisma/client';

import { Fields, market, paging, positiveInt, text } from '../input';

function option<T extends string>(value: unknown, choices: T[], field: string): T {
  const match = choices.find(choice => choice === value);
  if (!match) throw new BadRequestException(`Invalid ${field}. Choose from ${choices.join(', ')}.`);
  return match;
}

export function filters(query: Fields) {
  // Escape LIKE metacharacters once for both Prisma and the spatial query.
  const literal = (value: string) => value.replace(/[\\%_]/g, '\\$&');
  return {
    marketCode: market(query.market),
    category: query.category === undefined ? undefined : option(query.category, Object.values(AssetCategory), 'category'),
    terms: query.terms === undefined ? undefined : option(query.terms, Object.values(AssetTerms), 'terms'),
    area: query.area === undefined ? undefined : literal(text(query.area, 'area', 120)),
    term: query.q === undefined ? undefined : literal(text(query.q, 'search term', 120)),
  };
}

function decimal(value: unknown, field: string, min: number, max: number) {
  const n = typeof value === 'string' && /^-?(?:\d+|\d*\.\d+)$/.test(value) ? Number(value) : value;
  if (typeof n !== 'number' || !Number.isFinite(n) || n < min || n > max) {
    throw new BadRequestException(`Supply a valid ${field} between ${min} and ${max}.`);
  }
  return n;
}

function coordinates(fields: Fields) {
  return {
    latitude: decimal(fields.latitude, 'latitude', -90, 90),
    longitude: decimal(fields.longitude, 'longitude', -180, 180),
  };
}

function listingCoordinates(data: Fields) {
  if (data.clearLocation !== undefined) {
    if ((data.clearLocation !== true && data.clearLocation !== 'true') ||
        data.latitude !== undefined || data.longitude !== undefined) {
      throw new BadRequestException('Send clearLocation=true on its own to remove the listing pin.');
    }
    return { latitude: null, longitude: null };
  }
  if (data.latitude === undefined && data.longitude === undefined) return {};
  const pin = coordinates(data);
  return { latitude: Number(pin.latitude.toFixed(3)), longitude: Number(pin.longitude.toFixed(3)) };
}

export function nearbyInput(query: Fields) {
  const radiusKm = decimal(query.radiusKm ?? '10', 'radiusKm', 0.1, 100);
  const after = typeof query.after === 'string' && /^(0|[1-9]\d{0,5}):([1-9]\d{0,9})$/.exec(query.after);
  if (query.before !== undefined || (query.after !== undefined && !after)) {
    throw new BadRequestException('Use the nearby nextCursor as after.');
  }
  return {
    ...filters(query), ...coordinates(query), radiusMeters: radiusKm * 1000,
    limit: paging(query).limit,
    after: after ? { meters: Number(after[1]), id: positiveInt(after[2], 'cursor id') } : undefined,
  };
}

export function listingInput(body: unknown) {
  if (!body || typeof body !== 'object' || Array.isArray(body)) {
    throw new BadRequestException('Supply a listing object.');
  }
  const data = body as Fields;
  if (typeof data.price !== 'string' || !/^\d{1,14}(\.\d{1,4})?$/.test(data.price) || !/[1-9]/.test(data.price)) {
    throw new BadRequestException('Supply a positive decimal price as a string with up to 14 whole and 4 fractional digits.');
  }
  return {
    ...listingCoordinates(data),
    marketCode: market(data.market),
    area: text(data.area, 'area', 120),
    category: option(data.category, Object.values(AssetCategory), 'category'),
    terms: option(data.terms, Object.values(AssetTerms), 'terms'),
    status: option(data.status, Object.values(ListingStatus), 'status'),
    title: text(data.title, 'title', 120),
    description: text(data.description, 'description', 3000),
    price: new Prisma.Decimal(data.price),
  };
}
