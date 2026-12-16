# JAYTRIX Connect — P0 Product and Policy Decisions

**Document status:** P0-01 through P0-09 and P0-11 through P0-20 remain proposals pending explicit Product Owner approval. P0-10 has conditional Product Owner approval for its design direction, subject to the gates recorded below; this does not approve other policies or imply implementation.
**Prepared:** 2026-12-16
**Scope approval:** P0 analysis and architecture preparation are authorized. Source code, Prisma schema, migrations, database writes, commits, pushes and deployments are outside this approval.
**Decision owner:** JAYTRIX Connect Product Owner. Security and Operations review status is tracked separately in the decision register.

## 1. Purpose and decision status

This document converts the current SADD, implementation roadmap, gap analysis and ADRs into concrete policy proposals for P0. It is intended to make the product and security decisions reviewable before P1 designs database tables and backend authorization.

The repository currently uses Firebase Authentication, a Profile keyed by Firebase UID, owner-scoped marketplace operations, a static Admin UID allowlist, merchant-driven food-order statuses, and an emulator-only payment sandbox. It does not currently implement database-backed multi-role grants, organizations, organization membership, riders, live payment processing, or Super Admin governance. These are baseline facts, not target behavior.

Status labels used here:

- **Current fact:** verified existing behavior; not a policy approval.
- **Proposed — approval required:** recommended future policy; do not implement until the Product Owner approves it.
- **Open decision:** a choice or operational value remains unresolved. The phase dependency determines whether it blocks P1 or a later implementation phase.
- **Architecture constraint:** a design rule already present in the SADD or ADRs and carried forward as a proposal for implementation.

Approval of the P0 work authorizes preparation of this document only. The Product Owner must explicitly approve or amend each decision group before it becomes an implementation requirement.

## 2. Principles and non-negotiable design constraints

1. One person has one Firebase identity and one application Profile. Business roles add capabilities to that identity; they do not create separate logins.
2. Authorization is server-side and evaluated from current database state. A client-selected role, workspace, organization ID, Firebase custom claim, or hidden UI control does not grant access.
3. `RolePermission` is the role-to-permission catalogue; `UserRole` is the role grant; `OrganizationMember` is organization eligibility and membership lifecycle only. Membership relationship labels do not independently grant permissions.
4. Effective access is the intersection of an active account, active role grant, required permission, active organization membership where applicable, resource scope/ownership/participation, market eligibility, and a valid domain state transition.
5. Order, payment, and delivery are separate state machines with separate actors, histories, and transaction boundaries.
6. Preserve creator and historical actor attribution during ownership and authorization migration. A new organization link does not rewrite who created, sold, fulfilled or communicated about a historical record.
7. Deny by default for privileged actions and scope mismatches. Revoke or suspend access based on current server state without waiting for a Firebase token refresh.
8. Collect only the personal and location data needed for a defined purpose, and set retention periods before collection begins.

## 3. Proposed role catalogue and eligibility

### P0-01 — One Member identity with separately granted capabilities

| Field | Proposal |
|---|---|
| **Proposed policy** | Every successfully bootstrapped account receives the baseline `MEMBER` account-scoped grant. `MEMBER` covers discovery, the user's own asset listings, purchases and orders, service requests, messaging, profile management, and safety functions. Business roles are additive; business-role administration cannot replace, suspend, revoke, or remove the Member grant. Any exceptional account-wide restriction must use the account lifecycle, not silently delete the baseline grant. Bootstrap remains idempotent. A user can hold several active roles at once. |
| **Business justification** | Preserves the single-account product and lets a person use the marketplace while operating a business or delivering orders. |
| **Security implications** | Member access must not imply restaurant, provider, rider, moderator, or administrator permissions. The backend must reject role fields supplied by clients. |
| **Data model implications** | P1 should create a stable role catalogue and an account-scoped Member grant, with uniqueness preventing duplicate active grants for the same user, role and scope. Profile remains the identity principal. |
| **Acceptance criteria** | A newly bootstrapped account receives the baseline Member grant and can access only Member capabilities until other grants are approved. A person with another approved role retains Member access. Business-role administration cannot suspend, revoke, or delete the Member grant. Any exceptional account-wide restriction follows the account lifecycle. Repeated bootstrap is idempotent. |
| **Open questions** | Should the Member baseline be stored as a normal grant or represented as an invariant in the authorization model? Either design must preserve the baseline and prevent business-role administration from changing it. |

### P0-02 — Business and platform role catalogue

| Role | Scope and proposed permissions | Eligibility and assignment policy |
|---|---|---|
| `MEMBER` | Account. Discover; manage own asset listings; buy/order/request; use authorized messaging, profile, privacy and safety features. | Automatic on account bootstrap; not self-removable. |
| `VENDOR_RESTAURANT` | Organization only. Manage the assigned restaurant profile and catalog, and process that organization's orders, subject to granted permissions and valid order states. | Application or invitation followed by review; active organization membership is required. Role review and organization verification are covered by P0-04 and P0-05. |
| `SERVICE_PROVIDER` | Account-scoped for an independent provider or organization-scoped for a provider operating within a business. Manage the assigned provider profile, options, and availability, and only assigned incoming requests and visits. | Application and evidence review. Both scopes are permitted by this proposal; market eligibility is reviewed before activation. |
| `DELIVERY_RIDER` | Account-scoped for an independent rider or organization-scoped for a fleet member. Manage personal availability and act only on eligible assigned offers. | Separate rider application, identity and age eligibility, and consent; verification and market eligibility are required before activation. This role is never inherited from restaurant membership. |
| `ORG_OWNER` | Organization. Manage the organization profile and memberships, and initiate ownership transfers. This role does not authorize business operations unless a separate Vendor or Provider grant does so. | Granted only through approved organization creation or ownership transfer. The `OWNER` relationship label alone grants no permissions. |
| `ORG_ADMIN` | Organization. Manage permitted staff and invitations, and manage organization settings. This role grants no implicit catalog, order, finance, or provider permissions. | Explicitly granted by authorized organization governance under the approved permission policy. |
| `ADMIN` | Platform. Holds only explicitly granted operational permissions, such as application review, scoped moderation, market operations, or support actions. No blanket data access. | Controlled internal provisioning; not public or user-requestable. MFA and auditing are required. |
| `SUPER_ADMIN` | Platform. Restricted to governance actions such as role-catalog and policy administration, and privileged account grants. No implicit impersonation or unrestricted business-data access. | Out-of-band bootstrap with two-person control. An Admin cannot grant this role. MFA and fresh step-up authentication are required. |

