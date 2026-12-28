import pickle,sys,re,json,os
S=sys.argv[1];name=sys.argv[2];ev=pickle.load(open(f'{S}/rec/{name}.pkl','rb'))
# tiny VT emulator
W,H=110,int(os.environ.get('ROWS','40')); g=[[(' ',None,None)]*W for _ in range(H)]; x=y=0; fg=bg=None; frames=[]; buf=''
tok=re.compile(r'\x1b\[([?>=<]?)([\d;:]*)[ !$"\']?([@-~])|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1bP.*?\x1b\\|\x1b[()][A-Z0-9]|\x1b[=>78cM]|([\s\S])')
def col(a,i):
    if a[i+1]==2: return '#%02x%02x%02x'%tuple(a[i+2:i+5]),i+4
    return 'x%d'%a[i+2],i+2
import codecs; dec=codecs.getincrementaldecoder('utf-8')('replace')
for t,d in ev:
    buf+=dec.decode(d); m=re.search(r'\x1b(?:\[[^@-~]*|\][^\x07\x1b]*|P[^\x1b]*)?$',buf); part=''
    if m: part=buf[m.start():]; buf=buf[:m.start()]
    for z in tok.finditer(buf):
        p,a,c,ch=z.groups()
        if ch:
            if ch=='\n': y+=1
            elif ch=='\r': x=0
            elif ch=='\b': x=max(0,x-1)
            elif ch>=' ':
                if x>=W: x=0;y+=1
                if y>=H: g.pop(0); g.append([(' ',None,None)]*W); y=H-1
                g[y][x]=(ch,fg,bg); x+=1
            if y>=H: g.pop(0); g.append([(' ',None,None)]*W); y=H-1
        elif c and not p:
            A=[int(q or 0) for q in a.replace(':',';').split(';')]; n=A[0] or 1
            if c=='A':y=max(0,y-n)
            elif c=='B':y=min(H-1,y+n)
            elif c=='C':x=min(W-1,x+n)
            elif c=='D':x=max(0,x-n)
            elif c=='E':y=min(H-1,y+n);x=0
            elif c=='F':y=max(0,y-n);x=0
            elif c=='G':x=n-1
            elif c=='d':y=min(H-1,n-1)
            elif c in'Hf': y=min(H-1,n-1); x=min(W-1,(A[1] if len(A)>1 and A[1] else 1)-1)
            elif c=='J':
                if A[0]>=2: g=[[(' ',None,None)]*W for _ in range(H)]
                elif A[0]==0:
                    g[y][x:]=[(' ',None,None)]*(W-x)
                    for k in range(y+1,H): g[k]=[(' ',None,None)]*W
            elif c=='K':
                if A[0]==0:g[y][x:]=[(' ',None,None)]*(W-x)
                elif A[0]==2:g[y]=[(' ',None,None)]*W
            elif c=='X': g[y][x:x+n]=[(' ',None,None)]*len(g[y][x:x+n])
            elif c=='m':
                i=0
                while i<len(A):
                    v=A[i]
                    if v==0: fg=bg=None
                    elif v==38: fg,i=col(A,i)
                    elif v==48: bg,i=col(A,i)
                    elif v==39: fg=None
                    elif v==49: bg=None
                    elif 30<=v<=37 or 90<=v<=97: fg='a%d'%v
                    i+=1
    buf=part; snap=[list(r) for r in g]
    if not frames or frames[-1][1]!=snap: frames.append((t,snap))

prev=None
for t,fr in frames:
    s='\n'.join(''.join(c[0] for c in r[:14]).rstrip() for r in fr[:9])
    b=[(i,j,c[0],c[1],c[2]) for i,r in enumerate(fr[:9]) for j,c in enumerate(r[:14]) if c[2]]
    if s!=prev: prev=s; print('--- %.2f'%t, b); print(s)
print('FINAL'); print('\n'.join(''.join(c[0] for c in r).rstrip() for r in frames[-1][1]))
