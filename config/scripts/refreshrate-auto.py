#!/usr/bin/env python3
"""refreshrate-auto -- on battery 60 Hz, on AC the panel's native rate.

Decided by the user on 2026-12-13. It replaces the 2026-08-12 "no policy" stance
in `refreshrate` (measured: 165 -> 60 Hz saves 5.46 W on battery, about 30% of
idle draw).

ACTS ONLY ON THE EDGE. The rate is set once at session start and once each time
the plug state changes, and never in between. SUPER+H or a bar click still wins:
it holds until the next plug/unplug. The 08-12 objection was "you game on battery
and read text on AC", and that is the part of it this answers.

THE RATE ITSELF IS SET BY `refreshrate`, not here. That script owns the three
measured traps (dead `hyprctl keyword`, bitdepth/cm riding on the mode string,
rounding the rate read back), the 60 Hz constant, the native rate taken from
hostfact, and the waybar signal. All this process knows is "low" or "native".

POWER COST WHILE IDLE: none that this process adds. It sits in a GLib main loop
blocked in poll() with no timeout, and wakes only for a D-Bus message. Every
few seconds UPower emits PropertiesChanged on the *device* objects (Percentage,
TimeToEmpty). This process subscribes to the *daemon* object
/org/freedesktop/UPower instead, which changes OnBattery and little else, so
the battery ticks never reach it. A sysfs or upower poll was ruled out for the
same reason.

DEBOUNCE: plugging in can flip OnBattery more than once within a second. A
2-second one-shot timer is restarted on every change, and the value read when
it fires is the one acted on. One mode change, not two.

LIFETIME IS THE HYPRLAND INSTANCE. logind here does not kill user processes at
logout (KillUserProcesses=no, see batwarn.py). An instance from the previous
session would keep running with a dead HYPRLAND_INSTANCE_SIGNATURE. So the
lock is per instance, and before acting this process checks that its instance's
socket directory still exists, and exits if it does not.

Started from hypr autostart, not a systemd user unit, for the same reason as
batwarn.py: graphical-session.target is inactive on this machine. Output goes
to the journal: journalctl -t refreshrate-auto.
"""

import fcntl
import os
import subprocess
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

RUNTIME = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
INSTANCE = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
LOCK_PATH = os.path.join(RUNTIME, f"refreshrate-auto-{INSTANCE or 'none'}.lock")
REFRESHRATE = os.path.expanduser("~/.config/scripts/refreshrate")

UPOWER = "org.freedesktop.UPower"
UPOWER_PATH = "/org/freedesktop/UPower"
DISPLAY_DEVICE = "/org/freedesktop/UPower/devices/DisplayDevice"
DEVICE_IFACE = "org.freedesktop.UPower.Device"
TYPE_BATTERY = 2

DEBOUNCE_S = 2
# Session start: give the compositor and waybar a moment. The mode is already
# applied from the config by then; this changes it a second time if needed.
STARTUP_DELAY_S = 3

_lock_handle = None


def log(msg):
    print(f"refreshrate-auto: {msg}", file=sys.stderr, flush=True)


def instance_alive():
    return bool(INSTANCE) and os.path.isdir(os.path.join(RUNTIME, "hypr", INSTANCE))


class Auto:
    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        # A proxy rather than a raw subscription, because the proxy tracks who
        # owns the name. That is how an upowerd restart becomes visible
        # (batwarn.py, _on_owner_changed, measured 2026-08-09).
        self.daemon = Gio.DBusProxy.new_sync(
            self.bus, Gio.DBusProxyFlags.NONE, None,
            UPOWER, UPOWER_PATH, UPOWER, None)
        self.daemon.connect("g-properties-changed", self._on_changed)
        self.daemon.connect("notify::g-name-owner", self._on_owner_changed)
        self.last = None      # last OnBattery acted on
        self.timer = 0

    def _get(self, path, iface, name):
        """Read off the bus, not the proxy cache (refilled async after an owner change)."""
        try:
            reply = self.bus.call_sync(
                UPOWER, path, "org.freedesktop.DBus.Properties", "Get",
                GLib.Variant("(ss)", (iface, name)), GLib.VariantType("(v)"),
                Gio.DBusCallFlags.NONE, 5000, None)
        except GLib.Error:
            return None
        return reply.unpack()[0]

    def _on_changed(self, _proxy, changed, _invalidated):
        if "OnBattery" in changed.unpack():
            self.schedule(DEBOUNCE_S)

    def _on_owner_changed(self, *_):
        # A restarted upowerd does not re-announce a value it did not change.
        # So read it again. Act only if it really differs from the last edge:
        # an upower upgrade must not override a manual choice.
        if self.daemon.get_name_owner() is not None:
            self.schedule(DEBOUNCE_S)

    def schedule(self, delay):
        if self.timer:
            GLib.source_remove(self.timer)
        self.timer = GLib.timeout_add_seconds(delay, self._fire)

    def _fire(self):
        self.timer = 0
        if not instance_alive():
            log("Hyprland örneği yok, çıkılıyor")
            GLib.idle_add(self.loop.quit)
            return GLib.SOURCE_REMOVE
        on_battery = self._get(UPOWER_PATH, UPOWER, "OnBattery")
        if on_battery is None or on_battery == self.last:
            return GLib.SOURCE_REMOVE
        self.last = on_battery
        target = "low" if on_battery else "native"
        log(f"OnBattery={on_battery} -> refreshrate set {target}")
        try:
            r = subprocess.run([REFRESHRATE, "set", target],
                               capture_output=True, text=True, timeout=20)
        except (OSError, subprocess.TimeoutExpired) as err:
            log(f"refreshrate çağrılamadı: {err}")
            return GLib.SOURCE_REMOVE
        if r.returncode != 0:
            log(f"refreshrate rc={r.returncode}: {r.stderr.strip()}")
        return GLib.SOURCE_REMOVE

    def run(self):
        if self._get(DISPLAY_DEVICE, DEVICE_IFACE, "Type") != TYPE_BATTERY:
            return 0  # no battery: there is no tradeoff to automate
        self.loop = GLib.MainLoop()
        self.schedule(STARTUP_DELAY_S)
        self.loop.run()
        return 0


def single_instance():
    # The handle lives in a module global: flock is held on the open file
    # description, and a local would close it (batwarn.py, measured).
    global _lock_handle
    handle = open(LOCK_PATH, "w")
    try:
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return False
    _lock_handle = handle
    return True


def main():
    if not instance_alive():
        log("HYPRLAND_INSTANCE_SIGNATURE yok ya da ölü; Hyprland oturumunda başlatılmalı")
        return 1
    if not single_instance():
        return 0
    try:
        return Auto().run()
    except GLib.Error as err:
        log(f"UPower'a bağlanılamadı: {err.message}")
        return 1


if __name__ == "__main__":
    sys.exit(main())
