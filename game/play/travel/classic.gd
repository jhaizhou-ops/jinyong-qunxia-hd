extends Node2D
## For original scenes awaiting an HD map. The same walker, events and UI run here.
static var sprites
var core
var s
var place
var walker
var render_size
var focus=null
var interactive=true
var input_hook
var unlock_hook
var _held={}
var width=16.
var az=PI/4
var el=.58
var S={"span":16.,"x":0.,"z":0.,"angle":PI/4,"elev":.58,"y":0.}
var phase=0.
var facing=3

func setup(kernel,legal):
	core=kernel
	s=kernel.save
	place=s.CurScene
	if not sprites:sprites=preload("res://play/travel/tiles.gd").new("smap")
	var mask=""
	for passable in legal:mask+="1" if passable else "0"
	walker=Walker.new(mask,[s.Sy,s.Sx])
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST

func apply_event_cells(_cells):queue_redraw()
func apply_event_pics(_pics):queue_redraw()
func update_camera():queue_redraw()
func ground(x,z):return s.sdata(place,4,clampi(roundi(z),0,63),clampi(roundi(x),0,63))/22.
func factor():return float(render_size.x)/S.span/25.456
func project_cell(p):
	var a=p.x-S.x
	var b=p.z-S.z
	return Vector2(render_size)*.5+Vector2((a-b)*18,(a+b)*9-(p.y-S.y)*22)*factor()
func pick_ground(screen):
	var q=(screen-Vector2(render_size)*.5)/factor()
	var height=S.y
	var point=Vector2.ZERO
	for i in 3:
		var v=(q.y+22*(height-S.y))/18.
		point=Vector2(S.x+v+q.x/36.,S.z+v-q.x/36.)
		height=ground(point.x,point.y)
	return point
func walk_to(x,z):walker.go(x,z)
func controls(ev):
	var axes={KEY_A:Vector2i.LEFT,KEY_LEFT:Vector2i.LEFT,KEY_D:Vector2i.RIGHT,KEY_RIGHT:Vector2i.RIGHT,KEY_W:Vector2i.UP,KEY_UP:Vector2i.UP,KEY_S:Vector2i.DOWN,KEY_DOWN:Vector2i.DOWN}
	if ev.keycode not in axes:return
	if ev.pressed:
		_held[ev.keycode]=true
		walker.cancel()
	else:_held.erase(ev.keycode)
	var sum=Vector2i.ZERO
	for k in _held:sum+=axes[k]
	walker.axes=sum.clamp(Vector2i(-1,-1),Vector2i.ONE)

func _process(dt):
	if not interactive:return
	walker.move(minf(.08,dt),PI/4,unlock_hook)
	if is_queued_for_deletion():return
	var hero=walker.hero
	var a=focus if focus!=null else hero
	var ease=1-exp(-dt*10)
	S.x=lerpf(S.x,a.x,ease)
	S.z=lerpf(S.z,a.z,ease)
	S.y=lerpf(S.y,ground(a.x,a.z)+1.25,ease)
	S.span=lerpf(S.span,width,ease)
	if hero.intent:facing=core.presenter._face(Vector2(hero.intent[0],hero.intent[1]))
	elif hero.look:facing=core.presenter._face(Vector2(hero.look[0]-hero.x,hero.look[1]-hero.z))
	phase=phase+dt*10 if hero.run else 0.
	queue_redraw()

func paint(id,pos,opacity=1.):
	var asset=sprites.tile(id)
	if not asset:return
	var scale_px=factor()*get_viewport_rect().size/Vector2(render_size)
	draw_texture_rect(asset[0],Rect2(pos*get_viewport_rect().size/Vector2(render_size)-asset[1]*scale_px,asset[0].get_size()*scale_px),false,Color(1,1,1,opacity))

func _draw():
	draw_rect(get_viewport_rect(),Color("10262b"))
	var hero=walker.hero
	var foot=project_cell(Vector3(hero.x,ground(hero.x,hero.z),hero.z))
	var objects=[]
	var area=Rect2(Vector2.ZERO,Vector2(render_size)).grow(150*factor())
	var radius=ceili(S.span*(.6+float(render_size.y)/render_size.x))+6
	for z in range(maxi(0,int(S.z)-radius),mini(64,int(S.z)+radius)):
		for x in range(maxi(0,int(S.x)-radius),mini(64,int(S.x)+radius)):
			var p=project_cell(Vector3(x,ground(x,z),z))
			if not area.has_point(p):continue
			paint(s.sdata(place,0,z,x)/2,p)
			var b=s.sdata(place,1,z,x)
			var c=s.sdata(place,2,z,x)
			var e=s.sdata(place,3,z,x)
			if b>0:objects.append([x+z,b/2,p])
			if c>0:objects.append([x+z+.1,c/2,p-Vector2(0,s.sdata(place,5,z,x)*factor())])
			if e>=0 and s.ddata(place,e,5)>0:objects.append([x+z+.2,s.ddata(place,e,5)/2,p])
	objects.append([hero.x+hero.z+.3,2501+facing*7+(1+int(phase)%6 if hero.run else 0),foot])
	objects.sort_custom(func(a,b):return a[0]<b[0])
	for obj in objects:
		var d=(obj[2]-foot)/factor()
		paint(obj[1],obj[2],.42 if obj[0]>hero.x+hero.z+1 and absf(d.x)<28 and d.y<65 else 1.)
