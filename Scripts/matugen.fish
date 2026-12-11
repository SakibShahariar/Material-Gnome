#!/usr/bin/env -S fish --no-config

# ======================
# ⚙️ CONFIG
# ======================
set wallpaper_dir "/mnt/Storage/Wallpapers"

# Nerd Font icons (built with printf -- fish echo -e has no \u escapes)
set -g IC_IMAGE (printf '\uf03e')   # image
set -g IC_WARN  (printf '\uf071')   # warning triangle
set -g IC_FLAG  (printf '\uf11d')   # flag-checkered

# Truecolor (24-bit) ANSI prefix + reset for icon glyphs, pulled from the
# last matugen scheme's primary. Falls back to neutral gray if unavailable.
set -g IC_RESET "\033[0m"
set -g IC_ACC ""
set -l css_file ~/.config/matugen/matugen-colors.css
if test -f "$css_file"
    set -l m (string match -r -- '--primary_rgb:\s*([0-9]+)\s+([0-9]+)\s+([0-9]+)' (grep -m1 -- '--primary_rgb' "$css_file"))
    if test (count $m) -eq 4
        set -g IC_ACC "\033[38;2;$m[2];$m[3];$m[4]m"
    end
end
test -n "$IC_ACC"; or set -g IC_ACC "\033[38;2;120;120;128m"

# ======================
# 🧰 NATIVE PIPELINE FUNCTIONS
# ======================
function load_wallpapers
    find -L "$wallpaper_dir" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' \)
end

function run_apply_wallpaper -a img_path
    set -l filename (path basename "$img_path")
    cp "$img_path" ~/.config/background.jpg; or return 1

    # URI-encode the path: raw "file://$path" breaks on spaces, quotes and
    # non-ASCII names (e.g. "Mad Max Fury Road.jpg"). Fish's url escape is
    # byte-identical to pathlib.as_uri() and avoids a ~0.11s python startup.
    set -l img_uri "file://"(string escape --style=url -- "$img_path")
    gsettings set org.gnome.desktop.background picture-uri "$img_uri"; or return 1
    gsettings set org.gnome.desktop.background picture-uri-dark "$img_uri"; or return 1
    
    echo -e "$IC_ACC$IC_IMAGE$IC_RESET Wallpaper set to: $filename"
end

# Fire a helper script in the background.
function run_bg_timed -a name script
    bash $script &>/dev/null &
end

function run_folder_icons
    set -l script_dir (path dirname (status --current-filename))
    set -g FOLDER_ICONS_PID ""
    set -l theme (gsettings get org.gnome.desktop.interface icon-theme | tr -d "'")
    switch $theme
        case Material-Grad
            bash $script_dir/grad_icon.sh &>/dev/null &
        case Material-Solo '*'
            bash $script_dir/folder_icon.sh &>/dev/null &
    end
    set -g FOLDER_ICONS_PID $last_pid
end

function run_cursor_icons
    set -l script_dir (path dirname (status --current-filename))
    run_bg_timed "Cursor Icons" $script_dir/cursor_matugen.sh
end

# Read all colors from matugen-colors.css once into $MC_<role> variables.
function load_matugen_colors
    set -l file ~/.config/matugen/matugen-colors.css
    test -f $file; or return 1

    while read -l line
        set -l m (string match -r -- '^\s*--([a-zA-Z0-9_]+):\s*([^;]+);' $line)
        test (count $m) -ge 3; or continue
        set -g "MC_$m[2]" (string trim $m[3])
    end < $file
end

# Build `r, g, b` from a MC_<name>_rgb like `17 19 24`.
function mc_rgb -a name
    set -l k "MC_$name"_rgb
    eval "set -l v \$$k"
    string split ' ' $v | string join ', '
end

# Build `rgba(r, g, b, alpha)` from a MC role.
function mc_rgba -a name alpha
    echo "rgba("(mc_rgb $name)", $alpha)"
end

function run_gnome_settings
    load_matugen_colors; or return

    # The writes are independent. Background them all and wait only on these
    # PIDs so we pay one dconf startup instead of eight serial forks.
    set -l pids

    # --- O-Tiling ---
    set -l color (mc_rgba primary 0.5)
    if test -n "$color"
        dconf write /org/gnome/shell/extensions/o-tiling/hint-color-rgba "'$color'" &
        set pids $pids $last_pid
    end

    # --- Clock (lockscreen) ---
    dconf write /org/gnome/shell/extensions/customize-clock-on-lockscreen/time-font-color "'"(mc_rgba primary 1)"'" &
    set pids $pids $last_pid
    dconf write /org/gnome/shell/extensions/customize-clock-on-lockscreen/date-font-color "'"(mc_rgba on_surface_variant 1)"'" &
    set pids $pids $last_pid
    dconf write /org/gnome/shell/extensions/customize-clock-on-lockscreen/command-output-font-color "'"(mc_rgba secondary 1)"'" &
    set pids $pids $last_pid
    dconf write /org/gnome/shell/extensions/customize-clock-on-lockscreen/hint-font-color "'"(mc_rgba surface_variant 1)"'" &
    set pids $pids $last_pid

    # --- Eye pointer trail ---
    dconf write /org/gnome/shell/extensions/eye-extended/water-ripple-color "'"(mc_rgba primary 1)"'" &
    set pids $pids $last_pid

    wait $pids

    # --- Accent chooser ---
    set -l primary "$MC_primary"
    if test -n "$primary"
        set -l clean_bg (string replace -a "'" "" "$primary")
        bash ~/Scripts/choose-accent.sh "$clean_bg" &>/dev/null &
    end
    # Explicit success: string replace above returns 1 on no match.
    return 0
