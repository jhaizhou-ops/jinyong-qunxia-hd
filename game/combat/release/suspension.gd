extends RefCounted
## An exploration camera can have nested ALWAYS passes. Hiding its CanvasItem
## alone leaves those passes busy. Only restore cameras owned by this lease.
var cameras=[]
var owner_ref
var interactive=false

func cover(view):
	if not is_instance_valid(view):return
	owner_ref=weakref(view)
	if view.has_method("rest"):view.rest(1)   # 隔帧重画（scene_view.gd）正停着的子视口先放回，免得漏记
	interactive=view.interactive
	view.interactive=false
	_collect(view)

func _collect(node):
	if node is SubViewport and node.render_target_update_mode!=SubViewport.UPDATE_DISABLED:
		cameras.append([weakref(node),node.render_target_update_mode])
		node.render_target_update_mode=SubViewport.UPDATE_DISABLED
	for child in node.get_children():_collect(child)

func restore():
	for entry in cameras:
		var vp=entry[0].get_ref()
		if vp and vp.render_target_update_mode==SubViewport.UPDATE_DISABLED:
			vp.render_target_update_mode=entry[1]
	cameras.clear()
	if owner_ref:
		var view=owner_ref.get_ref()
		if view:view.interactive=interactive
		owner_ref=null
