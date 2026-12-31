extends RefCounted
## 青玉触控。按同一套矢量稿生成三张透明纹理，场景和行旅共用。
static var plate:Texture2D
static var knob:Texture2D
static var seal:Texture2D

const GRADIENTS="""
<linearGradient id="gold" x1='20%' y1='0%' x2='72%' y2='100%'>
<stop offset="0%" stop-color="#fdf4c7"/>
<stop offset="15%" stop-color="#f0c77f"/>
<stop offset="36%" stop-color="#fff5d9"/>
<stop offset="54%" stop-color="#cb9d55"/>
<stop offset="74%" stop-color="#f8d393"/>
<stop offset="92%" stop-color="#ffefb5"/>
<stop offset="100%" stop-color="#d2a162"/>
</linearGradient>
<linearGradient id="silk" x1='20%' y1='0%' x2='72%' y2='100%'>
<stop offset="0%" stop-color="#fbfbde"/>
<stop offset="47%" stop-color="#d3ede0"/>
<stop offset="78%" stop-color="#abdbca"/>
<stop offset="100%" stop-color="#ffffed"/>
</linearGradient>
<linearGradient id="jade" x1='20%' y1='0%' x2='72%' y2='100%'>
<stop offset="0%" stop-color="#58a99d"/>
<stop offset="39%" stop-color="#327970"/>
<stop offset="85%" stop-color="#244f4c"/>
<stop offset="100%" stop-color="#193940"/>
</linearGradient>
<radialGradient id="mist" cx='50%' cy='50%' r='50%'>
<stop offset="0%" stop-color="#9ce4cf" stop-opacity="0.025"/>
<stop offset="52%" stop-color="#8ad8c7" stop-opacity="0.02"/>
<stop offset="81%" stop-color="#a3e8cb" stop-opacity="0.11"/>
<stop offset="92%" stop-color="#c3f6db" stop-opacity="0.25"/>
<stop offset="99%" stop-color="#d7efe1" stop-opacity="0.47"/>
<stop offset="100%" stop-color="#d7efe1" stop-opacity="0.03"/>
</radialGradient>
<radialGradient id="shade" cx='50%' cy='50%' r='50%'>
<stop offset="0%" stop-color="#07191a" stop-opacity="0.3"/>
<stop offset="70%" stop-color="#07191a" stop-opacity="0.35"/>
<stop offset="100%" stop-color="#07191a" stop-opacity="0"/>
</radialGradient>
<linearGradient id="edge" x1='20%' y1='0%' x2='72%' y2='100%'>
<stop offset="0%" stop-color="#fcffda" stop-opacity="0.62"/>
<stop offset="30%" stop-color="#8edace" stop-opacity="0.13"/>
<stop offset="64%" stop-color="#6bb8a5" stop-opacity="0.04"/>
<stop offset="100%" stop-color="#fff1c1" stop-opacity="0.33"/>
</linearGradient>
"""
const TAIJI="""
<circle cy="3" r="48" fill="url(#shade)" opacity="0.84"/>
<circle r="38" fill="url(#jade)" stroke="url(#gold)" stroke-width="1.5" opacity="0.83"/>
<circle r="36" fill="url(#edge)" opacity="0.68"/>
<path d="M -35.21 -7.48 A 36 36 0 0 1 16.90 -31.79" fill="none" stroke="#fff4d0" stroke-linecap="round" stroke-linejoin="round" stroke-width="1.4" opacity="0.84"/>
<circle r="34" fill="none" stroke="#cceae0" stroke-width="1" opacity="0.67"/>
<g transform="rotate(-27)">
<g opacity="0.95">
<circle r="31" fill="url(#jade)" opacity="0.9"/>
<path d="M 0 -31 A 31 31 0 0 1 0 31 A 15.5 15.5 0 0 1 0 0 A 15.5 15.5 0 0 0 0 -31 Z" fill="url(#silk)" stroke-linecap="round" stroke-linejoin="round" opacity="0.97"/>
<circle cy="-15.5" r="4.619" fill="#ecf5d9" opacity="1"/>
<circle cy="15.5" r="4.619" fill="#215851" opacity="1"/>
</g>
</g>
<circle r="31" fill="none" stroke="#ffe1a0" stroke-width="1.2" opacity="0.68"/>
"""
const CLOUD="""<path d="M0 -47 C3 -54 12 -53 14 -47 C22 -52 26 -40 37 -46 C30 -38 17 -39 11 -42 C4 -46 8 -50 11 -47" fill="none" stroke="url(#gold)" stroke-width="1.7" opacity=".99"/>"""
const INLAY="""
<path d="M0 -8 L5 0 0 8 -5 0 Z" fill="#245755" stroke="url(#gold)" stroke-width="1.45"/>
<path d="M0 -3.9 L2.1 0 0 3.9 -2.1 0 Z" fill="#fff4d0"/>
<path d="M6 1 q4 4 9 2.2 M-6 1 q-4 4 -9 2.2" fill="none" stroke="#ffe1a0" stroke-width="1.2" opacity=".88"/>
"""

static func rim(r:int,alpha:float):
	var surface="""
<circle cy="2" r="%d" fill="url(#shade)" opacity=".32"/>
<circle r="%d" fill="#144445" opacity="%s"/>
<circle r="%d" fill="url(#mist)" opacity=".59"/>
<circle r="%d" fill="none" stroke="#0e282a" stroke-width="3.4" opacity=".25"/>
<circle r="%d" fill="none" stroke="url(#gold)" stroke-width="1.6" opacity=".95"/>
<circle r="%d" fill="none" stroke="#cceae0" stroke-width="1.05" opacity=".52"/>
"""%[r+9,r,alpha,r,r,r,r-5]
	var radius=r-2
	var start=Vector2.RIGHT.rotated(deg_to_rad(8))*radius
	var end=Vector2.RIGHT.rotated(deg_to_rad(55))*radius
	var glint="""<path d="M%.2f %.2f A%d %d 0 0 1 %.2f %.2f" fill="none" stroke="#fff4d0" stroke-width="1.05" opacity=".46"/>"""%[start.x,start.y,radius,radius,end.x,end.y]
	for angle in [0,90,180,270]:
		surface+='<g transform="rotate(%d)">%s<g transform="translate(0 %d)">%s</g></g>'%[angle,glint,-radius,INLAY]
	return surface

static func texture(side:int,body:String):
	var svg="""<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">
<defs>%s</defs><g transform="translate(%d %d)" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>"""%[side,side,side,side,GRADIENTS,side/2,side/2,body]
	var image=Image.new()
	if image.load_svg_from_string(svg,4.)!=OK:return null
	image.shrink_x2()
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

static func prepare():
	if plate:return
	var clouds=CLOUD+'<g transform="scale(-1 1)">'+CLOUD+'</g><path d="M0 -46.4 L3.25 -42 0 -37.6 -3.25 -42 Z" fill="#ffe1a0"/>'
	plate=texture(240,rim(91,.32))
	knob=texture(120,TAIJI)
	seal=texture(240,rim(80,.47)+clouds+'<g transform="scale(1 -1)">'+clouds+'</g>')
