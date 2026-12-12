from pathlib import Path
import base64
import xml.etree.ElementTree as ET

import cairosvg


ROOT = Path(__file__).resolve().parent
WORKSPACE = ROOT.parent.parent
diagram_path = ROOT / 'subway-user-flow-horizontal.svg'
diagram_text = diagram_path.read_text(encoding='utf-8')
ET.fromstring(diagram_text)
cairosvg.svg2png(
    url=str(diagram_path),
    write_to=str(ROOT / 'subway-user-flow-horizontal.png'),
    scale=2,
)


def png_data(path):
    return 'data:image/png;base64,' + base64.b64encode(path.read_bytes()).decode('ascii')


background = png_data(WORKSPACE / 'output/imagegen/cover-assets-20261112/background-light-clean.png')
logo = png_data(WORKSPACE / 'output/imagegen/cover-assets-20261112/subway-icon-transparent.png')
diagram = 'data:image/svg+xml;base64,' + base64.b64encode(diagram_text.encode('utf-8')).decode('ascii')
preview = f'''<svg xmlns="http://www.w3.org/2000/svg" width="1920" height="1080" viewBox="0 0 1920 1080">
<image href="{background}" width="1920" height="1080" preserveAspectRatio="none"/>
<text x="60" y="118" font-family="Malgun Gothic, sans-serif" font-size="44" font-weight="700" fill="#0f5434">어플 UX/UI 플로우</text>
<image href="{logo}" x="1802" y="18" width="96" height="96" preserveAspectRatio="xMidYMid meet"/>
<image href="{diagram}" x="20" y="290" width="1880" height="450.4167"/>
</svg>'''
ET.fromstring(preview)
(ROOT / 'subway-user-flow-slide-preview.svg').write_text(preview, encoding='utf-8')
cairosvg.svg2png(
    bytestring=preview.encode('utf-8'),
    write_to=str(ROOT / 'subway-user-flow-slide-preview.png'),
)
print('Created transparent flow PNG, editable SVG, and slide preview.')
