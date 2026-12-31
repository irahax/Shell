pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Niri IPC adapter for PercentShell.
// State is delivered by Niri's EventStream. Requests and actions use separate
// short-lived processes so the event stream never blocks commands.
// Raw protocol events are exposed so consumers can ignore unknown variants.
Singleton {
    id: root

    signal eventReceived(var event)
    signal requestFinished(string request, var result, string error)
    signal actionFinished(string action, bool success, string output)

    property bool connected: false
    property string lastError: ""
    property int eventSequence: 0
    property var lastEvent: null
    property var _queue: []
    property var _current: null

    // Supported query names follow niri msg --json.
    function request(name) {
        if (typeof name !== "string" || name.length === 0) return;
        _queue.push({ kind: "request", name: name });
        _startNext();
    }

    // Pass action arguments as separate strings; no shell is involved.
    function action(name, args) {
        if (typeof name !== "string" || name.length === 0) return;
        const values = Array.isArray(args) ? args.map(String) : [];
        _queue.push({ kind: "action", name: name, args: values });
        _startNext();
    }

    function _startNext() {
        if (_current !== null || _queue.length === 0) return;
        _current = _queue.shift();
        commandProcess.command = _current.kind === "request"
            ? ["niri", "msg", "--json", _current.name]
            : ["niri", "msg", "action", _current.name, ..._current.args];
        commandProcess.running = true;
    }

    function _finishCommand(exitCode, output) {
        const current = _current;
        if (current === null) return;
        _current = null;
        const ok = exitCode === 0;
        const resultText = (output ?? "").trim();
        if (current.kind === "request") {
            let parsed = null;
            let error = "";
            if (ok) {
                try { parsed = JSON.parse(resultText); }
                catch (e) { error = "Niri returned invalid JSON: " + String(e); }
            } else error = resultText || "niri msg exited with status " + exitCode;
            if (error !== "") lastError = error;
            requestFinished(current.name, parsed, error);
        } else {
            const error = ok ? "" : (resultText || "Niri action failed");
            if (error !== "") lastError = error;
            actionFinished(current.name, ok, resultText || error);
        }
        commandPump.restart();
    }

    Timer {
        id: commandPump
        interval: 1
        onTriggered: root._startNext()
    }

    Process {
        id: commandProcess
        stdout: StdioCollector { id: commandOutput }
        stderr: StdioCollector { id: commandError }
        onExited: (exitCode, exitStatus) => {
            const output = commandOutput.text || commandError.text || "";
            root._finishCommand(exitCode, output);
        }
    }

    function _readEvent(line) {
        const value = line.trim();
        if (value.length === 0) return;
        try {
            const parsed = JSON.parse(value);
            connected = true;
            lastError = "";
            lastEvent = parsed;
            eventSequence += 1;
            eventReceived(parsed);
        } catch (e) {
            lastError = "Could not parse Niri event: " + String(e);
        }
    }

    Process {
        id: eventProcess
        command: ["niri", "msg", "--json", "event-stream"]
        running: Quickshell.env("NIRI_SOCKET") !== ""
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: data => root._readEvent(data)
        }
        stderr: StdioCollector {
            onStreamFinished: {
                if (text.trim() !== "") root.lastError = text.trim();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.connected = false;
            if (exitCode !== 0)
                root.lastError = "Niri event stream exited with status " + exitCode;
            reconnect.restart();
        }
    }

    Timer {
        id: reconnect
        interval: 1500
        repeat: false
        onTriggered: {
            if (Quickshell.env("NIRI_SOCKET") !== "" && !eventProcess.running)
                eventProcess.running = true;
        }
    }
}
