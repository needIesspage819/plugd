#!/usr/bin/env python3
import csv, hashlib, json, os, re, struct, subprocess as sp, sys, time
from pathlib import Path
APP='com.plugd.app'
MODES=('preview-home','preview-lock','charging')
PRODUCT='38cb40ee60d32803c46219696f9db43b629071da'
TREE='04b6981390cb2f856f8ef6d0478c396db395cd7a'
SIZES={'bars':19,'digits':15,'glass':2,'liquid':19,'object':2,'orb':17,'orbit':1,'rings':14}
def insist(test,detail):
    if not test: raise ValueError(detail)
def digest(f): return hashlib.sha256(f.read_bytes()).hexdigest()
def catalog(root):
    out=[]
    for n,group in enumerate(('core','seasonal','places','art','openSource')):
        src=(root/'Shared'/('Theme.swift' if n==0 else 'ThemePacks.swift')).read_text()
        start='static let '+group+': [PlugdTheme] = ['
        block=src.split(start,1)[1].split('\n    ]',1)[0]
        p=(r'PlugdTheme\(id: "(\w+)", name: "([^"]+)"[\s\S]*?chargeStyle: \.(\w+)' if n==0 else r'\bT\("(\w+)", "([^"]+)"[\s\S]*?\bcharge: \.(\w+)')
        out.extend(re.findall(p,block))
    insist(len(out)==len({x[0] for x in out})==89,'catalog count')
    insist({k:sum(row[2]==k for row in out) for k in SIZES}==SIZES,'style counts')
    for id,name,style in out:
        print(id,name,style,'hidden' if id=='blockNight' else 'gallery',sep='\t')
def timestamp(): return time.time_ns()
def verify_png(p):
    with p.open('rb') as f: h=f.read(24)
    insist(h[:8]==b'\x89PNG\r\n\x1a\n' and h[12:16]==b'IHDR' and struct.unpack('>II',h[16:24])==(1206,2622),'wrong PNG')
def capture(dev,out,mode,start,stop):
    rows=list(csv.reader((out/'catalog.tsv').open(),delimiter='\t'))
    modes=MODES if mode=='all' else (mode,)
    insist(all(m in MODES for m in modes) and 0<=start<stop<=len(rows)==89,'invalid run parameters')
    shots=out/'shots'; shots.mkdir()
    bad=0
    def sim(args,timeout,check=True):
        return sp.run(['xcrun','simctl',*args],capture_output=True,text=True,timeout=timeout,check=check)
    with (out/'ledger.jsonl').open('x',buffering=1) as ledger:
        for scene in modes:
            for index,(id,name,style,vis) in enumerate(rows[start:stop],start):
                rec=dict(source=PRODUCT,tree=TREE,device=dev,model='iPhone 18 Pro',runtime='24B8117',scene=scene,index=index,id=id,style=style,start_ns=timestamp())
                try:
                    # Termination can be slow on iOS27; separate watchdogs and retain error rows.
                    terr=sim(['terminate',dev,APP],60,False)
                    if terr.returncode!=0:
                        why=(terr.stderr or terr.stdout).strip()
                        if not any(x in why.lower() for x in ('nothing to terminate','not running','no such process')):
                            raise RuntimeError('terminate: '+why[-700:])
                    args=['-snapshot',scene,'-snapTheme',id,'-plugd.chargeStyle',style,'-plugd.liveCharging','YES']
                    rec['args']=args
                    launched=sim(['launch',dev,APP,*args],150).stdout.strip()
                    match=re.fullmatch(re.escape(APP)+r':\s*([0-9]+)',launched)
                    insist(match is not None,'bad process: '+launched)
                    pid=int(match[1]); rec['pid']=pid
                    time.sleep(12); os.kill(pid,0)
                    f=shots/(scene+'-'+id+'.png')
                    sim(['io',dev,'screenshot',str(f)],65); os.kill(pid,0); verify_png(f)
                    rec.update(file=f.name,sha256=digest(f),bytes=f.stat().st_size,status='captured')
                except (OSError,ValueError,RuntimeError,sp.SubprocessError) as e:
                    rec.update(status='blocked',error=str(e)[:1000]); bad+=1
                rec['end_ns']=timestamp()
                ledger.write(json.dumps(rec)+'\n')
                print(scene,id,rec['status'],flush=True)
    if bad: raise SystemExit(f'{bad} blocked rows; keep the evidence.')
if __name__=='__main__':
    if sys.argv[1]=='catalog': catalog(Path(sys.argv[2]))
    elif sys.argv[1]=='capture': capture(sys.argv[2],Path(sys.argv[3]),sys.argv[4],int(sys.argv[5]),int(sys.argv[6]))
    else: raise SystemExit('catalog ROOT or capture DEVICE OUT MODE BEGIN END')
