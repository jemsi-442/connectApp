from pathlib import Path
from reportlab.pdfgen import canvas
from reportlab.lib.pagesizes import A4
from reportlab.lib.colors import HexColor, white
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Paragraph
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.utils import ImageReader

ROOT=Path('/home/jaykali/connectApp')
OUT=ROOT/'JAYTRIX-Connect-TRD.pdf'
W,H=A4
NAVY=HexColor('#071B39'); BLUE=HexColor('#1478F2'); CYAN=HexColor('#54B8FF')
INK=HexColor('#172335'); MUTED=HexColor('#718096'); PALE=HexColor('#F3F7FC')
LINE=HexColor('#DFE7F0'); LIGHT=HexColor('#EAF4FF'); GREEN=HexColor('#19A78E')
pdfmetrics.registerFont(TTFont('DV','/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf'))
pdfmetrics.registerFont(TTFont('DVB','/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'))
c=canvas.Canvas(str(OUT),pagesize=A4)
c.setTitle('JAYTRIX Connect — Technical Requirements Document')
c.setAuthor('JAYTRIX SYSTEMS')

def txt(s,x,top,size=9,color=INK,bold=False):
    c.setFont('DVB' if bold else 'DV',size); c.setFillColor(color); c.drawString(x,H-top-size,s)
def para(s,x,top,w,size=8,color=INK,leading=None,bold=False):
    style=ParagraphStyle('trd',fontName='DVB' if bold else 'DV',fontSize=size,leading=leading or size*1.4,textColor=color,alignment=TA_LEFT)
    p=Paragraph(s,style); _,h=p.wrap(w,1000); p.drawOn(c,x,H-top-h); return h
def box(x,top,w,h,fill=white,stroke=LINE,r=10):
    c.setFillColor(fill); c.setStrokeColor(stroke); c.setLineWidth(.8); c.roundRect(x,H-top-h,w,h,r,fill=1,stroke=1)
def rule(top):
    c.setStrokeColor(LINE); c.setLineWidth(.8); c.line(42,H-top,W-42,H-top)
def footer(n,section):
    rule(806); txt(f'JAYTRIX SYSTEMS  •  CONNECT TRD  •  {section}',42,816,6.5,MUTED)
    c.setFont('DV',7); c.setFillColor(MUTED); c.drawRightString(W-42,H-824,f'{n:02d}')
def head(section,title,sub):
    c.setFillColor(BLUE); c.roundRect(42,H-59,5,21,2,fill=1,stroke=0)
    txt(section.upper(),58,40,7.5,BLUE,True); txt(title,42,71,21,NAVY,True); para(sub,42,108,W-84,8.5,MUTED,12)
def bullet(text,x,top,w,size=7.7,color=INK):
    c.setFillColor(BLUE); c.circle(x+3,H-top-5,2.2,fill=1,stroke=0)
    return para(text,x+12,top,w-12,size,color,11)
def newpage(): c.showPage(); c.setFillColor(white); c.rect(0,0,W,H,fill=1,stroke=0)

# 1 — Cover
c.setFillColor(NAVY); c.rect(0,0,W,H,fill=1,stroke=0)
c.setFillColor(HexColor('#0D3978')); c.circle(W+3,H-8,170,fill=1,stroke=0)
c.setFillColor(BLUE); c.circle(W+7,H-5,97,fill=1,stroke=0)
icon=ROOT/'design_assets'/'jaytrix-official-icon.png'
if icon.exists(): c.drawImage(ImageReader(str(icon)),42,H-75-34,34,34,mask='auto')
txt('JAYTRIX SYSTEMS  /  PRODUCT ENGINEERING',86,47,7.5,CYAN,True)
txt('JAYTRIX',42,159,16,HexColor('#C6D9F2'),True)
txt('Connect',42,182,36,white,True)
para('Technical Requirements<br/>Document (TRD)',42,237,460,20,white,27,True)
para('Technical architecture recommendations for an app covering services, property, food and people.',42,315,440,10,HexColor('#D8E7F7'),15)
box(42,408,511,154,HexColor('#0B2B59'),HexColor('#315987'),14)
txt('CORE RECOMMENDATION',62,428,8,CYAN,True)
para('<b>Flutter</b> for mobile and web; <b>Node.js + NestJS</b> for the API; <b>PostgreSQL/PostGIS + Prisma</b> for data; <b>Redis + BullMQ</b> for caching and background jobs.',62,451,466,10,white,16)
para('Goal: start with a system a small team can build, while keeping data and service boundaries straightforward to extend.',62,516,466,8,HexColor('#BFD2E8'),12)
txt('VERSION 0.1  •  RECOMMENDATION DRAFT  •  05 OCTOBER 2026',42,767,7,HexColor('#A8C4E4'),True)
txt('JAYTRIX CONNECT',42,799,7,HexColor('#A8C4E4'),True)
c.showPage()

