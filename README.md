# Fareline — Public Transport Fare Dispute Redressal System

[![Database validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/database-schema.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/database-schema.yml)
[![Runtime validation](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/railway-runtime.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/railway-runtime.yml)
[![GitHub Pages](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/pages.yml/badge.svg?branch=main)](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system/actions/workflows/pages.yml)

Fareline is a PHP and MySQL web application for Dhaka public-bus fare lookup and passenger fare-dispute management. It provides a stored fare catalogue, passenger accounts, complaint filing and tracking, private evidence handling, administrator review history, transport master-data CRUD, and database-backed analytics.

<p align="center">
  <a href="https://fareline-production.up.railway.app/">
    <img src="https://img.shields.io/badge/OPEN%20LIVE%20FARELINE-0C725E?style=for-the-badge&labelColor=102F2D" alt="Open the live Fareline application">
  </a>
  <a href="https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/">
    <img src="https://img.shields.io/badge/PROJECT%20OVERVIEW-GITHUB%20PAGES-59636E?style=for-the-badge&labelColor=343A40" alt="Open the public project overview">
  </a>
</p>

**Course:** CSE311L — Database Systems Lab

**Institution:** North South University

**Team:** 06

## Project links

| Resource | Link |
|---|---|
| Live Fareline application | [Open the Railway app](https://fareline-production.up.railway.app/) |
| Public project overview | [Open the GitHub Pages site](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/) |
| Project technical documentation | [Read the technical documentation](docs/PROJECT-TECHNICAL-DOCUMENTATION.md) |
| Project implementation guide | [Open the implementation guide](docs/PROJECT-IMPLEMENTATION-GUIDE.md) |
| Original project proposal | [Read the proposal](docs/Project-Proposal.md) |
| Submitted ERD | [View the ERD and schema design PDF](docs/CSE311L_Team06_ERD_Schema_Design.pdf) |
| ERD / live database reconciliation | [Read the reconciliation record](docs/ERD-IMPLEMENTATION-RECONCILIATION.md) |
| SQL lab demonstration | [Open the lab-PC SQL guide](docs/LAB-PC-SQL-DEMO.md) |
| Railway runtime contract | [Read runtime validation notes](docs/RAILWAY-RUNTIME-VALIDATION.md) |
| Source repository | [Browse GitHub](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system) |

## What the application does

### Public fare lookup

Passengers can browse eligible routes, inspect the ordered stops, select a boarding stop and a later destination stop, and retrieve the fare record that applies to the selected journey date. Fareline displays the stored amount from MySQL; the browser does not calculate a fare from a route distance.

### Passenger accounts and complaints

Passengers can register, sign in, submit a fare-dispute complaint, attach supporting image evidence, track a case using its tracking number and filing email, and manage their own eligible complaint records. Complaint ownership and case-status rules are enforced by the PHP backend.

### Administrator workspace

Administrators can view complaints and open a separate Review workflow to record a decision and remarks. Complaint details and passenger evidence are read-only to administrators: an Admin cannot edit or delete a passenger's complaint or upload/remove the passenger's evidence.

The Admin Desk supports CRUD for six transport master-data resources: bus operators, routes, stops, buses, route-stop links, and fares. It also provides review history and route/operator reports.

### Live public overview

The GitHub Pages site is a static, read-only overview. It fetches public route, stop, and full-route fare data from the production API at page load, refreshes every 30 seconds, and refreshes when the page becomes visible again. It does not publish a static catalogue export. Authentication, complaints, evidence, and Admin Desk actions remain on the live Railway application.

## Architecture

~~~text
Passenger / Administrator browser
        |
        | HTML, CSS, JavaScript
        v
Railway Fareline
  Apache + PHP
  public/app.js -> public/api.php
        |
        | PDO + parameterized SQL
        v
Railway MySQL
  fare_dispute_db
  10 tables, 4 views
  6 named project indexes, 7 triggers
        |
        +---- Complaint metadata
        |
        +---- Persistent evidence volume
              /var/www/html/storage/uploads

Separate read-only GitHub Pages overview
  pages-preview/
        |
        +---- GET routes / stops / fares only
              -> Railway public API
~~~

### Data path: MySQL to the browser

1. Browser code in **public/app.js** requests a resource from **public/api.php**.
2. The PHP handler uses shared helpers in **src/bootstrap.php** to authenticate the session, validate the request, and obtain a PDO connection.
3. PHP executes SQL against **fare_dispute_db**.
4. The API returns selected database rows as JSON.
5. The browser parses the response and renders the returned values.

JSON is the HTTP transport format. MySQL is the persistent relational database, and SQL performs the database reads and mutations.

## Database design

The canonical design has ten base tables:

| Table | Responsibility |
|---|---|
| USER | Passenger and administrator accounts |
| BUS_OPERATOR | Operator details, licence identifier, and active/suspended status |
| BUS | Vehicle details and operator relationship |
| ROUTE | Route name, origin, and destination |
| STOP | Stop catalogue |
| ROUTE_STOP | Route/stop junction table with ordered stop sequence |
| FARE | Approved amount and effective period for a route stop pair |
| COMPLAINT | Passenger dispute, journey, amount paid, tracking number, and current status |
| COMPLAINT_PHOTO | Complaint evidence metadata and private file reference |
| COMPLAINT_REVIEW | Administrator decision history |

The canonical SQL also creates four views, six named secondary indexes, seven triggers, primary/unique indexes, foreign keys, and check constraints. The ERD junction table is **ROUTE_STOP**; it is not an extra business entity outside the ten-table schema.

Important implementation constraints:
- USER.phone remains nullable in the canonical clean-install SQL to follow the submitted ERD; the live Railway database intentionally enforces NOT NULL as a stricter production integrity rule. Public passenger registration also validates a Bangladesh phone number through the API.
- BUS_OPERATOR.license_no is NOT NULL UNIQUE.
- BUS.bus_number is NOT NULL UNIQUE.
- USER.email is unique; the application normalizes emails and handles duplicate registration.
- FARE stores the approved amount and validity dates; a CHECK constraint rejects reversed dates, and database triggers prevent overlapping validity periods for the same route segment.
- Admin FARE create/update operations run in a transaction, lock the affected route row(s) in a consistent order, and perform a locking overlap check before writing.
- FARE insert/update triggers reject identical boarding and destination stops.
- COMPLAINT_REVIEW records are append-only in the application; the after-insert trigger updates COMPLAINT.status.
- Foreign keys preserve referential integrity and may reject deletion of records still referenced by other rows.

See [the full technical documentation](docs/PROJECT-TECHNICAL-DOCUMENTATION.md) for the table relationships, views, triggers, API routes, permission matrix, and the canonical/live schema comparison.

## Access and permission model

| Role | Access |
|---|---|
| Public visitor | Public catalogue and case-tracking form |
| Passenger | Own account, own eligible complaints, own evidence operations |
| Administrator | Read complaints, record review decisions, inspect review history, manage six transport master-data resources, view reports |
| MySQL database administrator | Database-level administration, including promoting a registered Passenger to Admin |

Public registration always creates a Passenger account. A trusted database administrator provisions an Admin by updating the existing user's role in MySQL after registration. The application does not allow a user to choose Admin during registration.

Passenger passwords are validated by the application and stored as PHP password hashes. Authenticated state uses PHP sessions; state-changing requests use CSRF validation and server-side role/ownership checks. SQL requests use PDO prepared statements.

## Source tree

~~~text
fare-dispute-redressal-system/
├── .github/workflows/       Database, runtime, and Pages workflows
├── data/                    External transport source datasets
├── docs/                    Proposal, ERD, reconciliation, guides, and documentation
├── docker/                  PHP configuration, startup script, runtime test
├── pages-preview/           GitHub Pages overview source
├── public/                  App shell, CSS, browser JS, PHP API, health endpoints
├── scripts/                 DB import, SQL tests, assertions, data tools
├── src/                     PDO connection and shared PHP helpers
├── storage/uploads/         Evidence volume placeholder and access rules
├── Dockerfile               Production PHP/Apache image
├── fare_dispute_redressal.sql Canonical database and sample-data import
└── README.md                Repository entry point
~~~

The local **private/** directory, when present, is gitignored and excluded from the Docker runtime image. Do not add credentials, private account exports, real passenger evidence, or local-only files to Git.

## Run the project locally

### Requirements

- PHP 8.1+ with PDO MySQL enabled.
- MySQL 8.x. MySQL 8.4 is the schema-validation and container CI target.
- XAMPP is a convenient Windows PHP/MySQL toolset.
- Git and a modern browser.

### 1. Clone the repository

~~~powershell
git clone https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system.git
cd fare-dispute-redressal-system
~~~

### 2. Import the canonical database

From the repository root:

~~~powershell
powershell -ExecutionPolicy Bypass -File scripts\import-database.ps1
~~~

This imports **fare_dispute_redressal.sql**, verifies the ten-table schema and fare coverage, and runs the supported local checks. The canonical SQL is a clean-install schema and sample-data file. It recreates the database; use the script's **-Force** option only when you intentionally want to discard and rebuild the local database.

Do not import the canonical SQL into the live Railway database as a routine update.

### 3. Start the PHP application

~~~powershell
& "C:\xampp\php\php.exe" -S 127.0.0.1:8000 -t public
~~~

Open [http://127.0.0.1:8000](http://127.0.0.1:8000).

The default local database configuration targets 127.0.0.1:3306 and the schema name fare_dispute_db. Configure the DB_HOST, DB_PORT, DB_NAME, DB_USER, and DB_PASSWORD environment variables in the same terminal when your local MySQL settings differ.

### 4. Create a local Admin account

Register through the regular sign-up form. Then, using an authorized local MySQL administrator account, update the intended row in USER from Passenger to Admin and verify it with SELECT. Sign out and sign in again to refresh the session role. Use a narrowly targeted statement and confirm the email before executing it.

## SQL lab CRUD demonstration

The project includes **scripts/lab-crud.sql** and [docs/LAB-PC-SQL-DEMO.md](docs/LAB-PC-SQL-DEMO.md). The lab practical demonstrates INSERT, SELECT, UPDATE, and DELETE on BUS_OPERATOR using a transaction that ends with ROLLBACK. The temporary test row is not retained.

The all-table integration test in **scripts/test-crud-all-tables.sql** runs in a disposable CI database and covers all ten tables. It is not a script to execute against the live production database.

## Verification and deployment

### GitHub Actions

| Workflow | Validation |
|---|---|
| Database schema and sample-data validation | Clean MySQL 8.4 import; transactional CRUD across all ten tables; schema/constraint assertions; composite-index column order; trigger checks; fare coverage |
| Fareline runtime validation | Frontend and permission tests; production Docker image build; health routes; persistent upload-volume permissions; PHP lint |
| GitHub Pages deployment | Text encoding and privacy contract; static-site build; runtime catalogue-fetch contract; Pages publication |

These tests run in isolated CI services and volumes. They do not import or modify the Railway production database.

### Railway production

The Fareline service builds from the repository's root **Dockerfile** and deploys from **main**. Pushes or merges to main can trigger a production deployment. The MySQL service is separate and uses Railway's private networking. The evidence volume is mounted at **/var/www/html/storage/uploads**.

Both **/health** and **/health/** are liveness checks for Apache/PHP and return plain-text **ok**; they do not query MySQL. Database connection and readiness validation happen during container startup in **docker/entrypoint.sh**.

The Dockerfile copies only runtime application files into the image. Documentation, source datasets, development scripts, local private files, and Git metadata are excluded.

## Data provenance and sample-data notes

The route and fare preparation material retains source attribution in **data/** and **scripts/**. The canonical SQL stores fare amounts in FARE.approved_fare; it does not extend the submitted FARE schema with distance or rate fields. Routes with incomplete downstream fare coverage are kept as Draft for administrator correction and are excluded from passenger lookup.

A clean import and the live Railway database are different datasets. The clean-install SQL contains 151 routes, 359 stops, 2,676 route-stop links, and 27,250 fare rows. The read-only production audit on 12 December 2026 recorded 150 routes, 358 stops, 2,672 route-stop links, and 27,247 fare rows. Other production counts change as users create accounts, complaints, and reviews. These figures are dated snapshots, not hardcoded application constants.

The 12 December production audit recorded:
- 24 USER rows: one Admin and 23 Passengers;
- 50 bus operators and 50 buses;
- 150 routes, 358 stops, and 2,672 route-stop links;
- 27,247 FARE rows, with all 27,147 active downstream route-stop pairs covered;
- 9 complaints, no evidence-photo rows, and 5 review-history rows.

The seeded complaint narratives, photos, and review remarks in a clean import are synthetic course scenarios. They are not verified passenger allegations. Placeholder email addresses and phone values are not verified contact details. Operator and bus values beginning with UNVERIFIED are not official licence or registration values.

## Current operational notes

The live database audit on 12 December 2026 found that three live composite indexes use a different column order from the canonical SQL: ROUTE_STOP primary key, ROUTE_STOP.uq_route_stop_order, and FARE.idx_fare_lookup. FARE.uq_fare matches the canonical order. The CI assertion checks the canonical column order on a clean MySQL 8.4 import. No production index migration was performed; reconcile the live definitions only after a verified database backup and tested restore are available.

The live Railway `USER.phone` column is `NOT NULL`. The submitted Team 06 ERD and canonical clean-install SQL specify nullable, but production intentionally applies the stricter `NOT NULL` policy so every production account has a phone value. This is an intentional production strengthening, not an outstanding migration. The application also validates a Bangladesh phone number at passenger registration. The canonical SQL remains aligned with the submitted ERD and is not a script for changing the live database.

At the time of that audit, no Railway backup schedule or MySQL point-in-time recovery configuration was present for the database or evidence volume. Treat this as an operational risk and arrange backups before production schema or bulk-data changes. The Git repository and clean-install SQL do not contain live user records or uploaded evidence.

For the complete operational record, see [the ERD-to-implementation reconciliation](docs/ERD-IMPLEMENTATION-RECONCILIATION.md) and [the Railway runtime validation document](docs/RAILWAY-RUNTIME-VALIDATION.md).

## Documentation

- [Project technical documentation](docs/PROJECT-TECHNICAL-DOCUMENTATION.md) — architecture, schema, data flow, roles, API resources, deployment, validation, and operational notes.
- [Project implementation guide](docs/PROJECT-IMPLEMENTATION-GUIDE.md) — where to find each deliverable and how to demonstrate database-backed workflows.
- [Project proposal](docs/Project-Proposal.md) — original scope and motivation.
- [Submitted ERD PDF](docs/CSE311L_Team06_ERD_Schema_Design.pdf) — relational design.
- [ERD implementation reconciliation](docs/ERD-IMPLEMENTATION-RECONCILIATION.md) — schema differences and live audit results.
- [Lab-PC SQL demonstration](docs/LAB-PC-SQL-DEMO.md) — connect with the XAMPP MySQL client and execute transaction-safe CRUD.
- [Railway runtime validation](docs/RAILWAY-RUNTIME-VALIDATION.md) — container, health, and evidence-volume contract.

## Safe operation rules

1. Do not import **fare_dispute_redressal.sql** into the production database as a routine update; it is the clean-install source.
2. Do not commit passwords, private connection variables, real passenger evidence, or local private files.
3. Run schema and CRUD tests against a disposable database and volume.
4. Keep the static GitHub Pages site read-only.
5. Respect foreign-key dependencies. A blocked delete may be correct referential-integrity behaviour.
6. Back up production data and verify restoration before a production schema migration.
7. Use SQL COUNT(*) for exact base-table totals; dashboard row statistics may be estimates.

---

**Fareline — CSE311L Database Systems Lab, Team 06, North South University.**