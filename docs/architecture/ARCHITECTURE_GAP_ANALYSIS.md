# JAYTRIX Connect — Architecture Gap Analysis

**Assessment baseline:** repository working tree inspected 15 December 2026

**Inputs:** `JAYTRIX-Connect-Design-Brief.pdf`, `JAYTRIX-Connect-TRD.pdf`, `JAYTRIX-Connect-UI-Flow-Design.pdf`, the owner-supplied multi-role/RBAC specification, and the checked-out codebase.

**Purpose:** distinguish documented product direction, implemented behavior, and architecture needed for the requested multi-role platform.

## Executive assessment

JAYTRIX Connect is already a substantial Flutter client and NestJS modular-monolith API. Firebase Authentication is used for identity, Prisma and PostgreSQL/PostGIS persist the marketplace, food, services, social, messaging, safety and notification data, and Redis/BullMQ dispatches in-app notification work. The API has meaningful ownership checks, transactional workflows, pagination, idempotency keys, and integration coverage.

The largest architectural gap is the new multi-role requirement. The current system has one Firebase identity and one `Profile`, but it has no persisted role catalogue, role assignments, permission catalogue, role applications, organization memberships, or role-aware workspace resolver. Restaurant, service-provider and asset operations are currently capabilities on the same signed-in profile. This is consistent with the product owner's direction that asset selling is a Member capability, but it does not yet implement approved Vendor/Restaurant, Service Provider, Delivery Rider, Admin and Super Admin workspaces.

Food ordering has a merchant workflow but no rider assignment or rider identity. Payments are not connected to a real payment provider: a development-only TZS sandbox exists. The UI-flow document includes several photo, account-recovery, order-support and provider-review screens whose backend/data counterparts are partial or absent. The production deployment, SLOs, data-retention rules, provider choices, and market/legal policies remain decisions rather than verified project facts.

**Recommendation:** keep the modular monolith, preserve Firebase as the identity provider for now, and introduce additive database-backed role and organization authorization. Keep `MEMBER` as the default role; do not create `ASSET_OWNER`; associate listings with their member owner. Migrate existing business owners without interrupting their current work. Do not enable new role gates until the compatibility migration and approval workflow are ready.

## Assessment method and scope

- Read all pages of the three root PDFs. The Design Brief has 5 pages, the current TRD 9 pages, and the UI Flow PDF 55 pages: a cover, 52 numbered screen concepts, and 2 design/reference pages. Page contact sheets were rendered and visually reviewed in addition to extracting PDF text.
- Reviewed the RBAC specification supplied by the product owner. It is treated as supplemental direction: one account, multiple approved roles, role-specific workspaces; assets remain a Member capability; Vendor/Restaurant refers to food businesses.
- Inspected the Flutter `lib/` structure, navigation/session/auth files, API source/controllers/services, Prisma schema and migrations, package manifests, Docker Compose and API Dockerfile, environment example, API and Flutter tests, and GitHub Actions.
- This is a code-and-documentation assessment, not a production audit. The assessment itself did not create or run migrations. Subsequent development-environment verification confirmed that all 26 migrations are applied and the database schema is up to date; no production database was assessed.
- At the assessment baseline, the working tree contained asset-related changes and an untracked asset-category migration. The migration is now part of the reviewed change set and has been applied in the verified development database. Each other deployment environment must apply it before storing the expanded category values.

## Product-reference findings

| Reference | Direction and evidence | Architecture consequence |
|---|---|---|
| `JAYTRIX-Connect-Design-Brief.pdf`, pp. 2–5 | One app for Assets, Food, Services and Connect; English interface; location permission only when needed with manual area selection; TZS for Tanzania and market-aware availability/currency; calm navy/blue/white design. | Market, location, currency and feature availability are data/configuration concerns, not language selection or separate country deployments. |
| `JAYTRIX-Connect-TRD.pdf`, pp. 2–9 | Recommends Flutter, NestJS modular monolith, PostgreSQL/PostGIS, Prisma, Redis/BullMQ, Firebase Auth as candidate, S3-compatible media, adapters for external providers, and incremental delivery. It explicitly defers microservices, currency conversion and background tracking. | Keep a small-team-operable modular monolith and use provider boundaries. Treat Firebase as a current implementation but keep vendor terms/costs as production decisions. |
| `JAYTRIX-Connect-UI-Flow-Design.pdf`, screens 01–52 | Splash/account recovery; Home and market discovery; asset search/details and two apartment-photo concepts; food discovery, menu, basket/checkout, tracking and order support; service provider/request, visit negotiation/completion/reviews; Friends discovery/profile/report/block; unified inbox; post preview/publication; notifications/profile/no-results. | Preserve end-to-end journeys and their states. Asset galleries, password recovery, phone/social sign-in, rider tracking, and role workspaces need code-level verification; a screen concept alone does not prove an implementation exists. |
| Owner-supplied RBAC specification | `MEMBER` is automatic; more roles require applications and approval; active workspaces can be switched without a second account; Vendor/Restaurant, Service Provider, Delivery Rider, Admin and Super Admin are distinct; organization/staff membership is required; asset listing is not a separate role. | Persist app roles and scoped membership in the application database; never trust a frontend role; do not conflate food vendors with all asset sellers. |

