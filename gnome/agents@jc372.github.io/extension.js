import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import GObject from 'gi://GObject';
import St from 'gi://St';

import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

const HARNESSES = {
    agy: 'agy', claude: 'claude', codex: 'codex', copilot: 'copilot',
    cursor: 'cursor-agent', devin: 'devin', grok: 'grok', hermes: 'hermes',
    kimi: 'kimi', muse: 'muse', opencode: 'opencode', qwen: 'qwen',
};
const ADD_SECTIONS = [
    ['Use a subscription', [
        ['claude', 'Claude'], ['codex', 'Codex'], ['grok', 'Grok'], ['agy', 'Gemini'],
        ['muse', 'Muse'], ['cursor', 'Cursor'], ['copilot', 'Copilot'], ['opencode', 'OpenCode Go'],
        ['minimax', 'MiniMax'], ['synthetic', 'Synthetic'], ['zai', 'Z.ai'],
    ]],
    ['Use pay as you go', [
        ['fireworks', 'Fireworks'], ['opencode', 'OpenCode'], ['openrouter', 'OpenRouter'],
        ['deepseek', 'DeepSeek'],
    ]],
];
const PROVIDERS = new Set(['fireworks', 'openrouter', 'deepseek', 'minimax', 'synthetic', 'zai']);

function label(text, style_class = '') {
    return new St.Label({text, style_class, y_align: Clutter.ActorAlign.CENTER});
}

function button(icon_name, accessible_name, action) {
    const widget = new St.Button({
        child: new St.Icon({icon_name, icon_size: 16}),
        style_class: 'button agents-button',
        accessible_name,
        can_focus: true,
    });
    widget.connect('clicked', action);
    return widget;
}

function tokens(n) {
    for (const [divisor, suffix] of [[1e9, 'B'], [1e6, 'M'], [1e3, 'k']]) {
        if (n >= divisor)
            return (n / divisor).toFixed(1) + suffix;
    }
    return String(n);
}

function resetText(iso) {
    if (!iso || !Number.isFinite(Date.parse(iso)))
        return '–';
    const minutes = Math.max(0, Math.floor((Date.parse(iso) - Date.now()) / 60000));
    if (minutes >= 1440)
        return `${Math.floor(minutes / 1440)}d ${Math.floor(minutes / 60) % 24}h`;
    if (minutes >= 60)
        return `${Math.floor(minutes / 60)}h ${minutes % 60}m`;
    return `${minutes}m`;
}

const Meter = GObject.registerClass(class Meter extends St.Widget {
    _init(value) {
        super._init({style_class: 'agents-meter', x_expand: true, y_align: Clutter.ActorAlign.CENTER});
        this._value = Math.max(0, Math.min(1, value));
        const severity = value >= 0.9 ? ' high' : value >= 0.7 ? ' medium' : '';
        this._fill = new St.Widget({style_class: 'agents-meter-fill' + severity});
        this.add_child(this._fill);
    }

    vfunc_allocate(box) {
        this.set_allocation(box);
        const width = box.x2 - box.x1;
        const height = box.y2 - box.y1;
        this._fill.allocate(new Clutter.ActorBox({x1: 0, y1: 0, x2: width * this._value, y2: height}));
    }
});

