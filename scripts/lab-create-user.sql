-- Run ONCE using the Railway MySQL administrator account.
-- Replace the password with a long random password before executing.
-- This creates a limited SQL-only account for the lab PC.
CREATE USER IF NOT EXISTS 'fareline_lab'@'%' IDENTIFIED BY 'REPLACE_WITH_A_LONG_RANDOM_PASSWORD';
ALTER USER 'fareline_lab'@'%' IDENTIFIED BY 'REPLACE_WITH_A_LONG_RANDOM_PASSWORD';
GRANT SELECT, INSERT, UPDATE, DELETE ON fare_dispute_db.* TO 'fareline_lab'@'%';
FLUSH PRIVILEGES;
SHOW GRANTS FOR 'fareline_lab'@'%';
