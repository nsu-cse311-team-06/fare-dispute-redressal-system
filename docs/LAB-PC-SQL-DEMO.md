# Fareline ? Lab PC SQL Demo (Railway / Option A)

## What this setup does

- The live PHP application stays on Railway: https://fareline-production.up.railway.app/
- The MySQL database stays on Railway. No local MySQL server or local copy of the database is needed on the lab PC.
- You execute real MySQL statements from a SQL editor on the lab PC. The queries run against the same database used by the live website.
- The SQL practical uses SELECT, INSERT, UPDATE, and DELETE on all 10 project tables. It verifies each stage and rolls back its temporary test rows, preserving the course dataset.

## 1. Get a SQL editor on the lab PC

Use HeidiSQL portable (no local database server required): https://www.heidisql.com/download.php

Download/run HeidiSQL on the lab PC. You do not need to install XAMPP or start a local MySQL service. XAMPP's mysql.exe command-line client also works if it is already installed.

## 2. Get the Railway database connection details

Sign in to Railway and open this project:

https://railway.com/project/b363abd9-ec5b-4823-ba9f-b4683e7f86e6

1. Select the production environment.
2. Open the MySQL service.
3. Open Variables. Keep this page private; never copy passwords into GitHub, screenshots, or a public chat.
4. Note MYSQLUSER and MYSQLPASSWORD.
5. Open the Fareline service ? Variables and note DB_NAME (the database name used by the website). The current SQL scripts use fare_dispute_db; if your DB_NAME differs, replace that database name in the SQL files before running them.
6. The public SQL endpoint is centerbeam.proxy.rlwy.net, port 38084, forwarding to MySQL port 3306. The TCP proxy is enabled for the lab connection.

## 3. Connect HeidiSQL to Railway

Create a new session with these settings:

| Setting | Value |
|---|---|
| Network type | MySQL (TCP/IP) |
| Hostname / IP | centerbeam.proxy.rlwy.net |
| User | MYSQLUSER from Railway MySQL Variables |
| Password | MYSQLPASSWORD from Railway MySQL Variables |
| Port | 38084 |
| Database | DB_NAME from Fareline Variables |
| Client character set | utf8mb4 |

Click Open. This connects to Railway, not localhost. If the connection fails, check that the TCP proxy is still active, the host and port are exact, and the username/password were copied from the MySQL service (not the Fareline service).

## 4. (Recommended) Create a restricted lab SQL account

Do not use the MySQL administrator account for the actual presentation if you can avoid it.

1. First connect once with MYSQLUSER / MYSQLPASSWORD.
2. Open scripts/lab-create-user.sql in HeidiSQL's query editor.
3. Replace both occurrences of REPLACE_WITH_A_LONG_RANDOM_PASSWORD with the same long random password. Do not commit the edited file.
4. Execute the SQL.
5. Create a second HeidiSQL session using username fareline_lab and the password you just set. Keep the same host, port, and database.
6. Use this restricted account for the rest of the demo. It has only SELECT, INSERT, UPDATE, and DELETE permissions on the project database.

If Railway's MySQL administrator does not permit CREATE USER or GRANT, keep the administrator session private and use it only for the practical.

## 5. Run the SQL verification

Open scripts/lab-verify.sql in HeidiSQL and execute it.

It displays:
- All 10 table row counts.
- Orphaned foreign-key relationship checks.
- Fare/route/boarding-stop/destination-stop consistency checks.
- Complaint passenger/admin role checks.
- Row counts for all 4 views.
- Recent complaint and review records.

The relationship checks should return 0 failures. The views should return populated records.

## 6. Demonstrate all four CRUD operations

Open scripts/lab-crud.sql in HeidiSQL and execute the whole file.

The SQL file performs actual statements in this order:

1. CREATE: inserts a connected test record set across all 10 tables, respecting foreign keys and triggers.
2. READ: uses SELECT to prove the inserted records exist.
3. UPDATE: changes a field in every table and uses SELECT to verify the changes.
4. DELETE: deletes the test rows in foreign-key-safe order and uses SELECT to prove they are gone.
5. ROLLBACK: restores the database to its exact pre-test state.

The final result should say CRUD TEST PASSED; ALL TEST ROWS ROLLED BACK. The result sets show the affected record counts for every table. This is a repeatable SQL-only practical; no JSON payload, API client, or local database is involved.

## 7. Show the live application

Open https://fareline-production.up.railway.app/ in the lab PC browser. This proves the deployed application is accessible independently of your laptop. The website's PHP backend connects to the same Railway MySQL database.

For the SQL portion, use HeidiSQL's query editor and show the actual SQL statements and their result grids. Do not use a JSON viewer or API testing tool as the database CRUD demonstration.

## 8. Security after the lab

The TCP proxy is a public network endpoint. Keep the database password private, use the restricted fareline_lab account, and remove the TCP proxy after the class if you no longer need direct remote SQL access. Do not put any Railway credentials in the repository.
