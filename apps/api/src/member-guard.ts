import { CanActivate, ExecutionContext, Injectable } from '@nestjs/common';
import { Identity } from './identity';

export type MemberRequest = { headers: { authorization?: string }, uid: string, moderator: boolean };

@Injectable()
export class MemberGuard implements CanActivate {
  constructor(private readonly identity: Identity) {}

  async canActivate(context: ExecutionContext) {
    const req = context.switchToHttp().getRequest<MemberRequest>();
    const identity = await this.identity.verify(req.headers.authorization);
    req.uid = identity.uid;
    req.moderator = identity.moderator === true;
    return true;
  }
}
