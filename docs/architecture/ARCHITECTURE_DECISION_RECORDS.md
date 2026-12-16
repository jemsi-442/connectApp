# JAYTRIX Connect — Architecture Decision Records

**Status:** proposed/ratified as indicated per record. These records describe the current evidence and target direction; they do not authorize code or schema changes. See [SADD v1.0](JAYTRIX_CONNECT_SADD_v1.0.md) and [gap analysis](ARCHITECTURE_GAP_ANALYSIS.md).

## ADR-001 — Keep a modular monolith

- **Status:** Accepted as the target; consistent with the existing TRD.
- **Context:** The codebase has multiple product domains, but one API deployment and one small-team development flow. Nest domain folders exist, while `main.ts` wires the controllers/providers centrally; there is no demonstrated independent scaling or ownership need for separate services.
- **Alternatives:** Microservices now; a single unstructured application.
- **Decision:** Keep one NestJS API and separately runnable queue workers. Define real feature-module and domain-service boundaries. Extract a service only after measured load, independent release cadence, team ownership, or isolation requirements justify the operational cost.
- **Consequences:** Simpler local development, transactions and deployment; domain boundaries and dependency rules need enforcement to avoid a monolith becoming coupled.

## ADR-002 — PostgreSQL + PostGIS is the system of record

- **Status:** Accepted; already implemented.
- **Context:** Current entities are relational and include ownership, status transitions, orders, messaging, markets and geo discovery. PostGIS supports radius search and indexed geospatial queries.
- **Alternatives:** Document database; separate geo search service; generic hosted search as primary persistence.
- **Decision:** Continue PostgreSQL for durable application state and PostGIS for geo queries. Keep Redis as a supporting system, never the durable source for orders, roles, payments or audit history.
- **Consequences:** Relational constraints and transactions protect invariants. PostGIS SQL should remain parameterized and isolated where Prisma lacks suitable abstractions; connection and index budgets must be managed.

## ADR-003 — Prisma ORM with narrow SQL escape hatches

- **Status:** Accepted; already implemented.
- **Context:** Prisma models and migrations describe the main schema; geo distance and transaction locking require database-specific SQL.
- **Alternatives:** Replace ORM; use raw SQL for every operation; force unsupported geo behavior through ORM abstractions.
- **Decision:** Keep Prisma for typed CRUD/schema evolution and use reviewed, parameterized SQL for PostGIS and narrowly scoped concurrency operations.
- **Consequences:** Shared type safety and migration workflow are retained; raw SQL must have tests/review and remain aligned with migrations.

## ADR-004 — Firebase Authentication, one application profile per identity

- **Status:** Firebase is provisionally accepted as the current identity provider. Identity Platform is conditionally accepted for privileged MFA, subject to TV-01 security and technical gates; the repository does not currently implement MFA.
- **Context:** Flutter authenticates with Firebase email/password; Nest verifies Firebase ID tokens and maps UID to `Profile`.
- **Alternatives:** Build password/session management in the API; introduce another identity provider now.
- **Decision:** Retain Firebase for sign-in and credential lifecycle. Keep one `Profile` per Firebase UID and a stable public member identifier. Store dynamic application role grants in PostgreSQL, not in client state or long-lived token claims. The conditional Identity Platform and privileged MFA decision is recorded in TV-01 below.
- **Consequences:** Avoids duplicating credential security and supports current clients. Provider cost, data-processing terms, account recovery, MFA and migration/export capability need production review.

## ADR-005 — Redis + BullMQ for asynchronous jobs

- **Status:** Accepted for current notification work; scope reaffirmed.
- **Context:** Compose runs Redis and a notification worker; durable in-app notification rows live in PostgreSQL. Redis is not currently an application read cache.
- **Alternatives:** Synchronous external side effects; PostgreSQL-only polling for every job; a managed queue.
- **Decision:** Use Redis/BullMQ for retryable background work, with database records as source of truth and durable intent/outbox where external side effects require it. Add cache only for measured use cases with invalidation rules.
- **Consequences:** API avoids blocking on slow delivery work; operations need queue-age/retry/failure monitoring and idempotent workers. Redis loss must not lose business truth.

## ADR-006 — Central identity with database-backed multi-role authorization

