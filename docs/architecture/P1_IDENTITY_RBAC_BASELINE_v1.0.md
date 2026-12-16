# JAYTRIX Connect — P1 Identity & RBAC Architecture Baseline v1.0

**Document status:** Architecture baseline for implementation planning. P0 decisions that remain pending are not approved by this document. This baseline does not authorize source-code, schema, migration, Firebase, or database changes.

**Scope:** Identity and account eligibility, role/permission catalogue, scoped grants, organization membership, role applications, privileged approvals, authorization audit, API contracts, and safe migration from current owner/Admin checks.

**Out of scope:** MFA/step-up implementation or enforcement, break-glass or emergency access, delivery/location workflows, payment provider/commercial decisions, and deployment changes.

## 1. Status and source of authority

This baseline translates the corrected P1 proposal into a logical architecture. It is constrained by [P0_POLICY_DECISIONS.md](P0_POLICY_DECISIONS.md), [ARCHITECTURE_DECISION_RECORDS.md](ARCHITECTURE_DECISION_RECORDS.md), the [SADD](JAYTRIX_CONNECT_SADD_v1.0.md), and the [implementation roadmap](IMPLEMENTATION_ROADMAP.md).

The Product Owner selected several directions in project discussion, including the role catalogue with moderation as a permission bundle, organization-scoped restaurant vendor grants, and account- or organization-scoped service-provider/rider grants. These directions are useful design inputs; the current P0 decision register still labels P0-01 through P0-09 and P0-11 through P0-20 **Proposed — approval pending**. This document does not change those statuses. P0-10 has conditional Product Owner approval for design direction only; Security review and technical gates remain pending.

Where older roadmap or SADD language refers to MFA enforcement or break-glass procedures, apply the later P0-10 and ADR-011 clarifications: this P1 baseline does not authorize MFA implementation/enforcement or emergency powers. Any break-glass or emergency procedure requires a separate explicit Product Owner and Security decision and is not part of this design.

### 1.1 Status vocabulary

| Label | Meaning |
|---|---|
| **Current** | Verified repository behavior, not a target design or policy approval. |
| **Selected direction; register pending** | Product Owner direction expressed in project discussion, but the formal P0 register remains pending approval. Use as a planning input and retain the pending status. |
| **Conditional approval** | P0-10 design direction only. It does not authorize implementation or privileged MFA enforcement. |
| **Pending decision** | Requires explicit Product Owner, Security, or Operations disposition before the dependent work. |
| **Technical recommendation** | Architecture proposal to review and approve before implementation. |
| **Proposed endpoint/model** | Does not exist in the repository unless explicitly marked current. |

## 2. Current repository baseline

- Firebase ID tokens establish request identity. The API verifies tokens, but current verification does not request token revocation checking. [identity.ts](../../apps/api/src/identity.ts)
- `Profile` is keyed by Firebase UID and has a `suspended` boolean. There is no implemented general account-status state machine. [schema.prisma](../../apps/api/prisma/schema.prisma)
- Admin authorization currently includes `ADMIN_FIREBASE_UIDS`; moderation uses a Firebase claim or database override. These are existing compatibility behavior and must remain until a separately approved and verified cutover. [member-guard.ts](../../apps/api/src/member-guard.ts)
- Existing `/me/access` returns Admin/moderator booleans and `PUT /me` opens/updates the Profile. There is no current `GET /me` or `/me/workspaces`. [profiles.ts](../../apps/api/src/profiles.ts)
- `FoodRestaurant.ownerUid` and `ServiceProvider.ownerUid` support current owner-based checks. The service-provider owner is unique; restaurant uniqueness is not the same. No organization or role-grant models currently exist.
- `AdminAction` is a narrow current audit record, not a general append-only authorization event log.
- Flutter currently authenticates and presents workspaces without server-derived RBAC workspace data. Client visibility is not authorization.

The logical ERD and API contracts below are proposed. They are not Prisma schema, migration, or route claims.

## 3. Database architecture

See the [P1 logical ERD](diagrams/p1_identity_rbac_erd.mmd). Existing Profile is shown as current; all other identity/RBAC entities in the diagram are proposed unless specifically marked otherwise.

### 3.1 Entity catalogue

