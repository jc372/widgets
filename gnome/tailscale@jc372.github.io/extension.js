import St from 'gi://St';
import * as Main from 'resource:///org/gnome/shell/ui/main.js';
import Widget, {button, column, fill, graph, label, openUri, row} from './panel.js';

const STATUS = {
    Running: 'Connected', Stopped: 'Disconnected', NeedsLogin: 'Needs login',
    NeedsMachineAuth: 'Needs approval', Starting: 'Connecting…', NoDaemon: 'Daemon is not running',
};

function bytes(value) {
    if (value === undefined)
        return '—';
    let number = Math.max(0, value);
    for (const unit of ['B', 'KiB', 'MiB', 'GiB', 'TiB']) {
        if (number < 1024 || unit === 'TiB')
            return `${number.toFixed(unit === 'B' ? 0 : 1)} ${unit}`;
        number /= 1024;
    }
    return '—';
}
function copy(text) {
    St.Clipboard.get_default().set_text(St.ClipboardType.CLIPBOARD, text);
}

export default class Tailscale extends Widget {
    iconName = 'network-vpn-symbolic';
    interval = 5;
    showOffline = false;
    traffic = [];
    openPicker = '';
    read() { return this.backend('state.sh', this.indicator.menu.isOpen ? [] : ['light']); }
    isVisible(data) { return data.installed === true; }

    receive(data) {
        this.icon.icon_name = data.backend === 'Running' ? this.iconName : 'network-vpn-disabled-symbolic';
        const {iface, time} = this.state;
        const dt = data.time - time;
        if (data.iface?.name && data.iface.name === iface?.name && dt > 0) {
            this.traffic = this.traffic.filter(([timestamp]) => timestamp >= data.time - 900);
            this.traffic.push([data.time, Math.max(0, (data.iface.rx - iface.rx) / dt), Math.max(0, (data.iface.tx - iface.tx) / dt)]);
        } else {
            this.traffic = [];
        }
    }

    async change(...args) {
        const result = await this.action('action.sh', args);
        if (result?.needsOperator) {
            Main.notify('Tailscale permission required', 'Use Allow in the popup to grant operator access.');
        } else if (result && !result.ok) {
            Main.notifyError('Tailscale', result.error);
        }
    }

    picker(title, selected, options, action) {
        const box = column();
        const bar = row();
        bar.add_child(fill(label(title, 'widget-secondary')));
        const choices = column();
        choices.visible = this.openPicker === title;
        bar.add_child(button(`${selected} ▾`, () => {
            this.openPicker = choices.visible ? '' : title;
            this.draw();
        }));
        box.add_child(bar);
        for (const [id, name] of options)
            choices.add_child(button(name, () => {
                this.openPicker = '';
                action(id);
                this.draw();
            }));
        box.add_child(choices);
        this.body.add_child(box);
    }

