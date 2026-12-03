import urllib.request, re, json, html, time
from urllib.parse import urljoin, quote
BASE='https://dhakabusroute.talukdaracademy.com.bd'
def get(url):
 req=urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0 (compatible; FarelineAcademicResearch/1.0)'})
 return urllib.request.urlopen(req,timeout=30).read().decode('utf-8','replace')
index=get(BASE+'/buses')
links=[]
for href in re.findall(r'href=[\"\']([^\"\']+)',index,re.I):
 if href.startswith('/buses/') and href not in links: links.append(href)
records=[]
for n,href in enumerate(links[:100],1):
 try:
  safe_href=quote(href,safe='/%')
  page=get(urljoin(BASE,safe_href))
  hm=re.search(r'<h1[^>]*>(.*?)</h1>',page,re.I|re.S)
  title=html.unescape(re.sub(r'<[^>]+>',' ',hm.group(1))).strip() if hm else href.rsplit('/',1)[-1]
  title=re.sub(r'\s+',' ',title)
  om=re.search(r'<ol[^>]*>(.*?)</ol>',page,re.I|re.S)
  stops=[]
  if om:
   for li in re.findall(r'<li[^>]*>(.*?)</li>',om.group(1),re.I|re.S):
    txt=html.unescape(re.sub(r'<[^>]+>',' ',li))
    txt=re.sub(r'\s+',' ',txt).strip()
    if txt and (not stops or txt.casefold()!=stops[-1].casefold()): stops.append(txt)
  if len(stops)>=8:
   name=re.sub(r'\s*বাস রুট\s*$','',title).strip()
   records.append({'route_name':name[:100],'origin':stops[0],'destination':stops[-1],'stops':stops,'source_url':urljoin(BASE,safe_href)})
  print(f'{n}/{min(100,len(links))} {title} :: {len(stops)} stops',flush=True)
 except Exception as e: print('ERROR',href,str(e),flush=True)
 time.sleep(0.1)
records=records[:50]
out=r'D:\workplace\scripts\curated_dhaka_routes_50.json'
with open(out,'w',encoding='utf-8') as f: json.dump(records,f,ensure_ascii=True,indent=2)
print('SAVED',out,'RECORDS',len(records),'TOTAL_STOP_LINKS',sum(len(x['stops']) for x in records),'UNIQUE_STOPS',len({s.casefold() for x in records for s in x['stops']}),flush=True)
