// GNOME Shell indicators for the jc372 widgets.
//
// These are the same widgets as the Plasma applets, drawn to match them: the Shrew squirrel mark, Tailscale's
// 3x3 dot grid, the battery glyph with its percentage, the robot with its account count. Every measurement comes
// from the applets' own collectors, which install.sh copies into bin/, so the two front-ends cannot drift apart.
import St from 'gi://St';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import Clutter from 'gi://Clutter';
import GObject from 'gi://GObject';

import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';

import {binPath, iconPath, runJson, run, spawn} from './lib/exec.js';


// ---------------------------------------------------------------------------------------------
// The popup boxes. Plasma's applets draw their own compact popup; GNOME's default is a list, so the
// widgets below are embedded as a PopupMenuSection and painted with Cairo to get the same look:
// a big readout, a sparkline, and bars rather than rows of text.
const ACCENT = [0.20, 0.52, 0.89];
const WARN = [0.96, 0.65, 0.13];

function roundedRect(cr, x, y, width, height, radius) {
    const r = Math.min(radius, height / 2, width / 2);
    cr.newSubPath();
    cr.arc(x + width - r, y + r, r, -Math.PI / 2, 0);
    cr.arc(x + width - r, y + height - r, r, 0, Math.PI / 2);
    cr.arc(x + r, y + height - r, r, Math.PI / 2, Math.PI);
    cr.arc(x + r, y + r, r, Math.PI, 3 * Math.PI / 2);
    cr.closePath();
}

const Spark = GObject.registerClass(
class Spark extends St.DrawingArea {
    _init(width, height, samples = 60) {
        super._init({width, height});
        this._history = [];
        this._samples = samples;
        this.connect('repaint', () => this._draw());
    }

    push(value) {
        if (value === null || value === undefined || Number.isNaN(value))
            return;
        this._history.push(Math.max(0, Math.min(100, value)));
        if (this._history.length > this._samples)
            this._history.shift();
        this.queue_repaint();
    }

    _draw() {
        const cr = this.get_context();
        const width = this.width;
        const height = this.height;
        const history = this._history;
        cr.setSourceRGBA(1, 1, 1, 0.06);
        for (let line = 1; line < 4; line++) {
            const y = (height / 4) * line;
            cr.rectangle(0, y, width, 1);
        }
        cr.fill();
        if (history.length > 1) {
            const step = width / Math.max(1, this._samples - 1);
            const point = (index, value) => [index * step, height - (value / 100) * height];
            cr.moveTo(...point(0, history[0]));
            for (let index = 1; index < history.length; index++)
                cr.lineTo(...point(index, history[index]));
            cr.lineTo((history.length - 1) * step, height);
            cr.lineTo(0, height);
            cr.closePath();
            cr.setSourceRGBA(ACCENT[0], ACCENT[1], ACCENT[2], 0.28);
            cr.fill();

            cr.moveTo(...point(0, history[0]));
            for (let index = 1; index < history.length; index++)
                cr.lineTo(...point(index, history[index]));
            cr.setSourceRGBA(ACCENT[0], ACCENT[1], ACCENT[2], 0.95);
            cr.setLineWidth(1.6);
            cr.stroke();
        }
        cr.$dispose();
    }
});

const Bar = GObject.registerClass(
class Bar extends St.DrawingArea {
    _init(width, height = 6) {
        super._init({width, height});
        this._fraction = 0;
        this.connect('repaint', () => this._draw());
    }

    setFraction(value) {
        this._fraction = Math.max(0, Math.min(1, value || 0));
        this.queue_repaint();
    }

    _draw() {
        const cr = this.get_context();
        const width = this.width;
        const height = this.height;
        cr.setSourceRGBA(1, 1, 1, 0.13);
        roundedRect(cr, 0, 0, width, height, height / 2);
        cr.fill();
        if (this._fraction > 0) {
            const colour = this._fraction > 0.85 ? WARN : ACCENT;
            cr.setSourceRGBA(colour[0], colour[1], colour[2], 0.95);
            roundedRect(cr, 0, 0, Math.max(height, width * this._fraction), height, height / 2);
            cr.fill();
        }
        cr.$dispose();
    }
});

