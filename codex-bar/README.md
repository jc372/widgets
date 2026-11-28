# Codex Bar

Codex Bar opens an **Ask Codex** field at the top of a KDE Wayland desktop. It runs the signed-in Codex CLI. Requests involving the screen use KDE's screen sharing or remote desktop portal, which asks for access. Screen requests send a screenshot to Codex.

Run from the repository root:

```sh
python3 codex-bar/codex_bar.py
```

Install Python 3 with PyGObject and Pillow, GTK 3, gtk-layer-shell, and the GStreamer 1.0 and GstVideo introspection libraries. Screen capture also needs the GStreamer PipeWire source and the KDE desktop portal. Use a signed-in `codex` on your PATH or the standard mise installation.
