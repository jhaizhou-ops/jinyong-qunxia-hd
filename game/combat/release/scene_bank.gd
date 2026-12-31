extends RefCounted
## Decode immutable exploration textures in a small group. All texture
## publication stays on the renderer's owning thread. Do not keep a second
## full scene bank alive beyond the battle that requested it.
var jobs=[]
func collect(view,art,local):
	for t in view.data.tex:
		if t.get("rt",false):continue
		var path=art+"/tex/%s.res"%t.id
		if t.has("store"):
			path=("res://world_dragon/texstore/" if local else "res://world/texstore/")+t.store+".res"
			if view.lite and not local and t.mips:
				var lite="res://world/texstore_mobile/%s.res"%t.store
				if ResourceLoader.exists(lite):path=lite
		jobs.append([t.id,path,t.mips,null,int(t.get("w",1))*int(t.get("h",1))])
	jobs.sort_custom(func(a,b):return a[4]>b[4])
	var group=WorkerThreadPool.add_group_task(decode,jobs.size(),3 if view.lite else 5,true,"battle location")
	WorkerThreadPool.wait_for_group_task_completion(group)
	for job in jobs:
		if job[3]:
			view.tex[job[0]]=ImageTexture.create_from_image(job[3])
			job[3]=null
	view.tex["_black"]=ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))

func decode(i):
	var rec=jobs[i]
	var im=ResourceLoader.load(rec[1],"Image",ResourceLoader.CACHE_MODE_IGNORE) as Image
	if not im:
		push_error("Missing location texture "+rec[1])
		return
	if not im.is_compressed():
		if im.get_format()==Image.FORMAT_RGB8:im.convert(Image.FORMAT_RGBA8)
		if rec[2] and not im.has_mipmaps():im.generate_mipmaps()
	rec[3]=im
