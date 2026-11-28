#!/usr/bin/env python3
"""Shrew dashboard for GNOME.

The Plasma applet's dashboard is QML inside plasmashell; this is the same page built with GTK4, and it
gets every number from the applet's own collector (monitor/code/sample.py). Nothing is measured here.
"""
import json
import os
import subprocess
import sys
import threading
import time

import gi

gi.require_version("Gtk", "4.0")
gi.require_version("Pango", "1.0")
from gi.repository import GLib, Gtk, Pango  # noqa: E402

try:
    gi.require_version("Adw", "1")
    from gi.repository import Adw  # noqa: E402

    HAVE_ADW = True
except (ValueError, ImportError):
    HAVE_ADW = False

SAMPLE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "code", "sample.py")
REFRESH_SECONDS = 2


def sample(quick=False):
    argv = [sys.executable, SAMPLE] + (["--quick"] if quick else [])
    result = subprocess.run(argv, capture_output=True, text=True, timeout=20)
    return json.loads(result.stdout)


def gib(value):
    if value is None:
        return "—"
    return f"{value / 1073741824:.1f} GiB"


def percent(part, whole):
    return 0.0 if not whole else max(0.0, min(100.0, 100.0 * part / whole))


class Card(Gtk.Box):
    """A titled group of rows, in the libadwaita 'card' style."""

    def __init__(self, title):
        super().__init__(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        if HAVE_ADW:
            self.add_css_class("card")
        self.set_margin_top(6)
        self.set_margin_bottom(6)
        heading = Gtk.Label(label=title, xalign=0)
        heading.add_css_class("heading")
        heading.set_margin_start(12)
        heading.set_margin_end(12)
        heading.set_margin_top(10)
        self.append(heading)
        self.body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=4)
        self.body.set_margin_start(12)
        self.body.set_margin_end(12)
        self.body.set_margin_bottom(10)
        self.append(self.body)
        self.heading = heading

    def row(self, label):
        line = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
        name = Gtk.Label(label=label, xalign=0)
        name.add_css_class("dim-label")
        value = Gtk.Label(label="—", xalign=1)
        value.set_hexpand(True)
        line.append(name)
        line.append(value)
        self.body.append(line)
        return value

    def bar(self):
        bar = Gtk.ProgressBar()
        bar.set_show_text(False)
        self.body.append(bar)
        return bar


