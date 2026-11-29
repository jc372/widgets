import Clutter from 'gi://Clutter';
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';
import St from 'gi://St';
import {Extension} from 'resource:///org/gnome/shell/extensions/extension.js';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import * as PanelMenu from 'resource:///org/gnome/shell/ui/panelMenu.js';
import * as PopupMenu from 'resource:///org/gnome/shell/ui/popupMenu.js';

export const column = () => new St.BoxLayout({
    orientation: Clutter.Orientation.VERTICAL, style_class: 'widget-column',
});
export const row = () => new St.BoxLayout({style_class: 'widget-row'});
export function label(text, style_class = '') {
    return new St.Label({text: String(text), style_class, y_align: Clutter.ActorAlign.CENTER});
}
export function button(text, action, icon_name) {
    const props = {accessible_name: text, can_focus: true, style_class: 'button widget-button'};
    if (icon_name)
        props.child = new St.Icon({icon_name, icon_size: 16});
    else
        props.label = text;
    const widget = new St.Button(props);
    widget.connect('clicked', action);
    return widget;
}
export function fill(widget) {
    widget.x_expand = true;
    return widget;
}
export function openUri(uri) {
    Gio.AppInfo.launch_default_for_uri(uri, null);
}
export function launch(...args) {
    try {
        Gio.Subprocess.new(args, Gio.SubprocessFlags.NONE);
    } catch (error) {
        Main.notifyError('Unable to start application', error.message);
    }
}

export function graph(points, span, upper, suffix = '', series = [[1, [0.21, 0.56, 0.93]]]) {
    const area = new St.DrawingArea({style_class: 'widget-graph', x_expand: true});
    area.set_accessible_name('History graph');
    area.connect('repaint', widget => {
        const [width, height] = widget.get_surface_size();
        const ctx = widget.get_context();
        const end = Date.now() / 1000;
        const pad = 34;
        const x = time => pad + (width - pad) * Math.max(0, Math.min(1, (time - end + span) / span));
        const y = value => height - 3 - (height - 6) * Math.min(1, value / upper);
        const color = widget.get_theme_node().get_foreground_color();
        for (const value of [0, upper / 2, upper]) {
            ctx.setSourceRGBA(color.red / 255, color.green / 255, color.blue / 255, 0.22);
            ctx.setLineWidth(1);
            ctx.moveTo(pad, y(value));
            ctx.lineTo(width, y(value));
            ctx.stroke();
            ctx.setSourceRGBA(color.red / 255, color.green / 255, color.blue / 255, 0.75);
            ctx.setFontSize(10);
            ctx.moveTo(0, Math.max(10, y(value)));
            ctx.showText(`${Math.round(value)}${suffix}`);
        }
        const visible = points.filter(point => point[0] >= end - span);
        for (const [index, rgb] of series) {
            if (visible.length < 2)
                continue;
            ctx.moveTo(x(visible[0][0]), y(0));
            for (const point of visible)
                ctx.lineTo(x(point[0]), y(point[index]));
            ctx.lineTo(x(visible.at(-1)[0]), y(0));
            ctx.closePath();
            ctx.setSourceRGBA(...rgb, 0.15);
            ctx.fill();
            ctx.setSourceRGB(...rgb);
            ctx.setLineWidth(1.5);
            visible.forEach((point, i) => {
                if (i === 0)
                    ctx.moveTo(x(point[0]), y(point[index]));
                else
                    ctx.lineTo(x(point[0]), y(point[index]));
            });
            ctx.stroke();
        }
        ctx.$dispose();
    });
    return area;
}

export default class Widget extends Extension {
    enable() {
        this.cancel = new Gio.Cancellable();
        this.indicator = new PanelMenu.Button(0.5, this.metadata.name);
        this.indicator.add_style_class_name('jc372-widget-indicator');
        this.indicator.visible = false;
        this.icon = new St.Icon({icon_name: this.iconName, style_class: 'system-status-icon'});
        this.indicator.add_child(this.icon);
        this.body = column();
        this.body.add_style_class_name('widget-popup');
        const scroll = new St.ScrollView({style_class: 'widget-scroll', overlay_scrollbars: true});
        scroll.set_policy(St.PolicyType.NEVER, St.PolicyType.AUTOMATIC);
        scroll.set_child(this.body);
        this.indicator.menu.box.add_child(scroll);
        Main.panel.addToStatusArea(this.uuid, this.indicator);
        this.state = {};
        this.indicator.menu.connect('open-state-changed', (_menu, open) => {
            if (open) {
                this.draw();
                this.refresh();
            }
        });
        this.timer = GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, this.interval, () => {
            this.refresh();
            return GLib.SOURCE_CONTINUE;
        });
        this.refresh();
    }

    disable() {
        this.cancel.cancel();
        GLib.Source.remove(this.timer);
        this.indicator.destroy();
        this.busy = false;
    }

    async backend(script, args = [], timeout = '25s') {
        const file = this.dir.resolve_relative_path(`backend/code/${script}`).get_path();
        const argv = script.endsWith('.py') ? ['python3', file, ...args] : ['bash', file, ...args];
        const process = Gio.Subprocess.new(['timeout', '-k', '2s', timeout, ...argv],
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_SILENCE);
        return new Promise((resolve, reject) => {
            process.communicate_utf8_async(null, this.cancel, (proc, result) => {
                try {
                    const [, out] = proc.communicate_utf8_finish(result);
                    if (!proc.get_successful())
                        throw new Error(`${script} failed`);
                    resolve(JSON.parse(out));
                } catch (error) {
                    reject(error);
                }
            });
        });
    }

    async refresh() {
        if (this.busy)
            return;
        const cancel = this.cancel;
        this.busy = true;
        try {
            const data = await this.read();
            if (cancel.is_cancelled())
                return;
            this.receive?.(data);
            this.state = data;
            this.indicator.visible = this.isVisible(data);
            if (this.indicator.menu.isOpen)
                this.draw();
        } catch (error) {
            if (!cancel.is_cancelled())
                console.warn(`${this.metadata.name}: ${error.message}`);
        } finally {
            if (!cancel.is_cancelled())
                this.busy = false;
        }
    }

    draw() {
        this.body.destroy_all_children();
        this.render(this.state);
    }

    header(subtitle, ...actions) {
        const header = row();
        const titles = fill(column());
        titles.add_child(label(this.metadata.name, 'widget-title'));
        if (subtitle)
            titles.add_child(label(subtitle, 'widget-secondary'));
        header.add_child(titles);
        actions.forEach(action => header.add_child(action));
        this.body.add_child(header);
    }

    async action(script, args) {
        const cancel = this.cancel;
        try {
            const result = await this.backend(script, args, '120s');
            if (!cancel.is_cancelled())
                this.refresh();
            return result;
        } catch (error) {
            if (!cancel.is_cancelled())
                Main.notifyError(this.metadata.name, error.message);
            return null;
        }
    }
}
