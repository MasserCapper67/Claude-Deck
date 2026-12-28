import os,pty,sys,time,select,json,struct,fcntl,termios,signal,re
S=sys.argv[1]; name=sys.argv[2]; secs=float(sys.argv[3]); cfg=f'{S}/rec/{name}'; work=os.path.realpath(f'{S}/rec/work')
if name!='fresh':
    json.dump({**json.loads(sys.argv[4] if len(sys.argv)>4 else '{}'),'hasCompletedOnboarding':True,'theme':'dark','numStartups':3,'projects':{work:{'hasTrustDialogAccepted':True,'hasCompletedProjectOnboarding':True}}},open(cfg+'/.claude.json','w'))
pid,fd=pty.fork()
if pid==0:
    os.chdir(work); e=dict(os.environ,CLAUDE_CONFIG_DIR=cfg,TERM='xterm-256color',COLORTERM='truecolor')
    for k in list(e):
        if k.startswith('CLAUDE') and k!='CLAUDE_CONFIG_DIR' or k in('CI','NO_COLOR'): e.pop(k)
    os.execve('/var/jb/var/mobile/claude-code-ios/bin/claude',['claude'],e)
fcntl.ioctl(fd,termios.TIOCSWINSZ,struct.pack('HHHH',int(os.environ.get('ROWS','40')),110,0,0))
t0=time.time(); ev=[]; clicks=[float(q) for q in (sys.argv[5].split(',') if len(sys.argv)>5 else [])]
while time.time()-t0<secs:
    if clicks and time.time()-t0>clicks[0]:
        clicks.pop(0); os.write(fd,b'\x1b[<0;5;2M'); time.sleep(.03); os.write(fd,b'\x1b[<0;5;2m')
    r,_,_=select.select([fd],[],[],.05)
    if r:
        try:d=os.read(fd,65536)
        except OSError:break
        ev.append((time.time()-t0,d))
        if b'\x1b[c' in d: os.write(fd,b'\x1b[?62;22c')
        if b'\x1b[6n' in d: os.write(fd,b'\x1b[1;1R')
        if b'\x1b[>0q' in d or b'\x1b[>q' in d: os.write(fd,b'\x1bP>|iTerm2 3.5\x1b\\')
os.kill(pid,signal.SIGHUP); time.sleep(.3)
try: os.kill(pid,signal.SIGKILL)
except OSError: pass
import pickle; pickle.dump(ev,open(f'{S}/rec/{name}.pkl','wb'))
for _ in range(30):
    if os.waitpid(pid,os.WNOHANG)[0]: break
    time.sleep(.1)
print(name,len(ev),sum(len(d) for _,d in ev),sorted(set(re.findall(rb'\x1b\[\?[\d;]+[hl]',b''.join(d for _,d in ev)))))
