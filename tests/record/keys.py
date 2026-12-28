# usage: keys.py ROOT NAME SECONDS CONFIG_JSON KEYS_JSON   KEYS: [[seconds, "text"], ...]   Like record.py, but types keys.
import sys,re,os
here=os.path.dirname(os.path.abspath(__file__)); keys=sys.argv.pop(5)
s=open(here+'/record.py').read()
s=re.sub(r"clicks=\[float.*?\]\)\]",lambda m:"clicks=json.loads(%r)"%keys,s,count=1)
s=re.sub(r"    if clicks and .*?\n.*?\n",lambda m:"    if clicks and time.time()-t0>clicks[0][0]: os.write(fd,clicks.pop(0)[1].encode())\n",s,count=1)
exec(s)
