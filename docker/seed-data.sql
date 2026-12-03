-- Fareline sample-data repair.
-- Safe to run repeatedly: inserts only the sample rows that are missing.
-- This file contains DML only. It does not DROP/CREATE databases or tables.
-- Existing non-sample records are never updated or deleted.

START TRANSACTION;

-- Sample users and operators from the approved project SQL, inserted only if absent.
INSERT INTO `USER` (full_name, email, password_hash, phone, role)
SELECT 'Admin One', 'admin1@fareapp.com', '$2b$10$dummyhashadmin1xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', '01700000001', 'Admin'
WHERE NOT EXISTS (SELECT 1 FROM `USER` WHERE email = 'admin1@fareapp.com');

INSERT INTO `USER` (full_name, email, password_hash, phone, role)
SELECT 'Admin Two', 'admin2@fareapp.com', '$2b$10$dummyhashadmin2xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', '01700000002', 'Admin'
WHERE NOT EXISTS (SELECT 1 FROM `USER` WHERE email = 'admin2@fareapp.com');

INSERT INTO `USER` (full_name, email, password_hash, phone, role)
SELECT 'Rahim Uddin', 'rahim@example.com', '$2b$10$dummyhashpass1xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', '01811111111', 'Passenger'
WHERE NOT EXISTS (SELECT 1 FROM `USER` WHERE email = 'rahim@example.com');

INSERT INTO `USER` (full_name, email, password_hash, phone, role)
SELECT 'Nusrat Jahan', 'nusrat@example.com', '$2b$10$dummyhashpass2xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', '01822222222', 'Passenger'
WHERE NOT EXISTS (SELECT 1 FROM `USER` WHERE email = 'nusrat@example.com');

INSERT INTO `USER` (full_name, email, password_hash, phone, role)
SELECT 'Karim Hossain', 'karim@example.com', '$2b$10$dummyhashpass3xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx', '01833333333', 'Passenger'
WHERE NOT EXISTS (SELECT 1 FROM `USER` WHERE email = 'karim@example.com');

INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'Raida Paribahan', 'LIC-DHK-1001', '01911000001', 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'LIC-DHK-1001');

INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'Balaka Transport', 'LIC-DHK-1002', '01911000002', 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'LIC-DHK-1002');

INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'Anabil Enterprise', 'LIC-DHK-1003', '01911000003', 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'LIC-DHK-1003');

-- Routes.
INSERT INTO ROUTE (route_name, origin, destination)
SELECT 'Mirpur-10 to Motijheel', 'Mirpur-10', 'Motijheel'
WHERE NOT EXISTS (SELECT 1 FROM ROUTE WHERE route_name = 'Mirpur-10 to Motijheel');

INSERT INTO ROUTE (route_name, origin, destination)
SELECT 'Uttara to Gulistan', 'Uttara', 'Gulistan'
WHERE NOT EXISTS (SELECT 1 FROM ROUTE WHERE route_name = 'Uttara to Gulistan');

-- Stops.
INSERT INTO STOP (stop_name, area)
SELECT 'Mirpur-10', 'Mirpur'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Mirpur-10' AND area = 'Mirpur');

INSERT INTO STOP (stop_name, area)
SELECT 'Agargaon', 'Sher-e-Bangla Nagar'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Agargaon' AND area = 'Sher-e-Bangla Nagar');

INSERT INTO STOP (stop_name, area)
SELECT 'Farmgate', 'Tejgaon'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Farmgate' AND area = 'Tejgaon');

INSERT INTO STOP (stop_name, area)
SELECT 'Shahbag', 'Ramna'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Shahbag' AND area = 'Ramna');

INSERT INTO STOP (stop_name, area)
SELECT 'Motijheel', 'Motijheel'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Motijheel' AND area = 'Motijheel');

INSERT INTO STOP (stop_name, area)
SELECT 'Uttara', 'Uttara'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Uttara' AND area = 'Uttara');