# 2 — Goals and requirements
head('01 / PRODUCT DIRECTION','Product scope and requirements','This TRD recommends an initial technical foundation. It does not set vendor costs, commercial terms or the laws that apply in each market.')
box(42,151,245,228,white,LINE); box(308,151,245,228,white,LINE)
txt('FIRST RELEASE GOALS',58,168,8,BLUE,True)
items=['One Flutter codebase for Android, iOS and web, with responsive layouts.','Four areas: Assets, Food, Services and Connect.','Sign-up/login, profiles, discovery, messaging and notifications.','Prices and availability match each listing/service market.']
y=194
for item in items: y+=bullet(item,58,y,215,7.6)+10
txt('PRODUCT RULES',324,168,8,BLUE,True)
items=['English-only interface for the current product.','Detect location with permission; allow use without GPS and let people change their area.','Use TZS in Tanzania; enable other currencies through market configuration later.','Do not show orders, services or payment options unavailable in that market.']
y=194
for item in items: y+=bullet(item,324,y,215,7.6)+10
txt('OUT OF SCOPE FOR THE FIRST RELEASE',42,409,8,BLUE,True)
for i,(title,body) in enumerate([
 ('Microservices','Start with a modular backend; split services only when team or load requires it.'),
 ('Currency conversion','Store prices in their native currency. Do not convert with FX without an agreed rate source and policy.'),
 ('Background tracking','Do not collect continuous location. Use current location only when a feature needs it.')]):
    x=42+i*174; box(x,433,159,104,PALE,LINE,9); txt(title,x+12,447,8,NAVY,True); para(body,x+12,468,135,7.2,MUTED,10)
box(42,567,511,111,LIGHT,LIGHT,10)
txt('TARGET OUTCOME',58,584,8,BLUE,True)
para('A person can create an account, discover nearby or manually selected areas, publish/view listings, contact people, place a food order or service request, and manage privacy. In-app payments follow after a gateway and commercial procedures are confirmed.',58,606,477,8,INK,12)
footer(2,'PRODUCT SCOPE'); newpage()

# 3 — Stack
head('02 / RECOMMENDATION','Recommended starting stack','This stack limits the number of systems to operate and leaves room to change providers later.')
rows=[
 ('Mobile app','Flutter / Dart','One codebase for Android, iOS and responsive web. Publish the Flutter web build as static assets.'),
 ('API','Node.js + NestJS / TypeScript','Modular monolith REST API with modules, validation, authorization guards and OpenAPI.'),
 ('ORM & schema','Prisma ORM','Everyday CRUD, relations and schema migrations. Use parameterized SQL for specialized PostGIS queries.'),
 ('Database & geo','PostgreSQL + PostGIS','Source of truth for listings, users, orders and messages; geo radius/coverage queries use GiST indexes.'),
 ('Cache & jobs','Redis + BullMQ','Queue notifications, email/SMS and media jobs; add cache/rate limits as needed. Redis is not order/payment truth.'),
 ('Authentication','Firebase Auth (candidate) + token verification API','Email/phone sign-in; backend verifies the ID token. Confirm SMS cost/coverage and data terms before committing.'),
 ('Files/integrations','S3-compatible storage + adapters','Keep listing media in object storage; put Maps, Payment, SMS and Push behind provider interfaces.'),
 ('Containers/release','Docker Compose for dev; containers in prod','Deploy API and worker containers with separate environment configs. Keep secrets outside images; prefer managed Postgres/Redis and automate backups with a tested restore plan.')]
top=149
for i,(a,b,d) in enumerate(rows):
    h=61; fill=white if i%2==0 else PALE; box(42,top,511,h,fill,LINE,7)
    txt(a,54,top+9,7.5,BLUE,True); txt(b,166,top+8,8,NAVY,True)
    para(d,166,top+25,372,7.2,MUTED,10)
    top+=66
box(42,690,511,76,LIGHT,LIGHT,10); txt('RECOMMENDATION CAVEATS',58,704,7.5,BLUE,True)
para('Use Flutter Web for the signed-in app experience. If indexable public pages are a launch requirement, serve the marketing site and shareable listings through an SEO-oriented web frontend connected to the same API. Maps and SMS have cost/terms; confirm coverage and budgets before selecting providers.',58,724,477,7.3,INK,10)
footer(3,'TECH STACK'); newpage()

