-- =====================================================================
-- FareCare supporting tables (additive extension; original schema unchanged)
-- Compatible with the existing fare_dispute_db schema:
-- MySQL 8.0.16+ / MariaDB 10.4+
--
-- Run AFTER fare_dispute_redressal.sql has been imported into a NEW/empty
-- development database. This file does not DROP, ALTER, or replace any of
-- the original 10 tables, original triggers, or original views.
--
-- IMPORTANT: The original project SQL begins with DROP DATABASE. Do not run
-- that original file against a database containing real/live records.
-- This extension is a one-time migration; do not re-run trigger CREATEs.
-- =====================================================================

USE fare_dispute_db;

-- Operator login/account, separate from USER because the original USER.role
-- enum intentionally contains only Passenger and Admin.
CREATE TABLE IF NOT EXISTS OPERATOR_ACCOUNT (
    operator_account_id INT AUTO_INCREMENT PRIMARY KEY,
    operator_id INT NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    approval_status ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT uq_operator_account_operator UNIQUE (operator_id),
    CONSTRAINT fk_operator_account_operator
        FOREIGN KEY (operator_id) REFERENCES BUS_OPERATOR(operator_id)
        ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- An operator may be assigned multiple routes. This is a new junction table;
-- no column or key is added to the original BUS_OPERATOR or ROUTE tables.
CREATE TABLE IF NOT EXISTS OPERATOR_ROUTE (
    operator_id INT NOT NULL,
    route_id INT NOT NULL,
    assigned_by INT NOT NULL,
    assigned_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (operator_id, route_id),
    CONSTRAINT fk_operator_route_operator
        FOREIGN KEY (operator_id) REFERENCES BUS_OPERATOR(operator_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_operator_route_route
        FOREIGN KEY (route_id) REFERENCES ROUTE(route_id)
        ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT fk_operator_route_admin
        FOREIGN KEY (assigned_by) REFERENCES `USER`(user_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

-- Requests must reference an assigned operator-route pair and two stops
-- already belonging to that route. Composite FKs use existing PKs:
-- OPERATOR_ROUTE(operator_id, route_id) and ROUTE_STOP(route_id, stop_id).
CREATE TABLE IF NOT EXISTS OPERATOR_FARE_REQUEST (
    request_id INT AUTO_INCREMENT PRIMARY KEY,
    operator_id INT NOT NULL,
    route_id INT NOT NULL,
    from_stop_id INT NOT NULL,
    to_stop_id INT NOT NULL,
    proposed_fare DECIMAL(8,2) NOT NULL,
    effective_from DATE NOT NULL,
    status ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
    submitted_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    reviewed_by INT NULL,
    reviewed_at TIMESTAMP NULL,
    admin_remarks TEXT NULL,
    CONSTRAINT chk_operator_fare_request_amount CHECK (proposed_fare >= 0),
    CONSTRAINT chk_operator_fare_request_stops CHECK (from_stop_id <> to_stop_id),
    CONSTRAINT fk_ofr_operator_route
        FOREIGN KEY (operator_id, route_id)
        REFERENCES OPERATOR_ROUTE(operator_id, route_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ofr_from_route_stop
        FOREIGN KEY (route_id, from_stop_id)
        REFERENCES ROUTE_STOP(route_id, stop_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ofr_to_route_stop
        FOREIGN KEY (route_id, to_stop_id)
        REFERENCES ROUTE_STOP(route_id, stop_id)
        ON DELETE RESTRICT ON UPDATE CASCADE,
    CONSTRAINT fk_ofr_admin
        FOREIGN KEY (reviewed_by) REFERENCES `USER`(user_id)
        ON DELETE RESTRICT ON UPDATE CASCADE
) ENGINE=InnoDB;

CREATE INDEX idx_operator_account_status ON OPERATOR_ACCOUNT(approval_status);
CREATE INDEX idx_operator_fare_request_status ON OPERATOR_FARE_REQUEST(status);

DELIMITER //

-- Keep the original USER.role unchanged; only Admin users can assign routes.
CREATE TRIGGER trg_operator_route_bi
BEFORE INSERT ON OPERATOR_ROUTE
FOR EACH ROW
BEGIN
    IF (SELECT role FROM `USER` WHERE user_id = NEW.assigned_by) <> 'Admin' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'OPERATOR_ROUTE.assigned_by must reference a user with role Admin';
    END IF;
END//

CREATE TRIGGER trg_operator_route_bu
BEFORE UPDATE ON OPERATOR_ROUTE
FOR EACH ROW
BEGIN
    IF (SELECT role FROM `USER` WHERE user_id = NEW.assigned_by) <> 'Admin' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'OPERATOR_ROUTE.assigned_by must reference a user with role Admin';
    END IF;
END//

-- Requests are allowed only for approved accounts and active operators.
-- Route membership and assignment are enforced by the composite FKs above.
-- Enforce forward direction using the existing ROUTE_STOP.stop_order values.
CREATE TRIGGER trg_operator_fare_request_bi
BEFORE INSERT ON OPERATOR_FARE_REQUEST
FOR EACH ROW
BEGIN
    DECLARE v_approval VARCHAR(10);
    DECLARE v_operator_status VARCHAR(10);
    DECLARE v_from_order INT;
    DECLARE v_to_order INT;

    SELECT approval_status INTO v_approval
    FROM OPERATOR_ACCOUNT WHERE operator_id = NEW.operator_id;

    SELECT status INTO v_operator_status
    FROM BUS_OPERATOR WHERE operator_id = NEW.operator_id;

    IF v_approval IS NULL OR v_approval <> 'Approved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operator account must be approved before submitting a fare request';
    END IF;

    IF v_operator_status IS NULL OR v_operator_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only active bus operators can submit fare requests';
    END IF;

    IF NEW.from_stop_id = NEW.to_stop_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Boarding stop and destination stop must be different';
    END IF;

    SELECT stop_order INTO v_from_order
    FROM ROUTE_STOP WHERE route_id = NEW.route_id AND stop_id = NEW.from_stop_id;

    SELECT stop_order INTO v_to_order
    FROM ROUTE_STOP WHERE route_id = NEW.route_id AND stop_id = NEW.to_stop_id;

    IF v_from_order IS NULL OR v_to_order IS NULL OR v_from_order >= v_to_order THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Fare request stops must follow the route stop order';
    END IF;
END//

CREATE TRIGGER trg_operator_fare_request_bu
BEFORE UPDATE ON OPERATOR_FARE_REQUEST
FOR EACH ROW
BEGIN
    DECLARE v_approval VARCHAR(10);
    DECLARE v_operator_status VARCHAR(10);
    DECLARE v_from_order INT;
    DECLARE v_to_order INT;

    SELECT approval_status INTO v_approval
    FROM OPERATOR_ACCOUNT WHERE operator_id = NEW.operator_id;

    SELECT status INTO v_operator_status
    FROM BUS_OPERATOR WHERE operator_id = NEW.operator_id;

    IF v_approval IS NULL OR v_approval <> 'Approved' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Operator account must be approved before maintaining a fare request';
    END IF;

    IF v_operator_status IS NULL OR v_operator_status <> 'Active' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Only active bus operators can maintain fare requests';
    END IF;

    IF NEW.from_stop_id = NEW.to_stop_id THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Boarding stop and destination stop must be different';
    END IF;

    SELECT stop_order INTO v_from_order
    FROM ROUTE_STOP WHERE route_id = NEW.route_id AND stop_id = NEW.from_stop_id;

    SELECT stop_order INTO v_to_order
    FROM ROUTE_STOP WHERE route_id = NEW.route_id AND stop_id = NEW.to_stop_id;

    IF v_from_order IS NULL OR v_to_order IS NULL OR v_from_order >= v_to_order THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Fare request stops must follow the route stop order';
    END IF;

    IF NEW.status IN ('Approved','Rejected') THEN
        IF NEW.reviewed_by IS NULL OR NEW.reviewed_at IS NULL THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'Reviewed fare requests require reviewed_by and reviewed_at';
        END IF;

        IF (SELECT role FROM `USER` WHERE user_id = NEW.reviewed_by) <> 'Admin' THEN
            SIGNAL SQLSTATE '45000'
                SET MESSAGE_TEXT = 'OPERATOR_FARE_REQUEST.reviewed_by must reference a user with role Admin';
        END IF;
    END IF;
END//

DELIMITER ;
