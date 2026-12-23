import os, time, socket, struct, selectors, json, subprocess
from pathlib import Path
from datetime import datetime, timezone
from urllib.request import build_opener, ProxyHandler, Request
from urllib.error import HTTPError

event = struct.Struct('@llHHi')
devices = selectors.DefaultSelector()
host = socket.gethostname()
bucket = 'aw-input-counts_' + host
api = build_opener(ProxyHandler({}))

key_bucket = 'aw-keyboard-daily_' + host

def post(path, payload=None, target=bucket):
    url = 'http://127.0.0.1:5600/api/0/buckets/' + target + path
    req = Request(url, None if payload is None else json.dumps(payload, sort_keys=True).encode(), {'Content-Type':'application/json'})
    with api.open(req, timeout=3) as response:
        body = response.read()
        if payload is None:
            return json.loads(body)

def save_day(day, delta):
    from urllib.parse import urlencode
    from datetime import timedelta
    date = datetime.fromisoformat(day)
    start = date.astimezone(timezone.utc).isoformat()
    end = (date + timedelta(days=1)).astimezone(timezone.utc).isoformat()
    query = urlencode(dict(start=start,end=end,limit=5))
    rows = post('/events?'+query, target=key_bucket)
    row = next((r for r in rows if r['data'].get('day') == day), None)
    if row is None:
        row = dict(timestamp=(date.replace(hour=12) if day != datetime.now().date().isoformat() else datetime.now()).astimezone(timezone.utc).replace(microsecond=0).isoformat(),duration=0,data=dict(day=day,keys={}))
    totals = row['data']['keys']
    for code, n in delta.items():
        totals[code] = totals.get(code,0) + n
    candidate = peak.best.get(day)
    if candidate and candidate['cpm'] > row['data'].get('text_peak',{}).get('cpm',0):
        row['data']['text_peak'] = candidate
    post('/events',[row],key_bucket)
    peak.best.pop(day,None)

# Physical keys on the main typing block, including punctuation and space.
PRINTABLE = {*range(2,14), *range(16,28), *range(30,42), *range(43,54), 57, 86}

from collections import deque

class TextPeak:
    """Only coarse key classes live in the rolling window."""
    letters = {*range(16,28), *range(30,42), *range(44,53)}
    modifiers = {29,97,56,100,125,126}

    def __init__(self):
        self.window = deque()
        self.held = set()
        self.best = {}
        self.day = None

    def feed(self, us, code, value, fd):
        if code in self.modifiers:
            if value == 1:
                self.held.add((fd,code))
                self.window.clear()
            elif value == 0:
                self.held.discard((fd,code))
            return
        if value != 1 or self.held or code in (42,54,58):
            return
        q = self.window
        if code not in PRINTABLE:
            q.clear()
            return
        dt = datetime.fromtimestamp(us/1e6)
        day = dt.date().isoformat()
        if day != self.day or (q and not 0 <= us-q[-1][0] <= 1500000):
            q.clear()
        self.day = day
        category = 'L' if code in self.letters else ' ' if code == 57 else '.'
        # A bitmask records diversity without retaining key order.
        if not q:
            self.mask = 0
            self.mask_start = us
            self.previous_mask = 0
        if us-self.mask_start >= 2500000:
            self.previous_mask, self.mask = self.mask, 0
            self.mask_start = us
        if category == 'L':
            self.mask |= 1 << code
        q.append((us,category))
        while len(q)>1 and us-q[1][0]>=5000000:
            q.popleft()
        elapsed = us-q[0][0]
        if elapsed < 5000000 or (self.mask | self.previous_mask).bit_count()<5:
            return
        classes = ''.join(c for _,c in q)
        if classes.count('L') < len(q)*0.65 or sum(word.count('L')>=2 for word in classes.split()) < 2:
            return
        # First key starts the clock. Count completed intervals only.
        rate = round((len(q)-1)*60000000/elapsed,2)
        if rate > self.best.get(day,{}).get('cpm',0):
            self.best[day] = dict(cpm=rate,seconds=round(elapsed/1e6,3),
                                  chars=len(q)-1,at=dt.strftime('%H:%M:%S'))

