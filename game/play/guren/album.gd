extends RefCounted
## Unlocked by the existing receipt. No extra award, map event or save flag.
const R=preload("res://play/guren/roster.gd")
const BASE="res://play/guren/"
# Additional illustrations have independent 3-byte tags, never save IDs.
# A fold can change illustration, caption, next action and sound together.
const FOLDS={
 "135":[
  ["135","點亮山路","gust","天黑了。你認得下山的路，身後卻有人在岔路口停了很久。"],
  ["L35","回頭望","fire","你點亮了那盞燈，把它掛在松枝上。\n走出好遠，風裡傳來一聲「多謝」。"],
  ["L35","再走一回","leaf","再回頭時，山腰又亮了一點。那人也把自己的燈，留在了下一個岔路口。"]
 ],
 "134":[
  ["134","翻棋盒","drawer","電子市場裡，翻了大半箱才找到的那張碟，回家沒兩天就讓老爹藏起來了。這次，他把象棋盒擱得特別高。"],
  ["X34","等到半夜","wood0","挪開兩枚棋子，底下果然閃過一道彩虹。先記好車馬炮的位置，明早還得原樣放回去。"],
  ["Y34","回頭看","switch","音箱擰到底，風扇開到最大。螢幕一亮，正要出門闖江湖，身後的門先開了。"],
  ["Z34","再玩一回","cup","老爹端著西瓜：「小聲點，別吵醒你媽。」\n他又探回頭來：「明天記得把我的馬放回去。」"]
 ],
 "131":[
  ["131","拔劍","leaf","你把劍翻了個面，想找熊貓兒留下的劍訣。鞘上只有兩個小字：無憂。"],
  ["W31","照一照","draw","一聲清響，雲霧散開。劍身映出千重山，卻不見半招劍法。"],
  ["W31","收劍","robe","你把劍轉向自己。這回看清了，熊貓兒說的那個人，就在劍裡。"]
 ],
 "133":[
  ["133","合起來","wood0","你拿出那尾木魚，另一尾從一隻毛茸茸的掌心滑過來。兩尾魚咔噠一聲，合成一個圓。"],
  ["X33","喊聲小蝦米","drip","橋下兩條魚，橋上兩個小蝦米。\n遠遠地，又有人在喊……"],
  ["X33","分開木佩","cup","「哎！」你們又一齊答應了。\n七公把兩摞碗往橋頭一擱：「正好，一人一半！」"]
 ],
 "001":[
  ["001","擰發條","roll","小橙子在桌上踱了兩步。船夫問你：「去上海，趕哪一年的船？」"],
  ["S01","再看一眼","hull","咔噠。窗外那盞船燈還沒走遠，黃浦江兩岸的燈已經全亮了。"],
  ["S01","倒轉發條","oar0","江上的輪渡鳴了一聲笛。有人隔著玻璃朝你揮手，身旁正好空著一個靠窗的位子。"]
 ],
 "127":[
  ["127","落筆","page","你想了半天，才在紙上寫下兩個字。"],
  ["P27","翻到扉頁","book","「回家。」墨痕慢慢洇開，成了一條通往竹舍的小路。"],
  ["127","重寫一遍","page","扉頁"]
 ],
 "125":[
  ["125","餵牠一口","bird","掌心才攤開，牠就從紅巾裡探出了頭，輕輕啄了啄你的指尖。"],
  ["F25","陪牠試飛","leaf","日子一天天過去，絨毛換成了翎羽。牠跳上松枝，望著你伸出的手，鼓了鼓翅膀。"],
  ["G25","吹哨喚回","gust","第一回，牠只敢飛到你的手上。這一回，牠飛過了整座光明頂。"],
  ["H25","再放飛","bird","一聲哨響，扶搖落回你臂上。牠銜來一枝梨花，輕輕放在你的掌心。"]
 ],
 "124":[
  ["124","解開繩結","robe","「我就知道你會先來這裡！」\n錦囊裡沙沙作響，還透著一股甜香。"],
  ["J24","分他一半","drawer","黑芝麻，白芝麻，是為陰陽。\n兩個人分著吃，皆大歡喜。"],
  ["J24","再包起來","cup","「那……散呢？」\n你剛掰了一下，芝麻酥就散了滿桌。\nJerry哥偷偷把大塊的推給了你。"]
 ]
}
const LEAVES={
 "135":["留盞燈","點亮山路","gust"],
 "134":["找光碟","翻棋盒","drawer"],
 "131":["看無憂","拔劍","leaf"],
 "133":["看木佩","合起來","wood0"],
 "001":["看橙子","擰發條","roll"],
 "127":["提筆","落筆","page"],
 "125":["養小隼","餵牠一口","bird"],
 "124":["看錦囊","解開繩結","robe"],
 "069":["翻到末頁","再翻一頁","leaf","風扇吹得作業嘩嘩響。整整一個夏天，只交了一朵桃花。","西瓜切好了。寫作業的事，吃完這一片再說。"],
 "035":["翻拳譜","再練一式","study","第一式，握拳。那時候，租來的一個鐘頭也得掰成兩半用。","第二式，出拳。鍵盤上那個磨白了的鍵，還記得你的手。","第三式……紙上只有一個小拳印。原來那年的你，把手也印在了這裡。"],
 "093":["入畫","沿溪走","drip","課本邊上，一筆鉛灰勾出了武當山。","溪水穿過書脊。那個背劍的小人，終於走出了課本。"],
 "025":["翻木徽","讀刻痕","wood0","木徽背面，一大一小兩個人。小的那隻手，刻得特別深。","「這裡刻歪了。」\n「沒歪。那是爹爹彎下腰來牽我。」"],
 "081":["翻滑鼠","撥滾珠","roll","喀噠。玻璃似的小球在掌心裡滾了一圈。","桌上的箭頭只挪了半寸，螢幕裡的小人卻跑了半個江湖。"],
 "098":["翻光盤","應一聲","load","光盤轉到某個角度，門口亮了。\n「吃飯啦！」","「來啦！」\n這一回，存檔只花了一瞬。飯還熱著。"],
 "090":["看湖月","再渡一回","oar0","一槳下去，月亮碎成了滿湖的金子。","船走遠了。你看，水裡又是一輪月。"],
 "028":["看雲","再坐一會","gust","不趕路了。陪你坐到那片雲，慢慢越過前面那座峰。","兩隻燕子先走了。我們再坐一會兒。"],
 "112":["聽海","再聽一回","tide","把貝殼貼近耳朵。聽，浪花正沿著沙灘，一層層追上來。","潮水退了，細沙簌簌地響。那天的海，今天也跟著你來了。"],
 "067":["搖鈴","再搖一下","bell","叮！老朋友來了。","隔著那麼多年，你還是一聽就認出了這聲招呼。"],
 "104":["搖團扇","再借陣風","robe","扇一搖，橋洞下的水便動了。從這裡再往東，風裡就有了潮氣。","過了一座橋，又是一座橋。扇骨上那顆小珍珠，是江口的第一盞燈。"],
 "002":["看玉佩","細看山河","get","玉裡有一座山，山裡有一座城。當年兩個人說要裝進口袋的江湖，如今就在你手上。","玉佩上又多了一點燈火。"],
 "077":["求一籤","再求一籤","roll"],
 "089":["展天書","翻一頁","page"],
 "050":["題酒詩","敬少年","pour"],
 "102":["讀劍詩","拂劍吟","draw"]
}
var key=""
var frame=0
var age=0.
var texture
var echo=""
var subtitle=""
var clip
var voice
var last_draw=""
var pick=RandomNumberGenerator.new()

