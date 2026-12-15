# JAYTRIX Connect

A Flutter client and NestJS API for the Connect marketplace. The client supports email registration, sign-in, market discovery, asset listings and restaurant menus. All interface text is in English.

## Local development

The backend reads its local configuration from `.env` at the repository root. For a new checkout, copy `.env.example` to `.env` and set `POSTGRES_PASSWORD` before starting the database. You can generate a password with `openssl rand -hex 32`. For an existing PostgreSQL volume, use the database name, role and password it was initialized with. PostgreSQL initialization variables apply only to new volumes.

Keep local credentials in `.env`. The example is tracked and the local file is ignored by Git. Use single quotes around values containing spaces, `#` or `$` so Compose and Node read them literally. Keep Flutter’s public build settings separate from the backend credentials.

`WEB_ORIGIN` accepts a comma-separated list of exact browser origins. The development settings allow both `http://localhost:8080` and `http://127.0.0.1:8080`. Restart the API after changing this value.

Start Docker Compose v2 from the repository root:

```sh
docker compose up --build
```

The API applies Prisma migrations to PostgreSQL/PostGIS. Tanzania is the first active market and uses TZS. A separate BullMQ worker uses Redis to deliver order, service and message notifications to members’ inboxes. The API and Auth emulator share the demo project ID set in `FIREBASE_PROJECT_ID`. It exports accounts to the auth volume on graceful shutdown. PostgreSQL stores the profile name and Firebase UID. Passwords go directly to the identity provider.

With Flutter installed, open a second terminal:

```sh
cd apps/connect
flutter pub get
flutter run -d chrome --web-hostname localhost --web-port 8080
```

Choose **Create account**, enter a name, email and password, then **Sign in**. Home shows your profile name and links to the active markets. Signing out or restarting the client ends the in-memory session. Guests can choose **Browse assets by market** on the welcome screen, select an active market and open a published listing. Search by title or description, choose a category, or open **More filters** to narrow results by area and terms.

From Home, choose **Food**, select a market and enter your delivery area to see open restaurants. Open a restaurant, adjust dish quantities and choose **Review basket**. Review the quoted subtotal, delivery fee and total, enter a delivery address and place the order. Choose **Track order** on the receipt or open **My food orders** from Home to see fulfilment updates. Select **Active orders** to see pending deliveries, newest order first, with the time of the latest status change. Open an order and refresh tracking for updates from the restaurant. Delivered and declined orders remain in **All orders**. Choose **Order again** to review available dishes at current prices for the original delivery area. Enter the delivery address and choose **Place order** to confirm a new order. If the price changes, review the revised total before submitting again.

From **My restaurants**, add a restaurant, choose its market, enter its delivery area and fee, and set whether it is open for orders. Select the restaurant to add dishes or edit their prices and availability. Use the edit icon on a restaurant to update its details.

Restaurant owners can open **Restaurant orders** from Home. Select an order to review its dishes, quantities, total and delivery address. Accept or decline a new order, then update accepted orders through preparation, dispatch and delivery. Open **Kitchen queue** to see confirmed and preparing orders, oldest order first, with the dishes and quantities on each ticket. Dispatched orders move to **Deliveries**, which shows the delivery area and dispatch time, earliest dispatch first. Open an order for its street address and choose **Mark as delivered** after handoff. Completed deliveries remain in **All orders**. Customers see these changes when they refresh order tracking.

Open **Messages** on Home to see your listing, food order and service conversations together, newest activity first. The number on the Messages tile counts conversations with unread incoming messages. It refreshes when you return to Home or resume the app. Each active conversation counts once. An open conversation checks for new replies every five seconds while the app is active and the latest messages are in view. You can keep typing as replies arrive. If you leave a listing, food order or service conversation before sending a reply, reopen it to continue your draft. Drafts stay in memory for the current sign-in session and are cleared when you sign out or restart the app. Use **All types** to choose **Listings**, **Food orders** or **Services**. Changing type keeps the search text and the selected folder. While the inbox is open and the app is active, it checks for updates every ten seconds. New previews appear automatically at the top of the first page. If you scroll down or load older conversations, **Show updates** takes you to the updated first page when you choose. Returning from an older conversation keeps your place and refreshes its preview.

You can archive or restore a conversation while browsing older pages and continue from the same place. Use **Undo archive** or **Undo restore** at the bottom of the inbox to reverse your last change. If a new reply arrives while you archive a conversation, it stays in the active inbox. In **Unread**, the conversation leaves the list once all incoming messages have been read. Previewing a message preserves its unread status. Select a conversation to reply, search for a message or participant, or choose **Unread** or **Archived**.

The **Notifications** bell on Home shows the number of unread alerts when you open or return to Home. Select **Mark all as read** in the inbox to clear alerts delivered through the last refresh. Later deliveries stay unread. Filter by **Unread** or load older entries. A service update opens its request, a service message opens its place in the conversation, and a food order update opens tracking. Choose **Order messages** on a food tracking screen to contact the buyer or restaurant. A **New food order message** alert opens the selected message with its surrounding history. Choose **Reply** to open the full order conversation. From the selected message or reply screen, **View order** opens tracking for the buyer or the receipt and available fulfilment actions for the restaurant. Go back to continue reading or finish a draft reply. Reading an alert updates the notification count independently of the conversation.

Service providers can open **My provider profile** from Home to choose a market and category, list the areas they cover and set a starting price for each service. The first save sets the market and currency. To pause new requests, turn off **Accept new requests** and save. Existing jobs remain accessible under **Service requests**.

From Home, open **Services**, choose a market, enter a service area and optionally select a category. Open a provider to see coverage and starting prices. Choose **Customer reviews** to read feedback from completed visits, filter by star rating or load older reviews. Choose a service, describe the job and select **Send request** to receive a request number. Preferred time and budget are optional. Open **Service requests** from Home to revisit a job. Open **Messages** inside a request to contact the other participant. From Home, **Service inbox** lists conversations by latest activity and shows the unread message count for each request. Use **Search conversations** in any folder to find a participant, provider, service or message. A message match opens the matching history. On a match, choose **View in conversation** to see the selected message and scroll through earlier messages and subsequent replies. Go back to return to the same search results. Choose **Open full conversation** to see the latest messages and reply. Choose **Unread** and tap the unread count to resume at the first unread message. Select **Mark read through here** on an incoming message to save your place. Later replies stay unread. Tap the conversation itself to read the latest messages or respond. Choose **View request** inside an inbox conversation to check the job details and act on the visit. Going back returns you to the same conversation. Use **Archive conversation** to move a thread to your **Archived** folder. Select **Restore conversation** to bring it back. A new message from either participant also returns the thread to the active inbox. Use **Refresh messages** for an immediate check or **Older messages** for earlier history. Providers use **Incoming** to read job details and propose a visit in the service location’s time zone. Customers use **My requests** to confirm the proposal or suggest another time. Once a confirmed visit starts, the provider can select **Complete visit** and record the work done. The customer can then read the summary and publish a star rating with an optional comment.

From **Browse assets**, signed-in buyers can open a listing and choose **Message owner** to send an inquiry or return to their conversation. A **New listing message** notification opens the selected message under the listing title. Select **Reply** to continue the conversation.

Owners can open **My listings** and choose **Buyer inquiries** on a listing to see each buyer's conversation. Search by buyer name or message text, filter by **Unread**, or reopen a conversation from **Archived**. Select a buyer to read and reply privately.

Signed-in members can open **My listings** from Home. Choose **New listing** to save a draft, or set visibility to **Published** to make it searchable. Choose **Add cover photo** to attach a JPEG, PNG or WebP image. On an existing listing you can change or remove its cover, edit the details, return it to draft or delete it.

| Development service | Address |
|---|---|
| Markets | http://localhost:3000/api/v1/markets |
| Profile | PUT http://localhost:3000/api/v1/me (Firebase ID token as Bearer credential) |
| Auth emulator | http://localhost:9099 |

For Android emulators, run with both host overrides:

```sh
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000 --dart-define=AUTH_EMULATOR_URL=http://10.0.2.2:9099
```

For a configured cloud Firebase project, enable Email/Password sign-in, set `FIREBASE_PROJECT_ID` and server-side Application Default Credentials on the API, and omit `FIREBASE_AUTH_EMULATOR_HOST` from both the runtime environment and the local file. Build Flutter with `--dart-define=AUTH_EMULATOR_URL=`, `--dart-define=FIREBASE_API_KEY=<web-api-key>` and the HTTPS API origin in `API_BASE_URL`. Configure `WEB_ORIGIN` for the web client. Compose runs the development emulator and publishes the API and Auth ports on loopback with the example settings.

## Local setup without Compose

Use Node.js 22.9 or later. The API, worker, migration and test npm commands automatically load the root `.env`. An explicitly exported variable takes precedence. When running through npm on the host, the API and worker build the PostgreSQL connection from `POSTGRES_*` or use `DATABASE_URL` when supplied. Compose connects its bundled services using their internal DNS names and ports.

For the following Docker CLI commands, start in the repository root and load the shell-compatible settings from your local file. Run these first three lines in each terminal that runs the Docker commands.

