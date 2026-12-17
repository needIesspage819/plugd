import commons, json, sys, time, urllib.parse
cat = sys.argv[1]; out = sys.argv[2]; res = []
cont = {}
while True:
    p = dict(action='query', format='json', generator='categorymembers', gcmtitle='Category:' + cat, gcmtype='file', gcmlimit=50,
             prop='imageinfo', iiprop='url|size|mime|extmetadata', iiurlwidth=800, **cont)
    for i in range(6):
        try: d = json.loads(commons.get(commons.API + '?' + urllib.parse.urlencode(p))); break
        except Exception as e: time.sleep(30)
    if 'error' in d: print(d['error']); time.sleep(30); continue
    for pg in d.get('query', {}).get('pages', {}).values():
        ii = (pg.get('imageinfo') or [{}])[0]; md = ii.get('extmetadata', {})
        res.append(dict(title=pg['title'], url=ii.get('thumburl'), mime=ii.get('mime'), w=ii.get('width'), h=ii.get('height'),
            page=ii.get('descriptionurl'), license=md.get('LicenseShortName', {}).get('value', ''), author=md.get('Artist', {}).get('value', '')[:200]))
    print(len(res), flush=True)
    if 'continue' not in d: break
    cont = {k: v for k, v in d['continue'].items()}; time.sleep(4)
json.dump(res, open(out, 'w'), indent=1)
