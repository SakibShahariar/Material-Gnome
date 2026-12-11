#!/usr/bin/env bash
# Fire every independent app reload concurrently after matugen renders
# templates. Each job is backgrounded; we wait for all of them so callers
# can report a real total duration.

jobs=()

# --- terminal / TUI reloads (signal-based, cheap) ---
pkill -USR2 btop || true &
jobs+=("$!")
pkill -USR1 cava || true &
jobs+=("$!")
pkill -USR1 clock-rs || true &
jobs+=("$!")

# --- fish colors trigger (universal var) ---
fish -c 'set -U MATUGEN_RELOAD_TRIGGER (date +%s)' &
jobs+=("$!")

# --- GTK3 theme re-apply ---
bash -c 'gsettings set org.gnome.desktop.interface gtk-theme ""; gsettings set org.gnome.desktop.interface gtk-theme "Material-Gnome"' &
jobs+=("$!")

# --- GTK4 theme reload (a11y high-contrast toggle) ---
"$HOME/.config/matugen/post-hook-scripts/gtk-themes-reload.sh" &
jobs+=("$!")

# --- kitty reload ---
kitty +kitten themes --reload-in=all Matugen &
jobs+=("$!")

# --- opencode theme: rebuild chromatic scales from current matugen roles
#     (primary-relative hues), then SIGUSR2 the TUIs so they re-read the
#     theme file live. Targeted at TUI processes only, never the service. ---
(
  python3 "$HOME/.config/matugen/post-hook-scripts/patch-opencode-theme.py" &>/dev/null
  for pid in $(pgrep -x opencode); do
    if ! tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null | grep -qE 'serve|mini'; then
      kill -USR2 "$pid" 2>/dev/null || true
    fi
  done
) &
jobs+=("$!")

# --- mpv / uosc: re-read script-opts/uosc.conf after Matugen rewrote it ---
(
  if [ -S /tmp/mpv.sock ]; then
    printf '%s\n' '{"command":["script-message-to","uosc","reload-options"]}' | timeout 2 socat - UNIX-CONNECT:/tmp/mpv.sock >/dev/null 2>&1 || true
  fi
) &
jobs+=("$!")

wait "${jobs[@]}"