import {
  BadRequestException, ConflictException, Controller, Delete, Get, Header, HttpCode,
  NotFoundException, Param, Put, Query, Req, UseGuards,
} from '@nestjs/common';
import { Database } from '../database';
import { Fields, page, paging, positiveInt } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { publicFields, published } from './listings';

@Controller('me/saved/assets')
@UseGuards(MemberGuard)
export class SavedAssetsController {
  constructor(private readonly db: Database) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  async list(@Req() req: MemberRequest, @Query() query: Fields) {
    const { before, limit } = paging(query);
    // Keep visibility and the included listing details on the same snapshot.
    const [rows] = await this.db.$transaction([this.db.savedAsset.findMany({
      where: { memberUid: req.uid, listing: published, id: { lt: before } },
      select: { id: true, savedAt: true, listing: { select: publicFields } },
      orderBy: { id: 'desc' }, take: limit + 1,
    })], { isolationLevel: 'RepeatableRead' });
    return page(rows, limit);
  }

  @Get('status')
  @Header('Cache-Control', 'private, no-store')
  async status(@Req() req: MemberRequest, @Query('ids') value: unknown) {
    const parts = typeof value === 'string' ? value.split(',') : [];
    if (!parts.length || parts.length > 50) throw new BadRequestException('Supply 1 to 50 comma-separated listing IDs.');
    const ids = [...new Set(parts.map(id => positiveInt(id, 'listing id')))];
    const rows = await this.db.savedAsset.findMany({
      where: { memberUid: req.uid, listingId: { in: ids }, listing: published }, select: { listingId: true },
    });
    const saved = new Set(rows.map(row => row.listingId));
    return { savedListingIds: ids.filter(id => saved.has(id)) };
  }

  @Put(':listingId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async save(@Req() req: MemberRequest, @Param('listingId') raw: string) {
    const listingId = positiveInt(raw, 'listing id');
    await this.db.$transaction(async tx => {
      const profile = await tx.$queryRaw<unknown[]>`SELECT 1 FROM profiles WHERE firebase_uid = ${req.uid} FOR NO KEY UPDATE`;
      if (!profile.length) throw new ConflictException('Create your profile before saving a listing.');
      const visible = await tx.$queryRaw<unknown[]>`
        SELECT 1 FROM asset_listings l JOIN markets m ON m.country_code = l.market_code
        WHERE l.id = ${listingId} AND l.status = 'PUBLISHED' AND m.active FOR SHARE OF l, m`;
      if (!visible.length) throw new NotFoundException('Listing unavailable.');
      await tx.savedAsset.createMany({ data: [{ memberUid: req.uid, listingId }], skipDuplicates: true });
    }, { isolationLevel: 'ReadCommitted' });
  }

  @Delete(':listingId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  async remove(@Req() req: MemberRequest, @Param('listingId') raw: string) {
    const listingId = positiveInt(raw, 'listing id');
    await this.db.savedAsset.deleteMany({ where: { memberUid: req.uid, listingId } });
  }
}