| Entity | Purpose and key fields | Status / integrity rules |
|---|---|---|
| `Profile` | Current Firebase UID principal; existing `suspended` boolean. | Current. Do not add unsupported account states in P1. Missing Profile on a protected request is a bootstrap/integrity failure and must deny access. Selected P0-01 direction: successful application registration persists both the Profile and one account-scoped `MEMBER` UserRole grant. |
| `Role` | Stable `code`, display metadata, allowed scope, whether self-requestable. | Proposed catalogue. Role codes immutable; scope/self-requestability changes audited and controlled. |
| `Permission` | Stable `code`, resource/action description, sensitivity classification. | Proposed catalogue. Permission codes immutable identifiers; descriptive text may evolve under controlled review. |
| `RolePermission` | Role-to-permission mapping, keyed by `(roleCode, permissionCode)`. | Sole permission mapping. FKs to Role and Permission; unique pair; no permission booleans elsewhere. Changes require privileged approval and audit. |
| `Organization` | Stable organization ID, type, market and display/legal metadata; separate verification status, operational lifecycle status, suspension state, and closure state/attribution. | Proposed. P0-05 requires verification before activation; P0-08 requires a distinct organization lifecycle. Exact states, closure semantics, and allowed transitions remain subject to P0 approval. Suspension is scoped to this organization and must not suspend the Profile or unrelated organizations. |
| `OrganizationMember` | `(organizationId, profileUid)`, descriptive relationship kind, membership state, creation/suspension/removal actors, timestamps, and reasons including suspension reason. | Eligibility only. FK to Organization and Profile; unique pair; indexes `(profileUid,status)` and `(organizationId,status)`. Membership labels never grant permission. Suspension and removal retain actor/time/reason in immutable lifecycle audit even if current membership state is updated. |
| `UserRole` | Profile, exact role code, typed `scopeType`, optional `organizationId`, grant status, grantor, approver attribution where required, approval/change-request link, reasons and lifecycle timestamps. | Sole role-grant source. FKs to Profile/Role/Organization and applicable change request; scope validation and uniqueness rules below. Approval state is held by the request/approval records, not conflated with grant status. Required approvals must complete before `ACTIVE`. `ACTIVE → SUSPENDED → ACTIVE` reinstatement is permitted through authorized, audited action. `REVOKED` is terminal. |
| `RoleApplication` | Applicant, requested role/scope, `createdAt`, application status, reviewer identity, decision actor/time/reason, optional linked grant-intent request, protected evidence references. | Separate from UserRole lifecycle. `APPROVED` records an application decision only and does not itself authorize the applicant. FKs; at most one unresolved application per applicant/role/scope, with explicit handling for nullable organization scope. Each status transition is recorded in immutable authorization audit history using only the documented lifecycle statuses. |
| `OrganizationInvitation` | Organization, unique token digest, bound verified-account identifier reference, status, expiry, issuer/acceptor and timestamps. | Proposed. Token itself is never stored; single-use, account-bound, rate limited. Seven-day expiry is proposed, not final. Identifier and limits remain pending. |
| `AuthorizationChangeRequest` | Requested action, requester, subject, typed target scope, target type/ID, organization FK when applicable, canonical request payload/digest, reason, approval state, `createdAt`, and `submittedAt`. | Technical recommendation to support privileged approvals and pending grant intent. `createdAt` records request-row creation; `submittedAt` records when its canonical contents are finalized and digest-bound for review. Contents are immutable from submission; changed requests require a new request/version. Approval policy and operation coverage require P0 approval. |
| `AuthorizationApproval` | Change request, approver, decision, reason, time, and digest/version of the exact request approved. | Technical recommendation. FKs to request and approver Profile; distinct-approver constraint; requester/subject cannot satisfy the independent approval rule. Reject approval if request digest/version no longer matches. |
| `AuthorizationAuditEvent` | Actor/subject, action, target and typed scope, organization FK, outcome/reason, request/correlation ID, before/after summaries, and optional change-request FK. | Proposed append-only authorization audit. No credential, raw token, MFA secret, or unnecessary evidence content. Retention and tamper-evidence controls remain open. |

### 3.2 Role and permission catalogue

The exact P0-02 role codes selected by the Product Owner are `MEMBER`, `RESTAURANT_VENDOR`, `SERVICE_PROVIDER`, `RIDER`, `ORG_OWNER`, `ORG_ADMIN`, `ADMIN`, and `SUPER_ADMIN`. Do not introduce alternate codes for the same concepts. Moderation is a permission bundle, not a separate role. Every successfully registered application account receives a persisted account-scoped `MEMBER` UserRole grant; business-role administration cannot delete, suspend, or revoke this baseline grant. This is the selected product direction, while P0-01/P0-02 remain formally pending until explicitly approved and recorded.

| Role | Permitted scope design | Constraints |
|---|---|---|
| `MEMBER` | Account | Persisted baseline UserRole grant created during successful application registration; not removable, suspendable, or revocable through business-role administration. Exceptional account-wide restrictions use the existing account lifecycle under separately approved policy. |
| `RESTAURANT_VENDOR` | Organization only | Must match active membership and the restaurant/resource organization. |
| `SERVICE_PROVIDER` | Account or organization | Independent and organization-operated providers are both supported directions. |
| `RIDER` | Account or organization | Independent and fleet membership are both supported directions. Actual rider workflows are later-phase work. |
| `ORG_OWNER`, `ORG_ADMIN` | Organization | Explicit organization-management permissions only; relationship labels alone do not authorize. |
| `ADMIN`, `SUPER_ADMIN` | Platform | Narrow permission grants, never implicit blanket data access. Privileged provisioning is approval-controlled. MFA is not implemented or authorized by this baseline. |

`RolePermission` remains the only role-to-permission mapping. A role name does not authorize an API action without an active grant, valid scope, required permission, resource policy, and any applicable membership condition. The baseline `MEMBER` grant is persisted for each successfully registered account; this does not imply every permission is assigned to every role without the approved RolePermission catalogue.

### 3.2.1 Organization lifecycle dimensions

Keep these dimensions separate instead of overloading one `status` field:

- **Verification status:** records whether required organization evidence has been reviewed. P0-05 requires verification before activation; exact values and evidence rules remain pending.
- **Operational lifecycle status:** records whether the organization is eligible to operate after verification. P0-05 proposes pending verification and activation; do not add unapproved transitions.
- **Suspension state:** separate nullable suspension actor, timestamp, and reason (or equivalent lifecycle event). A suspension blocks operations only for this organization. It does not suspend the person’s account or access to other organizations.
- **Closure state:** separate closure timestamp, actor, and reason/state marker. Closure semantics, reversibility, data-retention effects, and allowed transitions require P0-08 approval; do not infer that closure is equivalent to suspension or deletion.

