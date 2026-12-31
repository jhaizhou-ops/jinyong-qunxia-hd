extends RefCounted
## Jobs own their input and output, never inspect a live Node or touch the GPU.
## The owning presenter joins outstanding groups on both cancellation and exit.
const Fighter=preload("res://combat/fighter.gd")
const Bank=preload("res://combat/release/cels.gd")
const Steps=preload("res://combat/breakdowns.gd")
const Score=preload("res://combat/cadence.gd")
var records=[]
var seen={}
var group=-1
var cursor=0

func add(path,f):
	if f==null:return
	var key=Bank.key(path,f)
	if Bank.resident.has(key) or seen.has(key):return
	seen[key]=true
	records.append([key,path,f,null])

func pose(head,mode,face,guard=false):
	var book=Fighter.bank(head)
	var style=str(mode) if book.has(str(mode)) else book.keys()[0]
	var axis=Fighter.DIRS[face]
	var slot="%d/%s/%s"%[head,style,axis]
	var path=Fighter.bank_path(head)
	for f in book[style].tracks[axis]:
		add(path,f)
		if guard:break
	if head>=1000:return
	for key in Fighter.retakes:
		if key.begins_with(slot+"/") and (not guard or key.ends_with("/0")):
			add("res://combat/art/retakes.bin",Fighter.retakes[key])
	if guard:return
	if head==5 and style=="1":
		for f in Fighter.tai[axis]:add("res://combat/art/F005-%s.bin"%axis,f)
	for f in Steps.table.get(slot,[]):add("res://combat/art/breakdowns.bin",f)
	for f in Score.table.get(slot,[]):add("res://combat/art/interposes.bin",f)

func decode(i):
	var row=records[i]
	row[3]=Fighter.decode(row[1],row[2])

func start(urgent=false):
	if not records.is_empty():
		group=WorkerThreadPool.add_group_task(decode,records.size(),mini(records.size(),3 if urgent else 2),urgent,"battle cels")

func done():
	if group<0:return true
	return WorkerThreadPool.is_group_task_completed(group)

func finish(limit=1000):
	if group>=0:
		WorkerThreadPool.wait_for_group_task_completion(group)
		group=-1
	for i in range(cursor,mini(cursor+limit,records.size())):
		var row=records[i]
		Bank.put(row[0],row[3])
		row[3]=null
		cursor+=1
	return cursor==records.size()

func discard():
	if group>=0:
		WorkerThreadPool.wait_for_group_task_completion(group)
		group=-1
	records.clear()