| Field | Proposal |
|---|---|
| **Business justification** | Separates personal, business, delivery, and platform duties while allowing one account to serve several purposes. It also separates organization administration from selling or fulfillment. |
| **Security implications** | Role names are bundles, not authorization checks by themselves. Every endpoint requires a named permission and scope check. Moderation is a permission bundle assigned to authorized platform operators, not a separate role for now. `ORG_OWNER` and `ORG_ADMIN` cannot bypass business-role eligibility. No client-controlled role switch grants access. |
| **Data model implications** | P1 needs role and permission definitions, scope rules, role-permission mappings, typed user-role grants, application and review records, and audit history. Role and permission identifiers should be stable codes, not UI labels. |
| **Acceptance criteria** | The approved role catalog has no role with implicit global access. Each permission maps to specific operations and resource scopes. Membership labels and UI workspaces cannot independently authorize an API request. |
| **Open questions** | Confirm that `ORG_OWNER` is not automatically a business operator; the proposal requires a separate business role. Define the permission bundle assigned to moderation reviewers. |

### P0-03 — Role scopes and applications

| Field | Proposal |
|---|---|
| **Proposed policy** | Use typed grant scopes: `ACCOUNT`, `ORGANIZATION`, and `PLATFORM`. Member grants are account-scoped; every `VENDOR_RESTAURANT` grant is organization-scoped; `SERVICE_PROVIDER` and `DELIVERY_RIDER` may be account- or organization-scoped; platform roles are platform-scoped. A null organization ID is never interpreted as platform scope. Only self-requestable business roles may use role applications. Admin and Super Admin are never self-requestable. |
| **Business justification** | Makes the meaning of a grant explicit and prevents account-level approval from accidentally granting access to every organization. |
| **Security implications** | An organization-scoped role is effective only when the user has active membership in that same organization and the resource belongs to it. Every request reloads or validates the current grant and membership state. |
| **Data model implications** | P1 must encode scope type and its valid target explicitly, enforce that organization scope has exactly one organization, and prohibit organization IDs for account/platform grants. Applications identify applicant, role, requested scope, review state, evidence references and reviewer. |
| **Acceptance criteria** | Tests prove a grant for Organization A cannot access Organization B, account grants cannot become platform grants, missing membership denies organization access, and an unavailable client workspace does not alter authorization. |
| **Open questions** | Should a person hold simultaneous account- and organization-scoped provider/rider grants? This proposal allows it. Is vendor onboarding one application per organization or per restaurant location? Decide before P1 cardinality design. |

### P0-04 — Eligibility, verification and role lifecycle

| Field | Proposal |
|---|---|
| **Proposed policy** | Role applications have `PENDING`, `UNDER_REVIEW`, `APPROVED`, `REJECTED`, and optionally `WITHDRAWN`. Grants have `ACTIVE`, `SUSPENDED`, `REVOKED`. Applications and grants are distinct records and state machines. Applicants provide only evidence needed for that role and market. Review decisions preserve decision, actor, reason and timestamp. Reviewers cannot approve their own application. Approval creates the grant and audit event atomically. Rejection creates no grant. `SUSPENDED` is a temporary restriction that may be lifted only by an authorized, audited reactivation decision. `REVOKED` is terminal historical state; restore access only through a new reviewed grant, never by reactivating or overwriting the revoked grant. |
| **Business justification** | Separates proof of eligibility from whether access remains active, supports reapplication and audits, and avoids treating an old approval as permanent authorization. |
| **Security implications** | Evidence must be private and access-limited. Avoid storing raw ID documents in general listing media. Reviewer access is least-privilege and audited. Self-approval and approval through a second account controlled by the applicant require operational controls. |
| **Data model implications** | P1 requires application status and grant status separately, reviewer and actor attribution, immutable decision/grant events, idempotent submissions, and constraints for unresolved duplicate applications. Evidence should use protected references and retention metadata, not public URLs. |
| **Acceptance criteria** | No access before approval and grant commit; no self-approval; suspension denies access immediately and only an authorized audited decision may lift it; revocation remains historical and access returns only through a new reviewed grant. Preserve decisions, actors, reasons and timestamps. Evidence is not publicly accessible; duplicate submission cannot create concurrent unresolved applications for the same user/role/scope. |
| **Open questions** | Which roles need human review versus automated checks? Which evidence is required by role and market? What rejection cooldown and appeal path should apply? Who is the reviewer for launch, and who handles reviewer conflicts? These are product and operations approvals, not P1 schema defaults. |

## 4. Organization registration, verification and membership

### P0-05 — Organization creation and activation

| Field | Proposal |
|---|---|
| **Proposed policy** | A signed-in Member may submit an organization registration, but it begins in `PENDING_VERIFICATION` and grants no operating privileges. An organization becomes `ACTIVE` only after the required identity and business evidence and market-specific checks have been reviewed. Model organization type (restaurant, service business, or delivery fleet if supported), market, public display data, verification state, and lifecycle separately. Do not create one organization automatically per profile without approved ownership and cardinality rules. |
| **Business justification** | Supports legitimate businesses and staff access without turning profile creation into permission to operate as a verified business. |
| **Security implications** | Prevents unverified organizations from publishing or performing restricted operations. Evidence access must be restricted, and public organization data must exclude private verification data. Limit duplicate or fraudulent submissions and restrict reviewer access. |
| **Data model implications** | P1 should model organization lifecycle and verification decisions independently from membership and user-role grants. Preserve creator UID and verification actor and timestamp. An active organization needs at least one active owner membership, subject to an explicit exception process. |
| **Acceptance criteria** | Pending, rejected, or suspended organizations cannot perform active business operations. Verification approval is audited and idempotent. Each active business operation is scoped to an active organization and an authorized member. |
| **Open questions** | Are sole proprietors allowed without formal registration documents? Which evidence and checks vary by market? Can one organization operate multiple restaurants/provider categories/locations? Who verifies, and what are review SLAs and appeals? |

### P0-06 — Organization ownership and business data

| Field | Proposal |
|---|---|
| **Proposed policy** | The organization owns the business account and its future restaurant and provider resources. People retain personal profiles and are recorded as actors. `ownerUid` remains creator/legacy attribution during migration, but after a resource is linked to an organization, it is not an authorization fallback. Each organization must have one accountable active owner; any additional owners must have explicit, audited grants. |
| **Business justification** | Lets businesses retain assets and records when staff or ownership changes, while preserving the identity of the person who performed each action. |
| **Security implications** | Never authorize from a stale creator UID after an organization link is set. Require current membership, the required permission, and a matching resource organization on every request. Do not rewrite historical order, message, service-request, or listing actors during transfer. |
| **Data model implications** | P1 should plan nullable organization links for legacy resources, legacy owner/creator attribution, ownership history events and a backfill. Preserve order snapshots and add organization/actor snapshots where required for historical interpretation. |
| **Acceptance criteria** | A linked resource is inaccessible to its former owner after transfer unless they retain an active authorized grant. Historical records still identify original actors. A resource cannot be linked to the wrong organization without an audited authorized action. |
| **Open questions** | Can a person own several organizations? Can multiple legal entities share a public brand? Can a resource be jointly managed by more than one organization? The proposal is one owning organization per operational resource, with multiple locations represented as resources under that organization. |

### P0-07 — Organization membership and invitations

