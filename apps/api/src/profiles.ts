import { BadRequestException, Body, Controller, Get, Header, Put, Req, UseGuards } from '@nestjs/common';
import { MemberGuard, MemberRequest } from './member-guard';
import { Database } from './database';

@Controller('me')
@UseGuards(MemberGuard)
export class ProfilesController {
  constructor(private readonly db: Database) {}

  @Get('access')
  @Header('Cache-Control', 'private, no-store')
  access(@Req() req: MemberRequest) {
    return { admin: req.admin, moderator: req.moderator };
  }

  @Put()
  async openProfile(@Req() req: MemberRequest,
                    @Body() body: unknown) {
    const name = body && typeof body === 'object' && 'displayName' in body
      ? body.displayName : undefined;
    if (name !== undefined && (typeof name !== 'string' || !name.trim() || name.trim().length > 80)) {
      throw new BadRequestException('Enter a name between 1 and 80 characters.');
    }
    return this.db.profile.upsert({
      where: { firebaseUid: req.uid },
      create: {
        firebaseUid: req.uid,
        displayName: typeof name === 'string' ? name.trim() : (req.identityName || 'Community member'),
      },
      update: {},
      select: { memberId: true, displayName: true },
    });
  }
}
