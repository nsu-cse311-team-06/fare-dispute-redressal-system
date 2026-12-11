# Fareline Project Implementation and Database Walkthrough

This guide maps each project deliverable to the file, page, SQL, or live workflow that demonstrates it.

## 1. The five required deliverables

| Project component | Open this |
|---|---|
| Project proposal | `docs/Project-Proposal.md` |
| ERD and schema design | `docs/CSE311L_Team06_ERD_Schema_Design.pdf` |
| ERD-to-implementation decisions | `docs/ERD-IMPLEMENTATION-RECONCILIATION.md` |
| Database implementation and sample data | `fare_dispute_redressal.sql` |
| Working web application | [Live Fareline](https://fareline-production.up.railway.app/) |
| Database administration | [Railway phpMyAdmin](https://phpmyadmin-production-daea4807.up.railway.app/) |
| Public project overview | [GitHub Pages](https://nsu-cse311-team-06.github.io/fare-dispute-redressal-system/) |
| SQL practical | `scripts/lab-crud.sql` and `docs/LAB-PC-SQL-DEMO.md` |

**Schema authority:** the ERD PDF is the original design submission; `fare_dispute_redressal.sql` is the approved implementation and sample-data source. `USER.phone` is `NOT NULL` by application requirement. `BUS_OPERATOR.license_no` and `BUS.bus_number` both follow the ERD as `NOT NULL UNIQUE`; unavailable source identifiers use clearly marked unique `UNVERIFIED-*` placeholders rather than SQL `NULL`.

The canonical design has ten permanent tables, thirteen foreign keys, six named project indexes, seven triggers, and four views. `ROUTE_STOP` is the ROUTE–STOP junction table and stores stop order.

## 2. How a database value reaches the page

The live Fareline application follows this request path:

1. Browser JavaScript in `public/app.js` calls `request("routes")`, `request("route-stops")`, `request("fares")`, `request("stops")`, or `request("buses")`.
2. The request reaches `public/api.php?path=...` on the Railway PHP/Apache service.
3. `public/api.php` calls `database()` from `src/bootstrap.php`. The PDO connection reads the `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, and `DB_PASSWORD` environment variables. Railway supplies these values to the hosted application; they are not committed to Git.
4. PHP executes SQL against the `fare_dispute_db` MySQL database and serializes the returned rows as JSON.
5. `public/app.js` reads the JSON response and renders the returned rows. The browser does not invent route names, stop names, fare amounts, complaint statuses, or administrator report values.

JSON is the HTTP response format between PHP and the browser. It is not the database or a replacement for SQL.

### Examples of the actual SELECT queries

**Ordered route stops — `GET /api.php?path=route-stops`:**

```sql
SELECT r.route_id, r.route_name, rs.stop_order, s.stop_id, s.stop_name
FROM ROUTE_STOP rs
JOIN ROUTE r ON r.route_id = rs.route_id
JOIN STOP s ON s.stop_id = rs.stop_id
ORDER BY r.route_name, rs.stop_order;
```

**Stop catalogue — `GET /api.php?path=stops`:**

```sql
SELECT stop_id, stop_name, area
FROM STOP
ORDER BY stop_name;
```

**Approved fare records — `GET /api.php?path=fares`:**

The following is the route-specific SQL join and effective-date predicate used by this handler. The unfiltered catalogue adds a CTE that checks that each returned route has complete active fare coverage for every downstream stop pair.

```sql
SELECT f.fare_id, f.route_id, r.route_name,
       f.from_stop_id, f.to_stop_id,
       sf.stop_name AS boarding_stop,
       st.stop_name AS destination_stop,
       f.approved_fare, f.effective_from, f.effective_to
FROM FARE f
JOIN ROUTE r ON r.route_id = f.route_id
JOIN STOP sf ON sf.stop_id = f.from_stop_id
JOIN STOP st ON st.stop_id = f.to_stop_id
WHERE f.effective_from <= CURDATE()
  AND (f.effective_to IS NULL OR f.effective_to >= CURDATE());
```

The full `fares` endpoint also checks ordered downstream stop-pair coverage before returning the public full-route catalogue. The route endpoint excludes routes that do not yet have active fares for every downstream stop pair. This is why an incomplete route can remain visible to an administrator as a Draft but not appear in passenger fare lookup.

**Complaint tracking — parameterized query in `public/api.php`:**

```sql
SELECT c.tracking_number, c.status, c.journey_date, c.filed_at,
       r.route_name,
       sf.stop_name AS boarding_stop,
       st.stop_name AS destination_stop
FROM COMPLAINT c
JOIN `USER` p ON p.user_id = c.passenger_id
JOIN FARE f ON f.fare_id = c.fare_id
JOIN ROUTE r ON r.route_id = f.route_id
JOIN STOP sf ON sf.stop_id = f.from_stop_id
JOIN STOP st ON st.stop_id = f.to_stop_id
WHERE c.tracking_number = ?
  AND LOWER(p.email) = LOWER(?);
```

The two question marks are bound parameters supplied by the PHP prepared statement; they are not text concatenated into SQL.

**Database views used for reports:**

```sql
SELECT route_name, total_complaints, avg_overcharge
FROM v_route_disputes
ORDER BY total_complaints DESC, avg_overcharge DESC;

SELECT operator_name, operator_status, total_complaints, total_overcharge
FROM v_operator_complaints
ORDER BY total_complaints DESC, total_overcharge DESC;
```

Open `public/api.php` to see the request handlers and SQL, `src/bootstrap.php` to see the PDO connection, and `public/app.js` to see the browser requests and rendering.

## 3. Create, Read, Update, and Delete

### From the Fareline web UI

- **Passengers:** registration inserts a Passenger account into `USER`; login reads that account and verifies its password hash. A passenger can create, read, update, and delete their own complaint subject to ownership and case-status rules. Evidence files are handled through the complaint-photo workflow.
- **Administrators:** the Admin Desk supports CRUD for operators, routes, stops, buses, route-stop links, and fares. These operations call the `manage/*` API routes and execute SQL against MySQL.
- **Review history:** an administrator inserts a `COMPLAINT_REVIEW` decision. The database trigger synchronizes the complaint's current status. The review history is append-only in the application so that decisions remain auditable.
- **Relationships matter:** MySQL foreign keys may reject a delete when other records depend on that row. This is expected referential-integrity behavior, not a broken Delete button.

The API uses authenticated sessions, administrator-role checks, CSRF validation, server-side input validation, and prepared SQL statements. A passenger cannot grant themselves the Admin role through public registration.

### SQL demonstration

`scripts/lab-crud.sql` performs `INSERT`, `SELECT`, `UPDATE`, and `DELETE` on `BUS_OPERATOR` inside one transaction, then ends with `ROLLBACK`. It is designed to demonstrate the four SQL operations without leaving a test row in the production database. Follow `docs/LAB-PC-SQL-DEMO.md` for the XAMPP MySQL client connection steps.

The automated database workflow imports the canonical SQL into a disposable MySQL 8.4 database, runs `scripts/test-crud-all-tables.sql` transactionally against all ten tables, and runs `scripts/assert-database-schema.sql`. It does not run the destructive import against the Railway production database.

## 4. Using phpMyAdmin to control the complete database

Open [Railway phpMyAdmin](https://phpmyadmin-production-daea4807.up.railway.app/). The login form is served by the deployed phpMyAdmin service; the Railway service is configured to connect to the Railway MySQL host and port.

Use the MySQL credentials from the Railway project's **production → MySQL → Variables** section. The login form defaults to the `root` username; use the matching MySQL root password (`MYSQL_ROOT_PASSWORD`). Keep credentials private and never add them to GitHub or screenshots.

After login:

1. Select the `fare_dispute_db` database.
2. Use **Structure** to inspect the ten tables and four views.
3. Open a table and use **Browse** to inspect stored rows.
4. Use **SQL** to run SELECT/INSERT/UPDATE/DELETE statements.
5. Use **Export** before making risky changes. The **Import** tab is for restoring a known backup or setting up a separate test database.

A root-level phpMyAdmin session can administer the database objects and rows directly: tables, views, indexes, triggers, and constraints. The Fareline Admin Desk is deliberately narrower and exposes the application-approved transport master-data workflows.

### Creating an Admin account

1. Register the intended person through Fareline's normal account form. This creates a Passenger row in the existing USER table and PHP hashes the password automatically.
2. Sign in to Railway phpMyAdmin with the trusted MySQL database-administrator credentials and select the fare_dispute_db database.
3. Run the following statement, replacing the email with the registered account's exact email:

   ```sql
   UPDATE `USER`
   SET role = 'Admin'
   WHERE LOWER(email) = LOWER('newadmin@example.com')
     AND role = 'Passenger';

   SELECT user_id, full_name, email, role
   FROM `USER`
   WHERE LOWER(email) = LOWER('newadmin@example.com');
   ```

4. Confirm that exactly the intended account is shown with role Admin. The user must sign out and sign in again so the application session reads the updated role.

This operation changes only the existing USER.role value. It does not add a table, column, or third application role. Only a trusted MySQL database administrator should be allowed to run it. Do not change an account that owns active FARE.managed_by references to Passenger without first arranging a valid administrator to manage those fares.


**Do not import `fare_dispute_redressal.sql` into the live production database as a routine update.** It is the clean-install schema and seed-data file and begins by recreating the database. Use it only for a disposable or intentionally rebuilt database after confirming that no records need to be preserved.

## 5. Live updates after database changes

The live Fareline UI refreshes route, ordered-stop, stop, fare, bus, complaint, and review data in the background every 30 seconds and when the browser tab becomes active again. A submitted tracking result is re-queried too. It pauses view refresh while a form is being edited or a dialog is open, so unsaved input is not replaced. Reload the page after a direct phpMyAdmin change only when you need to bypass that editing safeguard.

The GitHub Pages overview is read-only. Its browser requests the current route, stop, and fare rows from the production API on page load, re-checks while the page remains open, and does not publish or fall back to a checked-in catalogue snapshot. Its API CORS permission is limited to public GET requests for those catalogue resources from the project's GitHub Pages origin.

## 6. Suggested project walkthrough

1. Open the proposal and ERD PDF, then show the reconciliation document and canonical SQL file.
2. Open phpMyAdmin, select `fare_dispute_db`, and show the database tables, views, and sample rows.
3. Open the live Fareline site and demonstrate a route/boarding-stop/destination-stop fare lookup.
4. Sign in with the provisioned administrator account. Open Admin Desk and demonstrate Create, Read, Update, and Delete on a safe test master-data record; remove the test record afterwards.
5. Show a passenger complaint and its tracking number, then show the administrator review history and status update.
6. Open `public/app.js`, `public/api.php`, and `src/bootstrap.php` to explain the browser → PHP API → PDO → SQL/MySQL → JSON → browser path.
7. Show `scripts/lab-crud.sql` and explain the transaction and final rollback.

The live complaint examples are course demonstration records, not verified passenger allegations. Explain them as synthetic course data if asked.
