import { BadRequestException, Body, Controller, Get, Header, HttpCode, Param, ParseUUIDPipe, Put, Query, Req, UseGuards } from '@nestjs/common';
import { Fields, object, paging, positiveInt, text } from '../input';
import { MemberGuard, MemberRequest } from '../member-guard';
import { DirectMessages } from './messages';

const uuid = new ParseUUIDPipe({ version: '4' });

@Controller('me/connect/conversations')
@UseGuards(MemberGuard)
export class DirectMessageController {
  constructor(private readonly messages: DirectMessages) {}

  @Get()
  @Header('Cache-Control', 'private, no-store')
  list(@Req() req: MemberRequest, @Query() query: Fields) {
    if (query.unread !== undefined && query.unread !== 'true' && query.unread !== 'false') {
      throw new BadRequestException('Use true or false for unread.');
    }
    return this.messages.inbox(req.uid, query.unread === 'true', paging(query));
  }

  @Get(':memberId')
  @Header('Cache-Control', 'private, no-store')
  read(@Req() req: MemberRequest, @Param('memberId', uuid) memberId: string, @Query() query: Fields) {
    const window = paging(query);
    const after = query.after === undefined ? undefined : query.after === '0' ? 0 : positiveInt(query.after, 'after');
    if (after !== undefined && window.before !== undefined) throw new BadRequestException('Choose one cursor direction.');
    return this.messages.history(req.uid, memberId, window, after);
  }

  @Put(':memberId/messages/:key')
  @Header('Cache-Control', 'private, no-store')
  send(@Req() req: MemberRequest, @Param('memberId', uuid) memberId: string, @Param('key', uuid) key: string, @Body() body: unknown) {
    return this.messages.send(req.uid, memberId, key, text(object(body).text, 'message', 2000));
  }

  @Put(':memberId/read/:messageId')
  @HttpCode(204)
  @Header('Cache-Control', 'private, no-store')
  markRead(@Req() req: MemberRequest, @Param('memberId', uuid) memberId: string, @Param('messageId') messageId: string) {
    return this.messages.markRead(req.uid, memberId, positiveInt(messageId, 'message id'));
  }
}
