import commons, json, sys, time, urllib.parse
def info(titles, width=1280):
    out = {}
    for i in range(0, len(titles), 40):
        chunk = titles[i:i+40]
        p = dict(action='query', format='json', titles='|'.join(chunk), prop='imageinfo', iiprop='url|size|mime|extmetadata', iiurlwidth=width, redirects=1)
        for k in range(6):
            try:
                d = json.loads(commons.get(commons.API + '?' + urllib.parse.urlencode(p)))
                if 'error' in d: raise RuntimeError(d['error'])
                break
            except Exception as e: time.sleep(20)
        for pg in d.get('query', {}).get('pages', {}).values():
            if 'missing' in pg or 'imageinfo' not in pg: out[pg['title']] = None; continue
            ii = pg['imageinfo'][0]; md = ii.get('extmetadata', {})
            out[pg['title']] = dict(url=ii.get('thumburl') or ii.get('url'), orig=ii.get('url'), bytes=ii.get('size'), w=ii.get('width'), h=ii.get('height'), mime=ii.get('mime'), page=ii.get('descriptionurl'),
                license=md.get('LicenseShortName', {}).get('value', ''), author=md.get('Artist', {}).get('value', '')[:200])
        time.sleep(3)
    return out
if __name__ == '__main__':
    t = [l.strip() for l in open(sys.argv[1]) if l.strip()]
    r = info(t); json.dump(r, open(sys.argv[2], 'w'), indent=1)
    for k, v in r.items(): print('OK ' if v else '-- ', k, (v or {}).get('license', ''), (v or {}).get('w'))