INSERT INTO STOP (stop_name, area)
SELECT 'Gulistan', 'Gulistan'
WHERE NOT EXISTS (SELECT 1 FROM STOP WHERE stop_name = 'Gulistan' AND area = 'Gulistan');

-- BUS.bus_number is VARCHAR(20), so these identifiers are normalized to fit.
-- Operator references are resolved by the approved unique license numbers.
INSERT INTO BUS (bus_number, bus_type, operator_id)
SELECT 'BA-11-1234', 'Local', bo.operator_id
FROM BUS_OPERATOR bo
WHERE bo.license_no = 'LIC-DHK-1001'
  AND NOT EXISTS (SELECT 1 FROM BUS WHERE bus_number = 'BA-11-1234');

INSERT INTO BUS (bus_number, bus_type, operator_id)
SELECT 'BA-11-5678', 'AC', bo.operator_id
FROM BUS_OPERATOR bo
WHERE bo.license_no = 'LIC-DHK-1001'
  AND NOT EXISTS (SELECT 1 FROM BUS WHERE bus_number = 'BA-11-5678');

INSERT INTO BUS (bus_number, bus_type, operator_id)
SELECT 'HA-13-4321', 'Local', bo.operator_id
FROM BUS_OPERATOR bo
WHERE bo.license_no = 'LIC-DHK-1002'
  AND NOT EXISTS (SELECT 1 FROM BUS WHERE bus_number = 'HA-13-4321');

INSERT INTO BUS (bus_number, bus_type, operator_id)
SELECT 'CHA-15-9876', 'Express', bo.operator_id
FROM BUS_OPERATOR bo
WHERE bo.license_no = 'LIC-DHK-1003'
  AND NOT EXISTS (SELECT 1 FROM BUS WHERE bus_number = 'CHA-15-9876');

-- Route-stop links. INSERT IGNORE respects any pre-existing route/order assignment.
INSERT IGNORE INTO ROUTE_STOP (route_id, stop_id, stop_order)
SELECT r.route_id, s.stop_id, x.stop_order
FROM (
    SELECT 'Mirpur-10 to Motijheel' AS route_name, 'Mirpur-10' AS stop_name, 'Mirpur' AS area, 1 AS stop_order
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Agargaon', 'Sher-e-Bangla Nagar', 2
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Farmgate', 'Tejgaon', 3
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Shahbag', 'Ramna', 4
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Motijheel', 'Motijheel', 5
    UNION ALL SELECT 'Uttara to Gulistan', 'Uttara', 'Uttara', 1
    UNION ALL SELECT 'Uttara to Gulistan', 'Mirpur-10', 'Mirpur', 2
    UNION ALL SELECT 'Uttara to Gulistan', 'Farmgate', 'Tejgaon', 3
    UNION ALL SELECT 'Uttara to Gulistan', 'Shahbag', 'Ramna', 4
    UNION ALL SELECT 'Uttara to Gulistan', 'Gulistan', 'Gulistan', 5
) x
JOIN ROUTE r ON r.route_name = x.route_name
JOIN STOP s ON s.stop_name = x.stop_name AND s.area = x.area;

