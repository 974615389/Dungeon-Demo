extends Control

const GOLD = Color("ffda91")
const PALE = Color("e9eff7")
const DIM = Color("abbfce")
const TEAL = Color("82efd2")
const DARK = Color("091529ec")
const LINE = Color("997648")
const COLORS = [Color("f9fcff"),Color("5bf896"),Color("49adff"),Color("ff5e57"),Color("181327")]
const NAMES = ["白","绿","蓝","红","黑"]
const LANDS = ["露珠水道","青苔树海","霜晶矿坑","赤叶深谷","暮夜龙窟"]
const ROOMS = ["公会","水镜入口","浅滩","旅人营地","藤蔓密室","回声长廊","辉石库房","蘑菇林","树根宝库","月泉营地","王座之间"]
const ROUTE = [1,2,3,5,7,9,10]
const SIDE = {3:4,5:6,7:8}
const MOBS = [2,5,7]
const BEASTS = ["嫩芽史莱姆","暮翼蝙蝠","苔帽小菇","冠冕史莱姆","霜晶狼","赤翼幼龙"]
const MAXHP = [125,92,84,90]
const FULL = Rect2(0,0,1152,648)
const ARGS_GALLERY = "--world-gallery"
var test = "--world-test" in OS.get_cmdline_user_args()
var gallery = ARGS_GALLERY in OS.get_cmdline_user_args() or "--shot" in OS.get_cmdline_user_args()
var integration = "--journey-check" in OS.get_cmdline_user_args()
var isolated = test or gallery
var save_path = ""
var font = SystemFont.new()
var serif = SystemFont.new()
var tex = {}
var pixel = preload("res://pixels.gd").new()
var battle
var clock = 0.0
var fade = 0.0
var transit = 0.0
var modal = ""
var headline = ""
var detail = ""
var action = ""
var pending = -1
var profile = {"clears":[0,0,0,0,0],"gold":0,"log":[],"trial":false,"run":{}}
var room = 0
var tier = 0
var hp = MAXHP.duplicate()
var sp = [1,1,1,1]
var done = []
var position_on_map = Vector2(482,454)
var facing = 0
var step = 0.0
var walking = false
var following = []
var leader = 0
var goal = null
var objects = []
var nearest = null
var notice = ""
var notice_time = 0.0
var save_error = false
var in_trial = false
var journal_page = 0

func _ready():
	font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
	serif.font_names = PackedStringArray(["KaiTi","SimSun"])
	serif.font_weight = 700
	for key in ["guild","caves","den","ruins","beasts","ninja_blue","samurai_blue"]:
		var img=Image.load_from_file(ProjectSettings.globalize_path("res://"+key+".png"))
		tex[key]=ImageTexture.create_from_image(img)
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	battle=preload("res://battle.tscn").instantiate()
	battle.testing=isolated
	add_child(battle)
	battle.finished.connect(on_finished)
	hide_battle()
	save_path=ProjectSettings.globalize_path("res://").path_join("../Saves/").simplify_path()
	if integration: save_path=OS.get_environment("TEMP").path_join("dungeon-check-"+str(OS.get_process_id()))
	save_path=save_path.trim_suffix("/")+"/"
	if not isolated: load_game()
	if profile.run.is_empty():
		place(0,Vector2(481,481))
	else:
		tier=int(profile.run.tier)
		hp=profile.run.hp.duplicate()
		sp=profile.run.sp.duplicate()
		done=profile.run.done.duplicate()
		place(int(profile.run.room),Vector2(322,363))
		tell("已恢复上次的探索进度")
	if integration: journey()
	if test: check()
	if gallery: snapshots()

func hide_battle():
	battle.hide()
	battle.process_mode=Node.PROCESS_MODE_DISABLED

func rank_level():
	var n=1
	while n<5 and profile.clears[n-1]>=5: n+=1
	return n

func strength():
	var lv=rank_level()
	return lv+int(profile.clears[lv-1]>=2)

func load_game():
	for path in ["guild.json","guild.bak"]:
		if not FileAccess.file_exists(save_path+path): continue
		var d=JSON.parse_string(FileAccess.get_file_as_string(save_path+path))
		if typeof(d)==TYPE_DICTIONARY and d.has_all(["clears","log","gold","run","trial"]) and d.clears.size()==5:
			profile=d
			profile.gold=int(d.gold)
			for i in 5: profile.clears[i]=int(d.clears[i])
			if not d.run.is_empty():
				for key in ["hp","sp","done"]:
					for j in d.run[key].size(): d.run[key][j]=int(d.run[key][j])
			return

