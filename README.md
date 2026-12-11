# 🚌 Public Transport Fare Dispute Redressal System

[![Database](https://img.shields.io/badge/Database-MySQL%208.0.16%2B%20%7C%20MariaDB%2010.4%2B-blue.svg)](https://www.mysql.com/)
[![Environment](https://img.shields.io/badge/Environment-XAMPP%20(local)-orange.svg)](https://www.apachefriends.org/)
[![Production](https://img.shields.io/badge/Production-Railway-success.svg)](https://railway.app/)
[![Course](https://img.shields.io/badge/Course-CSE311L%20Database%20Systems%20Lab-red.svg)](https://ece.northsouth.edu/courses/cse-311/)
[![Section](https://img.shields.io/badge/Section-03%20%7C%20Team%2006-green.svg)]()
[![Status](https://img.shields.io/badge/Status-Live%20Deployment-success.svg)]()
[![Runtime validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/railway-runtime.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/railway-runtime.yml)
[![Database validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/database-schema.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/database-schema.yml)
[![GitHub Pages](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/pages.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/pages.yml)

A relational database system for approved public-transport fare lookup, passenger overcharge complaints, complaint tracking, administrator review, and transport data analytics.

<p align="center">
  <a href="https://fareline-production.up.railway.app/">
    <img src="https://img.shields.io/badge/OPEN%20THE%20LIVE%20FARELINE%20APP-LAUNCH%20NOW%20%E2%86%97-0C725E?style=for-the-badge&labelColor=102F2D" alt="Launch the live Fareline app" />
  </a>
  <a href="https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/">
    <img src="https://img.shields.io/badge/OPEN%20THE%20FARELINE%20OVERVIEW-VIEW%20SITE%20%E2%86%97-59636E?style=for-the-badge&labelColor=343A40" alt="Open the Fareline GitHub Pages overview" />
  </a>
</p>

---

## 🖥️ Working Web Interface

The project now includes **Fareline**, a responsive PHP/MySQL application built around the approved proposal and database schema.

- Passengers can create an account, look up current fares, file and edit their complaints, attach ticket photos, and track a case using its tracking number and filing email.
- The live application refreshes route, stop, ordered-stop, fare, bus, complaint, and review data every 30 seconds and when the browser tab becomes active. A submitted tracking result is also re-checked; the app pauses view refresh while any form is being edited or a dialog is open.
- Administrators can review complaints, preserve decision history, and create, view, update, and delete routes, route-stop sequences, stops, operators, buses, and fares.
- Complaint forms, tracking numbers, status updates, analytics, and fare rules use the MySQL database and existing database triggers/views. They are database-backed records.
- GitHub Pages publishes a database-backed read-only overview: the browser fetches route, stop, and fare rows from the production PHP API each time the page opens and refreshes the catalogue every 30 seconds while it remains open. The overview does not embed or fall back to a checked-in data snapshot. Sign in, fare lookup, complaint submission and tracking, evidence uploads, and administrator tools run on the live PHP/Apache/MySQL application on Railway.

### Verified live CRUD and production browser regression (11 December 2026)

The production Fareline Admin API completed a controlled BUS_OPERATOR CRUD run using a fresh authenticated Admin session and CSRF token. The temporary test operator was created (HTTP POST, returned ID 416), read back through the list endpoint, changed from Active to Suspended (PUT), read again with the changed status, deleted (DELETE), and confirmed absent on a final GET. The record was removed. A production SQL verification afterward still matched the baseline counts, including 50 BUS_OPERATOR rows.

This confirms live PHP/PDO/MySQL CRUD integration for the operator resource through the same API endpoints called by public/app.js. This focused API run is separate from the browser regression below. The rollback-based scripts/test-crud-all-tables.sql remains a separate ten-table test and was not run against production.

An earlier full production browser regression passed **54/54 checks**. It verified production page load and navigation; sign-in and registration UI (required phone, confirmation-password validation, password guidance, and show/hide controls on both forms); Admin Desk overview, review history and all six master-data CRUD resources (operators, routes, stops, buses, route stops and fares); passenger login, complaint create/edit, tracking, evidence upload/read/delete; administrator review submission and status synchronization; and the GitHub Pages overview with both account buttons routing to the correct Railway pages. That run reported zero JavaScript errors and zero API 5xx responses, and all temporary test records were removed. **This 54/54 result is from the earlier browser regression, not a rerun on the latest automatic-refresh commit.**

### Latest deployed revision and checks (12 December 2026)

The deployed application-code revision is [`06f2697`](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/commit/06f2697e3244885865561bdb04c3153017d9d0ea) - **Make admin complaints read-only and block duplicate emails**. Administrators can view passenger complaints and open Review from My cases, but cannot edit/delete passenger complaint details or evidence. Passenger registration normalizes email addresses and rejects an existing email, with the database unique constraint as the final concurrency guard. The deployed app bundle is cache-busted as `app.js?v=20261212-admin-readonly-unique-email-01`. The repository documentation also records the latest exact production database audit.

All three GitHub Actions workflows for this exact commit completed successfully:

| Workflow | Run | Result |
|---|---:|---|
| [Fareline runtime validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/railway-runtime.yml) | #39 | PASS |
| [Deploy static UI preview to GitHub Pages](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/pages.yml) | #94 | PASS |
| [Fareline database schema and sample-data validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/database-schema.yml) | #9 | PASS |

The database workflow imports the canonical SQL into a disposable MySQL 8.4 test database, checks the ten-table schema and fare coverage, and performs rollback-controlled CRUD tests across all ten tables. These are CI tests, not destructive operations on production. The runtime workflow validates the PHP/runtime and deployment contracts; the Pages workflow publishes the read-only overview shell.

Post-deployment checks on 12 December confirmed HTTP 200 for both health routes and the live routes, stops, fares, and route-stops API endpoints. The live catalogue returned 150 routes, 358 stops, and 2,672 route-stop links. A separate per-route active-fare audit fetched all 27,147 active fare rows and confirmed complete coverage of all 27,147 expected downstream stop pairs, with zero missing pairs and zero failed route requests. The API's default `/fares` response is a 150-row route-level overview; it is not the raw `FARE` table row count. Use SQL `COUNT(*)` for exact base-table counts.

### phpMyAdmin schema verification note

When querying `information_schema` in phpMyAdmin, `DATABASE()` means whichever schema is currently selected in the SQL context. If the active context is `information_schema`, a query filtered with `TABLE_SCHEMA = DATABASE()` can return zero even though `fare_dispute_db` contains the project tables. Check the active context with `SELECT DATABASE();`, or avoid ambiguity by using the explicit project schema name:

```sql
SELECT COUNT(*) AS total_base_tables
FROM information_schema.tables
WHERE table_schema = 'fare_dispute_db'
  AND table_type = 'BASE TABLE';

SELECT TABLE_NAME, INDEX_NAME, COLUMN_NAME, NON_UNIQUE
FROM information_schema.statistics
WHERE table_schema = 'fare_dispute_db'
  AND INDEX_NAME IN (
    'idx_complaint_status',
    'idx_complaint_passenger',
    'idx_complaint_bus',
    'idx_complaint_fare',
    'idx_fare_lookup',
    'idx_review_complaint'
  )
ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX;
```

The first query should return **10**. The canonical SQL defines the six named indexes listed in the second query, which should return their indexed columns when those indexes are present in the selected production database. The supplied phpMyAdmin output showed an empty result for a `DATABASE()`-filtered index query, so verify with the explicit schema filter before claiming the production index result. If the explicit query still returns no rows, investigate the live schema; **do not import the destructive canonical SQL into the existing production database**.

### Administrator and concurrent user access

- Open the live Railway application and select **Sign in**. Passengers and administrators use the same login form; after an Admin account signs in, **Admin desk** appears in the navigation. GitHub Pages shows the read-only catalogue overview; authentication and all interactive features open on Railway.
- Passenger registration requires a phone number, a matching confirmation password, and a password of 8 to 64 characters containing uppercase, lowercase, numeric and special characters. The accepted rules are shown beside the form. Eye/show-hide controls are available on both sign-in and sign-up password fields. Public passenger registration cannot create administrator accounts.
- To create an Admin account, first register the person through Fareline's normal sign-up form. A trusted MySQL database administrator then opens Railway phpMyAdmin, selects `fare_dispute_db`, and changes that account's existing `USER.role` from `Passenger` to `Admin` with a targeted UPDATE by email. Verify the account with SELECT, then have the new Admin sign out and sign in again. This uses the existing schema and PHP-hashed password; public registration cannot assign the Admin role. Do not promote an account that has already filed passenger complaints unless that role change is intentional.
- Separate users have independent login sessions and can use the app concurrently. A read-only SQL audit of the live Railway database on 12 December 2026 returned exact counts: 24 `USER` rows (1 Admin, 23 Passengers), 50 operators, 50 buses, 150 routes, 358 stops, 2,672 route-stop links, 27,247 `FARE` rows, 9 complaints, 0 evidence photos, and 5 review-history rows. Complaint statuses were 4 Pending, 3 Under Review, 1 Resolved, and 1 Rejected. All 24 users have non-NULL, non-blank phone values; case-insensitive duplicate email groups: 0. All 27,147 active downstream fare pairs are covered; missing pairs: 0. These are live counts at the audit time and can change with new registrations, complaints, and reviews. The eight original seeded complaint narratives and four original review remarks are labelled DEMO ONLY and are not verified passenger allegations. The additional case and review were added later as separate live test records and should not be presented as verified public allegations. This live database is distinct from the complete sample dataset produced by a fresh import of the canonical SQL file. Passenger emails ending in @gmail.com are demonstration login identifiers, not verified inboxes; sample phone numbers are not verified contact details.

### Run locally

1. Install XAMPP with MySQL/MariaDB and PHP 8.1+; start **MySQL** in the XAMPP Control Panel.
2. Run the single-file import from the repository root: `powershell -ExecutionPolicy Bypass -File scripts\import-database.ps1`. The helper imports **only `fare_dispute_redressal.sql`**, verifies the ten tables and all downstream fare pairs, and runs transactional INSERT, SELECT, UPDATE, and DELETE tests on all ten tables. It does not apply separate schema or population SQL files.
   If the target database already exists and you intentionally want to recreate it, add `-Force`; this drops and rebuilds that database from the canonical file.
3. From the repository directory, start the PHP server in PowerShell:

   ```powershell
   & "C:\xampp\php\php.exe" -S 127.0.0.1:8000 -t public
   ```

   Open [http://127.0.0.1:8000](http://127.0.0.1:8000). If MySQL uses another port or credentials, set `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, and `DB_PASSWORD` in the same PowerShell window before starting PHP. Defaults are `127.0.0.1:3306`, database `fare_dispute_db`, user `root`, and an empty password.
4. Create a passenger account on the site. Every required field is labelled. Passenger registration requires an 11-digit Bangladesh mobile number beginning 013–019 and a confirmed password of 8–64 characters with an uppercase letter, a lowercase letter, a number, and a special character; the browser and PHP API enforce the same rules. To grant Admin access in a local database, open phpMyAdmin, select `fare_dispute_db`, and run a targeted UPDATE on `USER.role` for the registered email. Verify the role with SELECT, then sign out and sign back in. The same procedure is documented in [docs/PROJECT-IMPLEMENTATION-GUIDE.md](docs/PROJECT-IMPLEMENTATION-GUIDE.md).
5. Test passenger sign-up, fare lookup, complaint create/edit/delete, evidence upload, and tracking. Sign in as an administrator to test review history, status synchronization, analytics, and master-data CRUD.

Uploaded evidence is kept outside the public web directory and only the complaint owner or an administrator can view or remove it. The sample SQL users contain placeholder password hashes and cannot be used to sign in until an administrator account is set up. All persistent CRUD operations are implemented as prepared SQL statements in the PHP backend; JSON is only the HTTP request/response transport between the browser and PHP, not the database storage or query language.

### Hosted deployment (Railway)

The production deployment uses this architecture:

```text
Browser → Railway Fareline (PHP 8.3 + Apache) → Railway MySQL 8
                                      └──────→ Persistent evidence-upload volume
```

- The `Fareline` service builds from the repository's root `Dockerfile` and deploys from `main`.
- The `MySQL` service and PHP app run in Railway's Singapore region and communicate over Railway's private network.
- Complaint evidence is stored in a persistent volume mounted at `/var/www/html/storage/uploads`, outside the public document root.
- `fare_dispute_redressal.sql` is the only schema and population source. It creates the database, the ten ERD tables, six indexes, seven triggers, four views, starter records, route catalogue, ordered stops, fare rows, complaint scenarios, photos, and review history. Railway imports this file only when the database is absent or empty. Existing databases are preserved; if the schema does not match this file, startup stops instead of applying a second set of migrations. The Railway service does not run any other SQL population file.
- The `/health` and `/health/` endpoints are **liveness checks** for Apache/PHP; they deliberately do not query MySQL. The container startup script authenticates to MySQL and verifies the approved schema, core data and fare integrity. A route with fewer than two ordered stops, or with any missing current downstream fare, is retained as an administrator **Draft** and excluded from passenger route/fare selection; it does not take the entire site offline. Invalid active fare amounts, empty core tables, or a schema mismatch still stop startup. Database credentials are injected through Railway variables and are not stored in Git.
- Pushes to `main` trigger Railway deployments automatically. GitHub Pages separately rebuilds its static page shell; browser JavaScript then fetches current route, stop, and fare rows from the Railway API at runtime. Catalogue GET responses are not cached, and the overview refreshes while open.

**Local development:** Follow the XAMPP steps above. The Dockerfile and Railway startup script are for the hosted deployment.

**Fareline project overview:** [Open the GitHub Pages site](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/).

---

## Dhaka Route Catalogue and Fares

A fresh import of the canonical SQL creates the complete course dataset: **151 routes, 359 stops, and 2,676 ordered route-stop links**, including the 99-route mapped catalogue, 50 curated service variants, and the two original ERD starter routes. Every imported route has a stored fare for every downstream boarding/destination stop pair. That clean-import dataset contains 27,250 fare records, of which 27,152 were active on 11 December 2026. It is intentionally distinct from the live Railway production snapshot documented above (150 routes, 358 stops, 2,672 route-stop links, and 27,247 base `FARE` rows); do not mix the two sets of counts. Route source data and source URLs remain in `data/` and `scripts/`; they are not separate SQL import steps.

- **Route sources:** [Dhaka Bus Route Directory](https://dhakabusroute.talukdaracademy.com.bd/buses), [Dhaka Bus Finder](https://dhaka-route-finder.vercel.app/), [Dhaka Bus Routes](https://www.dhakabusroutes.com/buses), [Bus Mama](https://busmama.app/en/buses), and the [BRTA Dhaka Metro fare-chart dataset](https://github.com/imamhossain94/dhaka-metro-area-bus-fare-list).
- **Distance sources:** Public route-distance information and ordered stop sequences are used while preparing the fare amounts. Distances are not stored as extra FARE columns; the final amount is stored in the ERD attribute `FARE.approved_fare`.
- **Fare calculation used for the route schedule:** `max(Tk 10.00, route distance in km * Tk 2.70)`. The Dhaka city-bus rate and minimum fare follow the BRTA gazette effective 22 September 2026 ([official gazette](https://www.dpp.gov.bd/upload_file/gazettes/63325_53823.pdf)). The resulting amount is stored in `approved_fare`; the application reads the stored fare record.
- **Complete coverage:** every route has a fare row for every downstream boarding/destination stop pair, not only the full route. The passenger calculator reads the selected route and stop pair from `FARE.approved_fare`; the route overview shows the first-to-last stop fare.
- **Identifier transparency:** route names preserve the published service labels and terminal points; no synthetic route codes are generated. `route_id`, `bus_id`, and other primary keys remain internal database keys only. Because the ERD requires operator licences and bus numbers to be `NOT NULL UNIQUE`, missing source values use clearly labelled, unique `UNVERIFIED-OP-*` and `UNVERIFIED-BUS-*` placeholders. They are not official identifiers and are not displayed as verified values to passengers.
- **Schema consistency:** the FARE table uses the attributes in the submitted ERD. No `fare_basis`, `distance_km`, or `rate_per_km` columns are added.
- **Course data:** eighteen user accounts, twenty-four linked course complaint scenarios, thirteen evidence records, and eighteen review records exercise the complaint workflow. They are course fixtures, not actual passenger reports.
- **Single SQL import:** `fare_dispute_redressal.sql` contains the schema and all population data. `scripts/import-database.ps1` imports that file and then runs `scripts/test-crud-all-tables.sql` as a rolled-back test only. `scripts/verify-all-tables.sql` checks row counts and relationships.

The submitted ERD PDF remains unchanged. The import uses the same ten-table relational model, indexes, triggers, views, and relationships.

---

## 📄 Project Documentation

Open the project proposal, submitted ERD, and implementation-level schema reconciliation:

- **[Project Proposal](docs/Project-Proposal.md)**
- **[Submitted ERD & Schema Design (PDF)](docs/CSE311L_Team06_ERD_Schema_Design.pdf)**
- **[ERD and implementation-schema reconciliation](docs/ERD-IMPLEMENTATION-RECONCILIATION.md)**
- **[Project implementation and database walkthrough](docs/PROJECT-IMPLEMENTATION-GUIDE.md)**
- 🩺 **[Railway runtime and storage validation](docs/RAILWAY-RUNTIME-VALIDATION.md)**

The submitted PDF records the original ERD. The implementation reconciliation note records the intentional differences between that design notation and the authoritative canonical SQL, including required USER.phone, ERD-aligned NOT NULL UNIQUE operator/bus identifiers (with clearly marked UNVERIFIED placeholders where source identifiers are unavailable), timestamp nullability, fare validation, and trigger-generated tracking numbers.

---

## 🏛️ Academic Information

- **Institution:** North South University (NSU)
- **Department:** Electrical & Computer Engineering (ECE)
- **Course:** CSE311L — Database Systems Lab
- **Section:** 03 | **Team:** Team 06
- **Faculty:** Ms. Tanzilah Noor Shabnam `[TnS1]`
- **Lab Instructor:** Md. Amanullah Shah

---

## 👥 Team Members and Roles

| Student Name | Student ID | Designated Project Role |
|---|---|---|
| **Md Sifat Jaman** | `223292****` | **Project Coordinator & Database Designer** — ERD, logical schema, documentation, and coordination. |
| **Sabbir Ahmed** | `221248****` | **Database Designer & Frontend Developer** — schema modeling, DDL implementation, and interface planning. |
| **Progna Thakur** | `241134****` | **Database Engineer & Backend Developer** — referential integrity, triggers, views, and backend connection. |
| **Tausif Taher** | `241143****` | **Database Administrator & System Tester** — test data, edge-case validation, and integrity testing. |

> *Note: Student ID digits are masked for privacy on public GitHub repositories.*

---

## 💡 Project Overview

The **Public Transport Fare Dispute Redressal System** stores route information, bus stops, bus operators, buses, calculated reference fares, passenger complaints, evidence photos, and administrator review decisions.

The database supports the following workflow:

1. An administrator maintains routes, ordered stops, operators, buses, and fare records.
2. A passenger checks the calculated reference fare for a route segment.
3. The passenger files a complaint when the amount paid is higher than the displayed reference fare.
4. The database generates a unique tracking number.
5. An administrator reviews the complaint and records a decision.
6. The complaint status is automatically synchronized with the latest review.
7. Reports show disputed operators, routes, fare differences, and audit history.

### 🔄 System Workflow

```text
[Admin Configures Data] → [Passenger Checks Fare] → [Passenger Files Complaint]
                                                        ↓
[Analytics and Reports] ← [Status Synchronized] ← [Admin Reviews Complaint]
                                  ↑
                    [UUID-Derived Tracking Number]
```

The database handles validation and status transitions through foreign keys, constraints, and triggers.

---

## ✨ Core System Capabilities

### 👤 Role-Based User Management

The `USER` table supports two roles:

- **Passenger:** Files complaints and is associated with complaint records.
- **Admin:** Manages fares and records complaint reviews.

Triggers verify that only users with the `Admin` role can manage fares and reviews, and only users with the `Passenger` role can file complaints.

### 🛣️ Route and Stop Management

The system models routes and reusable stops. The `ROUTE_STOP` junction table resolves the many-to-many relationship between routes and stops and records the sequence of each stop using `stop_order`.

### 💰 Temporal Fare Management

The `FARE` table stores the amount between two ordered stops on a route. Each fare stores its amount in `approved_fare` and has an effective date range:

- `effective_from`: date the fare becomes valid
- `effective_to`: date the fare expires
- `NULL effective_to`: fare is currently open-ended

Historical fare records remain protected by foreign-key restrictions.

### 📝 Complaint Filing and Tracking

Passengers can report a fare dispute using the bus, fare, journey date/time, amount paid, and description. Optional evidence can be stored in `COMPLAINT_PHOTO`.

A trigger generates a UUID-derived tracking number in this format:

`FD-YYMMDD-XXXXXX`

The tracking number is protected by a unique constraint.

### 📋 Review History

`COMPLAINT_REVIEW` stores every administrator decision instead of overwriting previous decisions. Supported decisions are:

- Under Review
- Resolved
- Rejected

A trigger automatically updates the parent complaint's current status when a new review record is inserted.

### 📊 Analytics

The database includes views for:

- Complaint details and calculated fare differences
- Complaint totals and positive overcharge totals by operator
- Complaint totals and average overcharge by route
- Currently active fare records
- Complaint review audit history

The analytics views use `GREATEST(amount_paid - approved_fare, 0)`, so complaints with no overcharge do not reduce the total positive overcharge.

---

## 🗄️ Database Architecture

The database contains **10 tables**, **4 views**, indexes, and triggers.

```text
BUS_OPERATOR  1 ──── N  BUS  1 ──── N  COMPLAINT
                                       │
ROUTE         1 ──── N  FARE  1 ──── N ├── COMPLAINT_PHOTO
   │              │                     │
   │              └────────────────────┘
   │
   └──── N  ROUTE_STOP  N ──── 1  STOP

USER (Passenger) 1 ──── N COMPLAINT
USER (Admin)     1 ──── N FARE
USER (Admin)     1 ──── N COMPLAINT_REVIEW
COMPLAINT        1 ──── N COMPLAINT_REVIEW
```

### 📚 Table Breakdown

| Table | Primary Key | Foreign Keys & Relationships | Key Constraints & Rules | Purpose |
|---|---|---|---|---|
| `USER` | `user_id` | *None* | `email` (UNIQUE), `phone VARCHAR(15) NOT NULL`, `role` (`Passenger`, `Admin`) | Stores passengers and administrators. |
| `BUS_OPERATOR` | `operator_id` | *None* | `license_no VARCHAR(50) NOT NULL UNIQUE`, `status` (`Active`, `Suspended`) | Stores transport operators; a unique `UNVERIFIED-OP-*` value is used when the source does not publish an official licence number. |
| `BUS` | `bus_id` | `operator_id` $\rightarrow$ `BUS_OPERATOR` | `bus_number VARCHAR(20) NOT NULL UNIQUE`, `ON DELETE RESTRICT` | Stores bus records and their operators; a unique `UNVERIFIED-BUS-*` value is used when the source does not publish a verified registration. |
| `ROUTE` | `route_id` | *None* | `route_name` (UNIQUE) | Stores route names, origins, and destinations. |
| `STOP` | `stop_id` | *None* | `stop_name` (NOT NULL) | Stores reusable bus stops. |
| `ROUTE_STOP` | `route_id, stop_id` | `route_id` $\rightarrow$ `ROUTE`<br>`stop_id` $\rightarrow$ `STOP` | Composite PK, `UNIQUE(route_id, stop_order)`, `CHECK(stop_order > 0)`, `ON DELETE CASCADE` on route; `ON DELETE RESTRICT` on stop | Resolves route-stop M:N mapping and stores stop order. |
| `FARE` | `fare_id` | `route_id` $\rightarrow$ `ROUTE`<br>`from_stop_id`, `to_stop_id` $\rightarrow$ `STOP`<br>`managed_by` $\rightarrow$ `USER` | `approved_fare >= 0`, `UNIQUE(route, from, to, date)`, `effective_to >= effective_from`, `RESTRICT` on delete | Stores the fare for one route and boarding/destination stop pair, with its validity dates. |
| `COMPLAINT` | `complaint_id` | `passenger_id` $\rightarrow$ `USER`<br>`bus_id` $\rightarrow$ `BUS`<br>`fare_id` $\rightarrow$ `FARE` | `tracking_number` (UNIQUE, DEFAULT ''), `amount_paid > 0`, default status `Pending`, `RESTRICT` on delete | Stores passenger fare dispute reports. |
| `COMPLAINT_PHOTO` | `photo_id` | `complaint_id` $\rightarrow$ `COMPLAINT` | `ON DELETE CASCADE` (dependent evidence files) | Stores optional evidence file paths. |
| `COMPLAINT_REVIEW` | `review_id` | `complaint_id` $\rightarrow$ `COMPLAINT`<br>`admin_id` $\rightarrow$ `USER` | `decision` (`Under Review`, `Resolved`, `Rejected`), `ON DELETE CASCADE` on complaint, `RESTRICT` on admin | Stores administrator decisions and remarks. |

---

## 🔐 Constraints, Triggers, and Referential Integrity

The database enforces:

- Unique email addresses, operator license numbers, bus numbers, route names, and complaint tracking numbers.
- Every account must have a non-empty phone number; USER.phone is VARCHAR(15) NOT NULL, and passenger sign-up enforces it in the browser and PHP API.
- `approved_fare >= 0`.
- `amount_paid > 0`.
- `stop_order > 0`.
- Fare validity dates where `effective_to` cannot be earlier than `effective_from`.
- Different boarding and destination stops.
- Both fare stops must belong to the selected route.
- Complaint journey dates must fall within the linked fare's validity period.
- Only Admin users can manage fares or create reviews.
- Only Passenger users can file complaints.
- Complaint status synchronization after review insertion.
- `ON DELETE RESTRICT` for historical fare, bus, complaint, and user relationships.
- `ON DELETE CASCADE` for route-stop, complaint-photo, and complaint-review dependent records.
- `ON UPDATE CASCADE` for foreign-key relationships.

The fare difference is derived dynamically:

`fare_difference = amount_paid - approved_fare`

It is calculated in `v_complaint_details` instead of being stored redundantly.

### 🧮 MySQL Compatibility

The rule that boarding and destination stops must differ is enforced by `trg_fare_bi` and `trg_fare_bu`. It is implemented with triggers because MySQL rejects a table-level CHECK constraint that references foreign-key columns with cascading actions (Error 3823).

The script contains **10 tables, 4 views, 6 indexes, and 7 triggers**.

---

## 🖥️ Requirements

- XAMPP
- MySQL 8.0.16+ or MariaDB 10.4+
- phpMyAdmin
- A web browser
- Apache is required only if a PHP website is also being used

---

## 🚀 XAMPP Installation

### Step 1: Install XAMPP

1. Download XAMPP from [apachefriends.org](https://www.apachefriends.org/download.html).
2. Run the installer.
3. Install at least **Apache**, **MySQL**, and **phpMyAdmin**.
4. The default installation directory is recommended: `C:\xampp`.

### Step 2: Start the Services

1. Open the **XAMPP Control Panel**.
2. Start **MySQL**.
3. Start **Apache** if the project includes a PHP frontend.
4. Open phpMyAdmin at [http://localhost/phpmyadmin](http://localhost/phpmyadmin).

### Port Troubleshooting

If MySQL cannot start because port 3306 is already in use:

1. Open **Config → my.ini** in the XAMPP Control Panel.
2. Change the MySQL port from `3306` to `3307`.
3. Use port `3307` in application connection settings and MySQL commands.

---

## 📥 Import the Database

### Recommended: SQL-only PowerShell helper

Run this from the repository root in PowerShell:

powershell -ExecutionPolicy Bypass -File scripts/import-database.ps1

The helper executes SQL directly through mysql.exe, refuses to overwrite an existing database by default, runs transactional INSERT/SELECT/UPDATE/DELETE tests against all ten tables, and then asserts the 10-table schema, 13 foreign keys, 6 named indexes, 7 triggers, 4 views, sample rows in every table, mandatory phone values, and full active downstream fare coverage. If MySQL uses port 3307, add -Port 3307. The GitHub Actions database workflow independently repeats the clean import in MySQL 8.4.

Only after making a backup, use -Force if you intentionally want to recreate an existing database. The original SQL begins with DROP DATABASE IF EXISTS; never run it against a database containing records you need to keep. The canonical SQL enforces `BUS_OPERATOR.license_no` and `BUS.bus_number` as NOT NULL UNIQUE. Where source data does not publish official values, the seed uses clearly marked unique `UNVERIFIED-OP-*` and `UNVERIFIED-BUS-*` placeholders, not NULL. Synthetic non-login fixture accounts use a reserved all-zero phone placeholder so every seeded USER row satisfies USER.phone NOT NULL.

### Manual SQL import (advanced)

The raw SQL file is the approved schema and population source. The helper imports that single file and then runs the separate transactional CRUD test; it does not apply additional schema or seed scripts.
## ✅ Verify the Import

Run the following in phpMyAdmin's **SQL** tab:

```sql
USE fare_dispute_db;

SHOW TABLES;

SHOW FULL TABLES
WHERE Table_type = 'VIEW';

SELECT COUNT(*) AS total_complaints
FROM COMPLAINT;

SELECT *
FROM v_current_fares;

SELECT tracking_number,
       passenger_name,
       route_name,
       operator_name,
       approved_fare,
       amount_paid,
       fare_difference,
       status
FROM v_complaint_details;
```

For Railway, the dashboard may not provide an interactive SQL editor for the MySQL service. To run live SQL from a Windows lab PC, enable a TCP proxy for port 3306 on the Railway MySQL service, then connect with the XAMPP mysql.exe client using the generated host/port and the MySQL service credentials. No local MySQL server needs to be started. Remove the TCP proxy when you no longer need external access.

After importing `fare_dispute_redressal.sql`, the expected data counts are:

- 10 base tables, 4 views, 6 project indexes, and 7 triggers
- 151 populated route records
- 359 distinct stop labels
- 2,676 ordered route-stop links
- 53 operator/service records and 54 bus records; every operator licence and bus number is populated and unique, using `UNVERIFIED-*` placeholders only where a published identifier is unavailable
- 27,152 active downstream route-stop pairs
- 18 user accounts, 24 linked complaint scenarios, 13 evidence records, and 18 administrator reviews

The passenger identities, complaint narratives, and ticket-style evidence are generated course scenarios. Unverified operator and bus identifiers are clearly marked as `UNVERIFIED`; they are never represented as official registrations or licences. The current fare schedule covers every downstream stop pair on all 151 routes. Fare amounts are prepared from the route data and city-bus tariff, then stored in `FARE.approved_fare`; the UI displays the stored amount instead of recalculating distance.

### 📋 Expected Object Counts

| Object | Expected Count |
|---|---:|
| Base tables | 10 |
| Views | 4 |
| Indexes created by the script | 6 |
| Triggers | 7 |
| Users | 18 |
| Bus operators | 53 |
| Buses | 54 |
| Routes | 151 |
| Stops | 359 |
| Route-stop rows | 2,676 |
| Fare rows | 27,250 |
| Active downstream pairs | 27,152 |
| Complaints | 24 |
| Complaint photos | 13 |
| Complaint reviews | 18 |

---

## 🔍 Verification Queries and CRUD Walkthrough

### 1. Complaint Tracking and Fare Difference

```sql
SELECT tracking_number,
       passenger_name,
       route_name,
       operator_name,
       approved_fare,
       amount_paid,
       fare_difference,
       status
FROM v_complaint_details;
```

The tracking value is generated from a UUID substring and follows the custom format `FD-YYMMDD-XXXXXX`; it is not a full UUID. Vehicle registration and operator licence values remain blank until verified values are available.

### 2. Operator Complaint Analytics

```sql
SELECT operator_name,
       operator_status,
       total_complaints,
       total_overcharge AS total_overcharge_bdt
FROM v_operator_complaints
ORDER BY total_complaints DESC, total_overcharge DESC;
```

### 3. Route Dispute Analytics

```sql
SELECT route_name,
       total_complaints,
       ROUND(avg_overcharge, 2) AS avg_overcharge_bdt
FROM v_route_disputes
ORDER BY total_complaints DESC, avg_overcharge DESC;
```

### 4. Current Fare Lookup

```sql
SELECT *
FROM v_current_fares
WHERE route_name = 'Mirpur-10 to Motijheel';
```

### 5. Complaint Review Audit Trail

```sql
SELECT c.tracking_number,
       u.full_name AS admin_name,
       cr.decision,
       cr.remarks,
       cr.reviewed_at
FROM COMPLAINT_REVIEW cr
JOIN COMPLAINT c ON c.complaint_id = cr.complaint_id
JOIN `USER` u ON u.user_id = cr.admin_id
ORDER BY cr.reviewed_at ASC;
```

---

## 🛡️ Constraint Testing

Run these statements individually after importing the database. They are expected to fail and verify the trigger rules.

```sql
USE fare_dispute_db;

-- 1. Passenger attempting to create a review (Requires Admin role)
INSERT INTO COMPLAINT_REVIEW
    (complaint_id, admin_id, decision, remarks)
VALUES
    (1, 3, 'Resolved', 'Unauthorized passenger review');
-- Expected: ERROR 1644 (45000): COMPLAINT_REVIEW.admin_id must reference a user with role Admin

-- 2. Boarding and destination stops are identical
INSERT INTO FARE
    (route_id, from_stop_id, to_stop_id, approved_fare, effective_from, managed_by)
VALUES
    (1, 1, 1, 15.00, '2026-01-01', 1);
-- Expected: ERROR 1644 (45000): Boarding stop and destination stop must be different

-- 3. Journey date is outside the fare validity period
INSERT INTO COMPLAINT
    (passenger_id, bus_id, fare_id, journey_date, amount_paid, description)
VALUES
    (3, 1, 1, '2025-06-15', 50.00, 'Backdated journey complaint');
-- Expected: ERROR 1644 (45000): Journey date is outside the effective period of the linked fare
```

Do not re-import the entire SQL file to test one statement because the script recreates the database.

---

## 📦 Data Loading Policy

The canonical SQL includes the original ERD starter fixtures and the populated course dataset. Do not present starter fixtures as verified transport records. Use `scripts/import-database.ps1` for a clean local setup. Railway imports the same file only when the database is absent or empty; it preserves a complete database and stops if the live schema differs. There are no secondary schema or population migrations.

The course population distinguishes sourced transport records from generated project records. Operator names and route corridors come from public directories and BRTA fare-chart data. The SQL stores fare amounts in `FARE.approved_fare`; it does not add distance or rate columns to the submitted FARE schema. Passenger accounts, complaint narratives, evidence images, and review decisions are course scenarios, not actual passenger submissions. The source datasets do not consistently publish operator licence numbers or individual bus registration numbers, so the ERD-required `NOT NULL UNIQUE` columns use clearly marked unique `UNVERIFIED-OP-*` and `UNVERIFIED-BUS-*` placeholders where needed; these values are not claimed to be official identifiers.
---

## 📂 Repository Files

```text
fare-dispute-redressal-system/
├── README.md
├── fare_dispute_redressal.sql
├── public/                  # PHP API, responsive UI, and health endpoints
├── src/                     # PDO connection, session, and validation helpers
├── data/                    # External transport source datasets
├── pages-preview/           # Static GitHub Pages presentation
├── scripts/                 # Database import, SQL checks, data preparation, and tests
├── docker/                  # Apache/PHP container configuration
├── storage/uploads/         # Runtime complaint evidence (not committed)
├── .github/workflows/       # Database, runtime, and Pages validation
└── docs/                    # Proposal, submitted ERD, schema notes, and implementation guide
```

---

## 📜 Academic Integrity

This project was developed by Team 06 for **CSE311L: Database Systems Lab** at **North South University**. It is intended for academic evaluation and educational use.

## Lab PC SQL demo (Railway Option A — XAMPP)

The in-class practical uses the **XAMPP MySQL command-line client already available on the lab PCs**. No additional SQL editor is required, and the lab PC does not need to start its local MySQL server. The XAMPP client connects directly to the Railway-hosted MySQL database through its TCP endpoint. Follow [docs/LAB-PC-SQL-DEMO.md](docs/LAB-PC-SQL-DEMO.md) for the connection command. The single script scripts/lab-crud.sql demonstrates basic INSERT, SELECT, UPDATE, and DELETE statements on the BUS_OPERATOR table. It uses a transaction and rolls back the temporary record so the production data remains unchanged.
