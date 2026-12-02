import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

@Injectable()
export class Database extends PrismaClient implements OnModuleDestroy {
  private readiness?: Promise<boolean>;

  canReadMarkets(): Promise<boolean> {
    // Share the outstanding query so polling a stalled database cannot fill the pool.
    if (!this.readiness) {
      this.readiness = new Promise<boolean>(resolve => {
        const deadline = setTimeout(() => resolve(false), 2000);
        this.market.findFirst({ select: { countryCode: true } })
          .then(() => resolve(true), () => resolve(false))
          .finally(() => {
            clearTimeout(deadline);
            this.readiness = undefined;
          });
      });
    }
    return this.readiness;
  }

  async onModuleDestroy() {
    await this.$disconnect();
  }
}
