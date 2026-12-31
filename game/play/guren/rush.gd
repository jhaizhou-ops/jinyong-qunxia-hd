extends Node2D
# Screen-space choreography; the battle grid, random stream and identities
# belong solely to the kernel. Each member gets a launch, a target and a hit.
const F=preload("res://play/guren/reunion.gd")
const GOLD=Color("ffd37b")
var stage
var caster
var targets=[]
var age=0.
var quiet=false
var snd
var launched={}
var landed={}
var total=0
var title_font
var start_clock=0.
var courier=-1
const FINISH=3.25
func play(s,req):
 stage=s
 title_font=s.font
 var p=s.player
 var d=s.director
 p.cancel()
 p.sync_units()
 p.named_magic=-1
 p.named_item=-1
 s.overlay.hide()
 d.panel=false
 d.casting=false
 d.moved=-1
 quiet=s.game.still_panels or s.preferences.values[1]==1
 total=F.total()
 for i in total:
  if F.R.GUESTS[i].key=="039":courier=i
 F.sheet()
 var box=Rect2()
 for hit in req.numbers:
  var br=s.battle.Brole[hit[0]]
  var pt=p.project_cell(br.X,br.Y)
  var a=p.units.get(hit[0])
  targets.append([pt,hit[1],a,hit[0]])
  var rect=d.actor_bounds(a) if a else d.bounds(pt)
  box=rect if not box.has_area() else box.merge(rect)
 caster=p.units.get(req.bnum)
 if caster:
  caster.setup(caster.head,1,s.battle.Brole[req.bnum].Face,caster.home,26.,3,0)
  d.aim(s,box.merge(d.actor_bounds(caster)),.90,16.)
 else:d.aim(s,box,.9,16.)
 start_clock=s.clock
 snd=AudioStreamPlayer.new()
 if p.mix.buses.size() and p.sound_enabled:
  add_child(snd)
  snd.bus=p.mix.buses[0]
  snd.volume_db=-2.
  snd.stream=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(F.BASE+"rally.bin"))
  snd.pitch_scale=s.SPEEDS[s.speed_index]
  snd.play()
 var close_up=false
 while age<4.52 and is_inside_tree():
  await get_tree().process_frame
  if not is_instance_valid(stage) or not is_inside_tree():return
  if snd.playing:
   snd.stream_paused=s.preferences.locked
   snd.pitch_scale=s.SPEEDS[s.speed_index]
  var next=(s.clock-start_clock)/60.
  if next<=age:continue
  age=next
  if not close_up and age>.56:
   d.aim(s,box.grow(150.),.86,27.)
   close_up=true
  if caster:caster.sample(clampf(age*48.-6.,-8.,56.) if age<1.3 else -99.)
  for k in targets.size():
   var a=targets[k][2]
   if not a:continue
   var t=age-1.20-k*.017
   var tap=fposmod(t,.177)*60.
   var active=1. if t>0. and age<2.94 else 0.
   if age>FINISH:
    tap=(age-FINISH)*60.
    active=1. if tap<24. else 0.
   var kick=1. if age<FINISH else 1.65
   if quiet:kick*=.2
   a.react(Vector2(-1. if int(t*5.)%2==0 else 1.,-.42),tap,22.*kick,active*kick)
   a.position=a.home+Vector2(0,-sin(PI*clampf((age-FINISH)/.49,0.,1.))*78.*kick)
   if s.battle.R(targets[k][3]).CurrentHP<=0:
    a.modulate.a=1.-smoothstep(3.64,4.13,age)
  queue_redraw()
 for v in targets:
  if v[2]:
   v[2].position=v[2].home
   v[2].modulate=Color.WHITE
   v[2].react(Vector2.ZERO,-1.,0.,0.)
   if s.battle.R(v[3]).CurrentHP<=0:v[2].hide()
 if caster:
  caster.setup(caster.head,-1,caster.face,caster.home,20.,3,-1,true)
  caster.sample(-99.)
 if snd.playing:snd.stop()
 if not snd.is_inside_tree():snd.free()
 d.overview(s)
 s.overlay.show()
 hide()

func word(text,at,size,color):
 var n=maxi(13,int(size))
 var pt=at-Vector2(title_font.get_string_size(text,0,-1,n).x*.5,-n*.33)
 draw_string_outline(title_font,pt,text,0,-1,n,maxi(3,int(n*.15)),Color(.105,.042,.02,color.a*.91))
 draw_string(title_font,pt,text,0,-1,n,color)

