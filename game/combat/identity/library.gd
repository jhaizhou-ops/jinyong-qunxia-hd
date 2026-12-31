extends RefCounted
## Only the Dragon battle adapter may look up a role here. Save HeadNum,
## dialogue portraits and the common FNNN libraries retain their own IDs.
const FIRST=2000
const ROOT="res://combat/identity/"
static var index=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"index.json"))
static var fixes=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"fixes.json"))

static func asset(role,head):
	var entry=index.roles.get(str(role))
	if entry!=null and int(entry.head)==head:
		return int(entry.original) if entry.has("original") else FIRST+int(entry.bank)
	return -1

static func portrait(role,head):
	var entry=index.faces.get(str(role))
	if entry!=null and int(entry.head)==head:
		return int(entry.original) if entry.has("original") else FIRST+int(entry.bank)
	return -1

static func file(asset_id):
	return ROOT+"R%03d"%(asset_id-FIRST)

static func correction(path,frame):
	if not path.begins_with("res://combat/art/"):return null
	return fixes.get(path.get_file()+"/"+frame.get("paint_id",""))

# These are fingerprints of the original RGBA crops, independent of
# compression, byte alignment and the location of earlier frames in a bank.
static var reversed_paint=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"reversed.json"))

static func reversed_frame(path,f):
	return reversed_paint.has(path) and f.get("paint_id","") in reversed_paint[path]

static func orient(bank_id,book,path):
	if bank_id!=18 and bank_id!=1042:return
	for f in book["1"].tracks["SE" if bank_id==18 else "SW"]:
		if not reversed_frame(path,f):continue
		f.anchor[0]=f.rect[2]-f.anchor[0]
		for joint in f.bones:joint[0]=-joint[0]
		# Reflect the affine bone deltas in local space (M A M, M t).
		for phase in ["in","out"]:
			var coeff=f[phase]
			for i in range(0,coeff.size(),6):
				for j in [1,2,4]:coeff[i+j]=-coeff[i+j]
