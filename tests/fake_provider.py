# A stand-in for another company's model service, for tests: answers in Anthropic's format and records what arrives,
# never the value of a secret, only whether it was ours. usage: fake_provider.py PORT LOGFILE
import json,os,sys,http.server,threading,time
log=open(sys.argv[2],'a')
class H(http.server.BaseHTTPRequestHandler):
    protocol_version='HTTP/1.1'
    def log_message(self,*a): pass
    def kind(self,v): return None if not v else 'OUR-KEY' if 'sk-fake-key' in v else 'OTHER-SECRET len %d'%len(v)
    def note(self,b):
        log.write(json.dumps({'path':self.path,'method':self.command,'x-api-key':self.kind(self.headers.get('x-api-key')),'authorization':self.kind(self.headers.get('authorization')),'model':b.get('model'),'effort':b.get('output_config'),'thinking':b.get('thinking'),'stream':b.get('stream'),'max':b.get('max_tokens'),'tools':len(b.get('tools') or []),'odd_tools':[t.get('type') for t in b.get('tools') or [] if t.get('type')],'msgs':[(m['role'],[c.get('type') for c in m['content']] if isinstance(m['content'],list) else 'text') for m in b.get('messages',[])],'headers':[h for h in self.headers if h.lower() not in('host','accept','connection')]})+'\n'); log.flush()
    def do_GET(self):
        self.note({})
        if self.path!='/user/balance': return self.out(200,{'data':[]})
        if 'sk-fake-key' not in (self.headers.get('authorization') or ''): return self.out(401,{'error':{'message':'Authentication Fails'}})
        self.out(200,json.load(open(sys.argv[2]+'.balance')))
    def do_HEAD(self): self.note({}); self.out(200,{})
    def out(self,c,o):
        d=json.dumps(o).encode(); self.send_response(c); self.send_header('content-type','application/json'); self.send_header('content-length',str(len(d))); self.end_headers()
        if self.command!='HEAD': self.wfile.write(d)
    def do_POST(self):
        b=json.loads(self.rfile.read(int(self.headers['content-length'])) or b'{}'); self.note(b)
        if 'count_tokens' in self.path: return self.out(200,{'input_tokens':100})
        k=(self.headers.get('x-api-key') or '')+(self.headers.get('authorization') or '')
        if 'sk-fake-key' not in k: return self.out(401,{'type':'error','error':{'type':'authentication_error','message':'Authentication Fails, Your api key is invalid'}})
        if 'sk-fake-key-empty' in k: return self.out(402,{'type':'error','error':{'type':'invalid_request_error','message':'Insufficient Balance'}})
        if not (b.get('model') or '').startswith('deepseek-'): return self.out(400,{'type':'error','error':{'type':'invalid_request_error','message':'Model Not Exist'}})
        txt=('<block>no</block> ' if not b.get('tools') else '')+'Hello from '+b['model']; u={'input_tokens':50,'cache_read_input_tokens':1000,'cache_creation_input_tokens':0,'output_tokens':42}; mid='msg_%d'%time.time_ns()
        if not b.get('stream'): return self.out(200,{'id':mid,'type':'message','role':'assistant','model':b['model'],'content':[{'type':'text','text':txt}],'stop_reason':'end_turn','stop_sequence':None,'usage':u})
        last=json.dumps(b['messages'][-1]['content'] if b['messages'][-1]['role']=='user' else [m for m in b['messages'] if m['role']=='user'][-1]['content'])
        if 'TOOL:' in last and 'tool_result' not in last:
            cmd=last.split('TOOL:')[1].split('END')[0].replace('\\\"','"').replace('\\\\','\\'); tid='toolu_%d'%time.time_ns()
            ev=[('message_start',{'message':{'id':mid,'type':'message','role':'assistant','model':b['model'],'content':[],'stop_reason':None,'stop_sequence':None,'usage':dict(u,output_tokens=1)}}),('content_block_start',{'index':0,'content_block':{'type':'tool_use','id':tid,'name':'Bash','input':{}}}),('content_block_delta',{'index':0,'delta':{'type':'input_json_delta','partial_json':json.dumps({'command':cmd,'description':'x'})}}),('content_block_stop',{'index':0}),('message_delta',{'delta':{'stop_reason':'tool_use','stop_sequence':None},'usage':{'output_tokens':42}}),('message_stop',{})]
        else: ev=[('message_start',{'message':{'id':mid,'type':'message','role':'assistant','model':b['model'],'content':[],'stop_reason':None,'stop_sequence':None,'usage':dict(u,output_tokens=1)}}),
        ('content_block_start',{'index':0,'content_block':{'type':'thinking','thinking':'','signature':''}}),('content_block_delta',{'index':0,'delta':{'type':'thinking_delta','thinking':'Let me think.'}}),('content_block_delta',{'index':0,'delta':{'type':'signature_delta','signature':'not-an-anthropic-signature'}}),('content_block_stop',{'index':0}),
        ('content_block_start',{'index':1,'content_block':{'type':'text','text':''}})]+[('content_block_delta',{'index':1,'delta':{'type':'text_delta','text':w+' '}}) for w in txt.split()]+[('content_block_stop',{'index':1}),('message_delta',{'delta':{'stop_reason':'end_turn','stop_sequence':None},'usage':{'output_tokens':42}}),('message_stop',{})]
        self.send_response(200); self.send_header('content-type','text/event-stream'); self.send_header('connection','close'); self.end_headers()
        for n,d in ev: self.wfile.write(('event: %s\ndata: %s\n\n'%(n,json.dumps(dict(d,type=n)))).encode()); self.wfile.flush()
        self.close_connection=True
def orphan():
    while os.getppid()!=1: time.sleep(1)
    os._exit(0)
threading.Thread(target=orphan,daemon=True).start()   # the test is gone
s=http.server.ThreadingHTTPServer(('127.0.0.1',int(sys.argv[1])),H); s.serve_forever()
