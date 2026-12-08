from pathlib import Path
from PIL import Image, ImageDraw

root = Path(__file__).resolve().parents[1]
out_dir = root / 'assets' / 'branding'
icon_dir = root / 'windows' / 'runner' / 'resources'
svg = '''<svg xmlns="http://www.w3.org/2000/svg" width="160" height="160" viewBox="0 0 160 160">
  <rect width="160" height="160" rx="36" fill="#090A0C"/>
  <rect x="1" y="1" width="158" height="158" rx="35" fill="none" stroke="#FFFFFF" stroke-opacity="0.10" stroke-width="2"/>
  <g transform="translate(20,20)">
    <path d="M 20 20 L 36 36 L 36 84 L 100 84 L 84 100 L 20 100 Z" fill="#F6F7F8"/>
    <path d="M 31.3 20 L 100 20 L 84 36 L 47.3 36 Z" fill="#F6F7F8"/>
    <path d="M 44 44 L 84 44 L 68 60 L 60 60 L 60 76 L 44 76 Z" fill="#C6F135"/>
  </g>
</svg>
'''
(out_dir / 'logic_fit_app_icon.svg').write_text(svg, encoding='utf-8')
scale = 10
image = Image.new('RGBA', (160 * scale, 160 * scale), (0, 0, 0, 0))
draw = ImageDraw.Draw(image)
def r(n): return int(round(n * scale))
draw.rounded_rectangle((0, 0, r(160)-1, r(160)-1), radius=r(36), fill='#090A0C')
# The SVG's 10% white outline is composited over the black tile. Store the
# resulting dark-gray pixels opaquely so Windows does not blend a white halo
# against the desktop behind the icon.
draw.rounded_rectangle((r(1), r(1), r(159)-1, r(159)-1), radius=r(35), outline='#222325', width=r(2))
def poly(points, fill):
    draw.polygon([(r(x+20), r(y+20)) for x, y in points], fill=fill)
poly([(20,20),(36,36),(36,84),(100,84),(84,100),(20,100)], '#F6F7F8')
poly([(31.3,20),(100,20),(84,36),(47.3,36)], '#F6F7F8')
poly([(44,44),(84,44),(68,60),(60,60),(60,76),(44,76)], '#C6F135')
image = image.resize((1024,1024), Image.Resampling.LANCZOS)
image.save(out_dir / 'logic_fit_app_icon.png', optimize=True)
image.save(icon_dir / 'app_icon.ico', format='ICO', sizes=[(256,256),(128,128),(64,64),(48,48),(32,32),(16,16)])
print('Generated SVG source, 1024px PNG preview, and multi-size Windows ICO.')
print('PNG:', (out_dir / 'logic_fit_app_icon.png').stat().st_size)
print('ICO:', (icon_dir / 'app_icon.ico').stat().st_size)