```sh
set -a
. ./.env
set +a

docker run -d --name jaytrix-connect-postgis \
  -p "127.0.0.1:${POSTGRES_PORT}:5432" -e POSTGRES_DB -e POSTGRES_USER -e POSTGRES_PASSWORD \
  -v jaytrix_connect_db:/var/lib/postgresql/data postgis/postgis:16-3.4

docker run -d --name jaytrix-connect-redis -p "127.0.0.1:${REDIS_PORT}:6379" \
  -e REDIS_PASSWORD redis:7-alpine sh -c 'exec redis-server --requirepass "$REDIS_PASSWORD"'

docker build -t jaytrix-connect-auth dev/auth-emulator
docker run -d --name jaytrix-connect-auth -p "${FIREBASE_AUTH_EMULATOR_HOST}:9099" \
  -e FIREBASE_PROJECT_ID -v jaytrix_connect_auth:/home/node/state jaytrix-connect-auth
```

For an existing database originally created with the old standalone instructions, set `POSTGRES_USER=postgres` in your local file and use its existing password. Subsequent runs can start the three existing containers with `docker start jaytrix-connect-postgis jaytrix-connect-redis jaytrix-connect-auth`.

Start the API once PostgreSQL is ready.

```sh
cd apps/api
npm ci
npm run build
npm run migrate
npm start
```

In another terminal, start the notification worker.

```sh
cd apps/api
npm run worker:notifications
```

## Backend development and verification

The **Backend / API integration tests** check runs on pull requests and pushes to `main`. GitHub Actions builds the Compose stack on a fresh runner, applies the Prisma migrations and runs the HTTP suite against the API, notification worker and Firebase Auth emulator. The job generates a temporary database password for each run.

Run the API checks with the local API, a migrated development database, Firebase Auth Emulator, Redis and the notifications worker running. Run the following commands from the repository root.

```sh
cd apps/api
npm run build
npm run test:api
```

The suite sends HTTP requests to the running API. It checks guest access, account ownership, concurrent listing retries, publication, withdrawal and market currency. It also verifies private saved listings, nearby filtering, distance ordering, cursor ties, restaurant ownership, menu availability, basket pricing, order retries, receipt access, merchant status transitions, buyer tracking, recipient-scoped notification delivery, read state, service coverage, request retries, private service receipts, participant messaging, visit scheduling, completion, public provider reviews, member blocks, private moderation decisions, opt-in Friends discovery, direct messaging, listing inquiries, food order conversations and the shared Messages inbox. Each run creates emulator accounts, profiles and test orders in the development database and removes its test listings and restaurant catalogs. To use alternate ports, set `TEST_API_ORIGIN` and `TEST_AUTH_EMULATOR_ORIGIN` to the corresponding development origins.

| Health endpoint | Meaning |
|---|---|
| `GET /api/v1/health/live` | HTTP 200 when the API process can serve requests |
| `GET /api/v1/health/ready` | HTTP 200 when Prisma can read the markets table within two seconds. HTTP 503 when the query fails or exceeds that deadline |

Compose uses readiness for API container health. The probe also succeeds with an empty markets table. The integration suite checks the seeded Tanzania market and the member routes separately.

### PostgreSQL backup and recovery

From the repository root with the Compose database running, create a custom-format archive. Choose a fresh filename for each backup. The command uses the PostgreSQL tools in the database container and publishes the archive with owner-only file permissions after the dump completes.

```sh
mkdir -p backups
dev/db-backup.sh dump backups/connect-001.dump
dev/db-backup.sh restore backups/connect-001.dump connect_recovered
```

Restore a trusted archive into a new database on the same PostGIS installation. The command stops if the target already exists. PostgreSQL restores the schema and data in one transaction under the configured database user. If the archive fails after database creation, the empty target remains available for inspection. Choose a fresh target for a retry.

The archive contains marketplace records, migration history and pending notification entries. Keep it in access-controlled storage. For full application recovery, back up the listing cover files in `listing_media` or S3 and the Firebase identities separately. Preserve the Firebase UIDs that link identities to profiles. Role definitions and grants are managed separately.

After the HTTP suite, GitHub Actions uploads a cover through the API, stops the test API and worker, restores the database into a new one and compares the public tables, sequences and Prisma migration status. It then starts a separate Auth Emulator and API with the recovered accounts, database and media. A fresh password sign-in must return the original Firebase UID, member profile and owned listing. The public cover URL must return the original image bytes.

### Local listing cover recovery

For the default Compose media volume, take the database dump and cover archive during the same maintenance window. Starting with a running stack, pause API traffic and stop every process that can change listings or their files. Keep the database running. The temporary backup container reads the same media volume as the API.

```sh
mkdir -p backups
docker compose stop api notifications
dev/db-backup.sh dump backups/connect-002.dump
dev/cover-backup.sh dump backups/connect-002.covers.tar.gz
docker compose start api notifications
```

If either dump fails, restart the stopped services before investigating. Keep completed pairs together in protected storage. The cover archive contains the files in the volume, including draft covers and objects awaiting cleanup.

Restore a trusted pair on a Compose installation with the API image built. The media restore command creates a fresh Docker volume and prints its ID when extraction finishes.

```sh
dev/db-backup.sh restore backups/connect-002.dump connect_recovered_002
recovered_media=$(dev/cover-backup.sh restore backups/connect-002.covers.tar.gz)
docker compose run --rm --no-deps -p 127.0.0.1:3300:3000 \
  -e PORT=3000 -e POSTGRES_DB=connect_recovered_002 \
  -v "$recovered_media:/app/media" api
```

This starts a separate recovery API on port 3300. Use a known listing’s cover URL to check it. For S3-backed covers, restore the corresponding bucket backup with the original `covers/<uuid>.webp` keys.

### Local Firebase account recovery

For a Compose development stack using a `demo-` project ID, export the running Auth Emulator during the same maintenance window as the database and cover backups. Pause client sign-ups and account edits as well as API writes so the archives describe the same accounts. Leave the source emulator running while exporting. The command requests a fresh export, packages the accounts and emulator configuration, and records the project ID.

```sh
mkdir -p backups
dev/auth-backup.sh dump backups/connect-002.auth.tar.gz
```

Treat this archive as credential data and keep it in private storage. To test a trusted archive, use the same demo project ID and restore it to a fresh volume. The helper prints the volume ID after checking the project and extracting the snapshot.

```sh
recovered_auth=$(dev/auth-backup.sh restore backups/connect-002.auth.tar.gz)
docker compose run -d --no-deps --name recovered-auth \
  -p 127.0.0.1:9199:9099 -v "$recovered_auth:/home/node/state" auth
```

Start the recovery API from the cover example with the additional option `-e FIREBASE_AUTH_EMULATOR_HOST=recovered-auth:9099` before `api`. Point the test client at the recovery API and at `http://127.0.0.1:9199` for sign-in. Use an existing account to check that its private listings and profile are available. Cloud Firebase Authentication uses a separate production recovery procedure.

### Backend milestones

1. Foundation and core marketplace. Verify identity, profiles, listings, private media and market-aware search over HTTP. Verify nearby search and location rules against PostGIS.
2. Fulfilment. Implement food orders, service requests and messaging with participant permissions, status transitions and notification jobs.
3. Trust and pilot readiness. Implement reports, blocks and moderation. Verify backup restoration and the pilot payment flow once a provider is selected.

Resume Flutter development after the agreed backend flows pass direct API tests and their request, response and error contracts are documented.

## Asset listings API

All paths below are relative to `/api/v1`. Use the Firebase ID token as a Bearer credential on the member routes. Call `PUT /me` once to open the member profile before saving the first listing.

| Method and path | Purpose |
|---|---|
| `GET /assets?market=TZ` | Browse published listings in an active market |
| `GET /assets/nearby?market=TZ&latitude=-6.8&longitude=39.2` | Search published listings by distance within an active market |
| `GET /assets/:id` | Read a published listing by its numeric ID |
| `GET /me/assets` | List your drafts and published listings |
| `PUT /me/assets/:key` | Create or replace your listing using a client-generated UUID v4 |
| `DELETE /me/assets/:key` | Remove your listing and return HTTP 204 |

Generate one UUID per new listing and reuse it for retries and edits. Send the complete listing with each PUT. Change `status` to `PUBLISHED` to publish or to `DRAFT` to withdraw it.

```json
{
  "market": "TZ",
  "area": "Mikocheni",
  "category": "ROOM",
  "terms": "MONTHLY_RENT",
  "status": "DRAFT",
  "title": "Room with a balcony",
  "description": "One furnished room with a shared kitchen.",
  "price": "350000"
}
```

Prices travel as decimal strings. The API assigns the currency from the selected market and returns it with the price. Categories are `HOME`, `ROOM`, `LAND`, `CAR`, `ELECTRONICS`, `FURNITURE`, `EQUIPMENT` and `OTHER`. The browse-only `REAL_ESTATE` filter groups homes, rooms and land. Terms are `SALE`, `MONTHLY_RENT` and `DAILY_RENT`.

Public browsing accepts optional `category`, `terms`, `area` and `q` filters. Area matches a case-insensitive literal substring of the area name. Search matches text in the title or description. Both list routes return `items` and `nextCursor` in descending ID order. Pass the cursor as `before` with the same filters to fetch the next page. A null cursor marks the last page. Page size defaults to 20 and accepts `limit` from 1 to 50.

### Saved asset listings

