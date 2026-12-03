-- Registration and operator licence values are not published in the source dataset.
-- Keep the ERD attributes, but store NULL until a real verified value is available.
ALTER TABLE BUS_OPERATOR MODIFY license_no VARCHAR(50) NULL;
ALTER TABLE BUS MODIFY bus_number VARCHAR(20) NULL;
UPDATE BUS_OPERATOR SET license_no=NULL
WHERE license_no LIKE 'DIR-DHK-OP-%' OR license_no LIKE 'LIC-DHK-%';
UPDATE BUS SET bus_number=NULL
WHERE bus_number LIKE 'FLEET-DHK-%'
   OR bus_number IN ('BA-11-1234','BA-11-5678','HA-13-4321','CHA-15-9876');

CREATE OR REPLACE VIEW v_complaint_details AS
SELECT c.complaint_id,
       c.tracking_number,
       u.full_name AS passenger_name,
       r.route_name,
       sf.stop_name AS boarding_stop,
       st.stop_name AS destination_stop,
       bo.operator_name,
       c.journey_date,
       c.journey_time,
       f.approved_fare,
       c.amount_paid,
       (c.amount_paid - f.approved_fare) AS fare_difference,
       c.status,
       c.filed_at
FROM COMPLAINT c
JOIN `USER` u ON u.user_id=c.passenger_id
JOIN BUS b ON b.bus_id=c.bus_id
JOIN BUS_OPERATOR bo ON bo.operator_id=b.operator_id
JOIN FARE f ON f.fare_id=c.fare_id
JOIN ROUTE r ON r.route_id=f.route_id
JOIN STOP sf ON sf.stop_id=f.from_stop_id
JOIN STOP st ON st.stop_id=f.to_stop_id;
