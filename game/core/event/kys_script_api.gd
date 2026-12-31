## 由 cifa2gd.py 生成：cifa 宿主函数 -> KysEvent 方法（出处 ScriptCifa.cpp registerEventFunctions），不要手改。
class_name KysScriptApi
extends KysScriptApiBase


func _init(p_ev: KysEvent) -> void:
	super(p_ev)


## REGISTER_CIFA(oldTalk)
func oldtalk(a0: int, a1: int, a2: int):
	var ret = await ev.oldTalk(a0, a1, a2)
	return _done("oldtalk", [a0, a1, a2], null)


## REGISTER_CIFA(addItem)
func additem(a0: int, a1: int):
	var ret = await ev.addItem(a0, a1)
	return _done("additem", [a0, a1], null)


## REGISTER_CIFA(modifyEvent)
func modifyevent(a0: int, a1: int, a2: int, a3: int, a4: int, a5: int, a6: int, a7: int, a8: int, a9: int, a10: int, a11: int, a12: int):
	var ret = await ev.modifyEvent(a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12)
	return _done("modifyevent", [a0, a1, a2, a3, a4, a5, a6, a7, a8, a9, a10, a11, a12], null)


## REGISTER_CIFA(isUsingItem)
func isusingitem(a0: int):
	var ret = await ev.isUsingItem(a0)
	return _done("isusingitem", [a0], ret)


## REGISTER_CIFA(askBattle)
func askbattle():
	var ret = await ev.askBattle()
	return _done("askbattle", [], ret)


## REGISTER_CIFA(tryBattle)
func trybattle(a0: int, a1: int):
	var ret = await ev.tryBattle(a0, a1)
	return _done("trybattle", [a0, a1], ret)


## REGISTER_CIFA(forceExit)
func forceexit():
	var ret = await ev.forceExit()
	return _done("forceexit", [], null)


## REGISTER_CIFA(changeMainMapMusic)
func changemainmapmusic(a0: int):
	var ret = await ev.changeMainMapMusic(a0)
	return _done("changemainmapmusic", [a0], null)


## REGISTER_CIFA(askJoin)
func askjoin():
	var ret = await ev.askJoin()
	return _done("askjoin", [], ret)


## REGISTER_CIFA(join)
func join(a0: int):
	var ret = await ev.join(a0)
	return _done("join", [a0], null)


## REGISTER_CIFA(askRest)
func askrest():
	var ret = await ev.askRest()
	return _done("askrest", [], ret)


## REGISTER_CIFA(rest)
func rest():
	var ret = await ev.rest()
	return _done("rest", [], null)


## REGISTER_CIFA(lightScene)
func lightscene():
	var ret = await ev.lightScene()
	return _done("lightscene", [], null)


## REGISTER_CIFA(darkScene)
func darkscene():
	var ret = await ev.darkScene()
	return _done("darkscene", [], null)


## REGISTER_CIFA(dead)
func dead():
	var ret = await ev.dead()
	return _done("dead", [], null)


## REGISTER_CIFA(inTeam)
func inteam(a0: int):
	var ret = await ev.inTeam(a0)
	return _done("inteam", [a0], ret)


## REGISTER_CIFA(setSubMapLayerData)
func setsubmaplayerdata(a0: int, a1: int, a2: int, a3: int, a4: int):
	var ret = await ev.setSubMapLayerData(a0, a1, a2, a3, a4)
	return _done("setsubmaplayerdata", [a0, a1, a2, a3, a4], null)


## REGISTER_CIFA(haveItemBool)
func haveitembool(a0: int):
	var ret = await ev.haveItemBool(a0)
	return _done("haveitembool", [a0], ret)


## REGISTER_CIFA(oldSetScenePosition)
func oldsetsceneposition(a0: int, a1: int):
	var ret = await ev.oldSetScenePosition(a0, a1)
	return _done("oldsetsceneposition", [a0, a1], null)


## REGISTER_CIFA(teamIsFull)
func teamisfull():
	var ret = await ev.teamIsFull()
	return _done("teamisfull", [], ret)


## REGISTER_CIFA(leaveTeam)
func leaveteam(a0: int):
	var ret = await ev.leaveTeam(a0)
	return _done("leaveteam", [a0], null)


## REGISTER_CIFA(zeroAllMP)
func zeroallmp():
	var ret = await ev.zeroAllMP()
	return _done("zeroallmp", [], null)


