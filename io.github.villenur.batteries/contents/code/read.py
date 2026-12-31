"""One reading per invocation. No resident process or network access."""
import fcntl, hashlib, json, os, re, sys, time   # what is needed only now and then is imported there
from pathlib import Path
from urllib.parse import unquote

DAY = 86400
SETTLE = 900  # seconds after a charge when the level still sinks without being used
IDLE = 1800  # seconds an unused, charging device may stay at one level
# Battery voltage (mV) to percent, the same curve the kernel driver and Solaar use.
CURVE = ((3500,0),(3579,2),(3646,5),(3671,10),(3717,20),(3751,30),(3778,40),(3811,50),
         (3859,60),(3922,70),(3989,80),(4067,90),(4186,100))

# The charger lifts the voltage by about this much (mV); measured on a G915 TKL, 26 Dec 2026.
CHARGER = 60

def volts_to_percent(mv):
    if mv <= CURVE[0][0]: return 0
    for (v0,p0),(v1,p1) in zip(CURVE,CURVE[1:]):
        if mv <= v1: return round(p0+(p1-p0)*(mv-v0)/(v1-v0))
    return 100

# Bluetooth mice without a kernel battery driver, which know their level only in steps (HID++ 0x1000).
STEPPED = {'0005:0000046D:0000B021': 'Pebble'}
# Each question is a radio message, so a good answer is kept for ASK_EVERY seconds, also when the
# mouse reconnects or Plasma restarts. After a failure, wait for RETRY. Refresh skips both.
ASK_EVERY, RETRY = 2*3600, 900

def request(fd, limit, feature, function, *params):
    """One HID++ 2.0 question on an open hidraw device: the answer's data, or None."""
    import select
    # long report: id, device (0xff = this one), feature, function | our tag
    head = bytes((0x11,0xff,feature,function<<4|0x0b))
    os.write(fd, (head+bytes(params)).ljust(20,b'\0'))
    end = time.monotonic()+limit
    while (left := end-time.monotonic())>0 and select.select([fd],[],[],left)[0]:
        reply = os.read(fd,64)
        if len(reply)>=9 and reply[:4]==head: return reply[4:]
    return None

def ask_steps(fd, limit=2):
    """What a device with a stepped level says, or None without a usable answer."""
    found = request(fd, limit, 0, 0, 0x10, 0x00)
    if not found or not found[0]: return None
    now, about = request(fd, limit, found[0], 0), request(fd, limit, found[0], 1)
    # Level 0 = unknown, status 5 and up = an error. Neither means empty.
    if not now or not about or not 1<=now[0]<=100 or now[2]>4 or about[0]<2: return None
    return dict(level=now[0], next=now[1], status=now[2], steps=about[0])