The ERD fields are a logical separation, not a finalized enum/state machine. Organization-level suspension takes precedence for resources in that organization only; account suspension remains global to the Profile.

### 3.3 Scope and relational integrity

`UserRole.scopeType` is one of `ACCOUNT`, `ORGANIZATION`, or `PLATFORM`. Enforce consistency with both application validation and database constraints:

- `ACCOUNT`: `organizationId` must be null.
- `ORGANIZATION`: `organizationId` must reference exactly one Organization.
- `PLATFORM`: `organizationId` must be null; a null organization ID never means platform scope on its own.
- In PostgreSQL, use row-local `CHECK` constraints for the exact scope/nullability pairing and real foreign keys for non-null organization IDs. PostgreSQL `CHECK` constraints cannot validate `Role.allowedScope` by reading another table; enforce that relation in the authorization write service and, if database-level enforcement is required, use a normalized role-allowed-scope relation with composite FK or a reviewed trigger.
- Apply the same organization-scope/nullability check and Organization FK rule to typed `RoleApplication`, `AuthorizationChangeRequest`, and `AuthorizationAuditEvent` scope fields. For polymorphic `targetType/targetId`, PostgreSQL cannot provide one ordinary FK across unrelated target tables; use typed domain-specific references or transactionally validate the target FK and scope in the service. Do not leave a client-supplied target ID unchecked.
- For audit actor identity, enforce a row-local `CHECK`: `HUMAN` requires a valid `actorUid` and no `systemActorCode`; `SYSTEM` requires a stable `systemActorCode` and null `actorUid`. This preserves traceability without inventing a human actor.
- Approval rows reference an immutable change-request ID/version/digest and approver Profile. Enforce uniqueness for one decision per approver/request-version, then lock and revalidate the request digest/version and quorum in the transaction that activates the grant. `AuthorizationApproval` is the authoritative complete approval history; `UserRole.approverUid`, if retained, is only the final activation attribution and not a substitute.
- Role catalogue allowed-scope policy must match the grant scope. Restaurant vendor grants are organization-scoped. Provider/rider grants may use account or organization scope as selected direction.
- `UserRole` stores `grantorUid`, `approverUid` when required, `grantStatus`, `authorizationChangeRequestId` when approval/change control applies, and reason/timestamps. Approval state remains on the linked change request/approval records; it is not a UserRole grant status.
- A grant is inserted as non-effective/pending (or only created at final approval) and cannot have `grantStatus = ACTIVE` until all required approvals for the exact immutable request are complete. Choose the physical representation during schema review; preserve this invariant either way.
- Allow `ACTIVE → SUSPENDED` only through authorized, audited action and `SUSPENDED → ACTIVE` through authorized, audited reinstatement. Preserve every suspension and reinstatement in append-only audit/lifecycle history; current-row timestamps alone are not the complete history.
- `REVOKED` is terminal. A revoked grant cannot be reinstated; restoration requires a new reviewed grant. Record revocation actor, timestamp, and reason immutably.
- Business-role administration cannot remove or revoke the baseline account-scoped `MEMBER` grant. Its exceptional restriction must use the approved account lifecycle, not a grant mutation.
- `grantorUid` identifies a human grantor where applicable. For a system-generated baseline grant, identify the actor as a system principal (`grantorType = SYSTEM` plus stable `systemActorCode`) with no fabricated human UID. If `approverUid` is retained, define it as attribution for the final activation action only; `AuthorizationApproval` is authoritative for the full approval history.
- `expiresAt` is optional only if Product Owner policy approves grant expiry for the relevant role. Do not add an assumed default expiration.
- For an organization grant, authorization also requires an active membership in that same organization.
- Organization verification/operational lifecycle and suspension must be checked separately. Organization suspension denies operations in that organization only; it does not disable other organization grants or globally suspend a member.
- Enforce one current/non-revoked grant per `(profile, role, scope)`. PostgreSQL nullable uniqueness needs separate partial unique indexes for organization and non-organization scopes, or a normalized non-null scope key; include statuses `ACTIVE` and `SUSPENDED` as current. Preserve historical grants; do not reuse a revoked row.
- For memberships, enforce unique `(organizationId, profileUid)` and FK integrity. Suspending membership denies its organization grants immediately; removal and grant revocation commit together. Retain removal actor, timestamp, and reason in immutable lifecycle audit even if the current membership row is updated.
- `AuthorizationChangeRequest.createdAt` precedes or equals `submittedAt`; approval timestamps follow submission and reference the exact request version/digest. Grant activation and its audit occur only after required approvals; audit events preserve a correlation/request link and their own occurrence timestamp for chronology. These timestamps are audit metadata, not a new policy state.
- `RoleApplication` unresolved uniqueness covers `PENDING` and `UNDER_REVIEW`. Use separate partial indexes for account/platform vs organization scopes, or a normalized scope key. A referenced organization ID uses an FK; account/platform scopes require null organization ID.
- FKs should restrict deletion of referenced roles, permissions, profiles, organizations, approvals, and audit targets where deletion would destroy history. Use status/retention handling rather than cascade-deleting authorization history.
- Add indexes for grant lookup by `(profileUid,status)`, `(organizationId,status)`, and `(roleCode,status)`; membership lookup by `(profileUid,status)` and `(organizationId,status)`; application reviewer queues; invitation digest and expiry; audit subject/action/time queries. Final index set must follow query plans and data volume.
- Validate organization resource FKs and maintain one-resource-to-owning-organization semantics unless Product Owner approves shared/co-managed resources.

