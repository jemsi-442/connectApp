import {
  BadRequestException, Body, Controller, Delete, Get, Header, HttpCode, NotFoundException,
  Param, ParseUUIDPipe, Put, Query, Req, UploadedFile, UseGuards, UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { MemberGuard, MemberRequest } from '../member-guard';
import { Covers } from './covers';
import { filters, listingInput, nearbyInput } from './inputs';
import { paging, positiveInt } from '../input';
import { Listings } from './listings';

@Controller('assets')
export class AssetsController {
  constructor(private readonly listings: Listings, private readonly covers: Covers) {}

  @Get()
  browse(@Query() query: Record<string, unknown>) {
    return this.listings.browse(filters(query), paging(query));
  }

  @Get('nearby')
  @Header('Cache-Control', 'private, no-store')
  nearby(@Query() query: Record<string, unknown>) {
    return this.listings.nearby(nearbyInput(query));
  }

  @Get(':id')
  detail(@Param('id') id: string) {
    return this.listings.detail(positiveInt(id, 'listing id'));
  }

  @Get(':id/cover/:version')
  @Header('Cache-Control', 'private, no-store')
  async cover(@Param('id') id: string, @Param('version', new ParseUUIDPipe()) version: string) {
    const listing = await this.listings.detail(positiveInt(id, 'listing id'));
    if (listing.coverId !== version) throw new NotFoundException();
    return this.covers.read(version);
  }
}

@UseGuards(MemberGuard)
@Controller('me/assets')
export class MyAssetsController {
  constructor(private readonly listings: Listings, private readonly covers: Covers) {}

  @Get()
  async mine(@Req() req: MemberRequest, @Query() query: Record<string, unknown>) {
    return this.listings.mine(req.uid, paging(query));
  }

  @Get(':key/cover/:version')
  @Header('Cache-Control', 'private, no-store')
  async cover(@Req() req: MemberRequest, @Param('key', new ParseUUIDPipe({ version: '4' })) key: string,
              @Param('version', new ParseUUIDPipe()) version: string) {
    await this.listings.checkOwnerCover(req.uid, key, version);
    return this.covers.read(version);
  }

  @Put(':key')
  @UseInterceptors(FileInterceptor('cover', {
    limits: { files: 1, fileSize: 5 * 1024 * 1024, fields: 12, parts: 14, fieldSize: 16_384 },
  }))
  async save(@Req() req: MemberRequest,
             @Param('key', new ParseUUIDPipe({ version: '4' })) key: string, @Body() body: unknown,
             @UploadedFile() file?: { buffer: Buffer }) {
    const input = listingInput(body);
    const removeCover = (body as Record<string, unknown>).removeCover;
    if (removeCover !== undefined && removeCover !== true && removeCover !== 'true') {
      throw new BadRequestException('To remove the cover, set removeCover to true.');
    }
    if (file && removeCover) throw new BadRequestException('Choose either replacement or removal.');
    const coverId = file ? await this.covers.store(file.buffer) : removeCover ? null : undefined;
    return this.listings.save(req.uid, key, input, coverId);
  }

  @Delete(':key')
  @HttpCode(204)
  async remove(@Req() req: MemberRequest,
               @Param('key', new ParseUUIDPipe({ version: '4' })) key: string) {
    await this.listings.remove(req.uid, key);
  }
}