| Field | Proposal |
|---|---|
| **Proposed policy** | Membership states are `INVITED`, `ACTIVE`, `SUSPENDED`, and `REMOVED`; relationship labels such as `OWNER`, `ADMIN`, and `STAFF` are descriptive only. An invitation is single-use, stored as a hash, bound to one organization and one verified account identifier, accepted only by that same authenticated account, expires after a proposed seven days, and is rate-limited at creation, resend, and acceptance. The exact identifier (verified email, verified phone, or another supported mechanism) remains unresolved. Before acceptance, recheck that the identifier is still verified and bound to the accepting account. If the identifier changes, verification is revoked, or the bound account is no longer eligible to accept, invalidate the invitation and require a new one. Reject expired, revoked, replayed, or consumed invitations, and prevent a different account from accepting them. Active membership gates organization-scoped grants but grants no permission by itself. Suspension immediately denies scoped access while retaining grant history; removal revokes scoped grants transactionally. Reinstatement requires an authorized, audited action. |
| **Business justification** | Allows staff to use personal accounts and makes membership lifecycle distinct from role lifecycle. |
| **Security implications** | Prevents invitation forwarding/replay and avoids permission duplication on membership rows. Membership suspension must not be bypassed through an old token or stale workspace. Invite and membership changes need rate limits and audit. |
| **Data model implications** | P1 needs organization-member lifecycle timestamps/actors, invitation digest/expiry/acceptance/revocation, explicit grants, and transactionally consistent suspension/removal behavior. Enforce unique active membership per user and organization. |
| **Acceptance criteria** | Unaccepted, expired, revoked, replayed, consumed, identifier-changed, or verification-revoked invitations cannot be used. Only the originally bound, verified account can accept. A `STAFF` membership without the required role grant cannot perform business operations. Removing a member revokes all scoped grants and records who performed the action and why. |
| **Open questions** | Product/Security/Operations must choose the supported verified account identifier and define rate limits. Should inviting an `ORG_ADMIN` require second approval? What happens if the only owner account is suspended? Do not assume an identity-provider capability before validation. |

### P0-08 — Organization suspension, closure and ownership transfer

| Field | Proposal |
|---|---|
| **Proposed policy** | Organization lifecycle should distinguish `PENDING_VERIFICATION`, `ACTIVE`, `SUSPENDED`, `REJECTED`, and `CLOSED`. Suspension immediately denies all organization-scoped operations but preserves data and grants for investigation. Closure is an audited archival process, not a hard deletion. Ownership transfer requires initiation by the currently authorized owner, authenticated acceptance by the destination owner, any required verification, an atomic transfer of owner authority, and append-only history. Never leave an active organization without an accountable active owner; define a controlled administrative recovery path. |
| **Business justification** | Prevents an ownership change from orphaning orders, customer conversations, and business records. |
| **Security implications** | Suspended organizations cannot regain access by switching users or routes. Transfer is a high-risk operation requiring fresh authentication, notifications to the parties, an audit record, and—if required—a cooling-off or dispute process. Admin support cannot silently impersonate either owner. |
| **Data model implications** | P1 needs organization state, transfer request/acceptance and event history, actor/reason/timestamp, controlled recovery actions, and transactional grant/membership updates. Preserve references to historical actors and the original organization. |
| **Acceptance criteria** | Requests to suspended or closed organizations are denied. A transfer cannot complete without the destination owner's acceptance and required checks. Concurrent transfers are serialized. The former owner loses authorization when the transfer commits, while historical records remain auditable. A failed transfer leaves the original ownership intact. |
| **Open questions** | Is there one owner or more than one? How long is any transfer cooling-off period? What dispute process applies? Can an Admin freeze or recover ownership, and what dual control is required? Define data-retention and export behavior on closure. |

## 5. Privileged account provisioning and controls

### P0-09 — Admin and Super Admin provisioning

| Field | Proposal |
|---|---|
| **Proposed policy** | No public Admin or Super Admin application or self-registration. Bootstrap the initial Super Admin through a documented, out-of-band, two-person ceremony with two distinct, individually authenticated and authorized custodians. For every two-person approval, the approvers must be distinct authenticated people. The subject of a privileged grant cannot approve it; the initiating actor cannot count as the second approver; and the second approver must independently hold the authority required for that action. Record both approvals with the actor, timestamp, reason, and decision. The privileged action remains ineffective until all required approvals are complete. After bootstrap, apply these controls to privileged grants and revocations, and to RBAC policy changes. An Admin cannot grant, modify, or approve their own Super Admin privilege. Subsequent Admin grants require an authorized Super Admin, a documented reason, a bounded permission set, an expiry or review date, and an audit record. Keep any break-glass path controlled, short-lived, alerted, independently reviewed, and fully audited. |
| **Business justification** | Prevents public onboarding and routine Admin accounts from escalating platform-wide privileges, reducing the risk from a compromised operator. |
| **Security implications** | Enforces separation of duties and traceability. A break-glass path must not become a permanent bypass. Do not use shared operator identities. Provisioning actions require stronger authentication and alerting. |
| **Data model implications** | P1 needs typed platform grants, records for both approvers, reasons, expiry/review timestamps, grant/revocation events, and protected break-glass events. An environment allowlist may be used only for a bounded bootstrap or transition, not as a parallel ongoing authority source. |
| **Acceptance criteria** | The bootstrap ceremony requires two distinct, authenticated, and authorized custodians. No grant is effective before all required approvals are complete. The subject and initiator cannot supply the second approval. Both approvals include the actor, timestamp, reason, and decision, and each approver independently has the required authority. Public role applications cannot create platform grants. Expired grants deny access. Bootstrap, emergency access, approval, and revocation are auditable. |
| **Open questions** | Name the initial two approvers and recovery custodians. Define the maximum Admin grant duration and which operational actions, beyond privileged access and RBAC changes, require two approvals. Specify the independent identity-verification procedure for the ceremony. |

### P0-10 — MFA, step-up and privileged sessions

