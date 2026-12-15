import { CanActivate, ExecutionContext, ForbiddenException, Injectable } from '@nestjs/common';
import { Database } from './database';
import { Identity } from './identity';

export type MemberRequest = {
  headers: { authorization?: string }, uid: string, identityName?: string, moderator: boolean, admin: boolean,
};

@Injectable()
export class Administrators {
  private readonly uids = new Set((process.env.ADMIN_FIREBASE_UIDS ?? '').split(',').map(uid => uid.trim()).filter(Boolean));

  includes(uid: string) {
    return this.uids.has(uid);
  }
}

@Injectable()
export class MemberGuard implements CanActivate {
  constructor(private readonly identity: Identity, private readonly db: Database, private readonly admins: Administrators) {}

  async canActivate(context: ExecutionContext) {
    const req = context.switchToHttp().getRequest<MemberRequest>();
    const identity = await this.identity.verify(req.headers.authorization);
    const profile = await this.db.profile.findUnique({ where: { firebaseUid: identity.uid },
      select: { moderatorOverride: true, suspended: true } });
    if (profile?.suspended) throw new ForbiddenException('Account suspended.');
    req.uid = identity.uid;
    req.identityName = identity.name;
    req.moderator = profile?.moderatorOverride ?? (identity.moderator === true);
    req.admin = this.admins.includes(identity.uid);
    return true;
  }
}

@Injectable()
export class AdminGuard implements CanActivate {
  canActivate(context: ExecutionContext) {
    if (!context.switchToHttp().getRequest<MemberRequest>().admin) throw new ForbiddenException();
    return true;
  }
}
