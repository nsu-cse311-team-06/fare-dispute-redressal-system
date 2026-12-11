# Project Proposal
## Public Transport Fare Dispute Redressal System (Fareline)

**Course:** CSE311L - Database Systems Lab  
**Institution:** North South University, Department of Electrical & Computer Engineering  
**Section / Team:** Section 03 / Team 06  
**Faculty:** Ms. Tanzilah Noor Shabnam [TnS1]  
**Lab Instructor:** Md. Amanullah Shah  
**Prepared:** 11 December 2026

---

## 1. Executive Summary

Fareline is a database-backed web application for checking public-transport fares and reporting suspected overcharging on bus journeys. It stores route and stop information, operator and bus records, approved fare entries, passenger accounts, complaints, evidence references, and administrator decisions in a relational MySQL database.

Passengers can look up a fare for a selected route segment, submit and track a complaint, and review their own complaint history. Administrators can maintain transport master data, review complaints, record decisions, and inspect route/operator reports. The database is the source of operational records; the browser requests data from the PHP API, and the API reads and writes MySQL using SQL and prepared statements.

## 2. Problem Statement

Passengers may not know the approved fare for a particular section of a bus route. This makes it difficult to identify overcharging or provide a consistent complaint record. Complaint handling may also be difficult to track when journey details, fare references, evidence, and review decisions are stored separately or handled manually.

The proposed system centralizes route-segment fare information and gives passengers and administrators a consistent workflow for recording, tracking, and reviewing fare disputes.

## 3. Aim and Objectives

**Aim:** Design and implement a relational database system with a web interface for public-transport fare lookup and structured fare-dispute redressal.

**Objectives:**

1. Model the transport, fare, passenger, complaint, evidence, and review data in a normalized relational schema.
2. Enforce entity integrity, referential integrity, uniqueness, domain checks, and role-based rules using MySQL constraints and triggers.
3. Allow passengers to select a route, boarding stop, destination stop, and journey date to retrieve the applicable stored fare.
4. Allow passengers to create, edit, track, and manage their own complaint records.
5. Allow administrators to manage routes, stops, route-stop order, buses, operators, and fares.
6. Preserve review history and synchronize complaint status with the latest administrator decision.
7. Provide database-backed reporting for disputed routes and bus operators.
8. Demonstrate SQL INSERT, SELECT, UPDATE, and DELETE operations without leaving test records in the live database.

## 4. Scope

### In scope

- Passenger registration and sign-in.
- Administrator sign-in and role-based access.
- Route, stop, and ordered route-stop catalogue.
- Bus operator and bus records.
- Fare records linked to a route, boarding stop, and destination stop, with effective dates.
- Fare lookup for a valid downstream stop pair.
- Complaint filing, tracking, editing, and deletion subject to authorization and relationship constraints.
- Optional evidence-image upload and retrieval.
- Administrator complaint review and decision history.
- Route and operator complaint reports.
- SQL schema, sample data, triggers, views, indexes, and transactional CRUD verification.

### Out of scope

- Processing payments or refunds.
- Live GPS tracking or real-time bus arrival predictions.
- Official government adjudication or legal enforcement.
- Proving that every listed service is currently operating.
- Sending email notifications or verifying that generated demonstration email identifiers have mailboxes.

## 5. Users and Main Use Cases

| User role | Main capabilities |
|---|---|
| Passenger | Register with a required phone number, sign in, browse routes, look up a fare, file a complaint, attach evidence, track and manage own cases. |
| Administrator | Sign in, maintain transport and fare master data, view complaints, add review decisions, inspect review history and reports. |

Administrator accounts are provisioned by the project team. Public passenger registration cannot assign the Admin role.

## 6. Functional Requirements