# 4 — Architecture
head('03 / ARCHITECTURE','Recommended system architecture','Start with a modular monolith. Put replaceable vendors behind interfaces so the app is not locked to one provider.')
# diagram bands
box(42,151,511,90,HexColor('#F7FAFE'),LINE,10); txt('1  CLIENT APPS  •  FLUTTER',58,165,8,BLUE,True)
for i,label in enumerate(['Assets','Food','Services','Connect','Account & Web']):
    x=58+i*95; box(x,190,84,34,white,LINE,7); txt(label,x+42,201,6.2,NAVY,True)
box(42,265,511,91,LIGHT,HexColor('#C9DEF5'),10); txt('2  NODE.JS API  •  NESTJS / TYPESCRIPT',58,279,8,BLUE,True)
for i,label in enumerate(['Auth + authorization','Prisma repositories','Payment / Maps adapters']):
    x=58+i*158; box(x,305,145,35,white,LINE,7); txt(label,x+72,317,6.5,NAVY,True)
box(42,380,511,100,white,LINE,10); txt('3  DATA & ASYNC WORK',58,394,8,BLUE,True)
for i,label in enumerate(['Postgres + PostGIS','Redis + BullMQ','Object storage (media)']):
    x=58+i*158; box(x,421,145,39,PALE,LINE,7); txt(label,x+72,435,6.5,NAVY,True)
box(42,504,511,90,HexColor('#F7FAFE'),LINE,10); txt('4  EXTERNAL SERVICES',58,518,8,BLUE,True)
for i,label in enumerate(['Firebase Auth / SMS','Maps / geocoding','Payments / push']):
    x=58+i*158; box(x,545,145,33,white,LINE,7); txt(label,x+72,556,6.3,NAVY,True)
# connectors
for yy1,yy2 in [(241,265),(356,380),(480,504)]:
    c.setStrokeColor(BLUE); c.setLineWidth(1.3); c.line(W/2,H-yy1,W/2,H-yy2)
    c.setFillColor(BLUE); c.circle(W/2,H-yy2,2.2,fill=1,stroke=0)
txt('ORDER / PAYMENT FLOW',42,620,8,BLUE,True)
para('Flutter sends an HTTPS request → NestJS guard verifies token and permissions → service uses Prisma/SQL → long-running tasks go to BullMQ/worker → business results are stored in Postgres → app receives the updated status.',42,641,511,8,INK,12)
box(42,702,511,66,LIGHT,LIGHT,9)
para('<b>Security rule:</b> never put database credentials, Firebase Admin keys or payment secrets in Flutter. The app calls the API; only the API connects to DB/Redis. Enforce API authorization and least-privilege database roles.',56,719,483,7.5,NAVY,11)
footer(4,'ARCHITECTURE'); newpage()

# 5 — Data
head('04 / DATA','Core data model','Separate shared entities from the four feature areas; do not create new tables for each city or country.')
entities=[
 ('users / profiles','firebase_uid, display_name, contact refs, created_at, privacy settings'),
 ('markets','country_code, default_currency, timezone, supported_features, status'),
 ('listings','owner_id, type, category, title, description, status, price_amount, currency_code, location'),
 ('listing_media','listing_id, storage_path, sort_order, moderation_status'),
 ('service_areas','provider_id, coverage geometry/radius, categories, availability'),
 ('orders / payments','buyer_id, merchant_id, market_id, currency_code, item/fee/tax/total snapshots, status, payment attempt/provider refs'),
 ('conversations / messages','participant ids, context_type/id, body, created_at, moderation flags'),
 ('reports / blocks','reporter_id, target_id, reason, review_status; block edges'),
 ('notifications','recipient_id, event type, read_at, destination id')]
top=151
for i,(name,fields) in enumerate(entities):
    y=top+i*55; box(42,y,511,49,white if i%2==0 else PALE,LINE,7)
    txt(name,54,y+9,7.5,BLUE,True); para(fields,174,y+8,363,7.3,INK,10)
box(42,664,511,101,LIGHT,LIGHT,9); txt('DATA RULES',58,679,8,BLUE,True)
bullets=['Store exact decimal money amounts with an ISO 4217 currency code; never use binary floating-point. TZS in Tanzania.','Store timestamps in UTC (timestamptz); display them in the market or device time zone.','Use PostGIS geography(Point, 4326) with a GiST index; keep geo queries parameterized in SQL migrations/query code.']
y=701
for b in bullets: y+=bullet(b,58,y,478,7.2)+5
footer(5,'DATA MODEL'); newpage()

