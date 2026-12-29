"""Tests Supply.qml (power use and charge limit) against an invented UPower on a private bus.
Run: python3 test_supply.py ; it ends with "all passed". No real battery is touched."""
import os, subprocess, sys
from pathlib import Path
if len(sys.argv) < 2: sys.exit(subprocess.call(['dbus-run-session','--',sys.executable,__file__,'inside']))
os.environ['DBUS_SYSTEM_BUS_ADDRESS'] = os.environ['DBUS_SESSION_BUS_ADDRESS']  # before dbus is loaded
import dbus, dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib
DBusGMainLoop(set_as_default=True); bus=dbus.SystemBus(); I='org.freedesktop.UPower.Device'; B='/org/freedesktop/UPower/devices/battery_macsmc_battery'
name=dbus.service.BusName('org.freedesktop.UPower',bus)
class Root(dbus.service.Object):
    @dbus.service.method('org.freedesktop.UPower',out_signature='ao')
    def EnumerateDevices(self): return [dbus.ObjectPath(B.replace('battery_macsmc_battery',n)) for n in ('line_power_ADP0','battery_gone','battery_pen')]+[dbus.ObjectPath(B)]
class Bat(dbus.service.Object):
    v={'PowerSupply':dbus.Boolean(True),'EnergyRate':dbus.Double(4.113),'ChargeThresholdSupported':dbus.Boolean(True),'ChargeThresholdEnabled':dbus.Boolean(False),'ChargeEndThreshold':dbus.UInt32(0),'Percentage':dbus.Double(88)}
    refuse=False
    @dbus.service.method(dbus.PROPERTIES_IFACE,in_signature='s',out_signature='a{sv}')
    def GetAll(self,i): return self.v
    @dbus.service.method(dbus.PROPERTIES_IFACE,in_signature='ss',out_signature='v')
    def Get(self,i,k): return self.v[k]
    @dbus.service.signal(dbus.PROPERTIES_IFACE,signature='sa{sv}as')
    def PropertiesChanged(self,i,c,x): pass
    def put(self,k,val): self.v[k]=val; self.PropertiesChanged(I,{k:val},[])
    @dbus.service.method(I,in_signature='b')
    def EnableChargeThreshold(self,on):
        if self.refuse: raise dbus.DBusException('Not authorized',name='org.freedesktop.UPower.Device.Error.General')
        self.put('ChargeThresholdEnabled',dbus.Boolean(on))
    @dbus.service.method('test.Fake',in_signature='s')
    def Do(self,what):
        if what=='refuse': self.refuse=True
        if what=='watts': self.put('EnergyRate',dbus.Double(5.113))
        if what=='allow': self.refuse=False
        if what=='on': self.put('ChargeThresholdEnabled',dbus.Boolean(True))
        if what=='off': self.put('ChargeThresholdEnabled',dbus.Boolean(False))
Root(bus,'/org/freedesktop/UPower'); b=Bat(bus,B); pen=Bat(bus,B.replace('macsmc_battery','pen')); pen.v=dict(Bat.v,PowerSupply=dbus.Boolean(False),EnergyRate=dbus.Double(9)); loop=GLib.MainLoop(); ended=[]
test=subprocess.Popen(['timeout','15','qml6',str(Path(__file__).with_suffix('.qml'))],env=dict(os.environ,QT_QPA_PLATFORM='offscreen',QT_FORCE_STDERR_LOGGING='1'))
GLib.child_watch_add(GLib.PRIORITY_DEFAULT,test.pid,lambda pid,status: (ended.append(os.waitstatus_to_exitcode(status)),loop.quit())); loop.run()
sys.exit(ended[0])
