// GNOME Shell indicators for the jc372 widgets.
// Every measurement comes from the Plasma widgets' own collectors (copied into bin/ by
// install.sh), so the two front-ends cannot drift apart. Nothing here touches the KDE code.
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

function gib(bytes) {
    if (!bytes)
        return '—';
    const gb = bytes / 1073741824;
    return gb >= 10 ? `${gb.toFixed(0)} GiB` : `${gb.toFixed(1)} GiB`;
}

function percent(value, digits = 0) {
    return value === null || value === undefined ? '—' : `${value.toFixed(digits)}%`;
}

function row(text) {
    return new PopupMenu.PopupMenuItem(text, {reactive: false});
}

const ShrewIndicator = GObject.registerClass(
class ShrewIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Shrew', false);

        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._icon = new St.Icon({
            gicon: Gio.icon_new_for_string(iconPath('shrew.svg')),
            style_class: 'system-status-icon',
        });
        this._label = new St.Label({text: '—', y_align: Clutter.ActorAlign.CENTER});
        box.add_child(this._icon);
        box.add_child(this._label);
        this.add_child(box);

        this._previous = null;
        this._cpuItem = row('CPU —');
        this._memoryItem = row('Memory —');
        this._loadItem = row('Load —');
        this._uptimeItem = row('Uptime —');
        this._gpuItem = row('GPU —');
        this.menu.addMenuItem(this._cpuItem);
        this.menu.addMenuItem(this._memoryItem);
        this.menu.addMenuItem(this._loadItem);
        this.menu.addMenuItem(this._uptimeItem);
        this.menu.addMenuItem(this._gpuItem);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        const open = new PopupMenu.PopupMenuItem('Open Shrew dashboard');
        open.connect('activate', () => {
            // The dashboard is the same Qt window the Plasma applet opens.
            if (!spawn(['plasmawindowed', 'com.github.jc372.monitor']))
                this._gpuItem.label.set_text('Install plasma-workspace for the dashboard');
        });
        this.menu.addMenuItem(open);

        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 3, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _refresh() {
        runJson(['python3', binPath('monitor', 'code', 'sample.py'), '--quick'], (data, error) => {
            if (!data) {
                this._label.set_text('—');
                this._cpuItem.label.set_text(`Collector error: ${error}`.slice(0, 120));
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

            const mem = data.mem || {};
            const used = mem.MemTotal ? mem.MemTotal - (mem.MemAvailable ?? mem.MemFree ?? 0) : null;
            const memory = mem.MemTotal ? 100 * used / mem.MemTotal : null;

            this._label.set_text(`${percent(usage)} · ${percent(memory)}`);
            this._cpuItem.label.set_text(`CPU ${percent(usage)}`);
            this._memoryItem.label.set_text(`Memory ${gib(used)} of ${gib(mem.MemTotal)} (${percent(memory, 1)})`);

            const load = data.load || [];
            this._loadItem.label.set_text(`Load ${load.join(' ') || '—'}`);
            const minutes = Math.floor((data.uptime || 0) / 60);
            this._uptimeItem.label.set_text(`Uptime ${Math.floor(minutes / 60)}h ${minutes % 60}m`);

            const gpus = (data.gpus || []).map(g => g.name).filter(Boolean);
            this._gpuItem.label.set_text(`GPU ${gpus.join(', ') || '—'}`.slice(0, 90));
        });
    }

    destroy() {
        if (this._timer) {
            GLib.source_remove(this._timer);
            this._timer = 0;
        }
        super.destroy();
    }
});

const TailscaleIndicator = GObject.registerClass(
class TailscaleIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Tailscale', false);
        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._icon = new St.Icon({icon_name: 'network-vpn-symbolic', style_class: 'system-status-icon'});
        this._label = new St.Label({text: 'TS', y_align: Clutter.ActorAlign.CENTER});
        box.add_child(this._icon);
        box.add_child(this._label);
        this.add_child(box);

        this._statusItem = row('Status —');
        this._selfItem = row('—');
        this._peersSub = new PopupMenu.PopupSubMenuMenuItem('Peers');
        this._exitSub = new PopupMenu.PopupSubMenuMenuItem('Exit node');
        this.menu.addMenuItem(this._statusItem);
        this.menu.addMenuItem(this._selfItem);
        this.menu.addMenuItem(this._peersSub);
        this.menu.addMenuItem(this._exitSub);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());

        this._up = new PopupMenu.PopupMenuItem('Connect');
        this._up.connect('activate', () => this._action('up'));
        this._down = new PopupMenu.PopupMenuItem('Disconnect');
        this._down.connect('activate', () => this._action('down'));
        const refresh = new PopupMenu.PopupMenuItem('Refresh');
        refresh.connect('activate', () => this._refresh());
        this.menu.addMenuItem(this._up);
        this.menu.addMenuItem(this._down);
        this.menu.addMenuItem(refresh);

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
        run(argv, () => this._refresh());
    }

    _refresh() {
        runJson(['bash', binPath('tailscale', 'code', 'state.sh')], (state, error) => {
            if (!state) {
                this._label.set_text('TS');
                this._statusItem.label.set_text(`Collector error: ${error}`.slice(0, 100));
                return;
            }
            if (state.installed === false) {
                this._label.set_text('TS');
                this._statusItem.label.set_text('tailscale is not installed');
                return;
            }
            const running = state.backend === 'Running';
            this._label.set_text(running ? 'TS' : 'TS!');
            this._statusItem.label.set_text(`Tailscale ${state.backend || 'unknown'}${state.version ? ` · ${state.version}` : ''}`);
            this._selfItem.label.set_text(state.self ? `${state.self.name} · ${state.self.ip}` : '—');
            this._up.setSensitive(!running);
            this._down.setSensitive(running);

            this._peersSub.menu.removeAll();
            const peers = (state.peers || []).slice(0, 12);
            if (!peers.length)
                this._peersSub.menu.addMenuItem(row('no peers'));
            for (const peer of peers) {
                const item = new PopupMenu.PopupMenuItem(`${peer.online ? '●' : '○'} ${peer.name} · ${peer.ip}`);
                item.connect('activate', () => {
                    GLib.spawn_command_line_async(`xdg-open http://${peer.ip}`);
                });
                this._peersSub.menu.addMenuItem(item);
            }

            this._exitSub.menu.removeAll();
            const direct = new PopupMenu.PopupMenuItem('Use no exit node');
            direct.connect('activate', () => this._action('exitnode', ''));
            this._exitSub.menu.addMenuItem(direct);
            for (const peer of (state.peers || []).filter(p => p.exitNodeOption)) {
                const item = new PopupMenu.PopupMenuItem(peer.name);
                item.connect('activate', () => this._action('exitnode', peer.ip));
                this._exitSub.menu.addMenuItem(item);
            }
        });
    }

    destroy() {
        if (this._timer) {
            GLib.source_remove(this._timer);
            this._timer = 0;
        }
        super.destroy();
    }
});

