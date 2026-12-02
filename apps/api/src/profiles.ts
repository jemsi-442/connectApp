import { BadRequestException, Body, Controller, Headers, Put } from '@nestjs/common';
import { Identity } from './identity';
import { Database } from './database';

@Controller('me')
export class ProfilesController {
  constructor(private readonly db: Database, private readonly identity: Identity) {}

  @Put()
  async openProfile(@Headers('authorization') authorization: string | undefined,
                    @Body() body: unknown) {
    const identity = await this.identity.verify(authorization);
    const name = body && typeof body === 'object' && 'displayName' in body
      ? body.displayName : undefined;
    if (name !== undefined && (typeof name !== 'string' || !name.trim() || name.trim().length > 80)) {
      throw new BadRequestException('Enter a name between 1 and 80 characters.');
    }
    return this.db.profile.upsert({
      where: { firebaseUid: identity.uid },
      create: {
        firebaseUid: identity.uid,
        displayName: typeof name === 'string' ? name.trim() : (identity.name || 'Community member'),
      },
      update: {},
      select: { memberId: true, displayName: true },
    });
  }
}
