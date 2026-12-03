# Fareline — Lab PC SQL Practical (Railway / Option A)

## What this setup does

- The live PHP application runs on Railway: https://fareline-production.up.railway.app/
- The MySQL database also runs on Railway. The lab PC connects to that same production database.
- Use the **XAMPP MySQL command-line client already installed on the lab PC**. No additional SQL editor is required.
- Do not start the lab PC's local MySQL service. The XAMPP client connects over the network to Railway.
- The practical executes actual MySQL SELECT, INSERT, UPDATE, and DELETE statements on all 10 project tables. The CRUD test verifies each stage and rolls back its temporary rows.

## 1. Get the project SQL files on the lab PC

Clone or download the repository:
https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system

Keep the repository folder on the lab PC. It must contain:
- scripts/lab-verify.sql
- scripts/lab-crud.sql
- scripts/lab-create-user.sql

For example, assume the folder is C:\Users\Student\Documents\fare-dispute-redressal-system. Replace this sample path with the actual folder in the SOURCE commands below.

## 2. Get the Railway database connection details

Open the Railway project:
https://railway.com/project/b363abd9-ec5b-4823-ba9f-b4683e7f86e6

1. Select the production environment.
2. Open the MySQL service, then Variables.
3. Privately note MYSQLUSER and MYSQLPASSWORD. Never paste the password into GitHub, screenshots, or a public chat.
4. Open the Fareline service, then Variables, and note DB_NAME. The SQL files currently use fare_dispute_db. If DB_NAME differs, update the USE fare_dispute_db; line at the top of each lab SQL file before executing it.
5. Public MySQL TCP endpoint:
   - Host: centerbeam.proxy.rlwy.net
   - Port: 38084
   - Destination: MySQL port 3306

The TCP proxy must remain enabled during the practical.

## 3. Connect using XAMPP's MySQL client

On the lab PC, open Command Prompt and run:

    cd /d C:\xampp\mysql\bin
    mysql.exe --host=centerbeam.proxy.rlwy.net --port=38084 --user=MYSQLUSER --password --default-character-set=utf8mb4

Replace MYSQLUSER with the exact value from Railway's MySQL Variables. When prompted, type MYSQLPASSWORD. The password will not be displayed while typing.

If XAMPP is installed elsewhere, change the cd path to that installation's mysql\bin directory. This workflow does not require starting MySQL in the XAMPP Control Panel.

After the MySQL prompt appears, run:

    USE fare_dispute_db;
    SELECT DATABASE();
    SHOW TABLES;

If the database does not exist, stop and check DB_NAME in the Fareline service Variables. Do not create a second database.

This connection is to Railway, not localhost. The lab PC's local MySQL server is not used.

## 4. Recommended: create a restricted SQL account

1. Connect using the Railway MySQL administrator credentials.
2. At the MySQL prompt, run the account script using the full local repository path:

    SOURCE C:/Users/Student/Documents/fare-dispute-redressal-system/scripts/lab-create-user.sql;

3. Before running it, open scripts/lab-create-user.sql in a text editor and replace both occurrences of REPLACE_WITH_A_LONG_RANDOM_PASSWORD with the same long random password. Do not commit the edited file.
4. Exit with exit; and reconnect:

    mysql.exe --host=centerbeam.proxy.rlwy.net --port=38084 --user=fareline_lab --password --default-character-set=utf8mb4

5. Enter the restricted account password when prompted.

The account receives only SELECT, INSERT, UPDATE, and DELETE permissions on fare_dispute_db.*. If Railway does not permit CREATE USER or GRANT, keep the administrator credentials private and use them only as necessary for the practical.

## 5. Run SQL verification

At the MySQL prompt, execute:

    USE fare_dispute_db;
    SOURCE C:/Users/Student/Documents/fare-dispute-redressal-system/scripts/lab-verify.sql;

Change the sample folder path to the actual repository location.

The read-only script displays:
- Row counts for all 10 tables.
- Foreign-key and relationship consistency checks.
- Fare, route, boarding-stop, and destination-stop consistency.
- Passenger and administrator role checks.
- Row counts for all 4 database views.
- Recent complaint and review records.

Relationship checks should report zero failures, and the views should contain records.

## 6. Demonstrate all four CRUD operations on all ten tables

At the MySQL prompt, run:

    SOURCE C:/Users/Student/Documents/fare-dispute-redressal-system/scripts/lab-crud.sql;

Change the sample folder path to the actual repository location.

The script performs direct SQL operations in this order:

1. CREATE: inserts a linked test record set across all 10 tables while respecting foreign keys and triggers.
2. READ: uses SELECT statements to prove the inserted records exist.
3. UPDATE: changes a field in every table and selects the changed values.
4. DELETE: deletes the test rows in foreign-key-safe order and verifies they are gone.
5. ROLLBACK: restores the database to its exact pre-test state.

The final result should display:

    CRUD TEST PASSED; ALL TEST ROWS ROLLED BACK

This is a SQL-only practical. The XAMPP client sends SQL statements directly to MySQL. No JSON payload, browser API tester, or local database is used for the CRUD demonstration.

## 7. Show the live application

Open https://fareline-production.up.railway.app/ in the lab PC browser. The website's PHP backend connects to the same Railway MySQL database queried from the XAMPP client.

For the SQL portion, keep the Command Prompt/MySQL session visible and show the actual SQL statements and result sets. The website demonstrates the frontend and backend; XAMPP's MySQL client demonstrates direct database CRUD.

## 8. Security after the lab

The TCP proxy is a public network endpoint. Keep database passwords private, use the restricted fareline_lab account where possible, and disable or remove the TCP proxy after class if direct remote SQL access is no longer needed. Never commit Railway credentials or the edited password-bearing SQL file.