## 4. Authorization architecture

See the [protected request sequence](diagrams/p1_authorization_request_sequence.mmd).

### 4.1 Decision order

1. Verify Firebase token signature, issuer, audience, expiry, and UID. P1 does not add MFA or step-up checks.
2. Load Profile. Deny when absent or `suspended = true`. The existing boolean remains the account lifecycle input; do not invent additional account states.
3. Resolve the route action and target object from server-side context. Do not trust client-supplied role, workspace, organization, permission, or owner values.
4. Load current UserRole grant(s) and RolePermission mapping from the database.
5. If organization-scoped, require active OrganizationMember for the same Profile and Organization.
6. Resolve resource scope. For linked business resources, require the same organization ID and do not fallback to `ownerUid`. For unlinked legacy resources, preserve existing owner-UID behavior until an approved cutover.
7. Apply participant/ownership, market, and domain-state checks. A role or permission cannot bypass these domain rules.
8. Deny by default on missing, inconsistent, stale, or ambiguous records. Do not reveal an inaccessible object when existing API conventions use a non-disclosing 404.
9. For authorization-changing actions, enforce approvals and write state plus audit within one database transaction.

### 4.2 Scope-specific paths and suspension precedence

| Request path | Required evaluation | Legacy behavior |
|---|---|---|
| Account-scoped grant | Active Profile; active account-scoped UserRole; RolePermission; account-resource/participant/domain checks. | This path authorizes eligible account-scoped operations and is distinct from the compatibility path for routes that currently use owner-UID checks. It does not grant access to an organization-linked resource. |
| Organization-scoped grant | Active Profile; organization operationally eligible and not suspended/closed under approved policy; active OrganizationMember; active org-scoped UserRole for the same organization; RolePermission; resource belongs to that organization. | Organization suspension affects only this organization’s operations. It does not suspend the Profile or access in other organizations. |
| Platform-scoped grant | Active Profile; active platform-scoped UserRole; explicit RolePermission and target/action policy. | Null organization ID alone is not platform authority. No blanket Admin bypass. |
| Unlinked legacy owner-UID resource | Active Profile; for routes that currently use owner-UID checks, execute the same existing owner-UID/participant authorization behavior for the unlinked record. | Do not require a new RBAC grant before the approved migration. This compatibility path is route/resource-specific and remains until separately approved cutover. It neither replaces nor prohibits account-scoped grant authorization on other account-scoped operations. |
| Linked organization-owned resource | Active Profile; resolve organization from the resource; check organization lifecycle/suspension, active membership, matching organization-scoped grant and permission, then domain policy. | Never fallback to `ownerUid` if any linked-resource check fails. `ownerUid` remains attribution, not an alternative authority. |

Precedence is: (1) Profile suspension denies all protected application access; (2) for organization work, that organization’s suspension/operational ineligibility denies only operations in that organization; (3) membership suspension/removal denies the user’s access in that organization; (4) grant suspension denies that grant until authorized, audited reinstatement; (5) grant revocation denies permanently, and a revoked grant can be replaced only by a new reviewed grant; (6) missing permission, scope mismatch, resource policy failure, or invalid domain transition denies the action. A member can remain active in other organizations when one membership is suspended. Neither a client workspace nor an old Firebase token overrides current database state.

### 4.3 Security boundaries

- Firebase proves identity; application database state decides application authorization.
- `RolePermission` maps roles to permissions; `UserRole` grants roles; `OrganizationMember` gates org-scoped grants. No duplicate authority in JWT custom claims or Flutter state.
- NestJS guards establish identity and coarse permission context; domain services/repositories enforce object and organization scope on queries and writes.
- Privileged UI is not a security boundary. The server re-evaluates every request.
- P0-10’s conditional direction may inform future architecture only. No claim checking, challenge UI, step-up enforcement, or privileged MFA route is implemented by this P1 baseline. Configuration and end-to-end validation, as well as pending Security decisions, remain required before such work.
- No break-glass, emergency access, or hidden environment-variable bypass is introduced.

## 5. Proposed API contracts

All endpoints below are proposals unless marked **Current**. JSON shapes are illustrative contract proposals, not existing route behavior. Authenticated proposed endpoints use Firebase bearer identity; all input is DTO-validated and object-scoped server-side.

### 5.1 Member identity/workspace

**Proposed registration/bootstrap behavior:** successful application registration creates or idempotently ensures the Profile and its persisted account-scoped `MEMBER` UserRole in one PostgreSQL transaction. Registration is considered complete in the application only after this database bootstrap commits. Firebase account creation and PostgreSQL are separate systems and cannot be made atomic by a database transaction; if Firebase creation succeeds but bootstrap fails, return/recover through an idempotent retry rather than treating the account as fully bootstrapped. The system-created grant has a system actor identity in audit/provenance, not a fabricated human grantor. This is the selected P0-01 direction; the formal P0 register remains pending until explicitly approved and recorded. The current `PUT /me` creates a Profile only and does not yet create a UserRole grant.