## Documentation versus implementation

### Product, client and identity

| Finding | Status | Evidence and notes |
|---|---|---|
| Flutter/Dart client for web and mobile | **IMPLEMENTED** | `apps/connect/pubspec.yaml`; platform directories under `apps/connect/android`, `ios`, and `web`; responsive navigation in `apps/connect/lib/member_dashboard.dart`, `member_workspace.dart`, and `desktop_layout.dart`. |
| Four Member discovery areas and shared account shell | **PARTIALLY IMPLEMENTED** | `HomeArea` and destination wiring in `apps/connect/lib/main.dart` and `member_dashboard.dart`. Member, food, restaurant, provider and service-request destinations share one `MemberWorkspace`; there is no role-based workspace registry. |
| Official JAYTRIX identity asset | **IMPLEMENTED** | `apps/connect/assets/jaytrix-official-icon.png` is bundled in `pubspec.yaml` and used by the authenticated shell. |
| English UI and email/password authentication | **IMPLEMENTED** | `apps/connect/lib/account_page.dart` and `account_api.dart` use Firebase Identity Toolkit email/password. Browser session state is stored in `sessionStorage` in `browser_session_web.dart`. |
| Phone, Google and Apple sign-in in the UI flow | **NOT IMPLEMENTED** | Shown in UI Flow screens 03–04; the current account page validates email and the client has no phone/social auth flow or corresponding Flutter dependencies. `README.md` also lists these as subsequent work. |
| Password recovery UI flow | **PARTIALLY IMPLEMENTED** | UI Flow screens 05–08 describe email link/phone code, verification and password replacement. `account_api.dart` has email reset request; the full multi-step recovery UI/API flow is not implemented. |
| Permission-timed location and manual area fallback | **PARTIALLY IMPLEMENTED** | Markets/area filters exist, but the Flutter dependency list has no location plugin and no OS permission flow. The TRD and README say permission-based location is future work. |
| Multiple approved role workspaces and switcher | **NOT IMPLEMENTED** | `HomePage` builds a fixed Member destination map; `MemberWorkspace` has a fixed sidebar. No API returns approved role/org workspaces. |

### API, database and domain behavior

