import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { createHash } from 'node:crypto';
import { reviewFields } from './reviews';
import { recordServiceContact } from '../notifications/service-events';
import { Database } from '../database';
import { page } from '../input';
import { requestInput, requestListInput } from './inputs';

const summary = { id: true, providerId: true, providerName: true, serviceName: true, title: true,
  status: true, createdAt: true, marketCode: true, area: true, currency: true, startingPrice: true, preferredTime: true } as const;
const receipt = { ...summary, completedAt: true, workSummary: true, review: { select: reviewFields }, serviceKey: true, description: true, budget: true } as const;
type Participant = { customerUid: string } | { provider: { ownerUid: string } };

@Injectable()
export class ServiceRequests {
  constructor(private readonly db: Database) {}

  submit(customerUid: string, clientKey: string, input: ReturnType<typeof requestInput>) {
    const { marketCode, areaKey, providerId, serviceKey, currency, expectedStartingPrice,
      title, description, preferredTime, budget } = input;
    const requestHash = createHash('sha256').update(JSON.stringify([marketCode, areaKey, providerId, serviceKey,
      currency, expectedStartingPrice.toString(), title, description, preferredTime, budget?.toString() ?? null])).digest('hex');
    return this.db.$transaction(async tx => {
      const members = await tx.$queryRaw<{ marker: number }[]>`
        SELECT 1 AS marker FROM profiles WHERE firebase_uid = ${customerUid} FOR NO KEY UPDATE`;
      if (!members.length) throw new ConflictException('Open your profile before requesting a service.');
      const prior = await tx.serviceRequest.findUnique({
        where: { customerUid_clientKey: { customerUid, clientKey } }, select: { ...receipt, requestHash: true },
      });
      if (prior) {
        const { requestHash: stored, ...saved } = prior;
        if (stored !== requestHash) throw new ConflictException('This key already identifies a different service request.');
        return saved;
      }

      // Profile writes lock the provider before changing coverage or service options.
      const [provider] = await tx.$queryRaw<{ name: string, owner_uid: string, currency: string }[]>`
        SELECT p.name, p.owner_uid, p.currency FROM service_providers p
        JOIN markets m ON m.country_code = p.market_code
        WHERE p.id = ${providerId} AND p.market_code = ${marketCode} AND p.available AND m.active
        FOR SHARE OF p, m`;
      if (!provider) throw new NotFoundException('Provider unavailable in this area.');
      const area = await tx.serviceArea.findUnique({ where: { providerId_areaKey: { providerId, areaKey } } });
      if (!area) throw new NotFoundException('Provider unavailable in this area.');
      if (provider.owner_uid === customerUid) throw new ConflictException('Choose another provider for this request.');
      const service = await tx.serviceOption.findUnique({ where: { providerId_key: { providerId, key: serviceKey } } });
      if (!service || currency !== provider.currency || !service.startingPrice.equals(expectedStartingPrice)) {
        throw new ConflictException('Review the current service options and starting price.');
      }
      const saved = await tx.serviceRequest.create({ select: receipt, data: {
        customerUid, clientKey, requestHash, providerId, providerName: provider.name,
        serviceKey, serviceName: service.name, startingPrice: service.startingPrice, currency: provider.currency,
        marketCode, area: area.name, title, description, preferredTime, budget,
      } });
      await recordServiceContact(tx, saved.id, customerUid, 'SERVICE_REQUEST_RECEIVED', 0, saved.createdAt);
      return saved;
    }, { isolationLevel: 'ReadCommitted' });
  }

  async list(participant: Participant, { limit, before, status }: ReturnType<typeof requestListInput>) {
    const rows = await this.db.serviceRequest.findMany({
      where: { ...participant, status, id: { lt: before } }, select: summary, orderBy: { id: 'desc' }, take: limit + 1,
    });
    return page(rows, limit);
  }

  async detail(participant: Participant, id: number) {
    const row = await this.db.serviceRequest.findFirst({ where: { ...participant, id }, select: receipt });
    if (!row) throw new NotFoundException('Service request unavailable.');
    return row;
  }
}
