"""Screen capture and pointer input through the Wayland desktop portals."""

import contextlib
import math
import os
import uuid

import gi
gi.require_version("Gst", "1.0")
gi.require_version("GstVideo", "1.0")
from gi.repository import Gio, GLib, Gst, GstVideo
from PIL import Image, ImageChops, ImageStat

BUS = "org.freedesktop.portal.Desktop"
PATH = "/org/freedesktop/portal/desktop"
SCREEN = "org.freedesktop.portal.ScreenCast"
REMOTE = "org.freedesktop.portal.RemoteDesktop"
REQUEST = "org.freedesktop.portal.Request"
SESSION = "org.freedesktop.portal.Session"
V = GLib.Variant


class Cancelled(Exception):
    pass


class Desktop:
    def __init__(self, cancelled):
        Gst.init(None)
        self.cancelled = cancelled
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION)
        self.session = None
        self.node = None
        self.size = None
        self.restore_token = None

    def call(self, interface, method, signature, args, path=PATH):
        return self.bus.call_sync(
            BUS, path, interface, method, V(signature, args), None,
            Gio.DBusCallFlags.NONE, 5000, None,
        )

    def request(self, interface, method, signature, args=(), **options):
        if self.cancelled.is_set():
            raise Cancelled()
        token = "codex_" + uuid.uuid4().hex
        sender = self.bus.get_unique_name()[1:].replace(".", "_")
        path = f"{PATH}/request/{sender}/{token}"
        ctx = GLib.MainContext.new()
        loop = GLib.MainLoop.new(ctx, False)
        result = []
        timer = GLib.timeout_source_new(100)
        deadline = GLib.get_monotonic_time() + 120 * GLib.USEC_PER_SEC

        def receive(_conn, _sender, actual_path, _iface, _signal, payload):
            if actual_path == path:
                result.extend(payload.unpack())
                loop.quit()

        def poll(*_):
            if self.cancelled.is_set() or GLib.get_monotonic_time() >= deadline:
                loop.quit()
                return GLib.SOURCE_REMOVE
            return GLib.SOURCE_CONTINUE

        ctx.push_thread_default()
        sub = None
        try:
            # Subscribe before calling, including when a saved portal response is immediate.
            sub = self.bus.signal_subscribe(
                BUS, REQUEST, "Response", None, None, Gio.DBusSignalFlags.NONE, receive,
            )
            returned, = self.call(
                interface, method, signature, (*args, dict(options, handle_token=V("s", token))),
            ).unpack()
            path = returned
            timer.set_callback(poll)
            timer.attach(ctx)
            loop.run()
            if self.cancelled.is_set() or not result:
                with contextlib.suppress(GLib.Error):
                    self.call(REQUEST, "Close", "()", (), path=path)
                if not result and not self.cancelled.is_set():
                    raise RuntimeError("KDE screen sharing timed out.")
                raise Cancelled()
            code, values = result
            if code == 1:
                raise Cancelled()
            if code:
                raise RuntimeError(f"KDE could not grant desktop access (portal {method}, code {code}).")
            return values
        finally:
            timer.destroy()
            if sub is not None:
                self.bus.signal_unsubscribe(sub)
            ctx.pop_thread_default()

    def start(self, pointer, restore_token=None):
        interface = REMOTE if pointer else SCREEN
        values = self.request(interface, "CreateSession", "(a{sv})",
                              session_handle_token=V("s", "codex_" + uuid.uuid4().hex))
        self.session = values["session_handle"]
        persistence = {"persist_mode": V("u", 1)}
        if restore_token:
            persistence["restore_token"] = V("s", restore_token)
        if pointer:
            self.request(REMOTE, "SelectDevices", "(oa{sv})", (self.session,),
                         types=V("u", 2), **persistence)
        self.request(SCREEN, "SelectSources", "(oa{sv})", (self.session,),
                     types=V("u", 1), multiple=V("b", False),
                     **({} if pointer else persistence))
        values = self.request(interface, "Start", "(osa{sv})", (self.session, ""))
        self.restore_token = values.get("restore_token")
        streams = values.get("streams", [])
        if len(streams) != 1:
            raise RuntimeError("Select one display in KDE’s sharing dialog.")
        if pointer and not values.get("devices", 0) & 2:
            raise RuntimeError("KDE did not grant pointer control.")
        self.node, properties = streams[0]
        self.size = properties.get("logical_size") or properties.get("size")
        self.serial = properties.get("pipewire-serial")
        if pointer and (not self.size or min(self.size) <= 0):
            raise RuntimeError("KDE did not report the display’s logical size.")

    def close(self):
        if self.session:
            with contextlib.suppress(GLib.Error):
                self.call(SESSION, "Close", "()", (), path=self.session)
            self.session = None

    def capture(self):
        reply, fds = self.bus.call_with_unix_fd_list_sync(
            BUS, PATH, SCREEN, "OpenPipeWireRemote", V("(oa{sv})", (self.session, {})),
            None, Gio.DBusCallFlags.NONE, 5000, None, None,
        )
        fd = fds.get(reply.unpack()[0])
        pipeline = None
        try:
            pipeline = Gst.parse_launch(
                "pipewiresrc name=source always-copy=true ! videoconvert ! "
                "video/x-raw,format=RGB ! appsink name=frame sync=false max-buffers=1 drop=true"
            )
            source = pipeline.get_by_name("source")
            source.set_property("fd", fd)
            if self.serial is None:
                source.set_property("path", str(self.node))
            else:
                source.set_property("target-object", str(self.serial))
            pipeline.set_state(Gst.State.PLAYING)
            sink = pipeline.get_by_name("frame")
            for _ in range(40):
                if self.cancelled.is_set():
                    raise Cancelled()
                sample = sink.emit("try-pull-sample", Gst.SECOND // 4)
                if sample:
                    break
                message = pipeline.get_bus().pop_filtered(Gst.MessageType.ERROR)
                if message:
                    error, _ = message.parse_error()
                    raise RuntimeError(f"Screen capture failed: {error.message}")
            else:
                raise RuntimeError("No frame arrived from KDE’s screen share.")
            info = GstVideo.VideoInfo.new_from_caps(sample.get_caps())
            buffer = sample.get_buffer()
            data = buffer.extract_dup(0, buffer.get_size())
            meta = GstVideo.buffer_get_video_meta(buffer)
            stride = meta.stride[0] if meta else info.stride[0]
            offset = meta.offset[0] if meta else info.offset[0]
            return Image.frombytes("RGB", (info.width, info.height), data[offset:],
                                   "raw", "RGB", stride, 1)
        finally:
            if pipeline is not None:
                pipeline.set_state(Gst.State.NULL)
            with contextlib.suppress(OSError):
                os.close(fd)

    def click(self, x, y):
        if self.cancelled.is_set():
            raise Cancelled()
        width, height = self.size
        self.call(REMOTE, "NotifyPointerMotionAbsolute", "(oa{sv}udd)",
                  (self.session, {}, self.node, x * width, y * height))
        self.call(REMOTE, "NotifyPointerButton", "(oa{sv}iu)", (self.session, {}, 272, 1))
        self.call(REMOTE, "NotifyPointerButton", "(oa{sv}iu)", (self.session, {}, 272, 0))


def click_target(data):
    if not isinstance(data, dict):
        raise RuntimeError("Codex returned an invalid click action.")
    label = data.get("label")
    x, y = data.get("x"), data.get("y")
    more = data.get("more")
    if not isinstance(label, str) or not label.strip() or type(more) is not bool:
        raise RuntimeError("Codex returned an invalid click target.")
    if x is None and y is None:
        return label, None, False
    if any(type(n) not in (int, float) or not math.isfinite(n) or not 0 <= n < 1
           for n in (x, y)):
        raise RuntimeError("Codex returned coordinates outside the shared display.")
    return label, (x, y), more


def same_target(before, after, point):
    if before.size != after.size:
        return False
    width, height = before.size
    x, y = int(point[0] * width), int(point[1] * height)
    area = (max(0, x - 28), max(0, y - 28), min(width, x + 29), min(height, y + 29))
    difference = ImageChops.difference(before.crop(area), after.crop(area))
    return max(ImageStat.Stat(difference).mean) < 6
