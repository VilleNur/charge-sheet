"""Tests for the battery widget's read.py and camera.py. Run: python3 test_read.py"""
import contextlib, io, json, os, socket, sys, tempfile, threading, unittest, unittest.mock
from pathlib import Path
CODE = Path(__file__).parent/'io.github.villenur.batteries/contents/code'
sys.path.insert(0, str(CODE)); sys.dont_write_bytecode = True
import camera, read, seen

CFG = dict(interval=30, history=True, offline=True, notify=True, full=True, low=15, rules={})
def device(percent, online=True, **more):
    return {'k': dict(id='k', model='G502 X', kind='mouse', percent=percent, approximate=False, online=online,
                      charging=False, full=False, missing=False)|more}

def drain(per_point, awake, asleep, until=50, step=30):
    """The estimate after draining from 100 %, `per_point` awake seconds for each point, sleeping in between."""
    cache, now, used, row = {}, 10**9, 0, None
    while used < (100-until)*per_point:
        for on, length in ((True, awake), (False, asleep)):
            for _ in range(length//step):
                now += step; used += step*on
                rows, _ = read.update(cache, device(100-int(used//per_point) if on else -1, on), CFG, now)
                if on: row = rows[0]
    return row['hours'], row['percent']*per_point/3600

class Estimate(unittest.TestCase):
    def test_sleep_between_uses(self):
        for awake, asleep in ((36000,0), (3600,3600), (900,1800), (900,60)):
            hours, true = drain(5400, awake, asleep)
            self.assertAlmostEqual(hours, true, delta=true*0.12, msg=f'awake {awake}, asleep {asleep}')
    def test_big_drop_while_the_pc_was_off(self):
        cache, now = {}, 10**9
        for i in range(8*120): now += 30; read.update(cache, device(90-i//120), CFG, now)
        before = read.update(cache, device(83), CFG, now+30)[0][0]['hours']
        after = read.update(cache, device(68), CFG, now+36000)[0][0]['hours']
        self.assertAlmostEqual(before, 83, delta=6); self.assertAlmostEqual(after, 68, delta=6)

class Alerts(unittest.TestCase):
    def test_full_when_only_one_panel_wants_it(self):
        for order in ((False,True), (True,False)):
            cache, sent = {}, []
            for step, d in enumerate((device(60,charging=True), device(99,charging=True), device(100,full=True))):
                for full in order: sent += read.update(cache, d, CFG|dict(full=full), 10**9+step*30)[1]
            self.assertEqual([a[3] for a in sent], ['Fully charged'])

class FromPlasma(unittest.TestCase):
    """Devices of other brands, which Plasma reads."""
    def go(self, cache, now, percent=None, cfg=CFG, **more):
        listed = [] if percent is None else [dict(id='system:Pad',model='Pad',kind='headset',percent=percent,charging=False,full=False)|more]
        cfg = cfg|dict(system=listed)
        return read.update(cache, read.from_plasma(listed), cfg, now)
    def test_last_level_and_no_notifications(self):
        cache, now, sent = {}, 10**9, []
        for step, more in enumerate((dict(percent=60,charging=True), dict(percent=100,full=True), dict(percent=40), dict(percent=9))):
            sent += self.go(cache, now+step*60, **more)[1]
        self.assertEqual(sent, [])
        row = self.go(cache, now+9999)[0][0]
        self.assertEqual((row['missing'],row['online'],row['percent'],row['last'],row['low'],row['order']), (True,False,9,now+180,False,30))
        self.assertEqual(self.go(cache, now+9999, cfg=CFG|dict(offline=False))[0], [])
        self.assertEqual(read.update(cache, {}, CFG, now+9999)[0], [], 'no list from Plasma: nothing is known')
        self.assertIn('system:Pad', cache)
        self.assertEqual((self.go(cache, now+31*read.DAY)[0], cache), ([], {}))
    def test_time_left(self):
        for big in (1, 10):   # some tell their level only in steps of 10
            cache, now, use = {}, 10**9, 1200
            for i in range(0, 65*use, 120): rows, _ = self.go(cache, now+i, -(-(100-i//use)//big)*big)
            true = 36*use/3600
            self.assertAlmostEqual(rows[0]['hours'], true, delta=true*(.1 if big==1 else .35), msg=big)

class Files(unittest.TestCase):
    """The whole program, with its own folders and a stand-in for notify-send."""
    def setUp(self):
        self.dir = Path(tempfile.mkdtemp()); self.addCleanup(__import__('shutil').rmtree, self.dir)
        (self.dir/'notify-send').write_text(f'#!/bin/sh\necho "$6|$7" >> {self.dir}/sent\n[ ! -e {self.dir}/broken ]\n')
        (self.dir/'notify-send').chmod(0o755)
        self.enterContext(unittest.mock.patch.dict(os.environ, XDG_STATE_HOME=str(self.dir), PATH=f"{self.dir}:{os.environ['PATH']}"))
        self.state = self.dir/'battery-widget/devices.json'
    def run_with(self, percent, cfg=CFG):
        with unittest.mock.patch.object(read, 'scan', lambda: device(percent)), unittest.mock.patch.object(read, 'scan_stepped', lambda *a: {}), unittest.mock.patch.object(sys, 'argv', ['', json.dumps(cfg)]), \
             contextlib.redirect_stdout(io.StringIO()) as out: read.main()
        return json.loads(out.getvalue())
    def test_strange_state_files(self):
        for text in ('null', '[]', '5', '{"zz":{}}', '{"k":null}', '{"k":{"samples":null,"v":2}}', '', '{"k'):
            self.state.parent.mkdir(exist_ok=True); self.state.write_text(text)
            for _ in range(2): self.assertEqual([r['percent'] for r in self.run_with(80)], [80], text)
    def test_a_warning_that_failed_is_sent_again(self):
        cfg = CFG|dict(rules=dict(k=dict(name="Mum's & co")))
        (self.dir/'broken').touch(); self.run_with(12, cfg); (self.dir/'broken').unlink()
        for _ in range(3): self.run_with(11, cfg)
        self.assertEqual((self.dir/'sent').read_text().splitlines(), ["Mum's & co|12% left · Charge soon", "Mum's & co|11% left · Charge soon"])

class IdleOnCharger(unittest.TestCase):
    def scan(self, **fields):
        with tempfile.TemporaryDirectory() as t:
            f = Path(t)/'hidpp_battery_0'; f.mkdir()
            f.joinpath('uevent').write_text(''.join(f'POWER_SUPPLY_{k}={v}\n' for k,v in (dict(MODEL_NAME='G502 X LIGHTSPEED',MANUFACTURER='Logitech',STATUS='Charging',ONLINE=0,CAPACITY=74)|fields).items()))
            return read.scan(Path(t))
    def test_cable_and_receiver(self):
        with tempfile.TemporaryDirectory() as t:
            def scan(*entries):
                for n, (online, status, level) in enumerate(entries):
                    f = Path(t)/f'hidpp_battery_{n}'; f.mkdir(exist_ok=True)
                    f.joinpath('uevent').write_text(f'POWER_SUPPLY_MODEL_NAME=G502 X\nPOWER_SUPPLY_ONLINE={online}\nPOWER_SUPPLY_STATUS={status}\n'+(f'POWER_SUPPLY_CAPACITY={level}\n' if level else ''))
                (d,) = read.scan(Path(t)).values(); return d['percent'], d['online'], d['idle']
            off, idle, on = (0,'Unknown',''), (0,'Charging',74), (1,'Discharging',60)
            for pair, expected in (((off,idle),(74,False,'Charging')), ((idle,off),(74,False,'Charging')), ((on,idle),(60,True,'')), ((idle,on),(60,True,'')), ((on,off),(60,True,'')), ((off,on),(60,True,''))):
                self.assertEqual(scan(*pair), expected, pair)
    def test_level_and_state(self):
        cache, n = {}, 10**9
        def row(now, **fields): r = read.update(cache, self.scan(**fields), CFG, now)[0][0]; return r['percent'], r['online'], r['charging'], r['full']
        self.assertEqual(row(n), (74,True,True,False))
        self.assertEqual(row(n+60,CAPACITY=75), (75,True,True,False))
        self.assertEqual(row(n+1800,CAPACITY=75), (75,True,True,False))
        for later in (2000,9000): self.assertEqual(row(n+later,CAPACITY=75), (75,False,False,False))   # stood still: switched off?
        self.assertEqual(row(n+9060,CAPACITY=76), (76,True,True,False))
        self.assertEqual(row(n+9120,CAPACITY=100,STATUS='Full'), (100,True,False,True))
        self.assertEqual(row(n+9180,CAPACITY=99,STATUS='Discharging'), (100,False,False,False))        # really asleep
        self.assertNotIn('idle', next(iter(cache.values())))

def answers(table, silent=False):
    """A stand-in for a device: (its file number, the questions it got). It sends other reports in between."""
    ours, its = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET); seen = []
    def run():
        while q := its.recv(64):
            seen.append(q); its.send(b'\x02'+bytes(9)); its.send(bytes((0x11,0xff,7,0))+bytes(16))
            if not silent: its.send((q[:4]+bytes(table[q[2],q[3]>>4])).ljust(20,b'\0'))
    threading.Thread(target=run, daemon=True).start()
    return ours, seen

class Hidpp(unittest.TestCase):
    PEBBLE = {(0,0):(7,), (7,0):(50,20,0), (7,1):(4,0,0xc2,0x1c,10)}
    def steps(self, silent=False, **change):
        ours, seen = answers(self.PEBBLE|{(int(k[1]),int(k[2])):v for k,v in change.items()}, silent)
        with ours: return read.ask_steps(ours.fileno(), .2), seen
    def test_steps(self):
        answer, seen = self.steps()
        self.assertEqual(answer, dict(level=50,next=20,status=0,steps=4)); self.assertEqual(len(seen), 3)
        for bad in (dict(silent=True), dict(f00=(0,)), dict(f70=(0,20,0)), dict(f70=(50,20,5)), dict(f71=(0,))): self.assertIsNone(self.steps(**bad)[0], bad)
        self.assertEqual([read.step_of(l,4) for l in (100,90,81,80,50,31,30,20,11,10,5)], [4,4,4,3,3,3,2,2,2,1,1])
    def test_on_the_cable(self):
        with tempfile.TemporaryDirectory() as t:
            (Path(t)/'device/hidraw/hidraw9').mkdir(parents=True)
            for volts, table, expected in ((False,{(0,0):(6,),(6,1):(83,0,1)},(83,'Charging')), (True,{(0,0):(5,),(5,0):(0x0f,0x13,0x80)},(46,'Charging')), (False,{(0,0):(0,)},None)):
                ours, _ = answers(table)
                with unittest.mock.patch.object(read.os, 'open', lambda *a: ours.detach()): self.assertEqual(read.ask(Path(t), volts), expected)
    def test_no_permission(self):
        with tempfile.TemporaryDirectory() as t:
            f = Path(t)/'hidpp_battery_0'; (f/'device/hidraw/hidraw9').mkdir(parents=True)
            def scan(status, allowed):
                f.joinpath('uevent').write_text(f'POWER_SUPPLY_MODEL_NAME=G502 X\nPOWER_SUPPLY_STATUS={status}\nPOWER_SUPPLY_ONLINE=1\nPOWER_SUPPLY_CAPACITY=40\n')
                with unittest.mock.patch.object(read, 'ask', lambda *a: None), unittest.mock.patch.object(read.os, 'access', lambda *a: allowed): return list(read.scan(Path(t)).values())[0]
            self.assertEqual([scan(*a)['barred'] for a in (('Charging',False),('Charging',True),('Discharging',False))], [True,False,False])
            row = read.update({}, {'k':scan('Charging',False)}, CFG, 10**9)[0][0]
            self.assertEqual((row['percent'],row['charging'],row['approximate'],row['barred']), (40,True,True,True))
    def test_a_recorded_charge(self):
        # G915 TKL, 26 Dec 2026: from 54% at 14:39, every 10 minutes from 14:50; full at 16:36. It must rise evenly.
        def cable(mv, flags):
            with tempfile.TemporaryDirectory() as t:
                (Path(t)/'device/hidraw/hidraw9').mkdir(parents=True); ours, _ = answers({(0,0):(5,),(5,0):(mv>>8,mv&255,flags)})
                with unittest.mock.patch.object(read.os, 'open', lambda *a: ours.detach()): return read.ask(Path(t), True)
        shown = [cable(mv,0x80)[0] for mv in (3929,3971,4002,4033,4064,4110,4147,4157)]
        self.assertEqual(shown, [62,68,73,78,82,88,92,93])
        self.assertLessEqual(abs(cable(3872,0x80)[0]-51), 2)      # 25 s on the cable, 51% before it
        self.assertEqual(cable(4157,0x81), (100,'Full')); self.assertEqual(cable(3831,0), (54,'Discharging'))
    def test_asks_rarely(self):
        n = 10**9; s = lambda age, **k: dict(read=n-age,tried=n-age)|k
        for saved, expected in (({},True), (s(60),False), (s(7100),False), (s(7300),True), (s(7300,failed=True,tried=n-60),False), (s(7300,failed=True,tried=n-1000),True), (s(-60),True)):
            self.assertEqual(read.due(saved, n), expected, saved)
    def test_whole_scan(self):
        with tempfile.TemporaryDirectory() as t:
            t = Path(t); (t/'sys/hidraw4/device').mkdir(parents=True); (t/'dev').mkdir(); (t/'dev/hidraw4').touch()
            (t/'sys/hidraw4/device/uevent').write_text('HID_ID=0005:0000046D:0000B021\nHID_UNIQ=x\n')
            scan = lambda now, force=False: list(read.scan_stepped(t, now, force, t/'sys', str(t/'dev')+'/').values())[0]
            with unittest.mock.patch.object(read, 'ask_steps', return_value=None) as ask:
                self.assertEqual((scan(10**9)['percent'], scan(10**9+60)['note'], ask.call_count), (-1,'No answer',1))
                ask.return_value = dict(level=10,next=0,status=0,steps=4); d = scan(10**9+1000); ask.return_value = None
                self.assertEqual((d['step'],d['steps'],d['note'],d['asof']), (1,4,'',0))
                old = scan(10**9+20000); self.assertEqual((old['step'],old['note'],old['asof']), (1,'No answer',10**9+1000))
                before = ask.call_count; scan(10**9+20060); scan(10**9+20060, True); self.assertEqual(ask.call_count, before+1)
            row, alerts = read.update({}, {'p':d}, CFG, 10**9)
            self.assertTrue(row[0]['low']); self.assertEqual(alerts[0][3], '1/4 left · Change the battery soon')
            ask = unittest.mock.Mock(return_value=dict(level=50,next=20,status=0,steps=4))
            with unittest.mock.patch.object(read, 'ask_steps', ask):
                (t/'steps.tmp').mkdir()                                    # can't be written: keep the old level, don't ask
                full = scan(10**9+40000); self.assertEqual((full['step'],full['asof'],ask.call_count), (1,10**9+1000,0)); self.assertIn("Can't save", full['note'])
                (t/'steps.tmp').rmdir(); d2 = scan(10**9+40060); self.assertEqual((d2['step'],d2['note'],d2['asof']), (3,'',0))
            (t/'steps.json').write_text('[1]'); self.assertEqual(scan(10**9)['percent'], -1)
            key = d['id']; good = dict(level=50,next=20,status=0,steps=4,read=10**9,tried=10**9,failed=False)
            for bad in (dict(level=50), good|dict(read='x'), good|dict(tried=None), good|dict(steps=0), good|dict(level='50'), [1], None):
                (t/'steps.json').write_text(json.dumps({key:bad,'other':good}))
                with unittest.mock.patch.object(read, 'ask_steps', return_value=None): self.assertEqual(scan(10**9+60)['percent'], -1, bad)
                self.assertEqual(json.loads((t/'steps.json').read_text())['other'], good)       # only the damaged one is dropped
            (t/'steps.json').write_text(json.dumps({key:good})); self.assertEqual(scan(10**9+60)['percent'], 50)
    def test_an_old_level_sends_nothing(self):
        d = lambda **k: device(10,asof=0,note='')['k']|k
        cache = {}; now = 10**9
        rows, alerts = read.update(cache, {'k':d(asof=now-9000,note='No answer')}, CFG, now)
        self.assertEqual((alerts,rows[0]['low'],rows[0]['last']), ([],True,now-9000))
        self.assertEqual(len(read.update(cache, {'k':d()}, CFG, now+9)[1]), 1)                  # a new answer does
    def test_one_fault_does_not_stop_the_rest(self):
        def broken(*a): raise KeyError('x')
        for name in ('scan','scan_stepped'):
            other = 'scan_stepped' if name=='scan' else 'scan'
            with unittest.mock.patch.object(read, name, broken), unittest.mock.patch.object(read, other, lambda *a: {'k':1}), contextlib.redirect_stderr(io.StringIO()):
                self.assertEqual(read.readings(None,0,False), {'k':1})

class Camera(unittest.TestCase):
    def users(self, holders, dump=b'[]'):
        done = unittest.mock.Mock(stdout=dump)
        with unittest.mock.patch.object(camera, 'holders', lambda: holders), unittest.mock.patch.object(camera, 'program', lambda pid, name: name), \
             unittest.mock.patch.object(camera.subprocess, 'run', lambda *a, **k: done): return camera.users()
    def test_names(self):
        self.assertEqual(self.users({}), ([], None))
        self.assertEqual(self.users({'1':'firefox','2':'zoom','3':'Firefox'}), (['Firefox','Zoom'], camera.RECHECK))
        self.assertEqual(self.users({'1':''}), (['Unknown program'], camera.RECHECK))
    def test_through_pipewire(self):
        def dump(name): return ('[{"id":1,"type":"X:Node","info":{"props":{"media.class":"Video/Source","api.v4l2.path":"/dev/video0"}}},'
            '{"id":2,"type":"X:Node","info":{"props":{"application.name":%s}}},{"id":4,"type":"X:Core"},'
            '{"id":3,"type":"X:Link","info":{"output-node-id":1,"input-node-id":2}}]' % name).encode('utf-8','surrogateescape')
        for name, shown in (('"obs"','Obs'), ('12.5','12.5'), ('true','True')): self.assertEqual(self.users({'9':'pipewire'}, dump(name))[0], [shown])
        self.assertEqual(self.users({'9':'pipewire'}, dump('"obs"').replace(b'v4l2',b'libcamera'))[0], ['Obs'])
        json.dumps(self.users({'9':'pipewire'}, dump('"a\udced\udca0\udc80"'))[0]).encode(); self.assertNotIn('\\ud', json.dumps(self.users({'9':'pipewire'}, dump('"a\udced\udca0\udc80"'))[0]))
        self.assertEqual(self.users({'9':'pipewire'}), ([], camera.UNUSED))              # not closed yet
        self.assertEqual(self.users({'9':'pipewire'}, b'broken')[0], ['PipeWire'])
    def test_unplugged(self):
        link = lambda p: {'/proc/7/fd/3':'/dev/video0', '/proc/8/fd/3':'/dev/video0 (deleted)'}[p]
        with unittest.mock.patch.object(camera.os, 'listdir', lambda p: ['7','8','self'] if p=='/proc' else ['3']), \
             unittest.mock.patch.object(camera.os, 'readlink', link), unittest.mock.patch.object(camera, 'read', lambda p: 'x\n'):
            self.assertEqual(camera.holders(), {'7':'x'})

class Hidden(unittest.TestCase):
    def alerts(self, cache, percent, hide, now, **more):
        return len(read.update(cache, device(percent,**more), CFG|dict(rules={'k':dict(hide=hide)}), now)[1])
    def test_no_notifications(self):
        cache = {}
        self.assertEqual([self.alerts(cache,10,True,10**9), self.alerts(cache,10,False,10**9+1)], [0,1])  # visible in the other panel
        cache = {}
        self.alerts(cache,80,True,10**9,charging=True)
        self.assertEqual([self.alerts(cache,100,True,10**9+9,full=True), self.alerts(cache,100,False,10**9+10,full=True)], [0,1])

class Seen(unittest.TestCase):
    UP = [dict(path='battery_x',type='tablet',vendor='',model='',serial='',native='x',percent=0),
          dict(path='gaming',type='gaming input',vendor='',model='Pad',serial='7',native='g',percent=60)]
    PAD, BLANK = dict(id='system:Pad',name='Pad',kind='other',level=True), dict(id='system:Battery 2',name='Battery 2',kind='other',level=False)
    def note(self, entries, log, now, up=UP):
        return [[r['name'] for r in l] for l in seen.record(entries, log, now, lambda: dict(upower=up,kernel={},messages=[],started=''))]
    def test_record(self):
        log = dict(devices=[],odd=[])
        self.assertEqual(self.note([self.PAD],log,10), [['Pad'],[],[]])
        self.assertEqual(self.note([self.PAD],log,20), [[],[],[]])          # also what the second panel does
        self.assertEqual(self.note([self.PAD,self.BLANK],log,30), [[],['Battery 2'],[]])
        self.assertEqual(self.note([],log,40), [[],[],['Battery 2']])
        self.assertEqual(self.note([self.PAD],log,50), [[],[],[]])          # a known device that comes back
        self.assertEqual([(r['since'],r['until']) for r in log['odd']], [(30,40)])
        self.assertEqual(self.note([self.PAD|dict(level=False)],log,60), [[],['Pad'],[]])
    def test_words(self):
        self.assertIn('battery_x, type tablet, from x', seen.explain(self.BLANK,self.UP))
        self.assertIn('old entry', seen.explain(self.BLANK,self.UP[1:]))
        self.assertIn('serial 7', seen.explain(self.PAD,self.UP))
        self.assertIn("didn't answer", seen.explain(self.PAD,None))
        self.assertIn('Read by the widget', seen.explain(dict(id='ab',name='G502 X'),self.UP))
    def test_names(self):
        self.assertEqual([seen.nameless(n) for n in ('','Battery','Battery 12','Unknown Battery','Pad','Battery Pack')], [True]*4+[False]*2)
    def test_messages(self):
        lines = ['kernel: amdgpu 0000:03:00.0: VM','kernel: [UFW BLOCK] IN=','-- No entries --','kernel: usb 8-7: USB disconnect','kernel: hid-steam 0003: connected']
        self.assertEqual([l for l in lines if seen.about_devices(l)], lines[3:])
    def test_forget(self):
        with tempfile.TemporaryDirectory() as d:
            for name in ('devices','steps'): (Path(d)/(name+'.json')).write_text('{"ab":{"seen":1},"cd":{"seen":2}}')
            log = dict(devices=[dict(id='ab',name='x'),dict(id='system:Pad',name='Pad')],odd=[dict(id='ab',until=5),dict(id='cd',until=5)])
            seen.forget(Path(d),log,'ab'); seen.forget(Path(d),log,'system:Pad')
            self.assertEqual((log['devices'],[r['id'] for r in log['odd']]),([],['cd']))
            for name in ('devices','steps'): self.assertEqual(json.loads((Path(d)/(name+'.json')).read_text()),{'cd':{'seen':2}})
    def test_damaged_file(self):
        with tempfile.TemporaryDirectory() as d:
            for text in ('','[]','{"odd":3,"devices":[1,{"id":"a"}]}'):
                (Path(d)/'f').write_text(text); self.assertEqual(seen.load(Path(d)/'f'), dict(devices=[],odd=[]))
            for messages, kept in ((5,[]), (None,[]), (['usb 1-2: new',7],['usb 1-2: new'])):
                (Path(d)/'f').write_text(json.dumps(dict(devices=[dict(id='a',name='x',since=1,level=True,messages=messages),dict(id=3,name=None,since=1,level=True)],odd=[])))
                self.assertEqual([r['messages'] for r in seen.load(Path(d)/'f')['devices']], [kept])

if __name__ == '__main__': unittest.main()