func save():
	profile.run={"tier":tier,"room":room,"hp":hp,"sp":sp,"done":done} if room else {}
	if isolated: return
	save_error=true
	if DirAccess.make_dir_recursive_absolute(save_path)!=OK: return
	var tmp=save_path+"guild.tmp"
	var path=save_path+"guild.json"
	var f=FileAccess.open(tmp,FileAccess.WRITE)
	if not f: return
	f.store_string(JSON.stringify(profile))
	f.flush()
	if f.get_error()!=OK: return
	f.close()
	if FileAccess.file_exists(path):
		if DirAccess.copy_absolute(path,save_path+"guild.bak")!=OK: return
	save_error=DirAccess.rename_absolute(tmp,path)!=OK

func register_event(event):
	profile.log.push_front(Time.get_datetime_string_from_system(false,true).substr(5,11)+"    "+NAMES[tier]+"门    "+event)

func enter_gate(i):
	if room or i<0 or i>=rank_level(): return
	tier=i
	done=[]
	hp=MAXHP.duplicate()
	sp=[1,1,1,1]
	register_event("入场登记")
	place(1,Vector2(316,358))
	transit=0.66
	save()
	tell("公会已登记入场   ·   向右探索，清除三处魔物")

func leave(reason):
	if not room: return
	var note="公会已登记离场，保留已拾取的金币。"
	if reason=="通关":
		if not 10 in done: return
		profile.clears[tier]+=1
		var count=profile.clears[tier]
		var reward=50*(tier+1)
		profile.gold+=reward
		note="第 %d 次通关   ·   公会赏金 %d 金币"%[count,reward]
		if count==1: note+="\n首次通关，获得「%s色 · %d 级冒险者凭证」"%[NAMES[tier],tier+1]
		elif count==5 and tier<4: note+="\n晋升至 %d 级，开放%s色传送门。"%[tier+2,NAMES[tier+1]]
		elif count<5 and tier<4: note+="\n再通关 %d 次，开放%s色传送门。"%[5-count,NAMES[tier+1]]
		if count==2: note+="\n小队战力提升，可快速解决低级小怪。"
	register_event("离场登记 · "+reason)
	place(0,Vector2(474,476))
	save()
	dialog("report",NAMES[tier]+"门"+reason+"  ·  离场登记",note,"返回大厅")

func tell(msg):
	notice=msg
	notice_time=3.3

func dialog(kind,title,body,ok="确认"):
	modal=kind
	headline=title
	detail=body
	action=ok
	goal=null
	walking=false

func place(id,p):
	room=id
	position_on_map=p
	facing=0
	following=[]
	for j in 3: following.append([p+Vector2((1 if p.x<840 else -1)*58*(j+1),14),0])
	goal=null
	walking=false
	fade=0.24
	transit=0.0
	notice_time=0
	rebuild()

func add_obj(kind,p,caption,id=-1):
	objects.append({"kind":kind,"p":p,"caption":caption,"id":id})

func portal(i):
	return Vector2(180+i*198,304)

func rebuild():
	objects=[]
	nearest=null
	if not room:
		for i in 5: add_obj("portal",portal(i),NAMES[i]+"色传送门",i)
		add_obj("log",Vector2(135,506),"登记官")
		add_obj("dwarf",Vector2(975,511),"矮人 · 布洛克")
		return
	if room in ROUTE:
		var k=ROUTE.find(room)
		add_obj("exit" if k==0 else "door",Vector2(119,364),"离场" if k==0 else "返回",0 if k==0 else ROUTE[k-1])
		if k<6: add_obj("door",Vector2(1033,364),"前往 "+ROOMS[ROUTE[k+1]],ROUTE[k+1])
		if room in SIDE: add_obj("door",Vector2(576,216),"支路 · 宝箱",SIDE[room])
	else:
		add_obj("door",Vector2(576,526),"返回 "+ROOMS[SIDE.find_key(room)],SIDE.find_key(room))
	if room in done: return
	if room in MOBS or room==10:
		add_obj("mob",Vector2(605,365),"挑战 "+beast_name(),beast())
	elif room in [3,9]: add_obj("rest",Vector2(606,403),"补给点 · 全队恢复")
	elif room in SIDE.values(): add_obj("chest",Vector2(576,320),"开启宝箱")

func beast():
	if room==10: return [3,4,4,5,5][tier]
	return (MOBS.find(room)+tier)%3

func beast_name():
	if room==10: return ["冠冕史莱姆","月林狼王","霜晶狼王","赤翼幼龙","暮夜炎龙"][tier]
	return BEASTS[beast()]

func quick_ok():
	return room in MOBS and strength()>tier+1

func travel(dest):
	if room in MOBS and not room in done and dest>room:
		tell("通路被魔物挡住，先解决本房间的敌人。")
		return
	if dest==10 and not all_cleared():
		tell("三处魔物尚未清除。")
		return
	var p=Vector2(251 if dest>room else 902,365)
	if dest in SIDE.values(): p=Vector2(469,458)
	if room in SIDE.values(): p=Vector2(448,277)
	place(dest,p)
	save()

