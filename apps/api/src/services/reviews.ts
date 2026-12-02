import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { recordServiceContact } from '../notifications/service-events';
import { Database } from '../database';
import { object, page, paging, text } from '../input';
import { lockParticipant } from './participants';
import { coverage } from './inputs';

export const reviewFields = { id: true, rating: true, comment: true, createdAt: true } as const;
const completionFields = { id: true, status: true, completedAt: true, workSummary: true } as const;
const publicReviewFields = { ...reviewFields, request: {
  select: { serviceName: true, customer: { select: { displayName: true } } },
} } as const;

function publicReview({ request, ...review }: Prisma.ServiceReviewGetPayload<{ select: typeof publicReviewFields }>) {
  return { ...review, authorName: request.customer.displayName, serviceName: request.serviceName };
}

export function visibleIn({ marketCode, areaKey }: ReturnType<typeof coverage>) {
  return { marketCode, available: true, market: { active: true }, areas: { some: { areaKey } } };
}

export async function ratingsFor(tx: Prisma.TransactionClient, ids: number[]) {
  const rows = ids.length ? await tx.$queryRaw<{ providerId: number, rating: number, count: number }[]>`
    SELECT r.provider_id AS "providerId", v.rating, count(*)::int AS count
    FROM service_reviews v JOIN service_requests r ON r.id = v.request_id
    WHERE r.provider_id IN (${Prisma.join(ids)}) GROUP BY r.provider_id, v.rating` : [];
  const counts = new Map(ids.map(id => [id, [0, 0, 0, 0, 0]]));
  for (const row of rows) counts.get(row.providerId)![row.rating - 1] = row.count;
  return new Map(Array.from(counts, ([id, distribution]) => {
    const count = distribution.reduce((sum, n) => sum + n, 0);
    const stars = distribution.reduce((sum, n, index) => sum + n * (index + 1), 0);
    return [id, { count, average: count ? Math.round(stars / count * 10) / 10 : null, distribution }];
  }));
}

@Injectable()
export class ServiceReviews {
  constructor(private readonly db: Database) {}

  complete(uid: string, id: number, body: unknown) {
    const workSummary = text(object(body).workSummary, 'work summary', 2000);
    return this.db.$transaction(async tx => {
      const customerUid = await lockParticipant(tx, id, uid);
      if (customerUid === uid) throw new NotFoundException('Incoming service request unavailable.');
      const row = await tx.serviceRequest.findUniqueOrThrow({ where: { id }, select: completionFields });
      if (row.status === 'COMPLETED') {
        if (row.workSummary === workSummary) return row;
        throw new ConflictException('This visit already has a completion summary.');
      }
      const completedAt = new Date();
      const visit = await tx.visitProposal.findFirst({ where: { requestId: id, confirmedAt: { not: null } },
        select: { startsAt: true } });
      if (row.status !== 'VISIT_CONFIRMED' || !visit || visit.startsAt > completedAt) {
        throw new ConflictException('Complete a confirmed visit after its scheduled start.');
      }
      const completed = await tx.serviceRequest.update({ where: { id }, select: completionFields,
        data: { status: 'COMPLETED', completedAt, workSummary } });
      await recordServiceContact(tx, id, uid, 'SERVICE_COMPLETED', 0, completedAt);
      return completed;
    });
  }

  submit(uid: string, requestId: number, body: unknown) {
    const data = object(body);
    const rating = data.rating;
    if (typeof rating !== 'number' || !Number.isInteger(rating) || rating < 1 || rating > 5) {
      throw new BadRequestException('Choose a whole number from 1 to 5 stars.');
    }
    const comment = data.comment == null ? null : text(data.comment, 'review comment', 1000);
    return this.db.$transaction(async tx => {
      if (await lockParticipant(tx, requestId, uid) !== uid) throw new NotFoundException('Customer request unavailable.');
      const row = await tx.serviceRequest.findUniqueOrThrow({ where: { id: requestId },
        select: { status: true, review: { select: reviewFields } } });
      if (row.status !== 'COMPLETED') throw new ConflictException('Review the visit after completion.');
      if (row.review) {
        if (row.review.rating === rating && row.review.comment === comment) return row.review;
        throw new ConflictException('This visit already has a review.');
      }
      const review = await tx.serviceReview.create({ data: { requestId, rating, comment }, select: reviewFields });
      await recordServiceContact(tx, requestId, uid, 'SERVICE_REVIEW_RECEIVED', review.id, review.createdAt);
      return review;
    });
  }

  async browse(providerId: number, area: ReturnType<typeof coverage>, rating: number | undefined,
               { before, limit }: ReturnType<typeof paging>) {
    return this.db.$transaction(async tx => {
      const provider = await tx.serviceProvider.findFirst({ where: { id: providerId, ...visibleIn(area) }, select: { id: true } });
      if (!provider) throw new NotFoundException('Provider unavailable in this area.');
      const summary = await ratingsFor(tx, [providerId]);
      const reviews = await tx.serviceReview.findMany({ where: { request: { providerId }, rating, id: { lt: before } },
        select: publicReviewFields, orderBy: { id: 'desc' }, take: limit + 1 });
      return { ratings: summary.get(providerId), ...page(reviews.map(publicReview), limit) };
    }, { isolationLevel: 'RepeatableRead' });
  }

  async detail(providerId: number, id: number, area: ReturnType<typeof coverage>) {
    const row = await this.db.serviceReview.findFirst({
      where: { id, request: { providerId, provider: visibleIn(area) } }, select: publicReviewFields,
    });
    if (!row) throw new NotFoundException('Review unavailable in this area.');
    return publicReview(row);
  }
}
