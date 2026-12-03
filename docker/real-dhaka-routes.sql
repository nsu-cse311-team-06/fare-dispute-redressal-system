-- Real Dhaka public-bus route reference data.
-- Route/stop sequences transcribed from public route directories; see source URLs.
-- No passenger identities, bus registration numbers, operator licence numbers,
-- route distances, or stop-to-stop fares are fabricated here.
-- Idempotent DML only. Existing rows are not modified or deleted.

START TRANSACTION;

INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'Best Transport Co. Ltd. (15 Number)', 'UNVERIFIED-SOURCE-BEST-15', NULL, 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'UNVERIFIED-SOURCE-BEST-15');
INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'BRTC', 'UNVERIFIED-SOURCE-BRTC-DHAKA', NULL, 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'UNVERIFIED-SOURCE-BRTC-DHAKA');
INSERT INTO BUS_OPERATOR (operator_name, license_no, contact_phone, status)
SELECT 'Dhaka Nagar Paribahan', 'UNVERIFIED-SOURCE-DHAKA-NAGAR', NULL, 'Active'
WHERE NOT EXISTS (SELECT 1 FROM BUS_OPERATOR WHERE license_no = 'UNVERIFIED-SOURCE-DHAKA-NAGAR');

INSERT INTO ROUTE (route_name, origin, destination)
SELECT 'Best Transport (15): Mirpur 10 to Jatrabari', 'Mirpur 10', 'Jatrabari'
WHERE NOT EXISTS (SELECT 1 FROM ROUTE WHERE route_name = 'Best Transport (15): Mirpur 10 to Jatrabari');
INSERT INTO ROUTE (route_name, origin, destination)
SELECT 'BRTC: Mirpur 12 to Motijheel', 'Mirpur 12', 'Motijheel'
WHERE NOT EXISTS (SELECT 1 FROM ROUTE WHERE route_name = 'BRTC: Mirpur 12 to Motijheel');
INSERT INTO ROUTE (route_name, origin, destination)
SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel', 'Abdullahpur', 'Motijheel'
WHERE NOT EXISTS (SELECT 1 FROM ROUTE WHERE route_name = 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel');

INSERT INTO STOP (stop_name, area)
SELECT x.stop_name, x.area FROM (
 SELECT 'Mirpur 14' stop_name, 'Mirpur' area UNION ALL SELECT 'Kazipara','Mirpur'
 UNION ALL SELECT 'Shewrapara','Mirpur' UNION ALL SELECT 'Kakoli','Banani'
 UNION ALL SELECT 'Gulshan 2','Gulshan' UNION ALL SELECT 'Natun Bazar','Badda'
 UNION ALL SELECT 'Badda','Badda' UNION ALL SELECT 'Rampura','Rampura'
 UNION ALL SELECT 'Pallabi','Mirpur' UNION ALL SELECT 'Purobi','Mirpur'
 UNION ALL SELECT 'Abdullahpur','Uttara' UNION ALL SELECT 'House Building','Uttara'
 UNION ALL SELECT 'Airport','Airport' UNION ALL SELECT 'Kuril','Kuril'
 UNION ALL SELECT 'Banani','Banani' UNION ALL SELECT 'Mohakhali','Mohakhali'
 UNION ALL SELECT 'Paltan','Paltan' UNION ALL SELECT 'Sayedabad','Sayedabad'
 UNION ALL SELECT 'Jatrabari','Jatrabari' UNION ALL SELECT 'Mirpur 12','Mirpur'
) x WHERE NOT EXISTS (SELECT 1 FROM STOP s WHERE LOWER(TRIM(s.stop_name))=LOWER(TRIM(x.stop_name)));

INSERT IGNORE INTO ROUTE_STOP (route_id, stop_id, stop_order)
SELECT r.route_id, s.stop_id, x.stop_order FROM (
 SELECT 'Best Transport (15): Mirpur 10 to Jatrabari' route_name,'Mirpur-10' stop_name,1 stop_order
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Mirpur 14',2
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Kazipara',3
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Shewrapara',4
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Agargaon',5
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Farmgate',6
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Shahbag',7
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Motijheel',8
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Sayedabad',9
 UNION ALL SELECT 'Best Transport (15): Mirpur 10 to Jatrabari','Jatrabari',10
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Mirpur 12',1
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Mirpur-10',2
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Agargaon',3
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Farmgate',4
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Shahbag',5
 UNION ALL SELECT 'BRTC: Mirpur 12 to Motijheel','Motijheel',6
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Abdullahpur',1
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','House Building',2
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Uttara',3
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Airport',4
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Kuril',5
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Banani',6
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Mohakhali',7
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Farmgate',8
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Shahbag',9
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Paltan',10
 UNION ALL SELECT 'Dhaka Nagar Paribahan: Abdullahpur to Motijheel','Motijheel',11
) x JOIN ROUTE r ON r.route_name=x.route_name JOIN STOP s ON LOWER(TRIM(s.stop_name))=LOWER(TRIM(x.stop_name));

COMMIT;

-- Sources:
-- https://dhakabusroute.hiver.digital/ (Best Transport 15 and BRTC route listings)
-- https://allofbd.com/dhaka-nagar-paribahan/ (Dhaka Nagar Paribahan stop sequence)
-- https://www.dhakabusroutes.com/ (cross-check of Dhaka bus routes)