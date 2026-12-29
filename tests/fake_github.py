# A stand-in for api.github.com/user. usage: fake_github.py PORT LOGFILE
import http.server, json, sys
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        t = (self.headers.get('Authorization') or '').replace('Bearer ', '')
        open(sys.argv[2], 'a').write(json.dumps({'path': self.path, 'token': t}) + '\n')
        if t == 'github_pat_moved': self.send_response(302); self.send_header('Location', 'http://127.0.0.1:%s/elsewhere' % sys.argv[1]); self.end_headers(); return
        ok = t in ('github_pat_good', 'github_pat_old', 'ghp_read', 'ghp_repo'); self.send_response(200 if ok else 401)
        if t == 'github_pat_good': self.send_header('github-authentication-token-expiration', '2099-03-29 12:00:00 UTC')
        if t == 'github_pat_old': self.send_header('github-authentication-token-expiration', '2020-03-29 12:00:00 UTC')
        if t.startswith('ghp_'): self.send_header('X-OAuth-Scopes', 'gist, read:user' if t == 'ghp_read' else 'gist, repo')
        self.end_headers(); self.wfile.write(json.dumps({'login': 'Some-One', 'id': 42} if ok else {'message': 'Bad credentials'}).encode())
    def log_message(self, *a): pass
http.server.HTTPServer(('127.0.0.1', int(sys.argv[1])), H).serve_forever()
