import { Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Fields, object, positiveInt } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { fulfilmentStatus, orderHistoryInput, orderQueueInput, orderInput, orderListInput, serviceArea } from './inputs';
import { FoodOrders } from './orders';

@Controller('me/food')
@UseGuards(MemberGuard)
export class FoodOrdersController {
  constructor(private readonly orders: FoodOrders) {}

  @Put('orders/:key')
  @Header('Cache-Control', 'private, no-store')
  place(@Req() req: MemberRequest, @Param('key', new ParseUUIDPipe({ version: '4' })) key: string,
        @Body() body: unknown) {
    return this.orders.place(req.uid, key, orderInput(body));
  }

  @Get('orders')
  @Header('Cache-Control', 'private, no-store')
  purchases(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.orders.list({ buyerUid: req.uid }, orderListInput(query));
  }

  @Get('orders/active')
  @Header('Cache-Control', 'private, no-store')
  activePurchases(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.orders.activePurchases(req.uid, orderHistoryInput(query));
  }

  @Get('orders/:id')
  @Header('Cache-Control', 'private, no-store')
  purchase(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.orders.detail({ buyerUid: req.uid }, positiveInt(id, 'order id'));
  }

  @Post('orders/:id/reorder-quote')
  @HttpCode(200)
  @Header('Cache-Control', 'private, no-store')
  reorderQuote(@Req() req: MemberRequest, @Param('id') id: string, @Body() body: unknown) {
    return this.orders.reorderQuote(req.uid, positiveInt(id, 'order id'), serviceArea(object(body)));
  }

  @Get('incoming-orders')
  @Header('Cache-Control', 'private, no-store')
  sales(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.orders.list({ merchantUid: req.uid }, orderListInput(query));
  }

  @Get('incoming-orders/summary')
  @Header('Cache-Control', 'private, no-store')
  salesSummary(@Req() req: MemberRequest, @Query('restaurantId') restaurantId?: string) {
    return this.orders.salesSummary(req.uid, restaurantId === undefined ? undefined : positiveInt(restaurantId, 'restaurant id'));
  }

  @Get('incoming-orders/kitchen')
  @Header('Cache-Control', 'private, no-store')
  kitchen(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.orders.kitchenQueue(req.uid, orderQueueInput(query));
  }

  @Get('incoming-orders/deliveries')
  @Header('Cache-Control', 'private, no-store')
  deliveries(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.orders.deliveryQueue(req.uid, orderQueueInput(query));
  }

  @Get('incoming-orders/:id')
  @Header('Cache-Control', 'private, no-store')
  sale(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.orders.detail({ merchantUid: req.uid }, positiveInt(id, 'order id'));
  }

  @Get('orders/:id/tracking')
  @Header('Cache-Control', 'private, no-store')
  purchaseTracking(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.orders.tracking({ buyerUid: req.uid }, positiveInt(id, 'order id'));
  }

  @Get('incoming-orders/:id/tracking')
  @Header('Cache-Control', 'private, no-store')
  saleTracking(@Req() req: MemberRequest, @Param('id') id: string) {
    return this.orders.tracking({ merchantUid: req.uid }, positiveInt(id, 'order id'));
  }

  @Put('incoming-orders/:id/status')
  @Header('Cache-Control', 'private, no-store')
  setStatus(@Req() req: MemberRequest, @Param('id') id: string, @Body() body: unknown) {
    return this.orders.updateStatus(req.uid, positiveInt(id, 'order id'), fulfilmentStatus(body));
  }
}