func close():
 if is_instance_valid(voice) and voice.stream==clip:voice.stop()
 voice=null
 texture=null
 clip=null
 age=0.
 key=""

func load_leaf(id):
 var f=FileAccess.open(BASE+"leaves.bin",FileAccess.READ)
 if f==null:return null
 var n=f.get_32()
 if n<1 or n*7>f.get_length()-4:return null
 for i in n:
  var tag=f.get_buffer(3).get_string_from_ascii()
  var size=f.get_32()
  if size<=0 or size>f.get_length()-f.get_position():return null
  if tag!=id:
   f.seek(f.get_position()+size)
   continue
  var image=Image.new()
  if image.load_webp_from_buffer(f.get_buffer(size))!=OK:return null
  return ImageTexture.create_from_image(image)
 return null

func open(ui,p):
 close()
 key=p.key
 var step=ui.s.guren_falcon if key=="125" else 0
 texture=load_leaf(FOLDS[key][step][0] if key=="125" else key)
 if not texture:
  close()
  return
 frame=step-1
 play(ui,p,true)

# Use a spare shared voice so focus loss, pause and effects volume work as usual.
func sound(ui,cue):
 var host=ui.game.ensemble
 if host.suspended or host.levels[2]==0:return
 if cue!="tide":
  host.foley.play(cue,2,1.45 if cue=="bell" else 1.,-2.)
  return
 if is_instance_valid(voice) and voice.stream==clip:voice.stop()
 if not clip:clip=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(BASE+"tide.bin"))
 if not clip:return
 for slot in host.voices:
  if slot.playing:continue
  voice=slot
  slot.set_meta("group",2)
  slot.set_meta("trim",1.)
  slot.volume_linear=host._gain(2)
  slot.pitch_scale=1.
  slot.stream=clip
  slot.play()
  return

