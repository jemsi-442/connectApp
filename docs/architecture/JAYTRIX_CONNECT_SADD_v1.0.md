# JAYTRIX CONNECT — TECHNICAL REQUIREMENTS & SOFTWARE ARCHITECTURE DOCUMENT

| Document field | Value |
|---|---|
| Version | 1.0 |
| Status | Architecture assessment and proposed target; product-owner decisions listed in §20 remain open |
| Assessment baseline | Repository working tree, 15 December 2026 |
| Product | JAYTRIX Connect |
| Primary references | `JAYTRIX-Connect-Design-Brief.pdf`; `JAYTRIX-Connect-TRD.pdf`; `JAYTRIX-Connect-UI-Flow-Design.pdf` |
| Supplemental product direction | Owner-supplied multi-role/RBAC specification |

## 1. Purpose and reading guide

This document upgrades the existing recommendation TRD into an implementation-oriented architecture while preserving its modular-monolith, Flutter, NestJS, PostgreSQL/PostGIS, Prisma, Firebase Authentication, Redis/BullMQ and provider-adapter direction.

Every statement is classified in context as one of:

- **Current:** verified in the inspected code or repository configuration.
- **Required:** stated by the project references or owner-supplied RBAC direction.
- **Proposed:** architecture recommended for implementation, not a claim about current code.
- **Open:** requires product-owner or operational confirmation.

The evidence inventory and feature-by-feature comparison are in [ARCHITECTURE_GAP_ANALYSIS.md](ARCHITECTURE_GAP_ANALYSIS.md). Decision rationale is in [ARCHITECTURE_DECISION_RECORDS.md](ARCHITECTURE_DECISION_RECORDS.md); sequencing and acceptance criteria are in [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md). Mermaid source files are in `diagrams/`.

## 2. Product scope and objectives

JAYTRIX Connect is one global-capable platform for people and community connections, assets, food delivery, services, messaging and notifications. The first market is Tanzania, using TZS. The product interface is English-only in the current direction. Market, location, currency, time zone and feature availability are configured separately from language.

### 2.1 Product objectives

1. Give a person one account, one central profile and one unique application identity.
2. Let a Member use core discovery and transactions, including posting assets, without applying for a separate asset-owner role.
3. Add business/provider/rider/admin capabilities through approved roles and scoped workspaces; do not create duplicate user accounts.
4. Preserve a coherent flow from discovery to details, action, messaging, status and profile/settings.
5. Operate a small-team-friendly modular monolith and add infrastructure only when a proven need warrants it.

### 2.2 Product surfaces

| Surface | Required behavior | Current code status |
|---|---|---|
| Home and account | Sign-up/sign-in, one member profile, discovery and settings | Email/password and profile shell exist; phone/social auth and full recovery flow are not complete. |
| Assets | Search/browse by market and area, view listing details, save, contact, create/manage own listing | Core listing lifecycle, PostGIS nearby search, saved items and messaging exist; current schema supports one cover photo and DRAFT/PUBLISHED only. |
| Food | Restaurant discovery/menu, quote, checkout, order status and support conversation | Catalog, merchant management, orders, status timeline, conversations and in-app notifications exist; real payment and rider dispatch do not. |
| Services | Provider discovery/profile, request, conversation, visit negotiation, completion and reviews | These flows are represented in API and Flutter. Provider approval and organization staffing are not modeled. |
| Connect | Friends discovery/profile, messaging and safety controls | Friends profile/discovery, direct messaging, block/report exist. Dating is a separate mode and requires market-specific eligibility decisions. |
| Cross-cutting | Messages, notifications, role applications, admin review, organization management | Unified inbox and in-app notifications exist; role applications/role switcher/organization administration are proposed. |

The 52 numbered concepts in the UI Flow PDF include account recovery, asset and apartment photos, food basket/order support, service visit/review, Friends report/block, unified messages, notifications and profile/settings. They are requirements/design references, not evidence that every screen is implemented.

## 3. Functional requirements

### FR-1 Identity and account

- **Current:** a Firebase-authenticated identity maps to one `Profile` and one public `memberId`.
- **Required target:** a newly registered person receives `MEMBER` automatically. The current code has no persisted Member role assignment.
- **Required target:** a person may hold multiple active, approved roles at the same time.
- Role requests are persisted, reviewed and auditable. Admin/Super Admin cannot be self-assigned.
- The backend derives identity and authorization from the verified token and persisted assignments; it never trusts a frontend role claim.

### FR-2 Workspace access

- The authenticated client displays the Member workspace and any approved, active role/org workspaces.
- A workspace switch changes the client context without signing out or changing identity.
- Every organization-scoped API request is authorized against current membership and resource scope. Hiding a menu item is not access control.

### FR-3 Assets

- Asset create/edit/delete and seller contact remain Member capabilities.
- Listing owner is the creating Member (`ownerUid`/user ID); do not add `ASSET_OWNER`.
- Support sale/rent terms, market-native currency, categories, listing lifecycle, saved items and contact.
- Add review/approval and multi-photo gallery only after the approval and media policies are agreed.

### FR-4 Food, services and delivery

- Food vendors/restaurants manage restaurant data and order fulfilment subject to approved role and organization membership.
- Service providers manage service profiles, coverage, options, incoming requests, schedules, conversations, completion and reviews.
- Delivery Rider receives an explicit assignment, accepts/rejects according to policy, confirms pickup, updates progress and confirms handoff. Rider access to customer location is limited to an active assignment and defined retention window.
- Current merchant-driven order status must remain compatible until rider dispatch is implemented.

### FR-5 Social, messages and safety

- Preserve Friends discovery and messaging while keeping any future dating mode as a separately configured mode.
- Maintain object/participant checks for all conversation types; blocks prevent new contact while preserving permitted history.
- Notification inbox events remain durable in PostgreSQL. Push/email/SMS are separate provider integrations.

### FR-6 Administration and organizations

- Admin reviews role applications, operates moderation and support functions within assigned permissions.
- Super Admin has a separately controlled system-governance permission set.
- Restaurants and service businesses can have multiple authorized staff without sharing a password or account.
- Asset posts continue to be attributable to a member; any organization affiliation for business inventories is an open policy, not a new owner role.

## 4. Non-functional requirements

| Attribute | Requirement / acceptance direction |
|---|---|
| Security | TLS in production; Firebase token verification; least-privilege authorization at route, object, participant and organization scope; secrets remain server-side. |
| Privacy | Minimize stored personal/location data; request GPS only in context; document consent, use, retention and deletion for each location workflow. |
| Reliability | Database is source of truth for orders, payments, role grants and notification events. Queue work must be retryable and idempotent. Backups require tested restoration. |
| Performance | Use cursor pagination and query plans/indexes. Define approved API p95, availability, queue-age and recovery targets before public pilot; current project has no verified SLO values. |
| Scalability | Keep API and worker stateless where possible; scale replicas independently only after database/queue capacity and operational demand are measured. |
| Accessibility | Support keyboard navigation, focus, screen readers, dynamic text, contrast and comfortable touch targets across Flutter targets. |
| Compatibility | Add roles and organizations additively. Existing Member data, routes, listing ownership, conversations and order history must survive migration. |
| Maintainability | Separate NestJS feature modules and authorization policies while retaining one deployable API. Keep infrastructure and vendor adapters replaceable. |
| Observability | Record request ID, actor/organization context and outcome without logging passwords, auth tokens, message bodies or precise location by default. Alert on worker backlog, payment callback failures and backup failures. |

Numeric service objectives, recovery point/time objectives, data retention and support SLAs are **open decisions**; see §20.

## 5. Technology foundation

| Concern | Current implementation | Target direction |
|---|---|---|
| Client | Flutter/Dart; `http`; responsive web/mobile layouts | Keep a shared Flutter client. Treat web as a signed-in app; use a separate SEO surface only if public indexed listings/marketing become a launch requirement. |
| API | Node.js 22 container, NestJS 11, TypeScript | Keep versioned REST API under `/api/v1`; split code into real Nest feature modules, not deployable microservices. |
| Persistence | PostgreSQL through Prisma 6; PostGIS extension and raw parameterized SQL for geo | Keep PostgreSQL as source of truth. Use Prisma for supported CRUD; isolate parameterized PostGIS SQL where needed. |
| Identity | Firebase Authentication; Flutter email/password calls Identity Toolkit; Nest verifies Firebase ID tokens | Retain central Firebase UID identity unless cost, legal, operational or product evidence changes the decision. Store application roles in PostgreSQL, not client state or long-lived claims. |
| Queue | Redis 7 + BullMQ notification worker | Keep Redis for asynchronous jobs and selected short-lived cache/rate-limit needs. Do not make Redis the source of truth. |
| Media | Sharp converts listing cover to WebP; local volume or optional S3-compatible bucket | Generalize only after media requirements are approved; store metadata in PostgreSQL and bytes in object storage. Add quotas, lifecycle and access policy. |
| External providers | Firebase Admin and AWS S3 SDK are direct integrations; no Maps/payment/push adapter exists | Define narrow ports for payment, maps/geocoding, push/email/SMS and storage where provider changes/operations warrant it. Do not add unused abstraction layers. |
| Local infrastructure | Docker Compose: PostGIS, Redis, Firebase Auth Emulator, API, notifications worker | Keep Compose for development/CI. Production topology and managed-service choices are open. |

## 6. Architecture principles and decisions

