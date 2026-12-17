function fish_greeting
    if not set -q TMUX_PANE; and test (random 0 1) -eq 0
        fastfetch
    else
        _display_random_iroh
    end
end

function _display_random_iroh
    set -l iroh_dir ~/.config/nvim-v12/assets
    if not test -d "$iroh_dir"
        fastfetch
        return
    end

    set -l files (command find "$iroh_dir" -maxdepth 1 -type f -name 'iroh*.png' -print0 2>/dev/null | string split0)
    if test (count $files) -eq 0
        fastfetch
        return
    end

    set -l rand (random 1 (count $files))
    set -l selected $files[$rand]
    set -l width (math "max(1, min(96, $COLUMNS - 1))")
    set -l height (math "max(1, min(24, $LINES - 5))")
    if set -q TMUX_PANE
        set -l pane (tmux display-message -p -t "$TMUX_PANE" '#{client_termname}|#{allow-passthrough}|#{pane_width}|#{pane_height}|#{window_cell_width}|#{window_cell_height}|#{pane_top}|#{pane_left}|#{cursor_y}|#{status-position}|#{status}' | string split '|')
        if string match -qr '^(xterm-)?(ghostty|kitty)$' -- "$pane[1]"; and contains -- "$pane[2]" on all
            set width (math "max(1, min(96, $pane[3] - 1))")
            set height (math "max(1, min(24, $pane[4] - $pane[9] - 5))")
            set -l ratio 9
            if test "$pane[5]" -gt 0; and test "$pane[6]" -gt 0
                # All six banners are 900x200. Account for Ghostty's extra line spacing.
                set ratio (math "4.5 * $pane[6] / $pane[5]")
            end
            set width (math "max(1, min($width, floor($height * $ratio)))")
            set height (math "max(1, round($width / $ratio))")
            set -l row (math "$pane[7] + $pane[9] + 1")
            if test "$pane[10]" = top
                set -l bars (string replace on 1 -- $pane[11] | string replace off 0)
                set row (math "$row + $bars")
            end
            _iroh_png "$selected" $width $height $row (math "$pane[8] + 1")
            and return
        end
    end

    chafa --size "$width"x"$height" --align top,left "$selected"
    or fastfetch
end

# Chafa's tmux mode uses Unicode image placeholders that can render as blank
# cells. Place the PNG directly at the pane origin, keeping tmux's cursor in sync.
function _iroh_png -a file cols rows top left
    set -l chunks (base64 < "$file" | string join '' | string match -ra '.{1,4096}')
    test (count $chunks) -gt 0; or return 1
    string repeat -N -n $rows \n
    set -l header "a=T,f=100,q=2,C=1,c=$cols,r=$rows,"
    for i in (seq (count $chunks))
        set -l more 1
        test $i -eq (count $chunks); and set more 0
        # tmux may move the cursor between passthrough packets.
        printf '\ePtmux;\e\e7\e\e[%d;%dH\e\e_G%sm=%d;%s\e\e\x5c\e\e8\e\x5c' $top $left "$header" $more "$chunks[$i]"
        set header ''
    end
end