| ID | Requirement |
|---|---|
| FR-01 | The system shall authenticate a user by email and password hash. |
| FR-02 | Passenger registration shall require a valid Bangladesh mobile number; the USER.phone database column remains nullable as specified in the submitted ERD. |
| FR-03 | The system shall retrieve route, stop, bus, and fare records from MySQL. |
| FR-04 | Fare lookup shall verify that the destination stop occurs after the boarding stop on the selected route. |
| FR-05 | The system shall retrieve the fare record valid on the selected journey date. |
| FR-06 | An authenticated passenger shall be able to create and track a complaint linked to a fare and bus. |
| FR-07 | Complaint evidence shall be stored outside the public document root, with its database reference stored in COMPLAINT_PHOTO. |
| FR-08 | An administrator shall be able to create, read, update, and delete authorized master-data records. |
| FR-09 | An administrator shall be able to add a review decision; the database trigger shall synchronize the complaint status. |
| FR-10 | The system shall produce route and operator summaries from database views. |

## 7. Database Design

The logical model contains nine core entities and one junction table, for ten base tables:

1. **USER** - passenger and administrator accounts.
2. **BUS_OPERATOR** - bus operating companies or operators.
3. **BUS** - bus records linked to an operator.
4. **ROUTE** - route names, origins, and destinations.
5. **STOP** - reusable bus stops.
6. **ROUTE_STOP** - junction table resolving the many-to-many ROUTE-STOP relationship and storing stop order.
7. **FARE** - approved fare for a route, boarding stop, destination stop, and effective date range.
8. **COMPLAINT** - a passenger report linked to a bus and fare.
9. **COMPLAINT_PHOTO** - optional evidence-file references linked to a complaint.
10. **COMPLAINT_REVIEW** - administrator decisions and review history.

The database includes foreign keys, unique constraints, CHECK constraints, six project indexes, seven triggers, and four views. `USER.phone` is `VARCHAR(15) NULL` in MySQL, while public passenger registration requires and validates a phone number in the application API. The database also enforces `BUS_OPERATOR.license_no` as `VARCHAR(50) NOT NULL UNIQUE` and `BUS.bus_number` as `VARCHAR(20) NOT NULL UNIQUE`. Where source data does not publish an official licence or registration, the seed uses clearly marked, unique `UNVERIFIED-*` placeholders; these are not presented as verified identifiers.

### Key relationships

- USER (Passenger) 1:N COMPLAINT.
- USER (Admin) 1:N FARE.
- USER (Admin) 1:N COMPLAINT_REVIEW.
- BUS_OPERATOR 1:N BUS.
- ROUTE M:N STOP through ROUTE_STOP.
- ROUTE 1:N FARE.
- FARE 1:N COMPLAINT.
- BUS 1:N COMPLAINT.
- COMPLAINT 1:N COMPLAINT_PHOTO.
- COMPLAINT 1:N COMPLAINT_REVIEW.

## 8. System Architecture

The hosted implementation uses:

- **Frontend:** HTML, CSS, and JavaScript in the browser.
- **Backend:** PHP 8.3 and Apache, exposing the JSON HTTP API in public/api.php.
- **Database:** MySQL 8 on Railway.
- **Evidence storage:** a persistent Railway volume mounted outside the public web document root.
- **Local lab environment:** XAMPP MySQL/MariaDB and PHP, with the canonical SQL import helper.

The GitHub Pages deployment is a static interface preview. It does not run PHP and does not connect directly to MySQL. The database-backed application is hosted on Railway.

## 9. Database-to-Frontend Data Flow

1. The browser loads public/index.html, public/styles.css, and public/app.js.
2. JavaScript calls the API through fetch() using api.php?path=....
3. The PHP API in public/api.php validates the request and checks the current session and CSRF token when required.
4. PHP obtains a PDO connection from src/bootstrap.php.
5. PHP executes SQL against MySQL. User-supplied values are passed through prepared statements.
6. MySQL returns rows; PHP serializes those rows as JSON.
7. JavaScript stores the returned records in the page state and renders the interface.
8. For mutations, the browser sends POST, PUT, or DELETE requests; PHP executes INSERT, UPDATE, or DELETE statements and returns the result.

The browser does not use hardcoded route or fare records as a substitute for database responses. The home page displays counts and route rows returned by the API.

## 10. Example SQL Used by the Application

### Load routes

~~~sql
SELECT route_id, route_name, origin, destination
FROM ROUTE
ORDER BY route_name;
~~~

### Load ordered route stops

