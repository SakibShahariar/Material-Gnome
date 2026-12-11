#!/usr/bin/env -S fish --no-config

# Try every matugen scheme on one wallpaper, one by one, previewing each
# with the full matugen.fish pipeline, and save the kept scheme to
# wallpaper_schemes.json.
#
# Usage:
#   try-schemes.fish <wallpaper>   # session for this wallpaper
#   try-schemes.fish               # next unmapped wallpaper in $wallpaper_dir
#   try-schemes.fish --random      # random unmapped wallpaper
#
# Stopping without keeping a scheme re-runs the pipeline with the
# originally effective scheme, restoring the previous theme.

set wallpaper_dir "/mnt/Storage/Wallpapers"
set scheme_map "$HOME/.config/matugen/wallpaper_schemes.json"
set script_dir (path dirname (status --current-filename))
set matugen_script "$script_dir/matugen.fish"

# Nerd Font icons (built with printf -- fish echo -e has no \u escapes)
set -g IC_IMAGE (printf '\uf03e')   # image
set -g IC_WARN  (printf '\uf071')   # warning triangle
set -g IC_FLAG  (printf '\uf11d')   # flag-checkered
set -g IC_POINTER (printf '\uf0a4') # hand-point-right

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

# Same allowlist/order as `matugen image --type`.
set -l all_schemes scheme-content scheme-expressive scheme-fidelity scheme-fruit-salad scheme-monochrome scheme-neutral scheme-rainbow scheme-tonal-spot scheme-vibrant scheme-smart

for cmd in gum jq
    if not command -q $cmd
        echo -e "$IC_ACC$IC_WARN$IC_RESET Missing dependency: $cmd"
        exit 1
    end
end
if not test -f "$matugen_script"
    echo -e "$IC_ACC$IC_WARN$IC_RESET matugen.fish not found next to this script: $matugen_script"
    exit 1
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

# Refresh the gum palette globals from the just-applied scheme.
function refresh_gum_colors
    load_matugen_colors
    set -g GUM_PRIMARY $MC_primary
    test -n "$GUM_PRIMARY"; or set -g GUM_PRIMARY "#787880"
    set -g GUM_ON_PRIMARY $MC_on_primary
    test -n "$GUM_ON_PRIMARY"; or set -g GUM_ON_PRIMARY "#ffffff"
    set -g GUM_ON_SURFACE $MC_on_surface
    test -n "$GUM_ON_SURFACE"; or set -g GUM_ON_SURFACE "#9a9a9e"
end

# Map key for a wallpaper: relative to $wallpaper_dir, else absolute path.
function scheme_key_for -a wall
    set -l prefix "$wallpaper_dir/"
    if test (string sub -s 1 -l (string length "$prefix") -- "$wall") = "$prefix"
        string sub -s (math (string length "$prefix") + 1) -- "$wall"
    else
        echo "$wall"
    end
end

function mapped_scheme_for -a key
    test -f "$scheme_map"; or return 0
    jq -r --arg k "$key" '.[$k] // empty' "$scheme_map" 2>/dev/null
end

function save_scheme -a key scheme
    mkdir -p (path dirname "$scheme_map")
    test -f "$scheme_map"; or echo "{}" > "$scheme_map"
    set -l tmp "$scheme_map.tmp"
    if jq --arg k "$key" --arg v "$scheme" '.[$k] = $v' "$scheme_map" > "$tmp"
        mv "$tmp" "$scheme_map"
        return 0
    end
    rm -f "$tmp"
    return 1
end

# Wallpapers in $wallpaper_dir with no entry in the scheme map.
function unmapped_wallpapers
    set -l walls (find -L "$wallpaper_dir" -type f \( -iname '*.jpg' -o -iname '*.png' -o -iname '*.jpeg' \) 2>/dev/null | sort)
    test (count $walls) -gt 0; or return 0
    set -l mapped_keys
    if test -f "$scheme_map"
        set mapped_keys (jq -r 'keys[]' "$scheme_map" 2>/dev/null)
    end
    for wall in $walls
        set -l key (scheme_key_for "$wall")
        set -l idx (contains --index -- "$key" $mapped_keys)
        test -z "$idx"; and echo "$wall"
    end
end

# Restore-on-exit guard: if the session ends without keeping a scheme
# (Stop choice, gum cancel, Ctrl-C, pipeline failure), re-apply the
# originally effective scheme so no trial theme is left behind.
set -g SESSION_ACTIVE 0
set -g SESSION_SAVED 0
set -g RESTORE_SCHEME ""
set -g SESSION_WALL ""
function _restore_on_exit --on-event fish_exit
    if test "$SESSION_ACTIVE" = 1; and test "$SESSION_SAVED" = 0
        echo -e "$IC_ACC$IC_IMAGE$IC_RESET Restoring $RESTORE_SCHEME for this wallpaper..."
        env MATUGEN_SCHEME=$RESTORE_SCHEME fish "$matugen_script" "$SESSION_WALL" >/dev/null 2>&1
    end
end

# --- Resolve the wallpaper for this session ---
set -l arg1 ""
if test (count $argv) -gt 0
    set arg1 "$argv[1]"
end

