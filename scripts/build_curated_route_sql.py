import json, re
src=r'D:\workplace\scripts\curated_dhaka_routes_50.json'
out=r'D:\workplace\docker\curated-dhaka-routes.sql'
rows=json.load(open(src,encoding='utf-8'))
def q(v): return "'"+str(v).replace('\\','\\\\').replace("'","''")+"'"
seen={}; routes=[]; links=[]
for r in rows:
 base=re.sub(r'\\s+',' ',r['route_name']).strip()
 # Use the service name plus terminal pair so different variants of one bus are distinct and understandable.
 name=f"{base} — {r['origin']} → {r['destination']}"
 if name in seen:
  seen[name]+=1; name=f"{name} [{seen[name]}]"
 else: seen[name]=1
 name=name[:100]
 routes.append((name,r['origin'],r['destination'],r['source_url']))
 seen_stops=set(); order=0
 for stop in r['stops']:
  key=stop.casefold()
  if key in seen_stops: continue
  seen_stops.add(key); order+=1
  links.append((name,order,stop))
lines=[]
lines += ['-- Curated Dhaka bus routes: 50 source-listed route variants with ordered stop sequences.',
'-- Four repeated stop labels within individual source routes are deduplicated to satisfy ROUTE_STOP(route_id, stop_id) uniqueness.',
'-- Source pages: https://dhakabusroute.talukdaracademy.com.bd/buses and each source_url below.',
'-- Community-maintained listings; not BRTA route permits and not proof of current operation.',
'-- Does not fabricate operator licence numbers, vehicle registration numbers, or approved segment fares.',
'-- Idempotent reconciliation. Existing routes referenced by FARE are preserved.',
'START TRANSACTION;',
'DELETE rs FROM ROUTE_STOP rs JOIN ROUTE r ON r.route_id=rs.route_id WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id);',
'DELETE r FROM ROUTE r WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id);',
'DELETE s FROM STOP s WHERE NOT EXISTS (SELECT 1 FROM ROUTE_STOP rs WHERE rs.stop_id=s.stop_id) AND NOT EXISTS (SELECT 1 FROM FARE f WHERE f.from_stop_id=s.stop_id OR f.to_stop_id=s.stop_id);',
'CREATE TEMPORARY TABLE tmp_curated_routes (route_name VARCHAR(100) NOT NULL PRIMARY KEY, origin VARCHAR(100) NOT NULL, destination VARCHAR(100) NOT NULL, source_url VARCHAR(500) NOT NULL) ENGINE=InnoDB;',
'INSERT INTO tmp_curated_routes (route_name,origin,destination,source_url) VALUES']
lines.append(',\n'.join('('+','.join(map(q,x))+')' for x in routes)+';')
lines += ['CREATE TEMPORARY TABLE tmp_curated_route_stops (route_name VARCHAR(100) NOT NULL, stop_order INT NOT NULL, stop_name VARCHAR(100) NOT NULL, PRIMARY KEY(route_name,stop_order)) ENGINE=InnoDB;',
'INSERT INTO tmp_curated_route_stops (route_name,stop_order,stop_name) VALUES']
lines.append(',\n'.join('('+q(n)+','+str(i)+','+q(s)+')' for n,i,s in links)+';')
lines += ["INSERT INTO STOP (stop_name) SELECT DISTINCT t.stop_name FROM tmp_curated_route_stops t WHERE NOT EXISTS (SELECT 1 FROM STOP s WHERE LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)));",
"INSERT IGNORE INTO ROUTE (route_name,origin,destination) SELECT t.route_name,t.origin,t.destination FROM tmp_curated_routes t;",
"INSERT IGNORE INTO ROUTE_STOP (route_id,stop_id,stop_order) SELECT r.route_id, s.stop_id, t.stop_order FROM tmp_curated_route_stops t JOIN ROUTE r ON r.route_name=t.route_name JOIN STOP s ON LOWER(TRIM(s.stop_name))=LOWER(TRIM(t.stop_name)) WHERE NOT EXISTS (SELECT 1 FROM FARE f WHERE f.route_id=r.route_id);",
'COMMIT;',
"SELECT 'CURATED_ROUTES' AS metric, COUNT(*) AS total FROM ROUTE WHERE route_name LIKE '%→%';",
"SELECT 'CURATED_ROUTE_STOPS' AS metric, COUNT(*) AS total FROM ROUTE_STOP rs JOIN ROUTE r ON r.route_id=rs.route_id WHERE r.route_name LIKE '%→%';",
"SELECT 'TOTAL_STOPS' AS metric, COUNT(DISTINCT s.stop_id) AS total FROM STOP s JOIN ROUTE_STOP rs ON rs.stop_id=s.stop_id;"]
open(out,'w',encoding='utf-8',newline='\n').write('\n\n'.join(lines)+'\n')
print('ROUTES',len(routes),'LINKS',len(links),'UNIQUE_STOPS',len({s.casefold() for _,_,s in links}),'SQL',out)