| Field | Proposal |
|---|---|
| **Conditional Product Owner-approved direction** | Conditionally use Firebase Authentication with Identity Platform as the identity provider, subject to Identity Platform configuration and successful end-to-end MFA validation. NestJS must verify Firebase MFA claims using Firebase Admin SDK and require a verified `firebase.sign_in_second_factor` for privileged authentication. Require step-up authentication for sensitive operations; a 10-minute freshness window is proposed and must not be enforced until actual `auth_time` behavior is validated. Account state, roles, scopes, and organization membership remain database-backed authorization inputs. Designated privileged routes must check Firebase token revocation; the exact route scope remains unresolved. Database authorization must immediately deny application access when an account is suspended. Firebase refresh-token revocation is additional session control. `ADMIN_FIREBASE_UIDS` must not remain the target authorization authority. Windows privileged operations remain unavailable until a supported MFA flow is validated. SMS alone is insufficient for Super Admin MFA; this does not finalize the acceptable factor catalogue. |
| **Business justification** | Limits the impact of stolen passwords or long-lived sessions on platform-level actions. |
| **Security implications** | Do not treat Firebase `moderator` claims, enrollment status, client flags, or session age alone as proof that the current session used MFA. Fail closed for privileged actions when required assurance cannot be established. Security review remains pending. |
| **Data model implications** | P1/API design needs an authenticated assurance signal from the identity layer, an operation-specific freshness policy, and audit fields recording the assurance method and time. Do not persist MFA secrets in application tables if the identity provider manages them. |
| **Acceptance criteria** | Before privileged MFA enforcement, Identity Platform is configured and end-to-end tests verify the second-factor claim, step-up flow, and actual `auth_time` behavior. A verified `firebase.sign_in_second_factor` claim is necessary but not sufficient: privileged authorization also validates the applicable freshness and session context and current database-backed account state, grant, scope, and organization membership. Designated routes check Firebase token revocation; database authorization denies suspended accounts and revoked roles immediately. Client-supplied assurance is never accepted. Windows privileged operations remain disabled until their MFA flow is validated. |
| **Open questions** | Which MFA factors are acceptable? Is a separate action-bound step-up challenge required? Which privileged routes require token-revocation checks? Does the selected flow support the proposed 10-minute freshness window through actual `auth_time` behavior? Which desktop platforms can support privileged MFA? Who owns account recovery? These decisions remain open pending Security/technical validation. |

### P0-11 — Privileged permissions and audit scope

| Field | Proposal |
|---|---|
| **Proposed policy** | Assign narrow permissions such as `role_application.review`, `moderation.report.decide`, `market.manage`, `organization.verify`, `audit.read_sensitive`, and `rbac.policy_manage`. Do not create a universal Admin bypass. Audit each grant, review, suspension, transfer, market/financial change, sensitive read/export, break-glass use and failed privileged attempt with actor, target, action, scope, timestamp, reason, correlation ID, and outcome. Protect audit integrity and access; never log credentials, raw tokens, payment secrets or unnecessary personal data. |
| **Business justification** | Supports operational task separation, investigation and accountability without giving all operators unrestricted access. |
| **Security implications** | Audit data is sensitive and itself requires scoped access. Changes to audit records must be detectable; access to sensitive records should be logged. Avoid logging document contents or location trails as audit metadata. |
| **Data model implications** | P1 needs append-only security/administrative audit events with typed target/scope and actor context, plus retention and access policy. Existing `AdminAction` can be treated as legacy input, not the full future audit model. |
| **Acceptance criteria** | Every listed privileged action produces a committed audit record with the business change; failed actions are logged without leaking secrets; audit readers have explicit permission; sensitive audit reads are themselves audited. |
| **Open questions** | Which roles can inspect each audit category? What are the retention period and export process? Which event classes must use immutable or write-once/read-many (WORM) storage? Who reviews break-glass and failed-privilege alerts? |

## 6. Rider dispatch, consent and location privacy

### P0-12 — Rider role eligibility and consent

| Field | Proposal |
|---|---|
| **Proposed policy** | Rider onboarding is separate from vendor, restaurant, and provider onboarding. Require an authenticated account, market eligibility, age and identity checks as approved per market, a rider agreement, vehicle or delivery-mode details where relevant, an emergency contact only if justified, and explicit consent for location collection. Store only eligibility outcomes and verification references needed for operations; avoid broad retention of raw documents. Consent is revocable. Disabling location or withdrawing consent pauses new offers and prevents further collection, without erasing completed assignment records that must be retained for approved legal or operational reasons. |
| **Business justification** | Establishes accountable delivery workers and lets users understand what location data is collected and when. |
| **Security implications** | Do not infer rider status from restaurant staff membership. Sensitive documents and emergency details require restricted access, encryption, retention controls, and breach procedures. Do not track riders silently in the background. |
| **Data model implications** | P1 should represent rider eligibility/status, verification metadata, consent version/time/revocation and optional delivery-organization affiliation separately from role grants. Do not store unnecessary document payloads in ordinary business tables. |
| **Acceptance criteria** | Unapproved or consent-withdrawn riders cannot receive or accept new assignments. Consent is versioned and auditable. No location event is recorded outside an explicitly authorized collection window. |
| **Open questions** | Minimum age, accepted delivery modes, required documents, insurance or licensing checks, and support requirements vary by market and require product and legal review. Is a third-party verification provider planned? |

### P0-13 — Delivery offer and assignment lifecycle

| Field | Proposal |
|---|---|
| **Proposed policy** | Separate three concepts: (1) a `DeliveryOfferAttempt` records an offer to one rider and its outcome (`OFFERED`, `ACCEPTED`, `REJECTED`, `EXPIRED`, or `CANCELLED`); (2) a `DeliveryAssignment` represents accepted delivery work and has its own lifecycle (`ASSIGNED`, `PICKED_UP`, `DELIVERED`, `CANCELLED`, or `FAILED`); and (3) append-only `DeliveryAssignmentEvent` records each assignment action, actor, timestamp, and reason. Reassignment closes the current assignment before another rider can become active. Preserve the invariant that an order has no more than one active assignment at a time. Serialize offer acceptance, assignment activation or release, and reassignment per order in a transaction. A merchant cannot mark rider completion, and a rider cannot change payment state. |
| **Business justification** | Supports rejected and expired offers, reassignment and dispute investigation without overwriting history. |
| **Security implications** | Only eligible riders receive offers, and each rider can act only on their own current assignment. Scope seller and customer access separately. Prevent two riders from accepting concurrently. Do not expose other riders' identities or precise locations. |
| **Data model implications** | Proposed P3 design needs distinct offer-attempt records, accepted-assignment lifecycle records, and append-only assignment events containing actor UID, action timestamps, and reason codes. Enforce at most one active assignment per order with a database constraint and transactional locking. Make offer and acceptance callbacks idempotent. This distinction proposes a clarification or amendment to ADR-010, which currently describes one `DeliveryAssignment` row per offer attempt. ADR-010 remains unchanged unless this amendment is approved. |
| **Acceptance criteria** | Concurrency tests prove no more than one active assignment per order; every offer attempt and assignment transition remains historically queryable by authorized parties; invalid transitions and duplicate callbacks are rejected or idempotently handled; order and payment state are unchanged by rider-only events. |
| **Open questions** | Offer timeout, retry count, dispatch mode (manual or automatic), rider capacity, cancellation responsibility, pickup proof, delivery proof (PIN, photo, or signature), failed-delivery handling, and dispute rules require approval before delivery schema or API implementation. |

### P0-14 — Location collection, visibility and retention

