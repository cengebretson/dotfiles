# Tmux Config

A customized tmux setup built around [Catppuccin](https://github.com/catppuccin/tmux) with dual themes, a custom status bar, and Neovim-friendly keybindings.

## Key Bindings

| Key | Action |
|-----|--------|
| `C-Space` | Prefix |
| `prefix + j` | Orbit Workspace |
| `prefix + O` | Orbit Overview |
| `Option + n` / `Shift + Option + n` | Next waiting request / Jump back |
| `prefix + r` | Reload config |
| `prefix + \|` | Split horizontal (current path) |
| `prefix + -` | Split vertical (current path) |
| `prefix + T` | Toggle theme |
| `prefix + y` | Lazygit popup |
| `prefix + c` | New window (with name prompt) |
| `prefix + S` | New session (with name prompt) |
| `prefix + N` | Toggle Moshi notifications (daemon off/on) |
| `Option + h/l` | Previous / next window |
| `Shift + Option + h/l` | Previous / next session |
| `Ctrl + h/j/k/l` | Navigate panes (vim-tmux-navigator) |
| `C-k` | Which-key menu (also `prefix + Space`) |
| `Option + j` / `Option + J` | Orbit Workspace / Inbox (also click / Option-click the session badge) |
| `prefix + F` | orc: attach to the ticket needing attention (see below) |

Copy mode uses vi keys — `v` to select, `C-v` for rectangle, `y` to yank to system clipboard, `Escape` to exit. A `󰆏 COPY` indicator appears in the status bar while in copy mode. Search match highlights use Catppuccin mauve.

## Dual Theme System

Two themes are available and toggled with `prefix + T`:

- **appearance1.conf** — frappe, centered window list, remote/battery/moshi/project modules
- **appearance2.conf** — mocha, left-aligned window list, remote/project/moshi modules (battery commented out)

`appearance.conf` is a symlink pointing to whichever is active. `scripts/toggle_theme.sh` swaps the symlink and reloads the config.

Both themes use custom status modules and window text formats.

## Status Bar

**Left:** prefix indicator, session name

**Right (appearance2):** remote-connection indicator (`󰚥`, when applicable), active agent project or current path, CPU%, RAM%, Moshi daemon indicator (`󰄛`)

The Moshi `󰄛` indicator is present in both themes. On narrow clients (under `@phone_max_cols`, e.g. the phone) the bar collapses to a compact form: see the Moshi section.

A peach `󰚥 <host>` shows only when the attached client came in over SSH (i.e. the session is *remote*), and only on full-width clients. Detection is true SSH detection, not hostname: `scripts/conn_type.sh` reads `SSH_CONNECTION` (propagated via `update-environment`) on the `client-attached` / `client-session-changed` hooks and records it in the `@conn_type` option that the status bar reads. Nothing renders for local sessions.

Window tabs use custom Unicode number glyphs via `scripts/custom_number.sh`. The active window uses filled square glyphs; inactive windows use double-stroke squares.

## Bell Notifications

When a background window receives a bell alert, a `󰂞` icon appears in red in its window tab. This is implemented via `#{?window_bell_flag,...}` directly in the window text format rather than relying on catppuccin's flag system, which doesn't apply with custom window status style.

`window-status-bell-style` is set to `none` after tpm initializes (catppuccin overrides it during plugin load, so it must be set last in `tmux.conf`).

## Moshi Remote / Phone Sessions

Integration for driving agents (Claude, Codex) from the phone over the Moshi app (mosh + tmux + Tailscale). Helper scripts live in `scripts/`.

### Notifications

- **Daemon indicator + toggle ([`cengebretson/tmux-moshi`](https://github.com/cengebretson/tmux-moshi) plugin):** a 3-state `󰄛` glyph in the status bar — dim "off" (daemon stopped), amber "on" (running but unpaired), green "on" (running and paired). Spliced into the bar as `#{E:@moshi_status}` in `appearance1/2.conf`. Daemon state is read with `pgrep` each refresh; pairing is cached in `@moshi_paired` (seeded by the plugin, refreshed by `moshi-notify`) because querying it touches the Keychain.
- **`prefix + N`** (also left-click the glyph, or right-click for a menu): toggles the daemon off/on via the `moshi-notify` fish function (the plugin's `@moshi_toggle_command`), backgrounded since `brew services stop` can be slow. The indicator flips when it lands.

### Phone auto-view (no clobbering)

Two clients on one tmux session share the current window and shrink to the smaller screen. To stop the phone reshaping the laptop, a narrow client is moved onto its own grouped mirror:

> **Single threshold:** "narrow = phone" is defined once in `tmux.conf` as the `@phone_max_cols` option (currently `80`). Both this mirror logic (`phone_autoview.sh` reads the option, falling back to 80) and the responsive status bar (appearance2) read the same value, so there is no width band that gets phone chrome while still clobbering the laptop's view.

- **`scripts/phone_autoview.sh`** runs on both `client-attached` and `client-session-changed`. When a narrow client (terminal width under `@phone_max_cols`) lands on a real session, it is switched onto a grouped `phone-<session>` mirror that shares the windows but keeps its own size. The window the client landed on is preserved in the mirror.
- **`client-session-changed`** is what makes jumping safe: picking a session from Orbit fires it, so the phone is bounced onto the mirror instead of sitting directly on the real session (which would clobber the laptop).
- **`scripts/phone_autoview_cleanup.sh`** runs on `client-detached` and reaps any `phone-*` mirror with no clients, so the mirrors are ephemeral.
- Hooks append (`set-hook -ga`) and a `@phone_autoview_installed` guard prevents duplicate registration on reload, while preserving the tmux-attention hooks. Wide clients (the laptop) are never touched.

### Jumping from the phone

- Orbit reads `@fzf_pane_switch_exclude-sessions "phone-*"` to hide phone mirrors. This option works without the old plugin.
- Selecting a session or window switches the phone there, and the `client-session-changed` hook immediately bounces it onto that session's mirror, so you always land on the iPhone-sized view.

### Responsive status bar (appearance2)

TPM loads Orbit before Attention. Orbit installs Orbit Symbols 3.0 with
`@orbit-install-font on`. Attention reads `@tmux_attention_icon_set auto`
and selects the complete icon set on reload. Check the live result with
`tmux show-options -gqv @tmux_attention_icon_set_resolved`. Orbit's popup,
number badges and header are separate from Attention's state icons.

With Orbit Symbols 3.0 installed
and the Ghostty font mapping loaded, the Orbit Slate preset (`font/v2/slate.conf` and `font/v2/underline.conf`) uses a second
status row in place of the blank top pane border. The selected window gets
a rounded peach underline with a one-cell gap on each side. A window change
schedules a 350 ms glide using tmux timers. When tabs overflow or the client
is not Ghostty, the row shows a plain rule. Switching to appearance1 restores
the original pane border. Tested on tmux 3.8a.

The status line is drawn per client, so it adapts to width via `#{e|>=:#{client_width},#{@phone_max_cols}}`. On clients under `@phone_max_cols` (the phone):

- status-right (path, CPU, RAM, the Moshi indicator) is hidden.
- the session name (`#S`) is dropped from status-left, since Moshi's picker already shows it; the prefix icon stays.
- window tabs show only their number glyph, not the name, so multiple windows fit.

The laptop (>= `@phone_max_cols`) keeps the full bar. Mouse mode is on, so on the phone you can tap panes and windows to focus, and swipe to scroll.

## Scripts

Helper scripts live in `scripts/`:

| Script | Purpose |
|---|---|
| `custom_number.sh` | Render window-index glyphs (filled / double-stroke squares) for the window tabs |
| `toggle_theme.sh` | Swap the `appearance.conf` symlink between themes and reload (`prefix + T`) |
| `phone_autoview.sh` | Redirect a narrow phone client onto a grouped `phone-<session>` mirror |
| `phone_autoview_cleanup.sh` | Reap unattached `phone-*` mirror sessions |
| `conn_type.sh` | Set `@conn_type` (`remote`/`local`) from the client's `SSH_CONNECTION` so the status bar can show a remote-connection indicator |

## Plugins

- `tmux-plugins/tpm` — plugin manager
- `tmux-plugins/tmux-sensible` — sane defaults
- `tmux-plugins/tmux-battery` — battery status
- `catppuccin/tmux` — theme framework
- `christoomey/vim-tmux-navigator` — seamless pane/split navigation with Neovim
- `cengebretson/tmux-which-key` — which-key menu
- [tmux-orbit](https://github.com/cengebretson/tmux-orbit) — TPM installs the plugin, which downloads and verifies a versioned executable and installs Orbit Symbols via `@orbit-install-font on`. Use `prefix + I` to install or `prefix + U` to update, then reload tmux. Restart Ghostty once after the first font installation.
- `cengebretson/tmux-attention` — pane requests, derived window markers, history and icons. See [Attention markers](attention-marker.md).
- `cengebretson/tmux-moshi` — Moshi daemon indicator/toggle for the status bar (see the Moshi section)

### which-key config lives outside the plugin directory

`@tmux-which-key-xdg-enable` is on, with `@tmux-which-key-xdg-plugin-path` set to `tmux/which-key`, so the menu definition is read from **`~/.config/tmux/which-key/config.yaml`** (tracked in dotfiles) rather than from inside the TPM-managed plugin directory, where a plugin update or fresh clone would discard it. The generated init script lands in `~/.local/share/tmux/which-key/init.tmux` and is not tracked. Both options must stay **above** the `run '…/tpm/tpm'` line — they are read as the plugin loads.

The menu rebuilds when its YAML or builder changes, or the generated file is missing.
The Attention inbox entry calls the TPM Orbit launcher with `--inbox` and the
invoking client name. Validate edits with a Python interpreter that has PyYAML,
then reload with `prefix + r`.

```sh
python3 ~/.config/tmux/plugins/tmux-which-key/plugin/build.py --validate ~/.config/tmux/which-key/config.yaml
```

### orc focus vs the Orbit attention queue

`prefix + F` and `Option + J` sound alike and are not redundant:

| | scope | needs |
|---|---|---|
| `Option + J` | requests across the server | Orbit and tmux-attention |
| `prefix + F` | orc-managed sessions, ranked by workflow priority | `orc` on PATH, `ORC_WORKSPACE`, an `orc.yaml` |

`Option + J` answers "which agent needs me" and stays the reflex key — it is
prefix-less for that reason. `prefix + F` answers the narrower "which *ticket*
needs me", which Orbit cannot, since it knows nothing about orc's stage
priorities.

None of orc's prerequisites are set up today, so `scripts/orc_focus.sh` reports
what is missing rather than failing opaquely. The binding starts working the
moment orc is installed and `ORC_WORKSPACE` points at a workspace; until then it
tells you which of the three is absent.

### tmux-sensible override trap

tmux-sensible loads with TPM, i.e. *after* most of `tmux.conf`, and decides whether to apply its own default by checking whether an option still holds tmux's stock value. Setting an option to the stock value before TPM therefore reads as "untouched" and gets overwritten. This bit `status-interval`: setting it to `15` (tmux's default) caused sensible to override it to `5`. It is now asserted after the TPM run, next to `window-status-bell-style`. The other overlapping options (`escape-time 0`, `history-limit 50000`, `display-time 1500`) differ from the values sensible tests against, so they survive being set early.

## Version Notes

- tmux is currently 3.7b. On 3.6, `display-popup` height **percentages** (`-h 10%`) did not render correctly; this has not been retested on 3.7b, so fixed line counts (`-h 3`) remain the safe default. Width percentages (`-w 40%`) work fine.