Members can save a published listing from an active market and reopen it from their profile. Use the numeric listing ID returned by the public Assets API. Open the member profile with `PUT /me` before the first save.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `PUT /me/saved/assets/:listingId` | Save the listing for the signed-in member (HTTP 204) |
| `DELETE /me/saved/assets/:listingId` | Remove it from that member’s saved items (HTTP 204) |
| `GET /me/saved/assets?limit=20` | List visible saved listings, most recently saved first |
| `GET /me/saved/assets/status?ids=12,34` | Get the saved state for a page of cards in one request |

Each list item contains the save record’s `id`, its original `savedAt` timestamp and the current public `listing` object. Use the returned `nextCursor` as `before` to fetch older saves. Repeating a save preserves its place in the list. Removing and saving it again moves it to the top.

The status route accepts 1–50 comma-separated IDs. Its `savedListingIds` array contains the visible matches in request order, each listed once. All four routes require a Firebase bearer token. Withdrawing a listing or deactivating its market hides it from both reads. Once visible again, it returns in its original position unless the member removed it. Deleting a listing removes its saves.

### Nearby search

Members can include `latitude` and `longitude` together when saving a listing. JSON accepts numbers or decimal strings. For multipart uploads use decimal strings. Latitude ranges from −90 to 90 and longitude from −180 to 180. Both the database and API accept listings without a pin. The API rounds listing coordinates to three decimal places before saving them. Only owner responses include the stored pair.

An edit that omits both coordinates keeps the existing pin if the area and market are unchanged. Changing either field without a new pin clears the previous location. To remove a pin explicitly, send `clearLocation: true` with the listing fields and omit both coordinates.

```http
GET /api/v1/assets/nearby?market=TZ&latitude=-6.8&longitude=39.2&radiusKm=5&limit=10
```

The search origin is used for this request only. Both coordinates and the market are required. The radius defaults to 10 km and accepts 0.1 to 100 km. The usual `area`, `category`, `terms` and `q` filters also apply. PostGIS measures distance on the WGS84 spheroid. The response contains public listing fields and `distanceMeters` rounded to the nearest metre. Results are sorted by this distance, then by ascending listing ID for ties.

Pass a non-null `nextCursor` as `after`, with the same origin, radius and filters, to fetch the next page. Incomplete coordinate pairs, invalid bounds and malformed cursors return HTTP 400. A listing without coordinates is still discoverable through the regular market and manual area search.

### Cover photos

Each listing can have one optional cover. To upload or replace it, send the same listing fields to `PUT /me/assets/:key` as `multipart/form-data` and attach the file under `cover`. A JSON update or multipart request without a file keeps the current image. Send `"removeCover": true` with the listing fields to detach it.

The API accepts still JPEG, PNG and WebP files up to 5 MiB and 32 megapixels. It applies the image orientation, resizes the longest side to at most 1280 pixels and encodes the cover as WebP, dropping source metadata. Listing responses include a nullable `coverId`. Fetch the image using the current ID.

| Route | Visibility |
|---|---|
| `GET /assets/:id/cover/:coverId` | Published listing in an active market |
| `GET /me/assets/:key/cover/:coverId` | Listing owner with a Firebase ID token |

Compose persists images in the `listing_media` volume. Outside Compose the API uses `.media` under its working directory unless `MEDIA_DIR` is set. For a private S3-compatible bucket, configure the API with `MEDIA_BUCKET`, `AWS_REGION`, SDK credentials and, when using a custom endpoint, `MEDIA_ENDPOINT`. Grant object read, write and delete access to the bucket's `covers/` prefix. When switching storage backends, copy existing WebP objects first, preserving their filenames. Local files are stored at the root of `MEDIA_DIR`. S3 objects use the `covers/` prefix.

The API checks listing visibility on every download. Replaced and detached covers become inaccessible through the API. Every ten minutes a cleanup job removes up to 100 unreferenced objects older than 24 hours.

## Food catalog and basket quotes

A restaurant serves one named delivery area in one market. An authenticated member with a profile can maintain a catalog. Both store and dish keys are client-generated UUID v4 values. Reuse each key for edits and retries. All paths below are relative to `/api/v1`.

| Method and path | Purpose |
|---|---|
| `GET /me/food/restaurants` | List your restaurants, including closed ones |
| `PUT /me/food/restaurants/:key` | Create or update a restaurant, delivery area, fee and opening status |
| `PUT /me/food/restaurants/:key/open` | Pause or resume new orders for an existing restaurant |
| `PUT /me/food/restaurants/:key/delivery-fee` | Set the restaurant's delivery fee |
| `GET /me/food/restaurants/:key/menu` | Read your dishes, including unavailable ones |
| `PUT /me/food/restaurants/:key/menu/:dishKey` | Create or update a dish and its availability |
| `PUT /me/food/restaurants/:key/menu/:dishKey/availability` | Mark an existing dish as available or sold out |
| `PUT /me/food/restaurants/:key/menu/:dishKey/price` | Update the unit price of an existing dish |
| `DELETE /me/food/restaurants/:key` | Remove your restaurant and its menu |
| `GET /food/restaurants?market=TZ&area=Mikocheni` | Find open restaurants with available dishes |
| `GET /food/restaurants/sections?market=TZ&area=Mikocheni` | List available menu sections in the area and count restaurants in each |
| `GET /food/restaurants?market=TZ&area=Mikocheni&maxDeliveryFee=0` | Find restaurants offering free delivery in the selected area |
| `GET /food/restaurants/:id/menu?market=TZ&area=Mikocheni` | Get restaurant details and available dishes |
| `GET /food/restaurants/:id/menu/sections?market=TZ&area=Mikocheni` | Get the restaurant's menu sections and available dish counts |
| `GET /food/restaurants/:id/menu/items/:itemId?market=TZ&area=Mikocheni` | Open one available dish with its current price and restaurant details |
| `GET /food/restaurants?market=TZ&area=Mikocheni&q=pilau` | Find local restaurants by name or by a match in their available menu |
| `POST /food/restaurants/:id/quote` | Price a basket for the requested delivery area |

Owner routes require a Firebase bearer token. Send the full set of fields when creating or editing restaurant and dish details. A restaurant takes its currency from its active market when created. Its market and price currency are fixed for the life of the catalog.

Send `{"open":false}` to the restaurant's open route to pause new orders. Customers can still track existing orders, and the owner can continue preparing and delivering them. Send `{"open":true}` to resume. Repeating either update succeeds with HTTP 204.

Send `{"deliveryFee":"2500"}` to the delivery fee route, or `{"deliveryFee":"0"}` for free delivery. Use a decimal string in the restaurant's currency with up to four fractional digits. A successful update returns HTTP 204. If the new fee changes a basket's total before checkout, the buyer receives HTTP 409 with `BASKET_PRICE_CHANGED` and the revised quote. Existing receipts retain the delivery fee charged at checkout.

To change only a dish's price, send a positive decimal string such as `{"price":"3500.50"}` to its price route. Prices use the restaurant's currency and allow up to four fractional digits. The route also accepts sold-out dishes and returns HTTP 204 on success. New basket quotes use the updated price.

Use `?available=false` on the owner menu for sold-out dishes or `?available=true` for available dishes. Omit the filter for both. To restock a dish, use its `clientKey` on the availability route and send `{"available":true}`. Send `{"available":false}` when it sells out. Each successful update returns HTTP 204, including a repeat of the same value.

To find sold-out rice dishes in the lunch section, use `?available=false&section=Lunch&q=rice` on the owner menu. The `section` filter matches the exact section label. The `q` filter matches a case-insensitive literal substring in the dish name, description or section. Use either filter on its own or combine them. Keep the same filters when passing `nextCursor` as `before`.

Both public lists accept an optional `q` of 1–120 characters after trimming. Restaurant search matches the restaurant name or an available dish's name, description or section. On a restaurant's menu, the same query returns only matching dishes. Search matches a case-insensitive literal substring, including punctuation such as `%` and `_`. Keep the same query, market and area across pages.

Use `section` on the restaurant list to find open restaurants with available items in a specific menu section. The label is case-sensitive. For example, `section=Drinks&q=mango&sort=total_asc` compares the delivered prices of matching drinks. If only the restaurant name matches, its suggested dish also comes from Drinks. Keep the section when paging or opening the menu.

To populate the section picker, call `GET /food/restaurants/sections` with the same market, area, search term and price filters as the restaurant list, including any delivery fee or delivered-total cap. It returns alphabetical entries such as `{"section":"Drinks","restaurantCount":3,"minTotalWithDelivery":"3500","currency":"TZS"}` in `items`. Each open restaurant counts once per section with eligible dishes. Counts cover all sections and all result pages. The minimum is the delivered price of one dish at the first restaurant you would see with that section and `sort=total_asc`. It includes the current delivery fee and uses the currency shown in the entry. Selecting a label and passing it as `section` on the restaurant list retrieves the corresponding restaurants.

Use `minPrice` and `maxPrice` on either public list to filter by the price of one dish in the restaurant's currency, before delivery fees. Both bounds are inclusive and optional. Supply nonnegative decimal amounts with up to four fractional digits. For example, `?market=TZ&area=Mikocheni&q=pilau&maxPrice=10000` finds a restaurant if it offers a matching dish within the budget, or if its name matches and it offers any dish within the budget. Keep the same price bounds when requesting the next page.