set wall ""
if test -z "$arg1"
    set -l pool (unmapped_wallpapers)
    if test (count $pool) -eq 0
        echo -e "$IC_ACC$IC_FLAG$IC_RESET Every wallpaper in $wallpaper_dir already has a scheme. Nothing to try."
        exit 0
    end
    set wall "$pool[1]"
else if test "$arg1" = "--random"
    set -l pool (unmapped_wallpapers)
    if test (count $pool) -eq 0
        echo -e "$IC_ACC$IC_FLAG$IC_RESET Every wallpaper in $wallpaper_dir already has a scheme. Nothing to try."
        exit 0
    end
    set wall (random choice $pool)
else if string match -q -- '-*' "$arg1"
    echo "Usage: try-schemes.fish [wallpaper|--random]"
    exit 2
else
    set wall "$arg1"
end

if not test -f "$wall"
    echo -e "$IC_ACC$IC_WARN$IC_RESET Not a readable wallpaper: $wall"
    exit 3
end
set wall (realpath "$wall")

# --- Current effective scheme (map entry if valid, else scheme-smart) ---
set -l key (scheme_key_for "$wall")
set -l original "scheme-smart"
set -l mapped (mapped_scheme_for "$key")
if test -n "$mapped"
    switch $mapped
        case scheme-content scheme-expressive scheme-fidelity scheme-fruit-salad scheme-monochrome scheme-neutral scheme-rainbow scheme-tonal-spot scheme-vibrant scheme-smart
            set original "$mapped"
        case '*'
            echo -e "$IC_ACC$IC_WARN$IC_RESET Ignoring unknown scheme '$mapped' in wallpaper_schemes.json — treating as unmapped."
    end
end

set -g RESTORE_SCHEME "$original"
set -g SESSION_WALL "$wall"
set -g SESSION_ACTIVE 1

echo -e "$IC_ACC$IC_IMAGE$IC_RESET Trying schemes for: $wall"
echo -e "$IC_ACC$IC_IMAGE$IC_RESET Currently effective: $original"

# Trial order: current scheme first, then the rest in allowlist order.
set -l trial_order $original
for s in $all_schemes
    if test "$s" != "$original"
        set -a trial_order $s
    end
end

set -l kept ""
set -l idx 0
for scheme in $trial_order
    set idx (math $idx + 1)
    echo -e "\n$IC_ACC$IC_IMAGE$IC_RESET Trying $scheme ($idx/"(count $trial_order)")..."
    env MATUGEN_SCHEME=$scheme fish "$matugen_script" "$wall"
    set -l pipe_status $status
    if test $pipe_status -ne 0
        echo -e "$IC_ACC$IC_WARN$IC_RESET Pipeline failed for $scheme (exit $pipe_status) — aborting session."
        exit $pipe_status
    end

    refresh_gum_colors
    set choice (gum choose --cursor "$IC_POINTER" --header "Scheme $scheme applied — keep it?" \
        --cursor.background "$GUM_PRIMARY" \
        --cursor.foreground "$GUM_ON_PRIMARY" \
        --header.foreground "$GUM_PRIMARY" \
        --item.foreground "$GUM_ON_SURFACE" \
        "Next scheme" "Keep this scheme" "Stop without saving")
    set -l gum_status $status
    if test $gum_status -ne 0 -o -z "$choice"
        echo -e "$IC_ACC$IC_WARN$IC_RESET Selection cancelled — stopping session."
        exit 0
    end

    switch $choice
        case "Keep this scheme"
            set kept "$scheme"
            break
        case "Stop without saving"
            echo -e "$IC_ACC$IC_FLAG$IC_RESET Stopping without saving."
            exit 0
    end
end

if test -z "$kept"
    refresh_gum_colors
    set choice (gum choose --cursor "$IC_POINTER" --header "No scheme kept — what now?" \
        --cursor.background "$GUM_PRIMARY" \
        --cursor.foreground "$GUM_ON_PRIMARY" \
        --header.foreground "$GUM_PRIMARY" \
        --item.foreground "$GUM_ON_SURFACE" \
        "Keep last tried scheme ($scheme)" "Restore $original" "Decide later (don't save)")
    set -l gum_status $status
    if test $gum_status -ne 0 -o -z "$choice"
        echo -e "$IC_ACC$IC_WARN$IC_RESET Selection cancelled — restoring $original."
        exit 0
    end
    switch $choice
        case "Keep last tried scheme ($scheme)"
            set kept "$scheme"
        case "Decide later (don't save)"
            set -g SESSION_ACTIVE 0
            echo -e "$IC_ACC$IC_FLAG$IC_RESET Left $scheme applied without saving. Re-run matugen.fish to restore $original."
            exit 0
        case '*'
            echo -e "$IC_ACC$IC_FLAG$IC_RESET Restoring $original."
            exit 0
    end
end

# Kept: the theme is already live from the trial — just persist the choice.
set -g SESSION_SAVED 1
if save_scheme "$key" "$kept"
    echo -e "$IC_ACC$IC_FLAG$IC_RESET Saved: $key -> $kept in wallpaper_schemes.json"
    exit 0
else
    echo -e "$IC_ACC$IC_WARN$IC_RESET Could not save $key -> $kept (is $scheme_map valid JSON?). Theme left applied but not saved."
    exit 1
end
