import { BadRequestException } from '@nestjs/common';
import { flag, market, object, text } from '../input';

function tags(value: unknown, field: string) {
  if (value === undefined) return [];
  if (!Array.isArray(value) || value.length > 12) throw new BadRequestException(`Supply up to 12 ${field}.`);
  const labels = value.map(label => text(label, field, 48));
  if (new Set(labels.map(label => label.toLowerCase())).size !== labels.length) {
    throw new BadRequestException(`Use distinct ${field}.`);
  }
  return labels;
}

function birthDate(value: unknown) {
  if (value == null) return null;
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value) || value.startsWith('0000')) {
    throw new BadRequestException('Supply the birth date as YYYY-MM-DD.');
  }
  const date = new Date(value + 'T00:00:00.000Z');
  if (!Number.isFinite(date.getTime()) || date.toISOString().slice(0, 10) !== value || date.getTime() > Date.now()) {
    throw new BadRequestException('Supply a valid birth date on or before today.');
  }
  return date;
}

export function friendsInput(body: unknown) {
  const data = object(body);
  const area = text(data.area, 'area', 120);
  const interests = tags(data.interests, 'interests');
  return {
    marketCode: market(data.market), area, areaKey: area.toLowerCase(), discoverable: flag(data.discoverable, 'discoverable'),
    occupation: data.occupation == null ? null : text(data.occupation, 'occupation', 100),
    about: data.about == null ? null : text(data.about, 'about', 1000), birthDate: birthDate(data.birthDate),
    interests, interestKeys: interests.map(label => label.toLowerCase()), skills: tags(data.skills, 'skills'),
  };
}