On the public menu, add `sort=price_asc` to show the lowest-priced dishes first. Equal prices use ascending dish ID. To continue, pass the returned `nextCursor` as `after` with the same sort and filters. The default `sort=newest` uses a numeric `before` cursor.

On the restaurant list, use `sort=total_asc` to compare the cost of one dish delivered. For example, `q=pilau&sort=total_asc` orders restaurants by their cheapest matching pilau plus delivery. When only the restaurant name matches, its cheapest available dish within the price filters determines its position. Equal totals use ascending restaurant ID. Pass `nextCursor` as `after` with the same sort and filters to continue. Each page reflects current prices and fees.

On the restaurant list, `maxDeliveryFee` sets an inclusive cap on the current delivery fee in the market currency. Use a nonnegative decimal with up to four fractional digits. Combine it with dish filters, for example `q=pilau&maxPrice=10000&maxDeliveryFee=2000`, and keep the same limits on subsequent pages.

Each public restaurant list item includes `matchingDish` with the ID, name, section and unit price of the lowest-priced available dish that meets the current search and price filters. Equal prices use the lowest dish ID. With no filters, this is the restaurant's cheapest available dish. When only the restaurant name matches the search, `matchingDish` is `null`. The dish price uses the restaurant's currency and the delivery fee is listed separately.

For a restaurant-name-only match, `fallbackDish` contains the cheapest available dish within the price filters, including its `totalWithDelivery`. Its ID opens the public dish detail, and its total determines the restaurant's position under `sort=total_asc`. For example, a search for “Pilau” may find “Pilau House” and return vegetables as the fallback dish. Clients can label this as a menu suggestion. When `matchingDish` is present, `fallbackDish` is `null`.

Restaurant search results (`matchingDish`), public menu entries (`items`) and dish details (`item`) each expose `totalWithDelivery` on the dish. This decimal string includes one unit plus the restaurant's current delivery fee. For example, a dish priced at `"1200"` with a fee of `"2500"` has a total of `"3700"`. For multiple dishes or quantities, request a basket quote so delivery is charged once.

Use `maxTotalWithDelivery` on the restaurant list, public menu and menu sections to cap the total for one dish plus delivery. For example, `q=pilau&maxTotalWithDelivery=10000` includes a TZS 8,000 pilau with a TZS 2,000 delivery fee. Pass the same cap when opening a menu, counting its sections and loading subsequent pages. Each request uses the current fee and applies any dish price limits as well. On the restaurant list, a name match still requires an available dish within budget.

The restaurant menu sections endpoint returns alphabetically ordered `items`, such as `[{"section":"Drinks","count":3,"minTotalWithDelivery":"3700","currency":"TZS"}]`. Each entry gives the number of available dishes matching the filters and the cost of one unit of the cheapest matching dish plus the current delivery fee. Pass the menu's `q`, `minPrice`, `maxPrice` and `maxTotalWithDelivery` to count matching available dishes across all sections and pages. Sections appear when they have at least one match. Omit these filters to count all available dishes. Pass the exact returned label in the public menu's `section` query parameter. For example, `section=Drinks&maxPrice=5000&sort=price_asc` selects drinks within budget, cheapest first. Keep the section when loading more dishes.

To open a dish from a search result, use the restaurant ID and `matchingDish.id` on the menu item route. Pass the current delivery market and area. The response contains `restaurant` and `item`, with the same public fields as the menu. If the dish has sold out or the restaurant no longer serves that area, the route returns HTTP 404.

Example restaurant and dish request bodies

```json
{"name":"The Food Box","market":"TZ","area":"Mikocheni","deliveryFee":"2500","open":true}
```

```json
{"name":"Veggie bowl","section":"Mains","description":"Chickpeas and greens","price":"9000","available":true}
```

Use the numeric dish IDs from the public menu when requesting a quote. With dish 42 at TZS 9,000, this request returns a subtotal of `"18000"`, a delivery fee of `"2500"` and a total of `"20500"`.

```json
{"market":"TZ","area":"Mikocheni","items":[{"itemId":42,"quantity":2}]}
```

The API prices each quote from one consistent database snapshot. Each response includes the restaurant ID, currency, item IDs, names, quantities, unit prices, line totals, subtotal, delivery fee and total. Monetary amounts are decimal strings. Quote requests accept 1–30 distinct dishes from one restaurant and quantities of 1–99 per dish. At checkout, the buyer submits the quoted currency and total with the basket.

Public requests match the complete delivery area name case-insensitively and require an active market. By default, lists support `limit` and `before` and return `items` and `nextCursor` in descending ID order. A malformed basket returns HTTP 400. An unavailable restaurant or an unserved area returns HTTP 404 on menu and quote requests. Unavailable or mismatched dishes return HTTP 409.

For a dish availability conflict, the basket quote, reorder quote and new checkout return `code: "DISHES_UNAVAILABLE"` and `unavailableItemIds` in ascending order. Match those IDs to the basket or original receipt to show the affected dishes. The `availableItemsQuote` field prices the remaining quantities with the current delivery fee. It is `null` when all requested dishes are unavailable. Let the buyer review the revised basket and explicitly submit its items, currency and total to check out.

## Food order checkout

Sign in and open a member profile with `PUT /me` before placing an order. The following routes are relative to `/api/v1` and require a Firebase bearer token.

| Method and path | Purpose |
|---|---|
| `PUT /me/food/orders/:key` | Place an order using a buyer-generated UUID v4 |
| `GET /me/food/orders` | List the buyer's orders |
| `GET /me/food/orders/active` | Track the buyer's orders from placement through dispatch |
| `GET /me/food/orders/:id` | Read the buyer's receipt by numeric order ID |
| `POST /me/food/orders/:id/reorder-quote` | Price the buyer's original dishes and quantities for another checkout |
| `GET /me/food/incoming-orders` | List orders received by this restaurant owner across their restaurants |
| `GET /me/food/incoming-orders/summary` | Count the owner's orders by current fulfilment status |
| `GET /me/food/incoming-orders/kitchen` | Read confirmed and preparing orders with their dishes and quantities |
| `GET /me/food/incoming-orders/deliveries` | Follow dispatched orders that are still on the way |
| `GET /me/food/incoming-orders/:id` | Read an incoming receipt and delivery address |

Example checkout body for restaurant 7 and the TZS 20,500 quote above

```json
{
  "restaurantId": 7,
  "market": "TZ",
  "area": "Mikocheni",
  "deliveryAddress": "12 Market Street, front entrance",
  "items": [{"itemId": 42, "quantity": 2}],
  "currency": "TZS",
  "expectedTotal": "20500"
}
```

Generate one key per intended order. Retry a timed-out request with that same key and basket. A successful submission or replay returns HTTP 200 and the saved receipt. A different checkout using a previously committed key returns HTTP 409. Item order, area name capitalization and equivalent decimal representations do not affect replay.

For **Order again**, send the current delivery market and area, such as `{"market":"TZ","area":"Mikocheni"}`, to the reorder quote route. It returns the standard basket quote with current dish names, prices and delivery fee. An unavailable dish returns HTTP 409 for the whole basket. An inaccessible receipt, closed restaurant or unserved area returns HTTP 404. After the buyer reviews the quote, submit a fresh checkout key, the selected delivery address and the quoted items, currency and total to place the new order.

On a new submission the API rechecks market, service area, restaurant availability, dishes and prices. An unavailable restaurant returns HTTP 404. An unavailable dish returns HTTP 409 with `DISHES_UNAVAILABLE`. If the submitted currency or total differs from the current basket, checkout returns HTTP 409 with `code: "BASKET_PRICE_CHANGED"` and `currentQuote`. Show the buyer its item prices, subtotal, delivery fee, currency and total. Once the buyer accepts, retry the same checkout key using `currentQuote.currency` for `currency` and `currentQuote.total` for `expectedTotal`. The API checks prices again on submission.

The receipt records the restaurant name, delivery address, dish names, quantities, unit prices, line totals, delivery fee, subtotal and total as they stood at checkout. Later edits or removal of the catalog preserve these values. The initial status is `PLACED`. The merchant can now confirm or reject the order. Payment collection is a separate step. Both list routes use `limit`, `before` and `nextCursor`. Delivery addresses appear only in participant receipt details. An unrelated member requesting a receipt receives HTTP 404.

Both order lists accept optional `status` and `restaurantId` filters, individually or together. For example, `GET /me/food/incoming-orders?restaurantId=7&status=PLACED` lists orders awaiting a decision at restaurant 7. A buyer can use `GET /me/food/orders?status=OUT_FOR_DELIVERY` to find orders on the way. Use one status from the tracking table below and keep the same filters when passing `nextCursor` as `before`. Filtering by restaurant also works after its catalog has been removed.

Use `GET /me/food/incoming-orders/summary?restaurantId=7` for one restaurant, or omit `restaurantId` for all restaurants owned by the signed-in merchant. The response includes `total` across all dates, `active` for orders still in progress, and `byStatus` with a count for every status, including zeros. Each order counts once under its current status. Delivered and rejected orders contribute only to their status counts and the overall total.

