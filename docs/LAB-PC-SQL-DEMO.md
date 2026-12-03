# Fareline — Lab PC CRUD Practical (XAMPP + Railway)

## Goal

Demonstrate the four basic SQL CRUD operations against the live Railway MySQL database from a lab PC:

- CREATE — INSERT
- READ — SELECT
- UPDATE — UPDATE
- DELETE — DELETE

The practical uses one independent table, BUS_OPERATOR, so the SQL is short and easy to explain. This is a classroom CRUD demonstration, not a full database audit. The other project tables and their existing course data are not modified.

## 1. Connect from XAMPP

Open the Railway project:
https://railway.com/project/b363abd9-ec5b-4823-ba9f-b4683e7f86e6

In the production environment, open the MySQL service's Variables and privately copy MYSQLUSER and MYSQLPASSWORD. The TCP endpoint for the enabled proxy is:

- Host: centerbeam.proxy.rlwy.net
- Port: 38084

On the lab PC, open Command Prompt and run:

    cd /d C:\xampp\mysql\bin
    mysql.exe --host=centerbeam.proxy.rlwy.net --port=38084 --user=MYSQLUSER --password --default-character-set=utf8mb4

Replace MYSQLUSER with the actual Railway value. Enter MYSQLPASSWORD when prompted. Do not put the password in the command, SQL file, GitHub, or screenshots.

You do not need to start MySQL in the XAMPP Control Panel. The XAMPP client connects to Railway, not localhost.

Select the database:

    USE fare_dispute_db;

## 2. Run the four CRUD operations

Clone or download the project:
https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system

At the MySQL prompt, run the single practical script (replace the example path with the actual repository location):

    SOURCE C:/Users/Student/Documents/fare-dispute-redressal-system/scripts/lab-crud.sql;

The script contains only the basic operations:

    INSERT INTO BUS_OPERATOR ...;
    SELECT * FROM BUS_OPERATOR ...;
    UPDATE BUS_OPERATOR ...;
    DELETE FROM BUS_OPERATOR ...;

It displays the inserted row, displays the updated row, then confirms that the row is no longer found after DELETE. The script wraps the operations in a transaction and finishes with ROLLBACK, so the temporary classroom record does not remain in the Railway database.

## 3. Show the live app

Open https://fareline-production.up.railway.app/ in the lab PC browser. Explain that the PHP backend connects to the same Railway MySQL database. Use the XAMPP MySQL console to demonstrate direct SQL CRUD.

## Security

The TCP proxy is a public network endpoint. Keep database credentials private and disable/remove the proxy after the class if remote SQL access is no longer needed.