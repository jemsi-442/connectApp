import { BadRequestException } from '@nestjs/common';
import { ServiceCategory, ServiceRequestStatus } from '@prisma/client';
import { amount, Fields, flag, market, object, paging, text } from '../input';

export function serviceCategory(value: unknown) {
  const category = Object.values(ServiceCategory).find(option => option === value);
  if (!category) throw new BadRequestException('Choose a valid service category.');
  return category;
}

export function coverage(fields: Fields) {
  return { marketCode: market(fields.market), areaKey: text(fields.area, 'service area', 120).toLowerCase() };
}

export function requestListInput(query: Fields) {
  const status = Object.values(ServiceRequestStatus).find(value => value === query.status);
  if (query.status !== undefined && !status) throw new BadRequestException('Choose a valid service request status.');
  return { ...paging(query), status };
}

function serviceKey(value: unknown) {
  if (typeof value !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(value)) {
    throw new BadRequestException('Supply a UUID v4 service key.');
  }
  return value.toLowerCase();
}

export function providerInput(body: unknown) {
  const data = object(body);
  if (!Array.isArray(data.areas) || !data.areas.length || data.areas.length > 30 ||
      !Array.isArray(data.services) || !data.services.length || data.services.length > 30) {
    throw new BadRequestException('Include 1 to 30 areas and 1 to 30 service options.');
  }
  const areas = data.areas.map(value => {
    const name = text(value, 'service area', 120);
    return { name, areaKey: name.toLowerCase() };
  });
  const services = data.services.map(value => {
    const option = object(value);
    return { key: serviceKey(option.key), name: text(option.name, 'service name', 120),
      startingPrice: amount(option.startingPrice, 'starting price', true) };
  });
  if (new Set(areas.map(a => a.areaKey)).size !== areas.length ||
      new Set(services.map(s => s.key)).size !== services.length) {
    throw new BadRequestException('Use distinct area names and service keys.');
  }
  return { areas, services, marketCode: market(data.market), name: text(data.name, 'provider name', 120),
    description: text(data.description, 'provider description', 1200), category: serviceCategory(data.category),
    available: flag(data.available, 'available') };
}

export function requestInput(body: unknown) {
  const data = object(body);
  const { providerId, currency } = data;
  if (typeof providerId !== 'number' || !Number.isInteger(providerId) || providerId < 1 || providerId > 2147483647) {
    throw new BadRequestException('Supply a numeric providerId.');
  }
  if (typeof currency !== 'string' || !/^[A-Z]{3}$/.test(currency)) {
    throw new BadRequestException('Supply the service currency.');
  }
  return { ...coverage(data), providerId, serviceKey: serviceKey(data.serviceKey), currency,
    expectedStartingPrice: amount(data.expectedStartingPrice, 'expected starting price', true),
    title: text(data.title, 'request title', 120), description: text(data.description, 'job description', 2000),
    preferredTime: data.preferredTime == null ? null : text(data.preferredTime, 'preferred time', 120),
    budget: data.budget == null ? null : amount(data.budget, 'budget', true) };
}