-- Fares. The trigger validates that both stops belong to the route and managed_by is Admin.
INSERT INTO FARE (route_id, from_stop_id, to_stop_id, approved_fare, effective_from, effective_to, managed_by)
SELECT r.route_id, sf.stop_id, st.stop_id, x.approved_fare, '2026-01-01', NULL, u.user_id
FROM (
    SELECT 'Mirpur-10 to Motijheel' AS route_name, 'Mirpur-10' AS from_stop, 'Motijheel' AS to_stop, 40.00 AS approved_fare, 'admin1@fareapp.com' AS admin_email
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Mirpur-10', 'Farmgate', 25.00, 'admin1@fareapp.com'
    UNION ALL SELECT 'Mirpur-10 to Motijheel', 'Farmgate', 'Motijheel', 20.00, 'admin2@fareapp.com'
    UNION ALL SELECT 'Uttara to Gulistan', 'Uttara', 'Gulistan', 45.00, 'admin2@fareapp.com'
    UNION ALL SELECT 'Uttara to Gulistan', 'Mirpur-10', 'Shahbag', 25.00, 'admin1@fareapp.com'
) x
JOIN ROUTE r ON r.route_name = x.route_name
JOIN STOP sf ON sf.stop_name = x.from_stop
JOIN STOP st ON st.stop_name = x.to_stop
JOIN `USER` u ON u.email = x.admin_email AND u.role = 'Admin'
WHERE EXISTS (SELECT 1 FROM ROUTE_STOP rs WHERE rs.route_id = r.route_id AND rs.stop_id = sf.stop_id)
  AND EXISTS (SELECT 1 FROM ROUTE_STOP rs WHERE rs.route_id = r.route_id AND rs.stop_id = st.stop_id)
  AND NOT EXISTS (
      SELECT 1 FROM FARE f
      WHERE f.route_id = r.route_id AND f.from_stop_id = sf.stop_id
        AND f.to_stop_id = st.stop_id AND f.effective_from = '2026-01-01'
  );

-- Complaints use stable sample tracking numbers so retries never create duplicates.
INSERT INTO COMPLAINT (tracking_number, passenger_id, bus_id, fare_id, journey_date, journey_time, amount_paid, description)
SELECT x.tracking_number, u.user_id, b.bus_id, f.fare_id, x.journey_date, x.journey_time, x.amount_paid, x.description
FROM (
    SELECT 'FD-SEED-000001' AS tracking_number, 'rahim@example.com' AS passenger_email, 'BA-11-1234' AS bus_number, 'Mirpur-10' AS from_stop, 'Motijheel' AS to_stop, 'Mirpur-10 to Motijheel' AS route_name, '2026-10-20' AS journey_date, '08:30:00' AS journey_time, 60.00 AS amount_paid, 'Conductor demanded 60 BDT for Mirpur-10 to Motijheel (approved is 40).' AS description
    UNION ALL SELECT 'FD-SEED-000002', 'nusrat@example.com', 'HA-13-4321', 'Mirpur-10', 'Farmgate', 'Mirpur-10 to Motijheel', '2026-10-22', '17:45:00', 25.00, 'Fare was correct but bus was extremely crowded.'
    UNION ALL SELECT 'FD-SEED-000003', 'karim@example.com', 'BA-11-1234', 'Uttara', 'Gulistan', 'Uttara to Gulistan', '2026-10-25', '09:10:00', 70.00, 'Charged 70 BDT for Uttara to Gulistan (approved is 45).'
    UNION ALL SELECT 'FD-SEED-000004', 'rahim@example.com', 'CHA-15-9876', 'Farmgate', 'Motijheel', 'Mirpur-10 to Motijheel', '2026-11-02', '19:00:00', 35.00, 'Charged 35 instead of 20 from Farmgate to Motijheel.'
) x
JOIN `USER` u ON u.email = x.passenger_email AND u.role = 'Passenger'
JOIN BUS b ON b.bus_number = x.bus_number
JOIN ROUTE r ON r.route_name = x.route_name
JOIN STOP sf ON sf.stop_name = x.from_stop
JOIN STOP st ON st.stop_name = x.to_stop
JOIN FARE f ON f.route_id = r.route_id AND f.from_stop_id = sf.stop_id AND f.to_stop_id = st.stop_id
WHERE NOT EXISTS (
    SELECT 1
    FROM COMPLAINT c
    JOIN `USER` pu ON pu.user_id = c.passenger_id
    JOIN BUS pb ON pb.bus_id = c.bus_id
    JOIN ROUTE pr ON pr.route_name = x.route_name
    JOIN STOP psf ON psf.stop_name = x.from_stop
    JOIN STOP pst ON pst.stop_name = x.to_stop
    JOIN FARE pf ON pf.route_id = pr.route_id AND pf.from_stop_id = psf.stop_id AND pf.to_stop_id = pst.stop_id
    WHERE pu.email = x.passenger_email
      AND pb.bus_number = x.bus_number
      AND c.fare_id = pf.fare_id
      AND c.journey_date = x.journey_date
      AND c.journey_time = x.journey_time
      AND c.amount_paid = x.amount_paid
      AND COALESCE(c.description, '') = x.description
);

