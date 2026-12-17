# Syntax check for every Swift file without Xcode: pip install tree-sitter tree-sitter-swift, then python3 tools/check_swift.py from the repo root.
import glob,sys
import tree_sitter_swift as ts, tree_sitter as T
p=T.Parser(T.Language(ts.language()))
bad=0
for f in sorted(glob.glob('**/*.swift',recursive=True)):
    src=open(f,'rb').read(); tr=p.parse(src)
    errs=[]
    def walk(n):
        if n.type=='ERROR' or n.is_missing: errs.append(n)
        if len(errs)<3:
            for c in n.children:
                if c.has_error or c.type=='ERROR' or c.is_missing: walk(c)
    if tr.root_node.has_error: walk(tr.root_node)
    if errs:
        bad+=1
        for e in errs[:2]:
            line=src.split(b'\n')[e.start_point[0]].decode()[:110]
            print(f"{f}:{e.start_point[0]+1} {'MISSING '+e.type if e.is_missing else 'ERROR'} | {line.strip()}")
print('files with errors:',bad)