func all_cleared():
	for j in MOBS:
		if j not in done: return false
	return true

func interact(obj):
	if obj==null: return
	var i=obj.id
	match obj.kind:
		"portal":
			if i>=rank_level():
				dialog("report","尚未获得入场资格","先通关%s色传送门 5 次   ·   当前 %d / 5"%[NAMES[i-1],profile.clears[i-1]],"知道了")
			else:
				pending=i
				dialog("enter",NAMES[i]+"门  ·  "+LANDS[i],"公会入场登记    /    %d 级    /    通关 %d 次\n十间地下城，清除三处魔物后挑战首领。"%[i+1,profile.clears[i]],"登记并传送")
		"log": journal()
		"dwarf":
			if rank_level()<3:
				dialog("report","矮人同伴 · 布洛克","等你们拿到蓝门入场资格，我就带你们去祖炉。\n那里的碑石守卫，还认得我家的印记。","下次再来")
			else: dialog("trial","布洛克的祖炉试炼","挑战碑石守卫。首次胜利获 250 金币。\n独立试炼不计入传送门通关次数。","接受试炼")
		"exit": withdraw()
		"door": travel(i)
		"rest","chest":
			if room in done: return
			if obj.kind=="rest":
				hp=MAXHP.duplicate()
				sp=[3,3,3,3]
				tell("补给完成   ·   全队复苏，生命和专注已回满")
			else:
				var n=(tier+1)*20+room
				profile.gold+=n
				for j in 4: sp[j]=mini(3,sp[j]+1)
				tell("宝箱   ·   获得 %d 金币，四人专注 +1"%n)
			done.append(room)
			rebuild()
			save()
		"mob":
			if quick_ok():
				dialog("quick",beast_name(),"战力 %d 高于魔物等级 %d，可直接获胜。\n按 F 也可以手动战斗。"%[strength(),tier+1],"快速战斗")
			else: fight(false)

func fight(trial):
	in_trial=trial
	var boss=room==10
	var life=[175,219,251,288,329][tier] if boss else [82,95,106][beast()]+tier*14
	var data={"name":beast_name(),"life":life,"sprite":beast(),"last":boss,"bonus":(strength()-1)*3,
		"heavy":(23 if boss else 11)+tier*5,"burst":(12 if boss else 6)+tier*3,
		"health":hp,"focus":sp,"place":NAMES[tier]+"门   /   "+ROOMS[room]}
	if trial:
		data={"name":"碑石守卫","sprite":-1,"life":365,"heavy":48,"burst":26,"health":MAXHP,"focus":[1,1,1,1],"last":true,"place":"布洛克   /   祖炉试炼","bonus":0}
	modal=""
	goal=null
	battle.process_mode=Node.PROCESS_MODE_INHERIT
	battle.show()
	battle.configure(data)

func on_finished(victory,health,focus):
	hide_battle()
	if in_trial:
		in_trial=false
		if victory and not profile.trial:
			profile.gold+=250
			profile.trial=true
			save()
			dialog("report","祖炉的印记","布洛克收回了家族的印记。获得 250 金币。","完成")
		return
	if not victory:
		leave("战败")
		return
	hp=health.duplicate()
	if hp[leader]==0: cycle()
	sp=focus.duplicate()
	defeat()

func defeat():
	if room in done: return
	done.append(room)
	if room==10:
		leave("通关")
	else:
		var coins=7*(tier+1)
		profile.gold+=coins
		tell("魔物已清除    ·    金币 +%d    ·    向右前进"%coins)
		rebuild()
		save()

func withdraw():
	dialog("withdraw","使用返程石","传送回公会并登记离场。保留金币，本次不计通关。","确认撤离")

func journal():
	journal_page=0
	dialog("journal","冒险者公会  ·  登记簿","","关闭")

func confirm():
	var choice=modal
	modal=""
	match choice:
		"enter": enter_gate(pending)
		"withdraw": leave("撤离")
		"trial": fight(true)
		"quick":
			if quick_ok(): defeat()
func cycle():
	for j in 4:
		leader=(leader+1)%4
		if room==0 or hp[leader]>0: return

func direction(v):
	if absf(v.x)>absf(v.y): return 3 if v.x>0 else 2
	return 0 if v.y>0 else 1

func _process(delta):
	if battle.visible: return
	clock+=delta
	fade=maxf(0,fade-delta)
	transit=maxf(0,transit-delta)
	notice_time=maxf(0,notice_time-delta)
	queue_redraw()
	if modal!="" or gallery or test: return
	var v=Vector2(int(Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT))-int(Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT)),int(Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))-int(Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP)))
	if v!=Vector2.ZERO: goal=null
	drive(v,delta)