peak = TextPeak()

def count(raw, keyboard, mouse, daily, fd=0):
    keys = clicks = typed = 0
    for sec, usec, kind, code, value in event.iter_unpack(raw):
        if kind == 1 and keyboard and 1 <= code <= 248:
            peak.feed(sec*1000000+usec,code,value,fd)
        elif kind == 1 and mouse and 272 <= code <= 279 and value == 1:
            peak.window.clear()
        if kind == 1 and value == 1:
            if keyboard and 1 <= code <= 248:
                keys += 1
                typed += code in PRINTABLE
                daily[str(code)] = daily.get(str(code),0) + 1
            elif mouse and 272 <= code <= 279:
                clicks += 1
    return keys, clicks, typed

def close(fd):
    peak.held = {pair for pair in peak.held if pair[0]!=fd}
    peak.window.clear()
    devices.unregister(fd)
    os.close(fd)

def refresh():
    session = subprocess.check_output(['loginctl','show-user',str(os.getuid()),'-p','Display','--value'], text=True, timeout=3).strip()
    state = {}
    if session:
        info = subprocess.check_output(['loginctl','show-session',session,'-p','Active','-p','LockedHint','-p','Type'],text=True,timeout=3)
        state = dict(line.split('=',1) for line in info.splitlines())
    if state.get('Active') != 'yes' or state.get('LockedHint') != 'no' or state.get('Type') != 'wayland':
        for fd in list(devices.get_map()):
            close(fd)
        return
    known = {item.data[0] for item in devices.get_map().values()}
    for path in Path('/dev/input').glob('event*'):
        if path in known:
            continue
        try:
            dev = path.stat().st_rdev
            props = Path(f'/run/udev/data/c{os.major(dev)}:{os.minor(dev)}').read_text().splitlines()
            keyboard = 'E:ID_INPUT_KEYBOARD=1' in props
            mouse = any('E:ID_INPUT_'+tag+'=1' in props for tag in ['MOUSE','TOUCHPAD'])
            if keyboard or mouse:
                fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
                devices.register(fd, selectors.EVENT_READ, (path,keyboard,mouse))
        except FileNotFoundError:
            continue
    if not devices.get_map():
        raise RuntimeError('Нет доступных устройств ввода')

def main():
    try:
        post('',dict(client='niri-counts',hostname=host,type='input.counts'))
    except HTTPError as exc:
        if exc.code != 304:
            raise
    keys = clicks = typed = 0
    try:
        post('',dict(client='niri-counts',hostname=host,type='keyboard.daily'),key_bucket)
    except HTTPError as exc:
        if exc.code != 304:
            raise
    days = {}
    scan = 0
    start = time.time()
    pending = []
    while True:
        now = time.time()
        if now >= scan or now < scan-5:
            refresh()
            scan = now + 5
        if int(now//10) != int(start//10):
            if devices.get_map() or keys or clicks:
                stamp = datetime.fromtimestamp(start,timezone.utc).isoformat()
                pending.append(dict(timestamp=stamp,duration=max(0,min(10,now-start)),data=dict(presses=keys,clicks=clicks,typed=typed)))
            keys = clicks = typed = 0
            start = now
            for day in list(peak.best):
                days.setdefault(day,{})
            for day in list(days):
                try:
                    save_day(day, days[day])
                    del days[day]
                except OSError as err:
                    print('Keyboard:',err,flush=True)
            if pending:
                try:
                    post('/events',pending)
                    pending.clear()
                except OSError as err:
                    print('ActivityWatch:',err,flush=True)
                    pending = pending[-360:]
        for item, _ in devices.select(.25):
            try:
                raw = os.read(item.fd, event.size*128)
            except BlockingIOError:
                continue
            except OSError:
                raw = b''
            if not raw:
                close(item.fd)
                continue
            k,c,t = count(raw,*item.data[1:],days.setdefault(datetime.now().date().isoformat(),{}),item.fd)
            keys += k
            clicks += c
            typed += t
            del raw

if __name__ == '__main__':
    main()
