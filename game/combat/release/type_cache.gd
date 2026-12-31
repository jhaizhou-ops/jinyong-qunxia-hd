extends Node2D
## Exercise the real font/oversampling path before the first command.
## Cached glyphs are issued behind the opaque backdrop, two runs per tick.
var runs=[]
func begin(stage,ui):
	var names=""
	for slot in stage.player.units:
		if stage.battle.Brole[slot].Team==0:names+=stage.director.name_of(stage,slot)
	runs=[
		[ui.display,23,"回合指令用毒解毒醫療物品等待狀態休息自動"],
		[ui.display,26,"移動攻擊"],
		[ui.display,16,"我方敵方"],
		[ui.display,17,"生命內力體力"],
		[ui.regular,16,"0123456789 /傷毒行動中"],
		[ui.regular,17,"0123456789輕功步數等級選擇武功，查看攻擊範圍"],
		[ui.regular,14,"方向鍵選擇回車確認"],
		[ui.display,35,names]]
	z_index=-12
	stage.add_child(self)
func _draw():
	for j in 2:
		if runs.is_empty():break
		var line=runs.pop_front()
		draw_string(line[0],Vector2(10.,64.),line[2],HORIZONTAL_ALIGNMENT_LEFT,-1,line[1],Color.WHITE)
func _process(_delta):
	if runs.is_empty():queue_free()
	else:queue_redraw()