1. **One identity, multiple grants.** Firebase UID is the authenticated subject. `Profile` remains the application profile; roles are many-to-many assignments.
2. **Member first.** Member capabilities include browsing and posting assets. Vendor/Restaurant is for food-business operations, not every seller.
3. **Server owns authority.** The client may request a workspace context; the server resolves current role, membership, resource ownership and policy.
4. **Organizations scope people, not passwords.** A restaurant/company is a tenant resource with staff membership and organization-scoped grants.
5. **Modular monolith.** Domain boundaries are explicit in code/API/data; initially one API deployment, one or more worker processes.
6. **Database is authoritative.** Orders, state transitions, role applications/assignments, payment records, audit events and notification intent are persisted transactionally.
7. **External side effects are adapters.** Verify signed callbacks, persist idempotency records, enqueue asynchronous work and reconcile uncertain provider outcomes.
8. **Privacy by purpose.** Location, messages, identity and documents are accessible only to the participants and operational roles that require them.
9. **Additive migrations.** Backfill, dual-read/verify, switch authorization, then retire compatibility paths in a separately reviewed release.

## 7. System and component architecture

### 7.1 System context

```mermaid
flowchart LR
  Member[Member / customer]
  Vendor[Vendor / restaurant staff]
  Provider[Service provider / staff]
  Rider[Delivery rider]
  Admin[Admin / Super Admin]
  Flutter[Flutter web and mobile]
  API[NestJS versioned REST API]
  DB[(PostgreSQL + PostGIS)]
  Redis[(Redis + BullMQ)]
  Worker[Notification / async workers]
  Auth[Firebase Authentication]
  Media[Local media / S3-compatible object storage]
  Adapters[Future Maps / payment / push / email / SMS providers]

  Member --> Flutter
  Vendor --> Flutter
  Provider --> Flutter
  Rider --> Flutter
  Admin --> Flutter
  Flutter -->|ID token + HTTPS| API
  Flutter -->|sign-in / refresh| Auth
  API -->|verify identity token| Auth
  API --> DB
  API --> Redis
  Redis --> Worker
  Worker --> DB
  API --> Media
  Worker --> Adapters
  API -. provider interfaces after approval .-> Adapters
```

This separates present components from future integrations: Firebase, PostgreSQL/PostGIS, Redis/BullMQ and media storage exist; Maps, live payment, FCM/email/SMS and rider tracking are not current integrations.

### 7.2 Proposed component boundaries

```mermaid
flowchart TB
  subgraph Client[Flutter client]
    Shell[Authenticated shell + workspace switcher]
    MemberUI[Member discovery / profile]
    AssetUI[Assets]
    FoodUI[Food / restaurant]
    ServiceUI[Services]
    RiderUI[Rider workspace - proposed]
    AdminUI[Admin workspace - proposed]
  end
  subgraph API[NestJS modular monolith]
    Identity[Identity / Profile]
    Access[Roles / Permissions / Organizations]
    Asset[Assets]
    Food[Food / Orders]
    Service[Services]
    Delivery[Delivery - proposed]
    Connect[Connect / Safety]
    Messaging[Messaging / Notifications]
    Payments[Payments - provider pending]
    Admin[Administration / Audit]
  end
  DB[(PostgreSQL + PostGIS)]
  Queue[(Redis / BullMQ)]
  Storage[(Object storage)]
  Shell --> Identity
  Shell --> Access
  MemberUI --> Asset
  AssetUI --> Asset
  FoodUI --> Food
  ServiceUI --> Service
  RiderUI --> Delivery
  AdminUI --> Admin
  Identity --> Access
  Asset --> DB
  Food --> DB
  Service --> DB
  Delivery --> DB
  Connect --> DB
  Messaging --> DB
  Admin --> DB
  Asset --> Storage
  Messaging --> Queue
  Food --> Queue
  Service --> Queue
```

Current source files are domain-separated, but `apps/api/src/main.ts` still declares the controllers/providers in one `AppModule`. The feature-module boxes above are the target code organization, not six deployable services.

### 7.3 Request lifecycle and error flow

1. Flutter sends HTTPS REST request with Firebase ID token in `Authorization: Bearer`.
2. Identity guard verifies token signature/issuer/audience/expiry with Firebase Admin and resolves the Firebase UID.
3. Profile/account guard rejects suspended accounts and constructs an immutable request principal.
4. Proposed access policy resolves permission and organization membership from PostgreSQL for the requested operation; it verifies object ownership/participant and market scope.
5. Controller validates DTO, path/query/body and idempotency key; domain service executes transaction using Prisma or parameterized SQL.
6. The transaction commits business state and durable events/outbox records. Queue workers perform retryable external side effects.
7. API returns a DTO with approved fields. Typed exceptions map to a stable error body; unhandled errors return a generic 500 and correlation ID.

Current NestJS exceptions and custom validators exist; a shared versioned error envelope and generated OpenAPI contract are proposed.

## 8. Backend module architecture

| Module boundary | Responsibilities | Important entities | Current evidence / API boundary |
|---|---|---|---|
| Identity & Profile | Verify Firebase identity, open profile, account state and current actor | `Profile` | `Identity`, `MemberGuard`, `ProfilesController`; `PUT /me`, `GET /me/access`. Current auth is in shared API wiring, not a separate Nest feature module. |
| Roles & Permissions | Role catalogue, permission catalogue, assignments, application workflow, policy evaluation, workspace resolution | Proposed `Role`, `Permission`, `RolePermission`, `UserRole`, `RoleApplication` | No current module or tables. Proposed `/me/workspaces`, `/me/role-applications`, `/admin/role-applications`. |
| Organizations | Restaurant/company/service-business records, staff invitations, membership, scoped policies, ownership transfer | Proposed `Organization`, `OrganizationMember`, `OrganizationInvitation`, `OrganizationAuditLog` | No current organization model/routes. |
| Assets | Listing authoring, search/geo discovery, saved items, covers, buyer-seller inquiries | `AssetListing`, `SavedAsset`, `CoverObject`, `AssetConversation`, `AssetMessage` | `assets/controllers.ts`, `listings.ts`, `saved.ts`, `covers.ts`; public `/assets`, member `/me/assets`, `/me/saved/assets`. Owner is a profile UID. |
| Food / Restaurant | Restaurant/menu catalog, availability, pricing, restaurant-scoped staff actions | `FoodRestaurant`, `FoodMenuItem` | `food/controllers.ts`, `catalog.ts`; `/food/restaurants`, `/me/food/restaurants`. Current direct owner UID scope. |
| Orders & Fulfilment | Basket quote, order creation, immutable receipt, restaurant status lifecycle and history | `FoodOrder`, `FoodOrderItem`, `FoodOrderEvent` | `food/order-controller.ts`, `orders.ts`; `/me/food/orders`, `/me/food/incoming-orders`. Rider dispatch is not part of current implementation. |
| Service Marketplace | Provider profile, coverage, service options, requests, visit proposals, reviews | `ServiceProvider`, `ServiceArea`, `ServiceOption`, `ServiceRequest`, `VisitProposal`, `ServiceReview` | `services/controllers.ts`, `providers.ts`, `requests.ts`, `visits.ts`, `reviews.ts`; `/services/providers`, `/me/services`. |
| Delivery & Rider | Rider availability, assignments, pickup/handoff, delivery status, consented location and history | Proposed `RiderProfile`, `DeliveryAssignment`, `DeliveryEvent`, optional `RiderLocationSample` | No current module/model/route. Proposed `/me/deliveries`, `/rider/assignments`; details require product decisions. |
| Connect & Safety | Friends profile/discovery, social messages, blocks, reports and moderation | `FriendsProfile`, `DirectMessage`, `MemberBlock`, `MemberReport` | `connect/*`, `safety/*`; `/connect/friends`, `/me/blocks`, `/me/reports`, `/moderation/reports`. Dating eligibility is a separate open product mode. |
| Messaging | Context conversations for assets, food and services; unified inbox, read/archive semantics | `AssetConversation`, `AssetMessage`, `FoodMessage`, `ServiceMessage`, `DirectMessage` | `messages/inbox.ts`, `messages/threads.ts` and domain conversation controllers; `/me/messages` plus context routes. |
| Notifications | Durable in-app notifications, unread state, queue dispatch and future delivery adapters | `MemberNotification`, future outbox/delivery-attempt records | `notifications/controller.ts`, `service-events.ts`, `worker.ts`; current worker marks inbox events delivered, no push/email/SMS integration. |
| Payments & Transactions | Quote-to-payment state machine, provider attempts, verified webhooks, refunds/reconciliation | Current `FoodSandboxPayment`; proposed `Payment`, `PaymentAttempt`, `PaymentEvent`, `Refund` | Sandbox controller is development-only. No live gateway/webhook/ledger route exists. |
| Administration & Moderation | Member suspension, moderator access, market activation, report decisions, role approvals and governance | `AdminAction`, `MemberReport`; future `AuditLog`, `RoleApplication` | `admin.ts`, `safety/moderation.ts`; role approval UI/workflow and Super Admin are absent. |

Module dependencies should point inward to domain/application services and shared identity/policy contracts. Avoid cross-module direct table writes; use domain services and transactions for cross-domain invariants such as order+payment and role approval+assignment.

## 9. Identity, roles and authorization

### 9.1 Identity model