## REGISTER_CIFA(setRoleUsePoison)
func setroleusepoison(a0: int, a1: int):
	var ret = await ev.setRoleUsePoison(a0, a1)
	return _done("setroleusepoison", [a0, a1], null)


## REGISTER_CIFA(subMapViewFromTo)
func submapviewfromto(a0: int, a1: int, a2: int, a3: int):
	var ret = await ev.subMapViewFromTo(a0, a1, a2, a3)
	return _done("submapviewfromto", [a0, a1, a2, a3], null)


## REGISTER_CIFA(add3EventNum)
func add3eventnum(a0: int, a1: int, a2: int, a3: int, a4: int):
	var ret = await ev.add3EventNum(a0, a1, a2, a3, a4)
	return _done("add3eventnum", [a0, a1, a2, a3, a4], null)


## REGISTER_CIFA(playAnimation)
func playanimation(a0: int, a1: int, a2: int):
	var ret = await ev.playAnimation(a0, a1, a2)
	return _done("playanimation", [a0, a1, a2], null)


## REGISTER_CIFA(checkRoleMorality)
func checkrolemorality(a0: int, a1: int, a2: int):
	var ret = await ev.checkRoleMorality(a0, a1, a2)
	return _done("checkrolemorality", [a0, a1, a2], ret)


## REGISTER_CIFA(checkRoleAttack)
func checkroleattack(a0: int, a1: int, a2: int):
	var ret = await ev.checkRoleAttack(a0, a1, a2)
	return _done("checkroleattack", [a0, a1, a2], ret)


## REGISTER_CIFA(walkFromTo)
func walkfromto(a0: int, a1: int, a2: int, a3: int):
	var ret = await ev.walkFromTo(a0, a1, a2, a3)
	return _done("walkfromto", [a0, a1, a2, a3], null)


## REGISTER_CIFA(checkEnoughMoney)
func checkenoughmoney(a0: int):
	var ret = await ev.checkEnoughMoney(a0)
	return _done("checkenoughmoney", [a0], ret)


## REGISTER_CIFA(addItemWithoutHint)
func additemwithouthint(a0: int, a1: int):
	var ret = await ev.addItemWithoutHint(a0, a1)
	return _done("additemwithouthint", [a0, a1], null)


## REGISTER_CIFA(oldLearnMagic)
func oldlearnmagic(a0: int, a1: int, a2: int):
	var ret = await ev.oldLearnMagic(a0, a1, a2)
	return _done("oldlearnmagic", [a0, a1, a2], null)


## REGISTER_CIFA(addIQ)
func addiq(a0: int, a1: int):
	var ret = await ev.addIQ(a0, a1)
	return _done("addiq", [a0, a1], null)


## REGISTER_CIFA(setRoleMagic)
func setrolemagic(a0: int, a1: int, a2: int, a3: int):
	var ret = await ev.setRoleMagic(a0, a1, a2, a3)
	return _done("setrolemagic", [a0, a1, a2, a3], null)


## REGISTER_CIFA(checkRoleSexual)
func checkrolesexual(a0: int):
	var ret = await ev.checkRoleSexual(a0)
	return _done("checkrolesexual", [a0], ret)


## REGISTER_CIFA(addMorality)
func addmorality(a0: int):
	var ret = await ev.addMorality(a0)
	return _done("addmorality", [a0], null)


## REGISTER_CIFA(changeSubMapPic)
func changesubmappic(a0: int, a1: int, a2: int, a3: int):
	var ret = await ev.changeSubMapPic(a0, a1, a2, a3)
	return _done("changesubmappic", [a0, a1, a2, a3], null)


## REGISTER_CIFA(openSubMap)
func opensubmap(a0: int):
	var ret = await ev.openSubMap(a0)
	return _done("opensubmap", [a0], null)


## REGISTER_CIFA(setTowards)
func settowards(a0: int):
	var ret = await ev.setTowards(a0)
	return _done("settowards", [a0], null)


## REGISTER_CIFA(roleAddItem)
func roleadditem(a0: int, a1: int, a2: int):
	var ret = await ev.roleAddItem(a0, a1, a2)
	return _done("roleadditem", [a0, a1, a2], null)


## REGISTER_CIFA(checkFemaleInTeam)
func checkfemaleinteam():
	var ret = await ev.checkFemaleInTeam()
	return _done("checkfemaleinteam", [], ret)


## REGISTER_CIFA(play2Amination)
func play2amination(a0: int, a1: int, a2: int, a3: int, a4: int, a5: int):
	var ret = await ev.play2Amination(a0, a1, a2, a3, a4, a5)
	return _done("play2amination", [a0, a1, a2, a3, a4, a5], null)