The kitchen queue lists tickets in ascending order ID, with optional `restaurantId` and `limit` (1–50, default 20). Each ticket's `items` contains the dish ID, name and quantity saved at checkout. Use `allowedNextStatuses` to start preparing or dispatch an order. Dispatched orders leave the queue. To continue, send `nextCursor` as `after` with the same restaurant filter. Refresh from the first page to pick up older orders that have since been confirmed.

The deliveries list shows the owner's `OUT_FOR_DELIVERY` orders in dispatch event order, earliest first. Each row includes the order ID, restaurant, area and UTC `dispatchedAt` time from tracking. Open the incoming receipt by order ID for the delivery address. Use `restaurantId` to select one restaurant and `limit` to set the page size (1–50, default 20). Pass the returned `nextCursor` as `after` with the same restaurant filter. Marking an order `DELIVERED` removes it from this list.

### TZS sandbox payment

To exercise payment after checkout, set `FOOD_PAYMENT_SANDBOX=true` in the root `.env` and recreate the API service. The routes run in development with the Firebase Auth Emulator and use a local simulator. All three calls use the buyer's bearer token and the numeric ID on the order receipt. Send an empty body for each PUT.

| Method and path relative to `/api/v1` | Result |
|---|---|
| `PUT /me/food/orders/:id/sandbox-payment` | Start a pending simulation at the stored checkout total in TZS |
| `PUT /me/food/orders/:id/sandbox-payment/confirmation` | Simulate successful payment for the pending reference |
| `GET /me/food/orders/:id/sandbox-payment` | Retrieve the simulation status, reference, amount, currency and timestamps |

Each order has one sandbox reference. Repeating either PUT returns the existing result, including after a lost response. Starting or confirming a new payment requires an active order. A pending simulation becomes `VOID` when the order is rejected or delivered. A premature confirmation returns HTTP 404, and confirming a void payment returns HTTP 409. The simulation records `mode: "sandbox"` separately from order fulfilment. Actual collection and provider verification require a payment provider integration. To expose the simulator on the Flutter order receipt, run Flutter with `--dart-define=FOOD_PAYMENT_SANDBOX=true` against the enabled development API.

With a disposable local API, seeded Tanzania market, Auth Emulator, Redis and the notification worker running, enable the payment sandbox and run the checkout UI test from `apps/connect`.

```sh
flutter test --dart-define=FOOD_PAYMENT_SANDBOX=true test/live/food_checkout.dart
```

The test creates a buyer, a seller and one sandbox order. It checks that each participant can open the other's message from a delivered notification. Use `API_BASE_URL` and `AUTH_EMULATOR_URL` Dart defines when the services use different addresses.

## Food order conversations

The buyer and the restaurant owner can open a private conversation from the order receipt using its numeric order ID. Each order has its own history and appears in the shared Messages inbox after the first message. The restaurant name comes from the receipt, so a later rename or catalog removal preserves the original context. An order placed by the restaurant owner has no second participant and its chat routes return HTTP 404.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `GET /me/food/conversations/:orderId` | Read the current order status, restaurant name, viewer role, other member and messages |
| `PUT /me/food/conversations/:orderId/messages/:key` | Send a message such as `{"text":"Please ring the bell when you arrive."}` |
| `PUT /me/food/conversations/:orderId/read/:messageId` | Mark incoming messages through the displayed message as read (HTTP 204) |

Use a Firebase bearer token and a new UUID v4 key for each message of up to 2,000 characters. A matching retry returns the saved message. Changing the text with the same key in that order returns HTTP 409. History defaults to newest first. Use `before` for older messages or `after` to poll for newer messages in ascending order. Both accept `limit` (1–50, default 20) and return `nextCursor`.

Participants can follow up after delivery or rejection. A block in either direction stops new sends with HTTP 403. Each participant can still read their history and retry an already saved message. The conversation response includes `viewerRole` (`BUYER` or `MERCHANT`) so the client can open the corresponding receipt.

## Food order tracking

Use `GET /api/v1/me/food/orders/active` to show all of the buyer's in-progress orders, newest order ID first. Each summary includes `status` and the UTC `statusChangedAt` from its latest tracking event. Delivered and rejected orders leave this view and remain in order history. Optionally select a restaurant with `restaurantId`. Use `limit` (1–50, default 20) and pass `nextCursor` as `before` with the same restaurant filter to continue.

The buyer can follow an order using `GET /api/v1/me/food/orders/:id/tracking`. The restaurant owner can read the same timeline using `GET /api/v1/me/food/incoming-orders/:id/tracking`. The response includes `orderId`, current `status` and a chronological `history` array. Each event has a `status` and a UTC `occurredAt` timestamp. The first event uses the original checkout time, including for orders placed before tracking was introduced.

The restaurant owner sends the target status to `PUT /api/v1/me/food/incoming-orders/:id/status`. For example, send `{"status":"CONFIRMED"}` to accept a placed order. The owner reports dispatch and delivery on behalf of the restaurant.

On the merchant's incoming order routes, each list item, receipt, tracking timeline and successful status update includes `allowedNextStatuses`. Use these values for the fulfilment controls. A newly placed order offers `["CONFIRMED","REJECTED"]`. Delivered and rejected orders return an empty array. If another device advances the order first and a write returns HTTP 409, fetch the tracking timeline to refresh the available actions.

| Current status | Allowed next status |
|---|---|
| `PLACED` | `CONFIRMED` or `REJECTED` |
| `CONFIRMED` | `PREPARING` |
| `PREPARING` | `OUT_FOR_DELIVERY` |
| `OUT_FOR_DELIVERY` | `DELIVERED` |

`REJECTED` and `DELIVERED` are final. A successful update returns HTTP 200 with the timeline. Retrying the current merchant status returns the same timeline. If the order has advanced since the request, a stale or skipped transition returns HTTP 409. Read the timeline again to see the committed state. An invalid target returns HTTP 400, a missing token returns HTTP 401 and an authenticated caller outside the specified participant role receives HTTP 404.

## Order notifications

The restaurant owner receives a `FOOD_ORDER_PLACED` inbox entry for each new order. The buyer receives a `FOOD_ORDER_STATUS_CHANGED` entry for each committed fulfilment transition. Use the order ID to open the incoming order or buyer receipt respectively.

| Method and path | Purpose |
|---|---|
| `GET /api/v1/me/notifications` | List your inbox in descending notification ID order |
| `GET /api/v1/me/notifications?unread=true` | List only your unread entries |
| `PUT /api/v1/me/notifications/:id/read` | Mark one of your entries as read and return HTTP 204 |
| `PUT /api/v1/me/notifications/:readThroughId/read-through` | Mark all notifications delivered through the displayed inbox snapshot as read (HTTP 204) |

All notification routes require a Firebase bearer token. For **Mark all read**, use the `readThroughId` returned by the inbox response the member is viewing. It identifies the last delivery across all pages and filters in that snapshot. An empty inbox returns `null`. A delayed notification stays unread if it arrives after the snapshot, even if it has a smaller ID. Reusing the same boundary preserves later arrivals and earlier read timestamps. The bell and conversation read states are independent.

List responses also include `items`, `nextCursor` and `unreadCount`. The count covers the whole member inbox. Use `limit` and `before` for pagination. Each entry contains `id`, `type`, `createdAt` and `readAt` (initially null). Food order placement and status entries also include `orderId` and the order `status` at the time of the event. Marking an entry as read again preserves the first timestamp. An unknown ID or an entry belonging to another member returns HTTP 404.

To reproduce the delivery-order regression test, run `node --require ./env.cjs --test test/database/notification-delivery.test.cjs` from `apps/api` against a disposable database shared with the API and worker. The test holds an older notification in an open transaction while a later one is delivered, then checks both through the HTTP inbox.

### Message notifications

A new chat message creates one in-app notification for its recipient. Each entry includes the `messageId` and the identifier needed to open its conversation. The conversation endpoint returns the message text to a participant.

| Type | Conversation to open (relative to `/api/v1`) |
|---|---|
| `FRIENDS_MESSAGE_RECEIVED` | `GET /me/connect/conversations/:memberId` using the sender’s public member ID |
| `ASSET_MESSAGE_RECEIVED` | `GET /me/assets/conversations/:conversationId` |
| `FOOD_MESSAGE_RECEIVED` | `GET /me/food/conversations/:orderId` |
| `SERVICE_MESSAGE_RECEIVED` | `GET /me/services/conversations/:requestId` |

Marking a notification read updates the bell count. Use the conversation’s read endpoint when the recipient views the messages. Message retries preserve the original notification and its read state. The worker can deliver pending entries after a restart.

Friends, asset and food message notifications begin with new sends on the updated API after migration `202612020022_chat_notifications`. Existing chat history, notification IDs, read timestamps and pending deliveries carry forward.

### Service notifications

Order, service and chat notifications share the same inbox, unread count and pagination cursor. Each service entry identifies the `requestId`. The recipient can use it to open the request conversation. Text, work summaries and review comments are available from the corresponding detail routes.

| Type | Recipient | Additional field |
|---|---|---|
| `SERVICE_REQUEST_RECEIVED` | Receiving provider | — |
| `SERVICE_MESSAGE_RECEIVED` | The other participant in the conversation | `messageId` |
| `SERVICE_VISIT_PROPOSED` | Participant asked to consider the proposed time | `revision` |
| `SERVICE_VISIT_CONFIRMED` | Participant whose proposed time was accepted | `revision` |
| `SERVICE_COMPLETED` | Customer who can now review the visit | — |
| `SERVICE_REVIEW_RECEIVED` | Reviewed provider | `reviewId` |

