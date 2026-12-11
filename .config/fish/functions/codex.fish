function codex --wraps=codex --description 'Codex with clean tmux window name'
    # The shared daemon inherits its first client's pane identity (Codex #48500).
    # Keep interactive tmux sessions local; leave utility/remote commands alone.
    set -l standalone false
    if set -q TMUX; and test -n "$TMUX"
        set standalone true
        set -l expect_value false
        set -l image_values false
        set -l command_position true
        for arg in $argv
            if test "$expect_value" = true
                set expect_value false
                continue
            end
            if string match -q -- '-*' "$arg"
                set image_values false
            else if test "$image_values" = true
                continue
            end

            switch "$arg"
                case --
                    break
                case --no-daemon --remote '--remote=*' --cloud -h --help -V --version
                    set standalone false
                    break
                case -i --image
                    set image_values true
                case -c --config --enable --disable --remote-auth-token-env --env -m --model --local-provider -p --profile -s --sandbox -C --cd --add-dir -a --ask-for-approval
                    set expect_value true
                case '-*'
                    continue
                case '*'
                    if test "$command_position" = true
                        if contains -- "$arg" agents queue app-server remote-control exec e review login logout mcp plugin app completion update doctor sandbox help debug features apply archive delete unarchive migrate-rollouts migrate-nfs-db cloud exec-server
                            set standalone false
                            break
                        end
                        set command_position false
                    end
            end
        end
    end
    if test "$standalone" = true
        _agent_tmux_run codex --no-daemon $argv
        return $status
    end
    _agent_tmux_run codex $argv
end
