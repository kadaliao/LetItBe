"""从朱雀仿宋裁出 App、小组件和官网用的三份子集。

    pip install fonttools brotli
    python3 ios/Tools/subset_fonts.py ZhuqueFangsong-Regular.ttf

字体来源：https://github.com/TrionesType/zhuque （OFL 1.1，许可证在 Resources/Fonts/OFL.txt）。
App 那份含全部 GB2312 汉字，用户自己写的句子也要显示；小组件内存紧，官网要加载快，只留用得到的字。
新写的句子缺字时，单元测试 testBundledFontCoversEveryCharacter / testWidgetFontCoversItsLines 会报。
"""
import json
import sys
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

IOS = Path(__file__).resolve().parent.parent
RESOURCES = IOS / "LetItBeApp/Resources"
WEB = IOS.parent / "web"
NAME = "Lump Fangsong"


def gb2312():
    for high in range(0xB0, 0xF8):
        for low in range(0xA1, 0xFF):
            try:
                yield bytes([high, low]).decode("gb2312")
            except UnicodeDecodeError:
                pass


def characters(*names):
    lines = [line for name in names for line in json.loads((RESOURCES / name).read_text())]
    return {ch for line in lines for lang in ("zh", "en") for text in line[lang] for ch in text}


def interface():
    strings = json.loads((RESOURCES / "Localizable.xcstrings").read_text())["strings"]
    return {ch for entry in strings.values() for ch in entry["localizations"]["zh-Hans"]["stringUnit"]["value"]}


def website():
    pages = [WEB / "index.html", WEB / "app.js", WEB / "lines.js", WEB / "privacy/index.html"]
    return {ch for page in pages for ch in page.read_text() if ch.isprintable()}


def make(source, wanted, output):
    options = subset.Options(hinting=False, name_IDs=["*"], name_languages=["*"], notdef_outline=True)
    options.layout_features = ["kern", "palt", "halt", "vert", "locl", "ccmp", "mark"]
    options.drop_tables += ["DSIG"]
    options.flavor = "woff2" if output.suffix == ".woff2" else None
    font = subset.load_font(source, options)
    subsetter = subset.Subsetter(options)
    subsetter.populate(text="".join(wanted))
    subsetter.subset(font)
    # 子集属于修改版，换个名字，避免与原字体混淆
    for record in font["name"].names:
        if record.nameID in (1, 4, 16):
            record.string = NAME
        elif record.nameID == 6:
            record.string = NAME.replace(" ", "")
        elif record.nameID == 3:
            record.string = f"{NAME}, subset of Zhuque Fangsong"
    subset.save_font(font, str(output), options)
    print(output.relative_to(IOS.parent), len(TTFont(output).getGlyphOrder()), "glyphs", output.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    source = sys.argv[1]
    punctuation = set("，。、；：？！“”‘’（）《》〈〉【】—…·～￥%℃ 　éèêëáàâäíìîïóòôöúùûüçñÉÀÇÑ–") | {chr(c) for c in range(0x20, 0x7F)}
    used = characters("Lines.json", "Archive.json")
    missing = sorted(ch for ch in used if ord(ch) not in TTFont(source).getBestCmap() and ch != "\n")
    if missing:
        sys.exit(f"原字体里也没有这些字：{''.join(missing)}")
    make(source, set(gb2312()) | used | punctuation, RESOURCES / "Fonts/LumpFangsong.ttf")
    make(source, characters("Lines.json") | interface() | punctuation, IOS / "LetItBeWidget/LumpFangsongWidget.ttf")
    make(source, website() | punctuation, WEB / "assets/LumpFangsongWeb.woff2")
