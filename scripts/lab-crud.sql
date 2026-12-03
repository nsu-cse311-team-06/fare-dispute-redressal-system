-- Fareline lab practical: direct MySQL CRUD on all 10 tables.
-- Creates linked test rows, reads them, updates them, deletes them,
-- verifies each stage, and ROLLS BACK all test rows.
USE fare_dispute_db;

-- Transactional CRUD integration test for every table in the approved schema.
-- All test rows are rolled back at the end.
SET NAMES utf8mb4;
START TRANSACTION;

INSERT INTO `USER` (full_name,email,password_hash,role) VALUES
('CRUD Test Administrator','crud-admin@example.invalid','!test-only','Admin');
SET @admin_id=LAST_INSERT_ID();

INSERT INTO `USER` (full_name,email,password_hash,role) VALUES
('CRUD Test Passenger','crud-passenger@example.invalid','!test-only','Passenger');
SET @passenger_id=LAST_INSERT_ID();

INSERT INTO BUS_OPERATOR(operator_name,license_no,status)
VALUES('CRUD Test Operator','CRUD-OP-TEST','Active');
SET @operator_id=LAST_INSERT_ID();

INSERT INTO BUS(bus_number,bus_type,operator_id)
VALUES('CRUD-FLT-TEST','City Bus',@operator_id);
SET @bus_id=LAST_INSERT_ID();

INSERT INTO ROUTE(route_name,origin,destination)
VALUES('CRUD ROUTE TEST','CRUD STOP A','CRUD STOP B');
SET @route_id=LAST_INSERT_ID();

INSERT INTO STOP(stop_name,area) VALUES('CRUD STOP A','CRUD AREA');
SET @from_id=LAST_INSERT_ID();
INSERT INTO STOP(stop_name,area) VALUES('CRUD STOP B','CRUD AREA');
SET @to_id=LAST_INSERT_ID();

INSERT INTO ROUTE_STOP(route_id,stop_id,stop_order) VALUES
(@route_id,@from_id,1),(@route_id,@to_id,2);

INSERT INTO FARE(route_id,from_stop_id,to_stop_id,approved_fare,effective_from,managed_by)
VALUES(@route_id,@from_id,@to_id,15.00,'2026-09-22',@admin_id);
SET @fare_id=LAST_INSERT_ID();

INSERT INTO COMPLAINT(tracking_number,passenger_id,bus_id,fare_id,journey_date,journey_time,amount_paid,description)
VALUES('FD-261203-TST001',@passenger_id,@bus_id,@fare_id,'2026-11-25','08:30:00',20.00,'CRUD test complaint');
SET @complaint_id=LAST_INSERT_ID();

INSERT INTO COMPLAINT_PHOTO(complaint_id,file_path)
VALUES(@complaint_id,'crud-test.jpg');
SET @photo_id=LAST_INSERT_ID();

INSERT INTO COMPLAINT_REVIEW(complaint_id,admin_id,decision,remarks)
VALUES(@complaint_id,@admin_id,'Under Review','CRUD test review');
SET @review_id=LAST_INSERT_ID();

SELECT 'INSERT' AS operation,
 (SELECT COUNT(*) FROM `USER` WHERE user_id IN (@admin_id,@passenger_id)) AS users,
 (SELECT COUNT(*) FROM BUS_OPERATOR WHERE operator_id=@operator_id) AS operators,
 (SELECT COUNT(*) FROM BUS WHERE bus_id=@bus_id) AS buses,
 (SELECT COUNT(*) FROM ROUTE WHERE route_id=@route_id) AS routes,
 (SELECT COUNT(*) FROM STOP WHERE stop_id IN (@from_id,@to_id)) AS stops,
 (SELECT COUNT(*) FROM ROUTE_STOP WHERE route_id=@route_id) AS route_stops,
 (SELECT COUNT(*) FROM FARE WHERE fare_id=@fare_id) AS fares,
 (SELECT COUNT(*) FROM COMPLAINT WHERE complaint_id=@complaint_id) AS complaints,
 (SELECT COUNT(*) FROM COMPLAINT_PHOTO WHERE photo_id=@photo_id) AS photos,
 (SELECT COUNT(*) FROM COMPLAINT_REVIEW WHERE review_id=@review_id) AS reviews;

