# Fareline — Project Technical Documentation

**Project:** Public Transport Fare Dispute Redressal System

**Application name:** Fareline

**Course:** CSE311L — Database Systems Lab

**Institution:** North South University

**Team:** 06

**Documentation status:** Updated 12 December 2026

This document describes the implemented system: its architecture, relational model, application permissions, API flow, deployment design, verification approach, and known production-operational differences.

## 1. Purpose and scope

Fareline is a database-backed web application for Dhaka public-bus fare information and passenger fare-dispute case management. It connects a stored route and stop catalogue with approved fare records, passenger complaints, evidence references, administrator decisions, and database reporting views.

The system supports four principal tasks:

1. Look up the stored fare for a route, boarding stop, destination stop, and journey date.
2. Register and authenticate passenger accounts.
3. Submit, track, and manage a passenger's own fare-dispute complaint, subject to ownership and case-status rules.
4. Let administrators maintain transport master data, inspect complaints, record review decisions, and view database-backed reports.

**Scope boundary:** Fareline records and presents project data and administrator decisions. It is not a payment processor, bus-ticketing platform, operator dispatch system, or a direct integration with BRTA or bus-operator case-management systems. A complaint status is the state stored in this project database; it must not be described as a verified legal finding.

## 2. Environments and entry points

| Component | Address or location | Purpose |
|---|---|---|
| Live Fareline application | [fareline-production.up.railway.app](https://fareline-production.up.railway.app/) | Authenticated PHP application, fare lookup, passenger cases, Admin Desk |
| Public GitHub Pages overview | [nsu-cse311-team-06.github.io/fare-dispute-redressal-system](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/) | Read-only project overview and live public catalogue |
| GitHub repository | [fare-dispute-redressal-system](https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system) | Source code, SQL, tests, and project documents |
| Railway phpMyAdmin | [phpmyadmin-production-daea4807.up.railway.app](https://phpmyadmin-production-daea4807.up.railway.app/) | Database administration for authorized administrators |
| Canonical SQL | **fare_dispute_redressal.sql** | One clean-install schema and sample-data source |

The production database name used by the application is **fare_dispute_db**. Never publish the database username, password, or private connection variables.

The GitHub Pages site is intentionally not the authenticated application. It only requests public catalogue resources from the production API. Passenger sign-in, complaint submission, evidence operations, case tracking, administrator review, and master-data management take place on the live Railway application.

## 3. System architecture

### 3.1 Runtime components

~~~text
Passenger / Administrator browser
        |
        | HTML, CSS, JavaScript
        v
Railway Fareline application container
  Apache + PHP
  public/index.html
  public/styles.css
  public/app.js
  public/api.php
        |
        | PHP PDO, parameterized SQL
        v
Railway MySQL database
  fare_dispute_db
  10 relational tables
  4 views
  6 named project indexes
  7 triggers
        |
        +---- Complaint evidence metadata in COMPLAINT_PHOTO
        |
        +---- Image files in persistent storage volume
              /var/www/html/storage/uploads
~~~

The PHP service uses the source files in **public/** and **src/**. The database connection and reusable session, validation, CSRF, and JSON-response helpers are maintained in **src/bootstrap.php**. The API request handlers and SQL statements are in **public/api.php**. Browser navigation, form handling, fetch requests, and DOM rendering are in **public/app.js**.

### 3.2 Separate public overview

~~~text
Visitor browser
      |
      v
GitHub Pages static site
  pages-preview/index.html
  pages-preview/styles.css
  pages-preview/app.js
      |
      | Public GET requests only
      | routes / stops / fares
      v
Railway Fareline API
      |
      v
Production MySQL catalogue
~~~

The static overview fetches the current route, stop, and route-level full-route fare catalogue when it loads. It refreshes every 30 seconds and when the visitor returns to the browser tab. It uses no-store fetch requests, renders database strings as text, and does not include a static database snapshot or a fallback set of hardcoded fares. The public API CORS allow-list is limited to the project GitHub Pages origin and the public catalogue GET resources.

## 4. Functional modules

| Module | Main capabilities | Main records |
|---|---|---|
| Public fare lookup | List eligible routes, show ordered stops, select a boarding and later destination stop, retrieve the effective fare | ROUTE, ROUTE_STOP, STOP, FARE |
| Passenger accounts | Register, sign in, sign out, retrieve the current session | USER |
| Complaint filing | Create a complaint with bus, fare, journey date, amount paid, and description | COMPLAINT |
| Case tracking | Retrieve a case using its tracking number and the filing passenger's email | COMPLAINT and related records |
| Passenger case management | View, edit, or delete only the signed-in passenger's eligible complaint; upload, view, or remove its evidence | COMPLAINT, COMPLAINT_PHOTO |
| Administrator review | View complaints, add a decision and remarks, inspect review history | COMPLAINT, COMPLAINT_REVIEW |
| Transport master data | CRUD for operators, routes, stops, buses, route-stop links, and fares | BUS_OPERATOR, ROUTE, STOP, BUS, ROUTE_STOP, FARE |
| Analytics | Show route-level and operator-level complaint summaries | v_route_disputes, v_operator_complaints |

## 5. Roles and permission boundaries

### 5.1 Public visitor

A visitor can use public route, stop, and fare information, open the tracking form, and access the sign-in or registration screens. Tracking requires the tracking number and the email associated with the complaint.

### 5.2 Passenger

A new public registration always creates a **Passenger** account. A passenger can manage their own complaint records while the case is still eligible for editing or deletion. The backend checks the authenticated user ID; hiding a button in the browser is not the security boundary.

Passengers cannot:
- set their own role to Admin;
- view or change another passenger's private complaint;
- create administrator review records;
- manage transport master-data resources.

Passenger registration requires a name, email, phone, and password confirmation. Email addresses are normalized for duplicate checking, and the database unique constraint remains the final concurrency guard. The password policy is 8–64 characters and requires uppercase, lowercase, numeric, and special characters. The PHP backend validates the submitted data and stores a password hash rather than plaintext.

### 5.3 Administrator

An authenticated Admin can:
- view the complaint list and individual complaint details;
- open the review workflow and append a decision with remarks;
- inspect the complete review history;
- access database-backed route and operator analytics;
- create, read, update, and delete the six supported transport master-data resources.

**Complaint permission boundary:** Admins cannot edit or delete passenger complaint details and cannot upload or remove passenger evidence. The complaint record is presented as view-only in the Admin Desk. An administrator uses **Review** to record a separate decision. This preserves a distinction between the passenger's submitted statement and the administrator's review record.

### 5.4 Database administrator

A trusted MySQL database administrator controls database-level privileges and may provision an Admin account. The application does not provide public Admin self-registration.

To promote an existing account:
1. The intended administrator registers through the normal Fareline form. The row is initially created with role Passenger.
2. An authorized database administrator opens the production schema in phpMyAdmin.
3. The database administrator runs a targeted update for that exact account, changing USER.role from Passenger to Admin.
4. The database administrator verifies the row with SELECT.
5. The user signs out and signs in again so the new role is loaded into the application session.

Only trusted database-administrator access should be used for this operation. Check the affected account and its existing relationships before changing the role. For example, FARE.managed_by must reference an Admin; the foreign key uses ON DELETE RESTRICT.

## 6. Relational data model

The original ERD is stored at **docs/CSE311L_Team06_ERD_Schema_Design.pdf**. The implemented canonical schema is in **fare_dispute_redressal.sql**. The model has ten base tables.

### 6.1 Table catalogue

| Table | Purpose | Important attributes and relationships |
|---|---|---|
| USER | Passenger and administrator accounts | user_id primary key; email unique; password_hash; nullable phone; role is Passenger or Admin |
| BUS_OPERATOR | Bus operator identity and status | operator_id primary key; license_no NOT NULL UNIQUE; status is Active or Suspended |
| BUS | Bus identity and operator ownership | bus_id primary key; bus_number NOT NULL UNIQUE; operator_id foreign key to BUS_OPERATOR |
| ROUTE | Route name and terminal points | route_id primary key; unique route_name; origin and destination |
| STOP | Stop catalogue | stop_id primary key; stop_name and optional area |
| ROUTE_STOP | Junction table mapping routes to stops and preserving stop order | Composite primary key (route_id, stop_id); unique (route_id, stop_order); FKs to ROUTE and STOP |
| FARE | Approved fare for a particular route and ordered stop pair over a validity period | fare_id primary key; route, from-stop, to-stop, amount, effective dates, Admin manager; unique route/from/to/effective-from combination |
| COMPLAINT | Passenger fare-dispute record | complaint_id primary key; unique tracking number; passenger, bus, and fare FKs; journey details, amount paid, description, status |
| COMPLAINT_PHOTO | Evidence metadata for an uploaded complaint image | photo_id primary key; complaint FK; private file path and upload timestamp |
| COMPLAINT_REVIEW | Append-only administrator decision history | review_id primary key; complaint FK; Admin FK; decision, remarks, review timestamp |

### 6.2 Relationship summary

- One BUS_OPERATOR can own many BUS records; every BUS belongs to one operator.
- ROUTE and STOP have a many-to-many relationship resolved by ROUTE_STOP. The junction row stores stop_order, which defines the sequence for the route.
- One ROUTE can have many FARE rows. Each FARE references a boarding STOP and a destination STOP, and the same route can have multiple fare-validity periods.
- One Admin USER can manage many FARE rows through FARE.managed_by.
- One passenger USER can file many COMPLAINT records.
- A COMPLAINT references one BUS and one FARE record.
- One COMPLAINT can have many COMPLAINT_PHOTO records and many COMPLAINT_REVIEW records.
- Each COMPLAINT_REVIEW is authored by one Admin USER.

### 6.3 Important constraints
- USER.email is unique; the application also normalizes addresses before checking and inserting.
- USER.phone is nullable in the canonical clean-install SQL to follow the submitted ERD; live Railway production intentionally enforces NOT NULL as a stricter integrity rule so every production USER row has a phone value. Public passenger registration also validates a Bangladesh phone number through application validation.
- BUS_OPERATOR.license_no is NOT NULL UNIQUE.
- BUS.bus_number is NOT NULL UNIQUE.
- ROUTE_STOP prevents duplicate route/stop membership and duplicate stop-order values within one route.
- FARE prevents duplicate route/from-stop/to-stop/effective-from combinations and rejects a negative approved fare.
- COMPLAINT requires a positive amount paid and a unique tracking number.
- Foreign keys protect relationships and may correctly reject a delete when dependent records exist.
- FARE insert/update triggers prevent identical boarding and destination stop IDs and overlapping validity periods for the same route segment. The FARE triggers perform a read-only overlap check so that the canonical bulk INSERT ... SELECT population runs under MySQL 8.4; trigger locking reads can fail when the invoking statement already reads a referenced table. For normal Admin CRUD, the PHP API starts a transaction, locks affected ROUTE rows in ascending ID order, and uses a locking FARE read before inserting or updating. chk_fare_dates separately rejects an end date earlier than its start date. This avoids placing a CHECK constraint on the cascading foreign-key stop columns under MySQL 8.4. Direct SQL maintenance should be performed sequentially or use the same transaction/route-lock/overlap-check order; the trigger's read-only guard is not a substitute for application-side serialization under concurrent writes.

### 6.4 Views

| View | Intended use |
|---|---|
| v_current_fares | Current effective fare presentation |
| v_complaint_details | Joined complaint, passenger, route, fare, bus, and status information |
| v_operator_complaints | Operator-level complaint and overcharge summary |
| v_route_disputes | Route-level complaint and overcharge summary |

### 6.5 Triggers

| Trigger | Purpose |
|---|---|
| trg_fare_bi | Validate a new fare row, including distinct stops, route membership, and non-overlapping validity periods |
| trg_fare_bu | Apply fare invariants and non-overlapping validity-period checks to updates |
| trg_complaint_bi | Validate linked fare and journey-date rules on complaint insertion |
| trg_complaint_bu | Preserve complaint/fare validity rules when complaint data is updated |
| trg_review_bi | Require an Admin account to author a review |
| trg_review_bu | Protect review author and decision rules on update |
| trg_review_ai | Synchronize the complaint's current status after a review is inserted |

The application treats the review history as append-only. The after-insert trigger updates the current COMPLAINT.status to the newly recorded decision.

### 6.6 Named project indexes

The canonical SQL adds six named secondary indexes:

- idx_complaint_status on COMPLAINT(status)
- idx_complaint_passenger on COMPLAINT(passenger_id)
- idx_complaint_bus on COMPLAINT(bus_id)
- idx_complaint_fare on COMPLAINT(fare_id)
- idx_fare_lookup on FARE(route_id, from_stop_id, to_stop_id)
- idx_review_complaint on COMPLAINT_REVIEW(complaint_id)

Primary keys and unique constraints also create their supporting indexes. Do not confuse those constraint indexes with the six explicitly named project indexes.

## 7. Fare data and route readiness

Fareline stores the approved fare amount in **FARE.approved_fare**. The web application retrieves the stored amount that matches the selected route, boarding stop, destination stop, and journey date. It does not add distance or tariff columns to the submitted FARE table, and the browser does not calculate a fare from a displayed route length.

The data preparation process uses public route directories, ordered-stop information, and the BRTA Dhaka city-bus fare source recorded in the repository. Source data does not consistently provide official operator licences or individual bus registrations. Where a source identifier is unavailable, the dataset uses unique UNVERIFIED-OP-* and UNVERIFIED-BUS-* placeholders. Such placeholders are not official licences or registrations.

A route is eligible for passenger fare lookup only when it has at least two ordered stops and an active fare for every downstream boarding/destination pair. An incomplete route is kept available for administrator maintenance as a Draft and excluded from the public fare catalogue until its route stops and fare coverage are complete.

A new clean import and the current live production database are different data environments:

| Measure | Canonical clean import | Live production snapshot audited 12 Dec 2026 |
|---|---:|---:|
| ROUTE | 151 | 150 |
| STOP | 359 | 358 |
| ROUTE_STOP | 2,676 | 2,672 |
| FARE | 27,250 | 27,247 |
| Active downstream pairs | 27,152 | 27,147 |
| USER | 18 | 24 |
| COMPLAINT | 24 | 9 |
| COMPLAINT_PHOTO | 13 | 0 |
| COMPLAINT_REVIEW | 18 | 5 |

The clean-import counts describe the canonical SQL file. The production counts are a dated read-only database audit, not permanent constants. Production user, complaint, and review counts change as people use the application. Run SQL COUNT(*) against the intended database when an exact current count is required. Dashboard row estimates and the 150-row public /fares response are not substitutes for a base-table count.

The seeded passenger identities, complaint narratives, photos, and review remarks are course demonstration data. They are not verified passenger allegations. Unverified contact details and route identifiers must not be presented as verified facts.

## 8. Application data flow

### 8.1 Reading a route and fare

1. The browser code in **public/app.js** requests route, stop, ordered-stop, and fare resources.
2. **public/api.php** identifies the requested resource and calls the database helper.
3. **src/bootstrap.php** creates the PDO connection from the injected DB environment variables.
4. PHP executes SQL using PDO. User-controlled values are bound as parameters where applicable.
5. PHP serializes the selected database rows as JSON.
6. The browser parses the response and renders the returned rows into the page.

~~~text
public/app.js
    -> GET public/api.php?path=routes
    -> PHP API handler
    -> PDO connection
    -> SELECT from ROUTE / ROUTE_STOP / FARE / STOP
    -> JSON response
    -> Browser renders returned rows
~~~

JSON is the HTTP transport format between the browser and PHP. MySQL stores the relational records, and SQL is used to query and mutate them.

### 8.2 Complaint submission

1. A passenger signs in and receives an authenticated PHP session.
2. The browser sends the complaint form to the complaint API route.
3. The API validates the session, CSRF token, passenger role, input formats, selected bus/fare, and journey details.
4. The backend inserts the COMPLAINT record using a prepared statement.
5. MySQL constraints and triggers validate the linked records and journey/fare rules.
6. The API returns the newly created complaint/tracking details.
7. The passenger can view the case from My cases or use the tracking number and filing email on the tracking page.

### 8.3 Administrator review

1. An Admin opens the complaint list and views the passenger's submitted details.
2. The Admin uses Review rather than editing the complaint.
3. The browser posts the decision and remarks to the reviews API.
4. PHP verifies the Admin session and validates the request.
5. MySQL inserts a COMPLAINT_REVIEW row.
6. trg_review_ai synchronizes COMPLAINT.status to the new decision.
7. The updated status and appended review history are retrieved from MySQL and displayed in the UI.

### 8.4 Evidence uploads

The database stores the complaint-to-photo relationship and a private file path in COMPLAINT_PHOTO. Image bytes are stored in the persistent Railway upload volume, not in the public document root. PHP checks the uploaded image's MIME type and image validity. Access is restricted to the complaint owner and administrators for viewing; administrators cannot upload or delete passenger evidence. Passenger evidence operations remain subject to complaint ownership.

## 9. API resource map

All routes are handled by **public/api.php** through the path query parameter.

| Resource path | Methods and access | Purpose |
|---|---|---|
| me | GET | Read current session user and CSRF token |
| auth/register | POST, public | Create a Passenger account |
| auth/login | POST, public | Authenticate an account |
| auth/logout | POST, authenticated | End the session |
| routes, stops, buses, fares, route-stops | GET | Read catalogue resources |
| lookup | GET | Read a fare for the selected route/stop pair and date |
| track | GET | Find a complaint using tracking number and passenger email |
| complaints | GET, authenticated; POST, Passenger | Read authorized complaint list or create a passenger complaint |
| complaints/{id} | GET; PUT/DELETE, owner Passenger only | Read or manage the permitted complaint record |
| complaints/{id}/photos | POST, owner Passenger | Attach evidence to a complaint |
| photos/{id} | GET, authorized viewer; DELETE, owner Passenger | Read or remove evidence subject to permissions |
| reviews | GET, Admin; POST, Admin | Read review history or append a review decision |
| manage/{resource} | GET, Admin; POST/PUT/DELETE, Admin | Manage one of the six transport master-data resources |
| manage/route-reports, manage/operator-reports | GET, Admin | Read database-backed reports |

The API performs server-side access checks. A hidden navigation tab or disabled button is not a substitute for backend authorization.

## 10. Local development

### 10.1 Requirements

- Windows, macOS, or Linux development machine.
- PHP 8.1 or later with PDO MySQL enabled.
- MySQL 8.x; MySQL 8.4 is the CI and deployment validation target.
- A web browser.
- XAMPP is a convenient Windows package containing PHP and MySQL-compatible tooling.

### 10.2 Import the canonical database

From the repository root in PowerShell:

~~~powershell
powershell -ExecutionPolicy Bypass -File scripts\import-database.ps1
~~~

The script imports **fare_dispute_redressal.sql**, checks the ten tables and fare coverage, and runs the supported local validation steps. It is a clean-install helper. To intentionally drop and recreate the local database, use the script's -Force option only after confirming that local records can be discarded.

Do not use the canonical import file as an update script for production. It creates/rebuilds the database and is intended for a new or intentionally rebuilt environment.

### 10.3 Run the PHP application

From the repository root:

~~~powershell
& "C:\xampp\php\php.exe" -S 127.0.0.1:8000 -t public
~~~

Open [http://127.0.0.1:8000](http://127.0.0.1:8000).

The defaults in the application bootstrap are intended for a local database named fare_dispute_db on 127.0.0.1:3306, using the local MySQL user configured for the developer machine. When necessary, set the following variables in the same PowerShell window before starting PHP:

- DB_HOST
- DB_PORT
- DB_NAME
- DB_USER
- DB_PASSWORD

Never commit a real password or .env secret.

### 10.4 Create a local administrator

Register through the application form, then use a trusted local MySQL administrator account to change only the intended row's USER.role from Passenger to Admin. Verify the resulting row with SELECT and sign out/in so the application session reloads the new role. The same procedure is described in Section 5.4.

## 11. Automated verification

Three GitHub Actions workflows validate separate project responsibilities.

| Workflow | What it verifies |
|---|---|
| Fareline database schema and sample-data validation | Starts a disposable MySQL 8.4 service; imports the one canonical SQL file; runs transactional CRUD tests across all ten tables; checks schema definitions, exact composite-index column order, trigger guards, seeded data, and complete downstream fare coverage |
| Fareline runtime validation | Checks frontend syntax and UI permission contracts; builds the production Docker image; starts it with a new test upload volume; verifies /health and /health/; checks upload ownership, permissions, and write access; lints PHP files |
| Deploy static UI preview to GitHub Pages | Checks text encoding and the Pages privacy contract; builds the static overview shell; verifies that the page fetches public catalogue records at runtime and does not publish a static data snapshot; publishes the Pages artifact |

The database workflow uses a disposable CI database. It does not connect to or modify the Railway production database. The runtime workflow's upload volume is also disposable and is removed after the test.

Useful local checks include:

~~~powershell
node --check public/app.js
python scripts/check-text-encoding.py
python scripts/test-admin-readonly.py
python scripts/test-admin-case-review.py
python scripts/test-email-uniqueness.py
python scripts/test-pages-preview.py
php -l public\api.php
php -l src\bootstrap.php
~~~

The database assertions and transactional all-table CRUD scripts are in **scripts/**. Do not point destructive or fixture-import commands at the production database.

## 12. Hosted deployment and operations

### 12.1 Railway deployment

The hosted Fareline service builds from the root **Dockerfile** and deploys from the GitHub **main** branch. A push or merge to main can trigger an automatic production deployment. GitHub Pages is deployed separately by its own workflow.

The production container runs Apache and PHP. It connects to the Railway MySQL service using injected environment variables. Complaint evidence is written to a persistent volume mounted at:

**/var/www/html/storage/uploads**

The Docker build uses an explicit runtime file allow-list. Repository-only materials such as documentation, source datasets, local private files, development scripts, and local secrets are not copied into the runtime image.

### 12.2 Health checks and startup

- /health and /health/ return the plain-text body ok when Apache/PHP is serving requests. They are liveness checks and deliberately do not query MySQL.
- **docker/entrypoint.sh** waits for MySQL authentication, imports the canonical SQL only when the configured database is absent or empty, and validates the resulting database.
- Startup checks the ten expected tables, four views, seven triggers, six named project indexes, core catalogue data, and fare integrity.
- Existing populated databases are preserved. A schema mismatch causes startup to stop instead of silently applying an undocumented second migration path.
- Routes with fewer than two stops or missing active downstream fares are marked as Draft and excluded from passenger fare lookup. A core schema mismatch or invalid critical database state still blocks startup.

### 12.3 Live production audit and known differences

The 12 December 2026 read-only production audit recorded 24 USER rows (one Admin and 23 Passengers), 50 BUS_OPERATOR rows, 50 BUS rows, 150 ROUTE rows, 358 STOP rows, 2,672 ROUTE_STOP rows, 27,247 FARE rows, 9 COMPLAINT rows, zero COMPLAINT_PHOTO rows, and 5 COMPLAINT_REVIEW rows. All 24 phone values were populated and non-blank; there were no case-insensitive duplicate email groups. These are counts at the audit time, not fixed project constants. Live Railway production intentionally enforces `USER.phone VARCHAR(15) NOT NULL`, a stricter production integrity policy than the nullable submitted ERD/canonical clean-install target; this is not a pending migration. Public passenger registration also validates a Bangladesh phone number.

The same audit found live composite-index column order differences compared with the canonical SQL:

| Index | Canonical order | Live order at audit |
|---|---|---|
| ROUTE_STOP.PRIMARY | (route_id, stop_id) | (stop_id, route_id) |
| ROUTE_STOP.uq_route_stop_order | (route_id, stop_order) | (stop_order, route_id) |
| FARE.idx_fare_lookup | (route_id, from_stop_id, to_stop_id) | (to_stop_id, from_stop_id, route_id) |
| FARE.uq_fare | (route_id, from_stop_id, to_stop_id, effective_from) | Same as canonical |

The first three definitions need reconciliation; FARE.uq_fare matches the canonical order. The CI schema assertion checks exact column order after a clean import. **No production index migration was performed during the audit.** Reconcile the production definitions only after a verified database backup and tested restore procedure are available.

As of the 12 December 2026 audit, no Railway backup schedule or MySQL point-in-time recovery configuration was present for the database or evidence volume. This is an operational risk. Arrange an appropriate backup and restore process before any production DDL migration or bulk data maintenance. Do not assume GitHub or the canonical SQL file is a backup of live user records.

### 12.4 Production API verification

On 12 December 2026, direct HTTP checks returned success for the live app homepage, both health routes, the session endpoint, and the public routes, stops, fares, route-stops, and buses catalogue endpoints. The live public catalogue returned 150 route rows, 358 stop rows, 150 grouped route-level fare rows, and 2,672 route-stop rows. The /fares endpoint is a route-level presentation and must not be confused with the number of base FARE table records.

The review endpoint returned HTTP 401 in an unauthenticated check, which is expected. Authenticated review operations require an Admin session.

A short period of HTTP 502/500 responses was observed around an earlier single-replica replacement/deployment window. The queried post-deployment window had no 5xx responses or PHP fatal errors. This observation does not guarantee future availability.

## 13. Source data and demonstration-data policy

The repository retains source files and attribution for the Dhaka route and BRTA fare inputs. They support reproducible data preparation and provenance; the production Docker image does not need to contain them.

The following are project-generated demonstration records and must be described accurately:
- seeded passenger accounts and their placeholder credentials;
- seeded complaint narratives and review remarks;
- generated evidence images;
- unverified operator licence and bus registration placeholders.

An email address in the sample data is not proof of a working inbox. A sample phone number is not a verified contact number. A generated complaint is not a verified allegation made by a real passenger. The clean-import data and the live Railway data are different environments.

## 14. Repository map

~~~text
fare-dispute-redressal-system/
├── .github/workflows/       CI workflows for database, runtime, and Pages
├── data/                    External transport source datasets
├── docker/                  PHP configuration, entrypoint, runtime checks
├── docs/                    Proposal, ERD, architecture, and operating guides
├── pages-preview/           Static GitHub Pages overview source
├── public/                  Fareline HTML shell, browser app, CSS, PHP API
├── scripts/                 Import helpers, assertions, CRUD tests, data tools
├── src/                     PDO connection and shared PHP helpers
├── storage/uploads/         Runtime evidence-volume placeholder and access rule
├── Dockerfile               Production runtime image definition
├── fare_dispute_redressal.sql Canonical schema and sample-data import
└── README.md                Project start page
~~~

The local **private/** directory, when present, is excluded from version control and the Docker image. It may contain local-only material and must not be published.

## 15. Project document set

| Document | Use |
|---|---|
| **docs/Project-Proposal.md** | Original project scope and proposal |
| **docs/CSE311L_Team06_ERD_Schema_Design.pdf** | Submitted ERD and schema design |
| **docs/ERD-IMPLEMENTATION-RECONCILIATION.md** | Differences and decisions between the submitted model, canonical SQL, and live database |
| **docs/PROJECT-TECHNICAL-DOCUMENTATION.md** | Current architecture, data model, permissions, data flow, deployment, and verification |
| **docs/PROJECT-IMPLEMENTATION-GUIDE.md** | Practical mapping from project deliverables to files, UI, SQL, and database operations |
| **docs/LAB-PC-SQL-DEMO.md** | Steps to run the transaction-safe SQL CRUD demonstration with the XAMPP client |
| **docs/RAILWAY-RUNTIME-VALIDATION.md** | Hosted runtime, liveness, and persistent evidence-volume contract |

## 16. Safe operational rules

1. Never import **fare_dispute_redressal.sql** into the live production schema as a routine update. It is the clean-install schema and sample-data source.
2. Never commit database credentials, API secrets, real passenger evidence, or the local private directory.
3. Use a disposable MySQL database and temporary volume for schema, CRUD, or Docker tests.
4. Preserve foreign-key relationships. A rejected delete can be the expected result when dependent records exist.
5. Back up the production database and evidence volume and test the restore procedure before applying schema changes.
6. Verify exact live counts with SQL COUNT(*); do not rely on approximate database-dashboard row statistics.
7. Keep the GitHub Pages site read-only. Do not place authentication, complaint, evidence, or administrator features in the static site.

---

**Maintainers:** CSE311L Database Systems Lab — Team 06, North South University.