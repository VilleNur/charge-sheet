"""Keeps a record of the battery devices the widget has seen, to find out later what they were.

argv[1] is the list of all entries now, [{id, name, kind, level}]. Two things are written down, each
with what the system knows at that moment: every device the first time it is seen ("devices"), and
every time an entry has no name or no level, until that ends ("odd"). Both panels may give the
same list; the second changes nothing. "show" prints the record, "clear" empties "odd" only, or
all devices would count as new again. "forget ID" removes one device, also from read.py's memory.
"""
import fcntl, json, os, re, subprocess, sys, syslog, time
from pathlib import Path
from urllib.parse import unquote

KEEP = 40
UPOWER, DEVICE = 'org.freedesktop.UPower', 'org.freedesktop.UPower.Device'
TYPES = ('unknown','line power','battery','ups','monitor','mouse','keyboard','pda','phone','media player','tablet',
         'computer','gaming input','pen','touchpad','modem','network','headset','speakers','headphones','video',
         'other audio','remote control','printer','scanner','camera','wearable','toy','bluetooth')

def nameless(name): return not name or re.fullmatch(r'(Unknown )?Battery( \d+)?|Device|Unknown', name, re.I) is not None

def output(*command):
    try: return subprocess.run(command, capture_output=True, timeout=3).stdout.decode(errors='replace')
    except (OSError, subprocess.TimeoutExpired): return ''

def bus(native, root=Path('/sys/class/power_supply')):
    """How it is connected: "USB" (a cable or a receiver), "Bluetooth", or "" if that isn't known."""
    if 'bluez' in native: return 'Bluetooth'
    found = re.search(r'/(0003|0005):[0-9A-F]{4}:', os.path.realpath(root/native)) if native else None
    return {'0003':'USB','0005':'Bluetooth'}[found[1]] if found else ''

def upower():
    """All devices UPower lists, or None if it doesn't answer."""
    try: paths = json.loads(output('busctl','--json=short','call',UPOWER,'/org/freedesktop/UPower',UPOWER,'EnumerateDevices'))['data'][0]
    except (ValueError, KeyError, IndexError): return None
    found = []
    for path in paths:
        try: v = json.loads(output('busctl','--json=short','call',UPOWER,path,'org.freedesktop.DBus.Properties','GetAll','s',DEVICE))['data'][0]
        except (ValueError, KeyError, IndexError): continue
        get = lambda k: v.get(k, {}).get('data', '')
        kind = get('Type')
        found.append(dict(path=path.rsplit('/',1)[-1], type=TYPES[kind] if isinstance(kind,int) and kind<len(TYPES) else str(kind),
                          vendor=get('Vendor'), model=get('Model'), serial=get('Serial'), native=get('NativePath'), bus=bus(get('NativePath')), percent=get('Percentage')))
    return found

def supplies(root=Path('/sys/class/power_supply')):
    """What the kernel says: {name: model}."""
    found = {}
    for folder in sorted(root.glob('*')):
        try: fields = dict(l.partition('=')[::2] for l in (folder/'uevent').read_text().splitlines())
        except OSError: continue
        found[folder.name] = fields.get('POWER_SUPPLY_MODEL_NAME','')
    return found

def explain(entry, devices):
    """In words, what the system said about this entry."""
    own = '' if entry['id'].startswith('system:') else 'Logitech device, read by the widget itself. '
    if devices is None: return own+"The battery service (UPower) didn't answer"
    if nameless(entry['name']): match = [d for d in devices if not d['model']]
    else: match = [d for d in devices if d['model'] and (d['model'].lower() in entry['name'].lower() or entry['name'].lower() in d['model'].lower())]
    if not match: return own+('UPower did not list it' if own else 'UPower did not list it: probably an old entry that Plasma kept')
    return own+'In UPower: '+'; '.join(', '.join(filter(None, (d['path'], 'type '+d['type'], d['vendor'], d['model'], d['serial'] and 'serial '+d['serial'],
        d['native'] and d['native']!=d['path'] and 'from '+d['native'], f"level {d['percent']}%"))) for d in match)

