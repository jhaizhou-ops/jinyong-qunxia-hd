extends RefCounted
## Emission coordinates measured on the dressed release frame relative to the tile centre.
## NE, SE, NW, SW in DOS order. These only override effect sockets, not the actor or its handedness.
const TIP={
"0/3":[null,null,Vector2(-208,-339),null],
"4/3":[null,null,Vector2(-395,-260),null],
"6/2":[Vector2(315,-286),null,null,null],
"15/4":[Vector2(-68,-69),Vector2(224,-109),Vector2(-234,-105),Vector2(-264,-131)],
"32/4":[Vector2(372,-128),Vector2(277,-202),Vector2(-350,-367),Vector2(-379,-235)],
"34/4":[Vector2(54,-218),Vector2(57,-202),Vector2(-52,-215),Vector2(-57,-201)],
"37/3":[null,Vector2(235,-167),null,Vector2(-334,-173)],
"43/2":[Vector2(355,-314),null,null,null],
"56/4":[null,null,Vector2(-306,-453),null],
"57/2":[Vector2(253,-274),Vector2(180,-193),Vector2(-86,-314),Vector2(-277,-161)],
"62/4":[Vector2(253,-331),Vector2(204,-105),Vector2(-49,-331),Vector2(-217,-192)],
"71/4":[Vector2(370,-370),Vector2(289,-173),Vector2(-285,-317),Vector2(-276,-200)],
"80/4":[Vector2(244,-323),Vector2(220,-173),Vector2(-217,-340),Vector2(-217,-219)],
"88/4":[null,Vector2(322,-179),null,Vector2(-358,-199)],
"91/4":[null,Vector2(256,-161),null,Vector2(-260,-194)]
}
static func for_pose(actor):
	var options=TIP.get("%d/%d"%[actor.head,actor.style])
	if options and options[actor.face]!=null:return options[actor.face]*actor.launch_gain+Vector2(0.,actor.launch_lift)
	return actor.measured_tip