| Method / path | Status | Contract |
|---|---|---|
| `PUT /api/v1/me` | **Current** | Opens Profile using authenticated UID; accepts optional `displayName`; returns `memberId` and `displayName`. |
| `GET /api/v1/me/access` | **Current** | Returns current `{ "admin": boolean, "moderator": boolean }`; compatibility only, not target RBAC contract. |
| `GET /api/v1/me` | Proposed | Returns authenticated Profile summary and suspension/eligibility-safe fields; never returns grants as client-authoritative credentials. Example: `{ "memberId":"…", "displayName":"…", "suspended":false }`. |
| `GET /api/v1/me/workspaces` | Proposed | Returns presentation workspaces derived from current active grants/membership. Example: `{ "items":[{"kind":"organization","organizationId":"…","label":"…","roleCodes":["RESTAURANT_VENDOR"],"capabilities":["food.catalog.manage"]}] }`. Capability list is advisory to UI only. |

### 5.2 Role applications

| Method / path | Status | Proposed contract |
|---|---|---|
| `POST /api/v1/role-applications` | Proposed | Request: `{ "roleCode":"SERVICE_PROVIDER", "scopeType":"ACCOUNT", "organizationId":null, "marketCode":"…", "evidenceRefs":[] }`. Server binds applicant to token UID; caller cannot set applicant/reviewer/status. Response: `201` with `{ "id":"…", "status":"PENDING", "createdAt":"…" }`. |
| `GET /api/v1/me/role-applications` | Proposed | Returns caller’s own applications and decisions, excluding reviewer-only/private evidence fields. |
| `GET /api/v1/admin/role-applications?status=PENDING` | Proposed | Reviewer queue, requiring a narrowly scoped review permission. |
| `POST /api/v1/admin/role-applications/{id}/decision` | Proposed | Request: `{ "decision":"APPROVE|REJECT", "reason":"…" }`. Applicant cannot review own request. The decision and its audit event commit together. If approval starts a grant workflow, a linked pending `AuthorizationChangeRequest` (grant intent) may be created in that same transaction; this does not activate a grant. |

Application and grant statuses are separate. `RoleApplication` status `APPROVED` is an eligibility/review decision only; it does not automatically authorize the applicant and does not by itself make a `UserRole` grant active. Grant creation and grant activation are separate lifecycle concerns. Where a grant requires further approval, persist the approved application decision, linked pending grant intent/change request, and audit event transactionally; then activate only after all required grant approvals are complete and eligibility/scope are revalidated. Any approval counted toward grant activation must be defined by the approved grant policy and recorded in `AuthorizationApproval`; application status alone is never an authorization check.

The documented application statuses are `PENDING`, `UNDER_REVIEW`, `APPROVED`, `REJECTED`, and optionally `WITHDRAWN` if that option is explicitly adopted. Do not add other statuses. Persist `createdAt`, current reviewer identity, decision actor, decision timestamp, and decision reason. Each accepted status change records its from/to status, actor, reason, and time in immutable authorization audit history. The permitted transition edges and whether `WITHDRAWN` is adopted remain governed by the P0-04 approval; this baseline does not invent additional edges.

### 5.3 Organization membership and invitations

| Method / path | Status | Proposed contract |
|---|---|---|
| `GET /api/v1/organizations/{organizationId}/members` | Proposed | Lists only members visible to the caller’s organization-scoped permission. |
| `POST /api/v1/organizations/{organizationId}/invitations` | Proposed | Request identifies a verified account identifier and intended membership; server creates a single-use digest and expiry. Proposed seven-day expiry/rate limit remain pending P0 approval. |
| `POST /api/v1/invitations/{token}/accept` | Proposed | Authenticated account must match the invitation’s still-verified binding; consumes token atomically and activates membership only under approved verification policy. |
| `POST /api/v1/organizations/{organizationId}/members/{profileUid}/suspend` | Proposed | Request `{ "reason":"…" }`; permission and scope required; suspension denies org grants immediately and is audited. |
| `POST /api/v1/organizations/{organizationId}/members/{profileUid}/remove` | Proposed | Request `{ "reason":"…" }`; remove membership and revoke scoped grants transactionally, preserving history. |

Organization registration, verification evidence, location cardinality, and owner-transfer details remain policy-gated. This API list does not decide them.

### 5.4 Role grant and permission catalogue administration

| Method / path | Status | Proposed contract |
|---|---|---|
| `GET /api/v1/permissions` | Proposed | Returns stable permission codes/descriptions for authenticated product clients where safe; sensitive/internal classifications may be filtered. It does not expose authorization authority. |
| `GET /api/v1/admin/roles` | Proposed | Returns role codes and scopes to authorized administrators. |
| `GET /api/v1/admin/role-grants?profileUid=…` | Proposed | Scoped administrative read; records grant status/scope and provenance with field filtering. |
| `POST /api/v1/admin/role-grants` | Proposed | Creates an authorization change request, not an immediately effective grant. Request includes subject, one exact role code, typed target scope, target type/ID, and reason; requester/approver/status are server-bound. A grant cannot be `ACTIVE` before all required approvals complete. |
| `POST /api/v1/admin/role-grants/{grantId}/suspend` | Proposed | Suspends an active grant with reason and audit; current database state denies subsequent requests. |
| `POST /api/v1/admin/role-grants/{grantId}/reinstate` | Proposed | Reinstates a suspended grant to `ACTIVE` only through an authorized, audited action after required approval. This endpoint cannot reinstate a `REVOKED` grant. |
| `POST /api/v1/admin/role-grants/{grantId}/revoke` | Proposed | Terminal revocation with reason and audit. Restoration uses a new grant. |