function labelled(text, styleClass = null) {
    const label = new St.Label({text, y_align: Clutter.ActorAlign.CENTER});
    if (styleClass)
        label.add_style_class_name(styleClass);
    return label;
}

function metricRow(title, value) {
    const row = new St.BoxLayout({style: 'spacing: 8px;'});
    row.add_child(labelled(title, 'dim-label'));
    row.add_child(new St.Widget({x_expand: true}));
    const number = labelled(value);
    row.add_child(number);
    row.value = number;
    return row;
}

function panelBox() {
    const container = new St.BoxLayout({
        orientation: Clutter.Orientation.VERTICAL,
        style_class: 'jc372-box',
        x_expand: true,
    });
    return container;
}

function section(widget) {
    // A PopupMenuSection hosts arbitrary actors inside the indicator's popup.
    const host = new PopupMenu.PopupMenuSection();
    host.box.add_child(widget);
    return host;
}

const PROVIDERS = ['claude', 'codex', 'copilot', 'cursor', 'deepseek', 'fireworks', 'grok', 'minimax',
    'muse', 'opencode', 'openrouter', 'synthetic', 'zai', 'agy'];

function gib(bytes) {
    if (bytes === null || bytes === undefined)
        return '—';
    return `${(bytes / 1073741824).toFixed(1)} GiB`;
}

function percent(value, digits = 0) {
    return value === null || value === undefined ? '—' : `${value.toFixed(digits)}%`;
}

function row(text, options = {}) {
    return new PopupMenu.PopupMenuItem(text, {reactive: false, ...options});
}

function menuItem(label, onActivate, icon = null) {
    const item = new PopupMenu.PopupMenuItem(label);
    if (icon)
        item.add_child(new St.Icon({icon_name: icon, style_class: 'popup-menu-icon'}));
    item.connect('activate', onActivate);
    return item;
}

// The panel glyphs are drawn, not themed, so they look like the Plasma compact representations.
function shrewIcon() {
    return new St.Icon({
        gicon: Gio.icon_new_for_string(iconPath('shrew.svg')),
        style_class: 'system-status-icon',
    });
}

function robotIcon() {
    return new St.Icon({
        gicon: Gio.icon_new_for_string(iconPath('robot.svg')),
        style_class: 'system-status-icon',
    });
}

// Tailscale's mark: a 3x3 dot grid, middle row and bottom centre lit, exactly the pattern the applet draws.
function tailscaleMark(area, state = {}) {
    const width = area.width || 16;
    const height = area.height || 16;
    const cell = (Math.min(width, height) * 0.72) / 3;
    const lit = [0, 0, 0, 1, 1, 1, 0, 1, 0];
    const cr = area.get_context();
    const colour = state.needsLogin ? [0.96, 0.72, 0.15]
        : state.running ? [1, 1, 1] : [0.6, 0.6, 0.6];
    const originX = (width - cell * 3) / 2;
    const originY = (height - cell * 3) / 2;
    for (let index = 0; index < 9; index++) {
        const column = index % 3;
        const line = Math.floor(index / 3);
        const alpha = lit[index] ? (state.running ? 1 : 0.45) : 0.28;
        cr.setSourceRGBA(colour[0], colour[1], colour[2], alpha);
        cr.arc(originX + column * cell + cell / 2, originY + line * cell + cell / 2, cell * 0.42, 0, 2 * Math.PI);
        cr.fill();
    }
    cr.$dispose();
}

function openTerminal(command) {
    // The sign-in flows want a real terminal: they print a URL and wait for a code.
    for (const [binary, args] of [
        ['ptyxis', ['--', 'bash', '-c', command]],
        ['kgx', ['--', 'bash', '-c', command]],
        ['gnome-terminal', ['--', 'bash', '-c', command]],
        ['x-terminal-emulator', ['-e', 'bash', '-c', command]],
        ['xterm', ['-e', 'bash', '-c', command]],
    ]) {
        if (spawn([binary, ...args]))
            return true;
    }
    spawn(['notify-send', 'Shrew', `Run this in a terminal:\n${command}`]);
    return false;
}

