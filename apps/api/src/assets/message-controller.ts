import { Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Fields, messagePaging, object, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { AssetMessages } from './messages';

const uuid = new ParseUUIDPipe({ version: '4' });

@Controller('me/assets')
@UseGuards(MemberGuard)
export class AssetMessageController {
  constructor(private readonly messages: AssetMessages) {}

  @Put('listings/:id/messages/:key')
  @Header('Cache-Control', 'private, no-store')
  inquire(@Req() req: MemberRequest, @Param('id') id: string, @Param('key', uuid) key: string, @Body() body: unknown) {
    return this.messages.send(req.uid, { listingId: positiveInt(id, 'listing id') }, key, text(object(body).text, 'message', 2000));
  }

  @Put('conversations/:id/messages/:key')
  @Header('Cache-Control', 'private, no-store')
  reply(@Req() req: MemberRequest, @Param('id') id: string, @Param('key', uuid) key: string, @Body() body: unknown) {
    return this.messages.send(req.uid, { conversationId: positiveInt(id, 'conversation id') }, key, text(object(body).text, 'message', 2000));
  }

  @Get('conversations/:id')
  @Header('Cache-Control', 'private, no-store')
  history(@Req() req: MemberRequest, @Param('id') id: string, @Query() query: Fields) {
    return this.messages.history(req.uid, positiveInt(id, 'conversation id'), messagePaging(query));
  }

  @Put('conversations/:id/read/:messageId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  read(@Req() req: MemberRequest, @Param('id') id: string, @Param('messageId') messageId: string) {
    return this.messages.markRead(req.uid, positiveInt(id, 'conversation id'), positiveInt(messageId, 'message id'));
  }
}