| Finding | Status | Evidence and notes |
|---|---|---|
| REST API with `/api/v1` prefix and CORS allowlist | **IMPLEMENTED** | `apps/api/src/main.ts`; `WEB_ORIGIN` is configured in `.env.example`/`compose.yaml`. |
| Explicit Nest feature modules | **PARTIALLY IMPLEMENTED / ARCHITECTURAL RISK** | Domain code is separated into `assets`, `food`, `services`, `connect`, `messages`, `notifications`, and `safety` directories, but `main.ts` registers the controllers/providers in one `AppModule`; there are no independent domain `@Module` boundaries yet. |
| Firebase identity verification and one profile per Firebase UID | **IMPLEMENTED** | `Identity.verify()` calls Firebase Admin `verifyIdToken`; `MemberGuard` resolves UID and suspension; `ProfilesController` upserts `Profile` by `firebaseUid`. `Profile.memberId` is a separate public UUID. |
| Explicit Member role assignment | **PARTIALLY IMPLEMENTED** | Authenticated routes use `MemberGuard` and `Profile`, so the effective default Member behavior exists. There is no `Role`/`UserRole` row or auditable Member assignment. |
| Multi-role RBAC, permission catalogue and role applications | **NOT IMPLEMENTED** | No models/controllers for roles, permissions, grants, application state or user workspace access. `MemberRequest` carries only `admin` and `moderator` booleans. |
| Admin and moderation controls | **PARTIALLY IMPLEMENTED** | `MemberGuard`/`AdminGuard` use `ADMIN_FIREBASE_UIDS`; `ModeratorGuard` uses Firebase moderator metadata or `Profile.moderatorOverride`. `AdminController` changes moderator/suspension flags, activates markets and reads `AdminAction`. No MFA/step-up, dual approval, persisted role grants, Super Admin or emergency-recovery process is enforced. |
| Separate Super Admin | **NOT IMPLEMENTED** | No persisted distinction or protected administrative UI. Admin UIDs are statically configured at process start. |
| Asset ownership and listing CRUD | **IMPLEMENTED; expanded categories migrated in development** | `AssetListing.ownerUid` references `Profile.firebaseUid`; `Listings.save/remove/mine()` scope writes by owner; `DRAFT`/`PUBLISHED`, market/currency, categories, terms and saved assets are present. The reviewed change adds `ELECTRONICS`, `FURNITURE`, `EQUIPMENT` and `OTHER`; migration `202612150001_asset_categories` is applied in the verified development database and must be applied to each other environment before storing these values there. `REAL_ESTATE` is a browse filter grouping HOME/ROOM/LAND, not a stored enum. This correctly avoids `ASSET_OWNER`. |
| Asset approval/moderation and photo gallery | **PARTIALLY IMPLEMENTED / GAP** | Current `ListingStatus` is only `DRAFT`/`PUBLISHED`; there is no approval state or moderation relationship. `AssetListing` has one `coverId`/`CoverObject`, while UI Flow screens 51–52 show multiple property-photo screens. |
| Asset geospatial search | **IMPLEMENTED** | Migrations create PostGIS and a generated `geography(Point,4326)` location with GiST index; `assets/nearby.ts` uses geo queries. Area text and coordinates coexist. |
| Food restaurant/menu and owner workflows | **IMPLEMENTED, WITHOUT APPROVAL/ORG SCOPE** | `FoodRestaurant.ownerUid` references one profile; `FoodCatalog` owner-scopes management and menu writes; restaurant open/availability and menu exist. No organization/staff relation or vendor approval state. |
| Food orders and status history | **IMPLEMENTED, PARTIAL FULFILMENT** | `FoodOrder`, immutable `FoodOrderItem` snapshots, `FoodOrderEvent`, `FoodOrders` transactions/idempotency, merchant-only status transitions and buyer/merchant participant checks exist. Restaurant owner currently controls `OUT_FOR_DELIVERY` and `DELIVERED`. |
| Rider account, assignment, location and delivery workspace | **NOT IMPLEMENTED** | No rider model, module, controller, assignment, rider status, GPS stream, or rider UI. “Deliveries” is a merchant queue, not a rider workspace. |
| Food order-to-restaurant FK | **ARCHITECTURAL RISK** | `FoodOrder.restaurantId` is a scalar `Int` in `apps/api/prisma/schema.prisma` with no Prisma relation/FK to `FoodRestaurant`; merchant/name/market/area snapshots are stored. Treat any proposed FK/backfill/deletion policy as target design, not current integrity. |
| Delivery offer history cardinality | **NOT IMPLEMENTED** | No delivery models exist. Target is one `DeliveryAssignment` row per offer attempt (one order to many historical attempts) plus append-only `DeliveryAssignmentEvent`; a partial unique index and locked transaction enforce at most one `OFFERED`/`ACCEPTED`/`PICKED_UP` offer per order. Reassignment closes prior offer and inserts a new row. |
| Payment gateway and financial ledger | **NOT IMPLEMENTED / SANDBOX ONLY** | `FoodSandboxPayment` and its controller are included only when `FOOD_PAYMENT_SANDBOX=true`, a Firebase Auth emulator is configured and `NODE_ENV !== production`. No external payment adapter/webhook/ledger exists. |
| Service provider discovery, requests, conversations, visits and reviews | **IMPLEMENTED, WITHOUT APPLICATION/ORG APPROVAL** | `ServiceProvider`, `ServiceArea`, `ServiceOption`, `ServiceRequest`, messages, `VisitProposal` and `ServiceReview`; controllers are in `apps/api/src/services`. `ServiceProvider.ownerUid @unique` restricts a profile to one provider row. `FoodRestaurant` instead has `@@unique([ownerUid, clientKey])`, not one restaurant per owner. These current constraints affect proposed organization migration cardinality. |
| Social/Connect profile, discovery, direct messages, blocks and reports | **IMPLEMENTED, WITH PRODUCT BOUNDARY** | `FriendsProfile`, `DirectMessage`, `MemberBlock`, `MemberReport`, `Friends` and safety controllers exist. README explicitly states dating is a separate product mode with market-specific eligibility; age/date fields do not by themselves implement dating eligibility. |
| Unified messages inbox | **IMPLEMENTED** | `messages/inbox.ts` and `messages/threads.ts` combine Friends, service, asset and food conversations with folder/search/paging and archive behavior. Context-specific conversation stores remain separate. |
| In-app notifications and Redis/BullMQ worker | **IMPLEMENTED, IN-APP ONLY** | `MemberNotification`, `service-events.ts`, `notifications/worker.ts`, and `compose.yaml`. Worker polls pending DB rows, enqueues jobs with retries, then marks rows delivered; there is no FCM/email/SMS provider delivery. Redis is not used for application caching in the inspected code. |
| Organizations, staff invitations, scoped membership and ownership transfer | **NOT IMPLEMENTED** | No organization, organization-member, invitation or organization audit entities/routes. Restaurant/provider operations use direct profile owner UID. Proposed rule: `OrganizationMember` is eligibility/status only; all permissions come from scoped `UserRole` assignments mapped through `RolePermission`. Membership suspension denies those grants immediately; it does not create a second permission source. |
| Market-aware currency | **IMPLEMENTED, INCOMPLETE MARKET CONFIG** | `Market` has ISO country/currency fields; item/restaurant/order data store currency and use `Decimal`. The model does not contain time zone, supported-feature flags, unit preferences or payment availability. |
| Timezone consistency | **ARCHITECTURAL RISK** | Some model fields use `@db.Timestamptz(3)` while others are plain Prisma `DateTime`; examples include `FoodOrder.createdAt`, `AssetListing.createdAt` and `ServiceMessage.createdAt`. Standardize and migrate deliberately before multi-market scheduling grows. |
| Object storage | **PARTIALLY IMPLEMENTED** | `assets/covers.ts` normalizes one JPEG/PNG/WebP still image to WebP with Sharp; storage is local `MEDIA_DIR` or optional S3-compatible bucket. No general attachment/gallery model, signed private-document flow, or external malware scanning. |

