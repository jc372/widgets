// Shared helpers: run a collector script and hand back its JSON.
// The scripts themselves are the Plasma widgets' own code, copied in by install.sh,
// so there is exactly one implementation of every measurement.
import Gio from 'gi://Gio';
import GLib from 'gi://GLib';

export function extensionDir() {
    const file = Gio.File.new_for_uri(import.meta.url);
    return file.get_parent().get_parent(); // lib/exec.js -> extension/
}

export function binPath(...parts) {
    let file = extensionDir().get_child('bin');
    for (const part of parts)
        file = file.get_child(part);
    return file.get_path();
}

export function iconPath(name) {
    return extensionDir().get_child('icons').get_child(name).get_path();
}

// Run argv, calling back with (stdout, stderr, ok). Never throws at the caller.
export function run(argv, callback) {
    let proc;
    try {
        proc = Gio.Subprocess.new(argv,
            Gio.SubprocessFlags.STDOUT_PIPE | Gio.SubprocessFlags.STDERR_PIPE);
    } catch (error) {
        callback('', String(error), false);
        return;
    }
    proc.communicate_utf8_async(null, null, (source, result) => {
        let out = '';
        let err = '';
        let ok = false;
        try {
            const [, stdout, stderr] = source.communicate_utf8_finish(result);
            out = stdout ?? '';
            err = stderr ?? '';
            ok = source.get_successful();
        } catch (error) {
            err = String(error);
        }
        callback(out, err, ok);
    });
}

// Run a collector that prints one JSON object.
export function runJson(argv, callback) {
    run(argv, (out, err, ok) => {
        if (!ok && !out.trim()) {
            callback(null, err);
            return;
        }
        try {
            callback(JSON.parse(out), '');
        } catch (error) {
            callback(null, `${error}: ${out.slice(0, 200)} ${err.slice(0, 200)}`);
        }
    });
}

// bash -c helper, for the collectors that need a shell (they take quoted arguments).
export function runShell(script, callback) {
    return run(['/bin/bash', '-c', script], callback);
}

export function spawn(argv) {
    try {
        Gio.Subprocess.new(argv, Gio.SubprocessFlags.NONE);
        return true;
    } catch (error) {
        logError(error, `jc372-widgets: cannot run ${argv.join(' ')}`);
        return false;
    }
}
