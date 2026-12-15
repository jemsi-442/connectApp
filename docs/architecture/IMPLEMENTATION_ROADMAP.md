# JAYTRIX Connect — Implementation Roadmap

This roadmap sequences the proposed target in [SADD v1.0](JAYTRIX_CONNECT_SADD_v1.0.md). It is a planning document, not authorization to alter schema, code, provider contracts, or production infrastructure. Preserve existing APIs and Member journeys through additive, reversible releases.

## Dependency order

```mermaid
flowchart LR
  P[0 Product and policy decisions] --> I[1 Identity and authorization foundation]
  I --> M[2 Core marketplace continuity]
  I --> B[3 Business organizations and fulfilment]
  M --> T[4 Messaging, notifications and trust]
  B --> T
  B --> R[5 Payments and financial workflows]
  I --> G[6 Administration and governance]
  M --> O[7 Production readiness and scaling]
  B --> O
  T --> O
  R --> O
  G --> O
```

## Phase 0 — Product and policy decisions

**Purpose:** close the policy questions that would otherwise turn into incompatible schema or security assumptions.

**Dependencies:** none. **Priority:** before new RBAC schema/workflow design.

**Work products:**

- Confirm role catalog and requestability: Member, Vendor/Restaurant, Service Provider, Delivery Rider, Admin, Super Admin.
- Define whether Vendor is always a restaurant role; whether providers/riders can be independent or organization-scoped; what evidence/review and suspension/appeal states mean.
- Define organization creation, verification, ownership transfer and resource cardinality. Approve internal `ORG_OWNER`/`ORG_ADMIN` grants and whether finer staff permission tiers are needed; keep `OrganizationMember` as eligibility/status only, never a duplicate permission store.
- Define Admin/Super Admin bootstrap, MFA/step-up, two-person controls, break-glass operators and audit retention.
- Confirm rider dispatch, customer location consent/precision/retention and handoff proof.
- Select payment methods/provider only after settlement, refunds, disputes, reconciliation, fees/tax and commercial ownership are assigned.
- Set initial market, time-zone, currency scale, privacy/retention, availability, latency, RPO/RTO and operating budget requirements.

**Acceptance criteria:** decisions are recorded with an owner and effective date; unresolved items are marked as explicit launch exclusions; no undocumented policy is encoded as an enum or authorization shortcut.

## Phase 1 — Architecture and identity foundation

**Dependencies:** Phase 0 role and admin decisions. **Priority:** foundational.

**Work:**

1. Design additive tables for role/permission catalog, role applications, user-role assignments with typed `ACCOUNT`/`ORGANIZATION`/`PLATFORM` scope, organization and membership/invitation, plus append-only audit events as approved. Membership is an eligibility gate, not another permission source.
2. Map current profiles to default Member access; backfill existing restaurant owners and service-provider owners into compatible grants without changing their current access.
3. Define policy service and permission identifiers; protect resource ownership, participants, market and organization scope at API/domain boundaries.
4. Define one-time privileged bootstrap/rotation and MFA/step-up/dual-approval enforcement; migrate `ADMIN_FIREBASE_UIDS`/moderator compatibility without public self-assignment. Complete this before enabling role-grant administration.
5. Define `/me/workspaces`, role application and admin review API contracts; define application status separately from assignment status and publish the contract before Flutter integration.
6. Specify scope-aware uniqueness for grants/applications, membership uniqueness, FK/index strategy and migration of current `ServiceProvider.ownerUid @unique`; do not change constraints until cardinality is approved.
7. Extract real Nest feature modules if needed to establish clear boundaries, retaining a single API deployment.

**Acceptance criteria:** populated-database migration rehearsal is repeatable; old Member/business flows remain accessible; grants/revocations are effective on the next API request; self-approval and cross-tenant access are denied; every sensitive change is audited; rollback/cutover steps are reviewed.

## Phase 2 — Core marketplace continuity

**Dependencies:** Phase 1 compatibility layer; current asset implementation remains the baseline.

**Work:**

- Preserve Member-owned asset posting, search, saved listings, cover media and buyer/seller conversations.
- Add organization affiliation only if Phase 0 approves it; do not convert owner identity to a vendor-only account.
- Agree listing moderation and media gallery rules before adding review states, documents or multiple photos.
- Verify market/currency display and API filtering with non-Tanzania markets as fixture/configuration cases, without representing FX conversion as implemented.

**Acceptance criteria:** Member can post/manage a listing without business-role application; organization affiliation cannot overwrite the member actor; published/market visibility and cover authorization are enforced; current routes/data remain backward compatible.

## Phase 3 — Business workflows and fulfilment

**Dependencies:** Phase 1 roles and Phase 0 organization/rider policy.

**Work:**

