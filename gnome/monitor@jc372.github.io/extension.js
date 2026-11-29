import Gio from 'gi://Gio';
import Widget, {button, fill, label, launch, row} from './panel.js';

export default class Shrew extends Widget {
    iconName = 'utilities-system-monitor-symbolic';
    interval = 30;
    read() { return this.backend('sample.sh', ['--quick', '--graphics']); }
    isVisible() { return true; }

    enable() {
        this.previous = null;
        this.cpu = null;
        super.enable();
        this.icon.gicon = new Gio.FileIcon({file: this.dir.resolve_relative_path('backend/icons/shrew.svg')});
    }

    receive(data) {
        const counters = data.cpu?.cpu;
        if (counters && this.previous) {
            const total = counters[0] - this.previous[0];
            const idle = counters[1] - this.previous[1];
            this.cpu = total > 0 ? Math.round(100 * (total - idle) / total) : null;
        }
        this.previous = counters;
    }

    render(data) {
        const dashboard = this.dir.get_child('dashboard.py').get_path();
        const open = () => {
            launch('python3', dashboard);
            this.indicator.menu.close();
        };
        this.header('', button('Open dashboard', open, 'go-next-symbolic'));
        const memory = data.mem || {};
        const gpus = data.gpus || [];
        const gpu = gpus.find(item => item.busy != null) || gpus[0];
        const gpuText = [
            gpu?.busy == null ? '' : `${Math.round(gpu.busy)}%`,
            gpu?.clock == null ? '' : `${Math.round(gpu.clock)} MHz`,
            gpu?.temp == null ? '' : `${Math.round(gpu.temp)} °C`,
        ].filter(Boolean).join(' · ');
        const hottest = (data.temperatures || []).filter(sensor => Number.isFinite(sensor.value))
            .reduce((best, current) => !best || current.value > best.value ? current : best, null);
        for (const [title, value] of [
            ['CPU', this.cpu === null ? '—' : `${this.cpu}%`],
            ['Memory', memory.MemTotal > 0 ? `${Math.round(100 * (memory.MemTotal - memory.MemAvailable) / memory.MemTotal)}%` : '—'],
            ...(gpu ? [['GPU', gpuText || 'Telemetry unavailable']] : []),
            ...(hottest ? [[hottest.name, `${Math.round(hottest.value)} °C`]] : []),
        ]) {
            const line = row();
            line.add_child(fill(label(title, 'widget-secondary')));
            line.add_child(label(value));
            this.body.add_child(line);
        }
        this.body.add_child(button('Open dashboard', open));
    }
}
