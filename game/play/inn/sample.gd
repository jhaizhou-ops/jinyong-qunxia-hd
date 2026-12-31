extends RefCounted
## Only entered via --yuelai. Keep ordinary saves and starting inventory intact.
static func start(game):
	game.SAVE_DIR="user://samples/yuelai"
	game._new_core(0,game.DATA)
	var s = game.core.save
	game.core.event.openAllSubMap()
	s.TeamList=PackedInt32Array([0,1,2,-1,-1,-1])
	s.Rrole[1].CurrentHP=26
	s.Rrole[35].ExpForBook=146
	for id in [174,126,127,3,5,22,67,75,79,107,120,36]:
		game.core.event.addItemWithoutHint(id,500 if id==174 else (3 if id in [3,5,22] else 1))
	s.CurScene=40
	s.Where=1
	s.Sx=20
	s.Sy=30
	s.Mx=286
	s.My=221
	await game._run_kernel(func(): await game.core.map.after_load())