## REGISTER_CIFA(play3Amination)
func play3amination(a0: int, a1: int, a2: int, a3: int, a4: int, a5: int, a6: int):
	var ret = await ev.play3Amination(a0, a1, a2, a3, a4, a5, a6)
	return _done("play3amination", [a0, a1, a2, a3, a4, a5, a6], null)


## REGISTER_CIFA(addSpeed)
func addspeed(a0: int, a1: int):
	var ret = await ev.addSpeed(a0, a1)
	return _done("addspeed", [a0, a1], null)


## REGISTER_CIFA(addMaxMP)
func addmaxmp(a0: int, a1: int):
	var ret = await ev.addMaxMP(a0, a1)
	return _done("addmaxmp", [a0, a1], null)


## REGISTER_CIFA(addAttack)
func addattack(a0: int, a1: int):
	var ret = await ev.addAttack(a0, a1)
	return _done("addattack", [a0, a1], null)


## REGISTER_CIFA(addMaxHP)
func addmaxhp(a0: int, a1: int):
	var ret = await ev.addMaxHP(a0, a1)
	return _done("addmaxhp", [a0, a1], null)


## REGISTER_CIFA(setMPType)
func setmptype(a0: int, a1: int):
	var ret = await ev.setMPType(a0, a1)
	return _done("setmptype", [a0, a1], null)


## REGISTER_CIFA(checkHave5Item)
func checkhave5item(a0: int, a1: int, a2: int, a3: int, a4: int):
	var ret = await ev.checkHave5Item(a0, a1, a2, a3, a4)
	return _done("checkhave5item", [a0, a1, a2, a3, a4], ret)


## REGISTER_CIFA(askSoftStar)
func asksoftstar():
	var ret = await ev.askSoftStar()
	return _done("asksoftstar", [], null)


## REGISTER_CIFA(showMorality)
func showmorality():
	var ret = await ev.showMorality()
	return _done("showmorality", [], null)


## REGISTER_CIFA(showFame)
func showfame():
	var ret = await ev.showFame()
	return _done("showfame", [], null)


## REGISTER_CIFA(openAllSubMap)
func openallsubmap():
	var ret = await ev.openAllSubMap()
	return _done("openallsubmap", [], null)


## REGISTER_CIFA(checkEventID)
func checkeventid(a0: int, a1: int):
	var ret = await ev.checkEventID(a0, a1)
	return _done("checkeventid", [a0, a1], ret)


## REGISTER_CIFA(addFame)
func addfame(a0: int):
	var ret = await ev.addFame(a0)
	return _done("addfame", [a0], null)


## REGISTER_CIFA(breakStoneGate)
func breakstonegate():
	var ret = await ev.breakStoneGate()
	return _done("breakstonegate", [], null)


## REGISTER_CIFA(fightForTop)
func fightfortop():
	var ret = await ev.fightForTop()
	return _done("fightfortop", [], null)


## REGISTER_CIFA(allLeave)
func allleave():
	var ret = await ev.allLeave()
	return _done("allleave", [], null)


## REGISTER_CIFA(checkSubMapPic)
func checksubmappic(a0: int, a1: int, a2: int):
	var ret = await ev.checkSubMapPic(a0, a1, a2)
	return _done("checksubmappic", [a0, a1, a2], ret)


## REGISTER_CIFA(check14BooksPlaced)
func check14booksplaced():
	var ret = await ev.check14BooksPlaced()
	return _done("check14booksplaced", [], ret)


## REGISTER_CIFA(backHome)
func backhome(a0: int, a1: int, a2: int, a3: int, a4: int, a5: int):
	var ret = await ev.backHome(a0, a1, a2, a3, a4, a5)
	return _done("backhome", [a0, a1, a2, a3, a4, a5], null)


## REGISTER_CIFA(setSexual)
func setsexual(a0: int, a1: int):
	var ret = await ev.setSexual(a0, a1)
	return _done("setsexual", [a0, a1], null)


## REGISTER_CIFA(shop)
func shop():
	var ret = await ev.shop()
	return _done("shop", [], null)


## REGISTER_CIFA(playMusic)
func playmusic(a0: int):
	var ret = await ev.playMusic(a0)
	return _done("playmusic", [a0], null)


## REGISTER_CIFA(playWave)
func playwave(a0: int):
	var ret = await ev.playWave(a0)
	return _done("playwave", [a0], null)

