import { Body, Controller, Delete, Get, HttpCode, Param, ParseBoolPipe, ParseUUIDPipe, Post, Put, Query, Req, UseGuards } from '@nestjs/common';
import { MemberGuard, MemberRequest } from '../member-guard';
import { amount, Fields, flag, object, paging, positiveInt } from '../input';
import { FoodCatalog } from './catalog';
import { basketInput, catalogFilters, menuInput, ownerMenuInput, publicMenuInput, restaurantFilters, restaurantInput, restaurantListInput, serviceArea } from './inputs';

const key = new ParseUUIDPipe({ version: '4' });

@Controller('food/restaurants')
export class FoodController {
  constructor(private readonly catalog: FoodCatalog) {}

  @Get()
  browse(@Query() query: Fields) {
    return this.catalog.browse(restaurantListInput(query));
  }

  @Get('sections')
  areaSections(@Query() query: Fields) {
    return this.catalog.areaSections(restaurantFilters(query));
  }

  @Get(':id/menu')
  menu(@Param('id') id: string, @Query() query: Fields) {
    return this.catalog.menu(positiveInt(id, 'restaurant id'), publicMenuInput(query));
  }

  @Get(':id/menu/sections')
  sections(@Param('id') id: string, @Query() query: Fields) {
    return this.catalog.sections(positiveInt(id, 'restaurant id'), catalogFilters(query));
  }

  @Get(':id/menu/items/:itemId')
  dish(@Param('id') id: string, @Param('itemId') itemId: string, @Query() query: Fields) {
    return this.catalog.dish(positiveInt(id, 'restaurant id'), positiveInt(itemId, 'dish id'), serviceArea(query));
  }

  @Post(':id/quote')
  @HttpCode(200)
  quote(@Param('id') id: string, @Body() body: unknown) {
    return this.catalog.quote(positiveInt(id, 'restaurant id'), basketInput(body));
  }
}

@Controller('me/food/restaurants')
@UseGuards(MemberGuard)
export class MyRestaurantsController {
  constructor(private readonly catalog: FoodCatalog) {}

  @Get()
  mine(@Req() req: MemberRequest, @Query() query: Fields) {
    return this.catalog.mine(req.uid, paging(query));
  }

  @Put(':key')
  save(@Req() req: MemberRequest, @Param('key', key) restaurant: string, @Body() body: unknown) {
    return this.catalog.saveRestaurant(req.uid, restaurant, restaurantInput(body));
  }

  @Put(':key/open')
  @HttpCode(204)
  setOpen(@Req() req: MemberRequest, @Param('key', key) restaurant: string, @Body() body: unknown) {
    return this.catalog.updateRestaurant(req.uid, restaurant, { open: flag(object(body).open, 'open') });
  }

  @Put(':key/delivery-fee')
  @HttpCode(204)
  deliveryFee(@Req() req: MemberRequest, @Param('key', key) restaurant: string, @Body() body: unknown) {
    return this.catalog.updateRestaurant(req.uid, restaurant, { deliveryFee: amount(object(body).deliveryFee, 'delivery fee', true) });
  }

  @Get(':key/menu')
  menu(@Req() req: MemberRequest, @Param('key', key) restaurant: string, @Query() query: Fields,
       @Query('available', new ParseBoolPipe({ optional: true })) available?: boolean) {
    return this.catalog.ownerMenu(req.uid, restaurant, ownerMenuInput(query), available);
  }

  @Put(':key/menu/:dishKey')
  dish(@Req() req: MemberRequest, @Param('key', key) restaurant: string,
       @Param('dishKey', key) dish: string, @Body() body: unknown) {
    return this.catalog.saveDish(req.uid, restaurant, dish, menuInput(body));
  }

  @Put(':key/menu/:dishKey/availability')
  @HttpCode(204)
  availability(@Req() req: MemberRequest, @Param('key', key) restaurant: string,
               @Param('dishKey', key) dish: string, @Body() body: unknown) {
    return this.catalog.updateDish(req.uid, restaurant, dish, { available: flag(object(body).available, 'available') });
  }

  @Put(':key/menu/:dishKey/price')
  @HttpCode(204)
  price(@Req() req: MemberRequest, @Param('key', key) restaurant: string,
        @Param('dishKey', key) dish: string, @Body() body: unknown) {
    return this.catalog.updateDish(req.uid, restaurant, dish, { price: amount(object(body).price, 'price') });
  }

  @Delete(':key')
  @HttpCode(204)
  remove(@Req() req: MemberRequest, @Param('key', key) restaurant: string) {
    return this.catalog.remove(req.uid, restaurant);
  }
}
