# Fareline Project Implementation Guide

This guide maps the project's submitted design, implemented database, running application, and live CRUD workflows to the files and interfaces that demonstrate them. For the complete architecture and data dictionary, see [Project Technical Documentation](PROJECT-TECHNICAL-DOCUMENTATION.md).

## Project deliverables and where to find them

| Project component | Open this |
|---|---|
| Project proposal | [Project-Proposal.md](Project-Proposal.md) |
| Submitted ERD and schema design | [CSE311L_Team06_ERD_Schema_Design.pdf](CSE311L_Team06_ERD_Schema_Design.pdf) |
| ERD-to-implementation decisions | [ERD-IMPLEMENTATION-RECONCILIATION.md](ERD-IMPLEMENTATION-RECONCILIATION.md) |
| Canonical database implementation and sample data | [fare_dispute_redressal.sql](../fare_dispute_redressal.sql) |
| Current technical documentation | [PROJECT-TECHNICAL-DOCUMENTATION.md](PROJECT-TECHNICAL-DOCUMENTATION.md) |
| Live web application | [Fareline](https://fareline-production.up.railway.app/) |
| Database administration | [Railway phpMyAdmin](https://phpmyadmin-production-daea4807.up.railway.app/) |
| Public read-only project overview | [GitHub Pages](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/) |
| SQL CRUD practical | [LAB-PC-SQL-DEMO.md](LAB-PC-SQL-DEMO.md) and [scripts/lab-crud.sql](../scripts/lab-crud.sql) |

The submitted ERD is the original design reference. The canonical SQL file is the source used for a clean database installation and sample-data population. It creates ten base tables, four views, six explicitly named project indexes, seven triggers, and the relationships and constraints described in the schema notes.

## How database data reaches the interface

The normal request path is:

~~~text
Browser JavaScript (public/app.js)
    -> HTTP request to public/api.php?path=...
    -> PHP request handler and validation
    -> PDO connection from src/bootstrap.php
    -> SQL query against fare_dispute_db
    -> JSON response
    -> Browser renders the returned database rows
~~~

For a route or fare lookup, the PHP API retrieves the current route, stop sequence, and effective fare from MySQL. For complaint submission, the PHP backend verifies the logged-in Passenger and request, inserts the complaint using a prepared SQL statement, and returns the database-created case details. For an administrator decision, the backend inserts a COMPLAINT_REVIEW record; the database trigger synchronizes COMPLAINT.status.

JSON is the HTTP request/response format. The database is MySQL and database operations are SQL statements executed by PHP through PDO.

## Fare validity and route semantics

FARE validity dates are inclusive. The database CHECK constraint `chk_fare_dates` rejects an end date earlier than its start date. The existing FARE insert/update triggers reject overlapping date ranges for the same `(route_id, from_stop_id, to_stop_id)` tuple. A fare period ending on one date may be followed by another period beginning the next day. The Admin API starts a transaction, locks the affected ROUTE row(s) in ascending order, then performs a locking overlap check before an insert or update. The database triggers independently reject overlapping periods but contain no locking reads; this is necessary because MySQL can reject trigger locks on tables used by the invoking statement.

The submitted ERD deliberately does not model a BUS-to-ROUTE relationship. COMPLAINT stores independent foreign keys to BUS and FARE: the bus is the vehicle reported by the passenger, while the route and stop segment come from the linked fare. Do not treat this as a missing relationship or add a route foreign key to BUS.

## Account roles and permissions

- **Passenger:** registers through the public sign-up flow; submits and tracks their own complaints; can edit or delete their own complaint only while it is eligible; manages their own complaint evidence.
- **Administrator:** views complaints without editing or deleting the passenger's submitted details; records a separate review decision and remarks; inspects review history and analytics; manages operators, routes, stops, buses, route-stop links, and fares.
- **MySQL database administrator:** provisions an Admin account by promoting an existing registered Passenger in the USER table. Public registration cannot assign the Admin role.

### Provision an administrator account

1. Register the intended user through Fareline. The application creates the account with role Passenger and hashes the password.
2. Open the trusted Railway phpMyAdmin service and select the fare_dispute_db database.
3. Run a targeted update for the exact registered email:

   ~~~sql
   UPDATE `USER`
   SET role = 'Admin'
   WHERE LOWER(email) = LOWER('newadmin@example.com')
     AND role = 'Passenger';

   SELECT user_id, full_name, email, role
   FROM `USER`
   WHERE LOWER(email) = LOWER('newadmin@example.com');
   ~~~

4. Verify that only the intended account is Admin. The user must sign out and sign in again to refresh the session role.

Only a trusted MySQL administrator should perform this operation. Check existing foreign-key relationships before changing account roles.

## Demonstrating CRUD

### Application CRUD

The Admin Desk implements CRUD for six transport resources: BUS_OPERATOR, ROUTE, STOP, BUS, ROUTE_STOP, and FARE. A safe demonstration should create one temporary master-data record, read it from the application, update it, read the changed value, then delete it and confirm it is absent. Select a record that has no dependent foreign-key rows; MySQL is expected to reject a delete when related records still depend on it.

Passenger CRUD is scoped to the signed-in passenger's own complaint and the case-status rules. Administrator complaint access is view-only; administrator decisions are stored in COMPLAINT_REVIEW.

### SQL CRUD practical

The lab-PC script **scripts/lab-crud.sql** inserts a temporary BUS_OPERATOR, selects it, changes its status, selects it again, deletes it, and then executes ROLLBACK. This demonstrates INSERT, SELECT, UPDATE, and DELETE while restoring the original database state.

Follow [LAB-PC-SQL-DEMO.md](LAB-PC-SQL-DEMO.md) for the XAMPP MySQL client steps. Keep the final ROLLBACK line in the script. Do not point the all-table transactional test or the canonical import at production.

## Live data versus clean-install sample data

A fresh import of the canonical SQL and the live Railway production database are separate datasets. The canonical SQL has 151 routes, 359 stops, 2,676 route-stop links, and 27,250 fare rows. The read-only production audit on 12 December 2026 recorded 150 routes, 358 stops, 2,672 route-stop links, and 27,247 fare rows. Production user, complaint, and review counts can change over time. Use SQL COUNT(*) for exact counts at the time of a demonstration.

Seeded passenger identities, complaint descriptions, photo examples, and review remarks are generated course data, not verified reports made by real passengers. Operator licence and bus registration values prefixed UNVERIFIED are placeholders, not official identifiers.

## Production safety

- Do not import **fare_dispute_redressal.sql** into the existing production database as an update. It is a clean-install schema and sample-data file.
- Do not run fixture cleanup or destructive test scripts against production.
- Keep Railway credentials, uploaded evidence, and local private files out of GitHub.
- Back up the production database and evidence volume and verify that a restore works before schema changes.
- The production audit recorded composite-index column-order differences from the canonical SQL and no configured Railway database/evidence backup schedule as of 12 December 2026. See [ERD-IMPLEMENTATION-RECONCILIATION.md](ERD-IMPLEMENTATION-RECONCILIATION.md) for the exact differences.

For complete details about the tables, constraints, triggers, views, API routes, data flow, and CI workflows, read [PROJECT-TECHNICAL-DOCUMENTATION.md](PROJECT-TECHNICAL-DOCUMENTATION.md).