def step_of(level, steps):
    """With four steps, the limits are those of the kernel's hid-logitech-hidpp."""
    if steps==4: return 1 if level<=10 else 2 if level<=30 else 3 if level<=80 else 4
    return min(steps, max(1, -(-level*steps//100)))

def due(saved, now):
    age, tried = now-saved.get('read',0), now-saved.get('tried',0)
    if age<0 or tried<0: return True   # the clock was set back
    if saved.get('failed') and tried<RETRY: return False
    return age>=ASK_EVERY

def save(path, data):
    """False if it can't be written, for example because the disk is full."""
    try:
        tmp = path.with_suffix('.tmp')
        tmp.write_text(json.dumps(data)); tmp.replace(path)
        return True
    except OSError: return False

def usable(saved):
    """One device's saved reading, or an empty one if anything in it is damaged."""
    number = lambda *keys: all(type(saved[k]) in (int,float) for k in keys)
    if not isinstance(saved,dict): return {}
    answer = [k for k in ('level','next','status','steps','read') if k in saved]
    if not number(*answer, *(k for k in ('tried',) if k in saved)) or answer and len(answer)<5: return {}
    if answer and not (0<=saved['level']<=100 and saved['steps']>=2): return {}
    return saved

def scan_stepped(folder, now, force=False, root=Path('/sys/class/hidraw'), dev='/dev/'):
    found, path, saved = {}, folder/'steps.json', None
    for node in sorted(root.glob('*')):
        try: fields = dict(line.partition('=')[::2] for line in (node/'device/uevent').read_text().splitlines())
        except OSError: continue
        name = STEPPED.get(fields.get('HID_ID'))
        if not name: continue
        if saved is None:
            try: saved = json.loads(path.read_text())
            except (OSError,ValueError): saved = {}
            saved = {k:usable(v) for k,v in saved.items()} if isinstance(saved,dict) else {}
        key = hashlib.sha256((name+'|'+fields.get('HID_UNIQ','')).encode()).hexdigest()[:16]
        mine, note = saved.setdefault(key,{}), ''
        if not os.access(dev+node.name, os.R_OK|os.W_OK): note = 'No permission to ask it'
        elif force or due(mine, now):
            # Saved as failed until it answers. If even that can't be saved, don't ask, as
            # nothing would then keep the next readings from asking again.
            mine.update(tried=now, failed=True)
            if not save(path, saved): note = "Can't save its reading, so not asked"
            else:
                answer = None
                try:
                    fd = os.open(dev+node.name, os.O_RDWR|os.O_NONBLOCK|os.O_CLOEXEC)
                    try: answer = ask_steps(fd)
                    finally: os.close(fd)
                except OSError: pass
                if answer:
                    mine.update(answer, read=now, failed=False)
                    save(path, saved)
        d = dict(id=key, model=name, kind='mouse', percent=mine.get('level',-1), approximate=True, online=True,
                 charging=mine.get('status') in (1,2,4), full=mine.get('status')==3, missing=False)
        if 'level' in mine:
            d.update(step=step_of(mine['level'],mine['steps']), steps=mine['steps'], next=mine['next'])
        if not note and mine.get('failed'): note = 'No answer'
        # With a note, the level is an old one: tell from when.
        found[key] = d|dict(note=note, asof=mine.get('read',0) if note and 'level' in mine else 0)
    return found

def locked(folder):
    """True if the user may not ask this device. Then its level while charging can be an old one."""
    nodes = list((folder/'device'/'hidraw').glob('hidraw*'))
    return bool(nodes) and not os.access('/dev/'+nodes[0].name, os.R_OK|os.W_OK)

def ask(folder, volts):
    """Ask a plugged-in device for its battery level: (percent, status), or None.

    The kernel reads it once when the cable goes in and then waits for updates that the
    G915 TKL and G502 X don't send there, so its own percentage stands still while charging.
    The keyboard only knows its voltage (volts=True), the mouse gives a percentage.
    """
    try:
        node = next((folder/'device'/'hidraw').glob('hidraw*')).name
        fd = os.open('/dev/'+node, os.O_RDWR|os.O_NONBLOCK|os.O_CLOEXEC)
    except (OSError, StopIteration):
        return None
    try:
        # Where is feature 0x1001 (battery voltage) or 0x1004 (unified battery)? Then read it.
        found = request(fd, 0.5, 0, 0, 0x10, 0x01 if volts else 0x04)
        reply = request(fd, 0.5, found[0], 0 if volts else 1) if found and found[0] else None
    except OSError:
        return None
    finally:
        os.close(fd)
    if not reply: return None
    if not volts:
        if not 1<=reply[0]<=100: return None  # 0 = gives no percentage
        return reply[0], {0:'Discharging',1:'Charging',2:'Charging',3:'Full'}.get(reply[2],'Not charging')
    mv, flags = reply[0]<<8|reply[1], reply[2]
    if not 2500<=mv<=5000: return None
    status = {0:'Charging',1:'Full'}.get(flags&7,'Not charging') if flags&0x80 else 'Discharging'
    return (100 if status=='Full' else volts_to_percent(mv-CHARGER if status=='Charging' else mv)), status

def scan(root=Path('/sys/class/power_supply')):
    found = {}
    for folder in sorted(root.glob('hidpp_battery_*')):
        try:
            fields = dict(line.partition('=')[::2] for line in (folder/'uevent').read_text().splitlines())
        except OSError:
            continue
        def get(k):
            return fields.get('POWER_SUPPLY_'+k, '')
        name = get('MODEL_NAME')
        if not name or get('MANUFACTURER').lower() not in ('', 'logitech'): continue
        key = hashlib.sha256((name+'|'+get('SERIAL_NUMBER')).encode()).hexdigest()[:16]
        kind = 'keyboard' if re.search(r'keyboard|keys|\bK\d{3}|G915',name,re.I) else (
            'mouse' if re.search(r'mouse|trackball|superlight|\b[GM]\d{3}\b|MX (Master|Anywhere|Vertical|Ergo)',name,re.I) else 'other')
        short = re.sub(r'\b(LIGHTSPEED|Wireless|RGB|Mechanical|Gaming|Keyboard|Mouse|Logitech)\b','',name,flags=re.I)
        status = get('STATUS')
        exact, barred = get('CAPACITY').isdigit(), False
        pct = min(100,int(get('CAPACITY'))) if exact else dict(Full=100,High=80,Normal=50,Low=20,Critical=5).get(get('CAPACITY_LEVEL'),-1)
        online = get('ONLINE')!='0' and status!='Unknown'
        # An unused mouse on a charger counts as disconnected and answers nothing, but still reports its charge.
        idle = status if get('ONLINE')=='0' and exact and status in ('Charging','Full') else ''
        # On the cable it can be there twice, and the receiver's entry says nothing then.
        if key in found and not online and (found[key]['online'] or not idle): continue
        if online and status in ('Charging','Full','Not charging'):
            volts = bool(get('VOLTAGE_NOW'))
            live = ask(folder, volts)
            if live: pct, status = live
            else: barred = locked(folder)
            exact = bool(live) and (status=='Full' or not volts)  # voltage reads high while charging
        found[key] = dict(id=key, model=' '.join(short.split()) or name, kind=kind, percent=pct,
                          approximate=not exact, online=online, charging=online and status=='Charging',
                          full=online and status=='Full', missing=False, idle=idle, barred=barred)
    return found

def readings(folder, now, force):
    """All devices. A fault with one kind must not stop the others."""
    found = {}
    for look in (scan, lambda: scan_stepped(folder,now,force)):
        try: found |= look()
        except Exception as e: print('battery-widget:', repr(e), file=sys.stderr)
    return found

def from_plasma(listed):
    """The devices Plasma reads, as the widget lists them, in the form of the others here."""
    return {d['id']: dict(id=d['id'], model=d['model'], kind=d['kind'], percent=round(d['percent']), approximate=False, online=True,
                          charging=d['charging'], full=d['full'], missing=False) for d in listed or []}

def update(cache, found, cfg, now):
    alerts, rows = [], []
    for key in list(cache):
        if key not in found and now-cache[key]['seen']>30*DAY: del cache[key]
    for key in sorted(set(cache)|set(found)):
        plasmas = key.startswith('system:')
        # Without Plasma's list (at the start, or from a settings page) nothing is known about these.
        if plasmas and cfg.get('system') is None: continue
        prev = cache.get(key, {})
        d = found.get(key,prev.get('device',{})).copy()
        idle = d.pop('idle','') if key in found else ''
        if key not in found: d.update(missing=True,online=False,charging=False,full=False,barred=False)
        # Believe it only while the level moves: a switched-off device would say "Charging" for ever.
        if not idle: prev.pop('idle',None)
        else:
            if prev.get('idle',[None])[0]!=d['percent']: prev['idle'] = [d['percent'],now]
            if 0<=now-prev['idle'][1]<=IDLE: d.update(online=True,charging=idle=='Charging',full=idle=='Full')
        old = prev.get('device',{})
        if not d['online'] or d['percent']<0:
            if old.get('percent',-1)>=0:
                d.update(percent=old['percent'],approximate=old['approximate'])
        # `asof`: the device didn't answer now, and this is its level from then.
        d['last'] = (d.get('asof') or now) if d['online'] and found[key]['percent']>=0 else old.get('last',0)
        state = prev
        state.update(device=d.copy(), seen=now if key in found else prev['seen'])
        cache[key] = state
        rule = cfg.get('rules',{}).get(key,{})
        d['label'] = rule.get('name','').strip() or d['model']
        d['order'] = rule.get('order',30 if plasmas else {'mouse':10,'keyboard':20,'other':30}[d['kind']])
        # No notifications: hidden in this panel, an old level, or Plasma sends them.
        silent = rule.get('hide',False) or bool(d.get('asof')) or plasmas
        threshold = rule.get('low',0) or cfg.get('low',15)
        pct = d['percent']
        known = d['online'] and found[key]['percent']>=0
        d['low'] = known and not (d['charging'] or d['full']) and pct<=threshold
        d['hours'] = -1
        if known:
            if d['charging'] or d['full'] or pct>max(threshold, state.get('warnedAt',101)+5):
                state.pop('warnedAt',None)
            if pct<95: state['fullSent']=False  # topping up at the end is no new charge
            if d['charging'] and not d['full']: state['wasCharging']=True
            if d['full'] or (pct==100 and not d['charging']):
                if cfg.get('full') and rule.get('full',True) and not silent and state.pop('wasCharging',False) and not state.get('fullSent'):
                    alerts.append((state,'fullSent',d['label'],'Fully charged'))
                    state['fullSent']=True
            elif not d['charging'] and pct<95: state.pop('wasCharging',None)
            if d['low'] and cfg.get('notify') and rule.get('notify',True) and not silent and 'warnedAt' not in state:
                alerts.append((state,'warnedAt',d['label'],f'{d["step"]}/{d["steps"]} left · Change the battery soon' if d.get('steps') else f'{pct}% left · Charge soon'))
                state['warnedAt']=pct
        # Accumulate measured time only while discharging. Discard gaps and charge cycles.
        if cfg.get('history',True):
            # Until version 2 the stretch was dropped when a device slept, so its samples are too short.
            samples = [s for s in state.get('samples',[]) if 0<=now-s[0]<=30*DAY] if state.get('v')==2 else []
            # base = [percent this stretch started at, awake seconds counted since, last reading].
            # Time across a gap (PC asleep or off, Plasma restarted) is skipped, but the stretch
            # is kept, so a slow-draining keyboard still reaches its next whole percent.
            # Only a drop of several percent across a gap says nothing about use, so it is left out.
            base = state.get('base')
            if base and base[0] > 100: base = [base[1], max(0, base[2]-base[0]), base[2]]  # old [start, pct, last]
            gap = max(300, cfg.get('interval',30)*3)
            measuring = known and not (d['charging'] or d['full'] or d['approximate'])
            if known and (d['charging'] or d['full']) or measuring and base and pct >= base[0]+3:
                state['charged'] = now  # on the cable now, or charged meanwhile
            if known and not measuring or 0 <= now-state.get('charged',0) < SETTLE:
                base = None
            elif known:
                if base and now-base[2]>gap and pct<base[0]-2: base = None
                if not base: base=[pct,0,now]
                dt = now-base[2]
                if 0 < dt <= gap: base[1] += dt
                base[2]=now
                if pct<base[0]:
                    if base[1]>0: samples.append([now,base[0]-pct,base[1]])
                    base=[pct,0,now]
            if measuring:
                drop=sum(s[1] for s in samples)
                secs=sum(s[2] for s in samples)
                if drop>=3 and secs>=1800 and len(samples)>=2:
                    d['hours']=round(pct*secs/drop/3600,1)
            state.update(samples=samples[-300:],base=base,v=2)
        if d['missing'] and not cfg.get('offline',True): continue
        d['hide'] = rule.get('hide',False)  # the widget must know it, or it would show the system's own reading
        rows.append(d)
    rows.sort(key=lambda d:(d['order'],d['model']))
    return rows,alerts

def notify(name, msg):
    import subprocess
    try: return subprocess.run(['notify-send','-a','Batteries and power','-i','input-mouse-battery','--',name,msg],timeout=4).returncode==0
    except subprocess.TimeoutExpired: return True   # it may have been shown
    except OSError: return False

def main():
    import signal
    signal.alarm(20)   # never keep the widget waiting; ending also frees the lock
    cfg=json.loads(unquote(sys.argv[1])) if len(sys.argv)>1 else {}
    folder=Path(os.environ.get('XDG_STATE_HOME') or Path.home()/'.local/state')/'battery-widget'
    folder.mkdir(mode=0o700,parents=True,exist_ok=True)
    path=folder/'devices.json'
    with (folder/'lock').open('a') as lock:
        fcntl.flock(lock,fcntl.LOCK_EX)
        try: cache=json.loads(path.read_text())
        except (OSError,ValueError): cache={}
        now=int(time.time())
        found=readings(folder,now,cfg.get('ask',False))|from_plasma(cfg.get('system'))
        try: rows,alerts=update(cache,found,cfg,now)
        except (AttributeError,IndexError,KeyError,TypeError,ValueError):  # not a file of ours
            cache={}
            rows,alerts=update(cache,found,cfg,now)
        print(json.dumps(rows),flush=True)
        if not cfg.get('preview'):
            for state,sent,name,msg in alerts:
                if notify(name,msg): continue
                del state[sent]                       # try again at the next reading
                if sent=='fullSent': state['wasCharging']=True
            tmp=folder/'devices.tmp'
            tmp.write_text(json.dumps(cache,separators=(',',':')))
            tmp.replace(path)
if __name__=='__main__': main()
