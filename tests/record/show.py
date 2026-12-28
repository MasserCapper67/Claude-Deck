import re
src=open('emu.py').read(); src=src[:src.index('prev=None')]
exec(src)
prev=None;pt=0
for t,fr in frames:
    s='\n'.join(''.join(c[0] for c in r[:13]) for r in fr[:5]); b=''.join('%d,%d%s '%(i,j,c[0]) for i,r in enumerate(fr[:5]) for j,c in enumerate(r[:11]) if c[1]=='#000000')
    if s!=prev: prev=s; print('--- %.2f (+%.2f)'%(t,t-pt),'inverse:',b); pt=t; print(s.replace(' ','.'))
