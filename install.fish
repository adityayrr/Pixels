#!/usr/bin/env fish
# Idempotent installer for the modular Wayland / Hyprland 0.57+ Lua rice.

function print_usage
    echo "Usage: install.fish [--dry-run] [--skip-packages] [-h|--help]"
    echo ""
    echo "Options:"
    echo "  --dry-run        Print every planned action without mutating the system or running sudo/pacman."
    echo "  --skip-packages  Skip checking and installing packages from packages.txt."
    echo "  -h, --help       Show this help message."
end

function parse_packages --argument-names pkg_file
    while read -l raw_line
        set -l clean (string replace -r '#.*$' '' -- "$raw_line" | string trim)
        if test -n "$clean"
            echo "$clean"
        end
    end < "$pkg_file"
end

function is_rice_symlink --argument-names target_path repo_root
    if not test -L "$target_path"
        return 1
    end
    set -l resolved (realpath -m -- "$target_path" 2>/dev/null)
    if test -z "$resolved"
        return 1
    end
    if test "$resolved" = "$repo_root"; or string match -q -- "$repo_root/*" "$resolved"
        return 0
    end
    return 1
end

function dir_has_rice_links --argument-names dir_path repo_root
    for link in (find "$dir_path" -type l 2>/dev/null)
        if is_rice_symlink "$link" "$repo_root"
            return 0
        end
    end
    return 1
end

function is_under_displaced --argument-names candidate
    if test (count $argv) -lt 2
        return 1
    end
    for disp in $argv[2..-1]
        if test "$candidate" = "$disp"; or string match -q -- "$disp/*" "$candidate"
            return 0
        end
    end
    return 1
end

function backup_copy_path_for --argument-names orig_path backup_dir
    set -l rel_home (string replace -- "$HOME/" "" "$orig_path")
    if test "$rel_home" = "$orig_path"
        set rel_home (string trim --left --chars='/' -- "$orig_path")
    end
    echo "$backup_dir/files/$rel_home"
end

function check_binary_present --argument-names pkg
    switch "$pkg"
        case quickshell
            command -q quickshell; or command -q qs
            return $status
        case curl-impersonate
            if command -q curl-impersonate; or command -q curl-impersonate-chrome; or command -q curl-impersonate-ff
                return 0
            end
            for dir in $PATH
                if test -d "$dir"
                    set -l hit (find "$dir" -maxdepth 1 \( -type f -o -type l \) -executable \( -name 'curl-impersonate*' -o -name 'curl_chrome*' -o -name 'curl_ff*' \) -print -quit 2>/dev/null)
                    if test -n "$hit"
                        return 0
                    end
                end
            end
            return 1
        case '*'
            command -q -- "$pkg"
            return $status
    end
end