~~~sql
SELECT r.route_id, r.route_name, rs.stop_order, s.stop_id, s.stop_name
FROM ROUTE_STOP rs
JOIN ROUTE r ON r.route_id = rs.route_id
JOIN STOP s ON s.stop_id = rs.stop_id
ORDER BY r.route_name, rs.stop_order;
~~~

### Find a valid route-segment fare

~~~sql
SELECT f.fare_id, r.route_name,
       sf.stop_name AS boarding_stop,
       st.stop_name AS destination_stop,
       f.approved_fare
FROM FARE f
JOIN ROUTE r ON r.route_id = f.route_id
JOIN STOP sf ON sf.stop_id = f.from_stop_id
JOIN STOP st ON st.stop_id = f.to_stop_id
WHERE f.route_id = ?
  AND f.from_stop_id = ?
  AND f.to_stop_id = ?
  AND f.effective_from <= ?
  AND (f.effective_to IS NULL OR f.effective_to >= ?)
ORDER BY f.effective_from DESC;
~~~

The placeholders are bound by PDO; they are not concatenated into the SQL string.

## 11. Non-Functional Requirements

- **Security:** password hashing, session regeneration at authentication, CSRF checks on state-changing requests, role checks, prepared SQL statements, and protected evidence access.
- **Integrity:** primary keys, foreign keys, unique constraints, validation rules, checks, and triggers.
- **Availability:** Railway hosts the application and MySQL; a health endpoint checks that the web runtime is serving requests.
- **Maintainability:** the canonical database import is fare_dispute_redressal.sql; the API, frontend, runtime, and verification scripts are kept in separate folders.
- **Usability:** route and stop choices are constrained by the selected route and stop sequence; form validation is performed in both the browser and backend.

## 12. Testing and Verification Plan

- Verify the database has exactly the ten intended base tables, four views, seven triggers, and six named project indexes.
- Verify all foreign-key relationships and route-stop ordering.
- Verify fare coverage for every downstream route-stop pair.
- Verify passenger registration rejects a missing phone number while USER.phone remains nullable in the database.
- Verify administrator authentication and role restrictions.
- Exercise INSERT, SELECT, UPDATE, and DELETE in scripts/test-crud-all-tables.sql inside a transaction, then ROLLBACK.
- Verify that live HTTP endpoints return database-backed records.
- Run GitHub Actions for static preview publication and Docker/PHP runtime validation.
- Verify the current Railway deployment and health endpoint.

## 13. Demonstration Data and Limitations

The live demonstration database is seeded with one administrator and twenty passenger accounts. Passenger email values ending in @gmail.com are demonstration login identifiers; they are not claims that the corresponding inboxes exist or are controlled by the project. Demonstration phone values are sample values, not verified contact details.

The live complaint workflow is seeded with eight synthetic demonstration cases linked to existing passenger, bus, and active fare records. Their statuses cover Pending, Under Review, Resolved, and Rejected; four administrator review-history rows demonstrate the status trigger. Every complaint description and review remark is marked `DEMO ONLY`, and these records must not be represented as verified passenger allegations. No photo evidence is seeded. The separate all-table CRUD test still creates temporary rows inside a transaction and rolls them back.

Route, stop, bus, and fare records are database records. A route listing should not be interpreted as proof that a bus service is currently operating.

## 14. Project Deliverables

1. Project Proposal.
2. ERD and logical schema design.
3. Canonical SQL database implementation with constraints, sample data, triggers, views, and indexes.
4. Responsive web interface.
5. PHP/MySQL integration and role-aware CRUD.
6. Transactional CRUD test and database verification queries.
7. Deployment and runtime validation documentation.

## 15. Team

| Team member | Student ID | Project responsibility |
|---|---|---|
| Md Sifat Jaman | 223292**** | Project coordination, database design, documentation |
| Sabbir Ahmed | 221248**** | Database design and frontend |
| Progna Thakur | 241134**** | Database engineering and backend integration |
| Tausif Taher | 241143**** | Database administration and testing |

---

**Live application:** https://fareline-production.up.railway.app/  
**GitHub repository:** https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system