### 5.5 Privileged approval workflow

| Method / path | Status | Proposed contract |
|---|---|---|
| `GET /api/v1/admin/authorization-change-requests?status=PENDING` | Proposed | Returns actions awaiting an eligible, independent approver. |
| `POST /api/v1/admin/authorization-change-requests/{id}/approvals` | Proposed | Request `{ "decision":"APPROVE|REJECT", "reason":"…" }`; approver identity derives from Firebase token; duplicate approval and requester/subject conflicts are rejected. |

Two-person approval is a selected direction for privileged governance, but P0-09 is formally pending and the exact action coverage/approver eligibility is unresolved. The target must require distinct authorized approvers and no effective change until required approval is complete. MFA/step-up assurance is not specified as an implemented API field or accepted client assertion here; its enforcement is separately gated by P0-10.

An authorization change request has immutable submitted contents: `actionCode`, `subjectUid` (when applicable), `targetScopeType`, `targetOrganizationId` (only for organization scope), `targetType`, `targetId`, and canonical requested payload. Persist a payload digest and version. Each approval records the request ID plus the exact digest/version the approver reviewed. At approval and execution, recompute/compare that digest under a lock. Any content change invalidates prior approvals and requires a new request/version; no approval may be applied to altered contents. A typed target means scope and identity are explicit: `targetScopeType` is `ACCOUNT`, `ORGANIZATION`, or `PLATFORM`; `targetOrganizationId` is required iff scope is `ORGANIZATION`; `targetType` and `targetId` identify the target object or grant. Polymorphic target IDs cannot use one generic FK, so domain services must validate the target-specific FK and scope before accepting the request.

### 5.6 Error contract

Proposed errors follow existing API conventions where possible: `401` unauthenticated, `403` denied/suspended, non-disclosing `404` where object existence is sensitive, `409` lifecycle/duplicate/idempotency conflict, `422` invalid state/scope, `429` rate limit, and `503` unavailable dependency. Do not return whether another user has a grant or organization membership.

## 6. Migration architecture

Preserve current access behavior until explicit approval, verified mapping, and cutover. The migration is additive and dual-compatible; it does not rewrite Firebase UIDs, Profile identifiers, owner attribution, or historical actor records.

### 6.1 Owner UID and organization linking

1. Inventory restaurant and service-provider owners and relevant child data; retain source UID and actor history.
2. Obtain approved mapping evidence linking each business resource to an organization and active owner membership. Do not infer a shared organization from matching names or contact details.
3. Add nullable organization references and deploy code that supports both linked and unlinked records.
4. For unlinked records, continue the current owner-UID policy. For linked records, require current scoped grant, permission, membership, and resource organization match; never fallback to owner UID.
5. Backfill and reconcile every resource before enforcing org checks for that resource family. Preserve historical order/service/message actor values.
6. Validate cardinality before changing `ServiceProvider.ownerUid` uniqueness or restaurant uniqueness. Support multiple locations only after the Product Owner confirms the intended resource model.

### 6.2 Legacy Admin mapping and shadow evaluation

1. Capture `ADMIN_FIREBASE_UIDS` membership through a controlled procedure without exposing values in logs/docs. Preserve configuration and existing access while reviewing.
2. For every UID, record identity verification evidence, current operational duty, proposed least-privilege permission/scope, sponsor, reviewer, and disposition. Unknown/disputed entries do not get guessed into grants.
3. Provision mapped grants under approved governance. Never map the whole allowlist to Super Admin. Initial Super Admin bootstrap remains out-of-band and is not operationally defined/authorized here.
4. Shadow-evaluate old and new decisions without changing responses. Store restricted mismatch telemetry with request correlation and avoid sensitive data exposure.
5. Measure: decision agreement by route/action/scope; count and classification of allow→deny and deny→allow mismatches; unmapped identities; missing Profile/grant/membership; audit-write success; and latency/error impact. Every privileged mismatch must be explained and dispositioned; no unexplained privileged mismatch is acceptable for cutover.
6. Pilot with a small approved cohort, rollback switch, monitored support process, and cross-tenant/negative authorization tests.

### 6.3 Rollback and cutover

Rollback must restore the pre-cutover decision path without losing new audit or grant history. It must be rehearsed using a representative database copy and documented before enforcement.

Cutover criteria:

- Complete evidence-backed mapping for every active legacy Admin and owner/resource pair in the cutover scope.
- No unexplained privileged parity mismatch; non-privileged mismatches have explicit disposition and acceptance.
- Database constraints, scope tests, transaction/audit tests, and migration reconciliation pass.
- Rollback is rehearsed and operational owner assigned.
- Product Owner, Security, and Operations approve the specific cutover scope.

Retire `ADMIN_FIREBASE_UIDS` only after DB grants are the enforced authority, the pilot is stable under approved monitoring, and explicit cutover approval is recorded. Remove the allowlist as an authorization fallback; do not keep it as hidden parallel authority. This does not alter the current repository behavior before that gate.