end

function run_sync_darkreader
    set -l DB "$HOME/.zen/xm5pwzyv.test/storage-sync-v2.sqlite"

    if test -f $DB
        load_matugen_colors; or return
        set -l BG "$MC_background"
        set -l FG "$MC_primary"

        if test -n "$BG"; and test -n "$FG"
            sqlite3 $DB "
            UPDATE storage_sync_data
            SET data = json_set(
                data,
                '\$.theme.darkSchemeBackgroundColor', '$BG',
                '\$.theme.darkSchemeTextColor', '$FG',
                '\$.theme.scrollbarColor', '$FG'
            )
            WHERE ext_id = 'addon@darkreader.org';
            " &>/dev/null
        end
    end
end

function run_sync_zen_boost
    set -l script_dir (path dirname (status --current-filename))

    if test -f "$script_dir/update-boost.js"
        node "$script_dir/update-boost.js" &>/dev/null
    else
        echo "⚠️ update-boost.js not found in script directory"
    end
end

# ======================
# 🎛️ MAIN MENU
# ======================
# An optional first argument is an already-selected wallpaper path. Callers
# such as Wallmat's "Apply wallpaper + Matugen" use it to run this full
# pipeline without opening the interactive picker.
set -g wallpaper ""
if test (count $argv) -gt 0
    set -l provided "$argv[1]"
    if not test -f "$provided"
        echo -e "$IC_ACC$IC_WARN$IC_RESET Not a readable wallpaper: $provided"
        exit 3
    end
    set wallpaper (realpath "$provided")
end

set -l IC_POINTER (printf '\uf0a4')   # hand-point-right
set -l IC_FOLDER (printf '\uf07c')    # folder-open
set -l IC_DICE (printf '\uf522')      # dice
if test -z "$wallpaper"
    # Theme gum with the current matugen palette (the colours the terminal
    # theme was generated from) instead of gum's built-in purple defaults.
    load_matugen_colors
    set -l gum_primary $MC_primary
    test -n "$gum_primary"; or set gum_primary "#787880"
    set -l gum_on_primary $MC_on_primary
    test -n "$gum_on_primary"; or set gum_on_primary "#ffffff"
    set -l gum_on_surface $MC_on_surface
    test -n "$gum_on_surface"; or set gum_on_surface "#9a9a9e"

    # gum v2 styles the highlighted row with --cursor.*, not --selected.*
    set choice (gum choose --cursor "$IC_POINTER" --header "Pick your vibe" \
        --cursor.background "$gum_primary" \
        --cursor.foreground "$gum_on_primary" \
        --header.foreground "$gum_primary" \
        --item.foreground "$gum_on_surface" \
        "$IC_FOLDER Pick Wallpaper" "$IC_DICE Random Wallpaper")
    set -l gum_status $status
    if test $gum_status -ne 0 -o -z "$choice"
        echo -e "$IC_ACC$IC_WARN$IC_RESET Wallpaper selection cancelled. Exiting."
        exit 2
    end

    switch $choice
        case "$IC_FOLDER Pick Wallpaper"
            # Shipped wallpicker.py prints the chosen path on stdout and
            # nothing when cancelled, so an empty result means cancelled.
            set -l script_dir (path dirname (status --current-filename))
            set wallpaper (python3 "$script_dir/wallpicker.py" "$wallpaper_dir" 2>/dev/null | string trim)
            if test -z "$wallpaper"
                echo -e "$IC_ACC$IC_WARN$IC_RESET Wallpaper selection cancelled. Exiting."
                exit 2
            end

        case "$IC_DICE Random Wallpaper"
            set -l wallpaper_paths (load_wallpapers)
            if test (count $wallpaper_paths) -gt 0
                set wallpaper (random choice $wallpaper_paths)
            end
    end
end

if test -z "$wallpaper"
    echo -e "$IC_ACC$IC_WARN$IC_RESET No wallpaper selected or folder is empty. Exiting."
    exit 1
end

# ======================
# 🚀 EXECUTION PIPELINE
# ======================
set pipeline_start (date +%s%3N)

