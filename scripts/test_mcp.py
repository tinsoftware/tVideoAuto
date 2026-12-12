#!/usr/bin/env python3
"""Kiểm thử máy chủ MCP của tVideoAuto (cùng khuôn scripts/test_mcp.py của tFolderAudit) – dùng ở CI và khi phát triển.

  python3 scripts/test_mcp.py stdio <tvacli>          # app chưa chạy: công cụ chỉ đọc chạy ngay trong tiến trình --mcp
  python3 scripts/test_mcp.py http  <thư mục dữ liệu>  # app / --watch --mcp-serve đang chạy: đọc mcp-local.json, gọi POST /mcp

Chạy với TVA_DATA=<thư mục thử> (Pro dùng thử còn hạn). Không gọi mạng ngoài: link tải là example.invalid.
Gửi JSON với ensure_ascii=True (\\uXXXX) như nhiều client thật.
"""
import json, os, subprocess, sys, urllib.request


def fail(msg):
    print('LỖI:', msg)
    sys.exit(1)


class Stdio:
    def __init__(self, exe):
        self.p = subprocess.Popen([exe, '--mcp'], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
        self.n = 0

    def call(self, method, params=None):
        self.n += 1
        msg = {'jsonrpc': '2.0', 'id': self.n, 'method': method}
        if params is not None:
            msg['params'] = params
        self.p.stdin.write((json.dumps(msg) + '\n').encode())
        self.p.stdin.flush()
        line = self.p.stdout.readline()
        if not line:
            fail('máy chủ đóng stdout')
        r = json.loads(line)
        if r.get('id') != self.n:
            fail('sai id: %r' % r)
        return r

    def notify(self, method):
        self.p.stdin.write((json.dumps({'jsonrpc': '2.0', 'method': method}) + '\n').encode())
        self.p.stdin.flush()

    def close(self):
        self.p.stdin.close()
        self.p.wait(10)


class Http:
    def __init__(self, url, token):
        self.url, self.token, self.n = url, token, 0

    def raw(self, body, token=None, origin=None):
        h = {'Content-Type': 'application/json', 'Accept': 'application/json, text/event-stream',
             'Authorization': 'Bearer ' + (self.token if token is None else token)}
        if origin:
            h['Origin'] = origin
        req = urllib.request.Request(self.url, data=body.encode(), method='POST', headers=h)
        try:
            with urllib.request.urlopen(req, timeout=60) as f:
                return f.status, f.read().decode()
        except urllib.error.HTTPError as e:
            return e.code, e.read().decode()

    def call(self, method, params=None):
        self.n += 1
        msg = {'jsonrpc': '2.0', 'id': self.n, 'method': method}
        if params is not None:
            msg['params'] = params
        st, body = self.raw(json.dumps(msg))
        if st != 200:
            fail('HTTP %d: %s' % (st, body))
        return json.loads(body)

    def notify(self, method):
        st, _ = self.raw(json.dumps({'jsonrpc': '2.0', 'method': method}))
        if st != 202:
            fail('thông báo phải trả 202, nhận %d' % st)

    def close(self):
        pass


def tool(c, name, args=None):
    r = c.call('tools/call', {'name': name, 'arguments': args or {}})
    if 'result' not in r:
        fail('%s: %r' % (name, r))
    return r['result']


def ok(c, name, args=None):
    res = tool(c, name, args)
    if res.get('isError'):
        fail('%s lỗi: %s' % (name, res['content'][0]['text']))
    sc = res.get('structuredContent')
    if sc is None or json.loads(res['content'][0]['text']) != sc:
        fail('%s: text phải là JSON của structuredContent' % name)
    return sc


def common(c):
    r = c.call('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {}, 'clientInfo': {'name': 'test', 'version': '1'}})
    info = r['result']
    if info['serverInfo']['name'] != 'tvideoauto' or info['protocolVersion'] != '2025-06-18':
        fail('initialize: %r' % info)
    c.notify('notifications/initialized')
    if c.call('ping')['result'] != {}:
        fail('ping')
    names = [t['name'] for t in c.call('tools/list')['result']['tools']]
    for n in ['get_status', 'list_queue', 'get_job', 'get_history', 'list_channels', 'find_videos', 'list_options',
              'download', 'process_video', 'retry_job', 'stop_job', 'watch_channel']:
        if n not in names:
            fail('thiếu công cụ ' + n)
    if 'upload_video' in names:
        fail('upload_video chỉ có khi người dùng cho phép tải lên')
    tl = {t['name']: t for t in c.call('tools/list')['result']['tools']}
    if not tl['get_history']['annotations']['readOnlyHint'] or not tl['stop_job']['annotations']['destructiveHint']:
        fail('annotations')
    if 'confirm' not in tl['watch_channel']['inputSchema']['properties']:
        fail('watch_channel phải có tham số confirm (2 bước)')
    o = ok(c, 'list_options')
    if 'quality_keys' not in o or 'rules' not in o:
        fail('list_options: %r' % o)
    ok(c, 'get_history', {'limit': 5})
    ok(c, 'list_channels')
    p = c.call('prompts/list')['result']['prompts']
    if 'download_videos' not in [x['name'] for x in p]:
        fail('prompts/list')
    g = c.call('prompts/get', {'name': 'download_videos', 'arguments': {'links': 'https://example.invalid/v/1'}})
    if 'example.invalid' not in g['result']['messages'][0]['content']['text']:
        fail('prompts/get')
    if c.call('no/such')['error']['code'] != -32601:
        fail('method not found')
    r = c.call('tools/call', {'name': 'no_such_tool', 'arguments': {}})
    if 'error' not in r:
        fail('công cụ lạ phải trả lỗi')
    res = tool(c, 'upload_video', {'file': '/x.mp4', 'rule': 'x'})
    if not res.get('isError'):
        fail('upload_video phải bị chặn khi chưa cho phép')


def stdio(exe):
    c = Stdio(exe)
    common(c)
    st = ok(c, 'get_status')
    if st.get('app_running') is not False:
        fail('stdio không có app: app_running phải false')
    c.close()
    print('stdio OK')


def http(data):
    info = json.load(open(os.path.join(data, 'mcp-local.json')))
    c = Http('http://127.0.0.1:%d/mcp' % info['port'], info['token'])
    st, _ = c.raw('{"jsonrpc":"2.0","id":1,"method":"ping"}', token='sai')
    if st != 401:
        fail('token sai phải 401, nhận %d' % st)
    st, _ = c.raw('{"jsonrpc":"2.0","id":1,"method":"ping"}', origin='https://evil.example')
    if st != 403:
        fail('Origin lạ phải 403, nhận %d' % st)
    common(c)
    if ok(c, 'get_status').get('app_running') is not True:
        fail('app_running')
    d = ok(c, 'download', {'urls': ['https://example.invalid/v/mcp-test']})
    if not d['added']:
        fail('download: %r' % d)
    jid = d['added'][0]['id']
    d2 = ok(c, 'download', {'urls': ['https://example.invalid/v/mcp-test']})
    if d2['added'] or not d2['skipped']:
        fail('download trùng phải bị bỏ qua')
    ok(c, 'get_job', {'id': jid})
    # 2 bước: lần 1 kế hoạch + mã, mã sai bị từ chối, mã đúng mới làm
    p = ok(c, 'stop_job', {'id': jid})
    code = p.get('confirm_code')
    if not code or 'plan' not in p:
        fail('stop_job lần 1 phải trả kế hoạch + confirm_code')
    res = tool(c, 'stop_job', {'id': jid, 'confirm': 'ZZZZZZ'})
    if not res.get('isError'):
        fail('mã sai phải lỗi')
    res = tool(c, 'stop_job', {'id': jid + 999, 'confirm': code})
    if not res.get('isError'):
        fail('mã của việc khác phải lỗi')
    r = ok(c, 'stop_job', {'id': jid, 'confirm': code})
    if not r.get('ok'):
        fail('stop_job lần 2: %r' % r)
    res = tool(c, 'stop_job', {'id': jid, 'confirm': code})
    if not res.get('isError'):
        fail('mã chỉ dùng một lần')
    w = ok(c, 'watch_channel', {'url': 'https://www.tiktok.com/@mcp_test_demo'})
    if 'confirm_code' not in w:
        fail('watch_channel phải 2 bước')
    print('http OK')


if __name__ == '__main__':
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    if sys.argv[1] == 'stdio':
        stdio(sys.argv[2])
    elif sys.argv[1] == 'http':
        http(sys.argv[2])
    else:
        fail('chế độ lạ: ' + sys.argv[1])
