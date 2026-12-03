-- Fareline: simple CRUD practical using one independent table.
USE fare_dispute_db;

START TRANSACTION;

-- CREATE
INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
VALUES ('Lab Practical Test Operator', 'LAB-CRUD-2026', '01700000000', 'Active');

SET @operator_id = LAST_INSERT_ID();

-- READ
SELECT * FROM BUS_OPERATOR WHERE operator_id = @operator_id;

-- UPDATE
UPDATE BUS_OPERATOR
SET status = 'Suspended'
WHERE operator_id = @operator_id;

SELECT * FROM BUS_OPERATOR WHERE operator_id = @operator_id;

-- DELETE
DELETE FROM BUS_OPERATOR WHERE operator_id = @operator_id;

SELECT * FROM BUS_OPERATOR WHERE operator_id = @operator_id;

-- Keep the Railway database unchanged after the practical.
ROLLBACK;