# Detect current system mode
set raw_scheme (gsettings get org.gnome.desktop.interface color-scheme)
if string match -q "*prefer-dark*" $raw_scheme
    set -g mode "dark"
else
    set -g mode "light"
end

# 1. Apply wallpaper in the foreground so a cp/gsettings failure can abort
# the pipeline (fish's `wait` does not propagate a background job's status).
run_apply_wallpaper "$wallpaper"
set -l wallpaper_status $status
if test $wallpaper_status -ne 0
    echo -e "$IC_ACC$IC_WARN$IC_RESET Applying wallpaper failed (exit $wallpaper_status) — aborting."
    exit $wallpaper_status
end

# 2. Run Matugen Theme Generation. Per-wallpaper scheme overrides live in
# wallpaper_schemes.json (keys are paths relative to $wallpaper_dir, or the
# absolute path for wallpapers outside it); unmapped wallpapers use
# scheme-smart. Unknown schemes are ignored with a warning.
set -l scheme_map "$HOME/.config/matugen/wallpaper_schemes.json"
set -l scheme_key "$wallpaper"
set -l dir_prefix "$wallpaper_dir/"
if test (string sub -s 1 -l (string length "$dir_prefix") -- "$wallpaper") = "$dir_prefix"
    set scheme_key (string sub -s (math (string length "$dir_prefix") + 1) -- "$wallpaper")
end
set -l scheme "scheme-smart"
if test -f "$scheme_map"
    set -l mapped (jq -r --arg k "$scheme_key" '.[$k] // empty' "$scheme_map" 2>/dev/null)
    if test $status -ne 0
        echo -e "$IC_ACC$IC_WARN$IC_RESET Ignoring unreadable scheme map: $scheme_map"
    else if test -n "$mapped"
        switch $mapped
            case scheme-content scheme-expressive scheme-fidelity scheme-fruit-salad scheme-monochrome scheme-neutral scheme-rainbow scheme-tonal-spot scheme-vibrant scheme-smart
                set scheme $mapped
                echo -e "$IC_ACC$IC_IMAGE$IC_RESET Using $scheme for this wallpaper (wallpaper_schemes.json)"
            case '*'
                echo -e "$IC_ACC$IC_WARN$IC_RESET Unknown scheme '$mapped' for $scheme_key in wallpaper_schemes.json — using $scheme"
        end
    end
end

# MATUGEN_SCHEME (used by try-schemes.fish) overrides the map for one run.
if set -q MATUGEN_SCHEME; and test -n "$MATUGEN_SCHEME"
    switch $MATUGEN_SCHEME
        case scheme-content scheme-expressive scheme-fidelity scheme-fruit-salad scheme-monochrome scheme-neutral scheme-rainbow scheme-tonal-spot scheme-vibrant scheme-smart
            set scheme $MATUGEN_SCHEME
        case '*'
            echo -e "$IC_ACC$IC_WARN$IC_RESET Ignoring unknown scheme '$MATUGEN_SCHEME' in \$MATUGEN_SCHEME — using $scheme"
    end
end

matugen image "$wallpaper" --type $scheme --mode $mode
set -l matugen_status $status
if test $matugen_status -ne 0
    echo -e "$IC_ACC$IC_WARN$IC_RESET Matugen failed (exit $matugen_status) — aborting before applying stale colors."
    exit $matugen_status
end
# Templates just rewritten — reload apps in parallel
run_bg_timed "App Reloads" ~/.config/matugen/post-hook-scripts/reload-apps.sh

# 3. Trigger all independent background sync/icon hooks concurrently
run_folder_icons
run_cursor_icons
run_sync_zen_boost &
run_sync_darkreader &

# Run core GNOME settings
run_gnome_settings
set -l gnome_status $status
if test $gnome_status -ne 0
    echo -e "$IC_ACC$IC_WARN$IC_RESET GNOME settings failed (exit $gnome_status) — aborting."
    exit $gnome_status
end

# 4. Final layout hook. The folder-icon recolor runs in parallel and is not
# waited on; verified over 10 wallpaper changes that the shell reload picks up
# the final icon colors.
bash "$HOME/.config/matugen/post-hook-scripts/reload-shell-theme.sh"
set -l reload_status $status
if test $reload_status -ne 0
    echo -e "$IC_ACC$IC_WARN$IC_RESET Shell theme reload failed (exit $reload_status)."
    exit $reload_status
end

echo "Applied theme for: $mode"

set pipeline_end (date +%s%3N)
set total_ms (math "$pipeline_end - $pipeline_start")
set total_sec (math -s2 "$total_ms / 1000")

echo -e "\n$IC_ACC$IC_FLAG$IC_RESET \033[1;36m[TOTAL PIPELINE TIME]\033[0m: \033[1;32m\"$total_sec\"s\033[0m (\"$total_ms\"ms)"
