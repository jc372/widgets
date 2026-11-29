import Gio from 'gi://Gio';
import St from 'gi://St';
import Widget, {button, column, fill, graph, label, launch, row} from './panel.js';

const NAMES = {'power-saver': 'Power Saver', balanced: 'Balanced', performance: 'Performance'};

export default class Power extends Widget {
    iconName = 'battery-symbolic';
    interval = 10;
    hours = 1;
    metric = 'rate';
    read() { return this.backend('state.sh', [String(this.hours)]); }
    isVisible() { return true; }

    receive({battery, onBattery}) {
        const percent = Number.parseInt(battery?.percentage, 10);
        if (!Number.isFinite(percent)) {
            this.icon.icon_name = 'battery-missing-symbolic';
            return;
        }
        const level = Math.min(100, Math.max(0, Math.round(percent / 10) * 10));
        this.icon.icon_name = `battery-level-${level}${onBattery ? '' : '-charging'}-symbolic`;
    }

    async setProfile(source, profile) {
        const file = this.dir.resolve_relative_path('backend/code/profile.sh').get_path();
        const process = Gio.Subprocess.new(['timeout', '20s', 'bash', file, source, profile],
            Gio.SubprocessFlags.STDERR_SILENCE);
        const cancel = this.cancel;
        process.wait_async(cancel, (cmd, result) => {
            if (cancel.is_cancelled())
                return;
            cmd.wait_finish(result);
            this.refresh();
        });
    }

    render(data) {
        const battery = data.battery || {};
        this.header('', button('Energy information', () => launch('gnome-control-center', 'power'), 'dialog-information-symbolic'),
            button('Energy saving settings', () => launch('gnome-control-center', 'power'), 'emblem-system-symbolic'));
        if (battery.percentage) {
            const hero = row();
            hero.add_child(new St.Icon({icon_name: this.icon.icon_name, icon_size: 34}));
            const reading = column();
            reading.add_child(label(`${battery.percentage} ${battery.rate || '—'}`, 'widget-hero'));
            const mode = data.onBattery ? 'On battery' : 'On AC';
            reading.add_child(label([mode, battery.time].filter(Boolean).join(' · '), 'widget-secondary'));
            hero.add_child(reading);
            this.body.add_child(hero);
        } else {
            this.body.add_child(label('No battery found', 'widget-secondary'));
        }
        if (data.profiles?.length) {
            this.body.add_child(label('Power profile', 'widget-title'));
            const profiles = row();
            const source = data.onBattery ? 'battery' : 'ac';
            for (const profile of data.profiles) {
                const item = button(NAMES[profile.name] || profile.name, () => this.setProfile(source, profile.name));
                if (profile.active)
                    item.add_style_class_name('widget-selected');
                profiles.add_child(fill(item));
            }
            this.body.add_child(profiles);
            const remembered = label(`Remembered per power source. On battery: ${NAMES[data.saved.battery] || '—'} · On AC: ${NAMES[data.saved.ac] || '—'}`, 'widget-secondary');
            remembered.clutter_text.set_line_wrap(true);
            this.body.add_child(remembered);
        }
        if (battery.percentage) {
            const options = row();
            for (const [key, title] of [['rate', 'Power draw'], ['charge', 'Charge'], [1, '1h'], [4, '4h'], [12, '12h'], [24, '24h']]) {
                const control = button(title, () => {
                    if (typeof key === 'number') {
                        this.hours = key;
                        this.refresh();
                    } else {
                        this.metric = key;
                    }
                    this.draw();
                });
                if (key === this.metric || key === this.hours)
                    control.add_style_class_name('widget-selected');
                options.add_child(control);
            }
            this.body.add_child(options);
            const points = data[this.metric] || [];
            const rate = this.metric === 'rate';
            const upper = rate ? Math.max(5, ...points.map(([, value]) => Math.ceil(value / 5) * 5)) : 100;
            this.body.add_child(graph(points, this.hours * 3600, upper, rate ? 'W' : '%'));
        }
        for (const pairs of [
            [['Capacity', battery.size], ['Cycles', battery.cycles]],
            [['Charge limit', battery.threshold], ['CPU', data.system?.cpu]],
            [['Memory', data.system?.memory]],
        ]) {
            const detail = row();
            for (const [name, value] of pairs) {
                const field = fill(row());
                field.add_child(fill(label(name, 'widget-secondary')));
                field.add_child(label(value || '—'));
                detail.add_child(field);
            }
            this.body.add_child(detail);
        }
    }
}
