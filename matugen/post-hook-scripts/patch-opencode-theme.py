#!/usr/bin/env python3
"""Rebuild opencode matugen-theme chromatic scales relative to the current
Matugen roles in ~/.config/matugen/matugen-colors.css.

Template (native matugen) handles structure, neutrals (pure roles) and
natural hues, but its filters cannot express hues relative to primary
(no hue-shift filter; blend/harmonize Rgb args unreachable). This hook runs
after matugen renders the template and rewrites only the hue scales:

  hue offsets relative to primary hue (preserve tuned relationships):
    orange = primary + 0      yellow = tertiary (scheme-relative by design)
    red    = primary - 18     green  = primary + 81
    cyan   = primary + 161    blue   = primary + 194
    purple = primary + 258
  saturations = source-role HSL saturation x per-hue multiplier x step factor
  lightness   = fixed ladders (contrast guarantee on any wallpaper)

Run manually any time after a matugen render; reload-apps.sh runs it before
sending SIGUSR2 to the TUIs.
"""
import colorsys, json, os, re, sys

CSS_PATH = os.path.expanduser("~/.config/matugen/matugen-colors.css")
THEME_PATH = os.path.expanduser("~/.config/opencode/themes/matugen.json")

DARK_LADDER  = [0.80, 0.69, 0.59, 0.49, 0.40, 0.31, 0.23, 0.15, 0.08]
DARK_SATF    = [0.70, 0.90, 1.00, 1.00, 0.95, 0.90, 0.85, 0.80, 0.75]
LIGHT_LADDER = [0.22, 0.24, 0.34, 0.47, 0.62, 0.74, 0.85, 0.91, 0.95]
LIGHT_SATF   = [1.00, 1.00, 0.95, 0.85, 0.70, 0.55, 0.40, 0.28, 0.18]
SAT_MULT = {"red": 0.68, "orange": 0.78, "yellow": 0.72, "green": 0.45, "cyan": 0.50, "blue": 0.55, "purple": 0.48}
HUE_OFFSET = {"red": -18, "orange": 0, "green": 81, "cyan": 161, "blue": 194, "purple": 258}  # vs primary; yellow = tertiary


def hls_of(hexcol):
    r, g, b = (int(hexcol[i:i+2], 16) / 255 for i in (1, 3, 5))
    return colorsys.rgb_to_hls(r, g, b)


def hx(h_deg, sat_pct, light_pct):
    sat_pct = max(5.0, min(95.0, sat_pct))
    r, g, b = colorsys.hls_to_rgb((h_deg % 360) / 360, light_pct / 100, sat_pct / 100)
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def main():
    css = open(CSS_PATH).read()
    M = dict(re.findall(r"--([\w-]+):\s*(#[0-9a-fA-F]{6})", css))
    ph, _, ps = hls_of(M["primary"])
    ph_deg = ph * 360
    th_deg = hls_of(M["tertiary"])[0] * 360
    tertiary_sat = hls_of(M["tertiary"])[2] * 100

    hues = {}
    for name, off in HUE_OFFSET.items():
        hues[name] = (ph_deg + off) % 360
    hues["yellow"] = th_deg

    def _lum(hexcol):
        def f(v):
            v = v / 255
            return v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4
        r, g, b = (int(hexcol[i:i + 2], 16) for i in (1, 3, 5))
        return 0.2126 * f(r) + 0.7152 * f(g) + 0.0722 * f(b)

    def _contrast(a, b):
        l1, l2 = _lum(a), _lum(b)
        return (max(l1, l2) + 0.05) / (min(l1, l2) + 0.05)

    def scale(name, ladder, factors, bg, guard_steps, direction):
        role_sat = tertiary_sat if name == "yellow" else ps * 100
        out = {}
        for i in range(9):
            sat = role_sat * SAT_MULT[name] * factors[i]
            lt = ladder[i] * 100
            step = str((i + 1) * 100)
            col = hx(hues[name], sat, lt)
            if step in guard_steps:  # text-bearing steps: enforce >=4.6:1 vs bg
                for _ in range(30):
                    if _contrast(col, bg) >= 4.6:
                        break
                    lt = max(8.0, min(92.0, lt + direction * 2.0))
                    col = hx(hues[name], sat, lt)
            out[step] = col
        return out

    T = json.load(open(THEME_PATH))
    saved_light_red400 = T["light"]["hue"]["red"]["400"]  # template renders it as direct primary.light; preserve
    saved_light_purple200 = T["light"]["hue"]["purple"]["200"]  # same for purple-200
    saved_light_yellow200 = T["light"]["hue"]["yellow"]["200"]  # same for yellow-200
    dark_bg = T["dark"]["hue"]["gray"]["800"]
    light_bg = T["light"]["hue"]["gray"]["800"]
    for name in ["red", "orange", "yellow", "green", "cyan", "blue", "purple"]:
        T["dark"]["hue"][name] = scale(name, DARK_LADDER, DARK_SATF, dark_bg, ("200", "300"), +1)
        T["light"]["hue"][name] = scale(name, LIGHT_LADDER, LIGHT_SATF, light_bg, ("100", "200", "300"), -1)
    # red-400 + purple-200 + yellow-200 = direct primary (dark from CSS; light preserved from template render)
    T["dark"]["hue"]["red"]["400"] = M["primary"].lower()
    T["light"]["hue"]["red"]["400"] = saved_light_red400
    T["dark"]["hue"]["purple"]["200"] = M["primary"].lower()
    T["light"]["hue"]["purple"]["200"] = saved_light_purple200
    T["dark"]["hue"]["yellow"]["200"] = M["primary"].lower()
    T["light"]["hue"]["yellow"]["200"] = saved_light_yellow200
    # dark diff tints derive from red/green steps 800/900
    T["dark"]["diff"]["background"]["added"] = T["dark"]["hue"]["green"]["800"]
    T["dark"]["diff"]["background"]["removed"] = T["dark"]["hue"]["red"]["800"]
    T["dark"]["diff"]["lineNumber"]["background"]["added"] = T["dark"]["hue"]["green"]["900"]
    T["dark"]["diff"]["lineNumber"]["background"]["removed"] = T["dark"]["hue"]["red"]["900"]

    with open(THEME_PATH, "w") as f:
        json.dump(T, f, indent=2)
        f.write("\n")
    print(f"primary hue={ph_deg:.0f} sat={ps*100:.0f} | keyword(orange200)={T['dark']['hue']['orange']['200']} "
          f"red400={T['dark']['hue']['red']['400']} green200={T['dark']['hue']['green']['200']}")


if __name__ == "__main__":
    main()