## 7. Authorization audit and privileged controls

### 7.1 Transaction guarantees

For database changes, commit authorization state and its `AuthorizationAuditEvent` in the same transaction. If the audit write fails, roll back the privilege/membership/grant change and return failure; do not fail open. Use row locking or appropriate concurrency controls for approvals and uniqueness races. Ensure duplicate/retried requests are idempotent where appropriate.

Each event should include: `actorUid`, optional `subjectUid`, `actionCode`, `targetType`, `targetId`, typed `scopeType`, optional `organizationId` FK, `outcome`, `reason`, `requestId`/correlation ID, minimal `beforeStateSummary` and `afterStateSummary`, timestamp, and optional `authorizationChangeRequestId` FK. The approval/change-request link is omitted for unrelated events. Summaries must omit secrets and unnecessary personal data. Retention, legal hold/deletion, storage integrity and tamper-evidence controls, audit-reader roles, backup/export, monitoring ownership, and audit-unavailable procedures remain pending Security/Operations decisions.

Where an operation spans PostgreSQL and Firebase or another external service, do not claim atomicity. Use an outbox/retry and reconciliation approach if later required; do not begin external side effects before a durable intent/audit record exists.

### 7.2 Append-only and integrity

Application APIs must not update/delete historical authorization events. Separate database/application privileges for event insertion and read access; restrict access and audit sensitive reads. Minimize personal data and never store raw bearer tokens, MFA secrets, invitation tokens, or document contents in audit fields. Integrity mechanisms such as write-once storage or cryptographic chaining are technical options, not approved controls. A system-generated event uses `actorType = SYSTEM`, a stable `systemActorCode` identifying the responsible service/process, and a null human `actorUid`; do not invent a person as actor. Human actions use the authenticated Profile UID and the appropriate actor type.

Retention period, legal hold/deletion behavior, backup/export rules, integrity mechanism, alert ownership, and audit-unavailable operational response remain Security/Operations decisions. Until resolved, do not invent a retention duration or claim tamper-proof audit.

### 7.3 Separation of duties and escalation controls

- Requester cannot approve their own authorization change; subject cannot act as the independent second approver.
- Approvers must have distinct authenticated identities and the required current permission/scope.
- Admin cannot grant itself Super Admin. Public role applications cannot create platform grants.
- The grant/permission catalog contains no universal Admin bypass.
- Approval requirements apply only to the operation classes explicitly approved in policy. Do not silently expand or reduce dual-control coverage.
- No break-glass, emergency account, hidden bypass, or emergency authority is defined or introduced.

## 8. Decision register

This register distinguishes project-selected direction from formal P0 state. “Selected in discussion” is not the same as formally approved in the policy register.

| ID / area | Classification | Status and dependency |
|---|---|---|
| Role catalogue; moderation as permission bundle | Selected direction; register pending (P0-02) | Use for design; formal PO approval required before coding/seed. |
| Restaurant vendor org scope; provider/rider account or org scope | Selected direction; register pending (P0-03) | Supports typed scope design; formal PO approval needed before schema enforcement. |
| Single-use, hashed, verified-account-bound invitation; proposed 7-day expiry/rate limits | Selected direction with details pending (P0-07) | Identifier and rate policy unresolved; full invitation workflow may be later. |
| Two-person initial Super Admin bootstrap and subsequent privileged approvals | Selected direction; register pending (P0-09) | Custodians, eligible approvers, operation coverage, verification and operational procedure pending. No emergency powers. |
| P0-10 Firebase Identity Platform/MFA design direction | Conditional approval | Design preparation only. Security review, factor catalogue, action-bound challenge, revocation route scope, `auth_time` validation and supported desktop platforms pending. No implementation/enforcement authorization. |
| Existing Profile suspension precedence | P0-20 proposed; current field exists | P1 may preserve and enforce current suspension check; new emergency triggers/authority are not approved. |
| Account state machine beyond current suspension boolean | Not specified | Do not introduce extra states without explicit PO approval. |
| Organization type, verification evidence, sole proprietor, multi-location/shared-resource cardinality | Pending PO | Resolve only what affects P1 schema/scope; remaining operational detail may follow later. |
| Admin mapping evidence and cutover ownership | Pending PO/Security/Operations | Required before allowlist retirement or enforced DB Admin cutover. |
| Audit retention, integrity, access, alerting and failure runbook | Pending Security/Operations | Transactional audit failure behavior is this baseline’s technical recommendation; retention/control values remain open. |
| Delivery, rider location and GPS retention | Pending P0-12–14 | Later delivery/location phase; 30-day GPS proposal remains provisional. |
| Payment provider, merchant of record, settlement, fees and refund thresholds | Pending P0-15–18 | Later payment phase; no commercial choice implied. |
| Break-glass/emergency powers | Not approved / not authorized | Separate explicit Product Owner and Security decision required before any future design or implementation. |

## 9. Milestones and readiness criteria

