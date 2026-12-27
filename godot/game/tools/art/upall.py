from up import *
import sys
jobs=[(f,'hi/'+f[4:]) for d in ('cls','mate','en') for f in sorted(glob.glob('raw/'+d+'/*.png'))]
jobs+=[(f,'hi/'+f[len(A):]) for d in ('b','core','npc','region/*') for f in sorted(glob.glob(A+d+'/*.png')) if 'ground' not in f]
for s,o in jobs:
    if os.path.exists(o): continue
    os.makedirs(os.path.dirname(o),exist_ok=True); im=load(s)
    k=2.0
    if s.startswith('raw') and im.shape[0]>300: save(o,im); print('copy',o,flush=True); continue
    if s.startswith('raw') and im.shape[0]>300: k=600/im.shape[0]
    save(o,up2(im,k)); print(o,im.shape,flush=True)
print('ALLDONE',flush=True)
