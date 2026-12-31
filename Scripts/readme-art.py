#!/usr/bin/env python3
"""Draws docs/benchmark-*.svg and docs/hero.svg. The numbers are the ones in PERFORMANCE.md.

uv run --with fonttools Scripts/readme-art.py FOLDER_WITH_FunnelDisplay.ttf_AND_DMMono-Regular.ttf
"""
import base64
import io
from pathlib import Path
import re
import sys

from fontTools import subset
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "docs"
FONTS = {"FD": "FunnelDisplay.ttf", "DM": "DMMono-Regular.ttf"}
MONO = 'class="m"'
ORANGE, INK, PAPER = "#ff4b13", "#0b0c0e", "#f5f4f0"
THEMES = {
    "light": dict(ink=INK, soft="#555b66", mark="#d23a08", rest="#b3b9c3", rule="#d5dae0"),
    "dark": dict(ink="#f0f3f6", soft="#9aa5b1", mark="#ff7a4d", rest="#525b67", rule="#343b44"),
}
# (name, value, label, bold note)
EXTRA = "+ speech model, downloaded separately"
DISK = [("Ink", 86, "86 MB", "speech models included"), ("Wispr Flow", 653, "653 MB", "")]
DOWNLOAD = [("Handy", 15, "15 MB", EXTRA), ("VoiceInk", 44, "44 MB", EXTRA), ("Ink", 67, "67 MB", "English and Hindi speech models included"),
            ("Wispr Flow", 335, "335 MB", "works in the cloud"), ("OpenWhispr", 376, "376 MB", "+ speech model")]
WAIT = [("Ink", 78, "53 ms", "typical, 78 ms at the slowest of 100"), ("Wispr Flow", 700, "700 ms", "its own limit")]


def face(family, svg):
    """Embed only the letters used: GitHub shows SVGs without loading outside fonts."""
    font = TTFont(Path(sys.argv[1]) / FONTS[family])
    tool = subset.Subsetter(subset.Options(layout_features=["kern", "liga"]))
    tool.populate(text="".join(re.findall(r">([^<]+)<", svg)))
    tool.subset(font)
    font.flavor = "woff"
    data = io.BytesIO()
    font.save(data)
    code = base64.b64encode(data.getvalue()).decode()
    return f"@font-face{{font-family:{family};src:url(data:font/woff;base64,{code})}}"


def save(name, width, height, title, css, body):
    fonts = "".join(face(f, body) for f in FONTS)
    (OUT / name).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} {height}" width="{width}" height="{height}" role="img">'
        f"<title>{title}</title><style>{fonts}text{{font-family:FD,system-ui,sans-serif}}.m{{font-family:DM,monospace}}{css}"
        f"@media(prefers-reduced-motion:reduce){{*{{animation:none!important}}}}</style>{body}</svg>\n")


def text(x, y, words, fill, size, weight=400, extra=""):
    return f'<text x="{x}" y="{y}" fill="{fill}" font-size="{size}" font-weight="{weight}" {extra}>{words}</text>'


