extends RefCounted
# The compiled roster is the cast for this release. Never count extra save keys,
# the guide, the player, old reserved slots or the number of invitations.
const R=preload("res://play/guren/roster.gd")
const NEED=80
const BASE="res://play/guren/"
const INVITE="請回初始竹舍找小姜，領悟絕招《江湖有故人》。"
static var atlas
static var guide
static func total():
 return R.GUESTS.size()
static func met(s):
 var n=0
 for guest in R.GUESTS:
  if s.guren.has(guest.key):n+=1
 return n
static func ready(s):
 return not s.guren_skill and s.guren.size()>=NEED and met(s)>=NEED
static func last(s):
 return not s.guren.has("127") and met(s)==total()-1
static func picture(file):
 var img=Image.new()
 var buf=FileAccess.get_file_as_bytes(BASE+file+".bin")
 if img.load_webp_from_buffer(buf)!=OK:return null
 img.generate_mipmaps()
 return ImageTexture.create_from_image(img)
static func icon():
 if not guide:guide=picture("PandaGuide")
 return guide
static func sheet():
 if not atlas:atlas=picture("sprites")
 return atlas
static func pose(node,foot,size,cell,flip=false,turn=0.,shade=Color.WHITE,squash=1.):
 var origin=Vector2((cell%3)*256, int(cell/3)*256)
 node.draw_set_transform(foot,turn,Vector2(-1 if flip else 1,squash))
 node.draw_texture_rect_region(sheet(),Rect2(-size*.5,-size*.973,size,size),Rect2(origin,Vector2(256,256)),shade)
 node.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
static func shadow(node,pt,w,amount):
 node.draw_set_transform(pt,0,Vector2(1.,.25))
 node.draw_circle(Vector2.ZERO,w*.39,Color(.045,.025,.018,.20*amount),true,-1,true)
 node.draw_circle(Vector2.ZERO,w*.27,Color(.045,.025,.018,.24*amount),true,-1,true)
 node.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
static var extra={}
static func tile(node,tex,pos,w,id,cols,unit,flip=false,angle=0.,alpha=1.,ratio=1.,feet=true):
 if not extra.has(tex):extra[tex]=picture(tex)
 var origin=Vector2((id%cols)*unit,int(id/cols)*unit)
 node.draw_set_transform(pos,angle,Vector2(-1. if flip else 1.,ratio))
 node.draw_texture_rect_region(extra[tex],Rect2(-w*.5,-w*(.98 if feet else .5),w,w),Rect2(origin,Vector2.ONE*unit),Color(1,1,1,clampf(alpha,0.,1.)))
 node.draw_set_transform(Vector2.ZERO,0.,Vector2.ONE)