| Milestone | Scope | Exit criteria / dependency |
|---|---|---|
| **P1-0: Policy closure** | Record PO disposition of P0-01–09, P0-11, P0-20 and relevant P0-19 launch scope; Security/Operations review for privileged controls, audit and migration. | Role/permission matrix, lifecycle, scope/cardinality, owner compatibility, Admin evidence and audit failure behavior are sufficiently defined. P0-10 stays conditional and implementation-prohibited. |
| **P1-1: Logical and physical schema review** | Finalize ERD, scope constraints, FKs, indexes, history and retention placeholders. | Approved cardinality and role/scope policy; nullable uniqueness solved; no unsupported account states; migration review completed before schema work. |
| **P1-2: Additive migration and mapping rehearsal** | Add tables/nullable links; seed stable catalogue; map legacy owners/Admins with evidence. | Rehearsal, integrity checks, reconciliation, rollback and preservation of current behavior demonstrated. No live database action is authorized by this baseline. |
| **P1-3: Authorization service in shadow mode** | Evaluate account, grant, permission, membership, scope and resource rules without changing existing decisions. | Parity metrics and mismatch disposition meet cutover criteria; no unexplained privileged mismatch; negative tests pass. |
| **P1-4: Controlled authorization pilot** | Enforce DB authorization for explicitly approved scope/cohort; retain rollback. | Monitoring, audit completeness, rollback and support ownership approved; cross-scope and negative authorization tests pass. |
| **P1-5: Admin allowlist retirement** | Remove `ADMIN_FIREBASE_UIDS` only as an authority source after approved cutover. | Complete evidence-backed mapping, clean privileged parity, tested rollback, explicit PO/Security/Operations sign-off. |
| **P1-6: Flutter workspace integration** | Use `/me/workspaces` to present available workspaces; keep API authoritative. | API contract stable; refresh/stale-state tests pass; direct unauthorized API calls remain denied. |
| **Later P3/P5** | Delivery/rider/location and payment lifecycle. | Resolve P0-12–14 for P3 and P0-15–18 for P5. No P1 dependency unless those decisions alter identity/scope assumptions. |

## 10. Verification strategy

### P1 database/API tests

- Scope integrity: account/platform grants with organization IDs rejected; org grants without valid organization rejected; role allowed scope enforced; duplicate current grant rejected.
- FK/uniqueness: duplicate membership, duplicate role-permission pair, invalid applicant/reviewer/approver references, and duplicate unresolved application rejected.
- Lifecycle: suspended account denies all protected access; suspended membership disables all organization grants; authorized grant suspension can be reinstated with an audit event; revoked grant remains terminal and restoration requires a new grant with preserved history.
- Authorization negatives: missing Profile, missing grant/permission, wrong scope, cross-organization resource ID, inactive membership, stale client workspace, client-supplied role/organization, and invalid domain transition all deny.
- Legacy compatibility: unlinked restaurant/provider still follows existing owner policy; linked resource never falls back to owner UID; historical actor IDs remain unchanged.
- Self-approval/separation: applicant cannot decide own application; requester/subject cannot provide second approval; Admin cannot grant itself Super Admin; no state changes before required approvals.
- Audit atomicity: injected audit-write failure rolls back authorization changes; duplicate/retried approval remains idempotent; concurrent approvals cannot exceed or bypass required quorum.
- Migration/admin shadow: mappings are evidence-backed; parity metrics classify allow-to-deny and deny-to-allow mismatches; rollback restores old decision behavior without discarding history.

### Flutter tests

- Workspace list is presentation-only and reflects server state after refresh.
- Stale cached workspace cannot access protected routes/API actions after suspension or grant revocation.
- Existing sign-in/session restoration and current member/business flows remain compatible during migration.

### Explicitly deferred tests

MFA claim validation, action-bound step-up, freshness, token revocation behavior, and privileged desktop support are technical gates for a separately approved MFA implementation. They are not acceptance criteria for an MFA feature in P1 because this baseline does not authorize that implementation. Delivery/location tests belong to P3; payment/provider tests belong to P5.

## 11. Assumptions requiring explicit confirmation

1. The role and scope directions selected in discussion remain the intended direction; the P0 register will be updated only through explicit approval, not by this baseline.
2. A business operational resource belongs to one Organization by default. Multi-location organizations are supported as a design goal only if Product Owner confirms the resource/location model; shared or jointly managed resources remain unresolved.
3. Existing owner UID is the compatibility authority only for unlinked resources and remains historical creator/actor attribution after linking.
4. Missing Profile denies protected requests until idempotent bootstrap succeeds.
5. Grant suspension can be reinstated through authorized, audited action; grant revocation is terminal and restoration requires a new reviewed grant.
6. Transactional audit failure rolls back privilege changes; retention and technical integrity mechanisms remain decisions.
7. Two-person privileged approval coverage is limited to operations explicitly approved in P0; no implicit emergency operations exist.
8. Seven-day invitation expiry and rate limiting are proposals until formal P0 approval.

## 12. Readiness assessment

This baseline is suitable for architecture and policy review, not direct implementation without P1-0 approval closure. The target model, authorization precedence, proposed API shapes, integrity requirements, and migration gates are defined at a design level. Outstanding Product Owner, Security, and Operations decisions still block schema-enforcing implementation, particularly role/permission approval, organization/resource cardinality, privileged provisioning, Admin mapping/cutover, and audit operations.

P0-10 remains conditional design approval only. No MFA or step-up implementation/enforcement is authorized. No break-glass or emergency access is included. Existing `ownerUid` behavior and `ADMIN_FIREBASE_UIDS` authorization remain in place until a separately approved and verified migration/cutover.
