#!/usr/bin/env python3
"""Makes docs/animations and the list of them in README.md. Needs Pillow. Run ./build.sh first."""
import json, os, re, shutil, subprocess, tempfile
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "docs", "animations")
APP = os.path.expanduser("~/Library/Caches/ClaudeBar/ClaudeBar.app/Contents/MacOS/ClaudeBar")
ODDS = dict(common="", uncommon="1 in 4", rare="1 in 20", epic="1 in 75", legendary="1 in 300", mythic="1 in 1,000", secret="1 in 3,000", ultimate="1 in 10,000")
COLUMNS = 5


def gif(source, target):
    """The bar's own background, because GIFs have no soft edges. Twice the size, so the pixels stay sharp."""
    frames, times = [], []
    with Image.open(source) as im:
        for n in range(getattr(im, "n_frames", 1)):
            im.seek(n)
            f = im.convert("RGBA")
            tile = Image.new("RGBA", f.size, (0x17, 0x17, 0x17, 255))
            tile.alpha_composite(f)
            frames.append(tile.convert("RGB").resize((f.width * 2, f.height * 2), Image.NEAREST).quantize(64, dither=Image.Dither.NONE))
            times.append(max(20, round(im.info.get("duration", 100) / 10) * 10))
    frames[0].save(target, save_all=True, append_images=frames[1:], duration=times, loop=0, optimize=True)


def slug(s):
    return re.sub(r"[^a-z0-9]+", "-", s.lower().replace("'", "")).strip("-")


def main():
    tmp = tempfile.mkdtemp()
    subprocess.run([APP, "--animations", "--export", tmp], check=True)
    groups = json.load(open(os.path.join(tmp, "scenes.json")))
    shutil.rmtree(OUT, ignore_errors=True)
    os.makedirs(OUT)
    jobs, text, total = [], [], 0
    for g, group in enumerate(groups):
        cells = []
        for n, scene in enumerate(group["scenes"]):
            file = f"{slug(group['title'])}-{n + 1:02}-{slug(scene['name'])}.gif"
            jobs.append((f"{tmp}/claude-{g}-{n}.png", os.path.join(OUT, file)))
            name = scene["name"][:1].upper() + scene["name"][1:]
            odds = ODDS[scene["rarity"]]
            cells.append(f'<img src="docs/animations/{file}" width="128" alt="{name}"><br>{name}' + (f'<br><sub>{scene["rarity"]}, {odds}</sub>' if odds else ""))
        total += len(cells)
        rows = "\n".join("<tr>" + "".join(f'<td align="center" valign="top" width="150">{c}</td>' for c in cells[i:i + COLUMNS]) + "</tr>" for i in range(0, len(cells), COLUMNS))
        text.append(f"### {group['title']}\n\n{group['when']}.\n\n<table>\n{rows}\n</table>\n")
    # Codex has the same scenes with its own robot.
    robots = []
    for g in (0, 1, 5, 14):
        file = f"codex-{slug(groups[g]['title'])}.gif"
        jobs.append((f"{tmp}/codex-{g}-0.png", os.path.join(OUT, file)))
        robots.append(f'<td align="center"><img src="docs/animations/{file}" width="128" alt="Codex, {groups[g]["title"].lower()}"><br>{groups[g]["title"]}</td>')
    text.append("### Codex\n\nCodex plays the same scenes with its own robot.\n\n<table>\n<tr>" + "".join(robots) + "</tr>\n</table>\n")
    with ThreadPoolExecutor(3) as pool:
        list(pool.map(lambda j: gif(*j), jobs))
    path = os.path.join(HERE, "README.md")
    readme = open(path).read()
    start, end = "<!-- animations -->\n", "<!-- /animations -->"
    i, j = readme.index(start) + len(start), readme.index(end)
    open(path, "w").write(readme[:i] + "\n" + "\n".join(text) + "\n" + readme[j:])
    shutil.rmtree(tmp)
    print(f"{total} animations, {sum(os.path.getsize(t) for _, t in jobs) / 1e6:.1f} MB")


main()
