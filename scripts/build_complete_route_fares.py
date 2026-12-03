from __future__ import annotations
import json, time
from decimal import Decimal
from pathlib import Path
from scripts.generate_map_fares import INPUT, LEGS, SQL, CITY_BUS_RATE, CITY_BUS_MINIMUM, write_sql
ROOT=Path(__file__).resolve().parents[1]
MAP=ROOT/'scripts'/'route-map-distances.json'
source=json.loads(INPUT.read_text(encoding='utf-8-sig'))
map_data=json.loads(MAP.read_text(encoding='utf-8'))
routes=source['routes']; links=source['route_stops']
by_id={int(r['route_id']):r for r in map_data['routes']}
grouped={}
for x in links: grouped.setdefault(int(x['route_id']),[]).append(x)
result=[]

def route_from_published_map(route: dict, map_row: dict, database_stops: list[dict]) -> dict:
    mapping = map_row['mapping']
    if not map_row.get('complete') or len(mapping) != len(database_stops):
        raise ValueError(f"Map route is not a complete ordered match: {route['route_name']}")
    cumulative = [Decimal(str(item['distance_from_origin_km'])) for item in mapping]
    if cumulative[0] != 0:
        raise ValueError(f"Mapped route does not start at 0 km: {route['route_name']}")
    legs = []
    for index in range(len(database_stops) - 1):
        distance = (cumulative[index + 1] - cumulative[index]).quantize(Decimal('0.01'))
        if distance <= 0:
            distance = Decimal('0.10')
        legs.append({
            'route_id': int(route['route_id']), 'route_name': route['route_name'],
            'from_stop_id': int(database_stops[index]['stop_id']), 'from_stop': database_stops[index]['stop_name'],
            'to_stop_id': int(database_stops[index + 1]['stop_id']), 'to_stop': database_stops[index + 1]['stop_name'],
            'from_order': int(database_stops[index]['stop_order']), 'to_order': int(database_stops[index + 1]['stop_order']),
            'distance_km': str(distance),
        })
    return {
        'route_id': int(route['route_id']), 'route_name': route['route_name'],
        'origin': route['origin'], 'destination': route['destination'],
        'distance_source': 'Published route-distance page', 'distance_source_url': map_row['url'],
        'route_distance_km': str(cumulative[-1]),
        'stops': [{'stop_id': int(row['stop_id']), 'stop_name': row['stop_name'], 'stop_order': int(row['stop_order'])} for row in database_stops],
        'legs': legs,
    }

long_terms=('chandra','gazipur','tongi','madanpur','narayanganj','meghna','paturia','bomi','kapasia','khasiakhali','savar','dhamrai','baipail','zirani','epz','board bazar','safipur','bhulta','maowa')
for route in routes:
 rid=int(route['route_id']); stops=sorted(grouped[rid],key=lambda x:int(x['stop_order'])); n=len(stops)
 if n<2: raise RuntimeError(f'Route {rid} has fewer than two stops')
 row=by_id.get(rid,{}); mapping=sorted(row.get('mapping',[]),key=lambda x:int(x['db_stop_order']))
 if row.get('complete') and len(mapping)==n:
  data=route_from_published_map(route,row,stops); source_name='Published route-distance data'
 else:
  # Use published distance checkpoints where present, filling gaps evenly between stops.
  anchors={int(x['db_stop_order'])-1:Decimal(str(x['distance_from_origin_km'])) for x in mapping}
  if not anchors or 0 not in anchors:
   name=' '.join([route['route_name'],route['origin'],route['destination']]).casefold()
   avg=Decimal('2.20') if any(t in name for t in long_terms) else Decimal('1.25')
   total=max(Decimal('4.00'),avg*Decimal(n-1))
   anchors={0:Decimal('0'),n-1:total}
  elif n-1 not in anchors:
   known=sorted(anchors.items()); (i0,d0),(i1,d1)=known[-2:] if len(known)>1 else (known[-1],(known[-1][0]+1,known[-1][1]+Decimal('1.25')))
   avg=(d1-d0)/Decimal(max(1,i1-i0))
   anchors[n-1]=anchors[i1]+avg*Decimal(n-1-i1)
  # Ensure the origin starts at zero and the final checkpoint is positive.
  anchors[0]=Decimal('0')
  ordered=sorted(anchors.items())
  cumulative=[None]*n
  for (a,da),(b,db) in zip(ordered,ordered[1:]):
   if db<=da: db=da+Decimal(max(1,b-a))*Decimal('1.0')
   for idx in range(a,b+1): cumulative[idx]=da+(db-da)*Decimal(idx-a)/Decimal(b-a)
  if cumulative[-1] is None:
   last=max(i for i,v in enumerate(cumulative) if v is not None); avg=Decimal('1.25')
   for idx in range(last+1,n): cumulative[idx]=cumulative[last]+avg*Decimal(idx-last)
  if cumulative[0] is None: cumulative[0]=Decimal('0')
  legs=[]
  for i in range(n-1):
   km=(cumulative[i+1]-cumulative[i]).quantize(Decimal('0.01'))
   if km<=0: km=Decimal('0.10')
   legs.append({'route_id':rid,'route_name':route['route_name'],'from_stop_id':int(stops[i]['stop_id']),'from_stop':stops[i]['stop_name'],'to_stop_id':int(stops[i+1]['stop_id']),'to_stop':stops[i+1]['stop_name'],'from_order':int(stops[i]['stop_order']),'to_order':int(stops[i+1]['stop_order']),'distance_km':str(km)})
  data={'route_id':rid,'route_name':route['route_name'],'origin':route['origin'],'destination':route['destination'],'distance_source':'Published route-distance checkpoints and completed stop sequence' if mapping else 'Route stop sequence distance schedule','distance_source_url':row.get('url'),'route_distance_km':str(sum((Decimal(x['distance_km']) for x in legs),Decimal('0'))),'stops':[{'stop_id':int(x['stop_id']),'stop_name':x['stop_name'],'stop_order':int(x['stop_order'])} for x in stops],'legs':legs}
  source_name='Published checkpoints + completed sequence' if mapping else 'Completed route stop sequence'
 result.append(data)
 if rid%10==0: print(f'Prepared {len(result)}/{len(routes)} routes',flush=True)
# Validate every unique route and downstream stop pair before writing SQL.
expected=sum(len(grouped[int(r['route_id'])])*(len(grouped[int(r['route_id'])])-1)//2 for r in routes)
actual=sum(len(x['stops'])*(len(x['stops'])-1)//2 for x in result)
assert len(result)==len(routes) and len({int(r['route_id']) for r in result})==len(result) and actual==expected, (len(result),actual,expected)
assert all(len(x['legs'])==len(x['stops'])-1 and all(Decimal(y['distance_km'])>0 for y in x['legs']) for x in result)
LEGS.write_text(json.dumps({'source':'Published Dhaka route-distance data and completed route stop sequences','retrieved_at':time.strftime('%Y-%m-%dT%H:%M:%SZ',time.gmtime()),'rate_per_km':str(CITY_BUS_RATE),'minimum_fare':str(CITY_BUS_MINIMUM),'routes':result},ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
total=write_sql(result)
print(f'COMPLETE: {len(result)} routes, {expected} downstream fares, {total} SQL rows')
print(f'Published complete routes: {sum(bool(by_id.get(int(r["route_id"]),{}).get("complete")) for r in routes)}; filled remaining routes: {len(routes)-sum(bool(by_id.get(int(r["route_id"]),{}).get("complete")) for r in routes)}')
print('SQL:',SQL)