function main
    argparse 'h/help' 'dry-run' 'skip-packages' -- $argv
    or return 1

    if set -q _flag_help
        print_usage
        return 0
    end

    if test (count $argv) -gt 0
        echo "[error] Unexpected positional arguments: $argv" >&2
        print_usage >&2
        return 1
    end

    set -l script_path (realpath -- (status filename))
    set -l repo_root (dirname "$script_path")
    set -l packages_file "$repo_root/packages.txt"

    echo "[info] Repository root: $repo_root"
    if set -q _flag_dry_run
        echo "[info] Running in DRY-RUN mode (no filesystem changes, no sudo/pacman)."
    end

    if not test -f "$packages_file"
        echo "[error] Missing packages file: $packages_file" >&2
        return 1
    end

    set -l packages (parse_packages "$packages_file")

    # Step 1: Package check and installation (official Arch repos only)
    if set -q _flag_skip_packages
        echo "[skip] Skipping package check and installation (--skip-packages)."
    else if set -q _flag_dry_run
        echo "[dry-run] Would check installed status via 'pacman -Q' for packages: $packages"
        echo "[dry-run] Would install any missing packages via: sudo pacman -S --needed <missing>"
    else
        if not command -q pacman
            echo "[error] 'pacman' not found in PATH." >&2
            return 1
        end

        set -l missing_pkgs
        for pkg in $packages
            if not pacman -Q -- "$pkg" >/dev/null 2>&1
                set -a missing_pkgs "$pkg"
            end
        end

        if test (count $missing_pkgs) -gt 0
            echo "[pacman] Missing packages: $missing_pkgs"
            echo "[pacman] Running: sudo pacman -S --needed $missing_pkgs"
            if not sudo pacman -S --needed $missing_pkgs
                echo "[error] pacman failed to install missing packages." >&2
                echo "[hint] If the local sync database is stale, run 'sudo pacman -Syu' first and then re-run install.fish." >&2
                return 1
            end
            echo "[ok] Packages installed successfully."
        else
            echo "[ok] All packages in packages.txt are already installed."
        end
    end

    # Step 2: Discover Stow modules and inspect real deployable files (skip .gitkeep)
    set -l modules
    for entry in (find "$repo_root" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)
        set -a modules (basename "$entry")
    end

    set -l populated_modules
    set -l conflict_paths
    set -l conflict_types

    for mod in $modules
        set -l mod_dir "$repo_root/$mod"
        set -l deploy_files (find "$mod_dir" -mindepth 1 \( -type f -o -type l \) ! -name '.gitkeep' | sort)

        if test (count $deploy_files) -eq 0
            echo "[skip] Module '$mod' has no deployable files (.gitkeep only); leaving targets untouched."
            continue
        end

        set -a populated_modules "$mod"
        echo "[scan] Inspecting Stow targets for populated module '$mod'..."

        for src in $deploy_files
            set -l rel_path (string replace -- "$mod_dir/" "" "$src")
            set -l parts (string split '/' -- "$rel_path")
            set -l num_parts (count $parts)
            set -l blocked false

            if test $num_parts -gt 1
                set -l acc_rel ""
                for idx in (seq 1 (math "$num_parts - 1"))
                    if test -z "$acc_rel"
                        set acc_rel "$parts[$idx]"
                    else
                        set acc_rel "$acc_rel/$parts[$idx]"
                    end
                    set -l anc "$HOME/$acc_rel"

                    if is_under_displaced "$anc" $conflict_paths
                        set blocked true
                        break
                    end

                    if test -L "$anc"
                        if not is_rice_symlink "$anc" "$repo_root"
                            set -a conflict_paths "$anc"
                            set -a conflict_types "symlink"
                            set blocked true
                            break
                        end
                    else if test -e "$anc"; and not test -d "$anc"
                        set -a conflict_paths "$anc"
                        set -a conflict_types "file"
                        set blocked true
                        break
                    else if test -d "$anc"
                        # Displace pre-existing ~/.config/<app> dirs when deploying real files
                        # for that app, unless already managed by symlinks into this repo.
                        if string match -rq '^\.config/[^/]+$' -- "$acc_rel"
                            set -l has_contents (find "$anc" -mindepth 1 -print -quit 2>/dev/null)
                            if test -n "$has_contents"; and not dir_has_rice_links "$anc" "$repo_root"
                                set -a conflict_paths "$anc"
                                set -a conflict_types "dir"
                                set blocked true
                                break
                            end
                        end
                    end
                end
            end

            if test "$blocked" = true
                continue
            end

            set -l target_path "$HOME/$rel_path"
            if is_under_displaced "$target_path" $conflict_paths
                continue
            end

            if test -L "$target_path"
                if not is_rice_symlink "$target_path" "$repo_root"
                    set -a conflict_paths "$target_path"
                    set -a conflict_types "symlink"
                end
            else if test -d "$target_path"
                set -a conflict_paths "$target_path"
                set -a conflict_types "dir"
            else if test -e "$target_path"
                set -a conflict_paths "$target_path"
                set -a conflict_types "file"
            end
        end
    end

    # Step 3: Back up conflicting targets safely with manifest.tsv
    set -l backup_root "$HOME/.local/state/rice/backups"
    set -l timestamp (date +%Y%m%d-%H%M%S)
    set -l backup_dir "$backup_root/$timestamp"
    set -l suffix 1
    while test -e "$backup_dir"
        set backup_dir "$backup_root/$timestamp-$suffix"
        set suffix (math "$suffix + 1")
    end

    if test (count $conflict_paths) -gt 0
        echo "[backup] Found "(count $conflict_paths)" conflict(s) to preserve."
        if set -q _flag_dry_run
            echo "[dry-run] Would create backup directory: $backup_dir"
            echo "[dry-run] Would write manifest: $backup_dir/manifest.tsv"
            for i in (seq (count $conflict_paths))
                set -l orig_path $conflict_paths[$i]
                set -l entry_type $conflict_types[$i]
                if test "$entry_type" = "symlink"
                    set -l link_target (readlink -- "$orig_path")
                    echo "[dry-run] Would record symlink '$orig_path' -> '$link_target' and unlink via: rm -- $orig_path"
                else
                    set -l copy_path (backup_copy_path_for "$orig_path" "$backup_dir")
                    echo "[dry-run] Would move $entry_type '$orig_path' -> '$copy_path'"
                end
            end
        else
            mkdir -p -- "$backup_dir"; or return 1
            set -l manifest_path "$backup_dir/manifest.tsv"
            printf "original_path\tentry_type\ttarget_or_backup\n" > "$manifest_path"; or return 1

            for i in (seq (count $conflict_paths))
                set -l orig_path $conflict_paths[$i]
                set -l entry_type $conflict_types[$i]
                if test "$entry_type" = "symlink"
                    set -l link_target (readlink -- "$orig_path")
                    printf "%s\tsymlink\t%s\n" "$orig_path" "$link_target" >> "$manifest_path"; or return 1
                    rm -- "$orig_path"; or return 1
                    echo "[backup] Unlinked symlink: $orig_path (was -> $link_target)"
                else
                    set -l copy_path (backup_copy_path_for "$orig_path" "$backup_dir")
                    mkdir -p -- (dirname "$copy_path"); or return 1
                    mv -- "$orig_path" "$copy_path"; or return 1
                    printf "%s\t%s\t%s\n" "$orig_path" "$entry_type" "$copy_path" >> "$manifest_path"; or return 1
                    echo "[backup] Moved $entry_type: $orig_path -> $copy_path"
                end
            end
            echo "[backup] Saved manifest: $manifest_path"
        end
    else
        echo "[ok] No Stow target conflicts detected."
    end

    # Step 4: Stow populated modules
    if test (count $populated_modules) -eq 0
        echo "[info] No populated modules to stow yet (Phase 1 scaffold only)."
    else if set -q _flag_dry_run
        for mod in $populated_modules
            echo "[dry-run] Would run: stow --no-folding --restow --ignore='\.gitkeep' -d $repo_root -t $HOME $mod"
        end
    else
        if not command -q stow
            echo "[error] 'stow' is not installed. Cannot deploy modules." >&2
            return 1
        end
        for mod in $populated_modules
            echo "[stow] Stowing module: $mod"
            if not stow --no-folding --restow --ignore='\.gitkeep' -d "$repo_root" -t "$HOME" "$mod"
                echo "[error] stow failed for module '$mod'. Use rollback.fish to restore backups if needed." >&2
                return 1
            end
        end
    end

    # Step 5: Ensure *.fish files in ~/.local/bin/ are executable
    set -l local_bin "$HOME/.local/bin"
    if test -d "$local_bin"
        for fish_script in (find "$local_bin" -maxdepth 1 -name '*.fish' 2>/dev/null | sort)
            if test -f "$fish_script"; and not test -x "$fish_script"
                if set -q _flag_dry_run
                    echo "[dry-run] Would run: chmod +x -- $fish_script"
                else
                    chmod +x -- "$fish_script"; or return 1
                    echo "[chmod] Marked executable: $fish_script"
                end
            end
        end
    end

    # Step 6: Create runtime/cache directories if missing
    for runtime_dir in "$HOME/.cache/rice" "$HOME/.local/state/rice"
        if test -d "$runtime_dir"
            echo "[ok] Runtime directory exists: $runtime_dir"
        else if set -q _flag_dry_run
            echo "[dry-run] Would create directory: $runtime_dir"
        else
            mkdir -p -- "$runtime_dir"; or return 1
            echo "[mkdir] Created directory: $runtime_dir"
        end
    end

    # Step 7: Verification summary
    echo ""
    echo "=== Verification Summary ==="
    echo "Core binaries from packages.txt:"
    for pkg in $packages
        if check_binary_present "$pkg"
            echo "  [ok]      $pkg"
        else
            echo "  [missing] $pkg"
        end
    end

    echo "Optional external tools:"
    if command -q ani-cli
        echo "  [ok]      ani-cli"
    else
        echo "  [missing] ani-cli (optional, not managed by pacman)"
    end

    echo "Hyprland Lua entrypoint:"
    if test -e "$HOME/.config/hypr/hyprland.lua"; or test -L "$HOME/.config/hypr/hyprland.lua"
        echo "  [ok]      ~/.config/hypr/hyprland.lua is present"
    else if test -e "$repo_root/hypr/.config/hypr/hyprland.lua"
        echo "  [pending] hypr/.config/hypr/hyprland.lua exists in repo (pending deploy)"
    else
        echo "  [info]    hyprland.lua not present yet (expected in Phase 2)"
    end

    echo "Existing Glyph state check:"
    if test -e "$HOME/.local/share/glyph"; or test -L "$HOME/.local/share/glyph"
        echo "  [ok]      ~/.local/share/glyph is present and untouched"
    else
        echo "  [info]    ~/.local/share/glyph not present on this system"
    end

    return 0
end

main $argv
exit $status