# 6 — Requirements global
head('05 / MARKET & LOCATION','Requirements for multiple markets','The product interface is English-only for now; market, currency, time and service availability are separate from language.')
cols=[
 ('LOCATION','Request permission when a nearby feature needs it. If declined, allow typed or manually selected areas. Use GPS temporarily; store listing/service location only for its stated purpose.'),
 ('CURRENCY','Start with TZS for Tanzania. Keep an ISO currency code with each amount and never use floating-point money. Do not infer market from device locale alone; use market configuration and allow an override. FX display requires a rate source and timestamp.'),
 ('TIME & UNITS','Store timestamps in UTC. Display dates, times, distances and measurements using market preferences; never silently change source values.'),
 ('AVAILABILITY','Listings, delivery, providers and payment methods have market/service-area eligibility. Explain clearly when a service is unavailable.'),
 ('SEARCH','MVP: Postgres full-text search, filters and PostGIS radius/bounds. Evaluate a dedicated search index after ranking or volume requirements are known.'),
 ('MEDIA','Apply size limits, MIME allowlists and moderation status to uploads; generate thumbnails/compressed variants. Store binary files in object storage and metadata in the database.')]
for i,(title,body) in enumerate(cols):
    col=i%2; row=i//2; x=42+col*266; y=151+row*154
    box(x,y,245,136,white,LINE,10); txt(title,x+14,y+14,8,BLUE,True); para(body,x+14,y+38,217,7.3,INK,10.5)
box(42,638,511,106,HexColor('#FFF9E9'),HexColor('#F1DDA8'),9)
txt('LOCATION MUST NOT BLOCK THE APP',58,654,8,HexColor('#A66B00'),True)
para('Do not add a separate Language & location page. Request location through the OS prompt with a short explanation when needed; the app remains usable through manual area search if permission is not granted.',58,677,477,8,INK,12)
footer(6,'GLOBAL REQUIREMENTS'); newpage()

# 7 — Security and quality
head('06 / SECURITY & QUALITY','Non-negotiable requirements','Use these as implementation acceptance criteria, especially for messaging, dating, location and payment data.')
items=[
 ('Identity & access','Firebase Auth is an identity candidate; NestJS verifies each ID token and builds a user context. Check ownership, conversation membership and roles on every object access; return only approved fields.'),
 ('Secrets & payment','Keep Firebase Admin credentials and API secrets server-side. Validate webhook signatures, duplicate events and idempotency for order/payment callbacks. Never store PAN/card secrets in the database.'),
 ('Personal data','Collect only required information. Request location in context and honor revocation; keep block/report flows private. Define retention and deletion rules for accounts, chats and reports.'),
 ('Transport & storage','Use TLS in transit, access policies for storage, signed URLs for private documents, upload limits and file-type validation.'),
 ('Abuse & safety','Rate-limit sign-up, messages, listing creation and reports. A block must prevent new contact; limit report access to authorized moderators and retain an audit trail.'),
 ('Reliability','Use pagination, retry/backoff, idempotent writes, empty/error/offline states, backups and a migration rollback plan.'),
 ('Observability','Crash/error reporting must not collect message text or precise location without a reason. Track latency, failed payment events, queue age and storage usage.'),
 ('Accessibility','Support dynamic text, contrast, screen-reader labels and keyboard/focus in web admin; review small screens and weak connections.')]
for i,(title,body) in enumerate(items):
    y=151+i*68; box(42,y,511,60,white if i%2==0 else PALE,LINE,7); txt(title,54,y+8,7.3,BLUE,True); para(body,164,y+8,374,7.1,INK,10)
box(42,713,511,55,LIGHT,LIGHT,8); para('Security review baseline: OWASP MASVS/MASTG. Complete a threat model before public beta.',56,730,483,7.5,NAVY,11)
footer(7,'QUALITY & SECURITY'); newpage()

# 8 — delivery + decision list
head('07 / DELIVERY','Build phases and acceptance criteria','Deliver vertical feature slices; each slice includes UI, data, access rules and error states.')
steps=[
 ('1  Foundation','Flutter shell, NestJS API, Docker Compose, PostgreSQL/PostGIS, Prisma migrations and auth.'),
 ('2  Core marketplace','Profiles, listings, object storage uploads, search/filter, PostGIS nearby and manual area.'),
 ('3  Fulfilment','Food basket/order, service request, messaging, Redis/BullMQ notifications and status history.'),
 ('4  Trust & money','Reports/blocks and moderation/admin workflow; add a gateway after Tanzania due diligence.'),
 ('5  Pilot & expand','Closed pilot, performance/security review and analytics; add markets one at a time.')]
