#!/usr/bin/env fish
# Idempotent rollback script for the modular Wayland / Hyprland 0.57+ Lua rice.

function print_usage
    echo "Usage: rollback.fish [--dry-run] [--backup <path>] [-h|--help]"
    echo ""
    echo "Options:"
    echo "  --dry-run        Print every planned action without mutating the system."
    echo "  --backup <path>  Restore from a specific backup directory or manifest.tsv"
    echo "                   (defaults to latest timestamped backup in ~/.local/state/rice/backups/)."
    echo "  -h, --help       Show this help message."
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

function dir_only_has_rice_items --argument-names dir_path repo_root
    for entry in (find "$dir_path" -mindepth 1 2>/dev/null)
        if test -L "$entry"
            if not is_rice_symlink "$entry" "$repo_root"
                return 1
            end
        else if test -d "$entry"
            continue
        else
            return 1
        end
    end
    return 0
end

function clear_rice_target_for_restore --argument-names orig_path repo_root dry_run
    if test -L "$orig_path"
        if is_rice_symlink "$orig_path" "$repo_root"
            if test "$dry_run" = true
                echo "[dry-run] Would unlink rice symlink before restore: rm -- $orig_path"
            else
                rm -- "$orig_path"; or return 1
            end
            return 0
        else
            echo "[error] Refusing to overwrite unmanaged symlink at: $orig_path" >&2
            return 1
        end
    else if test -d "$orig_path"
        if dir_only_has_rice_items "$orig_path" "$repo_root"
            if test "$dry_run" = true
                echo "[dry-run] Would remove empty/rice-only directory before restore: $orig_path"
            else
                find "$orig_path" -depth -type d -empty -exec rmdir -- '{}' +
                if test -d "$orig_path"
                    echo "[error] Directory is still non-empty after cleanup: $orig_path" >&2
                    return 1
                end
            end
            return 0
        else
            echo "[error] Refusing to overwrite non-empty unmanaged directory at: $orig_path" >&2
            return 1
        end
    else if test -e "$orig_path"
        echo "[error] Refusing to overwrite unmanaged file at: $orig_path" >&2
        return 1
    end
    return 0
end

function collect_leftover_rice_links --argument-names repo_root
    set -l search_roots
    set -l direct_checks

    # Target directories implied by repo modules
    for mod_dir in (find "$repo_root" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)
        if test -d "$mod_dir/.config"
            for app_dir in (find "$mod_dir/.config" -mindepth 1 -maxdepth 1 -type d 2>/dev/null)
                set -l app_name (basename "$app_dir")
                set -a direct_checks "$HOME/.config/$app_name"
                set -a search_roots "$HOME/.config/$app_name"
            end
        end
        for rel_file in (find "$mod_dir" -mindepth 1 \( -type f -o -type l \) ! -name '.gitkeep' 2>/dev/null)
            set -l rel (string replace -- "$mod_dir/" "" "$rel_file")
            set -a direct_checks "$HOME/$rel"
        end
    end

    set -a search_roots "$HOME/.local/bin" "$HOME/.local/share/applications"

    # Also include any additional targets from manifest.tsv passed as $argv[2..-1]
    if test (count $argv) -ge 2
        for extra_path in $argv[2..-1]
            set -a direct_checks "$extra_path"
            set -a search_roots "$extra_path"
        end
    end

    set -l candidates
    if test -d "$HOME/.config"
        for link in (find "$HOME/.config" -maxdepth 1 -type l 2>/dev/null)
            set -a candidates "$link"
        end
    end

    for p in $direct_checks
        if test -L "$p"
            set -a candidates "$p"
        end
    end

    for root in $search_roots
        if test -d "$root"; and not test -L "$root"
            if test "$root" = "$HOME/.local/bin"; or test "$root" = "$HOME/.local/share/applications"
                for link in (find "$root" -maxdepth 1 -type l 2>/dev/null)
                    set -a candidates "$link"
                end
            else
                for link in (find "$root" -type l 2>/dev/null)
                    set -a candidates "$link"
                end
            end
        end
    end

    set -l seen
    for c in $candidates
        if not contains -- "$c" $seen
            set -a seen "$c"
            if is_rice_symlink "$c" "$repo_root"
                echo "$c"
            end
        end
    end | sort
end

