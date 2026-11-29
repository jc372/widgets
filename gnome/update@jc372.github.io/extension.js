import Widget, {button, label, launch} from './panel.js';

export default class Update extends Widget {
    iconName = 'system-software-update-symbolic';
    interval = 10800;
    read() { return this.backend('check.sh', [], '125s'); }
    isVisible(data) { return data.available === true; }

    render(state) {
        this.header('', button('Check now', () => this.refresh(), 'view-refresh-symbolic'));
        if (!state.available)
            return;
        this.body.add_child(label('Waiting to install:', 'widget-secondary'));
        for (const item of state.lines)
            this.body.add_child(label(item));
        this.body.add_child(button('Update Omarchy', () => {
            launch('omarchy-launch-floating-terminal-with-presentation', 'omarchy-update');
            this.indicator.menu.close();
        }));
    }
}
