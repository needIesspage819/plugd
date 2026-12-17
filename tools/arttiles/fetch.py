import json, os, sys, time, hashlib
sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'cutouts'))
import commons
C = os.path.join(os.path.dirname(__file__), 'cache')
def path(title): return os.path.join(C, hashlib.md5(title.encode()).hexdigest()[:12] + ('.png' if title.lower().endswith('.png') else '.jpg'))
def fetch(db):
    for t, v in db.items():
        if not v: continue
        p = path(t)
        if os.path.exists(p): continue
        urls = [v['url']] + ([v['orig']] if v.get('orig') and (v.get('bytes') or 0) < 14e6 else [])
        for u in urls:
            if 'thumb.wikimedia.org' in u: continue
            try:
                b = commons.get(u); open(p, 'wb').write(b); print('got', t[5:60]); time.sleep(1.5); break
            except Exception as e: print('FAIL', t[5:50], str(e)[:60])
        continue
        try:
            pass; print('got', t[5:60]); time.sleep(1.5)
        except Exception as e: print('FAIL', t, e)
if __name__ == '__main__':
    db = {}
    for f in sys.argv[1:]: db.update(json.load(open(f)))
    fetch(db)