- **Identity provider subject:** Firebase UID. Firebase remains responsible for credential storage, sign-in and ID-token issuance.
- **Application account:** one `Profile` keyed by Firebase UID, with a stable public UUID `memberId` and one display profile. Do not create a second login for a vendor, rider or provider.
- **Member:** default role/capability on account creation. The existing `Profile` can remain the canonical principal row during additive rollout; a redundant `users` table is not required merely to name it “user.”
- **Role assignment:** proposed database row linking a principal to a role, explicit `scopeType` (`ACCOUNT`, `ORGANIZATION`, `PLATFORM`), optional organization ID, grant status, approver, timestamps and source. `Role.allowedScope` constrains which scope types a role can use; account/platform grants are not inferred from a NULL organization ID.
- **Permission:** named operation such as `restaurant.order.update`, `service.request.manage`, `delivery.assignment.accept`, `role_application.review`, `market.manage`.

The client may send selected workspace and organization context for navigation, but the backend must resolve the allowed assignment from current database state. Do not trust `role`, `admin`, `permissions` or `organizationId` supplied in JSON as authority. Prefer organization IDs in resource paths or a dedicated context header, then load and validate membership on every protected operation.

Use application-database role assignments rather than Firebase custom claims for dynamic roles: approvals, suspension and revocation should take effect without waiting for a long-lived ID token to refresh. Firebase claims may be retained only as identity-provider metadata/compatibility during migration, not as the new source of application authorization.

### 9.2 Role and permission matrix

| Role | Scope | Core permissions (examples) | Assignment rule |
|---|---|---|---|
| `MEMBER` | User/global | Discover assets/food/services/people; post and manage own asset listings; buy/order/request; message; profile/privacy/safety | Automatically active at registration; never removed by business-role changes. |
| `VENDOR_RESTAURANT` | Organization | Manage assigned restaurant profile/catalog; process only that organization's orders; sales/report views allowed to assigned staff | Application, evidence review and organization assignment; owner/staff permissions can differ. |
| `SERVICE_PROVIDER` | User or organization | Manage provider profile/options/availability; read and respond to assigned incoming service requests; complete visits/reviews | Application/approval. Personal provider profile remains possible if approved product policy allows it. |
| `DELIVERY_RIDER` | User, optionally delivery organization | Manage rider availability; accept only eligible assignments; update pickup/delivery; read delivery location only during authorized assignment | Separate onboarding and verification; do not infer from restaurant membership. |
| `ADMIN` | Platform | Review applications; moderate; manage users/listings/markets/orders according to explicit grants | Provisioned by a Super Admin/controlled operations; not public self-registration. |
| `SUPER_ADMIN` | Platform | Manage admin grants, role/permission catalogue and high-risk global settings | Restricted out-of-band/bootstrap and high-assurance authentication; never self-assigned. |

Role names should use stable internal identifiers. The product-facing wording “Vendor / Restaurant” can map to one role family plus organization-specific permissions. Whether a vendor is automatically a restaurant operator, and whether each restaurant needs a distinct organization, are open decisions.

#### Sample permission matrix (proposed)

`RolePermission` is the single source mapping role codes to permission codes. `UserRole` is the single source granting a role to a person at typed account, organization or platform scope. `OrganizationMember` records membership and eligibility only; its relationship kind (owner/staff) is descriptive and never independently grants API permissions. The internal `ORG_OWNER`/`ORG_ADMIN` codes are proposed scoped grants without standalone product workspaces; membership relationship `STAFF` remains descriptive only. Business operations require the applicable Vendor/Provider role grant. If owners need different catalog/order powers from staff, add explicit scoped role codes/permission mappings rather than authorizing from `OrganizationMember.relationshipKind`. The policy engine intersects the scoped role grant with active membership and resource scope. This avoids duplicate permission booleans on membership rows, profile fields, JWT claims and frontend workspace state.

| Permission family | `MEMBER` | `VENDOR_RESTAURANT` | `SERVICE_PROVIDER` | `DELIVERY_RIDER` | `ORG_OWNER` | `ORG_ADMIN` | `ADMIN` | `SUPER_ADMIN` |
|---|---|---|---|---|---|---|---|---|
| `asset.listing.create/manage_own` | Own listings | Same Member capability | Same Member capability | Same Member capability | Same Member capability | Same Member capability | — | — |
| `food.catalog.manage` | — | Assigned organization only | — | — | — | — | — | — |
| `food.order.process` | Buy/view own | Assigned organization orders | — | — | — | — | — | — |
| `service.profile.manage` | — | — | Own approved profile or assigned organization | — | — | — | — | — |
| `service.request.process` | Create/view own | — | Assigned provider requests | — | — | — | — | — |
| `delivery.availability.manage` | — | — | — | Own rider profile | — | — | — | — |
| `delivery.assignment.act` | — | — | — | Assigned active offers only | — | — | — | — |
| `organization.member.manage` | — | — | — | — | Assigned organization only | Assigned organization only | — | — |
| `role_application.submit` | Self-requestable roles | — | — | — | — | — | — | — |
| `role_application.review` | — | — | — | — | — | — | Explicit review grant; cannot decide own request | Explicit grant only |
| `moderation.report.decide` | — | — | — | — | — | — | Explicit moderation grant | Explicit grant only |
| `market.manage` | — | — | — | — | — | — | Explicit grant only | Explicit governance grant + step-up |
| `rbac.admin_grant` / `rbac.policy_manage` | — | — | — | — | — | — | **Never** | Restricted; dual approval + step-up |
| `audit.read_sensitive` | — | — | — | Own assignment history | Assigned org only | Assigned org only | Explicit scope-limited grant | Explicit audited grant + step-up |

This is a proposed reference matrix, not a claim that these permission codes exist today. A role never bypasses resource ownership, organization scope, market rules or state transitions. Super Admin is not a generic impersonation or unrestricted data-access role.

### 9.3 Authorization layers

Authorization is the intersection of:

1. Valid Firebase identity and active account state.
2. Required permission for the action.
3. Required role assignment and assignment status.
4. Organization membership and membership status, if scoped.
5. Resource ownership/participant relation (listing owner, order buyer/merchant, service request customer/provider, conversation participant).
6. Market/availability policy and valid state transition.

Enforce at controller/policy and domain-service/repository boundaries for high-risk writes. Query by `(resourceId, orgId)` or `(resourceId, ownerUid)` so an untrusted ID cannot load an out-of-scope row. Return non-disclosing 404 for inaccessible objects where the existing API convention does so. Audit high-risk grant, suspension, review, finance and ownership-transfer operations.

#### Authoritative model and membership interaction

- **`RolePermission`:** authoritative role-to-permission catalogue. Do not duplicate permission booleans on `OrganizationMember`, the profile, Firebase claims or client workspace objects.
- **`UserRole`:** authoritative grant to a Profile. `Role.allowedScope` and `UserRole.scopeType` distinguish `ACCOUNT`, `ORGANIZATION` and `PLATFORM`; only organization-scoped grants carry `organizationId`. A NULL organization ID alone never identifies platform authority. `MEMBER` is account-scoped, Vendor is organization-scoped, Service Provider/Rider may be account- or organization-scoped, and Admin/Super Admin are platform-scoped. A scoped grant is effective only when membership is active and the target resource belongs to the same organization.
- **`OrganizationMember`:** authoritative membership lifecycle (`INVITED`, `ACTIVE`, `SUSPENDED`, `REMOVED`) plus descriptive relationship kind (`OWNER`, `ADMIN`, `STAFF`). Relationship kind is not a permission. Administrative capabilities must be explicit scoped role grants. Use internal `ORG_OWNER` and `ORG_ADMIN` role codes (no separate user login/workspace) when approved; these grant organization administration only. `STAFF` remains a descriptive membership kind. Vendor/Provider permissions require their own scoped business role grant. If per-staff business permissions are needed, introduce explicit permission-mapped role codes instead of using membership kind as authorization.
- **Deny precedence:** deny if the account is suspended, the assignment is not active, membership is absent/inactive, the resource scope mismatches, permission is absent, or the requested state transition is invalid. There is no owner bypass.
- **Suspension/removal:** membership suspension denies all organization-scoped grants immediately because each request checks current membership. Keep grant rows for audit; reactivation may restore them if policy allows. Permanent removal revokes scoped grants in the same transaction as membership removal. Record actor, reason and timestamp.

Examples: a Vendor assignment for Organization A cannot update B's menu; an active `STAFF` membership without a matching role grant cannot process orders; a stale workspace selection cannot bypass a suspended membership; and a global Admin cannot mutate an order without an explicit domain permission and valid state policy.

### 9.4 Role application lifecycle

Keep two distinct state machines:

| Record | States | Meaning |
|---|---|---|
| `RoleApplication` | `PENDING`, `UNDER_REVIEW`, `APPROVED`, `REJECTED`, optionally `WITHDRAWN` | Review decision. `SUSPENDED` is not an application state; `APPROVED` does not mean access is still active. |
| `UserRole` | `ACTIVE`, `SUSPENDED`, `REVOKED` | Effective grant lifecycle. Revoked rows are immutable history; reactivation requires an explicit reviewed action/new grant. |
| `OrganizationMember` | `INVITED`, `ACTIVE`, `SUSPENDED`, `REMOVED` | Eligibility for one organization, independent of role approval. |

1. A Member applies only for a `selfRequestable` role; Admin/Super Admin are not self-requestable.
2. The API validates evidence and scope, creates `PENDING`, and enforces one unresolved request per applicant, role and scope.
3. A reviewer with `role_application.review` sets `UNDER_REVIEW`, then approves or rejects with reason. Compare reviewer UID to applicant UID server-side to prevent self-approval.
4. Approval, active assignment creation and audit event commit in one transaction. The workspace appears only after commit. A required but inactive organization membership prevents activation. For a first-time organization owner, the reviewed workflow may atomically activate a pre-created pending organization, owner membership and grants; otherwise applications must target an existing organization in which the applicant has active membership. This creation/approval policy remains a product decision.
5. Rejection creates no grant; reapplication follows approved cooldown/evidence policy.
6. Suspension immediately denies the assignment on the next request. Resolve current grants from PostgreSQL; if a cache is later used, it requires versioned invalidation before the suspension response succeeds.
7. Revocation sets `REVOKED`, actor, reason and timestamp. Reactivation creates a new reviewed grant or an explicit audited reactivation event; never erase revocation history.