func play(ui,p,opening=false):
 if key=="" or key!=p.key:return
 var previous=frame
 frame=2 if key=="125" and frame==3 else frame+1
 age=0.
 var info=LEAVES[key]
 if FOLDS.has(key):
  var frames=FOLDS[key]
  var page=frames[frame%frames.size()]
  if not opening and page[0]!=frames[previous%frames.size()][0]:
   var next=load_leaf(page[0])
   if not next:
    frame=previous
    return
   texture=next
  sound(ui,page[2])
  subtitle=p.token
  echo=page[3]
  if key=="127" and frame%frames.size()==2:
   var count=0
   for guest in R.GUESTS:
    if ui.s.guren.has(guest.key):count+=1
   var author=ui.s.hero_name if ui.s.hero_name!="" else "小蝦米"
   echo="寫給一路同行的 %d 位故人，\n也寫給明天的我。\n落款：%s"%[count,author]
  if key=="125":
   if not opening:ui.s.guren_falcon=frame
   subtitle="扶搖　·　"+["雛隼","試翼","乘風","歸來"][frame]
   if previous==3 and frame==2:echo="這回不用你抬手，扶搖已借著山風直上雲霄。"
   if frame==3 and ui.s.guren.has("126"):echo+="你想起了雙子留給你的那壺酒。"
  ui.last_paint=[]
  ui.queue_redraw()
  return
 sound(ui,info[2] if key!="098" or frame%2==0 else "save")
 subtitle=p.token
 if key=="077":
  var choices=[]
  for guest in R.GUESTS:
   if not ui.s.guren.has(guest.key):choices.append(guest)
  subtitle="有緣再會"
  echo="這一籤上，寫滿了你見過的名字。故人已齊，今日宜重讀舊信。"
  if choices:
   var i=pick.randi_range(0,choices.size()-1)
   if choices[i].key==last_draw and choices.size()>1:i=(i+1)%choices.size()
   last_draw=choices[i].key
   var site=choices[i][ui.game.pack]
   subtitle="宜往　"+str(ui.names.scene[site.map])
   echo=site.hint
 elif key=="089":
  var groups={}
  var count=0
  for g in R.GUESTS:
   if ui.s.guren.has(g.key):
    var n=g[ui.game.pack].map
    if not groups.has(n):groups[n]=[]
    groups[n].append(g.name)
    count+=1
  var where=groups.keys()[frame%groups.size()]
  subtitle=str(ui.names.scene[where])+"　·　%d / %d"%[1+frame%groups.size(),groups.size()]
  var names=groups[where]
  var rows=[]
  for j in range(0,names.size(),3):
   rows.append("、".join(names.slice(j,j+3)))
  echo="\n".join(rows)+"\n\n走過 %d 處，相逢 %d 人。"%[groups.size(),count]
 elif key in ["050","102"]:
  var start=0 if key=="050" else 1
  subtitle="敬當年練拳的少年" if key=="050" else "仗劍長歌"
  echo=(p.lines[start]+p.lines[start+1]).replace("，","\n").replace("。","\n").strip_edges()
 else:
  echo=info[3+frame%(info.size()-3)]
  if key=="090":echo=info[3]
  if key=="002" and frame%2==1:
   var lit=0
   for g in R.GUESTS:
    if ui.s.guren.has(g.key):lit+=1
   echo="已經有 %d 盞燈火了。每一盞，都是一個在這裡等過你的人。"%lit
 ui.last_paint=[]
 ui.queue_redraw()

func tick(ui,dt):
 if key=="" or age>=4.8:return
 age=4.8 if ui.game.still_panels else minf(age+dt,4.8)
 if texture:ui.queue_redraw()