function restore_moved_entry --argument-names orig_path entry_type detail repo_root dry_run
    if test "$entry_type" = "dir"
        if not test -d "$detail"
            echo "[warn] Backup directory missing (already restored?): $detail" >&2
            return 1
        end
    else
        if not test -e "$detail"; and not test -L "$detail"
            echo "[warn] Backup file missing (already restored?): $detail" >&2
            return 1
        end
    end

    if not clear_rice_target_for_restore "$orig_path" "$repo_root" "$dry_run"
        return 1
    end

    set -l parent_dir (dirname "$orig_path")
    if test "$dry_run" = true
        echo "[dry-run] Would run: mkdir -p -- $parent_dir"
        echo "[dry-run] Would run: mv -- $detail $orig_path"
        return 0
    end

    mkdir -p -- "$parent_dir"; or return 1
    mv -- "$detail" "$orig_path"; or return 1
    echo "[restore] Restored $entry_type: $detail -> $orig_path"
    return 0
end

function main
    argparse 'h/help' 'dry-run' 'backup=' -- $argv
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

    set -l dry_run false
    if set -q _flag_dry_run
        set dry_run true
    end

    set -l script_path (realpath -- (status filename))
    set -l repo_root (dirname "$script_path")
    set -l backup_root "$HOME/.local/state/rice/backups"

    echo "[info] Repository root: $repo_root"
    if test "$dry_run" = true
        echo "[info] Running in DRY-RUN mode (no filesystem changes)."
    end

    # Step 1: Locate manifest.tsv (if requested or available)
    set -l manifest_path ""
    if set -q _flag_backup
        if test -d "$_flag_backup"
            set manifest_path "$_flag_backup/manifest.tsv"
        else
            set manifest_path "$_flag_backup"
        end
        if not test -f "$manifest_path"
            echo "[error] Backup manifest not found: $manifest_path" >&2
            return 1
        end
        echo "[info] Using specified backup manifest: $manifest_path"
    else if test -d "$backup_root"
        set -l available_manifests (find "$backup_root" -mindepth 2 -maxdepth 2 -name 'manifest.tsv' -type f 2>/dev/null | sort)
        if test (count $available_manifests) -gt 0
            set manifest_path $available_manifests[-1]
            echo "[info] Using latest backup manifest: $manifest_path"
        end
    end

    set -l orig_paths
    set -l entry_types
    set -l details

    if test -n "$manifest_path"
        while read -l raw_line
            set -l trimmed (string trim -- "$raw_line")
            if test -z "$trimmed"; or string match -q '#*' -- "$trimmed"
                continue
            end
            set -l cols (string split --max 2 \t -- "$raw_line")
            if test (count $cols) -lt 3
                continue
            end
            if test "$cols[1]" = "original_path"; and test "$cols[2]" = "entry_type"
                continue
            end
            set -a orig_paths "$cols[1]"
            set -a entry_types "$cols[2]"
            set -a details "$cols[3]"
        end < "$manifest_path"
    else
        echo "[info] No backup manifests found in $backup_root (will unstow and clean rice symlinks only)."
    end

    # Step 2: Unstow modules cleanly via stow -D
    set -l modules
    for entry in (find "$repo_root" -mindepth 1 -maxdepth 1 -type d ! -name '.*' | sort)
        set -a modules (basename "$entry")
    end

    set -l populated_modules
    for mod in $modules
        set -l deploy_files (find "$repo_root/$mod" -mindepth 1 \( -type f -o -type l \) ! -name '.gitkeep' 2>/dev/null)
        if test (count $deploy_files) -gt 0
            set -a populated_modules "$mod"
        end
    end

    if test (count $populated_modules) -eq 0
        echo "[info] No populated modules to unstow."
    else if test "$dry_run" = true
        for mod in $populated_modules
            echo "[dry-run] Would run: stow -D --ignore='\.gitkeep' -d $repo_root -t $HOME $mod"
        end
    else if command -q stow
        for mod in $populated_modules
            echo "[stow] Unstowing module: $mod"
            if not stow -D --ignore='\.gitkeep' -d "$repo_root" -t "$HOME" "$mod"
                echo "[warn] stow -D returned non-zero for '$mod'; continuing with symlink cleanup." >&2
            end
        end
    else
        echo "[warn] 'stow' not found in PATH; skipping stow -D and cleaning rice symlinks directly." >&2
    end

    # Step 3: Remove any leftover symlinks pointing into ~/rice (never rm -r)
    set -l leftover_links (collect_leftover_rice_links "$repo_root" $orig_paths)
    if test (count $leftover_links) -gt 0
        for link in $leftover_links
            if test "$dry_run" = true
                echo "[dry-run] Would unlink leftover rice symlink: rm -- $link"
            else
                rm -- "$link"; or return 1
                echo "[cleanup] Unlinked leftover rice symlink: $link"
            end
        end
    else
        echo "[ok] No leftover symlinks pointing into $repo_root found."
    end

    # Step 4: Restore backed-up symlinks, directories, and files from manifest.tsv
    set -l restore_errors 0
    if test (count $orig_paths) -gt 0
        for i in (seq (count $orig_paths))
            set -l orig_path $orig_paths[$i]
            set -l entry_type $entry_types[$i]
            set -l detail $details[$i]
            set -l parent_dir (dirname "$orig_path")

            switch "$entry_type"
                case symlink
                    if test -L "$orig_path"
                        set -l cur_target (readlink -- "$orig_path")
                        if test "$cur_target" = "$detail"
                            echo "[ok] Symlink already restored: $orig_path -> $detail"
                            continue
                        end
                    end

                    if not clear_rice_target_for_restore "$orig_path" "$repo_root" "$dry_run"
                        set restore_errors (math "$restore_errors + 1")
                        continue
                    end

                    if test "$dry_run" = true
                        echo "[dry-run] Would run: mkdir -p -- $parent_dir"
                        echo "[dry-run] Would run: ln -s -- $detail $orig_path"
                    else
                        mkdir -p -- "$parent_dir"; or begin
                            set restore_errors (math "$restore_errors + 1")
                            continue
                        end
                        ln -s -- "$detail" "$orig_path"; or begin
                            set restore_errors (math "$restore_errors + 1")
                            continue
                        end
                        echo "[restore] Restored symlink: $orig_path -> $detail"
                    end

                case dir file
                    if not restore_moved_entry "$orig_path" "$entry_type" "$detail" "$repo_root" "$dry_run"
                        set restore_errors (math "$restore_errors + 1")
                    end

                case '*'
                    echo "[warn] Unknown manifest entry_type '$entry_type' for '$orig_path'; skipping." >&2
                    set restore_errors (math "$restore_errors + 1")
            end
        end
    end

    # Step 5: Verification summary
    echo ""
    echo "=== Rollback Verification Summary ==="
    if test "$dry_run" = true
        echo "  [info] Dry-run completed (no filesystem changes were made)."
    else
        set -l remaining_links (collect_leftover_rice_links "$repo_root" $orig_paths)
        if test (count $remaining_links) -eq 0
            echo "  [ok]   No symlinks pointing into $repo_root remain."
        else
            echo "  [warn] Remaining rice symlinks detected:"
            for l in $remaining_links
                echo "         - $l"
            end
        end
    end

    if test (count $orig_paths) -gt 0
        echo "Manifest entries:"
        for i in (seq (count $orig_paths))
            set -l orig_path $orig_paths[$i]
            set -l entry_type $entry_types[$i]
            set -l detail $details[$i]
            if test "$dry_run" = true
                echo "  [plan] $entry_type: $orig_path"
            else
                switch "$entry_type"
                    case symlink
                        if test -L "$orig_path"; and test (readlink -- "$orig_path") = "$detail"
                            echo "  [ok]   symlink $orig_path -> $detail"
                        else
                            echo "  [fail] symlink $orig_path not pointing to $detail"
                        end
                    case dir
                        if test -d "$orig_path"; and not test -L "$orig_path"
                            echo "  [ok]   dir $orig_path"
                        else
                            echo "  [fail] dir $orig_path missing"
                        end
                    case file
                        if test -e "$orig_path"; and not test -d "$orig_path"
                            echo "  [ok]   file $orig_path"
                        else
                            echo "  [fail] file $orig_path missing"
                        end
                end
            end
        end
    end

    echo "Glyph / existing config status:"
    if test -e "$HOME/.local/share/glyph"; or test -L "$HOME/.local/share/glyph"
        echo "  [ok]   ~/.local/share/glyph exists"
    else
        echo "  [info] ~/.local/share/glyph not present"
    end

    for cfg_path in "$HOME/.config/hypr" "$HOME/.config/kitty" "$HOME/.config/quickshell" "$HOME/.config/foot"
        if test -L "$cfg_path"
            echo "  [link] $cfg_path -> "(readlink -- "$cfg_path")
        else if test -d "$cfg_path"
            echo "  [dir]  $cfg_path"
        else if test -e "$cfg_path"
            echo "  [file] $cfg_path"
        else
            echo "  [none] $cfg_path"
        end
    end

    if test $restore_errors -gt 0
        echo "[error] Rollback finished with $restore_errors error(s)." >&2
        return 1
    end
    return 0
end

main $argv
exit $status