def record(entries, log, now, look):
    """Changes `log` to fit `entries`. Returns the new devices, and the new and ended odd entries."""
    odd = {e['id']: e for e in entries if not e['level'] or nameless(e['name'])}
    ended = [r for r in log['odd'] if not r.get('until') and r['id'] not in odd]
    for r in ended: r['until'] = now
    open_ = {r['id'] for r in log['odd'] if not r.get('until')}
    seen = {r['id'] for r in log['devices']}
    fresh = [e for e in entries if not nameless(e['name']) and e['id'] not in seen]
    strange = [e for i, e in odd.items() if i not in open_]
    if fresh or strange:
        facts = look()
        make = lambda e: dict(id=e['id'], name=e['name'], kind=e.get('kind',''), level=e['level'], since=now, what=explain(e, facts['upower']), **facts)
        fresh, strange = [make(e) for e in fresh], [make(e)|dict(until=0) for e in strange]
        log['devices'] += fresh
        log['odd'] = (log['odd']+strange)[-KEEP:]
    return fresh, strange, ended

def about_devices(line):
    """Not the firewall's or the graphics driver's messages, which say nothing about a battery."""
    return not re.search(r'UFW|amdgpu|\[drm|nvidia|i915| xe 0000', line) and not line.startswith('--')

def look():
    kernel = [l for l in output('journalctl','-k','--since','-2min','--no-pager','--no-hostname','-o','short').splitlines() if about_devices(l)]
    return dict(upower=upower(), kernel=supplies(), messages=kernel[-8:],
                started=output('systemctl','show','upower','-p','ActiveEnterTimestamp','--value').strip())

def load(path):
    try: log = json.loads(path.read_text())
    except (OSError, ValueError): log = {}
    if not isinstance(log,dict): log = {}
    good = lambda l: [r for r in l if isinstance(r,dict) and {'id','name','since','level'} <= r.keys() and isinstance(r['id'],str) and isinstance(r['name'],str)] if isinstance(l,list) else []
    log = {k: good(log.get(k)) for k in ('devices','odd')}
    for r in log['devices']+log['odd']: r['messages'] = [l for l in r['messages'] if isinstance(l,str) and about_devices(l)] if isinstance(r.get('messages'),list) else []
    return log

def forget(folder, log, key):
    """Removes a device that isn't connected. If it comes back, it is recorded as new."""
    log['devices'] = [r for r in log['devices'] if r['id'] != key]
    log['odd'] = [r for r in log['odd'] if r['id'] != key or not r.get('until')]
    with (folder/'lock').open('a') as lock:   # read.py's
        fcntl.flock(lock, fcntl.LOCK_EX)
        for path in (folder/'devices.json', folder/'steps.json'):
            try: cache = json.loads(path.read_text())
            except (OSError, ValueError): continue
            if isinstance(cache, dict) and cache.pop(key, None) is not None:
                tmp = path.with_suffix('.tmp')
                tmp.write_text(json.dumps(cache, separators=(',',':'))); tmp.replace(path)

def main():
    import signal
    signal.alarm(30)
    folder = Path(os.environ.get('XDG_STATE_HOME') or Path.home()/'.local/state')/'battery-widget'
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    path, task = folder/'seen.json', sys.argv[1]
    if task == 'show': print(json.dumps(load(path))); return
    with (folder/'seen.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        log = load(path)
        if task == 'clear': fresh, strange, ended, log['odd'] = [], [], [], [r for r in log['odd'] if not r.get('until')]
        elif task == 'forget':
            fresh, strange, ended = [], [], []
            forget(folder, log, unquote(sys.argv[2]))
        else: fresh, strange, ended = record(json.loads(unquote(task)), log, int(time.time()), look)
        if fresh or strange or ended or task in ('clear','forget'):
            tmp = path.with_suffix('.tmp')
            tmp.write_text(json.dumps(log)); tmp.replace(path)
        syslog.openlog('battery-widget')
        for r in fresh: syslog.syslog(f"New device \"{r['name']}\" ({r['kind']}). {r['what']}")
        for r in strange: syslog.syslog(f"Entry without a name or level: \"{r['name']}\" ({r['kind']}). {r['what']}. UPower started {r['started']}")
        for r in ended: syslog.syslog(f"Entry \"{r['name']}\" is normal again or gone, after {r['until']-r['since']} s")
    print(json.dumps(log))
if __name__ == '__main__': main()
