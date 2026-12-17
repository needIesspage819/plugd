"""Search Wikimedia Commons for free images (transparent PNG cutouts or photos)."""
import json, os, time, urllib.parse, urllib.request, io
from PIL import Image
UA = {'User-Agent': 'PlugdPersonalThemeApp/0.6 (personal, non-commercial; one-off asset fetch)'}
API = 'https://commons.wikimedia.org/w/api.php'

def get(url, tries=4):
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=40) as r: return r.read()
        except urllib.error.HTTPError as e:
            if e.code == 429: time.sleep(8 * (i + 1)); continue
            raise
    raise RuntimeError('rate limited')

def search(q, png=True, n=30, width=900):
    s = q + (' filemime:image/png' if png else ' filemime:image/jpeg')
    p = dict(action='query', format='json', generator='search', gsrnamespace=6, gsrsearch=s, gsrlimit=n,
             prop='imageinfo', iiprop='url|size|extmetadata', iiurlwidth=width)
    d = json.loads(get(API + '?' + urllib.parse.urlencode(p)))
    out = []
    for pg in (d.get('query', {}).get('pages', {}) or {}).values():
        ii = (pg.get('imageinfo') or [{}])[0]; md = ii.get('extmetadata', {})
        lic = md.get('LicenseShortName', {}).get('value', '')
        out.append(dict(title=pg['title'], url=ii.get('thumburl') or ii.get('url'), w=ii.get('width'), h=ii.get('height'),
                        page=ii.get('descriptionurl'), license=lic,
                        author=md.get('Artist', {}).get('value', ''), idx=pg.get('index', 99)))
    return sorted(out, key=lambda x: x['idx'])

def image(url):
    return Image.open(io.BytesIO(get(url)))