const ShrewIndicator = GObject.registerClass(
class ShrewIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Shrew', false);
        this.add_child(shrewIcon());

        // The compact popup: head, big CPU number with a sparkline, then bars. Like the applet's popup,
        // which is a QML box, not a list of menu rows.
        const panel = panelBox();
        panel.set_width(268);

        const head = new St.BoxLayout({style: 'spacing: 6px; padding-bottom: 4px;'});
        head.add_child(new St.Icon({
            gicon: Gio.icon_new_for_string(iconPath('shrew.svg')), icon_size: 20,
        }));
        const title = labelled('Shrew');
        title.style = 'font-weight: bold; font-size: 14px;';
        head.add_child(title);
        head.add_child(new St.Widget({x_expand: true}));
        const host = labelled(GLib.get_host_name().split('.')[0], 'dim-label');
        host.style = 'font-size: 11px;';
        head.add_child(host);
        panel.add_child(head);

        const cpuLine = new St.BoxLayout({style: 'spacing: 10px; padding: 4px 0px;'});
        this._cpuBig = labelled('—');
        this._cpuBig.style = 'font-size: 30px; font-weight: 300; min-width: 84px;';
        cpuLine.add_child(this._cpuBig);
        this._spark = new Spark(160, 44);
        this._spark.x_expand = true;
        cpuLine.add_child(this._spark);
        panel.add_child(cpuLine);

        this._memoryRow = metricRow('Memory', '—');
        panel.add_child(this._memoryRow);
        this._memoryBar = new Bar(240, 6);
        panel.add_child(this._memoryBar);

        this._loadRow = metricRow('Load', '—');
        this._uptimeRow = metricRow('Uptime', '—');
        this._gpuRow = metricRow('GPU', '—');
        this._tempRow = metricRow('Temperature', '—');
        for (const item of [this._loadRow, this._uptimeRow, this._tempRow, this._gpuRow])
            panel.add_child(item);

        this.menu.addMenuItem(section(panel));
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this.menu.addMenuItem(menuItem('Open Shrew', () => {
            // The GTK4 window that reads this collector; no Plasma needed.
            if (!spawn(['gtk-launch', 'com.github.jc372.shrew']) &&
                !spawn(['python3', binPath('monitor', 'dashboard.py')]))
                this._gpuRow.value.set_text('needs python3-gi (GTK4)');
        }, 'utilities-system-monitor-symbolic'));

        this.menu.connect('open-state-changed', (menu, open) => {
            if (open)
                this._refresh(false);
        });

        this._previous = null;
        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 2, () => {
            this._refresh(this.menu.isOpen);
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _refresh(quick = true) {
        const argv = ['python3', binPath('monitor', 'code', 'sample.py')];
        if (quick)
            argv.push('--quick');
        runJson(argv, (data, error) => {
            if (!data) {
                this._cpuBig.set_text('—');
                this._loadRow.value.set_text(`error: ${error}`.slice(0, 40));
                return;
            }
            const current = (data.cpu || {}).cpu;
            let usage = null;
            if (current && this._previous && current[0] > this._previous[0]) {
                const total = current[0] - this._previous[0];
                const idle = current[1] - this._previous[1];
                usage = Math.max(0, Math.min(100, 100 * (total - idle) / total));
            }
            if (current)
                this._previous = current;
            this._cpuBig.set_text(percent(usage));
            this._spark.push(usage);

            const mem = data.mem || {};
            const used = mem.MemTotal ? mem.MemTotal - (mem.MemAvailable ?? mem.MemFree ?? 0) : null;
            const memory = mem.MemTotal ? 100 * used / mem.MemTotal : 0;
            this._memoryRow.value.set_text(`${gib(used)} of ${gib(mem.MemTotal)}`);
            this._memoryBar.setFraction(memory / 100);

            this._loadRow.value.set_text((data.load || []).slice(0, 3).join(' ') || '—');
            const minutes = Math.floor((data.uptime || 0) / 60);
            this._uptimeRow.value.set_text(`${Math.floor(minutes / 60)}h ${minutes % 60}m`);

            const temperatures = data.temperatures || [];
            if (temperatures.length) {
                const hottest = temperatures.reduce((a, b) => (b.value ?? 0) > (a.value ?? 0) ? b : a);
                this._tempRow.value.set_text(`${Math.round(hottest.value)}°C`);
            } else {
                this._tempRow.value.set_text('no sensors');
            }

            const gpus = (data.gpus || []).filter(g => g.name);
            if (!gpus.length) {
                this._gpuRow.value.set_text('none');
            } else {
                const gpu = gpus[0];
                const pieces = [gpu.name];
                if (gpu.busy !== null && gpu.busy !== undefined)
                    pieces.push(`${Math.round(gpu.busy)}%`);
                if (gpu.temp !== null && gpu.temp !== undefined)
                    pieces.push(`${Math.round(gpu.temp)}°C`);
                this._gpuRow.value.set_text(pieces.join(' ').slice(0, 26));
            }
        });
    }

    destroy() {
        if (this._timer)
            GLib.source_remove(this._timer);
        this._timer = 0;
        super.destroy();
    }
});

