extends RefCounted
## Coordinates inside navigation and the kernel are DOS (Mx,My). Only the renderer
## rotates them to chart east/south. Never call CanWalk while previewing a route.
const SIZE=480
const DIRECTIONS=[Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,0)]
static var grid
static var water=PackedByteArray()
static var last_entrances
static var last_earth
var logic
var save

# Prepare whole rows on the main thread. Game terrain is read-only during a
# batch. Nothing observes a partially built grid, including during a reload.
static var draft := {}

static func blocked(x:int,y:int,entrances:PackedInt32Array) -> bool:
	var i:=x*SIZE+y
	var sf:=KysMap.Surface[i]
	return not KysMap.can_step_on(x,y) or entrances[i]>=0 or (sf>=1692 and sf<=1700)

static func prepare(map,budget_usec:int) -> bool:
	var start:=Time.get_ticks_usec()
	if grid and last_entrances==map.Entrance and is_same(last_earth,KysMap.Earth):
		draft.clear()
		return true
	if draft.is_empty() or draft.doors!=map.Entrance or not is_same(draft.earth,KysMap.Earth):
		var next:=AStarGrid2D.new()
		next.region=Rect2i(0,0,SIZE,SIZE)
		next.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_NEVER
		next.default_compute_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
		next.default_estimate_heuristic=AStarGrid2D.HEURISTIC_MANHATTAN
		next.update()
		var wet_cells:=PackedByteArray()
		wet_cells.resize(SIZE*SIZE)
		draft={"grid":next,"water":wet_cells,"doors":map.Entrance.duplicate(),"earth":KysMap.Earth,"row":0}
	var building:AStarGrid2D=draft.grid
	var wet_cells:PackedByteArray=draft.water
	var doors:PackedInt32Array=draft.doors
	while draft.row<SIZE:
		var x:int=draft.row
		for y in SIZE:
			var i=x*SIZE+y
			wet_cells[i]=int(KysMap.water_tile(KysMap.Earth[i]))
			if blocked(x,y,doors):
				building.set_point_solid(Vector2i(x,y))
			elif wet_cells[i]:
				building.set_point_weight_scale(Vector2i(x,y),1.09)
		draft.row+=1
		if budget_usec>0 and Time.get_ticks_usec()-start>=budget_usec:return false
	last_entrances=doors
	last_earth=draft.earth
	water=wet_cells
	grid=building
	draft.clear()
	return true

func _init(kernel):
	logic=kernel.map
	save=kernel.save
	prepare(logic,0)

static func chart(cell):
	return Vector2(479-cell.x,cell.y)

static func cell_at(point):
	return Vector2i(479-roundi(point.x),roundi(point.y))

static func inside(cell):
	return cell.x>0 and cell.x<479 and cell.y>0 and cell.y<479

func wet(cell):
	return inside(cell) and water[cell.x*SIZE+cell.y]!=0

func here():
	return Vector2i(save.Mx,save.My)

func site_at(cell):
	return logic.Entrance[cell.x*SIZE+cell.y] if inside(cell) else -1

func terrain_path(goal):
	if not inside(goal) or grid.is_point_solid(goal):return []
	var start=here()
	if not grid.is_in_boundsv(start):return []
	var blocked=grid.is_point_solid(start)
	if blocked:grid.set_point_solid(start,false)
	var path=grid.get_id_path(start,goal)
	if blocked:grid.set_point_solid(start,true)
	return path

func plan(id):
	if id<0 or id>=save.Rscene.size() or not logic.CheckCanEnter(id):return {}
	var sc=save.Rscene[id]
	var result={}
	var seen=[]
	for door in [Vector2i(sc.MainEntranceX1,sc.MainEntranceY1),Vector2i(sc.MainEntranceX2,sc.MainEntranceY2)]:
		if door in seen or site_at(door)!=id:continue
		seen.append(door)
		for face in 4:
			var path=terrain_path(door-DIRECTIONS[face])
			if path.is_empty() or (result and path.size()>=result.path.size()):continue
			var sea=0
			for i in range(1,path.size()):
				if wet(path[i]):sea+=1
			result={"id":id,"path":path,"face":face,"door":door,"sea":sea,"land":path.size()-1-sea}
	return result

func step(cell):
	var face=DIRECTIONS.find(cell-here())
	if face<0 or not inside(cell) or site_at(cell)>=0 or not KysMap.can_step_on(cell.x,cell.y):return false
	if not logic.CanWalk(cell.x,cell.y):return false
	save.MFace=face
	save.Mx=cell.x
	save.My=cell.y
	return true
