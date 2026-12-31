extends MeshInstance3D
# Rigid, tapered two-segment wings; the outer feather fan trails the elbow.
var flight=ImmediateMesh.new()
var material=StandardMaterial3D.new()
var seconds=0.

func _ready():
	mesh=flight
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color=Color("182a30")
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func triangle(a,b,c):
	flight.surface_add_vertex(a)
	flight.surface_add_vertex(b)
	flight.surface_add_vertex(c)

func advance(dt,inn):
	seconds+=dt
	flight.clear_surfaces()
	flight.surface_begin(Mesh.PRIMITIVE_TRIANGLES,material)
	var roost=Vector3(199,2.84,222.5) if inn else Vector3(184.3,6.18,239.8)
	var span=.22 if inn else .44
	var fwd=Vector3(.2,.0,.98) if inn else Vector3(.735,.0,.678)
	var wing=fwd.cross(Vector3.UP)
	for i in 7:
		var group=i%3
		var phase=seconds*(7.1+.24*i)+i*2.93
		var rate=fmod(seconds*.118+.085,2.0)-.44
		var wave=sin(phase)*smoothstep(-.54,.2,cos(.49*phase))*.65+.12
		var glide=sin(phase-.92)*.44+.08
		var p=roost+span*(fwd*(rate*51.-1.58*i)+wing*(group*1.67+sin(.7*i)*2.)+Vector3.UP*(sin(i*4.2)*1.04+.4*sin(phase*.26)-.34*i))
		var w=span*(.69+.16*sin(1.87*i))
		var beak=p+fwd*w*.37
		var tail=p-fwd*w*.38
		for side in [-1.,1.]:
			var right=wing*side
			var hinge=p+right*w*.075
			var elbow=hinge+(right*cos(wave)+Vector3.UP*sin(wave)+fwd*.12)*w*.41
			var tip=elbow+(right*cos(glide)+Vector3.UP*sin(glide)-fwd*.32)*w*.56
			triangle(hinge,elbow,elbow-fwd*.19*w)
			triangle(hinge,elbow-fwd*.19*w,p-fwd*.16*w)
			triangle(elbow,tip,elbow-fwd*.19*w)
			triangle(beak,hinge,tail)
			triangle(p-fwd*w*.16,tail+right*w*.14,tail)
	flight.surface_end()
