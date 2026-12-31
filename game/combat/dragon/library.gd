extends RefCounted
## All public IDs are local to the save. Only an explicit record may share an original asset.
const Identity=preload("res://combat/identity/library.gd")
static var actors=JSON.parse_string(FileAccess.get_file_as_string("res://combat/dragon/actors.json"))
static var faces=JSON.parse_string(FileAccess.get_file_as_string("res://combat/dragon/faces.json"))
static var score=JSON.parse_string(FileAccess.get_file_as_string("res://combat/dragon/score.json"))
static var sheets=JSON.parse_string(FileAccess.get_file_as_string("res://combat/dragon/effects.json"))

static func face(head,role=-1):
	var special=Identity.portrait(role,head)
	if special>=0:return special
	var rec=faces.get(str(head),{})
	if rec.has("dragon"):return face(int(rec.dragon))
	if rec.has("original"):return int(rec.original)
	return 1000+head if rec.has("bytes") else -1

static func actor(head,role=-1):
	var special=Identity.asset(role,head)
	if special>=0:return special
	return int(actors.get(str(head),{}).get("asset",-1))

static func style(head,mode,role=-1):
	if Identity.asset(role,head)>=0:return mode
	return int(actors[str(head)].styles.get(str(mode),mode))

static func magic(id):
	return score.magic.get(str(id),{})