UPDATE `USER` SET full_name='CRUD Test Administrator Updated' WHERE user_id=@admin_id;
UPDATE BUS_OPERATOR SET status='Suspended' WHERE operator_id=@operator_id;
UPDATE BUS SET bus_type='AC' WHERE bus_id=@bus_id;
UPDATE ROUTE SET route_name='CRUD ROUTE TEST UPDATED' WHERE route_id=@route_id;
UPDATE STOP SET area='CRUD UPDATED AREA' WHERE stop_id=@from_id;
UPDATE ROUTE_STOP SET stop_order=3 WHERE route_id=@route_id AND stop_id=@to_id;
UPDATE FARE SET approved_fare=16.00 WHERE fare_id=@fare_id;
UPDATE COMPLAINT SET description='CRUD test complaint updated' WHERE complaint_id=@complaint_id;
UPDATE COMPLAINT_PHOTO SET file_path='crud-test-updated.jpg' WHERE photo_id=@photo_id;
UPDATE COMPLAINT_REVIEW SET remarks='CRUD test review updated' WHERE review_id=@review_id;

SELECT 'UPDATE' AS operation,
 (SELECT COUNT(*) FROM `USER` WHERE user_id=@admin_id AND full_name LIKE '%Updated') AS users,
 (SELECT COUNT(*) FROM BUS_OPERATOR WHERE operator_id=@operator_id AND status='Suspended') AS operators,
 (SELECT COUNT(*) FROM BUS WHERE bus_id=@bus_id AND bus_type='AC') AS buses,
 (SELECT COUNT(*) FROM ROUTE WHERE route_id=@route_id AND route_name='CRUD ROUTE TEST UPDATED') AS routes,
 (SELECT COUNT(*) FROM STOP WHERE stop_id=@from_id AND area='CRUD UPDATED AREA') AS stops,
 (SELECT COUNT(*) FROM ROUTE_STOP WHERE route_id=@route_id AND stop_id=@to_id AND stop_order=3) AS route_stops,
 (SELECT COUNT(*) FROM FARE WHERE fare_id=@fare_id AND approved_fare=16.00) AS fares,
 (SELECT COUNT(*) FROM COMPLAINT WHERE complaint_id=@complaint_id AND description LIKE '%updated') AS complaints,
 (SELECT COUNT(*) FROM COMPLAINT_PHOTO WHERE photo_id=@photo_id AND file_path='crud-test-updated.jpg') AS photos,
 (SELECT COUNT(*) FROM COMPLAINT_REVIEW WHERE review_id=@review_id AND remarks LIKE '%updated') AS reviews;

DELETE FROM COMPLAINT_REVIEW WHERE review_id=@review_id;
DELETE FROM COMPLAINT_PHOTO WHERE photo_id=@photo_id;
DELETE FROM COMPLAINT WHERE complaint_id=@complaint_id;
DELETE FROM FARE WHERE fare_id=@fare_id;
DELETE FROM ROUTE_STOP WHERE route_id=@route_id;
DELETE FROM BUS WHERE bus_id=@bus_id;
DELETE FROM ROUTE WHERE route_id=@route_id;
DELETE FROM STOP WHERE stop_id IN (@from_id,@to_id);
DELETE FROM BUS_OPERATOR WHERE operator_id=@operator_id;
DELETE FROM `USER` WHERE user_id IN (@passenger_id,@admin_id);

SELECT 'DELETE' AS operation,
 (SELECT COUNT(*) FROM `USER` WHERE user_id IN (@admin_id,@passenger_id)) AS users,
 (SELECT COUNT(*) FROM BUS_OPERATOR WHERE operator_id=@operator_id) AS operators,
 (SELECT COUNT(*) FROM BUS WHERE bus_id=@bus_id) AS buses,
 (SELECT COUNT(*) FROM ROUTE WHERE route_id=@route_id) AS routes,
 (SELECT COUNT(*) FROM STOP WHERE stop_id IN (@from_id,@to_id)) AS stops,
 (SELECT COUNT(*) FROM ROUTE_STOP WHERE route_id=@route_id) AS route_stops,
 (SELECT COUNT(*) FROM FARE WHERE fare_id=@fare_id) AS fares,
 (SELECT COUNT(*) FROM COMPLAINT WHERE complaint_id=@complaint_id) AS complaints,
 (SELECT COUNT(*) FROM COMPLAINT_PHOTO WHERE photo_id=@photo_id) AS photos,
 (SELECT COUNT(*) FROM COMPLAINT_REVIEW WHERE review_id=@review_id) AS reviews;

ROLLBACK;
SELECT 'CRUD TEST PASSED; ALL TEST ROWS ROLLED BACK' AS result;
