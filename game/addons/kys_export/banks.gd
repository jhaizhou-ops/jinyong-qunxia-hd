@tool
extends RefCounted
## Export overlays only. Source PCM and raw geometry stay available to the art pipeline.
const MAPS=["relief/compounds","dragon/compounds","relief/bluffs","relief/trail","relief/height","dragon/height"]
const QUALITY=7

static func build() -> Dictionary:
	var data={}
	for k in MAPS:
		var path="res://play/travel/"+k+".bin"
		if not FileAccess.file_exists(path):continue
		var raw=FileAccess.get_file_as_bytes(path)
		if raw.slice(0,4).get_string_from_ascii()=="GCPF":continue
		var tmp="user://kys-zstd-%s.tmp"%OS.get_process_id()
		var file=FileAccess.open_compressed(tmp,FileAccess.WRITE,FileAccess.COMPRESSION_ZSTD)
		if file:
			file.store_buffer(raw)
			file.close()
			var check=FileAccess.open_compressed(tmp,FileAccess.READ,FileAccess.COMPRESSION_ZSTD)
			if check and check.get_length()==raw.size() and check.get_buffer(raw.size())==raw:
				data[path]=FileAccess.get_file_as_bytes(tmp)
			if check:check.close()
			DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
		if not data.has(path):push_warning("Zstd validation failed; keeping original "+path)
	print("kys_export: verified zstd archives ",data.size())
	var script=ProjectSettings.globalize_path("res://../pipeline/export/soundbank.py")
	var folder=ProjectSettings.globalize_path("res://.godot/kys_audio")
	if not FileAccess.file_exists(script):
		push_warning("Missing soundbank.py; keeping original PCM")
		return data
	var python="python3"
	if OS.get_name()=="macOS" and FileAccess.file_exists("/usr/bin/python3"):python="/usr/bin/python3"
	var output=[]
	var err=OS.execute(python,[script,ProjectSettings.globalize_path("res://"),folder,str(QUALITY)],output,true)
	if err!=0:
		push_warning("Vorbis conversion failed; keeping original PCM: "+str(output).right(512))
		return data
	var n=0
	for ln in "\n".join(output).split("\n",false):
		if not ln.begins_with("BANK "):continue
		var fields=ln.split(" ",false)
		if fields.size()!=3:continue
		var base="res://"+fields[1]
		var pair=folder+"/"+fields[2]
		var bin=FileAccess.get_file_as_bytes(pair+"/audio.bin")
		var idx=FileAccess.get_file_as_bytes(pair+"/index.json")
		if bin.size()>4 and bin.slice(0,4).get_string_from_ascii()=="OggS" and not idx.is_empty():
			data[base+".bin"]=bin
			data[base+".json"]=idx
			n+=1
	if n!=3:push_warning("Incomplete audio cache; missing pairs remain PCM")
	print("kys_export: verified Vorbis banks ",n," q",QUALITY)
	return data
