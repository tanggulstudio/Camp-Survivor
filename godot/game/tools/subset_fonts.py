"""Make small game fonts from Noto Sans KR / SC (SIL OFL 1.1).

Web builds cannot use the player's system fonts, so Korean and Chinese text needs a bundled font.
This keeps only the characters the game actually uses (data/*.json, scripts, scenes) at weight 400.
Re-run after adding new text:

    python tools/subset_fonts.py <NotoSansKR[wght].ttf> <NotoSansSC[wght].ttf> <BlackHanSans-Regular.ttf>

Needs: pip install fonttools
"""
import pathlib
import sys

from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "fonts"


def used_chars() -> set[str]:
    chars = {chr(c) for c in range(0x20, 0x7F)}
    chars |= set("·…—–→←↑↓×÷°%‘’“”「」『』（）！？，。、：；《》【】～")
    for pat in ("data/*.json", "**/*.gd", "**/*.tscn"):
        for f in ROOT.glob(pat):
            if ".godot" in f.parts:
                continue
            chars |= set(f.read_text(encoding="utf-8"))
    return {c for c in chars if c.isprintable() and ord(c) < 0x10000}


def make(src: str, out_name: str, chars: set[str]) -> None:
    font = TTFont(src)
    if "fvar" in font:
        font = instancer.instantiateVariableFont(font, {"wght": 400})
    opts = subset.Options()
    opts.layout_features = ["*"]
    opts.name_IDs = ["*"]
    opts.notdef_outline = True
    sub = subset.Subsetter(opts)
    sub.populate(unicodes=[ord(c) for c in chars])
    sub.subset(font)
    OUT.mkdir(exist_ok=True)
    font.save(OUT / out_name)
    print(out_name, (OUT / out_name).stat().st_size // 1024, "KB")


def main() -> None:
    kr_src, sc_src = sys.argv[1], sys.argv[2]
    chars = used_chars()
    print("characters:", len(chars))
    make(kr_src, "NotoSansKR-Game.ttf", chars)
    # Chinese-only glyphs go in the fallback font
    cjk = {c for c in chars if 0x2E80 <= ord(c) <= 0x9FFF or 0xFF00 <= ord(c) <= 0xFFEF or 0x3000 <= ord(c) <= 0x303F}
    make(sc_src, "NotoSansSC-Game.ttf", cjk | {chr(c) for c in range(0x20, 0x7F)})
    # the heading font (Black Han Sans, SIL OFL): Korean, Latin and digits; Chinese falls back to Noto
    if len(sys.argv) > 3:
        make(sys.argv[3], "BlackHanSans-Game.ttf", {c for c in chars if ord(c) < 0x2E80 or 0xAC00 <= ord(c) <= 0xD7A3})


if __name__ == "__main__":
    main()