const TailscaleIndicator = GObject.registerClass(
class TailscaleIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Tailscale', false);
        this._state = {running: false, needsLogin: false};
        this._mark = new St.DrawingArea({width: 16, height: 16});
        this._mark.connect('repaint', () => tailscaleMark(this._mark, this._state));
        this.add_child(this._mark);

        this._statusItem = row('Tailscale —');
        this._selfItem = row('—');
        this._peers = new PopupMenu.PopupSubMenuMenuItem('Peers');
        this._exitNodes = new PopupMenu.PopupSubMenuMenuItem('Exit node');
        this.menu.addMenuItem(this._statusItem);
        this.menu.addMenuItem(this._selfItem);
        this.menu.addMenuItem(this._peers);
        this.menu.addMenuItem(this._exitNodes);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._connect = menuItem('Connect', () => this._action('up'));
        this._disconnect = menuItem('Disconnect', () => this._action('down'));
        this.menu.addMenuItem(this._connect);
        this.menu.addMenuItem(this._disconnect);
        this.menu.addMenuItem(menuItem('Refresh', () => this._refresh()));

        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 20, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _action(name, argument = '') {
        const argv = ['bash', binPath('tailscale', 'code', 'action.sh'), name];
        if (argument)
            argv.push(argument);
        run(argv, () => GLib.timeout_add(GLib.PRIORITY_DEFAULT, 1500, () => {
            this._refresh();
            return GLib.SOURCE_REMOVE;
        }));
    }

    _refresh() {
        runJson(['bash', binPath('tailscale', 'code', 'state.sh')], (state, error) => {
            if (!state) {
                this._statusItem.label.set_text(`Collector error: ${error}`.slice(0, 110));
                return;
            }
            const running = state.backend === 'Running';
            this._state = {running, needsLogin: state.backend === 'NeedsLogin'};
            this._mark.queue_repaint();

            this._statusItem.label.set_text(
                `Tailscale ${state.backend || 'unknown'}${state.version ? ` · ${state.version}` : ''}`);
            this._selfItem.label.set_text(state.self ? `${state.self.name} · ${state.self.ip}` : 'not signed in');
            this._connect.setSensitive(!running);
            this._disconnect.setSensitive(running);

            this._peers.menu.removeAll();
            const peers = state.peers || [];
            if (!peers.length)
                this._peers.menu.addMenuItem(row('no peers'));
            for (const peer of peers.slice(0, 12)) {
                this._peers.menu.addMenuItem(menuItem(
                    `${peer.online ? '●' : '○'} ${peer.name} · ${peer.ip}`,
                    () => GLib.spawn_command_line_async(`xdg-open http://${peer.ip}`)));
            }

            this._exitNodes.menu.removeAll();
            this._exitNodes.menu.addMenuItem(menuItem('Use no exit node', () => this._action('exitnode', '')));
            for (const peer of peers.filter(p => p.exitNodeOption))
                this._exitNodes.menu.addMenuItem(menuItem(peer.name, () => this._action('exitnode', peer.ip)));
        });
    }

    destroy() {
        if (this._timer)
            GLib.source_remove(this._timer);
        this._timer = 0;
        super.destroy();
    }
});

