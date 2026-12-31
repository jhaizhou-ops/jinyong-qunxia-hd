extends RefCounted
## Touch and mouse navigation share an anchor in projected battlefield space.
## A second finger or a drag permanently cancels the tap for this contact.
var direct=preload("res://play/battle_direct.gd").new()
var fingers={}
var start=Vector2.ZERO
var dragged=false
var multi=false
var zone=""
var pan_mouse=false
var epoch=-1
var origin_panel=null
var kind=""
var zoom=1.
var offset=Vector2.ZERO
var camera_anchor=Vector2.ZERO

func reset():
	zoom=1.
	offset=Vector2.ZERO
	pan_mouse=false

func clear():
	direct.reset()
	reset()
	fingers.clear()
	zone=""
	dragged=false
	multi=false

func frame(stage):
	var r=stage.director
	var mount=stage.ui_box.get_parent()
	var end=stage.extent
	if stage.touch:end.y=mount.position.y
	else:end.x=mount.position.x
	return Rect2(Vector2(0,stage.safe.y+61.),end-Vector2(0,stage.safe.y+61.))

func navigate(stage,a,b,amount):
	if stage.preferences.values[0]==1 and not stage.player.units.is_empty():
		stage.director.navigate_steady(stage,a,b,amount)
		stage.pick_layer.queue_redraw()
		return
	var window=frame(stage)
	var factor=clampf(zoom*amount,1.,3.5)
	var center=window.get_center()
	offset=b-center-(a-center-offset)*(factor/zoom)
	zoom=factor
	var bound=window.size*.5*(factor-1.)
	offset=offset.clamp(-bound,bound)
	stage.pick_layer.queue_redraw()

func mouse(stage,ev):
	if ev is InputEventMouseButton:
		if ev.button_index==MOUSE_BUTTON_MIDDLE:
			pan_mouse=ev.pressed
			return true
		if ev.pressed and frame(stage).has_point(ev.position):
			if ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				navigate(stage,ev.position,ev.position,1.19 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1./1.19)
				return true
	elif ev is InputEventMouseMotion and pan_mouse:
		navigate(stage,ev.position-ev.relative,ev.position,1.)
		return true
	return false

func update(stage):
	if zone!="field" or multi or fingers.size()!=1 or epoch!=stage.epoch:return
	if not dragged and not direct.tracking and not direct.scanning and direct.can_adjust(stage) and stage.clock-direct.down_time>=18.:
		direct.drag(stage,fingers.values()[0])

func touch(stage,ev):
	var id=ev.index
	var p=ev.position
	if ev is InputEventScreenTouch and ev.pressed:
		if fingers.is_empty():
			epoch=stage.epoch
			start=p
			dragged=false
			multi=false
			kind=stage.ui_box.mode
			origin_panel=stage.ui_box.get_parent().position
			if stage.can_restore() and stage.restore_box().has_point(p):zone="restore"
			elif Rect2(origin_panel,stage.ui_box.size).has_point(p):zone="tray"
			else:zone="field"
			if zone=="field":direct.begin(stage,p)
			else:
				direct.forget()
				if zone=="tray":stage.ui_box.press_at(p-origin_panel)
		else:
			multi=true
			direct.cancel(stage)
			stage.ui_box.release_press()
		fingers[id]=p
		return
	if not fingers.has(id):return
	if ev is InputEventScreenDrag:
		var was=fingers[id]
		if p.distance_to(start)>11.:
			dragged=true
			stage.ui_box.release_press()
		if zone=="field":
			if fingers.size()==2:
				var other=fingers.values()[1 if id==fingers.keys()[0] else 0]
				var dist=was.distance_to(other)
				if dist>6.:navigate(stage,(was+other)*.5,(p+other)*.5,p.distance_to(other)/dist)
			elif not multi and fingers.size()==1:
				if direct.tracking or direct.scanning or (dragged and direct.can_adjust(stage) and (zoom<=1. or direct.from_marker)):
					direct.drag(stage,p)
				elif dragged:
					direct.forget()
					navigate(stage,was,p,1.)
		fingers[id]=p
		return
	fingers.erase(id)
	var held=zone=="tray" and stage.ui_box.held_preview(p-origin_panel)
	stage.ui_box.release_press()
	if held:return
	if ev.canceled or multi or epoch!=stage.epoch or kind!=stage.ui_box.mode:
		if ev.canceled and epoch==stage.epoch:direct.cancel(stage)
		return
	if direct.tracking or direct.scanning:
		direct.finish_drag(stage,p)
		return
	if zone=="tray":
		if absf(p.x-start.x)>73. and absf(p.y-start.y)<58.:
			var step=1 if p.x<start.x else -1
			if kind in ["pick","confirm"]:stage.ui_box.inspect_step(step)
			else:stage.ui_box.turn(step)
		elif not dragged and p.distance_to(start)<17.:stage.ui_box.choose_at(p-origin_panel)
		return
	if dragged or p.distance_to(start)>17.:
		direct.forget()
		return
	if zone=="restore":stage.restore_camera()
	elif zone=="field":
		direct.tap(stage,p)
