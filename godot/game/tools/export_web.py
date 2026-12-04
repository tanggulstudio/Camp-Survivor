"""Web export with a build number and cache-busting.

    python tools/export_web.py            (from godot/game, or anywhere)

1. data/build.json gets the next build number (+1 each export), the source commit and the date; the title screen
   shows it under the logo ("v0.8.0 · build 12 · abc1234").
2. Godot exports the "Web" preset to ../../godot-web/index.html.
3. godot-web/index.html is stamped: index.js?v=<build>, and a small fetch hook adds ?v=<build> to index.pck and
   index.wasm, so a normal refresh fetches the new build instead of an old cached one.
"""
import datetime
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(GAME))
WEB = os.path.join(ROOT, "godot-web")
BUILD = os.path.join(GAME, "data", "build.json")
GODOT = os.environ.get("GODOT") or os.path.expandvars(
    r"%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe"
    r"\Godot_v4.7.2-stable_win64_console.exe")


def git(*a):
    try:
        return subprocess.check_output(["git", *a], cwd=ROOT, text=True).strip()
    except Exception:
        return ""


def main():
    info = {}
    if os.path.exists(BUILD):
        with open(BUILD, encoding="utf-8") as f:
            info = json.load(f)
    info["build"] = int(info.get("build", 0)) + 1
    info["commit"] = git("rev-parse", "--short", "HEAD")
    info["date"] = datetime.date.today().isoformat()
    with open(BUILD, "w", encoding="utf-8") as f:
        json.dump(info, f, ensure_ascii=False, indent=1)
        f.write("\n")
    v = str(info["build"])
    print("[web] build", v, info["commit"])
    if "--no-export" not in sys.argv:
        r = subprocess.run([GODOT, "--headless", "--path", GAME, "--export-release", "Web",
                            "../../godot-web/index.html"], cwd=GAME)
        if r.returncode != 0:
            sys.exit("[web] export failed")
    p = os.path.join(WEB, "index.html")
    with open(p, encoding="utf-8") as f:
        h = f.read()
    h = re.sub(r'<script src="index\.js(\?v=[^"]*)?"></script>', '<script src="index.js?v=%s"></script>' % v, h)
    hook = ('<script id="cs-v">/* cache-busting: the engine files of build %s */window.CS_BUILD="%s";(function(){'
            'var F=window.fetch;window.fetch=function(u,o){if(typeof u==="string"&&/^(\\.\\/)?index\\.(pck|wasm)$/.test(u))'
            'u+="?v="+window.CS_BUILD;return F.call(this,u,o)}})();</script>') % (v, v)
    h = re.sub(r'<script id="cs-v">.*?</script>', '', h, flags=re.S)
    h = h.replace('<script src="index.js?v=', hook + '\n\t\t<script src="index.js?v=', 1)
    with open(p, "w", encoding="utf-8", newline="\n") as f:
        f.write(h)
    print("[web] stamped", p)


if __name__ == "__main__":
    main()