func drive(v,delta):
	var dist=delta*(438 if Input.is_key_pressed(KEY_SHIFT) else 298)
	if goal!=null:
		v=goal.p-position_on_map
		if v.length()<=(79 if goal.kind!="ground" else 3):
			var reached=goal
			goal=null
			walking=false
			if reached.kind!="ground": interact(reached)
			return
		dist=minf(dist,v.length())
	walking=v!=Vector2.ZERO
	if walking:
		facing=direction(v)
		step+=dist/17
		position_on_map=(position_on_map+v.normalized()*dist).clamp(Vector2(98,213),Vector2(1054,542))
		var prev=position_on_map
		for follower in following:
			var gap=prev-follower[0]
			if gap.length()>52:
				follower[0]=prev-gap.normalized()*52
				follower[1]=direction(gap)
			prev=follower[0]
	nearest=null
	var best=106.0
	for obj in objects:
		var d=position_on_map.distance_to(obj.p)
		if d<best:
			best=d
			nearest=obj

func _input(e):
	if battle.visible: return
	var click=e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT
	var key=e.keycode if e is InputEventKey and e.pressed and not e.echo else KEY_NONE
	if key==KEY_NONE and not click: return
	var p=e.position if click else Vector2.ZERO
	get_viewport().set_input_as_handled()
	if modal!="":
		if key==KEY_ESCAPE or (key==KEY_J and modal=="journal") or (key==KEY_M and modal=="map") or (click and Rect2(676,493,128,46).has_point(p)): modal=""
		elif modal=="journal" and (key in [KEY_LEFT,KEY_RIGHT] or (click and p.y>=430 and p.y<477)):
			journal_page=clampi(journal_page+(1 if key==KEY_RIGHT or (click and p.x>576) else -1),0,maxi(0,ceili(profile.log.size()/4.0)-1))
		elif modal=="quick" and (key==KEY_F or (click and Rect2(347,390,458,54).has_point(p))): fight(false)
		elif key in [KEY_ENTER,KEY_E,KEY_SPACE,KEY_KP_ENTER] or (click and Rect2(348,493,308,46).has_point(p)): confirm()
		return
	if key in [KEY_ENTER,KEY_E,KEY_SPACE,KEY_KP_ENTER]:
		if nearest!=null:
			goal=null
			interact(nearest)
		else: tell("走近目标按 E 互动，也可直接点击目标。")
	elif key==KEY_TAB: cycle()
	elif key==KEY_J or (click and Rect2(886,16,120,44).has_point(p)): journal()
	elif room and (key==KEY_M or (click and Rect2(810,74,323,83).has_point(p))): dialog("map","探索路线","","继续探索")
	elif room and (key==KEY_ESCAPE or click and Rect2(1015,16,118,44).has_point(p)): withdraw()
	elif click and not room and Rect2(1015,16,118,44).has_point(p): battle.toggle()
	elif click:
		for obj in objects:
			var h=152 if obj.kind=="portal" else (190 if obj.kind=="mob" and room==10 else 137)
			var bottom=79 if obj.kind=="portal" else 32
			if Rect2(obj.p-Vector2(85,h),Vector2(170,h+bottom)).has_point(p):
				if position_on_map.distance_to(obj.p)<106: interact(obj)
				else: goal=obj
				return
		goal={"kind":"ground","p":p.clamp(Vector2(98,213),Vector2(1054,542))}

func panel(x,y,w,h,b=LINE,bg=DARK):
	var r=Rect2(x,y,w,h)
	draw_rect(r,bg)
	draw_rect(r,b,false,1)
	for pt in [r.position,r.end]:
		draw_rect(Rect2(pt-Vector2(2,2),Vector2(4,4)),b)

func words(x,y,s,size=17,c=PALE,w=-1,classic=false):
	var face=serif if classic else font
	var align=HORIZONTAL_ALIGNMENT_CENTER if w>=0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(face,Vector2(x,y),s,align,w,size,3,Color("05091291"))
	draw_string(face,Vector2(x,y),s,align,w,size,c)

func shadow(p,r):
	draw_set_transform(p,0,Vector2(1,0.32))
	draw_circle(Vector2.ZERO,r,Color("090e1c50"))
	draw_circle(Vector2.ZERO,r*0.74,Color("090b1b68"))
	draw_set_transform(Vector2.ZERO)

func glow(p,r,col):
	draw_texture_rect(battle.fx.glow,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,col)

func draw_hero(i,p,dir,frame):
	shadow(p,26)
	draw_texture_rect_region(pixel.sheets[i],Rect2(p.round()-Vector2(42,93),Vector2(84,96)),Rect2(dir*28,frame*32,28,32))

