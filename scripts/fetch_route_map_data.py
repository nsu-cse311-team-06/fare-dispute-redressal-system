#!/usr/bin/env python3
"""Fetch stop-by-stop road distances for Fareline routes from public route map pages."""
from __future__ import annotations
import argparse, csv, difflib, html, io, json, re, time
from pathlib import Path
from urllib.parse import quote
from urllib.request import Request, urlopen

ROOT = Path(__file__).resolve().parents[1]
INPUT = ROOT / 'scripts' / 'live-route-input.json'
OUTPUT = ROOT / 'scripts' / 'route-map-distances.json'
CACHE = ROOT / 'scripts' / 'route-map-page-cache'
UA = 'FarelineCSE311L/1.0 (North South University course project)'
ALIASES = {
    'baipayl': 'baipail', 'baipail': 'baipail',
    'zirani bazar': 'jiranibazar', 'jirani bazar': 'jiranibazar',
    'kallyanpur': 'kalyanpur',
    'malibagh': 'malibaghmoor', 'malibaghh': 'malibaghmoor', 'malibagh moor': 'malibaghmoor', 'malibagh mor': 'malibaghmoor',
    'kalshi pallabi': 'kalshi',
    'mirpur sade 11': 'mirpur1112', 'mirpur 11.5': 'mirpur1112', 'mirpur 11 5': 'mirpur1112',
    'shewra': 'sheora', 'rajlakshmi': 'rajlaxmi',
    'jashimuddin uttara': 'jashimuddin', 'jashimuddin': 'jashimuddin',
    'sony cinema hall': 'sonyhall', 'sony cenema hall': 'sonyhall', 'sony hall': 'sonyhall',
    'mogbazar': 'moghbazar', 'moghbazar': 'moghbazar',
    'kakoli': 'kakali', 'kakali': 'kakali',
    'mirpur 11 1 2': 'mirpur1112', 'mirpur 11 1/2': 'mirpur1112',
    'mirpur 11 1/2': 'mirpur1112',
    'nobinagar savar': 'nobinagar', 'nobinagar': 'nobinagar',
    'shishumela': 'shishumela', 'shishu mela': 'shishumela',
    'kalyanpur': 'kalyanpur', 'kallayanpur': 'kalyanpur',
    'khamar bari': 'khamarbari', 'khamarbari': 'khamarbari',
    'motijheel shapla chattar': 'motijheel', 'motijheel': 'motijheel',
    'paltan': 'paltan', 'palton': 'paltan',
    'asad gate': 'asadgate', 'asad gate ': 'asadgate',
    'mirpur 1': 'mirpur1', 'mirpur-1': 'mirpur1',
    'mirpur 2': 'mirpur2', 'mirpur-2': 'mirpur2',
    'mirpur 10': 'mirpur10', 'mirpur-10': 'mirpur10',
    'mirpur 11': 'mirpur11', 'mirpur-11': 'mirpur11',
    'mirpur 12': 'mirpur12', 'mirpur-12': 'mirpur12',
    'mirpur 14': 'mirpur14', 'mirpur-14': 'mirpur14',
    'gazipur chourasta': 'gazipurcrossroad', 'gazipur chowrasta': 'gazipurcrossroad',
    'gazipur crossroad': 'gazipurcrossroad',
    'demra staff quarter': 'demrastaffquarter',
    'uttara house building': 'housebuilding', 'house building': 'housebuilding',
    'kuril bishwa road': 'kurilbishwa', 'kuril bishaw road': 'kurilbishwa',
    'kuril bishwa': 'kurilbishwa',
    'technical': 'technical', 'technical bus stand': 'technical',
    'shewrapara': 'shewrapara', 'sheora': 'sheora', 'sheora bazar': 'sheora',
    'shahbag': 'shahbag', 'shahbagh': 'shahbag',
    'bangla motor': 'banglamotor', 'bagla motor': 'banglamotor',
    'sign board': 'signboard', 'signboard': 'signboard',
    'nandan park': 'nandanpark', 'nandan theme park': 'nandanpark',
    'amin bazar': 'aminbazar', 'aminbazar': 'aminbazar',
    'gabtoli bridge par': 'gabtoli', 'gabtoli': 'gabtoli',
    'notun bazar': 'notunbazar', 'natun bazar': 'notunbazar',
}

def slug(value: str) -> str:
    value = value.casefold().replace('&', ' and ')
    value = re.sub(r'[^a-z0-9]+', '-', value).strip('-')
    return value

def norm(value: str) -> str:
    raw = re.sub(r'[^a-z0-9]+', ' ', value.casefold()).strip()
    raw = ' '.join(raw.split())
    return ALIASES.get(raw, re.sub(r'[^a-z0-9]+', '', raw))

