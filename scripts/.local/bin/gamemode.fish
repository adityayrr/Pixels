#!/usr/bin/env fish
# Rice Game Mode helper: bridges hyprctl eval, runtime state, and awww wallpaper freeze/restore.

function print_usage
    echo "Usage: gamemode.fish <toggle|on|off|status|freeze-wall|restore-wall>"
end

function get_state_file
    if set -q XDG_RUNTIME_DIR; and test -n "$XDG_RUNTIME_DIR"
        echo "$XDG_RUNTIME_DIR/rice-gamemode.json"
    else
        echo "/tmp/rice-gamemode-$USER.json"
    end
end

function write_state --argument-names state_file active source wall_json
    set -l parent_dir (dirname "$state_file")
    mkdir -p -- "$parent_dir" 2>/dev/null; or return 1
    set -l ts (date -Iseconds)
    set -l tmp_file "$state_file.tmp.$fish_pid"

    if command -q jq
        set -l active_bool false
        if test "$active" = "true"
            set active_bool true
        end

        if test -n "$wall_json"; and test -f "$wall_json"
            jq -n \
                --argjson active "$active_bool" \
                --arg source "$source" \
                --arg updated_at "$ts" \
                --slurpfile wall "$wall_json" \
                '{active: $active, source: $source, updated_at: $updated_at, saved_wall: ($wall[0] // null)}' \
                > "$tmp_file"
        else if test -f "$state_file"
            jq \
                --argjson active "$active_bool" \
                --arg source "$source" \
                --arg updated_at "$ts" \
                '.active = $active | .source = $source | .updated_at = $updated_at' \
                "$state_file" > "$tmp_file" 2>/dev/null
            or printf '{"active":%s,"source":"%s","updated_at":"%s"}\n' "$active_bool" "$source" "$ts" > "$tmp_file"
        else
            printf '{"active":%s,"source":"%s","updated_at":"%s"}\n' "$active_bool" "$source" "$ts" > "$tmp_file"
        end
    else
        set -l active_bool false
        if test "$active" = "true"
            set active_bool true
        end
        printf '{"active":%s,"source":"%s","updated_at":"%s"}\n' "$active_bool" "$source" "$ts" > "$tmp_file"
    end

    mv -- "$tmp_file" "$state_file"
end

function cmd_freeze_wall --argument-names state_file
    set -l cache_dir "$HOME/.cache/rice"
    set -l static_wall "$cache_dir/current-static.png"
    set -l wall_meta "$cache_dir/current-wall.json"

    write_state "$state_file" "true" "hook" "$wall_meta"

    if not pgrep -x awww-daemon >/dev/null 2>&1
        return 0
    end
    if not command -q awww
        return 0
    end
    if not test -f "$static_wall"
        return 0
    end

    awww img "$static_wall" --transition-type none >/dev/null 2>&1
    return 0
end

function cmd_restore_wall --argument-names state_file
    set -l cache_dir "$HOME/.cache/rice"
    set -l wall_meta "$cache_dir/current-wall.json"

    write_state "$state_file" "false" "hook" ""

    if not pgrep -x awww-daemon >/dev/null 2>&1
        return 0
    end
    if not command -q awww; or not command -q jq
        return 0
    end
    if not test -f "$wall_meta"
        return 0
    end

    set -l anim_path (jq -r '(.animated_path // (if (.animated == true or .type == "animated" or ((.path // "") | test("\\.(gif|webp|apng)$"; "i"))) then .path else empty end) // empty)' "$wall_meta" 2>/dev/null)
    if test -n "$anim_path"; and test -f "$anim_path"
        awww img "$anim_path" --filter Nearest --transition-type none >/dev/null 2>&1
    end
    return 0
end

function cmd_eval_hypr --argument-names expr
    if not set -q HYPRLAND_INSTANCE_SIGNATURE; or test -z "$HYPRLAND_INSTANCE_SIGNATURE"
        echo "[error] HYPRLAND_INSTANCE_SIGNATURE is not set; Hyprland session is not active." >&2
        return 1
    end
    if not command -q hyprctl
        echo "[error] 'hyprctl' command not found." >&2
        return 1
    end

    hyprctl eval "$expr" >/dev/null
    return $status
end

function cmd_status --argument-names state_file
    if test -f "$state_file"
        if command -q jq
            set -l is_active (jq -r '.active // false' "$state_file" 2>/dev/null)
            if test "$is_active" = "true"
                echo "active"
            else
                echo "inactive"
            end
        else if string match -q '*"active":true*' -- (cat "$state_file")
            echo "active"
        else
            echo "inactive"
        end
        return 0
    end

    if set -q HYPRLAND_INSTANCE_SIGNATURE; and test -n "$HYPRLAND_INSTANCE_SIGNATURE"; and command -q hyprctl; and command -q jq
        set -l anim_enabled (hyprctl -j getoption animations:enabled 2>/dev/null | jq -r '.int // 1' 2>/dev/null)
        if test "$anim_enabled" = "0"
            echo "active"
            return 0
        end
    end

    echo "inactive"
    return 0
end

function main
    if test (count $argv) -eq 0
        print_usage >&2
        return 1
    end

    set -l subcmd "$argv[1]"
    set -l state_file (get_state_file)

    switch "$subcmd"
        case -h --help help
            print_usage
            return 0
        case toggle
            cmd_eval_hypr '_G.RiceGameMode.toggle()'
            return $status
        case on
            cmd_eval_hypr '_G.RiceGameMode.enable("manual")'
            or return 1
            write_state "$state_file" "true" "manual" ""
            return 0
        case off
            cmd_eval_hypr '_G.RiceGameMode.disable(true)'
            or return 1
            write_state "$state_file" "false" "manual" ""
            return 0
        case status
            cmd_status "$state_file"
            return $status
        case freeze-wall
            cmd_freeze_wall "$state_file"
            return $status
        case restore-wall
            cmd_restore_wall "$state_file"
            return $status
        case '*'
            echo "[error] Unknown subcommand: $subcmd" >&2
            print_usage >&2
            return 1
    end
end

main $argv
exit $status