func draw_gate(obj):
	var i=obj.id
	var color=COLORS[i]
	var c=color if i<4 else Color("bd9aff")
	var available=i<rank_level()
	var center=obj.p-Vector2(0,71)
	shadow(obj.p,83)
	glow(center,130,Color(c,0.53 if available else 0.28))
	draw_set_transform(center,0,Vector2(0.79,1))
	draw_circle(Vector2.ZERO,85,Color("201a25"))
	draw_arc(Vector2.ZERO,83,0,TAU,90,Color("e3b175"),3,true)
	for j in 24:
		var a=j*PI/12
		draw_arc(Vector2.ZERO,78,a+0.015,a+0.24,5,Color("85644b") if j%3 else GOLD,7,true)
	draw_circle(Vector2.ZERO,73,Color("131225"))
	for j in 18:
		var t=j/18.0
		draw_circle(Vector2.ZERO,71-j*3.9,color.lerp(Color("0c1127"),0.19+0.74*sin(t*2.0)))
	for j in 5:
		var pts=PackedVector2Array()
		for k in 44:
			var t=k/44.0
			pts.append(Vector2.from_angle(j*TAU/5+clock*(1.25 if available else 0.29)+t*3.2)*(5+t*65))
		draw_polyline(pts,Color(c,0.23 if available else 0.12),2,true)
	draw_arc(Vector2.ZERO,70,0,TAU,90,c,3,true)
	draw_set_transform(Vector2.ZERO)
	for j in 16:
		var p=center+Vector2(sin(j*24.1+clock*0.6)*55,68-fposmod(j*33+clock*33,144))
		draw_rect(Rect2(p,Vector2.ONE*(2+j%3)),Color(c,0.72))
	if not available:
		draw_arc(center-Vector2(0,4),9,PI,TAU,24,GOLD,4,true)
		panel(center.x-13,center.y-4,26,20,GOLD)
		draw_circle(center+Vector2(0,4),3,GOLD)
	else:
		glow(center,42,Color(c,0.54))
		words(center.x-45,center.y+10,"入",27,PALE,90,true)
	var x=obj.p.x-79
	panel(x,326,158,57,c if available else LINE)
	words(x,349,"%s门    ·    %d 级"%[NAMES[i],i+1],18,c,158)
	words(x,372,("通关 %d 次"%profile.clears[i]) if available else "%s门  %d / 5"%[NAMES[i-1],profile.clears[i-1]],14,TEAL if available else DIM,158)

func biome():
	return ["ruins","den","caves"][(int([0,0,0,1,1,2,2,1,2,0,0][room])+[0,1,2,1,2][tier])%3]

func beast_rect(i):
	return Rect2(i%3*512,0 if i<3 else 482,512,482 if i<3 else 542)

func monster_color():
	if room==10: return [Color.WHITE,Color("a8f6c9"),Color.WHITE,Color.WHITE,Color("b193ff")][tier]
	return Color.WHITE

func paint_arena(b):
	var t=b.elapsed-b.hit_at
	var kick=maxf(0,1-t*5) if b.landed and b.damage>0 and b.phase=="fx" else 0
	b.draw_texture_rect(tex[biome()],Rect2(0,-50,1152,648),false)
	b.draw_rect(Rect2(0,0,1152,360),Color("06132347"))
	if b.foe==0 and t>=0.46: return
	var size=255 if room==10 else 211
	var at=Vector2(576+sin(101*t)*kick*9,217+4*sin(b.clock*2)-kick*7)
	b.draw_texture_rect(b.fx.glow,Rect2(441,275,270,80),false,Color("030311bb"))
	b.draw_texture_rect_region(tex.beasts,Rect2(at-Vector2.ONE*size/2,Vector2.ONE*size),beast_rect(b.encounter.sprite),Color(1,1-kick*0.58,1-kick*0.58)*monster_color())

