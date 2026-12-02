import { Injectable, UnauthorizedException } from '@nestjs/common';
import { initializeApp } from 'firebase-admin/app';
import { getAuth } from 'firebase-admin/auth';

@Injectable()
export class Identity {
  private readonly auth;

  constructor() {
    const projectId = process.env.FIREBASE_PROJECT_ID;
    if (!projectId || (process.env.FIREBASE_AUTH_EMULATOR_HOST &&
        (!projectId.startsWith('demo-') || process.env.NODE_ENV === 'production'))) {
      throw new Error('Configure FIREBASE_PROJECT_ID. Use the emulator only with a local demo project.');
    }
    this.auth = getAuth(initializeApp({ projectId }));
  }

  async verify(authorization: string | undefined) {
    const token = authorization?.match(/^Bearer (\S+)$/i)?.[1];
    if (!token) throw new UnauthorizedException();
    return this.auth.verifyIdToken(token).catch(() => {
      throw new UnauthorizedException('Please sign in again.');
    });
  }
}