### 9.5 Workspace switching

`GET /api/v1/me/workspaces` should return the Member workspace plus active approved role/org workspaces with display name, role label, organization summary and granted capabilities. Flutter adds a compact switcher to the authenticated utility/header area. Selecting a workspace is client navigation only; every API call remains authorized independently. Store selection as a convenience only, never as a permission cache. A direct route to an unavailable workspace should return to a safe Member page with an access explanation.

## 10. Organization and multi-tenant architecture

**Proposed target:** represent restaurants and service businesses as Organizations rather than shared accounts. A business has a stable organization ID, lifecycle/verification state, members and audit history. Staff authenticate with personal Firebase identities and receive scoped memberships.

### 10.1 Proposed organization rules

- `Organization` stores type, legal/display name, market, status, verification metadata and timestamps.
- `OrganizationMember` links Firebase UID/Profile to organization with status (`INVITED`, `ACTIVE`, `SUSPENDED`, `REMOVED`) and descriptive relationship kind (`OWNER`, `ADMIN`, `STAFF`). It is membership/eligibility only, not a second permission source.
- `UserRole` carries every role grant. Business roles are organization-scoped; `RolePermission` maps role codes to capabilities. Active membership gates, but does not grant, those capabilities. Organization-management rights are explicit scoped permissions.
- Invitations use single-use expiring tokens stored hashed; accept requires the invitee's authenticated account. Do not send an invitation that grants platform-wide role authority.
- Organization-scoped `UserRole` grants are effective only while membership is active. Suspension denies immediately while retaining assignment history; removal revokes scoped grants in the same transaction.
- Restaurant/provider resources gain `organizationId`; creator UID and later actor UIDs remain recorded separately. During rollout, `ownerUid` supplies legacy ownership/creator attribution. Once `organizationId` is set, `ownerUid` is not an authorization fallback.
- All reads and writes scope by organization ID and current membership. Cross-tenant tests cover list, detail, update, media, orders, messages and staff management.
- Ownership transfer requires current-owner authorization, destination acceptance, transactional transfer and immutable audit event. Past orders/messages retain historical actor and organization snapshots.
- Migrate owner-based routes by backfilling an organization and legacy-owner membership/grants; deploy code supporting linked and unlinked rows; allow legacy `ownerUid` checks only for rows with no organization; require active membership + permission + object scope for linked rows; compare behavior; then remove legacy authorization. Old URL shapes may remain temporarily, but organization scope is resolved server-side. Never fall back to `ownerUid` after a linked resource fails policy.
- Avoid “tenant ID” as a client-controlled filter that silently bypasses policy. Derive tenant authority on each request.

### 10.2 Proposed organization endpoints

`POST/GET /api/v1/organizations`, `GET/PATCH /api/v1/organizations/:id`, `POST /api/v1/organizations/:id/invitations`, `GET /api/v1/organizations/:id/members`, `PATCH/DELETE /api/v1/organizations/:id/members/:memberId`, and a separate ownership-transfer action. These routes do not exist today. Invitation, organization creation, verification and transfer policy require approval before implementation.

#### Restaurant/provider ownership semantics

- **Current:** `FoodRestaurant.ownerUid` and `ServiceProvider.ownerUid` reference `Profile.firebaseUid` and are used by current owner-based operations. `FoodOrder.merchantUid` records the merchant actor; service requests reference provider IDs and snapshot provider/service labels.
- **Target:** `organizationId` identifies the restaurant/provider business. People continue using individual Profiles. `ownerUid` is retained during migration for lineage and legacy lookup, not as a second permission source after cutover.
- **History:** add append-only membership/ownership events with actor UID, previous/new owner or member, action, reason and timestamp. Transfers never rewrite historical order, message or service-request actors.

## 11. Database architecture

### 11.1 Current database

PostgreSQL is accessed through Prisma. Migrations install PostGIS; listing latitude/longitude generate a stored `geography(Point,4326)` and GiST index. Parameterized raw SQL is used for geo and transactional locking. Current models cover profiles, markets, assets/saves/covers, restaurants/menu, food orders/events/messages, service providers/areas/options/requests/visits/reviews, Friends profiles, direct/context messages, notifications, blocks/reports and admin actions.

In the audited working tree, `AssetCategory` and migration `202612150001_asset_categories` add `ELECTRONICS`, `FURNITURE`, `EQUIPMENT` and `OTHER`. Development verification confirms all 26 migrations are applied and the schema is up to date, including this category migration. Each other environment must apply it before storing these values. `REAL_ESTATE` is an API browse alias for `HOME`, `ROOM` and `LAND`; it is not stored as an enum value.

Schema check: `FoodOrder.restaurantId` is currently a scalar `Int` without a Prisma relation/FK to `FoodRestaurant`; order rows also retain merchant, restaurant-name, market and area snapshots. A nullable/backfilled restaurant FK is proposed, with deletion behavior to be decided. The current schema does not enforce this relation.

### 11.2 Target entity model

```mermaid
erDiagram
  PROFILE ||--o{ USER_ROLE : receives
  ROLE ||--o{ USER_ROLE : assigned_as
  ROLE ||--o{ ROLE_PERMISSION : grants
  PERMISSION ||--o{ ROLE_PERMISSION : included_in
  PROFILE ||--o{ ROLE_APPLICATION : requests
  ROLE ||--o{ ROLE_APPLICATION : requested
  ORGANIZATION ||--o{ ORGANIZATION_MEMBER : contains
  PROFILE ||--o{ ORGANIZATION_MEMBER : joins
  ORGANIZATION ||--o{ ORGANIZATION_INVITATION : issues
  PROFILE ||--o{ ASSET_LISTING : owns_current
  PROFILE ||--o{ FOOD_RESTAURANT : owns_current
  PROFILE ||--o| SERVICE_PROVIDER : owns_current_unique
  PROFILE ||--o{ FOOD_ORDER : buyer_current
  PROFILE ||--o{ FOOD_ORDER : merchant_snapshot_current
  PROFILE ||--o{ SERVICE_REQUEST : customer_current
  PROFILE ||--o{ SERVICE_MESSAGE : sender_current
  ORGANIZATION ||--o{ ORGANIZATION_MEMBER : contains_proposed
  PROFILE ||--o{ ORGANIZATION_MEMBER : joins_proposed
  ORGANIZATION ||--o{ USER_ROLE : scopes_proposed
  ORGANIZATION ||--o{ ORGANIZATION_INVITATION : issues_proposed
  ORGANIZATION ||--o{ FOOD_RESTAURANT : operates_proposed
  ORGANIZATION ||--o{ SERVICE_PROVIDER : operates_proposed
  SERVICE_PROVIDER ||--o{ SERVICE_REQUEST : receives_current
  SERVICE_REQUEST ||--o{ SERVICE_MESSAGE : contains_current
  SERVICE_REQUEST ||--o{ VISIT_PROPOSAL : schedules_current
  SERVICE_REQUEST ||--o| SERVICE_REVIEW : receives_current
  FOOD_RESTAURANT ||--o{ FOOD_MENU_ITEM : offers
  FOOD_RESTAURANT ||--o{ FOOD_ORDER : receives_target_relation
  FOOD_ORDER ||--o{ FOOD_ORDER_ITEM : snapshots
  FOOD_ORDER ||--o{ FOOD_ORDER_EVENT : records
  FOOD_ORDER ||--o| FOOD_SANDBOX_PAYMENT : sandbox_payment_current
  FOOD_ORDER ||--o{ DELIVERY_ASSIGNMENT : has_offer_history
  FOOD_ORDER ||--o{ PAYMENT_ATTEMPT : has_payment_attempts
  PAYMENT_ATTEMPT ||--o{ PAYMENT_EVENT : records
  DELIVERY_ASSIGNMENT ||--o{ DELIVERY_ASSIGNMENT_EVENT : records
  PROFILE ||--o{ DELIVERY_ASSIGNMENT : rides
  PROFILE ||--o{ DELIVERY_ASSIGNMENT_EVENT : acts
  PROFILE ||--o{ AUDIT_LOG : acts
  ORGANIZATION ||--o{ AUDIT_LOG : scopes

  PROFILE {
    string firebase_uid PK
    uuid member_id UK
    string display_name
    boolean suspended
  }
  ROLE {
    string code PK
    string allowed_scope
    boolean self_requestable
  }
  ROLE_PERMISSION {
    string role_code FK
    string permission_code FK
  }
  PERMISSION {
    string code PK
    string resource
    string action
  }
  USER_ROLE {
    bigint id PK
    string firebase_uid FK
    string role_code FK
    string scope_type
    bigint organization_id FK "nullable by scope"
    string status
    string granted_by_uid
  }
  ROLE_APPLICATION {
    bigint id PK
    string applicant_uid FK
    string role_code FK
    string scope_type
    bigint organization_id FK "nullable by scope"
    string status
    string reviewer_uid
  }
  ORGANIZATION {
    bigint id PK
    string type
    string status
    string market_code FK
  }
  ORGANIZATION_MEMBER {
    bigint id PK
    bigint organization_id FK
    string firebase_uid FK
    string relationship_kind "descriptive only"
    string status "eligibility only"
  }
  ORGANIZATION_INVITATION {
    bigint id PK
    bigint organization_id FK
    string token_hash UK
    string status
    datetime expires_at
  }
  ASSET_LISTING {
    int id PK
    string owner_uid FK
    string market_code FK
    string status
  }
  FOOD_RESTAURANT {
    int id PK
    bigint organization_id FK "proposed"
    string owner_uid FK "current legacy creator"
  }
  FOOD_MENU_ITEM {
    int id PK "current"
    int restaurant_id FK "current"
    uuid client_key "current"
    decimal price "current"
  }
  FOOD_ORDER {
    int id PK "current"
    int restaurant_id "current scalar, no FK"
    string buyer_uid FK "current"
    string merchant_uid FK "current actor snapshot"
    string status "current"
  }
  FOOD_ORDER_ITEM {
    int order_id PK "current"
    int item_id PK "current snapshot key"
    string name "current snapshot"
    int quantity "current"
    decimal unit_price "current snapshot"
  }
  FOOD_ORDER_EVENT {
    int id PK "current"
    int order_id FK "current"
    string status "current"
    datetime occurred_at "current"
  }
  SERVICE_PROVIDER {
    int id PK
    bigint organization_id FK "proposed"
    string owner_uid FK "current unique owner"
  }
  SERVICE_REQUEST {
    int id PK "current"
    string customer_uid FK "current"
    int provider_id FK "current"
    string status "current"
  }
  SERVICE_MESSAGE {
    int id PK "current"
    int request_id FK "current"
    string sender_uid FK "current"
    uuid client_key "current"
  }
  VISIT_PROPOSAL {
    int request_id PK "current"
    int revision PK "current"
    string proposed_by "current"
    datetime starts_at "current"
  }
  SERVICE_REVIEW {
    int id PK "current"
    int request_id FK UK "current"
    int rating "current"
  }
  FOOD_SANDBOX_PAYMENT {
    int order_id PK "current one per order"
    uuid reference UK "current"
    datetime confirmed_at "current nullable"
  }
  PAYMENT_ATTEMPT {
    bigint id PK "proposed many per order"
    int food_order_id FK
    string status
    decimal amount
    string currency
  }
  PAYMENT_EVENT {
    bigint id PK
    bigint payment_attempt_id FK
    string provider_event_id UK
    datetime occurred_at
  }
  DELIVERY_ASSIGNMENT {
    bigint id PK
    int food_order_id FK
    string rider_uid FK
    string status
    datetime offered_at
    datetime expires_at
    datetime responded_at
    datetime picked_up_at
    datetime delivered_at
    datetime cancelled_at
    datetime ended_at
  }
  DELIVERY_ASSIGNMENT_EVENT {
    bigint id PK
    bigint assignment_id FK
    string actor_uid FK "nullable for system actor"
    string actor_type
    string action
    string from_status
    string to_status
    string reason
    datetime occurred_at
  }
  AUDIT_LOG {
    bigint id PK
    string actor_uid FK
    string action
    string target_type
    string target_id
  }
```