| Field | Proposal |
|---|---|
| **Proposed policy** | Do not continuously track a rider without an active assignment. Availability and dispatch must use declared service areas or another approved coarse signal, not continuous precise GPS. Precise location collection requires rider consent, a purpose-bound active assignment, a defined pickup-to-completion window, and a tracking indicator visible to the rider. Stop collection promptly when the assignment ends or tracking is no longer needed. A customer sees only the location or ETA needed for their active order; a restaurant sees fulfillment status and only the location detail needed for handoff. Neither customers nor restaurants can retrieve a rider's historical route. The 30-day raw GPS retention period remains a provisional proposal, pending explicit approval and market review. Keep assignment-event and proof records separate under a future approved retention schedule. |
| **Business justification** | Provides delivery coordination and active-order visibility while limiting surveillance and exposure of home/work patterns. |
| **Security implications** | Precise location is highly sensitive. Restrict access by active assignment and purpose, rate-limit polling, protect data in transit and at rest, audit administrative access, prevent public caching, and delete raw points at expiry. Do not use location for unrelated advertising or worker scoring without separate approval. |
| **Data model implications** | P1 needs consent and collection window references, assignment-bound location records or provider references, expiry/deletion metadata, minimal precision/frequency, access scope and retention jobs. Keep immutable delivery outcome history separate from raw GPS points. |
| **Acceptance criteria** | Do not collect continuous or precise location without an active assignment and valid consent. Make the collection purpose and tracking indicator visible to the rider. Stop collecting after the approved window. Only the assigned rider and authorized parties to the active order can access permitted data. Delete or irreversibly de-identify raw points at the approved expiry. Audit sensitive access. |
| **Open questions** | Approve 30-day raw-location retention or choose another value; location sampling frequency/precision; whether customer sees a live map or milestone/ETA only; treatment of disputed deliveries; jurisdiction-specific privacy, worker and data-retention review. |

## 7. Payments, settlement and refunds

### P0-15 — Payment status, amount authority and separation of state

| Field | Proposal |
|---|---|
| **Proposed policy** | Keep payment state separate from food-order and delivery states. The amount and currency in the server-generated, immutable order quote are authoritative; the client supplies neither the final payable amount nor proof of payment. Model payment attempts and provider events explicitly. A suggested payment lifecycle is `CREATED`, `REQUIRES_ACTION`, `PENDING`, `AUTHORIZED`, `CAPTURED`, `FAILED`, `CANCELLED`, `EXPIRED`, `REFUND_PENDING`, `PARTIALLY_REFUNDED`, `REFUNDED`, and `REVERSED`. Adopt provider-neutral states only after mapping the selected provider's semantics. Sandbox confirmation never means that live funds were received. |
| **Business justification** | Prevents payment callbacks from corrupting order fulfillment and supports retries, delayed callbacks, partial refunds and reconciliation. |
| **Security implications** | Validate amount, currency, and order binding on the server. Verify webhook signatures against raw request bytes. Enforce replay protection and idempotency. Never trust redirect parameters or client success screens. Restrict access to payment credentials. |
| **Data model implications** | P1 should plan for payment attempts, provider-event/idempotency records, capture and refund references, and immutable audit records. Exact entities depend on the provider and financial model. Preserve amount and currency snapshots, and record the actor or source for each state transition. |
| **Acceptance criteria** | The client cannot mark an order as paid. Duplicate, forged, mismatched, stale, and out-of-order callbacks cannot double-capture funds or incorrectly fulfill an order. Order, payment, and delivery transitions remain independent. Sandbox routes remain unavailable in production. |
| **Open questions** | Which markets, currencies, and payment methods launch first? Should payment be authorized and captured later, or captured immediately? Is cash on delivery supported? When does confirmed payment permit merchant preparation? Which provider supports the required methods and webhook semantics? |

### P0-16 — Provider integration and operational integrity

| Field | Proposal |
|---|---|
| **Proposed policy** | Integrate payment providers behind a provider-neutral adapter while preserving provider-specific event IDs, a reference or hash of each verified raw payload, idempotency keys, and reconciliation metadata. Webhooks are authoritative for asynchronous outcomes after signature, account, and order validation. Add scheduled reconciliation against provider reports, and define behavior for provider outages and delayed callbacks. Do not store raw card data unless a separately approved design requires it; prefer provider-hosted or tokenized collection. |
| **Business justification** | Allows provider replacement and reliable recovery from network failures without making the app the source of truth for external money movement. |
| **Security implications** | Secrets are managed outside source/config files, rotated, and scoped. Webhook endpoints are public but signature-verified and rate-limited. Operational retries must not repeat charges. |
| **Data model implications** | P1 should plan for provider and transaction identifiers that are unique within provider/account scope, webhook idempotency, and reconciliation discrepancy and retry states. Exact provider-specific fields require an approved provider selection. |
| **Acceptance criteria** | Provider timeout/retry cannot double-charge; invalid signatures are rejected; valid duplicate callbacks are idempotent; callback ordering cannot move payment to an invalid earlier state; reconciliation detects missing or mismatched transactions. |
| **Open questions** | The provider, acquiring account, currencies, payment methods, tokenization, webhook retry behavior, settlement reports, support owner, sandbox/test environment, and regional availability remain unresolved. |

### P0-17 — Merchant of record, settlement and fees

| Field | Proposal |
|---|---|
| **Proposed policy** | Do not implement marketplace split payments, wallet balances, or provider payouts until JAYTRIX decides the commercial and legal model. Decide whether JAYTRIX, each restaurant or provider, or another entity is the merchant of record; who receives funds; how commissions, fees, and taxes work; when funds are considered settled; and how chargebacks and negative balances are handled. Until then, do not treat payment capture as merchant settlement or revenue recognition. This document selects no settlement model. |
| **Business justification** | Settlement and liability determine provider selection, accounting, refund responsibility, data modeling, and regulatory obligations. |
| **Security implications** | Do not create a balance or payout ledger without reconciliation, access controls, and financial controls. Settlement permissions require dual control for sensitive changes and immutable records. |
| **Data model implications** | P1 should not finalize payout or ledger schemas until merchant-of-record and funds-flow decisions are approved. A later design may require settlement batches, fee/tax snapshots, provider-account mappings, ledger entries, and reconciliation events. |
| **Acceptance criteria** | Before real payments launch, Product and Finance approve a funds-flow diagram and responsibility matrix. Tests reconcile order, payment, refund, and settlement totals exactly. No UI describes unsettled funds as available. |
| **Open questions** | Who is the merchant of record for each marketplace? Is JAYTRIX collecting funds for sellers or facilitating provider-direct payments? What are the fee and tax models, settlement cadence, and reserves? Which party bears chargebacks, fraud losses, and payout failures? |

### P0-18 — Refunds, cancellations and disputes

