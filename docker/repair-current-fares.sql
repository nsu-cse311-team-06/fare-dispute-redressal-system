-- Keep today's calculated route fares active after the earlier expiry migration.
UPDATE FARE SET effective_to=NULL WHERE BINARY fare_basis=BINARY 'Route distance Tk 2.70/km' AND effective_from=CURDATE() AND effective_to=CURDATE();
