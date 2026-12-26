#!/usr/bin/env python3
"""Bluetooth pairing agent for the bar (run by services/BluetoothService.qml).

BlueZ asks an agent whenever pairing needs you: a code to compare, type in or
read out, or permission to connect. This one passes the questions to the bar.

stdout, one JSON object per line:
  {"event": "request", "id": 1, "kind": KIND, "name": "...", "code": "..."}
  {"event": "done", "id": 1}      timed out, canceled or finished
stdin, one JSON object per line:
  {"id": 1, "accept": true, "value": "123456"}

KIND: confirm (compare code), pin / passkey (type a code here), display (type
the code on the device), pair (allow pairing), service (allow connecting).

Exits when stdin closes, so it never outlives the bar.
"""
import json
import sys

import dbus
import dbus.mainloop.glib
import dbus.service
from gi.repository import GLib

BLUEZ = "org.bluez"
AGENT = "org.bluez.Agent1"
DEVICE = "org.bluez.Device1"
PROPERTIES = "org.freedesktop.DBus.Properties"
PATH = "/quickshell/bluetooth_agent"


class Rejected(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Rejected"


class Canceled(dbus.DBusException):
    _dbus_error_name = "org.bluez.Error.Canceled"


def emit(**message):
    print(json.dumps(message), flush=True)


def ignore(*_args):
    pass


class Agent(dbus.service.Object):
    def __init__(self, bus):
        super().__init__(bus, PATH)
        self.bus = bus
        self.next_id = 1
        # The one open question: {id, kind, device, ok, fail}
        self.pending = None

    # ---- talking to the bar ----

    def ask(self, kind, device, ok=None, fail=None, code=""):
        if self.pending:
            if self.pending["kind"] != "display":
                if fail:
                    fail(Rejected("Another request is open"))
                return
            self.finish()
        self.pending = {"id": self.next_id, "kind": kind, "device": device, "ok": ok, "fail": fail}
        self.next_id += 1
        emit(event="request", id=self.pending["id"], kind=kind, name=self.name_of(device), code=code)

    def finish(self, error=None):
        """Drop the open question and take it off the screen."""
        pending, self.pending = self.pending, None
        if not pending:
            return
        if error and pending["fail"]:
            pending["fail"](error)
        emit(event="done", id=pending["id"])

    def answer(self, message):
        pending = self.pending
        if not pending or message.get("id") != pending["id"]:
            return
        self.pending = None
        kind, value = pending["kind"], str(message.get("value", ""))
        if message.get("accept") is not True:
            if kind == "display":
                self.device(pending["device"], DEVICE).CancelPairing(
                    reply_handler=ignore, error_handler=ignore)
            else:
                pending["fail"](Rejected("Rejected"))
        elif kind == "pin":
            if 1 <= len(value) <= 16:
                pending["ok"](value)
            else:
                pending["fail"](Rejected("Invalid PIN"))
        elif kind == "passkey":
            if value.isascii() and value.isdigit() and len(value) <= 6:
                pending["ok"](dbus.UInt32(int(value)))
            else:
                pending["fail"](Rejected("Invalid passkey"))
        elif kind != "display":
            if kind == "service":
                # Remember the choice, or BlueZ asks on every connection.
                self.device(pending["device"], PROPERTIES).Set(
                    DEVICE, "Trusted", dbus.Boolean(True, variant_level=1),
                    reply_handler=ignore, error_handler=ignore)
            pending["ok"]()

    # ---- helpers ----

    def device(self, path, interface):
        # No introspection (it blocks), so arguments need their exact D-Bus types.
        return dbus.Interface(self.bus.get_object(BLUEZ, path, introspect=False), interface)

    def name_of(self, path):
        try:
            return str(self.device(path, PROPERTIES).Get(DEVICE, "Alias", timeout=2))
        except dbus.DBusException:
            return path.rsplit("/dev_", 1)[-1].replace("_", ":")

    def device_changed(self, _interface, changed, _invalidated, path=None):
        """BlueZ doesn't say when a displayed code is no longer needed."""
        pending = self.pending
        if not pending or pending["kind"] != "display" or pending["device"] != path:
            return
        if changed.get("Paired") or not changed.get("Connected", True):
            self.finish()

    # ---- org.bluez.Agent1 ----

    @dbus.service.method(AGENT, in_signature="o", out_signature="s", async_callbacks=("ok", "fail"))
    def RequestPinCode(self, device, ok, fail):
        self.ask("pin", device, ok, fail)

    @dbus.service.method(AGENT, in_signature="o", out_signature="u", async_callbacks=("ok", "fail"))
    def RequestPasskey(self, device, ok, fail):
        self.ask("passkey", device, ok, fail)

    @dbus.service.method(AGENT, in_signature="ou", async_callbacks=("ok", "fail"))
    def RequestConfirmation(self, device, passkey, ok, fail):
        self.ask("confirm", device, ok, fail, code=f"{int(passkey):06d}")

    @dbus.service.method(AGENT, in_signature="o", async_callbacks=("ok", "fail"))
    def RequestAuthorization(self, device, ok, fail):
        self.ask("pair", device, ok, fail)

    @dbus.service.method(AGENT, in_signature="os", async_callbacks=("ok", "fail"))
    def AuthorizeService(self, device, _uuid, ok, fail):
        self.ask("service", device, ok, fail)

    @dbus.service.method(AGENT, in_signature="os")
    def DisplayPinCode(self, device, pincode):
        self.ask("display", device, code=str(pincode))

    @dbus.service.method(AGENT, in_signature="ouq")
    def DisplayPasskey(self, device, passkey, _entered):
        # Called again for every digit typed on the device.
        if self.pending and self.pending["kind"] == "display" and self.pending["device"] == device:
            return
        self.ask("display", device, code=f"{int(passkey):06d}")

    @dbus.service.method(AGENT)
    def Cancel(self):
        self.finish(Canceled("Canceled"))

    @dbus.service.method(AGENT)
    def Release(self):
        self.finish(Canceled("Released"))


def main():
    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    loop = GLib.MainLoop()
    bus = dbus.SystemBus()
    agent = Agent(bus)
    bus.add_signal_receiver(agent.device_changed, "PropertiesChanged", PROPERTIES, BLUEZ,
                            path_keyword="path", arg0=DEVICE)

    def on_bluez(owner):
        # Runs at start, and again whenever bluetoothd restarts.
        agent.finish(Canceled("Bluetooth restarted"))
        if not owner:
            return
        manager = dbus.Interface(bus.get_object(BLUEZ, "/org/bluez", introspect=False),
                                 "org.bluez.AgentManager1")
        try:
            manager.RegisterAgent(dbus.ObjectPath(PATH), "KeyboardDisplay")
            manager.RequestDefaultAgent(dbus.ObjectPath(PATH))
        except dbus.DBusException as error:
            # The bar restarts the script, which tries again.
            print(f"bluetooth-agent: {error}", file=sys.stderr, flush=True)
            loop.quit()

    def on_stdin(_source, _condition):
        line = sys.stdin.readline()
        if not line:
            loop.quit()
            return False
        try:
            message = json.loads(line)
        except ValueError:
            return True
        if isinstance(message, dict):
            agent.answer(message)
        return True

    bus.watch_name_owner(BLUEZ, on_bluez)
    GLib.io_add_watch(sys.stdin, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, on_stdin)
    loop.run()


if __name__ == "__main__":
    main()
