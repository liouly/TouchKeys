"""Run with python3 packaging/test-model.py after preparing the speech SDK."""
import subprocess
import tempfile
import threading
from pathlib import Path
import json,time
from http.server import BaseHTTPRequestHandler,ThreadingHTTPServer
class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        assert self.path=='/v1/models'
        assert self.headers['Authorization']=='Bearer test-only'
        assert not self.headers.get('Content-Length')
        data=json.dumps({'data':[{'id':'beta'},{'id':'alpha','name':'Alpha Voice',
                         'supported_reasoning_levels':[{'effort':'low'},{'effort':'high'}]},
                         {'id':'beta'},None,{'id':3}]}).encode()
        self.send_response(200)
        self.send_header('Content-Type','application/json')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_POST(self):
        req=json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        assert self.headers['Authorization']=='Bearer test-only'
        assert req['stream']
        text=req['messages'][1]['content'] if 'messages' in req else req['input'][0]['content'][0]['text']
        if text!='原文':
            assert json.loads(text)=={'current':'继续改 touch kiss','history':['打开 TouchKeys'],
                                     'terms':[{'from':'Touch Kiss','to':'TouchKeys'}]}
        if req['model']=='timeout':
            time.sleep(4)
            return
        if self.path=='/v1/chat/completions':
            assert 'messages' in req and 'reasoning' not in req and req['reasoning_effort']=='high'
            frames=[{'choices':[{'delta':{'reasoning_content':'NO'}}]},{'choices':[{'delta':{'content':'改稿。'},'finish_reason':'stop'}]}]
        else:
            assert self.path=='/v1/responses' and req['store']==False and req['reasoning']['effort']=='low'
            frames=[{'type':'response.output_text.delta','delta':'改稿。'}]
            if req['model']!='partial':frames.append({'type':'response.completed'})
        data=''.join('data: '+json.dumps(f)+'\n\n' for f in frames).encode()
        self.send_response(200)
        self.send_header('Content-Type','text/event-stream')
        self.send_header('Content-Length',str(len(data)))
        self.end_headers()
        self.wfile.write(data)

root = Path(__file__).resolve().parents[1]
sdk = root / 'work/sherpa-onnx-v1.12.23-osx-universal2-static-no-tts'
with tempfile.TemporaryDirectory() as folder, ThreadingHTTPServer(('127.0.0.1',0), Handler) as server:
    binary = Path(folder) / 'ModelTest'
    frameworks = 'Cocoa Carbon QuartzCore IOKit ApplicationServices AVFoundation Accelerate CoreML CoreMedia AudioToolbox Security'
    subprocess.run(['clang','-fobjc-arc','-O2','-Werror','-I',sdk/'include',
                    'work/osk/ModelTest.m','work/osk/BaldurPinyin.m',
                    *sorted((sdk/'lib').glob('*.a')),'-lc++','-lcurl',
                    *[part for name in frameworks.split() for part in ('-framework',name)],
                    '-Wl,-dead_strip','-Wl,-no_warn_duplicate_libraries','-o',binary],cwd=root,check=True)
    threading.Thread(target=server.serve_forever,daemon=True).start()
    try:
        subprocess.run([binary,str(server.server_port)],cwd=folder,check=True)
    finally:
        server.shutdown()
