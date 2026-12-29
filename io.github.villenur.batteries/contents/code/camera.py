"""Print which programs use a camera as soon as that differs from argv[1], then exit.

The widget starts it again with the new answer. In between it sleeps: the kernel
(inotify) wakes it when a camera is opened, closed, plugged in or unplugged.
"""
import ctypes, glob, json, os, select, subprocess, sys, time
from urllib.parse import unquote

OPENED_CLOSED = 0x20 | 0x08 | 0x10          # IN_OPEN, IN_CLOSE_WRITE, IN_CLOSE_NOWRITE
CAME_WENT = 0x100 | 0x200 | 0x04            # IN_CREATE, IN_DELETE, IN_ATTRIB (udev sets the permissions last)
SETTLE = 0.3     # programs also open cameras for a moment, only to list them
# While a camera is open, its users can change without a sign: through PipeWire, or when a
# program hands it to another. So look again after this many seconds. Sooner if only PipeWire
# has it, which closes it a bit after the last user.
RECHECK, UNUSED = 15, 2
UNWATCHED = 5    # seconds; if the kernel has no watches left

def read(path):
    try:
        with open(path) as f: return f.read()
    except (OSError, UnicodeDecodeError): return ''

def holders():
    """Processes of this user that have a camera open: {pid: name}."""
    found = {}
    for pid in filter(str.isdigit, os.listdir('/proc')):
        try:
            for fd in os.listdir(f'/proc/{pid}/fd'):
                try: target = os.readlink(f'/proc/{pid}/fd/{fd}')
                except OSError: continue
                if target.startswith('/dev/video') and not target.endswith(' (deleted)'):  # unplugged
                    found[pid] = read(f'/proc/{pid}/comm').strip()
                    break
        except OSError: continue     # ended meanwhile, or another user's
    return found

def program(pid, name):
    """The name of the program a process belongs to: that of its first process with the same file."""
    def exe(p):
        try: return os.readlink(f'/proc/{p}/exe')
        except OSError: return None
    file = exe(pid)
    while file:
        parent = read(f'/proc/{pid}/stat').rpartition(')')[2].split()[1:2]
        if not parent or exe(parent[0]) != file: break
        pid = parent[0]
        name = read(f'/proc/{pid}/comm').strip() or name
    return name

def through_pipewire():
    """Programs that get a camera's picture from PipeWire."""
    try:
        out = subprocess.run(['pw-dump'], capture_output=True, timeout=5).stdout
        info = {o['id']: (o['type'], o.get('info') or {}) for o in json.loads(out.decode(errors='replace'))}
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired): return ['PipeWire']
    props = lambda i: info.get(i, ('', {}))[1].get('props') or {}
    names = []
    for kind, link in info.values():
        if not kind.endswith(':Link'): continue
        source, user = props(link.get('output-node-id')), props(link.get('input-node-id'))
        if source.get('media.class') == 'Video/Source' and ('api.v4l2.path' in source or 'api.libcamera.path' in source):
            client = props(user.get('client.id'))
            names.append(str(user.get('application.name') or client.get('application.name') or user.get('node.name') or ''))  # pw-dump turns "12" into 12
    return names

def users():
    """Names of the programs, and in how many seconds to look again (None: when woken)."""
    names, found = [], holders()
    for pid, name in found.items():
        names += through_pipewire() if name == 'pipewire' else [program(pid, name)]
    # "firefox" and "Firefox" are the same program
    names = {n[:1].upper() + n[1:] for n in names if n} or ({'Unknown program'} if names else set())
    again = RECHECK if names else UNUSED if 'pipewire' in found.values() else None
    return sorted(names), again

def main():
    known = json.loads(unquote(sys.argv[1])) if len(sys.argv) > 1 else None
    libc = ctypes.CDLL(None)
    libc.prctl(1, 15)                # end when Plasma does
    fd = libc.inotify_init1(os.O_NONBLOCK | os.O_CLOEXEC)
    watched = libc.inotify_add_watch(fd, b'/dev', CAME_WENT) >= 0
    while True:
        cameras = [libc.inotify_add_watch(fd, path.encode(), OPENED_CLOSED) >= 0 for path in glob.glob('/dev/video*')]
        now, again = users()
        if now != known: break
        if fd < 0: time.sleep(UNWATCHED); continue
        if not watched or not all(cameras): again = min(again or UNWATCHED, UNWATCHED)
        if select.select([fd], [], [], again)[0]:
            time.sleep(SETTLE)
            while True:
                try: os.read(fd, 65536)
                except BlockingIOError: break
    print(json.dumps(now), flush=True)

if __name__ == '__main__': main()