export default class Agents extends Extension {
    enable() {
        this._cancel = new Gio.Cancellable();
        this._backend = this.dir.get_child('backend');
        this._state = {records: [], apps: {}};
        this._countdowns = [];
        this._indicator = new PanelMenu.Button(0.5, 'Agents');
        this._indicator.add_style_class_name('jc372-widget-indicator');
        this._indicator.add_child(new St.Icon({
            gicon: new Gio.FileIcon({file: this._backend.resolve_relative_path('images/robot-symbolic.svg')}),
            style_class: 'system-status-icon',
        }));
        const content = new PopupMenu.PopupBaseMenuItem({reactive: false, can_focus: false});
        this._indicator.menu.addMenuItem(content);
        const layout = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, style_class: 'agents-popup', x_expand: true});
        content.add_child(layout);

        const header = new St.BoxLayout({style_class: 'agents-header'});
        layout.add_child(header);
        const heading = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, x_expand: true});
        header.add_child(heading);
        this._title = label('Agents', 'agents-name');
        heading.add_child(this._title);
        this._summary = label('', 'agents-secondary');
        heading.add_child(this._summary);
        this._back = button('go-previous-symbolic', 'Back', () => this._showAdd(false));
        header.insert_child_at_index(this._back, 0);
        this._launch = button('utilities-terminal-symbolic', 'Start the default agent',
            () => this._action('omarchy-agent --pick', true));
        header.add_child(this._launch);
        this._add = button('list-add-symbolic', 'Add an agent', () => this._showAdd(true));
        header.add_child(this._add);
        this._refreshButton = button('view-refresh-symbolic', 'Refresh now', () => this._refresh(true));
        header.add_child(this._refreshButton);

        const scroll = new St.ScrollView({style_class: 'agents-scroll', overlay_scrollbars: true});
        scroll.set_policy(St.PolicyType.NEVER, St.PolicyType.AUTOMATIC);
        this._list = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, style_class: 'agents-list'});
        scroll.set_child(this._list);
        layout.add_child(scroll);
        Main.panel.addToStatusArea(this.uuid, this._indicator);
        this._showAdd(false);
        this._indicator.menu.connect('open-state-changed', (_menu, open) => {
            if (open)
                this._refresh();
        });
        this._timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 30, () => {
            for (const [widget, iso] of this._countdowns)
                widget.text = resetText(iso);
            if (Date.now() >= this._nextUpdate)
                this._refresh(true, false);
            return GLib.SOURCE_CONTINUE;
        });
        this._refresh(true, false);
    }

    disable() {
        GLib.Source.remove(this._timer);
        this._cancel.cancel();
        this._cancel = null;
        this._busy = false;
        this._indicator.destroy();
        this._indicator = null;
        this._countdowns = [];
    }

    async _run(script, args, cancellable) {
        const path = this._backend.resolve_relative_path(`code/${script}`).get_path();
        const proc = Gio.Subprocess.new(['timeout', '90s', 'bash', path, ...args],
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
        const output = await new Promise((resolve, reject) => {
            proc.communicate_utf8_async(null, cancellable, (self, result) => {
                try {
                    resolve(self.communicate_utf8_finish(result)[1]);
                } catch (error) {
                    reject(error);
                }
            });
        });
        if (!proc.get_successful())
            throw new Error(`${script} exited unsuccessfully`);
        return output;
    }

    async _refresh(update = false, force = update) {
        if (this._busy)
            return;
        this._busy = true;
        const cancellable = this._cancel;
        this._refreshButton.reactive = false;
        try {
            if (update) {
                this._nextUpdate = Date.now() + 900000;
                try {
                    await this._run('run.sh', [`omarchy-agent-usage-update${force ? ' --force' : ''}`], cancellable);
                } catch (error) {
                    if (cancellable.is_cancelled())
                        return;
                    console.warn(`Agents: ${error.message}`);
                }
            }
            const state = JSON.parse(await this._run('state.sh', [], cancellable));
            if (!cancellable.is_cancelled()) {
                this._state = state;
                this._render();
                if (update)
                    this._nextUpdate = Date.now() + (this._nearLimit ? 180000 : 900000);
            }
        } catch (error) {
            if (!cancellable.is_cancelled()) {
                this._summary.text = 'Could not load agent usage';
                console.warn(`Agents: ${error.message}`);
            }
        } finally {
            if (!cancellable.is_cancelled()) {
                this._busy = false;
                this._refreshButton.reactive = true;
            }
        }
    }

    async _action(command, close = false) {
        const cancellable = this._cancel;
        if (close)
            this._indicator.menu.close();
        try {
            await this._run('run.sh', [command], cancellable);
            if (!cancellable.is_cancelled())
                this._refresh();
        } catch (error) {
            if (!cancellable.is_cancelled()) {
                this._summary.text = 'Agent command failed';
                console.warn(`Agents: ${error.message}`);
            }
        }
    }

    _showAdd(adding) {
        this._adding = adding;
        this._title.text = adding ? 'Add an agent' : 'Agents';
        this._back.visible = adding;
        for (const widget of [this._summary, this._launch, this._add, this._refreshButton])
            widget.visible = !adding;
        this._render();
    }

    _renderAdd() {
        for (const [title, providers] of ADD_SECTIONS) {
            this._list.add_child(label(title, 'agents-name'));
            for (let index = 0; index < providers.length; index += 3) {
                const row = new St.BoxLayout({style_class: 'agents-limit'});
                this._list.add_child(row);
                for (const [id, name] of providers.slice(index, index + 3)) {
                    const tile = new St.Button({label: name, style_class: 'button agents-tile', can_focus: true});
                    tile.connect('clicked', () => {
                        const command = `omarchy-agent-account-add ${GLib.shell_quote(id)}`;
                        this._action(`omarchy-launch-floating-terminal-with-presentation ${GLib.shell_quote(command)}`, true);
                        this._showAdd(false);
                    });
                    row.add_child(tile);
                }
            }
        }
    }

    _render() {
        const {records, assets, apps} = this._state;
        const sum = key => records.reduce((total, record) => total + Number(record[key] || 0), 0);
        this._summary.text = `Today: ${tokens(sum('todayTotalTokens'))} tokens · ${sum('todayPrompts')} prompts`;
        this._list.destroy_all_children();
        this._countdowns = [];
        this._nearLimit = false;
        this._indicator.remove_style_class_name('agents-attention');

        if (this._adding) {
            this._renderAdd();
            return;
        }
        if (!records.length) {
            this._list.add_child(label('No signed-in agents', 'agents-secondary'));
            return;
        }

        for (const record of records) {
            const accounts = record.accounts?.length > 1 ? record.accounts : [null];
            for (const account of accounts)
                this._addRow(record, account, assets, apps);
        }
        if (this._nearLimit)
            this._indicator.add_style_class_name('agents-attention');
    }

    _addRow(record, account, assets, apps) {
        const row = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, style_class: 'agents-row'});
        this._list.add_child(row);
        const top = new St.BoxLayout({style_class: 'agents-row-header'});
        row.add_child(top);
        const logo = assets ? Gio.File.new_for_path(GLib.build_filenamev([assets, `${record.id}.svg`])) : null;
        top.add_child(new St.Icon(logo?.query_exists(null)
            ? {gicon: new Gio.FileIcon({file: logo}), icon_size: 22}
            : {icon_name: 'application-x-executable-symbolic', icon_size: 22}));
        top.add_child(label(account ? `${record.name} ${account.label || account.id}` : record.name, 'agents-name'));
        const tier = label((account ? account.plan : record.tierLabel) || '', 'agents-secondary');
        tier.x_expand = true;
        top.add_child(tier);

        const status = account || record;
        if (record.limitsStale || account?.stale || status.authHelpText)
            top.add_child(new St.Icon({icon_name: 'dialog-warning-symbolic', icon_size: 16}));

        const provider = PROVIDERS.has(record.id);
        const harness = provider ? 'opencode' : HARNESSES[record.id];
        const use = account && !account.active
            ? `omarchy-agent-account-use ${GLib.shell_quote(record.id)} ${GLib.shell_quote(account.id)} && `
            : '';
        if (harness) {
            const isDefault = harness === this._state.default && (!account || account.active);
            top.add_child(button(isDefault ? 'starred-symbolic' : 'non-starred-symbolic',
                isDefault ? 'Default agent' : 'Make default',
                () => this._action(`${use}omarchy-default-agent --select ${GLib.shell_quote(harness)}`)));
        }
        if (apps[record.id]) {
            top.add_child(button('video-display-symbolic', 'Open the desktop app',
                () => Gio.DesktopAppInfo.new(`${apps[record.id]}.desktop`)?.launch([], null)));
        }
        if (harness) {
            const args = provider ? `--provider ${GLib.shell_quote(record.id)}` : `--agent ${GLib.shell_quote(harness)}`;
            top.add_child(button('utilities-terminal-symbolic', 'Open in terminal',
                () => this._action(`${use}omarchy-agent ${args}`, true)));
        }

        const details = new St.BoxLayout({orientation: Clutter.Orientation.VERTICAL, style_class: 'agents-details'});
        row.add_child(details);
        for (const limit of status.limits || []) {
            const value = Number(limit.percent);
            if (!Number.isFinite(value))
                continue;
            if ((!account || account.active) && value >= 0.9)
                this._nearLimit = true;
            const meter = new St.BoxLayout({style_class: 'agents-limit'});
            meter.add_child(label(limit.label || '', 'agents-limit-name'));
            meter.add_child(new Meter(value));
            meter.add_child(label(`${Math.round(value * 100)}%`, 'agents-percent'));
            const countdown = label(resetText(limit.resetsAt), 'agents-reset agents-secondary');
            meter.add_child(countdown);
            this._countdowns.push([countdown, limit.resetsAt]);
            details.add_child(meter);
        }
        if (status.authHelpText || status.usageStatusText) {
            const message = label(status.authHelpText || status.usageStatusText, 'agents-secondary');
            message.clutter_text.line_wrap = true;
            details.add_child(message);
        }
        if (!account || account.active) {
            details.add_child(label(Number(record.todayTotalTokens) > 0
                ? `Today: ${tokens(Number(record.todayTotalTokens))} tokens · ${record.todayPrompts || 0} prompts · ${record.todaySessions || 0} sessions`
                : 'Nothing today', 'agents-secondary'));
        }
    }
}