The ERD mixes current and proposed entities; proposed fields and relations do not exist in Prisma today. Existing entities include `Profile`, `AssetListing`, `FoodRestaurant`, `FoodMenuItem`, `FoodOrder`, `FoodOrderItem`, `FoodOrderEvent` and `ServiceProvider`. `Role`, `Permission`, `RolePermission`, `UserRole`, `RoleApplication`, `Organization*`, `DeliveryAssignment`, `DeliveryAssignmentEvent` and generalized `AuditLog` are proposed. Current `AdminAction` and `MemberReport` remain; generalizing audit is additive. The restaurant/order edge shown is a target relation, not a current Prisma FK.

### 11.3 Constraints and data rules

- Keep Firebase UID as the unique external identity key and public `memberId` as a non-secret API identifier. Do not use email/phone as a stable foreign key.
- `Role.code`, `Permission.code` and `(roleCode, permissionCode)` are unique immutable catalogue keys. `OrganizationMember` requires unique `(organizationId, profileUid)` and indexes for `(profileUid, status)` and `(organizationId, status)`.
- For current `UserRole` grants, enforce one non-revoked assignment per `(profileUid, roleCode, scope)`. PostgreSQL treats NULLs as distinct, so use separate partial unique indexes for global rows (`organizationId IS NULL`) and organization rows (`organizationId IS NOT NULL`), or a normalized non-null scope key. If grant history is append-only, use an `isCurrent` marker and a partial unique index on current rows rather than reusing/reviving historical rows.
- `RoleApplication` needs unique application ID and a partial unique unresolved request per applicant/role/scope (`PENDING`, `UNDER_REVIEW`); again handle global NULL scope separately. Store reviewer, decision reason and timestamps.
- `DeliveryAssignment` needs FK to `FoodOrder` and rider Profile, index `(riderUid, status, id)` and `(orderId, createdAt)`, plus partial unique `orderId` where status is `OFFERED`, `ACCEPTED` or `PICKED_UP`. `DeliveryAssignmentEvent` needs FK/index `(assignmentId, occurredAt, id)` and append-only grants.
- `OrganizationMember` and resource FKs must use the same organization key; add a unique invite-token hash and expiry lookup. `FoodRestaurant.organizationId` needs an index; `ServiceProvider.ownerUid` is currently unique, so remove/replace that constraint only if approved multi-organization/provider profiles require it.
- Role grants record status, scope, granter/reviewer, grant/revoke timestamps and reason. Application review and grant insertion occur in one transaction. Current `FoodRestaurant` is unique on `(ownerUid, clientKey)`, not on owner alone; `ServiceProvider.ownerUid` is unique and encodes one provider profile per person. These constraints affect organization backfill/cardinality and must be deliberately retained or migrated based on an owner decision.
- Keep `AssetListing.ownerUid` as the Member owner. Do not create an asset-owner role. An optional organization context for business inventory is a separate product decision and must not transfer the actor/ownership silently.
- Food order item names/prices and order totals are immutable checkout snapshots; use `Decimal`, never binary floating point. Keep ISO currency code with every amount.
- Current schema uses `Decimal(16,4)` / `Decimal(20,4)` for money and string currency codes; preserve exact decimal semantics. Confirm currency-specific scale/rounding policy before real payments.
- UTC timestamps are required. Standardize new `DateTime` fields on PostgreSQL `timestamptz`; audit/migrate existing plain timestamps with an explicit interpretation of their stored values before changing types.
- PostGIS coordinates use SRID 4326 and geography for meter-distance search. Keep raw queries parameterized and spatial indexes query-aligned.
- Market currently stores country code, name, currency, active state. Extend market configuration only for approved needs (time zone, feature flags, supported payments/units), not every city as a market.
- Use soft deletion/status for auditable business records when legal/account history requires it; use hard deletion/anonymization policies for user privacy where compatible. Retention periods remain open.
- Private media/document metadata needs owner, visibility, content type, size, checksum, moderation/scan state and lifecycle. Current `CoverObject` is a single listing cover object, not a complete gallery/documents model.

### 11.4 Migration safety

Use additive, backward-compatible migrations: add tables/nullable FKs/indexes, deploy dual-compatible API, backfill, compare counts and access behavior, then enable role enforcement by feature flag. Do not rewrite Firebase UIDs, public member IDs, listing owners or participant history. Preserve current admin/moderator policy and existing `AdminAction` records while migrating grants. Backfill existing restaurant owners and service-provider owners as active legacy grants so the approval workflow does not unexpectedly hide existing services. Map configured Admin UIDs through a controlled provisioning operation, not a public API. Keep rollback possible until the authorization cutover is verified.

No schema change or migration is authorized by this document itself; this is a proposed design only.

## 12. API architecture

### 12.1 Conventions

- REST JSON under `/api/v1`; HTTPS and Firebase ID bearer token for authenticated routes.
- Keep public discovery, member resources, organization resources, role/admin resources and provider webhooks as distinct route families.
- Continue manual DTO validation or adopt one consistent Nest validation approach; define max lengths, enum checks, decimal-string amounts, file limits and query bounds centrally.
- Continue cursor pagination (`limit`, `before`/`after`, `nextCursor`) for feeds/inboxes; document stable sort/filter semantics.
- Keep current client-generated UUID idempotency keys on retriable create/update operations. For gateway webhooks use provider event ID plus unique database constraint; never accept “paid” from Flutter.
- Object-level policy runs after authentication and before returning sensitive fields. Responses use explicit Prisma `select`/DTO allowlists.
- Standardize an error body: `{ code, message, requestId, fieldErrors? }`, while keeping HTTP semantics: 400 validation, 401 unauthenticated, 403 forbidden/suspended, 404 inaccessible resource, 409 stale state/idempotency conflict, 429 throttled, 503 dependency unavailable.
- Use OpenAPI/Swagger generated from DTOs/decorators or a versioned contract artifact; it is not configured in current API.
- Use global and per-identity rate limits for login/recovery, role applications, search, messaging, uploads and callbacks. Keep object/participant limits in service logic too.

### 12.2 Current route families (selected)

These current routes were checked against controller prefixes/decorators in `apps/api/src/main.ts`, `assets/controllers.ts`, `food/controllers.ts`, `food/order-controller.ts`, `services/controllers.ts`, `admin.ts`, `profiles.ts`, `health.ts`, and the other domain controllers. Paths are relative to `/api/v1`; ellipses denote route families, not literal endpoints. The full current API contract is in `README.md`.