- Add organization and staff workflows for restaurants and, if approved, service businesses; invite by personal identity, accept/expire/revoke invitation, scope every resource query.
- Move business permissions from owner-only assumptions to role + organization membership + object relationship policies.
- Implement Delivery Rider profile and one `DeliveryAssignment` per offer attempt plus append-only `DeliveryAssignmentEvent`; define reject/expire/cancel/reassign, pickup, handoff and exception transitions. Keep delivery, `FoodOrderStatus` and payment states separate.
- Enforce one active offer per order transactionally with order-row lock and partial unique index across `OFFERED`, `ACCEPTED`, `PICKED_UP`; close old offers before reassigning. Add restaurant/order FK only after historical data/deletion policy review.
- Add only the rider location data required by the approved consent and retention policy.

**Acceptance criteria:** owners and staff use separate accounts; membership alone grants nothing; role + permission + active membership + resource scope are all required; removed/suspended staff lose access immediately; tenant-isolation tests cover catalog, orders, messages and media; delivery history preserves rejected/expired/cancelled/reassigned offers; DB constraints prevent two active offers for one order; retries do not duplicate assignments/events.

## Phase 4 — Messaging, notifications and trust

**Dependencies:** Phases 1–3 identity and participant/org relationships.

**Work:**

- Preserve existing DB-backed inbox, context conversations, blocks, reports and moderation.
- Formalize notification intent/outbox and delivery-attempt state before adding push/email/SMS providers.
- Select channels and providers; define templates, user preferences, retries, dead-letter handling, unsubscribe/legal controls and privacy-safe payloads.
- Define age/mode policies if dating is activated; keep it separate from Friends discovery until approved.

**Acceptance criteria:** notification loss/retry is observable and idempotent; blocked users cannot initiate new contact; conversation visibility remains participant-scoped; reports remain confidential; external delivery failures do not lose durable in-app events.

## Phase 5 — Payments and financial workflows

**Dependencies:** provider/commercial decisions in Phase 0; order state and organization/business model from Phase 3.

**Work:**

- Choose payment provider/methods and merchant settlement model.
- Specify payment attempt, provider reference, immutable amount/currency, event receipt, refund/dispute and reconciliation records.
- Implement an adapter, signed webhook verification, replay defense, provider-event deduplication and idempotent state transitions.
- Define sandbox/prod credential separation and finance audit permissions.

**Acceptance criteria:** client cannot mark paid; callbacks validate signature, replay window, order, amount and currency; duplicate/out-of-order events are safe; refunds/reconciliation are traceable; no card PAN/CVV is stored; sandbox code cannot activate in production.

## Phase 6 — Administration and governance

**Dependencies:** Phase 1 grants/audit; Phase 0 privileged-access policy.

**Work:**

- Deliver permission-scoped application queues, user/organization moderation and grant management.
- Enforce MFA for all privileged identities; add fresh step-up and dual control for Super Admin/RBAC changes; Admin cannot grant Super Admin. Document sealed break-glass, expiry, alerting, audit and revocation.
- Add audit search/retention/export with privacy controls; preserve existing `AdminAction` and report-decision history.
- Establish appeal, correction and support procedures for rejected/suspended applications.

**Acceptance criteria:** no public privilege escalation path; reviewers cannot approve own requests; each action records actor, scope, target, before/after or decision reason, timestamp and correlation ID; access to sensitive audit data is itself auditable.

## Phase 7 — Production readiness and scaling

**Dependencies:** release candidates from the earlier phases; production owner and budget.

**Work:**

- Create isolated dev/staging/prod resources, TLS edge, secrets management, origin/CORS policy, production Firebase project, private media, managed database/Redis or reviewed equivalent.
- Add CI/CD, safe migration sequencing, rollback, API liveness/readiness, worker heartbeat/backlog health, alerting, metrics/traces, queue dashboards, log redaction and on-call runbooks.
- Define API/worker connection-pool budgets across maximum replicas, rate limits, capacity/load tests, RPO/RTO and isolated DB/media restore drills. Verify queue replay after Redis loss from durable DB intent.
- Review API against OWASP API Security Top 10 and Flutter clients against OWASP MASVS/MASTG; complete privacy and incident-response procedures.

**Acceptance criteria:** release is reproducible and auditable; secrets are not present in images/build artifacts; backup restores meet approved RPO/RTO; API/worker saturation and failed jobs alert; security/authorization matrix passes; rollback and incident owners are named.

## Delivery gates

| Gate | Evidence required before moving on |
|---|---|
| Role design to migration | Approved role/application/organization semantics; reviewed schema proposal; seeded/backfill and rollback plan. |
| Migration to enforcement | Verified backfill; compatibility metrics; negative object/tenant authorization evidence; privileged bootstrap review. |
| Organization to rider | Staff permission policy; rider consent/retention; assignment offer-history model, partial unique active-order constraint and state machine. |
| Sandbox to live payment | Provider contract, finance owner, signed callback verification, reconciliation/refund policy, production secret isolation. |
| Beta to production | SLO/RPO/RTO, restoration drill, on-call and alerting, privacy/security review, release rollback. |

## Tracking guidance

Create implementation tickets only after the relevant product decisions are accepted. Keep schema changes separate from client redesign where practical; release compatibility support before enabling new access checks. Each phase should update the SADD evidence/status and close open decisions rather than silently converting recommendations into “implemented” claims.