Each new action creates a pending notification in the same PostgreSQL transaction. The worker polls pending IDs in batches of up to 100 and uses BullMQ to mark them delivered. Delivered entries appear in the recipient's inbox. Pending entries survive Redis or worker downtime. Repeating a saved action or a delivery job preserves a single notification and its read state.

When upgrading an installation with the food-only inbox, stop the old API and notification worker, apply migration `202612020014_member_notifications`, then start the updated API and worker. The migration preserves food notification IDs, read timestamps and pending deliveries. Service notifications start with new actions, including actions on existing requests.

## Service providers and job requests

Each member can manage one provider profile in one market, with one category, multiple named service areas and a starting price for each service. A customer can browse as a guest, then sign in to submit a job request. All paths below are relative to `/api/v1`. Member routes require a Firebase bearer token. Open the member profile with `PUT /me` before creating a provider profile or submitting a job.

| Method and path | Purpose |
|---|---|
| `GET /services/providers?market=TZ&area=Mikocheni&category=TECHNICIAN` | Browse available providers and their lowest starting price |
| `GET /services/providers/:id?market=TZ&area=Mikocheni` | Read the provider's coverage, individual service keys and starting prices |
| `GET /me/services/provider` | Read your provider profile, including availability |
| `PUT /me/services/provider` | Create or replace your profile, coverage and service options |
| `PUT /me/services/requests/:key` | Submit a job request using a customer-generated UUID v4 |
| `GET /me/services/requests` | List the requests you submitted |
| `GET /me/services/requests/:id` | Read your customer receipt |
| `GET /me/services/incoming-requests` | List the requests addressed to your provider profile |
| `GET /me/services/incoming-requests/:id` | Read an incoming request and its job details |

Send the full provider profile on each save. Use stable UUID v4 keys for service options. Omitted options and areas are removed together when the update commits. Supply 1–30 distinct areas and 1–30 service options. Set `available` to `false` to pause discovery and new requests. The API assigns the active market's currency. The profile keeps its original market and currency.

```json
{
  "market": "TZ",
  "name": "Brightline Home Tech",
  "description": "Home Wi-Fi installation and troubleshooting",
  "category": "TECHNICIAN",
  "available": true,
  "areas": ["Mikocheni", "Msasani"],
  "services": [{"key": "93205876-ca74-4d13-b079-bc6949fe3fcd", "name": "Wi-Fi setup", "startingPrice": "45000"}]
}
```

Public routes require an active market and match a complete area name case-insensitively. The category filter is optional and accepts `PLUMBER`, `ELECTRICIAN`, `CARPENTER`, `CLEANING`, `TECHNICIAN`, `PAINTER`, `MOVING` or `OTHER`. List routes return `items` and `nextCursor` in descending ID order. Pass a non-null cursor as `before` with the original filters. Page size defaults to 20 and accepts `limit` from 1 to 50.

For example, a customer who selected Wi-Fi setup from provider 7 can submit this body. The optional preferred time is a free-text scheduling preference. The optional budget is in the displayed currency. All amounts use nonnegative decimal strings with up to four fractional digits.

```json
{
  "providerId": 7,
  "serviceKey": "93205876-ca74-4d13-b079-bc6949fe3fcd",
  "market": "TZ",
  "area": "Mikocheni",
  "currency": "TZS",
  "expectedStartingPrice": "45000",
  "title": "Set up home Wi-Fi",
  "description": "Install the router and check the signal in the back room.",
  "preferredTime": "Saturday morning",
  "budget": "50000"
}
```

A successful submission returns HTTP 200 and a receipt with status `RECEIVED`. The receipt preserves the submitted details, provider and service names, area, currency and starting price at submission. Repeating the same request with the same key returns that receipt even after a catalog edit. A different request using that key returns HTTP 409. A removed option, a changed starting price or a currency mismatch also returns HTTP 409. Refresh the provider details before submitting again. An unavailable provider or an area outside coverage returns HTTP 404.

Only the customer and the receiving provider can read the receipt using their respective routes. An unrelated member receives HTTP 404. Malformed input returns HTTP 400, missing credentials return HTTP 401, and submitting a request to your own provider profile returns HTTP 409.

To find jobs awaiting a first visit proposal, use `GET /me/services/incoming-requests?status=RECEIVED`. Each summary includes the customer's original `preferredTime`, or `null` if none was supplied. The submitted and incoming request lists both accept one optional `status` value from `RECEIVED`, `AWAITING_CUSTOMER`, `AWAITING_PROVIDER`, `VISIT_CONFIRMED` and `COMPLETED`. Omit it to see all stages. Results use descending request ID order. Keep the same status and pass `nextCursor` as `before` to continue.

### Conversations about a service request

The customer and receiving provider can open a conversation using the numeric ID from either receipt. This also works for existing requests and for a provider who has paused new work. Each conversation includes the original job description and preferred time, even before the first reply.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `GET /me/services/conversations/:id` | Open the job summary and newest messages |
| `GET /me/services/conversations/:id?before=42&limit=20` | Load older messages, newest first |
| `GET /me/services/conversations/:id?after=42&limit=20` | Fetch newer replies, oldest first |
| `PUT /me/services/conversations/:id/messages/:key` | Send a text message using a sender-generated UUID v4 |

Send a JSON body such as `{"text":"I can come on Saturday at 10 am. Does that work for you?"}`. The API trims the text and accepts 1–2,000 characters. HTTP 200 returns the message ID, text, UTC creation time and sender role (`CUSTOMER` or `PROVIDER`). Retrying the same text and key in the same conversation returns the original message. Reusing that key for different text returns HTTP 409.

A read returns `request`, `viewerRole`, `items` and `nextCursor`. Use one cursor direction per call. A non-null cursor continues in the same direction. For new replies, poll with `after` set to the highest message ID already received, or `0` for an empty conversation. Page size defaults to 20, with a maximum of 50.

Both routes require a Firebase bearer token. An unrelated member or an unknown request receives HTTP 404. Invalid text, keys or cursors return HTTP 400. Each member can send 30 new messages per rolling minute across Friends, service, asset and food conversations. Further sends return HTTP 429 until capacity is available. Retries of saved messages return their original response.

### Scheduling a service visit

Open the service conversation to see the current appointment proposal alongside the job details. The `request.visitProposals` array contains the latest proposal first and the previous one when present. Requests with no proposal return an empty array, including requests created before scheduling was introduced. The customer and provider receipts and lists also show the current request status.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `GET /me/services/visits/upcoming` | List your upcoming confirmed appointments as a customer or provider |
| `GET /me/services/visits/pending` | List current appointment proposals awaiting your response |
| `PUT /me/services/conversations/:id/visit-proposals/:revision` | Propose a visit or suggest a different time |
| `PUT /me/services/conversations/:id/visit-proposals/:revision/confirmation` | Accept that revision and optionally send a confirmation note |

The upcoming list orders confirmed visits by start time, then by request ID for simultaneous appointments. Each item includes the confirmed revision, UTC start, service location time zone, area, job title, service name, provider name and your role. The `member` field identifies the other participant by public ID and display name. Use `requestId` to open the conversation. Each page includes only appointments whose start is still in the future. Pass `nextCursor` as `after` to continue. The default page size is 20 and `limit` accepts 1–50.

The pending list shows one revision per request, with the proposal note, start time, time zone and other participant. It moves to the other participant when you counter and leaves the list when confirmed. A block in either direction hides the entry while contact is paused. Check `canConfirm` before offering confirmation. Once the proposed start has passed, the entry stays visible so you can suggest another time. Use the item's `revision` to confirm or the next revision number to counter. Requests appear in descending request ID order. Pass `nextCursor` as `before` to continue, with a `limit` of 1–50 (default 20).

The provider creates revision `1`. Supply a future UTC instant (`YYYY-MM-DDTHH:mm:ssZ` or with three fractional digits) and the IANA time zone of the service location. For example, the following proposal represents 10:00 am in Dar es Salaam. Format `startsAt` in the returned `timeZone` when displaying the appointment.

```json
{"startsAt":"2030-12-07T07:00:00Z","timeZone":"Africa/Dar_es_Salaam","note":"I can come on Saturday morning."}
```

The request becomes `AWAITING_CUSTOMER`. Either participant can suggest a new time using the next revision number and the original service time zone. A customer proposal sets the request to `AWAITING_PROVIDER`. To accept, the other participant sends `{}` or a note such as `{"note":"See you then."}` to the confirmation route for the current revision. Success returns the proposal with `confirmedAt` and `confirmationNote`, and the request becomes `VISIT_CONFIRMED`. Both note fields are optional and accept up to 500 characters each.

Both writes return HTTP 200 on success. Retry the same revision and values after a timeout. A changed payload for a used revision, a stale confirmation, self-confirmation or a past visit time returns HTTP 409. Reload the conversation after a conflict. Once confirmed, the agreed time is final for that request. Malformed timestamps and unknown time zones return HTTP 400. Both routes require a Firebase bearer token and return HTTP 404 to a member outside the request.

### Completing and reviewing a service visit