Current authorization is not RBAC: `MemberGuard` authenticates and checks account suspension, while domain services compare owner/participant UIDs. Admin routes use the `ADMIN_FIREBASE_UIDS` allowlist; moderator access uses current claim/profile flags. No current controller resolves an Organization or scoped business permission. Existing owner checks are useful baseline controls, not evidence that the proposed organization policy is implemented.

| Current routes | Purpose |
|---|---|
| `GET /markets`, `GET /health/live`, `GET /health/ready` | Active markets and API/database probes. |
| `PUT /me`, `GET /me/access` | Open/update the profile name; read current admin/moderator booleans. |
| `GET /assets`, `GET /assets/nearby`, `GET /assets/:id`, `GET /me/assets`, `PUT/DELETE /me/assets/:key` | Listing discovery, nearby search and owner CRUD. |
| `GET/PUT/DELETE /me/saved/assets...` | Wishlist/saved-asset state. |
| `GET /food/restaurants...`, `POST /food/restaurants/:id/quote`, `/me/food/restaurants...` | Public restaurant/catalog discovery and quotes; authenticated owner CRUD under `/me/food/restaurants` (not the public route family). |
| `PUT /me/food/orders/:key`, `GET /me/food/orders...`, `GET /me/food/incoming-orders...`, `PUT /me/food/incoming-orders/:id/status` | Buyer checkout/history and current owner-UID-scoped merchant queues/status updates. |
| `GET /services/providers...`, `/me/services/...` | Provider discovery/reviews; authenticated provider profile, requests, visits and reviews. |
| `/connect/friends...`, `/me/connect/conversations...`, `/me/blocks`, `/me/reports...` | Friends discovery/messages and member safety. |
| `/me/messages...`, `/me/notifications...` | Unified inbox, archive/read state and in-app notifications. |
| `/moderation/reports...`, `/admin/...` | Moderator decisions and allowlisted admin actions/audit. |
| `/me/food/orders/:id/sandbox-payment...` | Development-only sandbox when explicitly enabled; not a production payment contract. |

### 12.3 Proposed role and organization routes

| Proposed route | Policy |
|---|---|
| `GET /me/workspaces` | Return Member and active approved role/org workspaces, never raw secret policy data. |
| `POST /me/role-applications` | Submit only self-requestable roles with validated evidence and optional organization. |
| `GET /me/role-applications` | Return only caller's applications/status. |
| `GET /admin/role-applications?status=PENDING` | Require specific review permission and audit access. |
| `PUT /admin/role-applications/:id/decision` | Transactionally decide and grant/reject; reject self-review and unauthorized scope. |
| `/organizations/:id/...` | Require active organization membership and resource scope on every route. |
| `/organizations/:id/invitations...`, `/members...` | Owner/admin-scoped invitation, acceptance, revoke, role assignment and audit. |
| `/me/deliveries/...` or `/rider/assignments...` | Proposed rider role only; assignment-specific visibility and state transitions. |
| `/webhooks/payments/:provider` | Proposed public callback route; signature verification, timestamp/nonce replay defense, dedupe, amount/currency/order match and durable event before response. |

Exact route names should be finalized with OpenAPI before implementation. Existing routes should remain as adapters during client migration rather than being removed in the RBAC change.

## 13. Business workflows

### 13.1 Registration and account opening

Current: Flutter obtains Firebase credentials; Nest verifies the ID token; `PUT /me` upserts a profile. The current app confirms registration and asks the person to sign in.

Target: profile creation and default Member assignment must be atomic from the application's perspective. Firebase identity creation cannot share a PostgreSQL transaction; use idempotent `PUT /me`/account bootstrap and allow safe retry after interrupted sign-up.

```mermaid
sequenceDiagram
  actor Person
  participant App as Flutter
  participant Firebase
  participant API as NestJS API
  participant DB as PostgreSQL
  Person->>App: Register / sign in
  App->>Firebase: Credentials
  Firebase-->>App: ID token + refresh token
  App->>API: PUT /me + Bearer token
  API->>Firebase: Verify ID token
  Firebase-->>API: Firebase UID
  API->>DB: Upsert Profile + default MEMBER grant
  DB-->>API: memberId / profile
  API-->>App: profile + workspaces
```

### 13.2 Additional role application and approval

```mermaid
sequenceDiagram
  actor Member
  actor Admin
  participant App as Flutter
  participant API as NestJS policy/API
  participant DB as PostgreSQL
  Member->>App: Apply for Vendor / Provider / Rider
  App->>API: POST role application
  API->>DB: Validate self-requestable role; create PENDING
  API-->>App: Application receipt
  Admin->>API: Review application
  API->>DB: Lock application; check reviewer permission/scope
  API->>DB: Transaction: decision + assignment + audit
  DB-->>API: committed status/grant
  API-->>App: Decision
  App->>API: GET /me/workspaces
  API-->>App: Member + active approved workspaces
```

### 13.3 Asset listing and discovery

Current owner-scoped `PUT /me/assets/:key` validates input/market, stores optional cover, writes listing and uses DRAFT/PUBLISHED. Public search filters active market/published status. Future approval adds an explicit `PENDING_REVIEW`/decision/audit path only after moderation policy approval. Ownership remains Member.

### 13.4 Food order and fulfilment

Current API locks/rechecks restaurant/menu/market, recalculates basket and writes immutable price/item snapshots with an idempotent client key. `FoodOrderStatus` currently has `PLACED`, `CONFIRMED`, `REJECTED`, `PREPARING`, `OUT_FOR_DELIVERY`, `DELIVERED`; merchant endpoints drive its current transitions. Rider dispatch is not part of this enum or implementation. Payment status and delivery-offer status must remain separate aggregates linked by `orderId`, not merged into `FoodOrderStatus`.

```mermaid
stateDiagram-v2
  [*] --> PLACED
  PLACED --> CONFIRMED: merchant accepts
  PLACED --> REJECTED: merchant rejects
  CONFIRMED --> PREPARING: merchant starts
  PREPARING --> OUT_FOR_DELIVERY: current merchant dispatch
  OUT_FOR_DELIVERY --> DELIVERED: current merchant confirmation
```

This diagram is the current food-order state set; proposed rider statuses are in the separate delivery-offer state machine below.

### 13.5 Service discovery/request/visit

Current provider availability/coverage gates discovery; customer request creates a snapshot and conversation; provider/customer negotiate visit revisions; provider marks completion; customer can review. Future organization staff policy must select the actual assigned staff member and preserve provider/business actor attribution.

### 13.6 Rider assignment and delivery (proposed)

1. Restaurant confirms order and sets ready/dispatch intent.
2. Dispatch policy selects/creates an eligible assignment; rider sees only offered assignment metadata.
3. Rider accepts/declines before a defined deadline. Assignment changes are transactional and auditable.
4. After acceptance, rider gets minimum delivery/contact/location data; location access expires on completion/cancellation.
5. Rider confirms pickup with event/time; customer receives status notification.
6. Rider confirms handoff using a product-approved proof (e.g. recipient confirmation/one-time code), not an unverified client status.
7. Failure/cancel/reassign path records reason and event; restaurant/customer can resolve support case.

Proposed assignment history model: each offer attempt is a separate `DeliveryAssignment` row; one order therefore has many historical assignment rows. `DeliveryAssignment.status` is `OFFERED`, `ACCEPTED`, `PICKED_UP`, `DELIVERED`, `REJECTED`, `EXPIRED` or `CANCELLED`. Reassignment is represented by closing the old row as `CANCELLED` with reason `REASSIGNED`, then creating a new offer; never overwrite the previous rider/offer.

`DeliveryAssignmentEvent` (or an equivalent append-only event table) is required for an auditable timeline: assignment ID, actor UID/type, action, from/to status, reason, occurred-at timestamp, and idempotency key/provider reference as appropriate. Keep offer/deadline, response, pickup, completion and cancellation timestamps on the assignment for efficient current-state reads; the event log is the history. If events are authoritative, derive the current status transactionally and do not permit updates/deletes to event rows.

Transactional invariants: lock the `FoodOrder` row before offering or reassigning; require eligible order state; refuse creation if an existing assignment is `OFFERED`, `ACCEPTED` or `PICKED_UP`; insert the offer and event atomically. Rider acceptance locks the order and offer, verifies the offer has not expired and is still the one active offer, then changes status and writes the event atomically. Reject/expire/cancel closes the active offer before another is created. Add a PostgreSQL partial unique index on `DeliveryAssignment(orderId)` where status is `OFFERED`, `ACCEPTED` or `PICKED_UP` to prevent concurrent active riders/offers for one order; translate unique conflicts to a retryable 409. Do not use a check-then-insert without the lock and unique constraint. Whether one rider may hold multiple active orders is an open dispatch-capacity policy.

```mermaid
stateDiagram-v2
  [*] --> OFFERED
  OFFERED --> ACCEPTED: rider accepts
  OFFERED --> REJECTED: rider declines
  OFFERED --> EXPIRED: deadline passes
  OFFERED --> CANCELLED: dispatcher cancels
  ACCEPTED --> PICKED_UP: rider confirms pickup
  ACCEPTED --> CANCELLED: cancel / reassign
  PICKED_UP --> DELIVERED: authorized handoff
  PICKED_UP --> CANCELLED: approved exception
  REJECTED --> [*]
  EXPIRED --> [*]
  CANCELLED --> [*]
  DELIVERED --> [*]
```

Assignment, GPS precision, background sharing, data retention, rider employment/organization model and proof-of-delivery method remain open decisions. Do not build continuous background tracking by default.

### 13.7 Payment lifecycle