| Field | Proposal |
|---|---|
| **Proposed policy** | A refund is a separate payment workflow with full or partial amounts, reason, requester, approver, provider reference, status, and audit history. Never delete or overwrite the original capture. Define eligibility by order lifecycle and cancellation actor. Require explicit permissions and the approved step-up policy for manual refunds. This document selects no monetary approval threshold. Define deterministic triggers and safe idempotency for automatic refunds. Disputes and chargebacks are separate provider events and do not silently rewrite order history. |
| **Business justification** | Supports service failures and cancellations while retaining accurate financial and operational history. |
| **Security implications** | Prevents sellers or support staff from issuing arbitrary refunds; protects against duplicate refund, refund exceeding captured value, and concealing a dispute. |
| **Data model implications** | Later payment design should include refund attempts and events linked to the payment and order, amount and currency caps, reason codes, actor and approver, idempotency, and reconciliation status. A refund does not erase payment audit history. |
| **Acceptance criteria** | Total successful refunds cannot exceed captured amount; concurrent requests cannot over-refund; unauthorized actor cannot refund; repeated provider callback is idempotent; order, delivery and payment histories remain distinct and complete. |
| **Open questions** | What are the refund eligibility window, partial-refund policy, merchant-versus-platform decision rights, approval threshold, cancellation fees, cash-order treatment, chargeback response owner, and customer-notification requirements? |

## 8. Cross-cutting policy, acceptance and unresolved choices

### P0-19 — Market-specific policy configuration

| Field | Proposal |
|---|---|
| **Proposed policy** | Keep global role and permission semantics stable, but represent market-specific eligibility, verification evidence, payment methods and currency, location and legal notices, and retention as explicit configuration or versioned policies. Do not infer market rules from client locale or silently switch an existing order's currency. Deny a capability by default in any market until its configuration and operational support are approved. |
| **Business justification** | The product is global in reach, while eligibility, currencies, providers and data obligations can differ by market. |
| **Security implications** | Prevent users from evading eligibility through locale changes and avoid accidental data collection or processing when policy is unset. Policy changes require an audit record and versioning. |
| **Data model implications** | P1 may need market-policy version references on applications, organizations, payment records, and consent records. Exact configuration entities depend on the decisions above; do not hard-code unsupported market assumptions. |
| **Acceptance criteria** | Every enabled market has approved role, payment, and privacy settings. Unknown markets, currencies, or capabilities fail closed. Historical decisions retain the policy version used. |
| **Open questions** | Which markets launch first? What are their time zones, evidence requirements, currency precision, supported payment methods, privacy notices, and retention schedules? Who owns local review? |

### P0-20 — Account-wide and organization-wide suspension precedence

| Field | Proposal |
|---|---|
| **Proposed policy** | Preserve this denial precedence: suspended or closed account; inactive or revoked role grant; suspended or removed organization membership; suspended, rejected, or closed organization; missing permission; scope or resource mismatch; invalid domain transition. Account suspension blocks all workspaces. Organization suspension blocks only that organization, leaving the person's Member and other organization workspaces available unless account-level policy says otherwise. Membership suspension denies grants in that organization only. Emergency account-wide suspension triggers, automated detection criteria, and the authority to invoke emergency suspension remain unresolved. Do not add automatic triggers or new suspension powers without explicit Product Owner and Security approval. Any emergency restriction must use the existing account lifecycle, not deletion of the Member grant. |
| **Business justification** | Predictable containment with limited blast radius and no hidden owner bypass. |
| **Security implications** | Current membership and grant status must be checked at request time or through a cache with reliable invalidation. UI workspace state is not authoritative. Suspension actions themselves are permissioned, reasoned and audited. |
| **Data model implications** | P1 must keep account, organization, membership, application, and grant statuses separate. Record the actor, reason, timestamp, and any appeal or reactivation history. Avoid a single overloaded `active` flag. |
| **Acceptance criteria** | Tests cover every denial layer and its precedence, immediate suspension, unaffected unrelated organizations, and denial of access through stale tokens, URLs, or cached workspaces. |
| **Open questions** | What emergency account-wide events, if any, justify suspension? What evidence or detection criteria apply, and who may invoke it? What review, appeal, and reactivation timelines apply? These require explicit Product Owner and Security approval. Who may suspend an organization or membership? |

## 9. Formal decision register

Unless explicitly stated otherwise, amendments in this register remain **Proposed — pending explicit Product Owner approval**. P0-10 has conditional Product Owner approval for its design direction only; its Security review and technical implementation gates remain open. Security/Operations status is not implied by this document. “P1” means required to design the identity/RBAC foundation safely. “Later phase” decisions do not block P1 unless they change one of its approved identity or scope assumptions.