def benchmark(theme):
    c, left, wide = THEMES[theme], 200, 660
    body = [text(0, 52, "Where Ink stands", c["ink"], 56, 650, 'letter-spacing="-2"')]
    y, n = 118, 0
    for heading, rows in (("Space on your Mac", DISK), ("Download", DOWNLOAD), ("Wait after you stop talking", WAIT)):
        body += [f'<path d="M0 {y - 34}H1200" stroke="{c["rule"]}"/>', text(0, y + 8, heading, c["ink"], 28, 600, 'letter-spacing="-.5"')]
        y += 34
        top = max(v for _, v, *_ in rows)
        for name, value, label, note in rows:
            own, w = name == "Ink", value / top * wide
            limit = note.endswith("limit")
            fill = f'fill="{ORANGE if own else c["rest"]}"'
            if limit:
                fill = f'fill="none" stroke="{c["soft"]}" stroke-width="2" stroke-dasharray="7 6"'
            body += [text(left - 18, y + 24, name, c["ink"], 23, 650 if own else 400, 'text-anchor="end"'),
                     f'<rect class="b" style="animation-delay:{n * .09:.2f}s" x="{left}" y="{y + 3}" width="{w:.1f}" height="28" rx="6" {fill}/>',
                     f'<g class="v" style="animation-delay:{n * .09 + .5:.2f}s">{text(round(left + w + 14, 1), y + 25, label + (f'<tspan dx="12" font-weight="700" fill="{c["mark"] if own else c["ink"]}">{note}</tspan>' if note else ""), c["ink"], 23, 650 if own else 400)}</g>']
            y, n = y + 44, n + 1
        y += 62
    y -= 14
    for line in ("Sizes and Ink timings: one Apple M5 Pro, 31 December 2026.",
                 "Ink’s wait is speech to final text, before the paste. Wispr Flow’s is its own published limit, not our test;",
                 "it also covers the cloud round trip and AI rewriting, which Ink doesn’t do."):
        body.append(text(0, y, line, c["soft"], 18.5, 400, 'class="m" letter-spacing="-.6"'))
        y += 27
    save(f"benchmark-{theme}.svg", 1200, y - 8,
         "Disk space: Ink 86 MB, Wispr Flow 653 MB. Download: Ink 67 MB with its speech models. Handy 15, VoiceInk 44 and OpenWhispr 376 MB, each plus a speech model downloaded separately. Wispr Flow 335 MB. "
         "Wait after you stop talking: Ink 53 ms typical and 78 ms at the slowest of 100, Wispr Flow a stated limit of 700 ms.",
         ".b{transform-box:fill-box;transform-origin:0 50%;animation:g 1.1s cubic-bezier(.16,1,.3,1) backwards}"
         ".v{animation:f .5s ease-out backwards}@keyframes g{from{transform:scaleX(0)}}@keyframes f{from{opacity:0}}", "".join(body))