Current `FoodSandboxPayment` simulates a pending TZS transaction and confirmation only in development. Target payment design must persist a payment attempt before provider calls, use provider idempotency, verify signed webhooks, deduplicate provider event IDs, compare order/amount/currency and reconcile uncertain results. Payment status (`PENDING`, `AUTHORIZED`, `CAPTURED`, `FAILED`, `CANCELLED`, `REFUNDED` as provider policy permits) is its own aggregate. Provider events update payment state transactionally; they do not advance `FoodOrderStatus` or `DeliveryAssignment.status`. Order fulfilment and delivery each have independent state transitions and authorized actors. Refunds, chargebacks, split settlement and merchant payout policies need explicit decisions.

```mermaid
sequenceDiagram
  actor Customer
  participant App as Flutter
  participant API as NestJS API
  participant DB as PostgreSQL
  participant PSP as Future payment provider
  Customer->>App: Confirm order and payment method
  App->>API: Create payment attempt with idempotency key
  API->>DB: Persist attempt and immutable amount/currency
  API->>PSP: Create provider payment with provider idempotency key
  PSP-->>API: Provider reference / next action
  API-->>App: Payment instructions/status
  PSP->>API: Signed webhook event
  API->>API: Verify signature, replay window and event uniqueness
  API->>DB: Persist receipt; validate order/amount/currency; transition payment
  DB-->>API: Durable result
  API-->>PSP: Acknowledge after durable receipt
  App->>API: Poll payment/order status
```

This is a proposed lifecycle; no PSP or live callback route is currently deployed.

### 13.8 Messaging, notifications, safety and moderation

Current messaging is participant-scoped with per-conversation idempotent keys and shared message throttling. Blocks prevent new contact while allowing permitted history; reports are private; moderation decisions store reviewer/time. Maintain transactional notification intent and do not expose report details to reported members. External push/SMS/email is proposed and must use retryable delivery attempts and privacy-safe payloads.

## 14. Infrastructure and deployment architecture

### 14.1 Development/current

`compose.yaml` defines PostGIS database, Redis, Firebase Auth Emulator, NestJS API and separate notifications worker. API startup applies Prisma migrations; health checks gate dependent services. `.env.example` documents local settings; local media uses a volume, optional S3 settings are available. `apps/api/Dockerfile` uses Node 22 Debian slim, builds Prisma/TypeScript and runs as non-root.

### 14.2 Proposed production topology

```mermaid
flowchart TB
  Web[Flutter Web static assets]
  Mobile[Android / iOS app stores]
  Edge[TLS edge / reverse proxy / CDN]
  API1[NestJS API replicas]
  Worker[Notification and async workers]
  DB[(Managed PostgreSQL + PostGIS + backups)]
  Redis[(Managed Redis / BullMQ)]
  Object[(Private S3-compatible object storage)]
  Firebase[Firebase Authentication]
  Providers[Approved payment / maps / push / email providers]
  Web --> Edge --> API1
  Mobile --> Edge
  API1 --> DB
  API1 --> Redis
  Worker --> Redis
  Worker --> DB
  API1 --> Object
  API1 --> Firebase
  API1 --> Providers
  Worker --> Providers
```

This is a recommendation, not a deployed topology. Repository inspection found a development Compose stack and production-shaped API Dockerfile, but no confirmed production deployment, staging environment, TLS edge, release pipeline or managed service. Hosting region, vendors, network topology and costs remain open.

| Environment | Boundary and requirements |
|---|---|
| Development (current) | `compose.yaml`: local PostGIS, Redis, Firebase Auth Emulator, API and notifications worker. Local ports/media and emulator credentials only. |
| Staging (proposed) | Separate cloud account/project or equivalent isolated resources; separate Firebase project, database, Redis, object bucket, secrets and provider sandbox keys; production-like migrations, TLS, callbacks and monitoring; only synthetic/test personal data. |
| Production (proposed, not deployed) | Isolated production identity project, private database/Redis/media network, managed TLS/edge, secret manager, least-privilege service identities, approved regional/data-processing controls, backup/restore and on-call ownership. No emulator or sandbox route. |

Never share databases, signing secrets, object buckets, Firebase projects or payment callback secrets between these environments. Promote an immutable build artifact and apply backward-compatible migrations through a controlled release step.

### 14.3 Operations

- Store secrets in the deployment secret manager, not container image or Flutter build. Rotate Firebase Admin credentials and provider secrets.
- Put TLS termination and security headers at a managed edge/reverse proxy; restrict API origins, callback networks and admin ingress as appropriate.
- Use connection pooling sized against API and worker replica counts; PostGIS remains the authoritative geo database.
- Back up PostgreSQL and media together under a documented recovery point. Existing `dev/db-backup.sh`, `cover-backup.sh` and `auth-backup.sh` plus CI restore verification are development/recovery foundations, not a production disaster-recovery service.
- Monitor API latency/error rates, PostgreSQL pool/slow queries, Redis/BullMQ age/retries, media errors/storage, auth failures and verified payment events. Do not log secrets or message bodies.
- Deploy API and worker as separate processes from one codebase/image where practical. Use health/readiness checks, graceful shutdown and backward-compatible migrations.
- **Current health evidence:** `/api/v1/health/live` reports process liveness; `/api/v1/health/ready` checks database market reads only. Compose checks DB, Redis, Auth Emulator and API readiness. The notification worker has no HTTP/heartbeat health endpoint; it logs queue/worker failures and polls durable undelivered notification rows every two seconds.
- **Production health requirement:** API readiness checks database connectivity/migration state and any required synchronous dependency; liveness stays independent of DB/Redis outages. Do not make transient payment/email providers a hard API readiness dependency. Expose worker health through a supervisor/heartbeat with last successful poll, queue connectivity, active work and oldest pending durable event; alert on stale heartbeat/backlog and ensure safe restart.
- **Recovery requirement:** restore PostgreSQL and object media to a coordinated recovery point. Test restoration in an isolated environment on a schedule and record measured RPO/RTO. Current notification intent can be rebuilt from `MemberNotification.delivered=false`; future queue work needs DB outbox/lease state so Redis loss can be replayed without duplicate business effects. Define backup encryption, retention and key recovery.
- **Connection-pool requirement:** budget aggregate Prisma/API/worker connections across maximum replicas below DB capacity with reserve for migrations/admin. Set per-process pool limits and timeouts. PgBouncer is optional only after validating Prisma transaction/connection semantics; provider selection remains open.
- No Nginx/reverse-proxy, production compose, deploy workflow, metrics/tracing or SLO configuration was found in this assessment.

## 15. Security architecture

### 15.1 Identity, sessions and privilege

- Verify Firebase ID token on each protected request; reject absent/expired/invalid tokens; map UID to `Profile`.
- Keep refresh tokens out of URLs/logs. Web currently uses browser `sessionStorage`; review XSS/CSP and token lifetime before production. Mobile secure-storage strategy is not represented by a dedicated package in current Flutter dependencies and needs review.
- Do not use Firebase moderator claim or a client-supplied role as the long-term app RBAC store. Migrate effective grants and keep access revocation current.
- Require MFA/step-up for Super Admin, grants, payment/settlement settings and high-impact moderation. Bootstrap privileged accounts out-of-band with audit and recovery controls.
- Enforce least privilege and separation of duties (e.g. applicant cannot approve own role; finance changes may require a second reviewer).

#### Admin and Super Admin governance (proposed)

**Current state:** `MemberGuard` derives Admin from `ADMIN_FIREBASE_UIDS`; `AdminGuard` checks that allowlist. `ModeratorGuard` uses current Firebase moderator metadata or `Profile.moderatorOverride`. `AdminController` provides member lookup, moderator/suspension changes, market activation and `AdminAction` audit reads. The API has no persisted Admin/Super Admin assignments, enforced MFA/step-up, grant approval workflow or Super Admin separation.

**Target controls:**

1. Bootstrap the first Super Admin through a one-time operator-run provisioning command/job in a restricted environment. Require two named operators to approve, record evidence in the audit trail, and disable bootstrap after success. No public “make me admin” route; environment allowlists are not the permanent role database.
2. Require MFA for all Admin and Super Admin accounts. For grant/revoke, suspension, market/security settings and finance actions require recent step-up authentication. Super Admin grant/removal and RBAC catalog/policy changes require approval by two distinct Super Admins. Verify assurance and freshness from trusted identity-provider claims/server-side session state, never a client `mfa=true` field.
3. Admin can never grant, promote, modify or impersonate Super Admin, including self. Enforce this in the policy and locked transaction. Admin cannot hold `rbac.admin_grant` or `rbac.policy_manage`. Super Admin remains permission-scoped, not an unrestricted data-access role.
4. Privilege-sensitive audit events record actor UID/scope, action, target, before/after values or decision, reason/ticket, timestamp, correlation ID, step-up assurance and all approver identities. Audit is append-only to application code; sensitive audit reads are permissioned and themselves audited. Define retention and tamper-evidence operationally.
5. Emergency recovery uses a sealed break-glass identity/procedure, hardware-backed MFA, two-person checkout, short expiry, immediate alerting, restricted scope and mandatory post-incident review. It must not bypass audit or leave permanent credentials in source control. Operational owner and recovery channel remain open.

### 15.2 API/object security

