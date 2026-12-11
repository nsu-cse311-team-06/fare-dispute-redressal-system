-- Clean-import acceptance checks for the approved Fareline schema.
-- This file is run only against a fresh, disposable CI MySQL instance.
DELIMITER //
CREATE PROCEDURE assert_fareline_submission()
BEGIN
    DECLARE v_tables INT DEFAULT 0;
    DECLARE v_views INT DEFAULT 0;
    DECLARE v_fks INT DEFAULT 0;
    DECLARE v_indexes INT DEFAULT 0;
    DECLARE v_triggers INT DEFAULT 0;
    DECLARE v_checks INT DEFAULT 0;
    DECLARE v_empty_tables INT DEFAULT 0;
    DECLARE v_bad_phones INT DEFAULT 0;
    DECLARE v_email_unique INT DEFAULT 0;
    DECLARE v_nullable INT DEFAULT 0;
    DECLARE v_fare_columns INT DEFAULT 0;
    DECLARE v_missing_fares INT DEFAULT 0;

    SELECT COUNT(*) INTO v_tables
      FROM information_schema.tables
     WHERE table_schema = DATABASE() AND table_type = 'BASE TABLE';
    SELECT COUNT(*) INTO v_views
      FROM information_schema.views WHERE table_schema = DATABASE();
    SELECT COUNT(*) INTO v_fks
      FROM information_schema.table_constraints
     WHERE constraint_schema = DATABASE() AND constraint_type = 'FOREIGN KEY';
    SELECT COUNT(DISTINCT index_name) INTO v_indexes
      FROM information_schema.statistics
     WHERE table_schema = DATABASE()
       AND index_name IN (
         'idx_complaint_status', 'idx_complaint_passenger', 'idx_complaint_bus',
         'idx_complaint_fare', 'idx_fare_lookup', 'idx_review_complaint'
       );
    SELECT COUNT(*) INTO v_triggers
      FROM information_schema.triggers WHERE trigger_schema = DATABASE();
    SELECT COUNT(*) INTO v_checks
      FROM information_schema.check_constraints WHERE constraint_schema = DATABASE();

    SELECT COUNT(*) INTO v_empty_tables
      FROM (
        SELECT COUNT(*) AS n FROM `USER`
        UNION ALL SELECT COUNT(*) FROM BUS_OPERATOR
        UNION ALL SELECT COUNT(*) FROM BUS
        UNION ALL SELECT COUNT(*) FROM ROUTE
        UNION ALL SELECT COUNT(*) FROM STOP
        UNION ALL SELECT COUNT(*) FROM ROUTE_STOP
        UNION ALL SELECT COUNT(*) FROM FARE
        UNION ALL SELECT COUNT(*) FROM COMPLAINT
        UNION ALL SELECT COUNT(*) FROM COMPLAINT_PHOTO
        UNION ALL SELECT COUNT(*) FROM COMPLAINT_REVIEW
      ) AS seeded_tables
     WHERE n = 0;

    SELECT COUNT(*) INTO v_bad_phones
      FROM `USER` WHERE phone IS NULL OR TRIM(phone) = '';

    SELECT COUNT(*) INTO v_email_unique
      FROM information_schema.statistics
     WHERE table_schema = DATABASE()
       AND table_name = 'USER'
       AND index_name = 'uq_user_email'
       AND non_unique = 0
       AND column_name = 'email';


    SELECT COUNT(*) INTO v_nullable
      FROM information_schema.columns
     WHERE table_schema = DATABASE()
       AND (
         (table_name = 'USER' AND column_name = 'phone' AND is_nullable = 'NO')
         OR (table_name = 'BUS_OPERATOR' AND column_name = 'license_no' AND is_nullable = 'YES')
         OR (table_name = 'BUS' AND column_name = 'bus_number' AND is_nullable = 'YES')
       );

    SELECT COUNT(*) INTO v_fare_columns
      FROM information_schema.columns
     WHERE table_schema = DATABASE() AND table_name = 'FARE';

    SELECT COUNT(*) INTO v_missing_fares
      FROM ROUTE_STOP a
      JOIN ROUTE_STOP b
        ON b.route_id = a.route_id AND b.stop_order > a.stop_order
     WHERE NOT EXISTS (
       SELECT 1 FROM FARE f
        WHERE f.route_id = a.route_id
          AND f.from_stop_id = a.stop_id
          AND f.to_stop_id = b.stop_id
          AND f.effective_from <= CURDATE()
          AND (f.effective_to IS NULL OR f.effective_to >= CURDATE())
     );

    IF v_tables <> 10 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected exactly 10 permanent base tables';
    END IF;
    IF v_views <> 4 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected exactly 4 views';
    END IF;
    IF v_fks <> 13 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected exactly 13 foreign keys';
    END IF;
    IF v_indexes <> 6 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected all 6 named project indexes';
    END IF;
    IF v_triggers <> 7 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected exactly 7 triggers';
    END IF;
    IF v_checks <> 4 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected the four declared CHECK constraints';
    END IF;
    IF v_empty_tables <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Every approved table must contain sample data';
    END IF;
    IF v_bad_phones <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'USER.phone sample values must be non-NULL and non-empty';
    END IF;
    IF v_email_unique <> 1 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'USER.email must have a unique database constraint';
    END IF;
    IF v_nullable <> 3 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Phone, operator licence, or bus registration nullability differs from canonical SQL';
    END IF;
    IF v_fare_columns <> 8 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FARE must contain exactly the 8 canonical attributes';
    END IF;
    IF v_missing_fares <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'At least one downstream route-stop pair has no active fare';
    END IF;
END//
DELIMITER ;

CALL assert_fareline_submission();
DROP PROCEDURE assert_fareline_submission;

SELECT 'PASS: 10 tables, 13 foreign keys, 6 indexes, 7 triggers, 4 views, all tables seeded, required phone values, canonical nullability, and full active downstream fare coverage.' AS result;
