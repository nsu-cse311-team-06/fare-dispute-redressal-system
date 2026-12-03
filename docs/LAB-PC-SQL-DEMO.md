# Fareline â€” Beginner's Lab Guide: Run SQL CRUD with XAMPP and Railway

## What you will do

In this practical, you will connect to the project's **live Railway MySQL database** using the MySQL command-line program included with XAMPP. You will then run one short SQL file to demonstrate the four CRUD operations on the `BUS_OPERATOR` table.

| CRUD operation | SQL command | What it does |
|---|---|---|
| Create | `INSERT` | Adds a new bus operator record |
| Read | `SELECT` | Displays the record |
| Update | `UPDATE` | Changes the record's status |
| Delete | `DELETE` | Removes the record |

**Important:** The script uses a transaction and ends with `ROLLBACK`. This reverses the practical's temporary changes, so the test record is not kept in the live database. Do not remove the `ROLLBACK` line.

## Before you begin

You need:

- A lab PC with XAMPP already installed
- An internet connection
- The Fareline project files downloaded to the lab PC
- The Railway database connection details supplied by your project team

You do **not** need to start Apache or MySQL in the XAMPP Control Panel for this practical. We are using XAMPP's MySQL client to connect to the online Railway database, not the PC's local database.

## Step 1 â€” Download the project

1. Open the project repository: https://github.com/nsu-cse311-team-06/fare-dispute-redressal-system
2. Click the green **Code** button.
3. Select **Download ZIP**.
4. Open your Downloads folder.
5. Right-click the downloaded ZIP file and choose **Extract All**.
6. Open the extracted project folder. Find the `scripts` folder, then make sure you can see the file named `lab-crud.sql`.

Keep this folder open. You will need its full location in Step 4.

## Step 2 â€” Get the database connection details

1. Open the Railway project: https://railway.com/project/b363abd9-ec5b-4823-ba9f-b4683e7f86e6
2. Select the **production** environment.
3. Open the **MySQL** service.
4. Open its **Variables** section.
5. Privately note the values of `MYSQLUSER` and `MYSQLPASSWORD`. These are your database username and password. Do not share them with anyone or put them in a screenshot.

The connection endpoint for the currently configured TCP proxy is:

- Host: `centerbeam.proxy.rlwy.net`
- Port: `38084`

Do not publish the password in GitHub, messages, screenshots, or the SQL file.

## Step 3 â€” Open the XAMPP MySQL command line

1. On Windows, press the **Windows key**.
2. Type `Command Prompt`.
3. Open **Command Prompt** (the black terminal window).
4. Copy this command, paste it into Command Prompt, and press **Enter**:

```bat
cd /d C:\xampp\mysql\bin
```

This changes the terminal to the folder containing XAMPP's MySQL client.

5. Now copy this connection command:

```bat
mysql.exe --host=centerbeam.proxy.rlwy.net --port=38084 --user=MYSQLUSER --password --default-character-set=utf8mb4
```

6. Before running it, replace only `MYSQLUSER` with the actual username you noted in Step 2. Keep `--password` in the command.
7. Press **Enter**.
8. When you see `Enter password:`, type or paste the Railway `MYSQLPASSWORD` and press **Enter**.

**Password tip:** The terminal may not show letters, dots, or asterisks while you type the password. This is normal. Type the password carefully and press Enter.

If the connection succeeds, you should see a MySQL welcome message and a prompt similar to:

```text
mysql>
```

You are now connected to the online database. Keep this window open.

## Step 4 â€” Run the CRUD practical file

At the `mysql>` prompt, run the SQL file using the `SOURCE` command.

1. Return to the extracted project folder from Step 1.
2. Open the `scripts` folder.
3. Find `lab-crud.sql`.
4. Copy or note the file's full path. For example, if the extracted folder is in Downloads, the path may look like this:

```text
C:/Users/Student/Downloads/fare-dispute-redressal-system-main/scripts/lab-crud.sql
```

Your actual Windows username and extracted folder name may be different. Use the path that exists on your PC.

5. At the `mysql>` prompt, type `SOURCE `, then paste the file path and finish with a semicolon. For example:

```sql
SOURCE C:/Users/Student/Downloads/fare-dispute-redressal-system-main/scripts/lab-crud.sql;
```

6. Press **Enter** and wait for the commands to finish.

**Path reminder:** In the `SOURCE` command, use forward slashes `/` in the path, as shown above. Keep the space after `SOURCE` and the semicolon at the end.

## Step 5 â€” Understand what the output means

The SQL file performs the operations in this order:

1. **INSERT (Create):** Adds a temporary operator named `Lab Practical Test Operator`.
2. **SELECT (Read):** Displays the newly inserted operator. You should see its details in a result table.
3. **UPDATE:** Changes that operator's status from `Active` to `Suspended`.
4. **SELECT:** Displays the record again so you can show that the status changed.
5. **DELETE:** Deletes the temporary operator.
6. **SELECT:** Checks for the operator again. You should see `Empty set`, meaning the row is no longer present in the current transaction.
7. **ROLLBACK:** Reverses the transaction so the live database is left as it was before the practical.

The `operator_id` is captured automatically by the script. You do not need to make up an ID or edit the SQL.

## Step 6 â€” Show the live Fareline application

1. Open a web browser on the lab PC.
2. Visit https://fareline-production.up.railway.app/
3. Explain that the application has a frontend, a PHP backend, and a Railway MySQL database.
4. Explain that the PHP backend communicates with the database, while this practical uses the XAMPP MySQL client to demonstrate SQL commands directly.

## Common problems

| What you see | What to check |
|---|---|
| `'mysql.exe' is not recognized` | Make sure you completed Step 3 and are inside `C:\xampp\mysql\bin`. |
| `Access denied for user` | Check the Railway username and password. Make sure you used the value of `MYSQLUSER` and typed `MYSQLPASSWORD` correctly. |
| `Can't connect to MySQL server` | Check your internet connection and confirm the Railway MySQL TCP proxy is enabled and its host and port are still correct. |
| `Unknown database 'fare_dispute_db'` | Confirm that you connected to the project's Railway MySQL service, not a local MySQL server or a different database. |
| `Failed to open file` after SOURCE | Check the extracted folder name and file path. Make sure the file is named `lab-crud.sql` and use forward slashes in the path. |
| `Table 'BUS_OPERATOR' doesn't exist` | Confirm that you are connected to the correct project database and that the project's schema has been imported. Do not create or alter tables during this practical. |

If a command fails, stop and ask the project team to check the connection or database setup. Do not paste database passwords into chat or screenshots.

## Security after the practical

The TCP proxy is a public network endpoint. After the class, ask the project administrator to disable or remove the proxy if remote SQL access is no longer required. Keep the Railway database credentials private.

## What to explain to the instructor

- **CREATE:** `INSERT` adds a new row to `BUS_OPERATOR`.
- **READ:** `SELECT` retrieves the row.
- **UPDATE:** `UPDATE` changes the row's status.
- **DELETE:** `DELETE` removes the row.
- **ROLLBACK:** Cancels the transaction so the temporary practical changes are not saved.

