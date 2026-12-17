# Tmux Attention Marker

The tmux-attention plugin records each pane's marker in
`@agent_pane_attention`. The window's `@agent_attention` summarizes the
highest-priority request across its panes. Orbit reads these markers for its
Inbox. The tab returns to the working animation or window number when no
marker remains.

| State | Orbit Symbols | Unicode | Local behavior |
| --- | --- | --- | --- |
| `input` | 󵄖 | ϟ | Needs a response. Visiting the window keeps the marker. |
| `blocked` | 󵄗 | ▲ | Needs intervention. Visiting the window keeps the marker. |
| `review` | 󵄘 | ◎ | Clears after four seconds in view. |
| `done` | 󵄙 | ✓ | Clears after four seconds in view. |

The lightning bolt means input is needed. An active turn without a marker
shows the Visor animation or a Unicode spinner. The plugin also supplies
idle, snoozed and pinned icons. These are separate from the four request
states. `@tmux_attention_icon_set auto` selects the installed Orbit Symbols
font or falls back to Unicode on reload. For remote clients, choose `orbit`
or `unicode` explicitly. The setting is shared by the whole tmux server.

## CLI

Run `tmux-attention get` for the current pane, `tmux-attention list` for
requests, and `tmux-attention why` for recent events. Use `--target %12`
to inspect a specific pane. Orbit History searches the rolling 24-hour
window for open panes. See the [plugin README](https://github.com/cengebretson/tmux-attention#readme)
for marker actions and setup.

## Hook Wiring

Claude and Codex hooks route through the shared dispatcher `~/.local/bin/ai-hook-dispatch` (symlinked as each tool's `hooks/dispatch.sh`) to handler shims that exec the plugin CLI:

| Tool | Hook event | Handler | CLI call |
|------|-----------|---------|----------|
| Claude | `Notification` | `notification` | `permission-request --source claude` (ignores idle prompts) |
| Claude | `StopFailure` | `stop-failure` | `blocked` |
| Claude | `UserPromptSubmit` | `prompt-clear` | `turn-start` |
| Claude | `Stop` | `agent-turn-stop` | `turn-done --source claude --reason response_ready` |
| Codex | `PreToolUse` | `agent-turn-active` | `turn-active --source codex` |
| Codex | `PermissionRequest` | `permission-request-notify` | `permission-request --source codex` |
| Codex | `UserPromptSubmit` | `prompt-clear` | `turn-start` |
| Codex | `Stop` | `agent-turn-stop` | `turn-done --source codex --reason response_ready` |

Both tools use the `permission-finished` handler to retire resolved requests.

`turn-start` sets the pane’s agent context and clears any pending marker;
`turn-done` releases it and marks the response ready. Codex can emit an
intermediate `Stop` while an automatic continuation is still working, so the
next `PreToolUse` calls idempotent `turn-active` to restore the working state.

For icon/behavior options, clear-on-view hook details, hook installation, and tests, see the plugin's own docs: `plugins/tmux-attention/README.md` and `plugins/tmux-attention/docs/hooks.md`.