- **Status:** Proposed; required by owner RBAC direction, not implemented today.
- **Context:** Current app has a central profile and admin/moderator checks, but no role catalogue, role assignments, applications or workspaces. Vendor and service capabilities are direct owner-UID workflows.
- **Alternatives:** Separate account per role; client-selected role claims; Firebase custom claims as the only authority; normalized database assignments.
- **Decision:** One identity may hold several approved assignments. `MEMBER` is the default. `RolePermission` is the sole role-to-permission map; `UserRole` is the sole role-grant source; `OrganizationMember` is membership eligibility/status only and never duplicates permissions. A policy allows only when account, grant, membership, resource scope and domain state all permit. `scopeType` distinguishes account, organization and platform grants; NULL organization ID alone never means platform authority. Application status and assignment status are separate state machines.
- **Consequences:** Revocation takes effect on the next request from a current DB read (or synchronously invalidated versioned cache), without waiting for token refresh. Membership suspension immediately disables all organization-scoped grants while preserving grant history; removal revokes those grants transactionally. Existing business owners must be backfilled before enforcement.

## ADR-007 — Provider adapters at real integration boundaries

- **Status:** Proposed; Firebase and S3 are direct integrations today.
- **Context:** Payment, mapping/geocoding, push, email and SMS providers are not selected or implemented. Vendor-specific behavior should not leak across domain services.
- **Alternatives:** Direct SDK calls throughout domain code; introduce a generic plugin framework before providers are selected.
- **Decision:** Add narrow interfaces only when an integration is approved: payment authorization/capture/refund/webhook verification; map/geocoding; notification channels; storage. Keep adapters small and provider-specific configuration explicit.
- **Consequences:** Allows controlled provider replacement and testing without speculative abstraction. Each adapter still needs timeout, retry, idempotency, security and reconciliation behavior.

## ADR-008 — Asset posting is a Member capability

- **Status:** Accepted product direction; current owner model supports it.
- **Context:** The supplied RBAC direction explicitly states asset ownership/posting should not require a distinct role. `AssetListing.ownerUid` binds listings to a profile UID.
- **Alternatives:** Add `ASSET_OWNER`; force all sellers through a Vendor application; make all listings organization-owned.
- **Decision:** Retain Member-owned listings. Restaurant Vendor is a food-business capability. An optional organization affiliation for a business inventory requires a separate product decision and must preserve the member actor/owner attribution.
- **Consequences:** Low-friction asset marketplace and a clear role model. Moderation/verification policy can still apply to listings without redefining seller identity.

## ADR-009 — Organization-scoped access for business staff

- **Status:** Proposed; owner requires organization and staff support, current schema lacks it.
- **Context:** Restaurants and service businesses currently use a single owner UID. Shared credentials are unsafe and staff need individual attribution.
- **Alternatives:** One account/password per business; duplicate business account records without membership; organization with personal member accounts.
- **Decision:** Model the business resource under an Organization and staff as individual Profile memberships. Membership status is not authorization; `UserRole` grants business roles and `RolePermission` maps their capability. Internal `ORG_OWNER`/`ORG_ADMIN` grants may provide organization administration without separate logins/workspaces; `STAFF` remains descriptive. Vendor/Provider grants supply business operations, and any finer staff permissions require explicit role codes mapped through the same RolePermission catalogue. Every request proves active membership, scoped grant, permission and resource-to-organization relationship. Current `ownerUid` is legacy creator/owner lineage; after an organization is linked it is not an authorization fallback. Migrate old routes using a backfill/dual-compatible/cutover sequence.
- **Consequences:** Supports staff turnover and least privilege. Requires tenant-scope migration, invitation lifecycle, transfer audit events and cross-organization authorization testing before enforcement. `ServiceProvider.ownerUid @unique` and current restaurant uniqueness must be considered in migration cardinality.

## Decision review triggers

Revisit these decisions if Firebase terms/cost or regional requirements change; team ownership and scale demand independent service operation; measured query/queue load exceeds current topology; a payment/maps/notification provider is selected; or the product owner approves different role, tenant, rider, marketplace or retention semantics.


## ADR-010 — Preserve rider offer history separately from order state

