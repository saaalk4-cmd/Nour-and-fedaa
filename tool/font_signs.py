"""Gives the app's font the signs it lacks, so no phone draws them with its own.

Baloo Bhaijaan 2 has no U+FDFA (the salawat written as one sign), nor the sukun
of the mushaf (U+06E1), which AlQuran Cloud uses in the names of 41 surahs. Each
phone drew them with its own font, in the middle of a word, and one that lacks
them draws an empty box.

The salawat comes from Amiri Quran, already in the app, and U+06E1 takes the
drawing of the ordinary sukun. Both fonts are under the SIL Open Font License
1.1, with no reserved names. Running it again changes nothing.

    pip install fonttools
    python3 tool/font_signs.py
"""
from pathlib import Path

from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

FONTS = Path(__file__).parent.parent / 'assets' / 'fonts'
SALAWAT, MUSHAF_SUKUN, SUKUN = 0xFDFA, 0x06E1, 0x0652
# A little larger than in Amiri: it is read at the size of the words around it.
SCALE = 1.15


def main() -> None:
    amiri = TTFont(FONTS / 'AmiriQuran-Regular.ttf')
    source = amiri.getBestCmap()[SALAWAT]
    advance, _ = amiri['hmtx'][source]
    for path in sorted(FONTS.glob('BalooBhaijaan2-*.ttf')):
        font = TTFont(path)
        have = font.getBestCmap()
        assert font['head'].unitsPerEm == amiri['head'].unitsPerEm
        added = {}
        if SALAWAT not in have:
            name = 'salawat.ar'
            pen = TTGlyphPen(None)
            amiri.getGlyphSet()[source].draw(
                TransformPen(pen, (SCALE, 0, 0, SCALE, 0, 0)))
            font.setGlyphOrder([*font.getGlyphOrder(), name])
            glyph = font['glyf'][name] = pen.glyph()
            glyph.recalcBounds(font['glyf'])
            font['hmtx'][name] = (round(advance * SCALE), glyph.xMin)
            font['GDEF'].table.GlyphClassDef.classDefs[name] = 1  # a base letter
            added[SALAWAT] = name
        if MUSHAF_SUKUN not in have:
            added[MUSHAF_SUKUN] = have[SUKUN]
        if not added:
            continue
        for table in font['cmap'].tables:
            if table.isUnicode():
                table.cmap.update(added)
        font.save(path)
        print(path.name, *(f'U+{c:04X}' for c in added))


if __name__ == '__main__':
    main()