const PowerIndicator = GObject.registerClass(
class PowerIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Power', false);
        const tray = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._icon = new St.Icon({icon_name: 'battery-good-symbolic', style_class: 'system-status-icon'});
        this._label = new St.Label({y_align: Clutter.ActorAlign.CENTER});
        tray.add_child(this._icon);
        tray.add_child(this._label);
        this.add_child(tray);

        const panel = panelBox();
        panel.set_width(240);
        const head = new St.BoxLayout({style: 'spacing: 6px; padding-bottom: 4px;'});
        this._big = labelled('—');
        this._big.style = 'font-size: 26px; font-weight: 300;';
        head.add_child(this._big);
        head.add_child(new St.Widget({x_expand: true}));
        this._profileLabel = labelled('', 'dim-label');
        head.add_child(this._profileLabel);
        panel.add_child(head);
        this._batteryBar = new Bar(216, 8);
        panel.add_child(this._batteryBar);
        this._systemItem = metricRow('System', '—');
        this._systemItem.style = 'padding-top: 6px;';
        panel.add_child(this._systemItem);
        this.menu.addMenuItem(section(panel));
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._profileItems = new Map();
        for (const name of ['power-saver', 'balanced', 'performance']) {
            const item = menuItem(name, () => run(['bash', binPath('power', 'code', 'profile.sh'), name],
                () => GLib.timeout_add(GLib.PRIORITY_DEFAULT, 800, () => {
                    this._refresh();
                    return GLib.SOURCE_REMOVE;
                })));
            this._profileItems.set(name, item);
            this.menu.addMenuItem(item);
        }

        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 10, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _refresh() {
        runJson(['bash', binPath('power', 'code', 'state.sh')], (state, error) => {
            if (!state) {
                this._label.set_text('');
                this._stateItem.label.set_text(`Collector error: ${error}`.slice(0, 110));
                return;
            }
            const battery = state.battery || {};
            const active = (state.profiles || []).find(p => p.active);
            const hasBattery = typeof battery.percent === 'number';
            // Same as the applet: the glyph and the percentage, or just the profile name on AC.
            this._label.set_text(hasBattery ? `${Math.round(battery.percent)}%`
                : (active ? active.name.replace('power-saver', 'saver') : ''));
            this._icon.icon_name = !hasBattery ? 'ac-adapter-symbolic'
                : battery.percent > 80 ? 'battery-full-symbolic'
                    : battery.percent > 55 ? 'battery-good-symbolic'
                        : battery.percent > 25 ? 'battery-low-symbolic' : 'battery-caution-symbolic';
            this._big.set_text(hasBattery ? `${Math.round(battery.percent)}%` : 'AC');
            this._profileLabel.set_text(active ? active.name : '');
            this._batteryBar.setFraction(hasBattery ? battery.percent / 100 : 1);
            const system = state.system || {};
            this._systemItem.value.set_text(`CPU ${system.cpu || '—'} · mem ${system.memory || '—'}`);
            for (const [name, item] of this._profileItems)
                item.setOrnament(active && active.name === name ? PopupMenu.Ornament.DOT : PopupMenu.Ornament.NONE);
        });
    }

    destroy() {
        if (this._timer)
            GLib.source_remove(this._timer);
        this._timer = 0;
        super.destroy();
    }
});

