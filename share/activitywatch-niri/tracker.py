import datetime, json, os, socket, subprocess, time, urllib.request, signal
from urllib.error import HTTPError

api = urllib.request.build_opener(urllib.request.ProxyHandler({}))
def post(bucket, data):
    req = urllib.request.Request('http://127.0.0.1:5600/api/0/buckets/'+bucket,
        json.dumps(data).encode(), {'Content-Type':'application/json'})
    with api.open(req, timeout=5) as response:
        response.read()

host = socket.gethostname()
window = 'aw-watcher-window_'+host
afk = 'aw-watcher-afk_'+host
for bucket, kind in [(window,'currentwindow'), (afk,'afkstatus')]:
    try:
        post(bucket,dict(client='niri-tracker',hostname=host,type=kind))
    except HTTPError as e:
        if e.code != 304:
            raise

idle = False
def change(sig, frame):
    global idle
    idle = sig == signal.SIGUSR1

signal.signal(signal.SIGUSR1, change)
signal.signal(signal.SIGUSR2, change)
pid = str(os.getpid())
monitor = subprocess.Popen(['swayidle','-w','timeout','180','kill -USR1 '+pid,'resume','kill -USR2 '+pid])
while monitor.poll() is None:
    focused = json.loads(subprocess.check_output(['niri','msg','-j','focused-window'],timeout=4))
    now = datetime.datetime.now(datetime.timezone.utc).isoformat()
    def beat(bucket, data):
        post(bucket+'/heartbeat?pulsetime=6',dict(timestamp=now,duration=0,data=data))
    beat(afk,dict(status='afk' if idle else 'not-afk'))
    if focused:
        beat(window,dict(app=focused.get('app_id') or 'unknown',title=focused.get('title') or ''))
    time.sleep(2)
raise SystemExit(1)
