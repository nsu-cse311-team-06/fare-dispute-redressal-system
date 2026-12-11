# ERD and Implementation Schema Reconciliation

This note accompanies the originally submitted ERD & Schema Design PDF. It records the exact implementation-level differences that must be used when describing or importing the live database. The original submission file is retained as the academic design record; the canonical SQL file and live MySQL metadata define the deployed implementation.

## Corrections to attribute nullability

| Table.column | Original ERD PDF | Canonical SQL / live implementation | Reason |
|---|---|---|---|
| USER.phone | VARCHAR(15), no NOT NULL marker | VARCHAR(15) NOT NULL | Passenger sign-up requires a phone number; the database also rejects NULL. |
| BUS_OPERATOR.license_no | VARCHAR(50) NOT NULL UNIQUE | VARCHAR(50) NULL, UNIQUE | The source data does not publish verified operator licence numbers. A NULL value is used instead of inventing one. |
| BUS.bus_number | VARCHAR(20) NOT NULL UNIQUE | VARCHAR(20) NULL, UNIQUE | The source data does not publish verified individual vehicle registration numbers. A NULL value is used instead of inventing one. |
| USER.created_at, COMPLAINT.filed_at, COMPLAINT_PHOTO.uploaded_at, COMPLAINT_REVIEW.reviewed_at | The ERD lists timestamp defaults but does not consistently spell out NOT NULL | TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP | The canonical SQL and live metadata require these generated timestamps to be present. |

These are the intentional differences. The other logical relationships and ten-table structure remain the submitted model: USER, BUS_OPERATOR, BUS, ROUTE, STOP, ROUTE_STOP, FARE, COMPLAINT, COMPLAINT_PHOTO, and COMPLAINT_REVIEW.

## Canonical implementation objects

- 10 base tables.
- 13 foreign-key relationships.
- 6 named project indexes.
- 7 triggers.
- 4 views.
- USER.phone is NOT NULL.
- FARE does not contain extra fare_basis, distance_km, or rate_per_km columns; the approved amount is stored in FARE.approved_fare.
- fare_difference is derived by the complaint view, not stored in a base table.

## Current live Railway data (verified 11 December 2026)

These are exact COUNT(*) results from the production database, not MySQL dashboard row estimates.

| Table | Exact live rows |
|---|---:|
| USER | 21 |
| BUS_OPERATOR | 50 |
| BUS | 50 |
| ROUTE | 150 |
| STOP | 358 |
| ROUTE_STOP | 2,672 |
| FARE | 27,247 |
| COMPLAINT | 8 |
| COMPLAINT_PHOTO | 0 |
| COMPLAINT_REVIEW | 4 |

The 21 users are one administrator and twenty passenger accounts. All phone values are populated; duplicate email count is zero. All fare rows are managed by the current Admin. Active fare coverage is 27,147 of 27,147 expected downstream route-stop pairs.

The live complaint workflow contains eight synthetic demonstration cases across Pending, Under Review, Resolved, and Rejected statuses. Every complaint description and administrator review remark is explicitly prefixed with `DEMO ONLY`; these records are not verified passenger reports. There are no attached evidence photos.

## Source of truth

- Schema and fresh local sample import: fare_dispute_redressal.sql.
- Backend queries and CRUD: public/api.php.
- Browser-to-API calls and rendering: public/app.js.
- Database connection and session helpers: src/bootstrap.php.
- Read-only data verification: scripts/verify-all-tables.sql and private/final_verify.py (the latter is a local, untracked maintenance script).
- Transactional all-table CRUD demonstration: scripts/test-crud-all-tables.sql.

Do not use the historical MySQL service dashboard's estimated table row counts as exact record counts; use SQL COUNT(*).