| Decision ID | Proposed policy | Product Owner status | Security/Operations review status | Outstanding question | Implementation dependency |
|---|---|---|---|---|---|
| P0-01 | Every successfully bootstrapped account receives baseline Member; business-role administration cannot suspend, revoke, or remove it; account-wide restrictions use the account lifecycle; bootstrap is idempotent. | Proposed — approval pending | Pending review | Persist the baseline grant or encode it as an invariant? | P1 identity/RBAC |
| P0-02 | Adopt the listed eight roles; moderation is a permission bundle, not a separate role for now. | Proposed — approval pending | Pending review | Confirm organization-owner business permissions remain separate; define moderation bundle. | P1 role/permission catalogue |
| P0-03 | Restaurant vendor grants are organization-scoped; provider and rider grants may be account- or organization-scoped; use typed scopes. | Proposed — approval pending | Pending review | Is a vendor application per organization or per location? Can one person hold both provider and rider scopes at once? | P1 scope and grant model |
| P0-04 | Separate application and grant lifecycles; suspension is temporary and may be lifted by an audited decision; revocation is terminal and restoration requires a new reviewed grant; preserve decisions, actors, reasons, and timestamps. | Proposed — approval pending | Pending review | Which evidence, reviewers, appeal, and cooldown rules are required for P1 versus later onboarding? | P1 lifecycle; detailed evidence policy may follow in a later feature phase |
| P0-05 | Organizations start pending and require separate review before activation. | Proposed — approval pending | Pending review | Which organization types, sole-proprietor evidence, locations, and verification responsibilities are allowed? | P1 organization lifecycle; market-specific evidence details may follow |
| P0-06 | The organization owns linked business resources; preserve creator and actor history; no `ownerUid` authorization fallback after linking. | Proposed — approval pending | Pending review | Are multiple owners, shared brands, or jointly managed resources allowed? | P1 tenant/resource scope and legacy backfill |
| P0-07 | Invitations are single-use, hashed, bound to one verified account identifier, rate-limited, and expire after a proposed seven days; changes or revocation invalidate them; replay or acceptance by another account is denied. | Proposed — approval pending | Pending review | Which verified identifier and rate limits apply? Does inviting an organization admin require a second approval? | P1 membership/invitation contracts; validate identity-provider support |
| P0-08 | Separate organization lifecycle; suspend access immediately; transfer ownership through an accepted, atomic, audited process. | Proposed — approval pending | Pending review | Are there one or multiple owners? What transfer dispute, cooling-off, and recovery processes apply? | P1 membership and tenant lifecycle; detailed transfer workflow may be phased |
| P0-09 | Bootstrap the initial Super Admin out of band with two people; later two-person approvals require distinct, authorized, authenticated approvers, complete records, and no effect before approval completes. | Proposed — approval pending | Pending review | Who are the custodians? How is identity verified, and which actions require dual approval? Who operates break-glass access? | P1 privileged-grant controls |
| P0-10 | Conditionally use Firebase Authentication with Identity Platform; verify `firebase.sign_in_second_factor` server-side for privileged authentication; require step-up for sensitive operations; use database-backed authorization and suspension; check Firebase token revocation on designated privileged routes; treat refresh-token revocation as additional session control; retire the static UID allowlist as target authority; keep Windows privileged operations disabled until validated; SMS alone is insufficient for Super Admin. | Conditionally approved by Product Owner for these design directions; implementation gates pending | Security review pending; no Security approval recorded | Which factors are acceptable? Is a separate action-bound challenge required? Which routes require revocation checks? Does `auth_time` support the proposed 10-minute freshness window? Which privileged desktop platforms are supported? | P1 design may proceed with these constraints; configure Identity Platform and pass end-to-end MFA validation before privileged MFA enforcement |
| P0-11 | Use granular platform permissions and audited, least-privilege operations; no universal Admin bypass. | Proposed — approval pending | Pending review | What audit access, retention, and integrity controls are required? | P1 permission catalogue and audit design |
| P0-12 | Rider eligibility and consent are separate; rider authority is not inherited from vendor membership. | Proposed — approval pending | Pending review | What market eligibility, evidence, and rider-agreement requirements apply? | Later delivery phase (P3); not a P1 RBAC blocker |
| P0-13 | Distinguish offer attempts, accepted-assignment lifecycle, and append-only assignment events; preserve one active assignment per order. | Proposed — approval pending | Pending review | What dispatch, timeout, retry, proof, and failure rules apply? The ADR-010 amendment requires separate review and explicit approval. | Later delivery phase (P3); do not modify ADR-010 or implement the amendment before approval |
| P0-14 | Do not track precise location without an active assignment; collection is consented, purpose-bound, and visible; 30-day GPS retention remains provisional. | Proposed — approval pending | Pending review | What tracking window, precision, and visibility apply? What retention and dispute schedule is approved? | Later delivery/location phase (P3); not a P1 RBAC blocker |
| P0-15 | Keep payment state distinct from order and delivery; the server quote and verified provider outcome are authoritative. | Proposed — approval pending | Pending review | Which payment methods and capture timing apply? Is cash on delivery supported? What state mapping is required? | Later payment phase (P5); no provider or commercial choice made |
| P0-16 | Require a provider adapter, signed and idempotent callbacks, and reconciliation without selecting a provider. | Proposed — approval pending | Pending review | Which provider and accounts will be used? What webhook behavior and operating owner apply? | Later payment phase (P5) |
| P0-17 | Merchant of record, funds flow, fees, settlement, and payout model remain unresolved. | Proposed — approval pending | Pending review | Product and Finance must decide funds flow, liability, settlement, and chargeback ownership. | Later payment phase (P5); do not finalize financial schema before the decision |
| P0-18 | Record refunds and disputes separately, audit them, and cap total refunds at the captured value; no approval threshold is selected. | Proposed — approval pending | Pending review | What eligibility, approval thresholds, cancellation, and dispute rules apply? | Later payment phase (P5) |
| P0-19 | Version market-specific capabilities and policies; deny unknown capabilities by default. | Proposed — approval pending | Pending review | Which markets and policy values are needed for the initial P1 scope? | P1 only for identity/organization scope; payment/location settings in P3/P5 |
| P0-20 | Preserve suspension precedence; emergency account-wide triggers, automated criteria, and invoking authority remain unresolved. No new powers are granted. | Proposed — approval pending | Pending review | What emergency criteria, evidence, authorized actor, review, and appeal apply? Explicit Product Owner and Security approval is required. | P1 status/authorization model uses the existing account lifecycle; emergency policy approval may follow before activation |
| TV-01 | Technical validation found Firebase Admin can verify ID-token MFA claims when Identity Platform MFA is configured; the repository does not implement MFA, step-up, or revocation checks. The conditional target direction is recorded under P0-10. | Conditional technical disposition; not a policy approval or unconditional PASS | Security review and project/end-to-end validation pending | Is Identity Platform configured? Do end-to-end MFA and step-up flows produce the expected verified claim and `auth_time`? Which factors, routes, and desktop platforms are supported? | Mandatory configuration and end-to-end validation gate before privileged MFA enforcement; fail closed; no client-supplied proof |

## 10. Decisions requiring approval by implementation phase

### Required before P1 identity/RBAC design

P1 requires explicit approval of P0-01 through P0-11 and P0-20 insofar as they define principals, the role catalog, grant scopes, organization membership, invitations, administrative authority, MFA assurance policy, and denial precedence. P0-19 is required only for launch-market scope that affects identity or organization eligibility. Product, Security, and Operations must also agree on legacy-owner backfill and organization-cardinality assumptions before P1 schema design. P0-04 needs enough approved lifecycle policy to define grants and auditing; detailed evidence requirements may be completed in a later role-onboarding phase.

**TV-01 conditional technical disposition:** Firebase Authentication with Identity Platform is conditionally accepted as the target identity provider for privileged MFA. Firebase Admin can verify token claims, including `firebase.sign_in_second_factor`, when Identity Platform MFA is configured; the repository does not currently implement MFA, step-up, or token-revocation checks. Before privileged MFA enforcement, configure Identity Platform and pass end-to-end MFA and step-up validation, including actual `auth_time` behavior against the proposed 10-minute freshness window. Accepted factors, any separate action-bound challenge, exact privileged routes requiring revocation checks, and supported privileged desktop platforms remain unresolved pending Security/technical validation. Do not accept client-supplied flags or UI state. This is not an unconditional PASS.

P0-10's conditional approval authorizes its design direction to inform P1 preparation only. It does not authorize privileged MFA enforcement or source-code implementation, and does not waive any other P1 policy approval requirements.

P1 does **not** require selecting a delivery dispatch policy, GPS retention period, payment provider, merchant of record, settlement model, refund threshold, or other commercial terms. Those choices remain open and are dependencies of later delivery/location and payment phases. The separate technical validation gate for MFA is P1-relevant; it is not a product decision about payment or delivery.

### Required before later implementation phases

- **P3 business and delivery:** complete the P0-05/P0-08 verification and ownership operations deferred from P1, plus the P0-12/P0-13/P0-14 rider eligibility, dispatch, offer/assignment lifecycle, consent, location visibility, precision, retention, and dispute rules.
- **P5 payments:** complete the P0-15 through P0-18 decisions on payment methods and provider, capture timing, merchant of record, funds flow, fees and taxes, settlement, refunds, chargebacks, and reconciliation ownership.
- **Market rollout and privacy:** approve launch markets, evidence requirements, retention, notices, and policy owners under P0-04/P0-05/P0-14/P0-19 before enabling each market-specific feature.

## 11. P1 database and backend authorization mapping