- Apply OWASP API Top 10 controls, especially object-level authorization (BOLA), property-level authorization, function-level authorization, unrestricted resource consumption and unsafe consumption of provider data.
- For organization-scoped reads and writes, combine resource ID with validated tenant scope in database query. Test cross-tenant negative cases.
- Use explicit response select/DTO; never return private Firebase UID, internal moderation fields, delivery address or precise location to unauthorized callers.
- Validate every path/query/body and enforce upload count/bytes/pixels/MIME; current Sharp decoder restricts still JPEG/PNG/WebP and 32 megapixels for cover images.
- Rate-limit account recovery, applications, auth, messages, reports, listing creation/search and uploads. Current per-minute message and per-day report checks are not a global abuse control.
- Use TLS, CORS allowlists, security headers, safe redirects, request size limits and CSRF-appropriate controls. Bearer-token API behavior must be documented per client.

### 15.3 Payments, webhooks and file access

- Verify webhook signatures using raw request bytes and timing-safe comparison; verify timestamp/replay window and provider event ID uniqueness.
- Persist callback receipt, processing status and error reason; acknowledge only when durable. Make handling idempotent and reconcile provider settlements.
- Never store PAN/CVV or mark payment successful from client UI. Store only provider references and approved payment metadata.
- Keep private documents in private buckets; issue short-lived signed URLs only after authorization. Listing covers may be public only when the listing is published/market active; owner preview remains owner-scoped.
- Scan/validate files and generate derivatives in isolated jobs if broader upload types are added.

### 15.4 Privacy, safety and threat model

Threat-model account takeover, cross-tenant data access, forged role/workspace claims, admin escalation, fake restaurant/provider onboarding, rider impersonation/location disclosure, payment webhook replay, malicious uploads, spam/scams, message scraping, report retaliation, insider misuse and leaked backups.

Before public beta, define age eligibility and mode boundaries for any dating feature, location consent/purpose/retention, report evidence visibility, account deletion/export, chat retention, organization document retention, admin audit retention and breach response. Review Flutter mobile controls against OWASP MASVS/MASTG; review API against OWASP API Security Top 10.

## 16. Scalability, reliability and performance

- Continue cursor pagination and bounded result sizes; add composite indexes only for observed query shapes and verify with `EXPLAIN ANALYZE`.
- Use GiST for PostGIS, B-tree for tenant/status/cursor filters and GIN only for measured search fields.
- Redis is currently used for BullMQ, not cache. Introduce cache only for read-heavy, low-risk data with TTL and explicit invalidation; never cache authorization decisions without a short/invalidated policy.
- BullMQ jobs need stable IDs, finite attempts, exponential backoff, retained failures/DLQ policy, concurrency limits and metrics. Current notification worker uses retries/job IDs but also polls pending rows; monitor pending-row age and job state reconciliation.
- Keep database transactions short; use row locks for one-winner state transitions. Do not make provider network calls while holding database locks.
- Use outbox records for external side effects to avoid “DB committed, queue write lost.” Current notification DB table can serve as the durable intent for its current worker; generalize intentionally for external delivery.
- Scale stateless API replicas horizontally only after connection pool budget and token verification throughput are measured. Scale workers separately by queue type.
- Require automated backup and periodic restore drill. CI already checks development DB/auth/media recovery; production restore time and RPO/RTO need targets.
- Establish baseline dashboards/load tests before public-beta traffic. Performance/availability target values remain open.

## 17. Testing and quality assurance

### Required layers

1. **Unit:** role policy, state transitions, amount/currency math, application rules, adapter signature parsing, market eligibility.
2. **API/integration:** Nest routes with real PostgreSQL/PostGIS and Auth Emulator; verify Firebase UID/profile mapping, transactions, outbox/queue and error contracts.
3. **Authorization matrix:** each role × action × ownership × organization membership × suspended/revoked state; include self-approval and cross-tenant denial.
4. **Migration:** populated old-schema snapshot, idempotent backfill, count/constraint checks, rollback/compatibility, existing business owner access.
5. **Flutter widget/flow:** Member baseline journeys, role request/review, workspace switch, organization invitation, responsive states and denied/deep links.
6. **End-to-end:** register → profile → asset; restaurant order → rider assignment → handoff; service request → visit → review; report/block → moderator decision.
7. **Security:** IDOR/BOLA, privilege escalation, token/session, throttling, upload fuzzing, webhook replay, backup permissions and secrets scanning.
8. **Performance/recovery:** discovery/search, inbox pagination, geo radius, queue retries/backlog, backup restore and production failover objectives.

### Release acceptance

- Existing Member flows and records remain usable after each role migration.
- Every role workspace is backed by active server-side role/organization access; unauthorized direct API requests fail.
- Assets remain Member-owned and do not require a seller role.
- Approval and grant happen atomically, are auditable, prevent self-approval and are visible in workspace response only after commit.
- Order/payment/rider states are separate, idempotent, and have explicit allowed actor/state tables.
- API contracts, open decisions, rollback and support instructions are reviewed before release.

Current API and Flutter test suites are useful foundations; no multi-role/organization/rider integration suite exists yet. Schema comparison was made against `apps/api/prisma/schema.prisma` and repository migrations; all organization, RBAC and delivery constraints above are proposed only. Prisma verification is against `apps/api/prisma/schema.prisma` and existing migrations; proposed constraints above are design requirements only and do not alter either.

## 18. Architecture Decision Records

ADRs are maintained in [ARCHITECTURE_DECISION_RECORDS.md](ARCHITECTURE_DECISION_RECORDS.md). Status summary:

| ADR | Decision | Status |
|---|---|---|
| ADR-001 | Modular monolith, not microservices | Existing TRD recommendation; reaffirmed. |
| ADR-002 | PostgreSQL + PostGIS | Implemented; reaffirmed. |
| ADR-003 | Prisma with isolated parameterized SQL for PostGIS/locking | Implemented; reaffirmed. |
| ADR-004 | Firebase Authentication with one application profile per UID | Implemented and retained provisionally. |
| ADR-005 | Redis + BullMQ for asynchronous work; DB remains source of truth | Implemented for in-app notification jobs; reaffirmed. |
| ADR-006 | Central identity; RolePermission/UserRole authority, membership eligibility and scoped RBAC | Owner requirement; proposed implementation. |
| ADR-007 | Provider adapters for external integrations | Partially present; proposed for payment/maps/push/email/SMS. |
| ADR-008 | Asset listing remains a Member capability | Owner requirement; reaffirmed. |
| ADR-009 | Organization-scoped staff access; membership does not duplicate permissions | Owner requirement; proposed schema/workflow. |
| ADR-010 | Delivery offers retain assignment/event history separately from order/payment state | Proposed; no rider model exists. |
| ADR-011 | Controlled Admin/Super Admin provisioning, MFA, dual control and break glass | Proposed governance; no Super Admin exists. |

## 19. Implementation roadmap

See [IMPLEMENTATION_ROADMAP.md](IMPLEMENTATION_ROADMAP.md) for phased dependencies, acceptance criteria and sequencing. The high-level phases are: architecture/identity foundation; core marketplace; business workflows/fulfilment; messaging/trust; payments; administration/governance; production readiness/scaling.

## 20. Open product and operations decisions

These are intentionally not silently decided by this document:

1. Is Vendor one global role or an organization-scoped restaurant role family? Must every restaurant be an organization, including one-person restaurants?
2. Can an individual Service Provider be self-employed without an organization? Which evidence/verification is required by market/category?
3. Are restaurant, service-provider and rider applications required before any public activity, or can a verified trial/pending state operate with limits?
4. Should `SUSPENDED` be a role-application state, an assignment state, or both? What appeal/reactivation process is required?
5. How are new organizations created, verified, renamed, transferred and closed? Are internal `ORG_OWNER`/`ORG_ADMIN` scoped grants acceptable, and which may change prices, refund, invite or view reports? How is the first organization owner approved?
6. Can organizations advertise assets? If so, should listings still identify a Member owner with optional organization affiliation, consistent with the current requirement that `owner_id` is a user ID?
7. Which Delivery Rider model is intended: independent riders, restaurant-owned riders, platform employees, third-party fleet, or mixed? Who assigns/reassigns jobs?
8. What location consent, precision, background use, customer visibility, retention and proof-of-delivery rules apply to riders? What dispatch concurrency/capacity is allowed per rider?
9. Who can administer, suspend, restore or appoint Admin/Super Admin? Which strong-authentication and two-person approval controls are required?
10. What markets, currency scale/rounding, time zones, units, geocoder/map, language, tax and payment availability are confirmed for launch?
11. Which real payment provider/methods, merchant settlement, refunds, chargebacks, idempotency and reconciliation owner are approved?
12. What listing-review policy, prohibited content, photo count/size, document verification and moderation SLA apply?
13. Is Friends discovery distinct from dating at launch? What age/consent and market eligibility policy applies to any dating mode?
14. What account/message/report/document retention and deletion/export policy applies in each launch market?
15. What production hosting region, data-processing terms, availability SLO, p95 latency, RPO/RTO, budget and on-call owner are approved?

## 21. Sources and implementation evidence

**Primary design documents:** root PDFs named above.

**Supplemental RBAC direction:** owner-supplied “JAYTRIX CONNECT – MULTI-ROLE ARCHITECTURE & RBAC SPECIFICATION.”

**Implementation evidence:** `README.md`; `apps/api/src/main.ts`, `identity.ts`, `member-guard.ts`, `profiles.ts`, `admin.ts`; domain source under `apps/api/src/{assets,food,services,connect,messages,notifications,safety}`; `apps/api/prisma/schema.prisma` and migrations; `apps/connect/lib/{main.dart,account_api.dart,account_page.dart,member_dashboard.dart,member_workspace.dart}`; `apps/api/package.json`, `apps/connect/pubspec.yaml`, `compose.yaml`, `.env.example`, `apps/api/Dockerfile`, `.github/workflows/backend.yml` and current test directories.
