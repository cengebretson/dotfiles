# Claude Code Config

Personal Claude Code setup with a custom statusline and vim mode integration.

> **Machine setup / bootstrap / how to add MCP servers, hooks, profiles:** see
> [`../AI-SETUP.md`](../AI-SETUP.md) — the cross-tool runbook for Claude + Codex.

## Statusline

`statusline-orbit.sh` matches the tmux-orbit header: tinted pills, thin dividers and Orbit Symbols icons in Catppuccin
Mocha. Preview its states with `bash ~/.config/claude/statusline-orbit.sh --demo [width]`.

| Side  | Segment  | Description                                                                          |
| ----- | -------- | ------------------------------------------------------------------------------------ |
| Left  | Vim mode | Pointer (normal, blue), pencil (insert, green), marquee or row (visual, yellow)      |
| Left  | Worktree | Tree icon and name, only in a linked worktree                                        |
| Left  | Branch   | Branch and uncommitted file count                                                    |
| Left  | PR       | Number and review state, when the branch has an open PR                              |
| Right | Model    | Active Claude model                                                                  |
| Right | Effort   | Signal bars, only when it differs from `STATUSLINE_USUAL_EFFORT` (default `medium`)  |
| Right | Context  | Meter from `STATUSLINE_CONTEXT_FROM` (default 50%): yellow, peach at 75%, red at 90% |

Narrow panes shorten the meter, then drop effort, model and PR. A vim mode switch draws saved git values and refreshes
them in the background, because `git status` is slow in large repositories.

`themes/orbit.json` is the matching theme, selected as `custom:orbit`. It sets the prompt lines to the tmux rule color
and the permission modes to Orbit colors.

Configured in `settings.json`:

```json
"statusLine": {
  "type": "command",
  "command": "bash ~/.config/claude/statusline-orbit.sh",
  "hideVimModeIndicator": true
}
```

Without the Orbit Symbols font the script falls back to Nerd Font icons. It looks for the font on the machine Claude runs
on, so over SSH set `STATUSLINE_ICONS` to `orbit` or `nerd`. `statusline.sh` is the earlier script, kept as a spare.

## AI-Helpful CLI Tools

Tool routing guidance (which tool to reach for first) lives in the [shared Tool Routing section](../agents/AGENTS.md#tool-routing); the install list is the Brewfile.

## Dependencies

- `tmux` — required for popup features
- Orbit Symbols 3.007 or later, installed by tmux-orbit, and its Ghostty mapping — statusline icons
- A Nerd Font — the fallback icons
- `jq` — required by the statusline

## File Structure

```
~/.config/claude/
├── CLAUDE.md                       # imports ../agents/AGENTS.md plus Claude-only rules (setup lives in ../AI-SETUP.md)
├── settings.json                   # theme, vim mode, statusline, hooks, permissions, autoMode, sandbox, plugins
├── statusline-orbit.sh             # status bar script styled after tmux-orbit
├── statusline.sh                   # earlier status bar script, Nerd Font only
├── themes/orbit.json               # matching color theme
├── hooks/
│   ├── dispatch.sh -> ../../../.local/bin/ai-hook-dispatch   # symlink to shared dispatcher
│   ├── handlers/                   # per-event executables
│   └── logs/                       # hook run logs
├── skills/                         # skill definitions (health-check)
└── projects/                       # per-cwd session + auto-memory state (gitignored)
```

Everything tracked here is meant to be **generic**: no project names, tenant hosts, repo paths, or
ticket keys. Project-specific guidance belongs in that repo's own `AGENTS.md` / `.claude/rules/`.

Claude's skill set is deliberately smaller than Codex's — see the parity table in
[`../AI-SETUP.md`](../AI-SETUP.md) for the documented Codex-only exemptions before "fixing" a gap.