### API security and engineering quality

| Finding | Status | Evidence and notes |
|---|---|---|
| Backend object ownership/participant checks | **IMPLEMENTED IN MANY DOMAINS** | Listing writes use owner UID; food receipts/status updates scope to buyer or merchant; service receipts/conversations verify participants; safety writes use member UID. Out-of-scope resources often return 404. Preserve this invariant during RBAC changes. |
| Permission-based authorization | **PARTIALLY IMPLEMENTED** | Guards cover authentication/admin/moderation; the domain services enforce owner/participant constraints. There are no permission identifiers, policies or organization-scope checks. |
| Input validation and paging | **IMPLEMENTED, CUSTOM** | `apps/api/src/input.ts` and domain `inputs.ts` perform manual validation, decimal-string amounts, safe pagination and bounded strings. There is no DTO/class-validator or global validation pipe in `main.ts`. |
| Idempotency and state transitions | **IMPLEMENTED IN KEY FLOWS** | Client UUID keys and request fingerprints on listings/orders/requests/messages; transactional locks and explicit food/service state transitions. Keep these protections when adding roles and provider callbacks. |
| Rate limiting | **PARTIALLY IMPLEMENTED** | Shared 30-message-per-minute DB counter and five-reports-per-day limit exist; no general Nest/IP/account throttler for auth, search, uploads or role applications is configured. |
| OpenAPI/Swagger | **NOT IMPLEMENTED** | No Swagger package/bootstrap/decorators in `apps/api/package.json` or `main.ts`; API contracts live in README. |
| External providers behind adapters | **PARTIALLY IMPLEMENTED** | Firebase and S3 are direct SDK integrations (`identity.ts`, `covers.ts`). Maps, payment, email/SMS and push adapters are not present. |
| Health checks | **IMPLEMENTED, PARTIAL** | `health.ts`: `/api/v1/health/live` is process liveness; `/ready` checks DB market reads only. Compose also checks Redis/Auth Emulator and API. Worker has no HTTP/heartbeat endpoint. Production needs API readiness plus worker heartbeat/backlog health; provider outages should not normally fail API liveness/readiness. |
| Tests and CI | **IMPLEMENTED, API-CENTERED** | `apps/api/test/*.test.cjs`, Flutter unit/widget/flow tests and asset integration test exist. `.github/workflows/backend.yml` starts Docker Compose, runs API suites, and verifies DB/auth/media recovery. No deployment workflow or multi-role tests exist. |
| Deployment environments/observability | **PARTIALLY IMPLEMENTED / GAP** | Docker Compose is a development stack with PostGIS, Redis, Auth Emulator, API and notification worker. `apps/api/Dockerfile` is production-shaped, but no staging/production topology, TLS/reverse proxy, secrets service, metrics/tracing, SLOs or release workflow is present. Backup/restore scripts are a strong existing foundation. |