-- Resolve the sample complaint IDs by their business attributes. The original
-- project SQL uses trigger-generated tracking numbers, while this repair uses
-- stable tracking numbers; matching attributes makes both imports idempotent.
SET @fd_seed_complaint_1 = (
    SELECT c.complaint_id
    FROM COMPLAINT c
    JOIN `USER` u ON u.user_id = c.passenger_id
    JOIN BUS b ON b.bus_id = c.bus_id
    JOIN FARE f ON f.fare_id = c.fare_id
    JOIN ROUTE r ON r.route_id = f.route_id
    JOIN STOP sf ON sf.stop_id = f.from_stop_id
    JOIN STOP st ON st.stop_id = f.to_stop_id
    WHERE u.email = 'rahim@example.com' AND b.bus_number = 'BA-11-1234'
      AND r.route_name = 'Mirpur-10 to Motijheel'
      AND sf.stop_name = 'Mirpur-10' AND st.stop_name = 'Motijheel'
      AND c.journey_date = '2026-10-20' AND c.journey_time = '08:30:00'
      AND c.amount_paid = 60.00
    ORDER BY c.complaint_id LIMIT 1
);
SET @fd_seed_complaint_2 = (
    SELECT c.complaint_id
    FROM COMPLAINT c
    JOIN `USER` u ON u.user_id = c.passenger_id
    JOIN BUS b ON b.bus_id = c.bus_id
    JOIN FARE f ON f.fare_id = c.fare_id
    JOIN ROUTE r ON r.route_id = f.route_id
    JOIN STOP sf ON sf.stop_id = f.from_stop_id
    JOIN STOP st ON st.stop_id = f.to_stop_id
    WHERE u.email = 'nusrat@example.com' AND b.bus_number = 'HA-13-4321'
      AND r.route_name = 'Mirpur-10 to Motijheel'
      AND sf.stop_name = 'Mirpur-10' AND st.stop_name = 'Farmgate'
      AND c.journey_date = '2026-10-22' AND c.journey_time = '17:45:00'
      AND c.amount_paid = 25.00
    ORDER BY c.complaint_id LIMIT 1
);
SET @fd_seed_complaint_3 = (
    SELECT c.complaint_id
    FROM COMPLAINT c
    JOIN `USER` u ON u.user_id = c.passenger_id
    JOIN BUS b ON b.bus_id = c.bus_id
    JOIN FARE f ON f.fare_id = c.fare_id
    JOIN ROUTE r ON r.route_id = f.route_id
    JOIN STOP sf ON sf.stop_id = f.from_stop_id
    JOIN STOP st ON st.stop_id = f.to_stop_id
    WHERE u.email = 'karim@example.com' AND b.bus_number = 'BA-11-1234'
      AND r.route_name = 'Uttara to Gulistan'
      AND sf.stop_name = 'Uttara' AND st.stop_name = 'Gulistan'
      AND c.journey_date = '2026-10-25' AND c.journey_time = '09:10:00'
      AND c.amount_paid = 70.00
    ORDER BY c.complaint_id LIMIT 1
);
SET @fd_seed_admin_1 = (SELECT user_id FROM `USER` WHERE email = 'admin1@fareapp.com' AND role = 'Admin');
SET @fd_seed_admin_2 = (SELECT user_id FROM `USER` WHERE email = 'admin2@fareapp.com' AND role = 'Admin');