func picture(ui,box):
 var t=1. if ui.game.still_panels else age/4.8
 var beat=sin(t*PI)
 var size=texture.get_size()
 var zoom=1.+beat*(.078 if key in ["025","081","098","035"] else .034)
 var src=size/zoom
 var offset=(size-src)*Vector2(.5+.38*sin(t*TAU),.51)
 ui.draw_rect(box.grow(5),Color("0a151cb0"))
 ui.draw_rect(box.grow(3),Color("c49f62bb"),false,1.5,true)
 if key=="090" and beat>.001:
  # Only displace the reflection below the shore. The painted moon and buildings stay fixed.
  var cut=ceil(box.size.y*.57)
  var ratio=size/box.size
  ui.draw_texture_rect_region(texture,Rect2(box.position,Vector2(box.size.x,cut)),Rect2(Vector2.ZERO,Vector2(size.x,cut*ratio.y)))
  var stripe=cut
  while stripe<box.size.y:
   var thick=minf(3.,box.size.y-stripe)
   var v=stripe/box.size.y
   var shift=beat*beat*10.*smoothstep(.57,.8,v)*sin(v*93.-t*23.+sin(v*53.+t*4.))
   var dst=Rect2(box.position+Vector2(0,stripe),Vector2(box.size.x,thick+.35))
   var region=Rect2(Vector2(0,stripe*ratio.y),Vector2(size.x,thick*ratio.y))
   ui.draw_texture_rect_region(texture,dst,region)
   var a=.55;var b=.98
   dst.position.x+=dst.size.x*a
   dst.size.x*=b-a
   region.position.x+=size.x*a+shift
   region.size.x*=b-a
   ui.draw_texture_rect_region(texture,dst,region)
   stripe+=thick
 else:
  ui.draw_texture_rect_region(texture,box,Rect2(offset,src))
 ui.hits["leafAgain"]=box

func paint(ui,p):
 var w=ui.W;var h=ui.H
 var info=LEAVES[key]
 ui.header("故人拾遺",str(ui.names.scene[p[ui.game.pack].map]),"回原帖")
 var mid=(h+110.)*.5
 var left=maxf(66.,(w-1160.)*.5)
 var wide=w-left*2.
 var x=left;var y=mid;var width=wide
 if texture:
  var span=minf(wide if ui.tall else wide*.545,(h-520. if ui.tall else h-202.)*1.5)
  var box=Rect2(left,mid-span/3.,span,span*2./3.)
  if ui.tall:
   box.position=Vector2((w-span)*.5,maxf(157.,mid-span/3.-190.))
   y=(box.end.y+h)*.5
  else:
   x+=span+42.
   width-=span+42.
  picture(ui,box)
 else:
  width=minf(wide,720.)
  x=(w-width)*.5
 var lines=[]
 var fs=32 if key in ["050","102"] else 26
 var prose=LEAVES[key][4] if key=="090" and (age>=3.7 or ui.game.still_panels) else echo
 for line in prose.split("\n"):
  if line=="":lines.append("")
  else:lines.append_array(ui.wrap_lines(line,width-28.,fs))
 var leading=fs+12.
 var text_height=(lines.size()-1)*leading
 var start=y-text_height*.5-133.
 var face=ui.Dialogue.guest_face(p.key,p.model)
 ui.art(face,Rect2(x+width*.5-43.,start-53.,86.,84.))
 ui.mid(p.name,x,start+58.,width,23,ui.CELADON)
 ui.mid(subtitle,x,start+108.,width,35,ui.GOLD)
 ui.Binding.rule(ui,x+width*.15,start+145.,width*.7,true)
 var row=start+188.
 var verse=0
 for line in lines:
  var light=key in ["050","102"] and frame>0 and (frame-1)%4==verse
  ui.mid(line,x,row,width,fs,ui.GOLD if light else ui.IVORY)
  verse+=1
  row+=leading
 var button_y=minf(h-116.,row+13.)
 var action=FOLDS[key][frame%FOLDS[key].size()][1] if FOLDS.has(key) else info[1]
 var middle=x+width*.5
 var other=false
 for g in R.GUESTS:
  if g.key!=key and LEAVES.has(g.key) and ui.s.guren.has(g.key):
   other=true
   break
 if other:
  ui.btn("leafAction",action,middle-183.,button_y,176,70,1,24)
  ui.btn("leafNext","下一幅",middle+7.,button_y,176,70,0,24)
 else:ui.btn("leafAction",action,middle-113.,button_y,226,70,1,25)