for i,(title,body) in enumerate(steps):
    y=150+i*59; box(42,y,511,51,white,LINE,7); txt(title,55,y+9,7.5,BLUE,True); para(body,174,y+8,364,7.2,INK,10)
txt('ACCEPTANCE CHECKLIST',42,463,8,BLUE,True)
checks=['If location is disabled/declined, manual area search still works.','Amounts are stored with currency codes; non-Tanzania markets do not default to TZS.','Each listing, order and message checks ownership/membership; responses expose only approved fields.','A blocked pair cannot start new conversations; reports are visible only to authorized reviewers.','Dating access is gated by the age-eligibility policy approved for that market.','Duplicate/invalid payment webhooks are rejected; an order is never marked paid without server verification.','A retried queue job does not create duplicate orders/notifications; API handles loading/error states.']
y=486
for item in checks: y+=bullet(item,42,y,511,7.2)+7
box(42,626,511,140,HexColor('#F7FAFE'),LINE,9); txt('DECISIONS TO CONFIRM BEFORE BUILD',58,642,7.5,BLUE,True)
decisions=['First payment gateway/methods (mobile money/card), merchant account and settlement.','Maps/geocoding provider, required features and budget cap.','First pilot market, first-release feature scope and support owner.','Data policies: retention, deletion, age eligibility and moderation escalation.']
y=665
for item in decisions: y+=bullet(item,58,y,477,7.1)+5
footer(8,'DELIVERY PLAN'); newpage()

# 9 — Sources and assumptions
head('08 / REFERENCES','Recommendation sources','These official technology references inform the stack. Links are embedded in the PDF for the implementation team.')
refs=[
 ('Flutter architecture recommendations','https://docs.flutter.dev/app-architecture/recommendations','UI/data separation, repositories, ViewModels and navigation.'),
 ('Flutter web support','https://docs.flutter.dev/platform-integration/web','Web support and use cases better suited to conventional HTML/SEO.'),
 ('NestJS first steps','https://docs.nestjs.com/first-steps','Node.js/TypeScript framework, modules and Express/Fastify adapters.'),
 ('Prisma ORM + PostgreSQL','https://docs.prisma.io/docs/orm/core-concepts/supported-databases','PostgreSQL provider, migrations and connection setup.'),
 ('Prisma extensions & raw SQL','https://www.prisma.io/docs/orm/v7/prisma-schema/postgresql-extensions','Extension types may require custom migrations/Unsupported or SQL; use raw queries for PostGIS.'),
 ('PostGIS geo queries','https://postgis.net/docs/','Geospatial types, operators and spatial indexes.'),
 ('BullMQ queues','https://docs.bullmq.io/','Node.js job queues on Redis, workers, retries and scheduling.'),
 ('Docker Compose','https://docs.docker.com/compose/','Run a multi-container development stack with Compose.'),
 ('Firebase ID token verification','https://firebase.google.com/docs/auth/admin/verify-id-tokens','Verify a client ID token on a Node.js backend and retrieve the UID.'),
 ('Firebase Phone Auth','https://firebase.google.com/docs/auth/web/phone-auth','SMS region policy and phone sign-in security considerations.'),
 ('Firebase Cloud Messaging','https://firebase.google.com/docs/cloud-messaging/flutter/get-started','Push setup for Flutter targets.'),
 ('Google Maps for Flutter','https://developers.google.com/maps/flutter-package/overview','SDK, attribution and terms; confirm coverage and usage costs.'),
 ('OWASP API Security Top 10','https://api-security.owasp.org/editions/2023/en/0x11-t10/','Object-level and property-level access control risks.'),
 ('OWASP MASVS','https://mas.owasp.org/MASVS/','Mobile security verification baseline.')]
for i,(title,url,note) in enumerate(refs):
    col=i//7; row=i%7; x=42+col*266; y=151+row*77
    txt(f'{i+1:02d}',x+2,y+2,6.5,BLUE,True)
    p=Paragraph(f'<link href="{url}" color="#1478F2"><b>{title}</b></link><br/><font color="#718096">{note}</font>',ParagraphStyle('ref',fontName='DV',fontSize=6.4,leading=8.5,textColor=INK))
    _,hh=p.wrap(224,65); p.drawOn(c,x+22,H-y-hh)
    c.setStrokeColor(LINE); c.line(x+22,H-y-67,x+245,H-y-67)
box(42,711,511,59,LIGHT,LIGHT,8)
para('<b>Assumption:</b> this TRD is a recommendation, not confirmation of vendor, price, compliance or SLA. Verify hosting region, data-processing terms, gateway eligibility and costs before production.',56,727,483,7.2,NAVY,10)
footer(9,'REFERENCES'); c.save()
print(OUT)
