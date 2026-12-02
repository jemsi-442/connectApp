import { Body, Controller, Delete, Get, Header, HttpCode, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Fields, paging, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { Friends } from './friends';
import { friendsInput } from './profile-input';

@Controller('me/connect/friends-profile')
@UseGuards(MemberGuard)
export class MyFriendsProfileController {
  constructor(private readonly friends: Friends) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  mine(@Req() req: MemberRequest) {
    return this.friends.mine(req.uid);
  }

  @Put()
  @Header('Cache-Control', 'private, no-store')
  save(@Req() req: MemberRequest, @Body() body: unknown) {
    return this.friends.save(req.uid, friendsInput(body));
  }

  @Delete()
  @HttpCode(204)
  remove(@Req() req: MemberRequest) {
    return this.friends.remove(req.uid);
  }
}

@Controller('connect/friends')
@UseGuards(MemberGuard)
export class FriendsDiscoveryController {
  constructor(private readonly friends: Friends) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  browse(@Req() req: MemberRequest, @Query() query: Fields) {
    const interest = query.interest === undefined ? undefined : text(query.interest, 'interest', 48).toLowerCase();
    return this.friends.browse(req.uid, interest, paging(query));
  }

  @Get(':memberId')
  @Header('Cache-Control', 'private, no-store')
  profile(@Req() req: MemberRequest, @Param('memberId', new ParseUUIDPipe({ version: '4' })) memberId: string) {
    return this.friends.profile(req.uid, memberId);
  }
}