const PowerIndicator = GObject.registerClass(
class PowerIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Power', false);
        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._icon = new St.Icon({icon_name: 'battery-symbolic', style_class: 'system-status-icon'});
        this._label = new St.Label({text: '—', y_align: Clutter.ActorAlign.CENTER});
        box.add_child(this._icon);
        box.add_child(this._label);
        this.add_child(box);

        this._stateItem = row('Power —');
        this._systemItem = row('—');
        this.menu.addMenuItem(this._stateItem);
        this.menu.addMenuItem(this._systemItem);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._profileItems = new Map();
        for (const name of ['power-saver', 'balanced', 'performance']) {
            const item = new PopupMenu.PopupMenuItem(name);
            item.connect('activate', () => {
                run(['bash', binPath('power', 'code', 'profile.sh'), name], () => this._refresh());
            });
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
                this._label.set_text('—');
                this._stateItem.label.set_text(`Collector error: ${error}`.slice(0, 100));
                return;
            }
            const battery = state.battery || {};
            const active = (state.profiles || []).find(p => p.active);
            const hasBattery = typeof battery.percent === 'number';
            this._label.set_text(hasBattery
                ? `${Math.round(battery.percent)}%`
                : (active ? active.name.replace('power-saver', 'saver') : 'AC'));
            this._stateItem.label.set_text(hasBattery
                ? `Battery ${Math.round(battery.percent)}%${battery.timeToEmpty ? ` · ${battery.timeToEmpty} left` : ''}`
                : 'On AC');
            const system = state.system || {};
            this._systemItem.label.set_text(`CPU ${system.cpu || '—'} · Memory ${system.memory || '—'}`);
            for (const [name, item] of this._profileItems)
                item.setOrnament(active && active.name === name ? PopupMenu.Ornament.DOT : PopupMenu.Ornament.NONE);
        });
    }

    destroy() {
        if (this._timer) {
            GLib.source_remove(this._timer);
            this._timer = 0;
        }
        super.destroy();
    }
});

const AgentsIndicator = GObject.registerClass(
class AgentsIndicator extends PanelMenu.Button {
    _init() {
        super._init(0.0, 'Agents', false);
        const box = new St.BoxLayout({style_class: 'panel-status-menu-box'});
        this._icon = new St.Icon({icon_name: 'applications-system-symbolic', style_class: 'system-status-icon'});
        this._label = new St.Label({text: '—', y_align: Clutter.ActorAlign.CENTER});
        box.add_child(this._icon);
        box.add_child(this._label);
        this.add_child(box);

        this._summary = row('Agents —');
        this.menu.addMenuItem(this._summary);
        this.menu.addMenuItem(new PopupMenu.PopupSeparatorMenuItem());
        this._records = new PopupMenu.PopupSubMenuMenuItem('Accounts');
        this.menu.addMenuItem(this._records);

        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 60, () => {
            this._refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh();
    }

    _refresh() {
        runJson(['bash', binPath('agents', 'code', 'state.sh')], (state, error) => {
            if (!state) {
                this._label.set_text('—');
                this._summary.label.set_text(`Collector error: ${error}`.slice(0, 100));
                return;
            }
            const records = state.records || [];
            const ready = records.filter(r => r.ready);
            this._label.set_text(String(ready.length));
            this._summary.label.set_text(ready.length
                ? `${ready.length} agent${ready.length === 1 ? '' : 's'} signed in`
                : 'No agents signed in');

            this._records.menu.removeAll();
            if (!records.length) {
                this._records.menu.addMenuItem(row('none configured'));
                return;
            }
            for (const record of records) {
                const limits = (record.limits || [])
                    .map(l => `${l.label} ${Math.round(l.percent)}%`)
                    .join(' · ');
                const item = new PopupMenu.PopupMenuItem(`${record.name}${record.ready ? '' : ' (sign in)'}${limits ? ` — ${limits}` : ''}`);
                item.setSensitive(false);
                this._records.menu.addMenuItem(item);
            }
        });
    }

    destroy() {
        if (this._timer) {
            GLib.source_remove(this._timer);
            this._timer = 0;
        }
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