The receiving provider can mark a confirmed visit complete once its scheduled start has passed. The customer can then rate the finished work. Both participants can reopen the receipt or conversation to read `completedAt`, `workSummary` and `review`. These fields are initially null. The request status becomes `COMPLETED` when the provider saves the summary.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `PUT /me/services/incoming-requests/:id/completion` | Save the provider's work summary |
| `PUT /me/services/requests/:id/review` | Publish the customer's rating and optional comment |
| `GET /services/providers/:id/reviews?market=TZ&area=Mikocheni&rating=4` | Read recent feedback and the provider's rating distribution |
| `GET /services/providers/:id/reviews/:reviewId?market=TZ&area=Mikocheni` | Open one published review |

Send `{"workSummary":"Installed the router and checked the signal."}` for completion. The summary accepts 1–2,000 characters and is visible to the participants. To publish a review, send `{"rating":4,"comment":"The new signal reaches the back room."}`. The rating must be a whole number from 1 to 5. Omit the comment or set it to null for a rating alone. A supplied comment accepts up to 1,000 characters. The public entry shows the customer's display name, service name, submission time, stars and comment.

Both writes require a bearer token and return HTTP 200 on success. Each visit accepts one completion and one review. Retrying identical values returns the saved record. Changing a saved submission or submitting before the required stage returns HTTP 409. An unrelated member or a caller using the other participant's route receives HTTP 404.

Public reviews follow the provider profile's market, availability and coverage rules. The optional `rating` filter selects reviews with that many stars. Use `limit` and `before` to page through reviews in descending review ID order. Provider cards, public profiles and review lists include `ratings.count`, `ratings.average` (rounded to one decimal place) and `ratings.distribution` (counts from one through five stars). These totals include every review for the provider across pages and rating filters. An unrated provider has a null average and zero counts.

## Connect Friends discovery

Members can create a separate Friends profile and choose who can discover it by selecting a market and a named area. Saving a profile with `discoverable: false` keeps it private. A member enters Friends discovery by setting this flag to `true`. Existing marketplace accounts start without a Friends profile. All routes below require a Firebase bearer token and use paths relative to `/api/v1`.

| Method and path | Purpose |
|---|---|
| `PUT /me/connect/friends-profile` | Create or replace your Friends profile |
| `GET /me/connect/friends-profile` | Read your saved fields and visibility |
| `DELETE /me/connect/friends-profile` | Remove your Friends profile and return HTTP 204 |
| `GET /connect/friends?interest=Design&limit=20` | Browse eligible members in your saved area |
| `GET /connect/friends/:memberId` | Open an eligible member's profile by their public UUID |

Open your marketplace profile with `PUT /me` first. A Friends profile save requires `market`, `area` and a boolean `discoverable`. Send the full profile on each save. Omitted optional fields are cleared. To pause discovery while keeping your details, send your saved values with `discoverable` set to `false`.

```json
{
  "market": "TZ",
  "area": "Mikocheni",
  "discoverable": true,
  "occupation": "Designer",
  "about": "I enjoy local community projects.",
  "interests": ["Design", "Travel"],
  "skills": ["Research"]
}
```

The optional `birthDate` accepts a calendar date in `YYYY-MM-DD` format. Supplying it shares age in completed years, calculated using the current UTC date. Only the owner response contains the birth date. Omit it or set it to null to clear the date and hide the age. Interests and skills each accept up to 12 distinct labels of up to 48 characters. Capitalization is preserved for display.

Both people must enable Friends discovery in the same active market and named area. Area and interest matching ignore case and match the whole name. The server reads the viewer's area from their saved profile. A block in either direction removes both members from each other's results and prevents opening the profile by UUID. A member's own profile is available from the owner route. Cards include the member ID, display name, market, area, occupation, optional age and interests. Opening a profile adds the about text and skills.

Lists return `items` and `nextCursor`. Pass a non-null cursor in `before` with the same filter to continue. An ineligible viewer receives HTTP 403. A hidden, blocked, missing or out-of-area profile returns HTTP 404 to an eligible viewer. Invalid input returns HTTP 400. The marketplace account and its safety settings are independent of the Friends profile. Dating discovery is a separate product mode with market-specific eligibility requirements.

### Friends direct messages

From a Friends profile, use its public `memberId` to send the first message. The first successful send creates a conversation in each participant's Friends inbox. Replies use the same route. Every new send requires both participants to have visible Friends profiles in the same named area and active market. A block in either direction prevents new sends. Participants can still open their own history and mark incoming messages read after a block, move, or profile withdrawal.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `PUT /me/connect/conversations/:memberId/messages/:key` | Send `{"text":"Are you going to the design meetup?"}` |
| `GET /me/connect/conversations` | Page through your Friends inbox in descending order of latest message ID |
| `GET /me/connect/conversations?unread=true` | Show threads with unread incoming messages |
| `GET /me/connect/conversations/:memberId` | Read your conversation with this member |
| `PUT /me/connect/conversations/:memberId/read/:messageId` | Mark incoming messages through the displayed message ID as read (HTTP 204) |

Generate a UUID v4 key for each intended message. Repeating a key and trimmed text for the same sender and recipient returns the saved message. A different text using that key returns HTTP 409. Text accepts 1–2,000 characters. A successful send returns `id`, `text`, `createdAt` and `sentByMe`. The 30-message rolling limit is shared with service, asset and food conversations. A new send above the limit returns HTTP 429.

Each inbox item includes the other member's public ID and display name, the latest message preview, and your unread count for that conversation. Both list routes support `limit` and `before` with `nextCursor`. For new messages, poll a conversation with `after` set to the highest message ID already received. This returns newer items in ascending order. A read marker must identify a message in that conversation. Messages arriving above the marker remain unread.

All routes require a Firebase bearer token. An unavailable recipient, or a conversation the caller has never participated in, returns HTTP 404. Friends message unread counts are available through the Friends inbox.

### Asset listing conversations

A signed-in member with a profile can contact the owner from a published listing in an active market. Each buyer has a private conversation for each listing. The first message returns the `conversationId` used to open the chat from either participant's inbox.

With the local API, Tanzania market, Auth Emulator and notification worker running, run `flutter test test/live/listing_messages.dart` from `apps/connect` to check the buyer inquiry and the owner's reply.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `PUT /me/assets/listings/:listingId/messages/:key` | Ask the owner a question, for example `{"text":"Can I view the apartment on Friday?"}` |
| `PUT /me/assets/conversations/:conversationId/messages/:key` | Send a reply as the buyer or seller |
| `GET /me/assets/conversations/:conversationId` | Read the listing reference, original title, other member and message history |
| `PUT /me/assets/conversations/:conversationId/read/:messageId` | Mark incoming messages through the displayed message as read (HTTP 204) |

Use a fresh UUID v4 for each message of up to 2,000 characters. A matching retry returns the original message, including after withdrawal or deletion. Reusing a key with different text in the same conversation returns HTTP 409. History defaults to newest first. Use `before` for older messages or `after` for ascending updates, starting at `after=0`. Both directions support `limit` and return `nextCursor`.

Blocking either participant, withdrawing or deleting the listing, or deactivating its market closes the conversation to new messages while that condition holds. Both participants retain access to their history.

## Messages inbox

`GET /api/v1/me/messages` lists your Friends chats, service requests, asset listing conversations and food order conversations that have at least one text message. A direct chat with a provider and two jobs with that same provider appear as three distinct threads. Use a Firebase bearer token on every route below.

| Method and path (relative to `/api/v1`) | Purpose |
|---|---|
| `GET /me/messages?folder=all` | Show active threads, most recent message first |
| `GET /me/messages?folder=unread` | Show active threads with incoming unread messages |
| `GET /me/messages?folder=archive` | Show threads you archived |
| `GET /me/messages/marketplace/unread-count` | Get the signed-in member’s count of unarchived listing, food and service conversations with unread incoming messages as `unreadThreads` |
| `GET /me/messages?kind=FOOD&folder=unread` | Show food order conversations with incoming unread messages |
| `GET /me/messages?memberId=<uuid>` | Find your conversations with one member across Friends, services, listings and food orders |
| `GET /me/messages?orderId=42` | Find the conversation for food order 42 |
| `GET /me/messages?requestId=17` | Find the conversation for service request 17 |
| `GET /me/messages?listingId=23` | Find inquiries about asset listing 23 |
| `GET /me/messages?q=Brightline&limit=10` | Search message text, participant display names, service names, provider names, listing titles and restaurant names in the selected folder |
| `PUT /me/messages/:kind/:messageId/archive` | Send `{"archived":true}` to archive or `{"archived":false}` to restore (HTTP 204) |
| `PUT /me/services/conversations/:id/read/:messageId` | Mark incoming service messages through a displayed message as read (HTTP 204) |

Each item includes `kind` (`FRIENDS`, `SERVICE`, `ASSET` or `FOOD`), the other member's public ID and display name, `latestMessage`, `unreadCount` and `archived`. A service item also includes `requestId`, `serviceName` and `providerName`. A food item includes `orderId` and `restaurantName`. Open the order conversation by `orderId`. An asset item includes `conversationId`, `listingId` and `listingTitle`. Open its history by `conversationId`. Open a Friends conversation by `member.memberId` or a service conversation by `requestId`. The response's `unreadThreads` badge counts unarchived threads with unread incoming messages across the entire inbox, even when a search returns an empty page.

