import 'reflect-metadata';
import { Controller, Get, Module } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { NotificationsController } from './notifications/controller';
import { HealthController } from './health';
import { MessageInboxController } from './messages/inbox';
import { DirectMessages } from './connect/messages';
import { DirectMessageController } from './connect/message-controller';
import { Friends } from './connect/friends';
import { FriendsDiscoveryController, MyFriendsProfileController } from './connect/controllers';
import { Database } from './database';
import { ProfilesController } from './profiles';

import { Identity } from './identity';
import { SavedAssetsController } from './assets/saved';
import { AssetsController, MyAssetsController } from './assets/controllers';
import { Covers } from './assets/covers';
import { MemberSafetyController } from './safety/members';
import { ModerationController, ModeratorGuard } from './safety/moderation';
import { AdminGuard, Administrators, MemberGuard } from './member-guard';
import { AdminController } from './admin';
import { FoodController, MyRestaurantsController } from './food/controllers';
import { FoodConversationsController } from './food/conversations';
import { FoodOrdersController } from './food/order-controller';
import { FoodOrders } from './food/orders';
import { SandboxPaymentsController } from './food/sandbox-payments';
import { FoodCatalog } from './food/catalog';
import { AssetMessages } from './assets/messages';
import { AssetMessageController } from './assets/message-controller';
import { Listings } from './assets/listings';

import { ProvidersController, MemberServicesController } from './services/controllers';
import { ServiceProviders } from './services/providers';
import { ServiceConversationsController } from './services/conversations';
import { ServiceVisitsController } from './services/visits';
import { ServiceReviews } from './services/reviews';
import { ServiceRequests } from './services/requests';

@Controller('markets')
class MarketsController {
  constructor(private readonly db: Database) {}

  @Get()
  list() {
    return this.db.market.findMany({
      where: { active: true },
      select: { countryCode: true, name: true, currency: true },
      orderBy: { name: 'asc' },
    });
  }
}

@Module({
  controllers: [AdminController, AssetMessageController, MessageInboxController, DirectMessageController, FriendsDiscoveryController, MyFriendsProfileController, MemberSafetyController, ModerationController, NotificationsController, HealthController, MarketsController, ProfilesController, AssetsController, MyAssetsController, SavedAssetsController, FoodController, MyRestaurantsController, FoodOrdersController, FoodConversationsController,
    ProvidersController, MemberServicesController, ServiceConversationsController, ServiceVisitsController,
    ...(process.env.FOOD_PAYMENT_SANDBOX === 'true' && process.env.FIREBASE_AUTH_EMULATOR_HOST && process.env.NODE_ENV !== 'production'
      ? [SandboxPaymentsController] : [])],
  providers: [AssetMessages, DirectMessages, Friends, Database, Identity, Listings, Covers, Administrators, AdminGuard, MemberGuard, ModeratorGuard, FoodCatalog, FoodOrders, ServiceProviders, ServiceRequests, ServiceReviews],
})
export class AppModule {}

async function start() {
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix('api/v1');
  const webOrigins = (process.env.WEB_ORIGIN ?? 'http://localhost:8080')
    .split(',').map(origin => origin.trim()).filter(Boolean);
  app.enableCors({ origin: webOrigins });
  app.enableShutdownHooks();
  await app.listen(Number(process.env.PORT ?? 3000), '0.0.0.0');
}
if (require.main === module) void start();