- **Status:** Proposed; no rider or delivery assignment model exists today.
- **Context:** Merchant `FoodOrderStatus` currently includes `OUT_FOR_DELIVERY` and `DELIVERED`, but there is no rider identity, dispatch, or history. A one-to-one order/assignment model would overwrite rejected/expired offers and lose reassignment evidence.
- **Alternatives:** One mutable rider field on FoodOrder; one mutable delivery row per order; append-only offer attempts with assignment events.
- **Decision:** Use one `DeliveryAssignment` per offer attempt; a FoodOrder has many historical assignments. Preserve `OFFERED`, `ACCEPTED`, `PICKED_UP`, `DELIVERED`, `REJECTED`, `EXPIRED`, `CANCELLED`, with `REASSIGNED` represented as a cancellation reason/event and a new offer row. Add append-only `DeliveryAssignmentEvent`. Lock the FoodOrder when offering/accepting/releasing and enforce a partial unique index for one active offer per order. Keep payment, order, and delivery status machines separate.
- **Consequences:** Retry/reassignment and disputes are auditable, but dispatch must define expiry, capacity, exception and proof-of-delivery policy. DB partial-index support requires a reviewed SQL migration.

## ADR-011 — Govern privileged identities outside public role application

- **Status:** Proposed; current admin uses an environment UID allowlist and has no Super Admin.
- **Context:** Self-service role review must not bootstrap or escalate platform authority. Current `MemberGuard`/`AdminGuard` do not enforce MFA or dual control.
- **Alternatives:** Public admin application; permanent environment allowlist; restricted one-time bootstrap followed by audited RBAC grants.
- **Decision:** Provision the first Super Admin out-of-band with two-person approval; require MFA for all Admin/Super Admin and fresh step-up for sensitive operations. Admin cannot grant/alter Super Admin or RBAC policy. Require two distinct Super Admin approvals for Super Admin membership and RBAC catalog/policy changes. A short-lived, alerted and reviewed break-glass procedure remains a proposal only; it is not approved or operationally authorized and requires a separate explicit Product Owner and Security decision before implementation or use. This does not introduce or authorize emergency powers.
- **Consequences:** Stronger separation and auditability; identity provider/session assurance, emergency operators, key recovery and retention are operational decisions to approve before implementation.

## TV-01 — Firebase MFA technical validation decision

- **Status:** Conditionally approved by the Product Owner for the design directions below. Security review is pending, and technical implementation gates remain open. This is not an unconditional PASS; MFA is not implemented in the repository.
- **Context:** The API verifies Firebase ID tokens with Firebase Admin SDK, but does not currently inspect MFA claims or check token revocation. The Flutter client uses direct Identity Toolkit REST sign-in and has no MFA challenge or step-up flow. Official Firebase documentation describes server-verifiable `firebase.sign_in_second_factor` token data for an MFA-authenticated sign-in and MFA flows with Identity Platform. It does not establish that JAYTRIX's proposed 10-minute freshness behavior works for its unimplemented flow. Flutter's documented MFA support also excludes Windows.
- **Decision:** Conditionally use Firebase Authentication with Identity Platform as the identity provider, subject to Identity Platform configuration and successful end-to-end MFA validation. NestJS must verify Firebase MFA claims using Firebase Admin SDK and require a verified `firebase.sign_in_second_factor` for privileged authentication. Require step-up authentication for sensitive operations; use a proposed 10-minute freshness window only after validating actual `auth_time` behavior. Account state, roles, scopes and organization membership remain database-backed authorization inputs. Designated privileged routes must check Firebase token revocation. Database authorization must immediately deny application access when an account is suspended. Firebase refresh-token revocation is an additional session-control measure. `ADMIN_FIREBASE_UIDS` must not remain the target authorization authority. Windows privileged operations remain unavailable until a supported MFA flow is validated. SMS alone is insufficient for Super Admin MFA; this does not finalize the accepted MFA factor catalogue.
- **Unresolved Security/technical decisions:** The acceptable MFA factor catalogue; whether step-up requires a separate action-bound challenge; the exact privileged routes requiring token-revocation checks; actual `auth_time` behavior for the proposed freshness window; and supported privileged desktop platforms. Security review is not recorded as complete or approved.
- **Mandatory gates before privileged MFA enforcement:** Configure Identity Platform and complete end-to-end MFA and step-up validation, including verification of the second-factor claim and the proposed `auth_time` behavior. Keep privileged operations unavailable on Windows until its supported MFA path is validated. Fail closed for privileged actions whenever required assurance cannot be established.
- **Consequences:** This decision is a target design only. Current implementation does not satisfy its MFA, step-up or token-revocation requirements. Database authorization remains distinct from Firebase refresh-token revocation and token revocation checks.