Use the other person's public UUID (`member.memberId` on an inbox item) for `memberId`. You can combine it with `folder`, `q` and one of the numeric filters. For example, a seller can use `?listingId=23&memberId=<buyer-uuid>` to find that buyer's inquiry.

To show one type of conversation, pass its uppercase `kind` value (`FRIENDS`, `SERVICE`, `ASSET` or `FOOD`). Use `kind=MARKETPLACE` to combine service, asset and food conversations in one paginated feed. Omit `kind` to include all types. The filter works with the existing folder, search, member and context filters.

Supply at most one of `orderId`, `requestId` or `listingId`, using a positive integer. Each filter works with `folder` and `q`. Sellers can page through separate conversations with each buyer on a listing. Buyers see only their own inquiry. Participants can still find their conversations by listing ID after the seller removes the listing. An empty `items` array means the selected folder contains no matching conversation visible to you.

The default folder is `all`. Search matches a case-insensitive literal substring anywhere in the conversation, including earlier messages from either participant. Each matching thread appears once and shows its latest message. Use the returned `nextCursor` as `before` with the same filters. Ordering uses the latest message's UTC timestamp, source and message ID for deterministic ties. Page sizes range from 1 to 50 (default 20).

When message text matches, the inbox item includes `matchedMessageId` for the newest matching message in that conversation. Open the corresponding history route with `?from=<matchedMessageId>`. For example, `GET /me/services/conversations/42?from=18&limit=10` returns up to ten messages in request 42 starting with ID 18 or the next higher ID, in ascending order. To continue forward, pass the history response’s `nextCursor` as `after`. To load earlier context, use `before=<matchedMessageId>`. Use one of `from`, `before` or `after` per request. When only a name or title matches, open the conversation at its latest message.

To find individual messages within a Friends, service, asset or food conversation, add `q` to its history route. For example, `GET /me/services/conversations/42?q=Saturday&limit=10` returns the newest ten matching messages in request 42. The search accepts 1–120 characters after trimming and treats punctuation literally. Keep the same query and pass `nextCursor` as `before` for older matches, or as `after` when reading forward with `from` or `after`. To open the surrounding conversation, request its history with `from=<messageId>` and omit `q`. Searching preserves the viewer’s read position.

For archive writes, use lowercase `friends`, `service`, `asset` or `food` and the `latestMessage.id` from the displayed item. Archiving affects only your view and preserves unread state. A newer incoming or outgoing message returns the conversation to the active inbox. Retrying an older archive action cannot hide that new activity. An unrelated member's message returns HTTP 404. The original Friends inbox route retains its full Friends-only listing.

A thread with incoming unread messages includes `firstUnreadMessageId` in every inbox folder where it appears. To resume reading, open its history with `?from=<firstUnreadMessageId>`. The first page starts at the oldest incoming message still unread by the viewer. Use the last displayed ID to mark progress, then fetch the inbox again to get the next unread position.

Reading a preview leaves the unread count unchanged. Mark messages read through the highest message actually displayed using the read route for the corresponding conversation type. Newer messages remain unread. Service read tracking begins with messages created after migration `202612020018_messages_inbox`. Earlier service messages remain available as history and add zero to the badge. Existing Friends read markers carry forward.

## Member safety and moderation

Use the public UUID `memberId` to identify a profile when reporting or blocking. `PUT /me` returns your own ID. Listing owners, restaurant owners and service provider profiles expose the owner's ID. A service conversation includes `otherMemberId` for the person across the conversation. A food receipt includes both `buyer.memberId` and `merchant.memberId`. Existing profiles receive their IDs during migration.

| Member route (relative to `/api/v1`) | Purpose |
|---|---|
| `PUT /me/blocks/:memberId` | Block a member and return the block entry |
| `GET /me/blocks` | List the profiles you blocked, with `limit` and `before` |
| `DELETE /me/blocks/:memberId` | Remove your block and return HTTP 204 |
| `PUT /me/reports/:key` | Submit a private report using one client-generated UUID v4 per report |

Open your profile before submitting. A report accepts one of `FAKE_PROFILE`, `HARASSMENT`, `SCAM` or `INAPPROPRIATE_CONTENT`, optional details of up to 1,000 characters and an optional `blockAlso` flag (default false).

```json
{
  "memberId": "93205876-ca74-4d13-b079-bc6949fe3fcd",
  "reason": "HARASSMENT",
  "details": "Repeated unwanted messages.",
  "blockAlso": true
}
```

The receipt contains the report ID and submission time. The report and optional block commit together. The reported person receives no report notification. Retrying the same payload and key returns the receipt, even after you unblock the member. A changed payload for the same key returns HTTP 409. A member can file five new reports in a rolling 24-hour period. Further submissions return HTTP 429. Self-reporting and self-blocking return HTTP 400.

A block in either direction stops new food orders, service requests, messages, visit proposals, confirmations and private completion summaries between the two members. These writes return HTTP 403 with a generic contact-unavailable message. Existing receipts and conversation history stay accessible to their participants. Previously committed writes can be retried, and existing food orders can progress through fulfilment. A customer can still publish one review of completed work. The review generates no inbox notification while either member has a block in place. Each member controls their own block.

### Reviewing reports

Moderator routes require a verified Firebase ID token and moderator access. The API uses the existing Firebase `moderator: true` claim until an administrator explicitly grants or withdraws moderator access in ConnectApp. Members can view their own submission receipts. Moderators can inspect and decide reports about other members, excluding cases in which they are the reporter or the reported person.

| Moderator route | Purpose |
|---|---|
| `GET /api/v1/moderation/reports` | Page through open cases. Use `status=RESOLVED` or `status=DISMISSED` for closed cases |
| `GET /api/v1/moderation/reports/:id` | Read the reason, private details and decision |
| `PUT /api/v1/moderation/reports/:id/decision` | Close the report with `{"status":"RESOLVED","note":"Reviewed the report."}` or `DISMISSED` |

The decision note accepts 1–1,000 characters. The database records the reviewer, decision and timestamp alongside the original report. The same moderator can retry an identical decision. A conflicting decision returns HTTP 409. Closing a report records its disposition. Account sanctions require a separate action.

### Platform administration

Set `ADMIN_FIREBASE_UIDS` in the server environment to the comma-separated Firebase UIDs of your designated administrators and restart the API. The default is empty. Use the Firebase UID of a verified account, distinct from its public ConnectApp member ID. Administrator access and report moderation are independent permissions. Business activities such as selling, providing services and operating a restaurant use the same member account.

| Method and path under `/api/v1` | Purpose |
| --- | --- |
| `GET /me/access` | Return the signed-in member's effective `admin` and `moderator` flags. |
| `GET /admin/members/:memberId` | Look up a profile by its public UUID and inspect its suspension and moderator override. A null override means Firebase determines moderation access. |
| `PUT /admin/members/:memberId/moderator` | Send `{"enabled":true}` to grant access or `{"enabled":false}` to withdraw it. |
| `PUT /admin/members/:memberId/suspension` | Send `{"enabled":true}` to suspend access to member routes or `{"enabled":false}` to restore it. |
| `PUT /admin/markets/:code` | Activate a market with its two-letter country code, name and three-letter currency. For example, send `{"name":"Kenya","currency":"KES"}` to `/admin/markets/KE`. Subsequent calls must match the stored name and currency. |
| `GET /admin/audit` | Page through changes in descending ID order using `limit` and `before`. |

Changes to member access apply on the next authenticated request, including requests using an existing token. Administrator accounts are protected from changes through the member management endpoints. Suspension preserves existing listings, orders and history. Each state change and its audit entry commit together. An entry records the administrator UID, target member ID or market code, action, previous and new values, and timestamp. Repeating an identical update does not add a second entry.

## Run the Assets integration test

Use the local Firebase Auth Emulator and a development database with the seeded Tanzania market. The test creates a new demo account and listing on each run. The test file picker supplies a bundled JPEG. The test saves it with a draft, verifies that the owner can see the photo, checks that public search hides the draft, publishes the listing and opens the photo as a guest.

From `apps/connect`, run the test on a booted Android emulator. Replace `emulator-5554` with the ID shown by `flutter devices`.

```sh
flutter test integration_test/asset_marketplace_test.dart -d emulator-5554 \
  --dart-define=API_BASE_URL=http://10.0.2.2:3000 \
  --dart-define=AUTH_EMULATOR_URL=http://10.0.2.2:9099
```

For web, start a ChromeDriver compatible with your Chromium or Chrome installation using `chromedriver --port=4444`. With port 8080 free and the API configured for `WEB_ORIGIN=http://localhost:8080`, run the following from `apps/connect`. Set `--chrome-binary` to the browser executable if it is outside ChromeDriver's default search paths.

```sh
flutter drive -d web-server --web-hostname=localhost --web-port=8080 \
  --driver=test_driver/integration_test.dart \
  --target=integration_test/asset_marketplace_test.dart \
  --driver-port=4444 --browser-dimension=393x852@2 --no-web-resources-cdn
```

## Development scope

This slice supports email/password accounts. Phone and social sign-in, recovery, session restoration, location permissions and category discovery are subsequent slices. The UI flow PDF and TRD describe the planned product.
