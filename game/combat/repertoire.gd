extends "res://combat/dragon/internal.gd"
## Same-number magic in different games has no implied relationship. Only
## the approved classic aliases may take the corresponding original stroke.
const FISTS=[2,3,4,5,6,7,8,9,11,12,15,16,17,21,27,91]
const BLADES=[31,32,34,35,36,37,38,39,40,41,46,48,51,52,54,55,56,62,64,65,67]
const TOOLS=[69,70,71,72,73,77,78,82,83,87,88]
const LOCAL=[2,3,6,7,9,10,12,14,18,20,22,24,28,29,32,33,36,41,43,50,51,52,53,54,56,57,58,59,61,62,64,65,68,70,74,76,77,79,81,82,83,84,86,89,90,91,94,96,98,100,101,104,110,113]
static func resolve(f):
	if f.brushwork.item>=0:return -1
	if f.dragon_magic in LOCAL:return 200+f.dragon_magic
	if f.sequence:return -1
	var id=f.brushwork.num
	return id if id in FISTS or id in BLADES or id in TOOLS else -1

func sample(f):
	key=resolve(f)
	if not begin_line(f):return
	if key in FISTS:palm_form()
	elif key in BLADES:blade_form()
	elif key in TOOLS:implement()
	elif key==313 or (key>=268 and key<=286):implement_dragon()
	elif key>=289 and key!=296:inner_form()
	elif key>=250 and key<=265:dragon_saber()
	elif key>=228 and key<=243:dragon_sword()
	elif key>=200:dragon_hand()
	end_line(f)