def hero():
    """A nine second loop: hold Fn, the edge bar follows the voice, let go, the text lands at once."""
    loop, said = 9, ["The best", "ideas come", "when I’m", "not typing."]
    press, release = 11, 56
    # Bar heights from src/bar.rs, 24 idle and 34 to 74 while listening, drawn at twice the size
    voice = [48, 92, 128, 80, 140, 104, 148, 76, 118, 144, 88, 68]
    steps = "".join(f"{press + 1 + i * (release - press - 2) / 11:.1f}%{{height:{h}px;y:{330 - h / 2}px}}" for i, h in enumerate(voice))
    css = (f".lit,.empty{{opacity:0}}tspan{{fill-opacity:0}}g,rect,tspan{{animation-duration:{loop}s;animation-iteration-count:infinite}}"
           f".edge{{animation-name:edge}}@keyframes edge{{0%,{press}%{{height:48px;y:306px;fill:#b5b6ba}}{press + .5}%{{fill:{ORANGE}}}{steps}"
           f"{release}%{{fill:{ORANGE}}}{release + 2}%,100%{{height:48px;y:306px;fill:#b5b6ba}}}}"
           f".key{{animation-name:key}}@keyframes key{{0%,{press - 1}%,{release + 1}%,100%{{transform:none}}{press}%,{release}%{{transform:translateY(7px)}}}}"
           f".lit{{animation-name:lit}}@keyframes lit{{0%,{press - .5}%,{release + .5}%,100%{{opacity:0}}{press}%,{release}%{{opacity:1}}}}"
           f".done{{animation-name:done}}@keyframes done{{0%,{release + .6}%{{opacity:0}}{release + 1.2}%,95%{{opacity:1}}98%,100%{{opacity:0}}}}"
           ".caret{animation-name:caret;animation-duration:1s}@keyframes caret{0%,55%{opacity:1}60%,95%{opacity:0}}"
           f".empty{{animation-name:empty}}@keyframes empty{{0%,{release + .6}%{{opacity:1}}{release + 1.2}%,95%{{opacity:0}}98%,100%{{opacity:1}}}}")
    words = []
    for i, w in enumerate(said):
        a = press + 5 + i * 9
        css += f".w{i}{{animation-name:w{i}}}@keyframes w{i}{{0%,{a}%{{fill-opacity:0}}{a + 3}%,{release}%{{fill-opacity:1}}{release + 4}%,100%{{fill-opacity:0}}}}"
        words.append(f'<tspan class="w{i}">{w} </tspan>')
    dots = "".join(f'<circle cx="{662 + i * 26}" cy="116" r="7.5" fill="{c}"/>' for i, c in enumerate(("#ff6b57", "#fdbc40", "#5fca7b")))
    body = (
        '<defs><radialGradient id="o" cx=".62" cy=".2" r=".95"><stop stop-color="#ff6a2f"/><stop offset=".5" stop-color="#ff4b13"/><stop offset="1" stop-color="#d63400"/></radialGradient>'
        '<filter id="s" x="-20%" y="-20%" width="150%" height="150%"><feDropShadow dx="0" dy="22" stdDeviation="26" flood-color="#5a1500" flood-opacity=".5"/></filter>'
        '<clipPath id="r"><rect width="1200" height="600" rx="20"/></clipPath></defs>'
        '<g clip-path="url(#r)"><rect width="1200" height="600" fill="url(#o)"/>'
        + text(64, 158, "You speak.", "#fff", 108, 700, 'letter-spacing="-5"') + text(64, 266, "Ink types.", "#fff", 108, 700, 'letter-spacing="-5"')
        + text(68, 397, "".join(words), "#fff", 26, 500)
        + text(68, 504, "Offline dictation. Open source.", "#fff", 24, 500) + text(68, 537, "Mac, Windows, Linux.", "#fff", 24, 500)
        # The window runs to the right edge of the picture, which stands for the edge of the screen
        + f'<g filter="url(#s)"><path d="M1200 84H652a22 22 0 0 0-22 22V600h570z" fill="{PAPER}"/></g>'
        + f'<path d="M630 148H1200" stroke="{INK}" stroke-opacity=".12"/>{dots}' + text(884, 124, "Notes", "#555b66", 21, 500)
        + '<g class="done">' + text(682, 232, "The best ideas come", INK, 46, 500, 'letter-spacing="-1.4"')
        + text(682, 290, "when I’m not typing.", INK, 46, 500, 'letter-spacing="-1.4"')
        + f'<rect class="caret" x="1112" y="252" width="4" height="50" rx="2" fill="{ORANGE}"/></g>'
        + f'<g class="empty"><rect class="caret" x="684" y="194" width="4" height="50" rx="2" fill="{ORANGE}"/></g>'
        + '<rect class="edge" x="1186" y="306" width="5" height="48" rx="2.5" fill="#b5b6ba"/>'
        + f'<rect x="684" y="441" width="104" height="104" rx="22" fill="#2b2d32"/><g class="key"><rect x="684" y="430" width="104" height="104" rx="22" fill="{INK}"/>'
        + f'<g class="lit"><rect x="684" y="430" width="104" height="104" rx="22" fill="{ORANGE}"/></g>' + text(736, 493, "fn", "#fff", 34, 500, 'text-anchor="middle"') + "</g>"
        + f'<g class="lit">{text(814, 492, "hold and speak", INK, 23, 400, MONO)}</g>'
        + f'<g class="done">{text(814, 492, "let go", INK, 23, 400, MONO)}</g></g>')
    save("hero.svg", 1200, 600, "You speak. Ink types. Hold Fn and talk, a thin bar on the screen edge follows your voice, let go and the text appears in Notes.", css, body)


if __name__ == "__main__":
    for theme in THEMES:
        benchmark(theme)
    hero()
