# 2026-12-18 文楷加「㗅」(U+35C5)：悟飯超賽變身字幕 battle:507 要用，原字型沒有。
# 以文楷自己的字形合成：唔的口字旁（x≤350 的兩個輪廓）＋胡（水平縮到 0.70 放右側）。
# 用法：python add_glyph_35c5.py 輸入.ttf 輸出.ttf（CI 的「放入素材」步驟呼叫）
import sys
from fontTools.ttLib import TTFont
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.recordingPen import DecomposingRecordingPen, RecordingPen
src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src); cm = f.getBestCmap(); gs = f.getGlyphSet()
assert 0x35C5 not in cm
pen = TTGlyphPen(gs)
# 口字旁：逐輪廓記錄，只留左側兩個
rec = DecomposingRecordingPen(gs); gs[cm[0x5514]].draw(rec)
contours = []; cur = []
for op, args in rec.value:
    cur.append((op, args))
    if op in ('closePath', 'endPath'): contours.append(cur); cur = []
keep = [c for c in contours if max(p[0] for op, a in c for p in a) <= 350]
assert len(keep) == 2
for c in keep:
    for op, args in c: getattr(pen, op)(*args)
sx = 0.70
gs[cm[0x80E1]].draw(TransformPen(pen, (sx, 0, 0, 1, 380 - 35 * sx, 0)))
g = pen.glyph(); name = 'uni35C5'
f['glyf'][name] = g                       # glyf 會自行把名稱加到字形順序尾端
order = f.getGlyphOrder()
assert order[-1] == name
g.recalcBounds(f['glyf'])
f['hmtx'][name] = (1000, g.xMin)
if 'vmtx' in f: f['vmtx'][name] = f['vmtx'][cm[0x5514]]
for t in f['cmap'].tables:
    if t.isUnicode() and t.format in (4, 12) and (t.format == 12 or 0x35C5 <= 0xFFFF):
        t.cmap[0x35C5] = name
f['maxp'].numGlyphs = len(order)
f.save(dst)
