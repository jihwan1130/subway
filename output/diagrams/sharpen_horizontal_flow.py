"""Export the approved flow with black strokes and font-independent lettering."""
from pathlib import Path
import base64
import sys
import xml.etree.ElementTree as ET

sys.path.insert(0, str(Path(__file__).resolve().parent / '.render-deps'))
import cairosvg
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen


ROOT = Path(__file__).resolve().parent
WORKSPACE = ROOT.parent.parent
NS = 'http://www.w3.org/2000/svg'
ET.register_namespace('', NS)

source = (ROOT / 'subway-user-flow-horizontal.svg').read_text(encoding='utf-8')
source = source.replace('fill: #0f5434', 'fill: #111111')
source = source.replace('fill: #4f695c', 'fill: #222222')
source = source.replace('fill:#4f695c', 'fill:#222222')
source = source.replace('#23734b', '#000000').replace('#a7d5b7', '#000000').replace('#71b68b', '#000000')
source = source.replace('font-size: 28px; font-weight: 700', 'font-size: 30px; font-weight: 700')
source = source.replace('font-size: 22px; fill:', 'font-size: 24px; font-weight: 700; fill:')
source = source.replace('stroke-width: 2;', 'stroke-width: 3;').replace('stroke-width: 2.5;', 'stroke-width: 3.2;')
source = source.replace('stroke-width="2.2"', 'stroke-width="3"')
source = source.replace('font-size="20"', 'font-size="22"')
source = source.replace('font-size="27"', 'font-size="29"')
source = source.replace('font-size="30" font-weight="700" style="fill:#ffffff"', 'font-size="32" font-weight="700" style="fill:#ffffff"')
source = source.replace('rx="26" fill="#0f6b3b"', 'rx="26" fill="#0f6b3b" stroke="#000000" stroke-width="3"')

tree = ET.fromstring(source)
marker = tree.find(f'.//{{{NS}}}marker')
marker.set('markerWidth', '14')
marker.set('markerHeight', '14')
arrow = marker.find(f'{{{NS}}}path')
arrow.attrib.clear()
arrow.attrib.update({'d': 'M0 0 L10 6 L0 12 Z', 'fill': '#000000'})

# Retain a text-editable source; use outlines for the final portable SVG.
editable = ROOT / 'subway-user-flow-horizontal-readable-text.svg'
editable.write_text(ET.tostring(tree, encoding='unicode'), encoding='utf-8')

font = TTFont(r'C:\Windows\Fonts\malgunbd.ttf')
glyphs = font.getGlyphSet()
cmap = font.getBestCmap()
units = font['head'].unitsPerEm
metrics = font['hmtx'].metrics

def width(text):
    return sum(metrics[cmap[ord(char)]][0] for char in text)

max_width = {
    94: 112, 304: 176, 569: 218, 849: 248, 1091.5: 150,
    1311.5: 161, 1564: 214, 1799: 120, 709: 330, 984: 32,
}

for element in list(tree):
    if element.tag != f'{{{NS}}}text':
        continue
    text = element.text or ''
    x, y = float(element.attrib['x']), float(element.attrib['y'])
    css = element.attrib.get('class', '')
    size = float(element.attrib.get('font-size', '30' if css == 'heading' else '24'))
    if x == 849 and css == 'heading':
        available = 160
    else:
        available = max_width.get(x, 250)
    size = min(size, available * units / width(text))
    scale = size / units
    left = x - width(text) * scale / 2
    fill = '#ffffff' if '#ffffff' in element.attrib.get('style', '') else (
        '#222222' if css in ('detail', 'example') else '#111111')
    group = ET.Element(f'{{{NS}}}g', {
        'aria-label': text,
        'fill': fill,
        'transform': f'translate({left:.4f},{y:g}) scale({scale:.7f}, {-scale:.7f})',
    })
    title = ET.SubElement(group, f'{{{NS}}}title')
    title.text = text
    cursor = 0
    for char in text:
        if ord(char) not in cmap:
            raise ValueError(f'Missing glyph: {char}')
        glyph = cmap[ord(char)]
        pen = SVGPathPen(glyphs)
        glyphs[glyph].draw(pen)
        commands = pen.getCommands()
        if commands:
            ET.SubElement(group, f'{{{NS}}}path', {
                'd': commands,
                'transform': f'translate({cursor},0)',
            })
        cursor += metrics[glyph][0]
    index = list(tree).index(element)
    tree.remove(element)
    tree.insert(index, group)

vector = ET.tostring(tree, encoding='unicode')
vector_path = ROOT / 'subway-user-flow-horizontal-readable.svg'
vector_path.write_text(vector, encoding='utf-8')
cairosvg.svg2png(bytestring=vector.encode('utf-8'),
                write_to=str(ROOT / 'subway-user-flow-horizontal-readable.png'), scale=4)

def data(path, mime):
    return 'data:' + mime + ';base64,' + base64.b64encode(path.read_bytes()).decode('ascii')

background = data(WORKSPACE / 'output/imagegen/cover-assets-20261112/background-light-clean.png', 'image/png')
logo = data(WORKSPACE / 'output/imagegen/cover-assets-20261112/subway-icon-transparent.png', 'image/png')
diagram = data(vector_path, 'image/svg+xml')
preview = f'''<svg xmlns="{NS}" width="1920" height="1080" viewBox="0 0 1920 1080">
<image href="{background}" width="1920" height="1080" preserveAspectRatio="none"/>
<text x="60" y="118" font-family="Malgun Gothic,sans-serif" font-size="44" font-weight="700" fill="#0f5434">어플 UX/UI 플로우</text>
<image href="{logo}" x="1802" y="18" width="96" height="96"/>
<image href="{diagram}" x="20" y="290" width="1880" height="450.4167"/>
</svg>'''
cairosvg.svg2png(bytestring=preview.encode('utf-8'),
                write_to=str(ROOT / 'subway-user-flow-readable-preview.png'))
print('Exported readable SVG with outlined Korean lettering and 7680x1840 transparent PNG.')