The following is a design mapping, not a schema specification or approval to create these objects. In P1, translate approved policies into a reviewed ERD, constraints, migrations, and API contracts.

| Proposed P0 policy (pending approval) | P1 data-design concept | Backend enforcement or transaction requirement |
|---|---|---|
| Single Member identity and additive roles | Existing Profile remains principal; baseline Member invariant/grant; `Role`, `Permission`, `RolePermission`, typed `UserRole` | Idempotent bootstrap; business-role administration cannot change Member; account restrictions use account lifecycle; resolve current grants per request. |
| Role eligibility and independent lifecycle | `RoleApplication`, separate grant status and history, decision actor/reason/events | Commit the decision, grant, and audit together. Suspension may be lifted through an audited decision; revocation is terminal and requires a new grant for restoration. |
| Organization registration and verification | `Organization`, verification state/events, and private evidence references | Deny pending or rejected organizations; require verification permission and market policy. |
| Membership lifecycle/invitations | `OrganizationMember`, hashed invitation token, verified-account identifier binding, and expiry/use/revocation events | Membership gates organization grants. Recheck the identifier before acceptance; reject changed or revoked verification, replayed or consumed tokens, and attempts by another account. |
| Organization ownership and resource transfer | Resource `organizationId`, creator/actor attribution, ownership-transfer event | Bind every query and write to the authorized organization. Do not fall back to `ownerUid` authorization after linking. Backfill existing rows before enforcement. |
| Privileged provisioning and dual control | Platform-scoped grants, two distinct approver records, expiry/review data, and privileged audit events | The subject and initiator cannot count as the second approver. Each approver must be independently authorized. The action takes effect only after all approvals; verify step-up server-side. |
| Rider eligibility and consent (deferred P3) | Later rider eligibility/consent records and market-specific verification references | Deny offers without active rider grant, eligibility and consent; restrict sensitive fields. Not a P1 schema commitment. |
| Delivery offer/assignment lifecycle and exclusivity (deferred P3) | Later distinct offer-attempt records, accepted assignment lifecycle, append-only assignment events; one active assignment per order | Lock order for offer/accept/reassign; idempotent callbacks; separate order, payment and delivery states. Not a P1 schema commitment. |
| Location purpose/retention (deferred P3) | Later assignment-bound location records or provider reference with timestamps/expiry | Enforce active-assignment visibility, collection window and deletion; do not expose history beyond approved purpose. Retention remains provisional. |
| Payment/provider lifecycle (deferred P5) | Later provider-neutral payment attempts/events/refunds; settlement entities only after funds-flow decision | Signature verification, amount/order/currency binding, replay protection, independent state transitions and reconciliation. No provider or commercial model selected. |
| Market-specific policy | Versioned market capability/evidence/retention configuration or approved equivalent | Fail closed where market policy is absent; preserve policy version on decisions. |
| Suspension precedence and audit | Separate account, organization, membership, and grant statuses; append-only security audit | Apply denial order consistently. Emergency account suspension uses the existing account lifecycle; triggers and authority remain unresolved and require explicit approval. |

P1 must include an additive migration and backfill plan for current `ownerUid` data, a compatibility period for unlinked resources, data reconciliation, a rollback strategy, indexes, and uniqueness constraints. Do not switch a business route to organization checks until existing owners have deliberately mapped memberships and grants, and cross-tenant tests pass.

## 12. P1 readiness gates and test plan

P1 identity/RBAC implementation should not begin until the Product Owner approves the P1-blocking policy decisions listed in Section 10. P0-10's conditional approval authorizes its design direction to inform P1 preparation only; it does not authorize source-code implementation or privileged-MFA enforcement and does not waive the other P1 policy approval requirements. Privileged-MFA enforcement must not be finalized or enabled until Identity Platform is configured, end-to-end validation passes, and the remaining Security/technical questions and any capability gaps have been reviewed. Later delivery/location and payment decisions remain open and are not prerequisites for P1 unless they change an approved identity or organization-scope assumption.

P1 may then proceed in this order:

1. Approve the policy ledger and market assumptions; produce the final domain glossary and state diagrams.
2. Review the target ERD, authorization decision table, backfill mapping, and API contract with Product, Security, and Operations.
3. Rehearse the additive migration on a representative database copy; verify mapping completeness, constraints, and rollback/forward recovery.
4. Implement the backend policy foundation before Flutter workspace switching or organization UI.
5. Run policy-matrix and object-scope tests before enabling role-gated business endpoints.

Minimum P1 tests derived from P0:

- **Authorization matrix:** each role can perform only its approved actions within its assigned scope.
- **Immediate revocation:** account, organization, membership, and role suspension or revocation takes effect immediately; stale tokens and workspace state cannot bypass it.
- **Member baseline:** business-role administration cannot remove the Member grant; account-wide restrictions use the account lifecycle; bootstrap is idempotent.
- **Grant lifecycle:** suspension/reactivation and terminal revocation/new-grant restoration preserve decisions, actors, reasons, and timestamps.
- **Invitations:** changed or revoked identity binding, replayed, consumed, or expired tokens, and acceptance by the wrong account all fail.
- **Privileged approvals:** no self-approval or subject/initiator second approval; two distinct, authorized approvals; action remains ineffective until approval is complete; step-up freshness and complete audit are enforced.
- **MFA validation:** verify a trusted server-side signal or document the capability gap; reject client/UI flags as proof.
- **Cross-organization access:** test lists, details, updates, media, restaurant orders, provider requests, messages, and staff management for BOLA vulnerabilities.
- **Legacy data:** verify owner-data backfill, historical actor preservation, idempotent retries, and compatibility for unlinked legacy rows.
- **Organization lifecycle:** test invitation acceptance, expiry and revocation, plus ownership-transfer concurrency and recovery.
- **Later P3:** test rider-offer races, the one-active-assignment constraint, distinct offer/assignment history, append-only events, and purpose-bound location visibility and expiry.
- **Later P5:** test payment-callback signatures, replay, duplicates and ordering; amount/currency mismatches; and separation of order, payment, and delivery state.

## 13. Source documents and traceability

- [JAYTRIX Connect SADD v1.0](JAYTRIX_CONNECT_SADD_v1.0.md), especially §§9–10 (identity and organizations), §13 (workflows), §15 (security), and §17 (testing).
- [Implementation roadmap](IMPLEMENTATION_ROADMAP.md), especially the Phase 0 decisions and dependency order for Phases 1–7.
- [Architecture gap analysis](ARCHITECTURE_GAP_ANALYSIS.md), especially its current-versus-target findings for RBAC, ownership, rider delivery, payments, and Admin governance.
- [Architecture Decision Records](ARCHITECTURE_DECISION_RECORDS.md), especially ADR-006 (RBAC authority), ADR-009 (organization scope), ADR-010 (delivery assignment history), and ADR-011 (privileged identity governance).

This document does not change the status of any ADR. Existing ADRs marked proposed remain proposed until their decisions are explicitly approved and implementation review is complete.
