pragma Singleton

import QtQuick
import Quickshell
import qs.services

// Normalized, read-only view of the compositor state used by PercentShell.
// Niri's EventStream sends full snapshots first, then incremental changes.
Singleton {
    id: root

    property var workspaces: []
    property var windows: []
    property var keyboardLayouts: null
    property int keyboardLayoutIndex: 0
    property bool overviewOpen: false

    readonly property var focusedWorkspace: workspaces.find(w => w.is_focused) ?? null
    readonly property var focusedWindow: windows.find(w => w.is_focused) ?? null
    readonly property string focusedOutput: focusedWorkspace?.output ?? ""
    readonly property var outputs: [...new Set(workspaces.map(w => w.output).filter(Boolean))]
    readonly property bool connected: NiriIpc.connected

    function _upsert(items, value, key) {
        const id = value?.[key];
        if (id === undefined || id === null) return items;
        const index = items.findIndex(item => item[key] === id);
        if (index < 0) return items.concat([value]);
        const next = items.slice();
        next[index] = value;
        return next;
    }

    function _payload(event) {
        if (!event || typeof event !== "object") return ["", null];
        const keys = Object.keys(event);
        return keys.length ? [keys[0], event[keys[0]]] : ["", null];
    }

    function _apply(event) {
        const pair = _payload(event);
        const type = pair[0];
        const data = pair[1];
        switch (type) {
        case "WorkspacesChanged":
            workspaces = Array.isArray(data?.workspaces) ? data.workspaces : [];
            break;
        case "WindowsChanged":
            windows = Array.isArray(data?.windows) ? data.windows : [];
            break;
        case "WindowOpenedOrChanged":
            if (data?.window) {
                const next = windows.map(w => data.window.is_focused ? ({ ...w, is_focused: false }) : w);
                windows = _upsert(next, data.window, "id");
            }
            break;
        case "WindowClosed":
            windows = windows.filter(w => w.id !== data?.id);
            break;
        case "WindowFocusChanged":
            windows = windows.map(w => ({ ...w, is_focused: w.id === data?.id }));
            break;
        case "WindowUrgencyChanged":
            windows = windows.map(w => w.id === data?.id ? ({ ...w, is_urgent: !!data?.urgent }) : w);
            break;
        case "WindowLayoutsChanged":
            if (Array.isArray(data?.changes)) {
                const changes = new Map(data.changes);
                windows = windows.map(w => changes.has(w.id) ? ({ ...w, layout: changes.get(w.id) }) : w);
            }
            break;
        case "WorkspaceActivated": {
            const current = workspaces.find(w => w.id === data?.id);
            if (current) {
                workspaces = workspaces.map(w => {
                    if (w.output === current.output)
                        return { ...w, is_active: w.id === current.id };
                    if (data?.focused)
                        return { ...w, is_focused: false };
                    return w;
                }).map(w => w.id === current.id ? ({ ...w, is_active: true, is_focused: !!data?.focused }) : w);
            }
            break;
        }
        case "WorkspaceUrgencyChanged":
            workspaces = workspaces.map(w => w.id === data?.id ? ({ ...w, is_urgent: !!data?.urgent }) : w);
            break;
        case "WorkspaceActiveWindowChanged":
            workspaces = workspaces.map(w => w.id === data?.workspace_id
                ? ({ ...w, active_window_id: data?.active_window_id ?? null }) : w);
            break;
        case "KeyboardLayoutsChanged":
            keyboardLayouts = data?.keyboard_layouts ?? null;
            break;
        case "KeyboardLayoutSwitched":
            keyboardLayoutIndex = Number(data?.idx ?? 0);
            break;
        case "OverviewOpenedOrClosed":
            overviewOpen = !!data?.is_open;
            break;
        default:
            // New Niri event variants are intentionally ignored, not treated as errors.
            break;
        }
    }

    Connections {
        target: NiriIpc
        function onEventReceived(event) { root._apply(event); }
    }
}
