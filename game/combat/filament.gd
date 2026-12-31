extends Node2D
## World-space strokes. Strips, scattering shards and air light are submitted
## together; no sprite or material allocation during a cast.
const FILM=preload("res://combat/filament.gdshader")
const PEARL=Color("dcfaff")
const GOLD=Color("ffb94f")
const JADE=Color("27ffbb")
const ICE=Color("35caff")
const RED=Color("ff4531")
const PINK=Color("ff428c")
const INDIGO=Color("8865ff")
static var shared:ShaderMaterial
var vertices:=PackedVector2Array()
var shades:=PackedColorArray()
var uv:=PackedVector2Array()
var tris:=PackedInt32Array()
var lite:=false
var brightness:=1.

func _init():
	if not shared:
		shared=ShaderMaterial.new()
		shared.shader=FILM
	material=shared

func reset():
	vertices.clear()
	shades.clear()
	uv.clear()
	tris.clear()

func _draw():
	if tris.size():RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),tris,vertices,shades,uv)

static func gate(a,b,c,d,t):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

static func glide(t):
	return 1.-pow(1.-clampf(t,0.,1.),3.)

func edge(pos:Vector2,rib:Vector2,c:Color,a:float,u:float,join:bool):
	var k:=vertices.size()
	vertices.push_back(pos-rib)
	vertices.push_back(pos+rib)
	uv.push_back(Vector2(u,-1))
	uv.push_back(Vector2(u,1))
	c.a=clampf(a*brightness,0.,1.)
	shades.push_back(c)
	shades.push_back(c)
	if join:
		tris.push_back(k-2)
		tris.push_back(k-1)
		tris.push_back(k)
		tris.push_back(k)
		tris.push_back(k-1)
		tris.push_back(k+1)

func dart(a:Vector2,b:Vector2,w:float,c:Color,alpha:float,bias:float=.61):
	if alpha<.015 or w<.07:return
	var n:=(b-a).normalized().orthogonal()*w
	edge(a,n*.035,c,0.,0.,false)
	edge(a.lerp(b,bias),n,c,alpha,bias,true)
	edge(b,n*.014,c,alpha*.24,1.,true)

func star(p:Vector2,axis:Vector2,r:float,c:Color,a:float):
	if a<.012:return
	var n:=axis.orthogonal()
	dart(p-axis*r,p+axis*r,r*.57,c,a*.74,.5)
	dart(p-axis*r*1.45,p+axis*r*1.45,r*.076,c,a,.5)
	dart(p-n*r*.66,p+n*r*.66,r*.057,PEARL,a,.5)

func stroke(a:Vector2,b:Vector2,c:Vector2,width:float,color:Color,alpha:float,steps:int=14):
	if alpha<.012:return
	var count:=steps if not lite else maxi(4,steps/2)
	for j in count+1:
		var u:=float(j)/count
		var v:=a.lerp(b,u)
		var z:=b.lerp(c,u)
		var p:=v.lerp(z,u)
		var s:=sin(PI*u)
		edge(p,(z-v).normalized().orthogonal()*width*(.026+s*(.56+.65*u)),color,alpha*(.1+.9*smoothstep(0.,.36,u)),u,j>0)

func arc(center:Vector2,r:float,theta:float,sweep:float,flat:float,width:float,color:Color,alpha:float,tilt:float=.0):
	if alpha<.01:return
	var count:=12 if lite else 23
	for j in count+1:
		var u:=float(j)/count
		var v:=Vector2.from_angle(theta+u*sweep)
		var p:=center+(v*Vector2(1.,flat)*r).rotated(tilt)
		var tangent:=(v.orthogonal()*Vector2(1.,flat)).rotated(tilt)
		var s:=sin(u*PI)
		edge(p,tangent.orthogonal().normalized()*width*(.04+s),color,alpha*(.12+.88*s),u,j>0)

func shards(p:Vector2,d:Vector2,t:float,c:Color,amount:int,reach:float,fan:float,seed:float=0.):
	if t<0. or t>26.:return
	for i in (amount/2 if lite else amount):
		var k:=i*2.39996+seed
		var v:=d.rotated(sin(k)*fan)
		var z:=fract01(k*1.4761)
		var u:=t/(10.+15.*z)
		if u>=1.:continue
		var r=(.31+z*.85)*reach
		var point=p+v*r*glide(u)+Vector2.DOWN*u*u*34.
		dart(point-v*(.06+.23*z)*r*(1.-u),point,3.+6.*z,c,.96*(1.-u))
static func fract01(x:float) -> float:return x-floor(x)
