# 🚌 Public Transport Fare Dispute Redressal System

[![Database](https://img.shields.io/badge/Database-MySQL%208.0.16%2B%20%7C%20MariaDB%2010.4%2B-blue.svg)](https://www.mysql.com/)
[![Environment](https://img.shields.io/badge/Environment-XAMPP-orange.svg)](https://www.apachefriends.org/)
[![Course](https://img.shields.io/badge/Course-CSE311L%20Database%20Systems%20Lab-red.svg)](https://ece.northsouth.edu/courses/cse-311/)
[![Section](https://img.shields.io/badge/Section-03%20%7C%20Team%2006-green.svg)]()
[![Status](https://img.shields.io/badge/Status-Schema%20%26%20Demo%20Data%20Included-success.svg)]()

A relational database system for approved public-transport fare lookup, passenger overcharge complaints, complaint tracking, administrator review, and transport data analytics.

<p align="center">
  <a href="https://fareline-production.up.railway.app/">
    <img src="https://img.shields.io/badge/OPEN%20THE%20LIVE%20FARELINE%20APP-LAUNCH%20NOW%20%E2%86%97-0C725E?style=for-the-badge&labelColor=102F2D" alt="Launch the live Fareline app" />
  </a>
  <a href="https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/">
    <img src="https://img.shields.io/badge/OPEN%20THE%20GITHUB%20PAGES%20PREVIEW-VIEW%20UI%20%E2%86%97-59636E?style=for-the-badge&labelColor=343A40" alt="View the Fareline GitHub Pages preview" />
  </a>
</p>

---

## 🖥️ Working Web Interface

The project now includes **Fareline**, a responsive PHP/MySQL application built around the approved proposal and database schema.

- Passengers can create an account, look up current fares, file and edit their complaints, attach ticket photos, and track a case using its tracking number and filing email.
- Administrators can review complaints, preserve decision history, and create, view, update, and delete routes, route-stop sequences, stops, operators, buses, and fares.
- Complaint forms, tracking numbers, status updates, analytics, and fare rules use the MySQL database and existing database triggers/views. They are not hardcoded demo records.
- GitHub Pages hosts a static visual preview only; it cannot run PHP or connect directly to MySQL. The full CRUD application is deployed separately on Railway using PHP/Apache and MySQL 8. Use **Open live Fareline** on Pages for database-backed access, then use the same **Sign in** form for passenger and administrator accounts.

### Administrator and concurrent user access

- On the live Railway app, select **Sign in**. Passengers and administrators use the same login form; after an Admin account signs in, **Admin desk** appears in the navigation. On Pages, use **Open live Fareline** to reach the Railway app because static Pages cannot authenticate users. Public passenger registration cannot create administrator accounts.
- There is no shared/default administrator password. To create or reset an administrator on Railway, connect to the Fareline service with `railway ssh --project <project-id> --environment production --service <service-id>`, then run `php scripts/create-admin.php` from `/var/www/html`. The script prompts for the account details; do not put the password in Git or a command.
- Separate users have independent login sessions and can use the app concurrently. The maintained import/deployment path loads **50 curated Dhaka bus-route variants, 197 distinct stop labels, and 1,080 ordered route-stop links**. Every route has a readable service name, explicit origin and destination, and a source-linked ordered stop sequence. The source is a public community directory, not BRTA certification or proof of current operation. Synthetic users, bus registrations, operator licence numbers, approved fares, complaints, evidence, and reviews are not fabricated. BUS_OPERATOR, BUS, and FARE remain empty until their records can be matched to verifiable official sources; complaint records come from genuine passenger submissions.

### Run the database-backed demo locally

1. Install XAMPP with MySQL/MariaDB and PHP 8.1+; start **MySQL** in the XAMPP Control Panel.
2. Run the SQL-only import helper from the repository root: powershell -ExecutionPolicy Bypass -File scripts\import-database.ps1. It imports the approved schema through a temporary copy, then applies docker/real-dhaka-routes.sql and docker/curated-dhaka-routes.sql to reconcile the data to 50 readable route variants with ordered stops. It prints SQL COUNT(*) verification results and never edits the approved fare_dispute_redressal.sql file. Use -Force only when you intentionally want to drop and recreate an existing database after backing it up.
3. From the repository directory, start the PHP server in PowerShell:

   ```powershell
   & "C:\xampp\php\php.exe" -S 127.0.0.1:8000 -t public
   ```

   Open [http://127.0.0.1:8000](http://127.0.0.1:8000). If MySQL uses another port or credentials, set `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, and `DB_PASSWORD` in the same PowerShell window before starting PHP. Defaults are `127.0.0.1:3306`, database `fare_dispute_db`, user `root`, and an empty password.
4. Create a passenger account on the site. To create or promote an administrator, open a second PowerShell window in the repository directory and run:

   ```powershell
   & "C:\xampp\php\php.exe" scripts/create-admin.php
   ```

   The command prompts for the administrator's name, email, and password. If MySQL uses non-default credentials, set the same `DB_*` environment variables in that window first.
5. Demonstrate passenger sign-up, fare lookup, complaint create/edit/delete, optional evidence upload, and tracking. Sign in as an administrator to demonstrate review history, status synchronization, analytics, and the master-data CRUD screens.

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
- The container waits for MySQL on startup. If the database is absent or empty, it imports the approved fare_dispute_redressal.sql through a temporary stream that normalizes the four legacy sample bus identifiers to fit the approved VARCHAR(20) column; the source SQL file remains unchanged. If it finds the complete 10-table, 4-view, 6-index, 7-trigger schema, it preserves the schema and applies docker/real-dhaka-routes.sql followed by docker/curated-dhaka-routes.sql. The second idempotent migration replaces unreferenced raw import labels with 50 route variants that have readable service names, explicit terminals, and ordered stops (197 stop labels and 1,080 route-stop links). Routes referenced by fares are preserved. The source is a community-maintained public directory, not a BRTA certification. docker/seed-data.sql is disabled and no longer inserts synthetic people, buses, fares, or complaints. The route dataset is public/community sourced, not BRTA-certified; no unverified operator licences, vehicle registrations, or segment fares are invented. A partial or unexpected schema fails closed.
- The app's `/health` endpoint checks database connectivity. Database credentials are injected through Railway references and are not stored in Git.
- Pushes to `main` trigger Railway deployments automatically. GitHub Pages publishes the separate static UI preview; a successful Pages deployment does not deploy or replace the Railway backend.

**Local development:** Follow the XAMPP steps above. The Dockerfile and Railway startup script are for the hosted deployment.

**Static UI preview:** [Fareline on GitHub Pages](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/)

---

## 🚌 Dhaka Route Catalogue and Data Provenance

The curated route migration loads **50 route variants**, **197 distinct stop labels**, and **1,080 ordered route-stop links** from individual public bus-detail pages. Every record includes a readable service name, explicit first and last stop, complete ordered stop list, and source URL retained in `scripts/curated_dhaka_routes_50.json`. The source directory lists more services; this initial load selects 50 records with at least eight published stops. Four repeated stop labels within individual source routes are deduplicated to satisfy the schema's unique route/stop constraint, leaving **1,080 loaded links** from 1,084 raw source entries. These are community-maintained route listings, not BRTA-certified permits or proof of current operation.

- Primary route source: [Dhaka Bus Route Directory — 184 listed services](https://dhakabusroute.talukdaracademy.com.bd/buses). Each imported route points to its individual bus-detail page in the JSON provenance file.
- Cross-checks: [Dhaka Bus Finder](https://dhaka-route-finder.vercel.app/), [Dhaka Bus Routes](https://www.dhakabusroutes.com/buses), and [Bus Mama](https://busmama.app/en/buses). Sources can disagree on spelling, stop counts, and terminal names; imported stop sequences retain the chosen source's published ordering.
- Official fare reference: [BRTA Dhaka Metro bus fare charts](https://brta.gov.bd/pages/static-pages/6922de89933eb65569e1b600), updated 23 April 2026. The 22 September 2026 gazette subsequently revised the Dhaka city bus rate to Tk 2.70 per passenger-kilometre for buses; this rate is not itself a route-specific segment fare. See [official gazette](https://www.dpp.gov.bd/upload_file/gazettes/63325_53823.pdf).
- Community fare calculators may show estimates. They are not inserted into the schema's `FARE.approved_fare` field as if they were official chart values.
- Public route pages do not provide verified BRTA operator licence numbers or individual vehicle registration numbers. The import therefore does not invent BUS_OPERATOR or BUS rows. FARE remains empty unless a chart amount can be matched to the exact route and stop pair.
- The import path removes old fabricated sample passengers, bus registrations, operator licence placeholders, fare amounts, complaint narratives, photo paths, and review history. Genuine users register themselves; complaints and evidence come from real passenger submissions.
- The approved `fare_dispute_redressal.sql` schema/ERD file remains unchanged. The raw source reconciliation and curated route replacement are separate idempotent migrations: `docker/real-dhaka-routes.sql` and `docker/curated-dhaka-routes.sql`.


---

## 📄 Project Documentation

The following document contains the project's official approved Entity Relationship Diagram (ERD) and relational schema design:

- 📑 **[ERD & Schema Design (PDF)](docs/CSE311L_Team06_ERD_Schema_Design.pdf)**

It presents the comprehensive database design, including entities, attributes, relationships, cardinalities, primary keys, foreign keys, and the normalized logical relational schema.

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

The **Public Transport Fare Dispute Redressal System** stores route information, bus stops, bus operators, buses, approved fares, passenger complaints, evidence photos, and administrator review decisions.

The database supports the following workflow:

1. An administrator adds routes, stops, operators, buses, and approved fare records.
2. A passenger checks the approved fare for a route segment.
3. The passenger files a complaint when the amount paid is higher than the approved fare.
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

The `FARE` table stores approved fare amounts between two stops on a route. Each fare has an effective date range:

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
| `USER` | `user_id` | *None* | `email` (UNIQUE), `role` (`Passenger`, `Admin`) | Stores passengers and administrators. |
| `BUS_OPERATOR` | `operator_id` | *None* | `license_no` (UNIQUE), `status` (`Active`, `Suspended`) | Stores transport operators and license information. |
| `BUS` | `bus_id` | `operator_id` $\rightarrow$ `BUS_OPERATOR` | `bus_number` (UNIQUE), `ON DELETE RESTRICT` | Stores individual buses and their operators. |
| `ROUTE` | `route_id` | *None* | `route_name` (UNIQUE) | Stores route names, origins, and destinations. |
| `STOP` | `stop_id` | *None* | `stop_name` (NOT NULL) | Stores reusable bus stops. |
| `ROUTE_STOP` | `route_id, stop_id` | `route_id` $\rightarrow$ `ROUTE`<br>`stop_id` $\rightarrow$ `STOP` | Composite PK, `UNIQUE(route_id, stop_order)`, `CHECK(stop_order > 0)`, `ON DELETE CASCADE` on route; `ON DELETE RESTRICT` on stop | Resolves route-stop M:N mapping and stores stop order. |
| `FARE` | `fare_id` | `route_id` $\rightarrow$ `ROUTE`<br>`from_stop_id`, `to_stop_id` $\rightarrow$ `STOP`<br>`managed_by` $\rightarrow$ `USER` | `approved_fare >= 0`, `UNIQUE(route, from, to, date)`, `effective_to >= effective_from`, `RESTRICT` on delete | Stores approved fares and validity dates. |
| `COMPLAINT` | `complaint_id` | `passenger_id` $\rightarrow$ `USER`<br>`bus_id` $\rightarrow$ `BUS`<br>`fare_id` $\rightarrow$ `FARE` | `tracking_number` (UNIQUE, DEFAULT ''), `amount_paid > 0`, default status `Pending`, `RESTRICT` on delete | Stores passenger fare dispute reports. |
| `COMPLAINT_PHOTO` | `photo_id` | `complaint_id` $\rightarrow$ `COMPLAINT` | `ON DELETE CASCADE` (dependent evidence files) | Stores optional evidence file paths. |
| `COMPLAINT_REVIEW` | `review_id` | `complaint_id` $\rightarrow$ `COMPLAINT`<br>`admin_id` $\rightarrow$ `USER` | `decision` (`Under Review`, `Resolved`, `Rejected`), `ON DELETE CASCADE` on complaint, `RESTRICT` on admin | Stores administrator decisions and remarks. |

---

## 🔐 Constraints, Triggers, and Referential Integrity

The database enforces:

- Unique email addresses, operator license numbers, bus numbers, route names, and complaint tracking numbers.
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

The helper executes SQL directly through mysql.exe, prints exact row counts using COUNT(*), and refuses to overwrite an existing database by default. If MySQL uses port 3307, add -Port 3307.

Only after making a backup, use -Force if you intentionally want to recreate an existing database. The original SQL begins with DROP DATABASE IF EXISTS; never run it against a database containing records you need to keep. The helper normalizes the four overlength sample bus identifiers in a temporary copy; the approved SQL file itself is unchanged.

### Manual SQL import (advanced)

The raw SQL file is the approved schema source. Prefer the helper so the canonical SQL remains untouched and the sample bus identifiers fit the declared VARCHAR(20) column.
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
       bus_number,
       approved_fare,
       amount_paid,
       fare_difference,
       status
FROM v_complaint_details;
```

For Railway, open the MySQL service and use its SQL Query tab. If the Query tab is not visible, enable Raw SQL Query Tab in Railway account feature flags. Run the read-only statements in docs/railway-verification.sql to inspect exact COUNT(*) results and the seeded rows.

After the curated route migration, the expected starting data counts are:

- 10 base tables, 4 views, 6 project indexes, and 7 triggers
- 50 route variants with explicit origin and destination
- 197 distinct stop labels
- 1,080 ordered route-stop links
- 0 synthetic users, operators, buses, fares, complaints, complaint photos, or reviews

The USER count increases only when real people register. Operator, vehicle, fare, complaint, evidence, and review rows are added only from verifiable documents or genuine app activity.

### 📋 Expected Object Counts

| Object | Expected Count |
|---|---:|
| Base tables | 10 |
| Views | 4 |
| Indexes created by the script | 6 |
| Triggers | 7 |
| Users | 5 |
| Bus operators | 3 |
| Buses | 4 |
| Routes | 2 |
| Stops | 7 |
| Route-stop rows | 10 |
| Fares | 5 |
| Complaints | 4 |
| Complaint photos | 3 |
| Complaint reviews | 3 |

---

## 🔍 Verification Queries and Demo Walkthrough

### 1. Complaint Tracking and Fare Difference

```sql
SELECT tracking_number,
       passenger_name,
       route_name,
       bus_number,
       approved_fare,
       amount_paid,
       fare_difference,
       status
FROM v_complaint_details;
```

The tracking value is generated from a UUID substring and follows the custom format `FD-YYMMDD-XXXXXX`; it is not a full UUID.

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

Run these statements individually after importing the database. They are expected to fail and demonstrate the trigger rules.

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

The approved schema file contains historical sample fixtures for the original ERD demonstration. Do not import it manually by itself and then present those fixture rows as real transport records. Use scripts/import-database.ps1 for local setup or the Railway container startup path: both apply the raw source reconciliation followed by the curated 50-route migration after schema creation.

The maintained data load intentionally contains no synthetic passenger identities, fake bus registrations, placeholder operator licences, invented fare amounts, complaint stories, photo paths, or administrator decisions. This keeps the live data honest while preserving the approved schema unchanged.
---

## 📂 Repository Files

```text
fare-dispute-redressal-system/
├── README.md
├── fare_dispute_redressal.sql
├── public/                 # Responsive UI and PHP API endpoint
├── src/                    # Database/session helpers
├── scripts/                # SQL import helper and local administrator setup
├── docker/                 # Startup configuration and idempotent SQL seed queries
├── storage/uploads/        # Private complaint evidence (not committed)
├── .github/workflows/      # GitHub Pages static UI preview
└── docs/
    └── CSE311L_Team06_ERD_Schema_Design.pdf
```

---

## 📜 Academic Integrity

This project was developed by Team 06 for **CSE311L: Database Systems Lab** at **North South University**. It is intended for academic evaluation, demonstration, and educational use.