-- Sample evidence paths.
INSERT INTO COMPLAINT_PHOTO (complaint_id, file_path)
SELECT @fd_seed_complaint_1, CONCAT('/uploads/complaints/', @fd_seed_complaint_1, '/ticket_001.jpg')
FROM DUAL
WHERE @fd_seed_complaint_1 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_PHOTO p WHERE p.complaint_id = @fd_seed_complaint_1 AND p.file_path = CONCAT('/uploads/complaints/', @fd_seed_complaint_1, '/ticket_001.jpg'));

INSERT INTO COMPLAINT_PHOTO (complaint_id, file_path)
SELECT @fd_seed_complaint_1, CONCAT('/uploads/complaints/', @fd_seed_complaint_1, '/bus_front_002.jpg')
FROM DUAL
WHERE @fd_seed_complaint_1 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_PHOTO p WHERE p.complaint_id = @fd_seed_complaint_1 AND p.file_path = CONCAT('/uploads/complaints/', @fd_seed_complaint_1, '/bus_front_002.jpg'));

INSERT INTO COMPLAINT_PHOTO (complaint_id, file_path)
SELECT @fd_seed_complaint_3, CONCAT('/uploads/complaints/', @fd_seed_complaint_3, '/ticket_003.jpg')
FROM DUAL
WHERE @fd_seed_complaint_3 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_PHOTO p WHERE p.complaint_id = @fd_seed_complaint_3 AND p.file_path = CONCAT('/uploads/complaints/', @fd_seed_complaint_3, '/ticket_003.jpg'));

-- Review history; avoid reading COMPLAINT in the INSERT statement because the
-- AFTER INSERT trigger itself updates COMPLAINT.status.
INSERT INTO COMPLAINT_REVIEW (complaint_id, admin_id, decision, remarks)
SELECT @fd_seed_complaint_1, @fd_seed_admin_1, 'Under Review', 'Verifying fare chart and contacting operator.'
FROM DUAL
WHERE @fd_seed_complaint_1 IS NOT NULL AND @fd_seed_admin_1 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_REVIEW cr WHERE cr.complaint_id = @fd_seed_complaint_1 AND cr.admin_id = @fd_seed_admin_1 AND cr.decision = 'Under Review' AND cr.remarks = 'Verifying fare chart and contacting operator.');

INSERT INTO COMPLAINT_REVIEW (complaint_id, admin_id, decision, remarks)
SELECT @fd_seed_complaint_1, @fd_seed_admin_1, 'Resolved', 'Overcharge confirmed. Operator warned, 20 BDT refund arranged.'
FROM DUAL
WHERE @fd_seed_complaint_1 IS NOT NULL AND @fd_seed_admin_1 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_REVIEW cr WHERE cr.complaint_id = @fd_seed_complaint_1 AND cr.admin_id = @fd_seed_admin_1 AND cr.decision = 'Resolved' AND cr.remarks = 'Overcharge confirmed. Operator warned, 20 BDT refund arranged.');

INSERT INTO COMPLAINT_REVIEW (complaint_id, admin_id, decision, remarks)
SELECT @fd_seed_complaint_2, @fd_seed_admin_2, 'Rejected', 'Amount paid matches approved fare; no overcharge.'
FROM DUAL
WHERE @fd_seed_complaint_2 IS NOT NULL AND @fd_seed_admin_2 IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM COMPLAINT_REVIEW cr WHERE cr.complaint_id = @fd_seed_complaint_2 AND cr.admin_id = @fd_seed_admin_2 AND cr.decision = 'Rejected' AND cr.remarks = 'Amount paid matches approved fare; no overcharge.');
-- Reconcile sample complaint statuses with the latest sample review.
UPDATE COMPLAINT c
JOIN (
    SELECT complaint_id,
           SUBSTRING_INDEX(GROUP_CONCAT(decision ORDER BY review_id DESC), ',', 1) AS latest_decision
    FROM COMPLAINT_REVIEW
    GROUP BY complaint_id
) latest ON latest.complaint_id = c.complaint_id
SET c.status = latest.latest_decision
WHERE c.tracking_number LIKE 'FD-SEED-%';

COMMIT;