func burst(at,r,q,k):
 if q<=0. or q>=1.:return
 var a=1.-q
 var gold=Color(1.,.55,.15,a)
 draw_arc(at,r*(.1+q),0,TAU,38,Color(1.,.85,.51,a*.66),maxf(1.,r*.043*a),true)
 for j in 12:
  var v=Vector2.from_angle(j*TAU/12.+k*7.1)
  var end=at+v*r*(.75+.7*absf(sin(17.*j+k)))*sqrt(q)
  var root=at.lerp(end,.32+.68*q)
  var w=v.orthogonal()*r*.062*a
  if end.distance_squared_to(root)>.5:draw_line(root,end,gold if j%2 else Color(1.,.96,.68,a),maxf(1.,w.length()),true)

func fx(id,at,w,turn,alpha,flip=false):
 if alpha>.01:F.tile(self,"flare",at,w,id,2,384,flip,turn,alpha,1.,false)

func _draw():
 if not stage or targets.is_empty():return
 var view=stage.extent
 var unit=minf(view.x,view.y)
 var tr=stage.player.transform
 var fade=smoothstep(0.,.3,age)*(1.-smoothstep(3.32,4.21,age))
 draw_rect(Rect2(Vector2.ZERO,view),Color(.075,.04,.065,.16*fade))
 var marks=[]
 for v in targets:marks.append(tr*v[0])
 if caster and age<1.23:
  var origin=tr*caster.home
  for j in 3:
   var q=clampf((age-j*.12)/.84,0.,1.)
   draw_set_transform(origin,0,Vector2.ONE*Vector2(1.,.45))
   draw_arc(Vector2.ZERO,unit*(.08+.33*q),0,TAU,72,Color(1.,.76,.25,(1.-q)*.92),maxf(1.,(1.-q)*6),true)
   draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
  var a=smoothstep(.02,.2,age)*(1.-smoothstep(.47,.9,age))
  fx(2,origin-Vector2(0,unit*.16),unit*.51,age*4.-2.,a*.86)
  fx(1,origin-Vector2(0,unit*.48),unit*.145,.13,a*.89)
 var count=total
 var size=clampf(unit*.124,36.,165.)
 var beat=.0
 for k in targets.size():
  var center=marks[k]
  var q=clampf((age-.97-k*.06)/2.3,0.,1.)
  beat=sin(q*PI)
  fx(3,center-Vector2(0,size*.66),size*2.73,sin(age*13.+k)*.09,beat*.88,k%2==1)
  fx(2,center-Vector2(0,size*.63),size*2.61,age*10.+k,beat*.62)
 for i in count:
  var lead=i==count-1
  var guest=courier if lead and courier>=0 else count-1 if i==courier else i
  var side=1. if i%2==0 else -1.
  var seed=fposmod(i*.61803399,1.)
  var index=i%marks.size()
  var m=marks[index]
  var timing=float(i)/maxf(1.,count-2)
  var squad=mini(3,int(timing*4.))
  var at=FINISH if lead else 1.07+.477*squad+.284*fposmod(timing*4.,1.)
  if not lead:side=1. if (squad%2==0)==(i%5!=1) else -1.
  var duration=1.07 if lead else .65+.25*seed
  var t=age-at
  if t>=-duration:launched[F.R.GUESTS[guest].key]=true
  if t>=0:landed[F.R.GUESTS[guest].key]=true
  if t< -duration or t>.45:continue
  var q=clampf(1.+t/duration,0.,1.)
  var retreat=clampf(t/.45,0.,1.)
  var sz=size*(2.10 if lead else .72+.46*seed)
  var lane=cos(i*2.72+index*.134)
  var start=Vector2(-sz if side>0. else view.x+sz,clampf(m.y+lane*unit*.34,view.y*.16,view.y*.94))
  var end=m+Vector2(-side*sz*.35,sz*(lane*.57-.22))
  var phase=sin(PI*clampf((q-.57)/.61,0.,1.))
  var ground=start.lerp(end,q)
  var cell=[0,1,2,1][int(q*13.+seed*4.)%4]
  var hop=sz*.063*absf(sin(q*TAU*3.5))
  var angle=side*.06*sin(i+q*PI*6.)
  if lead:
   ground.y=m.y+sz*.42*(1.-q)
   phase=sin(q*PI)
   hop=phase*unit*.39
   cell=3 if q<.82 else 5
   angle=-side*(TAU*smoothstep(.2,.87,q) if not quiet else phase*.13)
  elif q>.61:
   hop=phase*sz*(.49+.61*seed)
   cell=3 if q<.88 else (4 if i%3 else 5)
  if t>0.:
   ground+=Vector2(-side*sz*(.1+1.75*retreat),lane*sz*retreat)
   hop=sz*(.6*sin(retreat*PI)+.32)
   if t>.17:cell=3
   angle-=side*retreat*.48
  var paw=ground-Vector2(0,hop)
  var alpha=1.-smoothstep(.09,.45,t)
  if quiet:alpha*=.88
  if q<.86:
   var from=paw-Vector2(side*sz*(.42+seed*.63),sz*.48)
   draw_line(from,paw-Vector2(0,sz*.48),Color(1.,.79,.41,.35),sz*.027,true)
  F.shadow(self,ground,sz,alpha*.66)
  var variant=0 if lead and courier>=0 else 1+(i*7+int(i/5))%6
  if variant>=3:
   F.pose(self,paw,sz,cell,side<0.,angle,Color(1.,.984,.94,alpha),1.+.042*lane)
  else:
   var step=2 if q>.69 or lead else int(14.*q+seed)%2
   F.tile(self,"punch",paw,sz,variant*3+step,3,192,side<0.,angle,alpha,1.+.042*lane)
  if t>0. and (i%3==0 or lead):
   burst(m-Vector2(0.,sz*.52),sz*(1.3 if lead else .72),t/(.53 if lead else .23),i)
 for k in targets.size():
  var at=marks[k]
  var impact=at-Vector2(0,size*.92)
  var time=age-1.10-.055*k
  if time>=0 and age<3.04:
   var u=fposmod(time,.244)/.244
   var n=floori(time/.244)
   var point=impact+Vector2(sin(n*8.1+k)*.45,cos(n*5.)*.51)*size
   fx(0,point,size*(1.08+u),n*3.7,.96*(1.-u*u))
   if n%2==0:fx(1,point-Vector2(0,size*.5*u),size*.73,cos(n)*.3,(1.-u)*.9)
  var elapsed=age-FINISH
  if elapsed>=0:
   var pop=clampf(elapsed/.34,0.,1.)
   fx(0,impact,size*(1.62+pop*3.16),-.4+.55*pop,1.-smoothstep(.07,.4,elapsed))
   var scale=1.-.32*smoothstep(.0,.23,elapsed)
   fx(1,impact-Vector2(0,elapsed*size*.64),size*1.38*scale,-.28,1.-smoothstep(.15,.65,elapsed))
  burst(at-Vector2(0.,size*.72),size*1.86,(age-FINISH)/.65,k)
  if age>FINISH:
   var alpha=1.-smoothstep(4.,4.49,age)
   var tx=at-Vector2(0.,size*(1.84+.47*(age-FINISH)))
   tx.x=clampf(tx.x,unit*.119,view.x-unit*.119)
   word("−%d"%targets[k][1],tx,unit*.057,Color(1.,.87,.59,alpha))
 if courier>=0 and age>=2.42 and age<3.61:
  var a=smoothstep(2.42,2.56,age)*(1.-smoothstep(3.34,3.61,age))
  var center=Vector2(view.x*.5,stage.safe.y+unit*.127)
  word("讓一讓！這單要超時啦！",center,unit*.043,Color(1.,.88,.46,a))
 if age<1.54:
  var alpha=smoothstep(.01,.24,age)*(1.-smoothstep(1.17,1.54,age))
  var center=Vector2(view.x*.5,stage.safe.y+unit*.099)
  var width=unit*.235
  for j in 6:
   var span=width*(1.02+.17*sin(j*8.23))
   var c=center+Vector2(unit*.021*sin(j*4.9),unit*(j-2.5)*.017)
   draw_line(c-Vector2(span,-2.),c+Vector2(span,2.),Color(.05,.047,.032,alpha*.59),unit*.033)
  draw_line(center-Vector2(width,.057*unit),center+Vector2(width,-.057*unit),Color(.99,.77,.41,alpha*.72),1.3)
  word("江 湖 有 故 人",center,unit*.047,Color(GOLD,alpha))
  word("%d 位故人　·　來也！"%count,center+Vector2(0.,unit*.079),unit*.031,Color(1.,.98,.81,alpha))
