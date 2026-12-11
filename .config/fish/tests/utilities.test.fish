set fish_config_dir (path resolve (dirname (status --current-filename))/..)

source "$fish_config_dir/functions/ports.fish"
source "$fish_config_dir/functions/keychain.fish"

@test "_ports_valid_port accepts the lower bound" (_ports_valid_port 1; echo $status) = 0
@test "_ports_valid_port accepts the upper bound" (_ports_valid_port 65535; echo $status) = 0
@test "_ports_valid_port rejects zero" (_ports_valid_port 0; echo $status) = 1
@test "_ports_valid_port rejects values above 65535" (_ports_valid_port 65536; echo $status) = 1
@test "_ports_valid_port rejects non-numeric input" (_ports_valid_port ssh; echo $status) = 1

@test "_keychain_valid_env_name accepts a shell name" (_keychain_valid_env_name GH_TOKEN; echo $status) = 0
@test "_keychain_valid_env_name accepts a leading underscore" (_keychain_valid_env_name _TOKEN_2; echo $status) = 0
@test "_keychain_valid_env_name rejects an option-like name" (_keychain_valid_env_name --erase; echo $status) = 1
@test "_keychain_valid_env_name rejects punctuation" (_keychain_valid_env_name BAD-NAME; echo $status) = 1

source "$fish_config_dir/functions/codex.fish"

function _agent_tmux_run
    string join '|' -- $argv
end

function _test_tmux_codex
    set -lx TMUX fixture
    codex $argv
end

@test "literal review prompt stays interactive" (_test_tmux_codex -- review) = 'codex|--no-daemon|--disable|tui_workspace|--|review'
@test "exec alias keeps native arguments" (_test_tmux_codex e hello) = 'codex|e|hello'
@test "model value is not a subcommand" (_test_tmux_codex -m review hello) = 'codex|--no-daemon|--disable|tui_workspace|-m|review|hello'
@test "review after a profile is a subcommand" (_test_tmux_codex --profile work review) = 'codex|--profile|work|review'
@test "remote resume stays remote" (_test_tmux_codex resume --remote=server) = 'codex|resume|--remote=server'
@test "multiple image values are not subcommands" (_test_tmux_codex -i pic review) = 'codex|--no-daemon|--disable|tui_workspace|-i|pic|review'
@test "plain prompt hides the sidebar" (_test_tmux_codex hello) = 'codex|--no-daemon|--disable|tui_workspace|hello'
