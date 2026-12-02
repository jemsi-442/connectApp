import { Body, Controller, Get, Header, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Fields, paging, positiveInt } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { coverage, providerInput, requestInput, requestListInput, serviceCategory } from './inputs';
import { ServiceProviders } from './providers';
import { ServiceReviews } from './reviews';
import { ServiceRequests } from './requests';

@Controller('services/providers')
export class ProvidersController {
  constructor(private readonly providers: ServiceProviders, private readonly reviews: ServiceReviews) {}

  @Get()
  browse(@Query() query: Fields) {
    const category = query.category === undefined ? undefined : serviceCategory(query.category);
    return this.providers.browse(coverage(query), category, paging(query));
  }

  @Get(':id/reviews')
  feedback(@Param('id') id: string, @Query() query: Fields) {
    const rating = query.rating === undefined ? undefined : positiveInt(query.rating, 'rating', 5);
    return this.reviews.browse(positiveInt(id, 'provider id'), coverage(query), rating, paging(query));
  }

  @Get(':id/reviews/:reviewId')
  review(@Param('id') id: string, @Param('reviewId') reviewId: string, @Query() query: Fields) {
    return this.reviews.detail(positiveInt(id, 'provider id'), positiveInt(reviewId, 'review id'), coverage(query));
  }

  @Get(':id')
  profile(@Param('id') id: string, @Query() query: Fields) {
    return this.providers.detail(positiveInt(id, 'provider id'), coverage(query));
  }
}

@Controller('me/services')
@UseGuards(MemberGuard)
export class MemberServicesController {
  constructor(private readonly providers: ServiceProviders, private readonly requests: ServiceRequests,
              private readonly reviews: ServiceReviews) {}

  @Get('provider')
  @Header('Cache-Control', 'private, no-store')
  provider(@Req() req: MemberRequest) {
    return this.providers.mine(req.uid);
  }

  @Put('provider')
  save(@Req() req: MemberRequest, @Body() body: unknown) {
    return this.providers.save(req.uid, providerInput(body));
  }

  @Put('requests/:key')
  submit(@Req() req: MemberRequest, @Param('key', new ParseUUIDPipe({ version: '4' })) key: string, @Body() body: unknown) {
    return this.requests.submit(req.uid, key, requestInput(body));
  }

  @Get('requests')
  @Header('Cache-Control', 'private, no-store')
  mine(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.requests.list({ customerUid: req.uid }, requestListInput(query));
  }

  @Get('requests/:id')
  @Header('Cache-Control', 'private, no-store')
  receipt(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.requests.detail({ customerUid: req.uid }, positiveInt(id, 'request id'));
  }

  @Put('incoming-requests/:id/completion')
  @Header('Cache-Control', 'private, no-store')
  complete(@Req() req: MemberRequest, @Param('id') id: string, @Body() body: unknown) {
    return this.reviews.complete(req.uid, positiveInt(id, 'request id'), body);
  }

  @Put('requests/:id/review')
  @Header('Cache-Control', 'private, no-store')
  review(@Req() req: MemberRequest, @Param('id') id: string, @Body() body: unknown) {
    return this.reviews.submit(req.uid, positiveInt(id, 'request id'), body);
  }

  @Get('incoming-requests')
  @Header('Cache-Control', 'private, no-store')
  incoming(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.requests.list({ provider: { ownerUid: req.uid } }, requestListInput(query));
  }

  @Get('incoming-requests/:id')
  @Header('Cache-Control', 'private, no-store')
  incomingReceipt(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.requests.detail({ provider: { ownerUid: req.uid } }, positiveInt(id, 'request id'));
  }
}
