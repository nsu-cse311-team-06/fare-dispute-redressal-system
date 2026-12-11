-- Clean-import acceptance checks for the approved Fareline schema.
-- This file is run only against a fresh, disposable CI MySQL instance.
DELIMITER //
CREATE PROCEDURE assert_fareline_submission()
BEGIN
    DECLARE v_tables INT DEFAULT 0;
    DECLARE v_views INT DEFAULT 0;
    DECLARE v_fks INT DEFAULT 0;
    DECLARE v_indexes INT DEFAULT 0;
    DECLARE v_index_order_mismatches INT DEFAULT 0;
    DECLARE v_triggers INT DEFAULT 0;
    DECLARE v_checks INT DEFAULT 0;
    DECLARE v_empty_tables INT DEFAULT 0;
    DECLARE v_bad_identifiers INT DEFAULT 0;
    DECLARE v_email_unique INT DEFAULT 0;
    DECLARE v_identifier_unique INT DEFAULT 0;
    DECLARE v_nullability_mismatches INT DEFAULT 0;
    DECLARE v_fare_columns INT DEFAULT 0;
    DECLARE v_missing_fares INT DEFAULT 0;
    DECLARE v_test_fare_id INT DEFAULT 0;
    DECLARE v_test_route_id INT DEFAULT 0;
    DECLARE v_test_stop_id INT DEFAULT 0;
    DECLARE v_test_admin_id INT DEFAULT 0;
    DECLARE v_distinct_insert_rejected INT DEFAULT 0;
    DECLARE v_distinct_update_rejected INT DEFAULT 0;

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

    SELECT COUNT(*) INTO v_index_order_mismatches
      FROM (
        SELECT 'ROUTE_STOP' AS table_name, 'PRIMARY' AS index_name, 'route_id,stop_id' AS expected_columns
        UNION ALL SELECT 'ROUTE_STOP', 'uq_route_stop_order', 'route_id,stop_order'
        UNION ALL SELECT 'FARE', 'idx_fare_lookup', 'route_id,from_stop_id,to_stop_id'
        UNION ALL SELECT 'FARE', 'uq_fare', 'route_id,from_stop_id,to_stop_id,effective_from'
      ) expected
      LEFT JOIN (
        SELECT table_name, index_name,
               GROUP_CONCAT(column_name ORDER BY seq_in_index SEPARATOR ',') AS actual_columns
          FROM information_schema.statistics
         WHERE table_schema = DATABASE()
         GROUP BY table_name, index_name
      ) actual
        ON actual.table_name = expected.table_name
       AND actual.index_name = expected.index_name
     WHERE COALESCE(actual.actual_columns, '') <> expected.expected_columns;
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

    SELECT
        (SELECT COUNT(*) FROM `USER` WHERE phone IS NULL OR TRIM(phone) = '')
        + (SELECT COUNT(*) FROM BUS_OPERATOR WHERE license_no IS NULL OR TRIM(license_no) = '')
        + (SELECT COUNT(*) FROM BUS WHERE bus_number IS NULL OR TRIM(bus_number) = '')
      INTO v_bad_identifiers;

    SELECT COUNT(*) INTO v_email_unique
      FROM information_schema.statistics
     WHERE table_schema = DATABASE()
       AND table_name = 'USER'
       AND index_name = 'uq_user_email'
       AND non_unique = 0
       AND column_name = 'email';


    SELECT COUNT(*) INTO v_nullability_mismatches
      FROM information_schema.columns
     WHERE table_schema = DATABASE()
       AND (
         (table_name = 'USER' AND column_name = 'phone' AND is_nullable <> 'NO')
         OR (table_name = 'BUS_OPERATOR' AND column_name = 'license_no' AND is_nullable <> 'NO')
         OR (table_name = 'BUS' AND column_name = 'bus_number' AND is_nullable <> 'NO')
       );

    SELECT
        (SELECT COUNT(DISTINCT index_name)
           FROM information_schema.statistics
          WHERE table_schema = DATABASE() AND table_name = 'BUS_OPERATOR'
            AND column_name = 'license_no' AND non_unique = 0)
        + (SELECT COUNT(DISTINCT index_name)
             FROM information_schema.statistics
            WHERE table_schema = DATABASE() AND table_name = 'BUS'
              AND column_name = 'bus_number' AND non_unique = 0)
      INTO v_identifier_unique;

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
    IF v_index_order_mismatches <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Composite index column order does not match the canonical schema';
    END IF;
    IF v_triggers <> 7 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected exactly 7 triggers';
    END IF;
    IF v_checks <> 2 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Expected the two MySQL-compatible CHECK constraints; distinct FARE stops are trigger-enforced';
    END IF;
    IF v_empty_tables <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Every approved table must contain sample data';
    END IF;

    -- MySQL 8.4 rejects a CHECK on the cascading FARE foreign-key columns.
    -- Confirm that both FARE triggers still enforce the original distinct-stop rule.
    SELECT fare_id, route_id, from_stop_id, managed_by
      INTO v_test_fare_id, v_test_route_id, v_test_stop_id, v_test_admin_id
      FROM FARE ORDER BY fare_id LIMIT 1;

    BEGIN
      DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        SET v_distinct_insert_rejected = 1;
      INSERT INTO FARE (route_id, from_stop_id, to_stop_id, approved_fare, effective_from, managed_by)
      VALUES (v_test_route_id, v_test_stop_id, v_test_stop_id, 1.00, '2099-01-01', v_test_admin_id);
    END;
    IF v_distinct_insert_rejected <> 1 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FARE insert trigger did not reject identical boarding and destination stops';
    END IF;

    BEGIN
      DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'
        SET v_distinct_update_rejected = 1;
      UPDATE FARE SET to_stop_id = from_stop_id WHERE fare_id = v_test_fare_id;
    END;
    IF v_distinct_update_rejected <> 1 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'FARE update trigger did not reject identical boarding and destination stops';
    END IF;
    IF v_bad_identifiers <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'USER.phone, BUS_OPERATOR.license_no and BUS.bus_number must be populated';
    END IF;
    IF v_email_unique <> 1 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'USER.email must have a unique database constraint';
    END IF;
    IF v_identifier_unique <> 2 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'BUS_OPERATOR.license_no and BUS.bus_number must each have a unique index';
    END IF;
    IF v_nullability_mismatches <> 0 THEN
      SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'USER.phone, BUS_OPERATOR.license_no and BUS.bus_number must all be NOT NULL';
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

SELECT 'PASS: 10 tables, 13 foreign keys, 6 named indexes with canonical column order, 7 triggers, 4 views, 2 CHECK constraints, trigger-enforced distinct FARE stops, all tables seeded, USER.phone NOT NULL, operator licences and bus numbers NOT NULL UNIQUE, and full active downstream fare coverage.' AS result;