## Second-pass consistency findings

- **Authorization authority:** target `RolePermission` maps capabilities; `UserRole` grants roles at typed account/organization/platform scope; `OrganizationMember` says whether the person belongs/is active and is only an eligibility gate. Relationship labels such as owner/staff do not independently authorize. See SADD §§9–10 and ADR-006/009.
- **Owner transition:** current `FoodRestaurant.ownerUid` and `ServiceProvider.ownerUid` are effective owner checks. After an `organizationId` is populated, `ownerUid` remains creator/legacy lineage and cannot be a fallback. Backfill membership/grants, support unlinked legacy rows only, then cut over; preserve actors and ownership events.
- **Separate state machines:** current `FoodOrderStatus` remains merchant workflow. Payment status and proposed delivery offer status are separate records with separate actors/transactions. A rider action must not directly set payment or merchant order status.
- **Production status:** only the Docker Compose development stack was found. There is no verified production/staging deployment. Existing API readiness checks the DB only; worker health, pool budgets, coordinated DB/media recovery and Redis-loss replay are target requirements.
- **Mermaid validation:** source diagrams are kept in `docs/architecture/diagrams/` and mirrored in the SADD where useful. The environment has no Mermaid CLI/runtime available, so source structure/fences and referenced entities were statically reviewed; renderer compilation remains a tooling limitation, not claimed as completed.

## Key architectural risks and priority

1. **Role escalation and over-broad business access — HIGH.** Any authenticated Member can currently create/manage their own provider profile or restaurant. Introducing a role check without a data-preserving migration would either grant business access too broadly or break existing owners. Backfill current business capabilities before enforcing new roles.
2. **No tenant boundary for businesses — HIGH before multi-staff.** Owner UID currently supplies isolation. Introducing staff requires every restaurant/provider/order route to verify organization membership and resource-to-organization binding; a client-supplied organization ID alone is not authority.
3. **Admin bootstrap and Super Admin gap — HIGH before role applications.** Admin is configured through an environment UID allowlist and moderation is separate. Add a reviewed bootstrap/rotation procedure and protected Super Admin assignment before enabling self-service workflows.
4. **Rider workflow absent — HIGH before promising delivery dispatch.** Current merchant status transitions simulate dispatch and completion. Do not label a merchant queue as rider dispatch or expose customer GPS to a rider until assignment, consent, retention and authorization are specified.
5. **Payment sandbox is not real collection — HIGH before charging customers.** No live provider or webhook verification. Do not represent sandbox confirmation as payment capture or revenue.
6. **Listing moderation/gallery gap — MEDIUM.** Product docs require review and the UI flow includes multiple property photos; schema only supports DRAFT/PUBLISHED and a single cover. Decide approval states and photo counts/storage lifecycle before expanding the listing editor.
7. **Market/time-zone policy — MEDIUM.** Market has only country/currency/active; timestamps are inconsistent. Confirm market timezone, measurement units, payment/provider availability and currency-switch behavior before expanding country support.
8. **Modular-monolith boundaries are conventions, not Nest modules — MEDIUM.** One `AppModule` makes future policy/module wiring easy to couple. Extract feature modules while keeping one deployable API/worker system.
9. **External-provider operations and observability — MEDIUM before public beta.** Current queue only marks in-app notifications delivered; there is no push/email/SMS or end-to-end metrics. Define retry/DLQ/alert ownership before external side effects.

## Recommended implementation order

1. Agree role scopes, membership versus permission semantics, application states, internal owner/admin grants, evidence, privileged bootstrap and organization/resource ownership.
2. Add normalized roles/permissions, applications, assignments, membership and audit records additively; define scoped unique indexes and backfill Member and existing business capabilities.
3. Add backend authorization policies and organization-aware resource scopes while preserving current endpoints during rollout.
4. Add `/me/workspaces` and role application/admin review flows; show only approved assignments in a shared workspace switcher.
5. Implement restaurant and service organization/staff scopes; keep asset ownership a Member capability.
6. Design rider offer history, event log, concurrency constraint and consented location as a separate vertical slice; one order may have many closed offers but at most one active offer.
7. Integrate a payment provider only after commercial, settlement, webhook, refund and reconciliation decisions are approved.

See [SADD v1.0](JAYTRIX_CONNECT_SADD_v1.0.md), [ADRs](ARCHITECTURE_DECISION_RECORDS.md), and [roadmap](IMPLEMENTATION_ROADMAP.md) for proposed target state.
