# PercentShell on Niri

This branch adapts the existing PercentShell codebase to Niri. It is not a separate shell or a visual rewrite.

## Porting rules

- Keep the existing PercentShell UI, design system, panels, widgets, and settings wherever they are compositor-independent.
- Replace compositor integration at service boundaries; do not emulate Hyprland IPC or keep dead Hyprland imports in the Niri runtime.
- Treat Niri's IPC as an evolving protocol: consume JSON, ignore unknown event variants, and avoid depending on human-readable command output.
- Do not claim feature parity where Niri has a different model or no equivalent.

## Niri integration

`services/NiriIpc.qml` is the transport layer.

- It starts one long-lived `niri msg --json event-stream` process for live state updates.
- It serializes one-shot queries and actions through a separate process queue.
- It exposes raw events through `eventReceived(event)` so newer Niri event variants do not break the shell.
- Queries use `request(name)` and report through `requestFinished(name, result, error)`.
- Actions use `action(name, args)` where `args` is an array of individual CLI arguments; no shell interpolation is used.

`services/NiriState.qml` is the normalized state model.

- It tracks workspaces and windows from Niri's full snapshots and incremental events.
- It exposes focused workspace, focused window, focused output, output names, overview state, and keyboard-layout state.
- Window and workspace identifiers are treated as opaque IDs. Workspace indices are not used as persistent identity.

## Compatibility work still required

The branch is not an installable Niri edition yet. The existing shell entry point and several services still import or call Hyprland APIs. These must be ported before the shell can be launched under Niri.

| Existing subsystem | Niri implementation required |
| --- | --- |
| Main shell bootstrap | Replace Hyprland focus/event/focus-grab usage with Niri state and supported Quickshell primitives. |
| LineState | Resolve focused output through NiriState; preserve pulse, alert, and gauge visuals. |
| FloatMemory | Rework around Niri's floating state and supported move/resize actions; remove Hyprland Lua rules and geometry assumptions. |
| Sleeve | Re-design using Niri-supported window actions and overview/workspace behavior; do not fake special workspaces. |
| Pointer | Replace Hyprland cursor socket polling with a supported pointer source or remove only the compositor-dependent behavior. |
| Displays settings | Use Niri output state and Niri config generation/reload; preserve backup/rollback behavior. |
| Keybind settings | Generate a managed Niri KDL include and reload Niri; explain that Niri owns global keybind registration. |
| Session and desktop entry | Add a Niri-specific session launcher and desktop entry without changing the Hyprland session. |
| Installer and dependencies | Detect Niri separately and install only the Niri session assets for this branch. |

## Current status

- [x] Niri IPC transport foundation
- [x] Normalized workspace/window state foundation
- [ ] Main shell runtime integration
- [ ] Panel and overlay behavior audit
- [ ] Floating-window memory and Sleeve port
- [ ] Display and keybind settings port
- [ ] Niri session launcher and desktop entry
- [ ] Installer and Debian 13 dependency validation
- [ ] QML lint and live Niri testing

Do not install this branch as a replacement for the Hyprland edition until the remaining items are complete.