def fetch_page(url: str) -> str:
    req = Request(url, headers={'User-Agent': UA, 'Accept': 'text/html'})
    with urlopen(req, timeout=35) as response:
        if response.status != 200:
            raise RuntimeError(f'HTTP {response.status}')
        return response.read().decode('utf-8', 'replace')

def extract_csv(page: str) -> list[dict] | None:
    source = html.unescape(page)
    marker = 'data-island="csv-download-button"'
    i = source.find(marker)
    if i < 0:
        return None
    start = source.find('"csv":"', i)
    end = source.find('","label":"CSV"', start)
    if start < 0 or end < 0:
        return None
    raw = source[start + 7:end]
    try:
        text = json.loads('{"csv":"' + raw + '"}')['csv'].lstrip('\ufeff')
    except json.JSONDecodeError:
        return None
    rows = list(csv.DictReader(io.StringIO(text)))
    result = []
    for row in rows:
        name = (row.get('Stop') or '').strip()
        distance = (row.get('Distance (km)') or '').strip()
        if not name or not distance:
            continue
        result.append({'stop_name': name, 'distance_km': float(distance)})
    return result if len(result) >= 2 else None

def align_stops(database_stops: list[dict], map_stops: list[dict]) -> dict:
    index_by_name = {}
    for index, row in enumerate(map_stops):
        index_by_name.setdefault(norm(row['stop_name']), []).append(index)
    mapping, last_index, unmatched = [], -1, []
    for row in database_stops:
        key = norm(row['stop_name'])
        candidates = [i for i in index_by_name.get(key, []) if i > last_index]
        if not candidates:
            unmatched.append(row['stop_name'])
            continue
        chosen = candidates[0]
        mapping.append({'db_stop_id': int(row['stop_id']), 'db_stop_name': row['stop_name'],
                        'db_stop_order': int(row['stop_order']), 'map_stop_name': map_stops[chosen]['stop_name'],
                        'map_index': chosen, 'distance_from_origin_km': map_stops[chosen]['distance_km']})
        last_index = chosen
    return {'mapping': mapping, 'unmatched': unmatched,
            'matched_count': len(mapping), 'database_stop_count': len(database_stops),
            'complete': len(mapping) == len(database_stops)}

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--limit', type=int, help='Fetch only the first N routes for a diagnostic run')
    args = parser.parse_args()
    source = json.loads(INPUT.read_text(encoding='utf-8-sig'))
    routes, all_stops = source['routes'], source['route_stops']
    grouped = {}
    for row in all_stops:
        grouped.setdefault(int(row['route_id']), []).append(row)
    CACHE.mkdir(exist_ok=True)
    results = []
    selected = routes[:args.limit] if args.limit else routes
    for index, route in enumerate(selected, 1):
        route_id = int(route['route_id'])
        path = f"{slug(route['origin'])}-to-{slug(route['destination'])}"
        url = f'https://smartroutebd.com/en/buses/{path}'
        cache_file = CACHE / f'{route_id}.html'
        try:
            if cache_file.exists():
                page = cache_file.read_text(encoding='utf-8')
            else:
                page = fetch_page(url)
                cache_file.write_text(page, encoding='utf-8')
                time.sleep(0.25)
            map_stops = extract_csv(page)
            if not map_stops:
                raise RuntimeError('No stop-distance CSV found on route page')
            db_stops = sorted(grouped.get(route_id, []), key=lambda row: int(row['stop_order']))
            alignment = align_stops(db_stops, map_stops)
            result = {'route_id': route_id, 'route_name': route['route_name'], 'origin': route['origin'],
                      'destination': route['destination'], 'url': url, 'map_stop_count': len(map_stops),
                      'map_stops': map_stops, **alignment}
            results.append(result)
            print(f"{index}/{len(selected)} {route['route_name']}: {alignment['matched_count']}/{alignment['database_stop_count']} stops matched; page has {len(map_stops)}", flush=True)
        except Exception as exc:
            results.append({'route_id': route_id, 'route_name': route['route_name'], 'origin': route['origin'],
                            'destination': route['destination'], 'url': url, 'error': str(exc),
                            'matched_count': 0, 'database_stop_count': len(grouped.get(route_id, [])), 'complete': False})
            print(f"{index}/{len(selected)} {route['route_name']}: ERROR {exc}", flush=True)
    OUTPUT.write_text(json.dumps({'source': 'Smart Route BD stop-distance route pages',
                                  'retrieved_at': time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime()),
                                  'routes': results}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    complete = sum(1 for row in results if row.get('complete'))
    matched = sum(row.get('matched_count', 0) for row in results)
    print(f'COMPLETE ROUTES {complete}/{len(results)}; MATCHED STOPS {matched}/{sum(row.get("database_stop_count",0) for row in results)}; output={OUTPUT}', flush=True)

if __name__ == '__main__':
    main()





