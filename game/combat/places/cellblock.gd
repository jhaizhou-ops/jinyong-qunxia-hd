extends RefCounted
## The S082 exploration mesh stops at z=32.5; the DOS fight is in the
## southern, disconnected cellblock. Extend the masonry in its own material
## channels without exposing that walkable-but-unmodelled room to exploration.
var st=SurfaceTool.new()
const X=Vector3.RIGHT
const Y=Vector3.UP
const Z=Vector3.BACK
func face(p,x,y,n,k,tone=Color.WHITE):
	for v in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,-1),Vector2(1,1),Vector2(-1,1)]:
		st.set_custom(0,tone)
		st.set_custom(1,Color(float(k),p.x*2.1+p.z*.83 if k==56 else 0.,1.,1.))
		st.set_custom(2,Color(n.x,n.y,n.z,1.))
		st.set_uv(Vector2((v.x+1.)*.5,(1.+v.y)*.5))
		st.add_vertex(p+x*v.x+y*v.y)
func block(p,x,y,z,k,tone=Color.WHITE):
	var a=X*x*.5
	var b=Y*y*.5
	var c=Z*z*.5
	for s in [-1.,1.]:
		face(p+a*s,c,b,X*s,k,tone)
		face(p+b*s,a,c,Y*s,k,tone)
		face(p+c*s,a,b,Z*s,k,tone)
func rod(p,q,r,k):
	var axis=(q-p).normalized()
	var a=axis.cross(X if absf(axis.x)<.76 else Z).normalized()
	var b=axis.cross(a)
	for i in 7:
		var v=(a*cos(i*TAU/7.)+b*sin(i*TAU/7.))*r
		var w=(a*cos((i+1)*TAU/7.)+b*sin((i+1)*TAU/7.))*r
		face((p+q+v+w)*.5,(v-w)*.5,(q-p)*.5,(v+w).normalized(),k)
func lamp(p):
	block(p,.26,.27,.26,54)
	rod(p,p+Y*1.35,.063,40)
	for i in 3:block(p+Y*(1.18+.086*i),.28+.12*i,.091,.28+.12*i,40)
	block(p+Y*1.41,.38,.07,.38,57)
	for d in [X,Z]:
		face(p+Y*1.72,d*.27,Y*.39,Z,56)
func chain(p,axis):
	var last=p
	for j in range(1,23):
		var t=j/22.
		var c=p+axis*t*3.68-Y*(.69*sin(t*PI))
		var u=Y*.052 if j%2==0 else axis.cross(Y)*.061
		for side in [-1.,1.]:
			rod(last,(last+c)*.5+u*side,.018,40)
			rod((last+c)*.5+u*side,c,.018,40)
		last=c
func mount(site):
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:st.set_custom_format(i,SurfaceTool.CUSTOM_RGBA_FLOAT)
	for x in range(23,38):
		for z in range(33,50):
			if site.venue.walk[z*64+x]==0:continue
			var p=Vector3(x,0,z)
			face(p,X*.501,Z*.501,Y,4)
			if not site.venue.walk[z*64+x-1]:
				var w=p-X*.62
				block(w+Y*.23,.3,.46,1.01,50)
				block(w+Y*2.73,.3,.31,1.01,51)
				for j in 5:rod(w+Z*(j-2)*.2,w+Z*(j-2)*.2+Y*2.73,.027,40)
				for h in [.59,1.96]:block(w+Y*h,.12,.081,1.01,41)
				if z%4==0:lamp(w+X*.18)
			if not site.venue.walk[(z-1)*64+x]:
				var w=p-Z*.55
				block(w+Y*1.32,1.02,2.71,.15,50)
				block(w+Y*.17,1.02,.34,.27,51)
				block(w+Y*2.61,1.02,.16,.32,53)
				if x%4==0:lamp(w+Z*.24)
			if not site.venue.walk[z*64+x+1] or not site.venue.walk[(z+1)*64+x]:block(p,1.,.06,1.,52)
	chain(Vector3(23.2,1.89,38.72),X)
	chain(Vector3(22.68,1.62,40.2),Z)
	var body=st.commit()
	for pair in [[site.scene_mats[0],site.L_MAIN],[site.scene_mats[1],site.L_AUX],[site.sun_mats[0],site.L_SUN],[site.thru_mats[0],site.L_THRU]]:
		site._instance(body,Transform3D.IDENTITY,pair[0],pair[1],site.main_vp)