func draw_object(obj):
	var p=obj.p
	var id=obj.id
	var c=GOLD
	if obj.kind=="portal":
		draw_gate(obj)
		return
	var above=100
	match obj.kind:
		"log":
			shadow(p,30)
			draw_texture_rect_region(tex.ninja_blue,Rect2(p-Vector2(32,64),Vector2(64,64)),Rect2(0,0,16,16))
		"dwarf": draw_hero(4,p,0,0)
		"door","exit":
			var angle=0.0
			if p.x<200: angle=PI
			elif p.y<240: angle=-PI/2
			elif p.y>500: angle=PI/2
			c=TEAL if obj.kind=="door" else GOLD
			if room in MOBS and not room in done and id>room: c=Color("ff9776")
			shadow(p,44)
			glow(p,65,c)
			draw_set_transform(p,angle)
			for n in 2:
				var dx=-17+20*n+4*sin(clock*4)
				draw_polyline(PackedVector2Array([Vector2(dx,-18),Vector2(dx+16,0),Vector2(dx,18)]),Color("1c2132"),10,true)
				draw_polyline(PackedVector2Array([Vector2(dx,-18),Vector2(dx+16,0),Vector2(dx,18)]),c,5,true)
			draw_set_transform(Vector2.ZERO)
			above=69
		"mob":
			var w=154 if room==10 else 104
			above=w+32
			shadow(p,w*0.4)
			draw_texture_rect_region(tex.beasts,Rect2(p-Vector2(w/2,w+4*sin(clock*3)),Vector2(w,w)),beast_rect(id),monster_color())
			c=Color("ffb797")
		"chest":
			shadow(p,49)
			glow(p-Vector2(0,26),91,Color("ffbe5eb0"))
			draw_texture_rect(pixel.chest,Rect2(p-Vector2(45,65),Vector2(90,65)),false)
			for j in 9:
				var pt=p+Vector2(sin(j*25.5)*57,-fposmod(clock*31+j*23,97))
				draw_rect(Rect2(pt,Vector2(3,5)),GOLD)
		"rest":
			c=TEAL
			shadow(p,56)
			above=134
			glow(p-Vector2(0,51),142+7*sin(clock*9),Color("ff9738ca"))
			for j in 12:
				var stone=p+Vector2(cos(j*PI/6)*49,sin(j*PI/6)*16)
				draw_rect(Rect2(stone-Vector2(12,10),Vector2(25,20)),Color("292135"))
				draw_rect(Rect2(stone-Vector2(10,9),Vector2(20,14)),Color("77505a"))
				draw_rect(Rect2(stone-Vector2(8,9),Vector2(14,5)),Color("ffc572"))
			for i in [-1,1]:
				for j in 14:
					var logpos=p+Vector2(j*6-39,i*(j*2-13))-Vector2(5,12)
					draw_rect(Rect2(logpos,Vector2(12,11)),Color("51231c"))
					draw_rect(Rect2(logpos,Vector2(12,4)),Color("b05123"))
			for j in 14:
				var x=p.x+roundf(sin(clock*7+j*0.4)*5)
				var w=roundf((15-j)*0.36+1+sin(clock*10-j*0.4))
				for k in range(-int(w),int(w)+1):
					var t=abs(k)/w+j/20.0
					var fire=Color("fff8c1") if t<0.42 else Color("ffce35") if t<0.86 else Color("ff5f0e")
					draw_rect(Rect2(x+5*k,p.y-13-j*5,6,5),fire)
			for j in 10:
				draw_rect(Rect2(p+Vector2(33*sin(j*11+clock),-fposmod(j*23+clock*55,103)),Vector2(3,5)),GOLD)
	var width=maxi(105,obj.caption.length()*17+30)
	panel(p.x-width/2,p.y-above,width,31,c)
	words(p.x-width/2,p.y-above+22,obj.caption,16,c,width)

