extends "res://world/walker.gd"
## 长乐帮的出生格本身是门扇。仅允许从出生格走出，离开后不能穿回门扇。
var entry_cell: int

func _init(walk: String,entry: Array) -> void:
	super(walk,entry)
	entry_cell=id(entry[0],entry[1])

func legal(x: float,z: float) -> bool:
	if here()==entry_cell and id(x,z)==entry_cell:
		return true
	return super.legal(x,z)
