extends RefCounted
## Draw the four exchange objects at resolution-independent size.
static var cache={}
const JADE="""<path fill="url(#jade)" d="M46 52 Q51 103 99 123 C106 139 105 163 94 177 Q76 181 64 189 Q69 200 110 200 Q151 200 156 189 Q144 181 126 177 C115 163 114 139 121 123 Q169 103 174 52Z"/>
<ellipse cx="110" cy="52" rx="64" ry="22" fill="#254c37" stroke="#e6d993" stroke-width="4"/>
<ellipse cx="110" cy="56" rx="57" ry="15" fill="url(#dark)"/>
<path d="M50 68 Q105 102 169 69 M61 89 Q109 117 159 89 M99 123 H121 M101 130 H119 M95 176 Q110 181 125 176 M65 189 Q105 200 155 189" stroke="#e7cc85" stroke-width="2" fill="none"/>
<path d="M65 75 Q69 99 90 109 L79 81Z M105 135 L108 136 L104 169 L101 172Z" fill="#fbffcd"/>
<path d="M76 62 Q98 68 125 66 Q102 73 76 62" fill="#8bd7a8"/>
<path d="M110 83 L119 92 L110 104 L101 92 Z" fill="#fae4a3"/>"""
const SILVER="""<path d="M21 88 Q19 63 48 71 Q109 106 172 71 Q201 63 200 88 L173 150 Q166 176 110 176 Q54 176 47 150Z" fill="url(#pearl)"/>
<path d="M23 81 Q44 53 64 69 Q110 92 156 69 Q176 54 198 81 Q184 117 110 122 Q36 117 23 81Z" fill="#435562" stroke="#ffeab8" stroke-width="3"/>
<ellipse cx="110" cy="88" rx="47" ry="31" fill="url(#pearl)" stroke="#e5cf97" stroke-width="2"/>
<path d="M81 74 Q103 55 132 70 Q97 63 82 86Z M51 117 Q67 132 158 126 Q85 145 51 117" fill="#fffbea"/>
<path d="M47 146 Q110 183 173 146" fill="none" stroke="#5c5a52" stroke-width="2"/>"""
const POT="""<path d="M78 37 L77 65 Q73 77 49 98 Q22 124 42 169 Q52 197 110 199 Q168 197 178 169 Q198 124 171 98 Q147 77 143 65 L142 37Z" fill="url(#dark)"/>
<ellipse cx="110" cy="39" rx="42" ry="11" fill="#5c3d29" stroke="#ddb575" stroke-width="3"/>
<path d="M67 37 Q78 22 101 24 L129 24 L153 38 L146 52 Q111 42 75 54Z" fill="#b84d32"/>
<path d="M75 55 Q112 63 146 53 M75 60 Q111 69 146 59 M48 107 Q106 125 173 107 M44 171 Q110 193 176 171" stroke="#cda461" stroke-width="3" fill="none"/>
<path d="M86 75 Q36 107 55 147 Q59 114 86 89Z" fill="#849888"/>
<path d="M144 56 Q167 66 179 101 L166 96 L159 112 Q168 77 144 56" fill="#ca4c29"/>
<path d="M113 104 L148 138 L113 173 L78 138Z" fill="#be4729" stroke="#f1c683" stroke-width="2"/>
<path d="M112 113 V161 M90 134 H135 M95 147 L112 120 L130 147 L112 156Z" stroke="#efd89c" stroke-width="2" fill="none"/>"""
const BOTTLE="""<path d="M79 31 Q85 16 110 16 Q135 16 141 31 L136 42 L128 44 C121 111 168 117 158 172 Q152 200 110 201 Q68 200 62 172 C52 117 99 111 92 44 L84 42Z" fill="url(#pearl)"/>
<ellipse cx="110" cy="29" rx="29" ry="8" fill="#332921" stroke="#fcf0cd" stroke-width="3"/>
<path d="M90 54 Q111 59 130 54 M90 60 Q111 65 130 60 M73 118 Q108 130 147 118 M68 178 Q110 193 152 178 M72 185 Q110 199 148 185" fill="none" stroke="#30516a" stroke-width="3"/>
<path d="M83 170 Q119 162 143 130 M84 144 Q110 143 118 156 M91 151 L80 138 L98 145 M111 154 L109 130 L117 151" fill="#2c5361" stroke="#2c5361" stroke-width="2"/>
<path d="M93 65 L186 91 L167 96 L172 108 L92 72Z" fill="#aa3828"/>
<path d="M88 66 L133 72" fill="none" stroke="#d25436" stroke-width="7"/>"""
const HEAD="""<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 220 220" width="220" height="220"><defs>
<linearGradient id="jade"><stop stop-color="#124332"/><stop offset=".18" stop-color="#76da9b"/><stop offset=".34" stop-color="#c6fad1"/><stop offset=".5" stop-color="#52b58a"/><stop offset=".8" stop-color="#116150"/><stop offset="1" stop-color="#89c795"/></linearGradient>
<linearGradient id="dark"><stop stop-color="#091823"/><stop offset=".18" stop-color="#28454a"/><stop offset=".32" stop-color="#516662"/><stop offset=".5" stop-color="#203038"/><stop offset=".8" stop-color="#081119"/><stop offset="1" stop-color="#41524b"/></linearGradient>
<linearGradient id="pearl"><stop stop-color="#72898a"/><stop offset=".21" stop-color="#e3e5d3"/><stop offset=".32" stop-color="#fff8de"/><stop offset=".5" stop-color="#d9d6bd"/><stop offset=".82" stop-color="#617583"/><stop offset="1" stop-color="#dad5b3"/></linearGradient>
</defs><ellipse cx="110" cy="201" rx="70" ry="9" fill="#020d14" opacity=".46"/>"""
static func get_art(id):
	if not cache.has(id):
		var im=Image.new()
		var svg=HEAD+{126:POT,127:JADE,174:SILVER,194:BOTTLE}[id]+"</svg>"
		if im.load_svg_from_string(svg,2.)!=OK:return null
		im.generate_mipmaps()
		cache[id]=ImageTexture.create_from_image(im)
	return cache[id]