func hud():
	panel(21,16,313,65)
	words(38,45,("冒险者公会   /   星灯大厅" if not room else "%s门   /   %s"%[NAMES[tier],LANDS[tier]]),22,GOLD,-1,true)
	words(39,69,("传送大厅    ·    选择探索区域" if not room else "房间  %02d / 10     %s"%[room,ROOMS[room]]),15,PALE)
	panel(365,16,420,44)
	words(365,45,"冒险者  %d 级     /     战力  %d     /     金币  %d"%[rank_level(),strength(),profile.gold],17,PALE,420)
	panel(886,16,120,44)
	words(886,45,"登记簿  J",16,GOLD,120)
	panel(1015,16,118,44)
	words(1015,45,("撤离  Esc" if room else battle.mute.text),16,PALE,118)
	if room:
		panel(810,74,323,83)
		draw_route(Vector2(842,131),43,29,false)
		words(823,101,"M 地图",14,GOLD)
		words(1023,101,"魔物  %d / 3"%cleared(),14,TEAL)
	panel(0,573,1152,75,LINE,Color("091323f3"))
	if room:
		for i in 4:
			var x=20+i*137
			words(x,604,battle.N[i]+"  "+str(hp[i]),15,PALE if hp[i] else DIM)
			draw_rect(Rect2(x,615,112,6),Color("354251"))
			draw_rect(Rect2(x,615,112.0*hp[i]/MAXHP[i],6),TEAL)
			for j in sp[i]: draw_circle(Vector2(x+86+j*10,599),3,GOLD)
		words(565,602,"WASD 移动    ·    E 互动    ·    点击目标自动靠近",16,GOLD,570)
		words(565,628,"Shift 奔跑     /     Tab 换领队     /     M 路线图",15,DIM,570)
	else:
		words(0,605,"WASD / 方向键 移动       ·       Shift 奔跑       ·       E 互动       ·       Tab 换领队       ·       J 查看凭证",17,PALE,1152)
		words(0,632,"点击传送门自动靠近     /     首通领取等级凭证，同色通关 5 次解锁下一级",16,GOLD,1152)
	if save_error: words(20,113,"存档写入失败，请检查目录权限",18,Color.SALMON)
	if notice_time>0 or nearest!=null:
		var msg=notice if notice_time>0 else "E    "+nearest.caption
		var w=maxf(174,font.get_string_size(msg,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+38)
		panel(576-w/2,521,w,39,GOLD)
		words(576-w/2,547,msg,17,GOLD,w)

func cleared():
	var count=0
	for i in MOBS:
		if i in done: count+=1
	return count

func draw_route(origin,gap,dy,large):
	draw_line(origin,origin+Vector2(gap*6,0),LINE,3)
	for k in 7:
		var p=origin+Vector2(k*gap,0)
		var i=ROUTE[k]
		if i in SIDE:
			draw_line(p,p-Vector2(0,dy-(48 if large else 0)),LINE,2)
			mark(p-Vector2(0,dy),SIDE[i],large)
		mark(p,i,large)

func mark(p,i,large):
	var c=GOLD if i==room else TEAL if i in done else Color("697791")
	var r=16 if large else 6
	draw_circle(p,r+2,Color("071321"))
	draw_circle(p,r,c)
	if large:
		words(p.x-20,p.y+6,str(i),15,PALE,40)
		words(p.x-50,p.y+44,ROOMS[i],15,c if i in done or i==room else PALE,100)
func popup():
	draw_rect(FULL,Color("01091cb6"))
	panel(186,76,780,500,GOLD,Color("091426fa"))
	draw_rect(Rect2(194,84,764,484),Color("685940"),false,1)
	words(186,140,headline,32,GOLD,780,true)
	draw_line(Vector2(266,161),Vector2(886,161),LINE,1)
	if modal=="journal":
		for i in 5:
			var x=230+141*i
			var c=COLORS[i] if i<4 else Color("d6c1ff")
			panel(x,182,128,98,c if profile.clears[i] else LINE)
			words(x,209,NAMES[i]+"门   Lv."+str(i+1),17,c,128)
			words(x,237,"已领凭证" if profile.clears[i] else "未领凭证",16,TEAL if profile.clears[i] else DIM,128)
			words(x,264,"通关  %d 次"%profile.clears[i],15,GOLD,128)
		if profile.log.is_empty(): words(186,366,"暂无出入记录",18,DIM,780)
		for j in 4:
			var idx=journal_page*4+j
			if idx<profile.log.size(): words(186,318+30*j,profile.log[idx],17,PALE,780)
		words(186,459,"<    上页        %d / %d        下页    >"%[journal_page+1,maxi(1,ceili(profile.log.size()/4.0))],16,GOLD,780)
	elif modal=="map":
		draw_route(Vector2(260,341),105,113,true)
		words(186,447,"金色为当前位置，绿色表示已完成。清除三处魔物后挑战首领。",17,TEAL,780)
	else:
		for j in detail.split("\n").size():
			words(186,245+j*47,detail.split("\n")[j],21,PALE,780)
		if modal=="quick": words(347,421,"手动战斗    [F]",17,GOLD,458)
	panel(348,493,308,46,GOLD,Color("254353"))
	words(348,523,action+"   [Enter]",18,GOLD,308)
	panel(676,493,128,46)
	words(676,523,"关闭  Esc" if modal in ["report","journal","map"] else "取消  Esc",16,DIM,128)

func _draw():
	if battle.visible: return
	draw_texture_rect(tex["guild" if not room else biome()],FULL,false)
	for i in 47:
		var p=Vector2(fposmod(i*171.2+12*sin(i+clock),1152),570-fposmod(i*89+clock*16,560))
		draw_rect(Rect2(p,Vector2(2,3)),Color(1,0.89,0.54,0.5+0.4*sin(clock+i)))
	for obj in objects: draw_object(obj)
	if not room:
		var guard=Vector2(1097,484)
		shadow(guard,25)
		draw_texture_rect_region(tex.samurai_blue,Rect2(guard-Vector2(24,48),Vector2(48,48)),Rect2(0,0,16,16))
	if goal!=null: draw_arc(goal.p,18,0,TAU,32,TEAL,2,true)
	var frame=int(step)%4 if walking else 0
	for j in [2,1,0]:
		var i=(leader+j+1)%4
		if not room or hp[i]>0: draw_hero(i,following[j][0],following[j][1],frame)
	draw_hero(leader,position_on_map,facing,frame)
	var head=position_on_map-Vector2(0,93+sin(clock*4)*3)
	draw_colored_polygon(PackedVector2Array([head+Vector2(-8,-9),head+Vector2(8,-9),head]),GOLD)
	hud()
	if modal!="": popup()
	if fade>0: draw_rect(FULL,Color(0.02,0.06,0.12,fade*3.6))
	if transit>0:
		var t=transit/0.66
		var c=COLORS[tier] if tier<4 else Color("c096ff")
		var center=FULL.get_center()
		glow(center,850*t,Color(c,t))
		for j in 62:
			var d=Vector2.from_angle(j*2.4)
			var r=(1-t)*(300+j%9*98)
			draw_line(center+d*r,center+d*(r+90),Color(c,t*0.68),2,true)

func snap(file):
	fade=0
	transit=0
	queue_redraw()
	battle.queue_redraw()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../Preview/"+file+".png"))

func snapshots():
	await snap("guild")
	if "--shot" in OS.get_cmdline_user_args():
		get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../preview.png"))
		battle.shutdown()
		return
	enter_gate(0)
	await snap("entry")
	travel(2)
	await snap("field")
	fight(false)
	await snap("slime")
	hide_battle()
	defeat()
	travel(3)
	await snap("camp")
	travel(4)
	await snap("loot")
	dialog("map","探索路线","","继续探索")
	await snap("route")
	modal=""
	done=[2,5,7]
	travel(10)
	await snap("king")
	fight(false)
	await snap("boss")
	hide_battle()
	defeat()
	await snap("reward")
	journal()
	await snap("journal")
	battle.shutdown()

func check():
	enter_gate(1)
	assert(room==0)
	for i in 5:
		for n in 5:
			assert(rank_level()==i+1)
			enter_gate(i)
			assert(room==1)
			travel(2)
			travel(3)
			assert(room==2)
			for r in [2,3,4,3,5,6,5,7,8,7,9,10]:
				if r!=room: travel(r)
				assert(room==r)
				if r in done: continue
				if r in MOBS: assert(quick_ok()==(n>=2))
				interact(objects.back())
				if modal=="quick": confirm()
				if battle.visible:
					for t in 200:
						if battle.phase in ["win","lose"]: break
						if battle.phase=="play": battle.act(0)
						battle.advance(4.0)
					assert(battle.phase=="win")
					battle.confirm()
			assert(room==0 and profile.clears[i]==n+1)
			confirm()
		print("PASS tier ",i+1," x5, log ",profile.log.size())
	assert(profile.log.size()==50)
	enter_gate(2)
	leave("撤离")
	assert(profile.clears[2]==5)
	confirm()
	enter_gate(1)
	travel(2)
	fight(false)
	on_finished(false,[],[])
	assert(room==0 and profile.clears[1]==5)
	confirm()
	fight(true)
	for j in 100:
		if battle.phase=="win": break
		if battle.phase=="play": battle.act(0)
		battle.advance(4)
	assert(battle.phase=="win")
	var gold_before=profile.gold
	battle.confirm()
	assert(profile.trial and profile.gold==gold_before+250 and profile.log.size()==54)
	print("PASS: withdraw, defeat, dwarf trial")
	battle.shutdown()



func send_key(code):
	var input=InputEventKey.new()
	input.keycode=code
	input.pressed=true
	Input.parse_input_event(input)
	await get_tree().process_frame
	input=input.duplicate()
	input.pressed=false
	Input.parse_input_event(input)
	await get_tree().process_frame

func click_at(p):
	var click=InputEventMouseButton.new()
	click.position=p
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	Input.parse_input_event(click)
	await get_tree().process_frame
	click=click.duplicate()
	click.pressed=false
	Input.parse_input_event(click)
	await get_tree().process_frame
	while goal!=null: await get_tree().process_frame

func journey():
	await get_tree().process_frame
	await click_at(Vector2(183,249))
	assert(modal=="enter")
	await send_key(KEY_ENTER)
	assert(room==1 and not save_error)
	await click_at(Vector2(1033,364))
	assert(room==2)
	await click_at(Vector2(605,365))
	assert(battle.visible)
	for i in 5:
		await send_key(KEY_1)
		while battle.phase=="fx": await get_tree().process_frame
	assert(battle.phase=="win")
	await send_key(KEY_ENTER)
	assert(not battle.visible and 2 in done)
	await click_at(Vector2(1033,364))
	assert(room==3)
	await click_at(Vector2(576,216))
	assert(room==4)
	await click_at(Vector2(576,320))
	assert(4 in done)
	profile.run={}
	load_game()
	assert(profile.run.room==4 and 4 in profile.run.done and 2 in profile.run.done and profile.gold==31)
	await send_key(KEY_ESCAPE)
	await send_key(KEY_ENTER)
	assert(room==0 and profile.log.size()==2 and profile.clears[0]==0)
	print("PASS live: walk, register, enter, fight, return, chest, save, reload, withdraw")
	battle.shutdown()