    render(data) {
        const running = data.backend === 'Running';
        const status = STATUS[data.backend] || data.backend || 'Checking…';
        const subtitle = [status, running && data.tailnet?.name].filter(Boolean).join(' · ');
        const controls = [button('Admin console', () => openUri('https://login.tailscale.com/admin'), 'web-browser-symbolic')];
        if (data.canControl) {
            controls.push(button(running ? 'Disconnect' : 'Connect',
                () => this.change(running ? 'down' : 'up'), 'system-shutdown-symbolic'));
        }
        this.header(subtitle, ...controls);

        if (data.installed && !data.canControl && data.backend !== 'NoDaemon') {
            const access = row();
            access.add_child(fill(label('Read-only · operator permission required', 'widget-secondary')));
            access.add_child(button('Allow', () => this.change('operator')));
            this.body.add_child(access);
        }
        if (data.backend === 'NeedsLogin') {
            this.body.add_child(button('Log in', () => {
                if (data.authUrl)
                    openUri(data.authUrl);
                else if (data.canControl)
                    this.change('up');
            }));
        }
        if (!running)
            return;

        const peers = data.peers || [];
        const online = peers.filter(peer => peer.online);
        const host = row();
        host.add_child(new St.Icon({icon_name: this.iconName, icon_size: 32}));
        const identity = fill(column());
        identity.add_child(label(data.self.name, 'widget-hero'));
        const address = row();
        address.add_child(label(data.self.ip, 'widget-secondary'));
        if (data.self.ip)
            address.add_child(button('Copy IP', () => copy(data.self.ip), 'edit-copy-symbolic'));
        identity.add_child(address);
        host.add_child(identity);
        const count = column();
        count.add_child(label(`${online.length} / ${peers.length}`, 'widget-hero'));
        count.add_child(label('machines online', 'widget-secondary'));
        host.add_child(count);
        this.body.add_child(host);

        if (data.iface?.name) {
            const traffic = row();
            traffic.add_child(fill(label('Traffic', 'widget-title')));
            const [, rx, tx] = this.traffic.at(-1) || [];
            traffic.add_child(label(`↓ ${bytes(rx)}/s   ↑ ${bytes(tx)}/s`));
            this.body.add_child(traffic);
            const upper = Math.max(1, ...this.traffic.flatMap(([, received, sent]) => [received, sent]));
            this.body.add_child(graph(this.traffic, 900, upper, '', [[1, [0.21, 0.56, 0.93]], [2, [0.34, 0.75, 0.49]]]));
            this.body.add_child(label(`Last 15 minutes · ${bytes(data.iface.rx)} received, ${bytes(data.iface.tx)} sent`, 'widget-secondary'));
        }
        const exits = peers.filter(peer => peer.exitNodeOption && (peer.ip || peer.ipv6));
        if (data.canControl && exits.length) {
            this.picker('Exit node', data.exitNode || 'None (direct)',
                [['', 'None (direct)'], ...exits.map(peer => [peer.ip || peer.ipv6, peer.name])],
                id => this.change('exitnode', id));
        }
        const accounts = data.accounts || [];
        if (data.canControl && accounts.length > 1) {
            this.picker('Account', accounts.find(account => account.selected)?.label || '',
                accounts.map(account => [account.id, account.label]), id => this.change('switch', id));
        }
        const machines = row();
        machines.add_child(fill(label('Machines', 'widget-title')));
        machines.add_child(button(this.showOffline ? 'Hide offline' : 'Show offline', () => {
            this.showOffline = !this.showOffline;
            this.draw();
        }));
        this.body.add_child(machines);
        const visible = this.showOffline ? peers : online;
        if (!visible.length)
            this.body.add_child(label('No other machines online', 'widget-secondary'));
        for (const peer of visible) {
            const details = column();
            details.add_child(label(peer.name + (peer.exitNode ? '  (exit node)' : ''), 'widget-title'));
            const link = !peer.online ? 'offline' : peer.direct ? 'direct' : peer.peerRelay ? 'peer relay'
                : peer.active ? `relay ${peer.relay.toUpperCase()}` : 'idle';
            details.add_child(label([peer.ip, link].filter(Boolean).join(' · '), 'widget-secondary'));
            const entry = row();
            entry.add_style_class_name('widget-peer');
            entry.add_child(new St.Icon({icon_name: 'computer-symbolic', icon_size: 20}));
            entry.add_child(fill(details));
            if (peer.active)
                entry.add_child(label(`↓ ${bytes(peer.rx)}\n↑ ${bytes(peer.tx)}`, 'widget-secondary'));
            if (peer.ip)
                entry.add_child(button(`Copy ${peer.ip}`, () => copy(peer.ip), 'edit-copy-symbolic'));
            this.body.add_child(entry);
        }

        for (const [name, value] of [
            ['Tailnet', data.tailnet?.name], ['Home relay', data.self.relay?.toUpperCase()],
            ['DNS name', data.self.dns], ['Version', data.version],
            ['IPv6', data.self.ipv6], ['Key expiry', data.self.keyExpiry],
        ]) {
            const detail = row();
            detail.add_child(fill(label(name, 'widget-secondary')));
            detail.add_child(label(value || '—'));
            this.body.add_child(detail);
        }
    }
}