const AgentsIndicator = GObject.registerClass(
class AgentsIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Agents', false);
        const tray = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._label = new St.Label({y_align: Clutter.ActorAlign.CENTER});
        tray.add_child(robotIcon());
        tray.add_child(this._label);
        this.add_child(tray);

        // The box: one line per signed-in agent, with a bar for the closest limit, as the applet shows.
        this._panel = panelBox();
        this._panel.set_width(264);
        const head = new St.BoxLayout({style: 'spacing: 6px; padding-bottom: 2px;'});
        head.add_child(robotIcon());
        const title = labelled('Agents');
        title.style = 'font-weight: bold; font-size: 13px;';
        head.add_child(title);
        head.add_child(new St.Widget({x_expand: true}));
        this._summary = labelled('—', 'dim-label');
        this._summary.style = 'font-size: 11px;';
        head.add_child(this._summary);
        this._panel.add_child(head);
        this._rows = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, style: 'spacing: 5px; padding-top: 4px;'});
        this._panel.add_child(this._rows);
        this.menu.addMenuItem(section(this._panel));
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._accounts = new PopupMenu.PopupSubMenuMenuItem('Accounts');
        this._addProvider = new PopupMenu.PopupSubMenuMenuItem('Add account');
        this.menu.addMenuItem(this._accounts);
        this.menu.addMenuItem(this._addProvider);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this.menu.addMenuItem(menuItem('Refresh', () => this._refresh()));

        for (const provider of PROVIDERS) {
            this._addProvider.menu.addMenuItem(menuItem(provider, () => {
                // The applet's own sign-in command, in a terminal: it prints a URL and waits for a code.
                const command = `'${binPath('agents', 'vendor', 'omarchy', 'bin', 'omarchy-agent-account-add')}' ${provider}; ` +
                    'printf "\\nDone. Press Enter to close.\\n"; read -r';
                openTerminal(command);
            }));
        }

        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 60, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _refresh() {
        runJson(['bash', binPath('agents', 'code', 'state.sh')], (state, error) => {
            if (!state) {
                this._label.set_text('');
                this._summary.label.set_text(`Collector error: ${error}`.slice(0, 110));
                return;
            }
            const records = state.records || [];
            const ready = records.filter(r => r.ready);
            this._label.set_text(ready.length ? String(ready.length) : '');

            const checks = state.checks || {};
            const firsts = Object.entries(checks).map(([name, kind]) => `${name} (${kind})`);
            this._summary.set_text(ready.length ? `${ready.length} signed in` : 'none signed in');
            this._addProvider.label.text = firsts.length
                ? `Add account (${Object.keys(checks).length} providers)` : 'Add account';

            while (this._rows.get_first_child())
                this._rows.get_first_child().destroy();
            if (!records.length) {
                const empty = labelled('No agents signed in yet', 'dim-label');
                empty.style = 'font-size: 11px;';
                this._rows.add_child(empty);
            }
            for (const record of records.slice(0, 6)) {
                const limits = record.limits || [];
                const worst = limits.reduce((a, b) => (b.percent ?? 0) > (a.percent ?? 0) ? b : a,
                    {percent: 0, label: ''});
                const line = new St.BoxLayout({style: 'spacing: 6px;'});
                const name = labelled(record.name || '?');
                line.add_child(name);
                line.add_child(new St.Widget({x_expand: true}));
                const value = labelled(limits.length ? `${Math.round(worst.percent ?? 0)}%` : '—', 'dim-label');
                line.add_child(value);
                this._rows.add_child(line);
                const bar = new Bar(244, 5);
                bar.setFraction((worst.percent ?? 0) / 100);
                this._rows.add_child(bar);
            }

            this._accounts.menu.removeAll();
            if (!records.length)
                this._accounts.menu.addMenuItem(row('none yet — use Add account'));
            for (const record of records) {
                const limits = (record.limits || []).map(l => `${l.label} ${Math.round(l.percent)}%`).join(' · ');
                const item = row(`${record.name}${record.ready ? '' : ' (sign in)'}${limits ? ` — ${limits}` : ''}`);
                this._accounts.menu.addMenuItem(item);
                if (!record.ready && record.id) {
                    this._accounts.menu.addMenuItem(menuItem(`   Sign in again: ${record.id}`, () => {
                        const command = `'${binPath('agents', 'vendor', 'omarchy', 'bin', 'omarchy-agent-account-add')}'` +
                            ` --reauth '${record.accountName || record.name}'; printf "\\nPress Enter to close.\\n"; read -r`;
                        openTerminal(command);
                    }));
                }
            }
        });
    }

    destroy() {
        if (this._timer)
            GLib.source_remove(this._timer);
        this._timer = 0;
        super.destroy();
    }
});

export default class Jc372WidgetsExtension extends Extension {
    enable() {
        this._indicators = [
            ['jc372-shrew', new ShrewIndicator()],
            ['jc372-tailscale', new TailscaleIndicator()],
            ['jc372-power', new PowerIndicator()],
            ['jc372-agents', new AgentsIndicator()],
        ];
        for (const [role, indicator] of this._indicators)
            Main.panel.addToStatusArea(role, indicator);
    }

    disable() {
        for (const [, indicator] of this._indicators || [])
            indicator.destroy();
        this._indicators = [];
    }
}