class Dashboard(Gtk.ApplicationWindow):
    def __init__(self, application):
        super().__init__(application=application, title="Shrew")
        self.set_default_size(560, 780)

        header = Gtk.HeaderBar()
        self.set_titlebar(header)
        self.status = Gtk.Label(label="starting…")
        self.status.add_css_class("dim-label")
        header.pack_end(self.status)

        self.scroller = Gtk.ScrolledWindow()
        self.scroller.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        page = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12)
        page.set_margin_top(12)
        page.set_margin_bottom(12)
        page.set_margin_start(12)
        page.set_margin_end(12)
        self.scroller.set_child(page)
        self.set_child(self.scroller)

        self.cpu_card = Card("Processor")
        self.cpu_value = self.cpu_card.row("Total")
        self.cpu_bar = self.cpu_card.bar()
        self.cpu_load = self.cpu_card.row("Load")
        self.cpu_pressure = self.cpu_card.row("Pressure")
        self.cores_box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=2)
        self.cpu_card.body.append(self.cores_box)
        page.append(self.cpu_card)

        self.mem_card = Card("Memory")
        self.mem_value = self.mem_card.row("Used")
        self.mem_bar = self.mem_card.bar()
        self.swap_value = self.mem_card.row("Swap")
        page.append(self.mem_card)

        self.system_card = Card("System")
        self.uptime_value = self.system_card.row("Uptime")
        self.kernel_value = self.system_card.row("Kernel")
        self.model_value = self.system_card.row("Hardware")
        self.temp_value = self.system_card.row("Temperature")
        page.append(self.system_card)

        self.gpu_card = Card("Graphics")
        page.append(self.gpu_card)

        self.net_card = Card("Network")
        page.append(self.net_card)

        self.disk_card = Card("Storage")
        page.append(self.disk_card)

        self.proc_card = Card("Processes")
        page.append(self.proc_card)

        self._previous = None
        self._previous_time = None
        self._previous_net = None
        self._previous_disks = None
        self._previous_ticks = {}
        self._busy = False
        self._refreshing = True

        GLib.timeout_add(REFRESH_SECONDS * 1000, self._tick)
        self.connect("close-request", self._on_close)
        self._tick()

    def _on_close(self, *_):
        self._refreshing = False
        return False

    def _tick(self):
        if not self._refreshing:
            return GLib.SOURCE_REMOVE
        if not self._busy:
            self._busy = True
            threading.Thread(target=self._collect, daemon=True).start()
        return GLib.SOURCE_CONTINUE

    def _collect(self):
        try:
            data = sample()
        except Exception as error:  # noqa: BLE001
            GLib.idle_add(self._failed, str(error))
            return
        GLib.idle_add(self._apply, data)

    def _failed(self, message):
        self._busy = False
        self.status.set_text("collector error")
        self.cpu_value.set_text(message[:80])
        return GLib.SOURCE_REMOVE

    def _apply(self, data):
        self._busy = False
        now = time.monotonic()
        cpu = data.get("cpu") or {}
        total = cpu.get("cpu")
        usage = None
        if total and self._previous and total[0] > self._previous[0]:
            ticks = total[0] - self._previous[0]
            idle = total[1] - self._previous[1]
            usage = 100.0 * (ticks - idle) / ticks
        elif total:
            usage = percent(total[0] - total[1], total[0])

        per_core = []
        for name, value in cpu.items():
            if name == "cpu" or not isinstance(value, list) or len(value) < 2:
                continue
            before = self._previous_ticks.get(name)
            if before and value[0] > before[0]:
                ticks = value[0] - before[0]
                idle = value[1] - before[1]
                per_core.append((name, 100.0 * (ticks - idle) / ticks))
            self._previous_ticks[name] = value

        mem = data.get("mem") or {}
        mem_total = mem.get("MemTotal") or 0
        mem_used = mem_total - (mem.get("MemAvailable") or mem.get("MemFree") or 0)
        swap_total = mem.get("SwapTotal") or 0
        swap_used = swap_total - (mem.get("SwapFree") or 0)

        net = data.get("net") or {}
        rates = {}
        elapsed = max(0.001, now - self._previous_time) if self._previous_time else 0.0
        if self._previous_net and elapsed:
            for iface, counters in net.items():
                before = self._previous_net.get(iface)
                if before:
                    rates[iface] = ((counters[0] - before[0]) / elapsed,
                                    (counters[1] - before[1]) / elapsed)
        self._previous_net = net
        if total:
            self._previous = total

        if usage is not None:
            self.cpu_value.set_text(f"{usage:.0f}%")
            self.cpu_bar.set_fraction(min(1.0, usage / 100.0))
        load = data.get("load") or []
        self.cpu_load.set_text(" ".join(load) if load else "—")
        pressure = data.get("pressure") or {}
        self.cpu_pressure.set_text(
            f"cpu {pressure.get('cpu', 0):.1f}% · io {pressure.get('io', 0):.1f}%"
            if pressure else "—")

        while self.cores_box.get_first_child():
            self.cores_box.remove(self.cores_box.get_first_child())
        for name, value in per_core[:16]:
            line = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            label = Gtk.Label(label=name, xalign=0, width_chars=6)
            label.add_css_class("dim-label")
            bar = Gtk.ProgressBar()
            bar.set_hexpand(True)
            bar.set_fraction(min(1.0, value / 100.0))
            text = Gtk.Label(label=f"{value:.0f}%", xalign=1, width_chars=5)
            line.append(label)
            line.append(bar)
            line.append(text)
            self.cores_box.append(line)

        self.mem_value.set_text(f"{gib(mem_used)} of {gib(mem_total)} "
                                f"({percent(mem_used, mem_total):.0f}%)")
        self.mem_bar.set_fraction(percent(mem_used, mem_total) / 100.0)
        self.swap_value.set_text(f"{gib(swap_used)} of {gib(swap_total)}" if swap_total else "none")

        minutes = int((data.get("uptime") or 0) / 60)
        self.uptime_value.set_text(f"{minutes // 60}h {minutes % 60:02d}m")
        self.kernel_value.set_text(str(data.get("kernel") or "—"))
        self.model_value.set_text(str(data.get("model") or "—")[:60])
        temperatures = data.get("temperatures") or []
        if temperatures:
            hottest = max(temperatures, key=lambda t: t.get("value") or 0)
            self.temp_value.set_text(f"{hottest.get('value')}°C {hottest.get('label', '')}".strip())
        else:
            self.temp_value.set_text("no sensors")

        for card, rows in ((self.gpu_card, self._gpu_rows(data)),):
            self._fill(card, rows)
        net_rows = []
        for iface, counters in sorted(net.items()):
            rate = rates.get(iface)
            label = iface if rate is None else f"{iface}  ↓{rate[0] / 1024:.0f}K ↑{rate[1] / 1024:.0f}K/s"
            net_rows.append((label, f"{gib(counters[0])} / {gib(counters[1])}"))
        self._fill(self.net_card, net_rows or [("no interfaces", "")])

        # sample.py's disks{} are I/O counters (written, read, io ms); capacity lives in diskInfo{}.
        disk_rows = []
        info = data.get("diskInfo") or {}
        previous_disks = self._previous_disks or {}
        for name, counters in sorted((data.get("disks") or {}).items()):
            detail = info.get(name) or {}
            capacity = detail.get("capacity")
            if capacity is None and not (detail.get("model") or ""):
                continue  # cdroms and other zero-capacity nodes
            rate = ""
            before = previous_disks.get(name)
            if before and elapsed:
                written = max(0, counters[0] - before[0]) / elapsed
                read_bytes = max(0, counters[1] - before[1]) / elapsed
                rate = f" · r {read_bytes / 1048576:.1f} w {written / 1048576:.1f} MB/s"
            disk_rows.append((detail.get("model") or name, f"{gib(capacity) if capacity else '—'}{rate}"))
        self._previous_disks = dict(data.get("disks") or {})
        self._fill(self.disk_card, disk_rows or [("no fixed disks", "")])

        ticks_per_second = data.get("ticksPerSecond") or 100
        processes = data.get("processes") or []
        scored = []
        for process in processes:
            name = process.get("name") or "?"
            pid = process.get("pid")
            before = self._previous_ticks.get(f"pid{pid}")
            ticks = process.get("ticks") or 0
            cpu_share = 0.0
            if before is not None and ticks >= before:
                cpu_share = 100.0 * (ticks - before) / max(1, ticks_per_second * REFRESH_SECONDS)
            self._previous_ticks[f"pid{pid}"] = ticks
            scored.append((cpu_share, process.get("rss") or 0, f"{name} [{pid}]"))
        scored.sort(key=lambda item: (item[0], item[1]), reverse=True)
        self._fill(self.proc_card,
                   [(label, f"{share:.0f}% · {gib(rss)}") for share, rss, label in scored[:10]]
                   or [("no processes", "")])

        self._previous_time = now
        self.status.set_text(time.strftime("%H:%M:%S"))
        return GLib.SOURCE_REMOVE

    def _gpu_rows(self, data):
        rows = []
        for gpu in data.get("gpus") or []:
            name = gpu.get("name") or "GPU"
            driver = gpu.get("driver") or ""
            pieces = []
            if gpu.get("busy") is not None:
                pieces.append(f"{gpu['busy']:.0f}%")
            if gpu.get("temp") is not None:
                pieces.append(f"{gpu['temp']:.0f}°C")
            if gpu.get("clock") and gpu.get("maxClock"):
                pieces.append(f"{gpu['clock']}/{gpu['maxClock']} MHz")
            if gpu.get("memory") and gpu.get("total"):
                pieces.append(f"{gib(gpu['memory'])}/{gib(gpu['total'])}")
            rows.append((f"{name} ({driver})", " · ".join(pieces) or "idle"))
        return rows or [("no GPUs detected", "")]

    def _fill(self, card, rows):
        while card.body.get_first_child():
            card.body.remove(card.body.get_first_child())
        for label, value in rows:
            line = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=8)
            left = Gtk.Label(label=label, xalign=0)
            left.add_css_class("dim-label")
            left.set_ellipsize(Pango.EllipsizeMode.MIDDLE)
            left.set_max_width_chars(28)
            right = Gtk.Label(label=value, xalign=1)
            right.set_hexpand(True)
            line.append(left)
            line.append(right)
            card.body.append(line)


class Application(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="com.github.jc372.shrew")
        self.window = None

    def do_activate(self):
        if self.window is None:
            self.window = Dashboard(self)
        self.window.present()


def main():
    app = Application()
    sys.exit(app.run(sys.argv))


if __name__ == "__main__":
    main()
