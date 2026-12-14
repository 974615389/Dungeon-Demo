extends Control

const GOLD = Color("ffda90")
const TEAL = Color("77efd7")
const RED = Color("ff967d")
const INK = Color("091424ee")
const N = ["雷恩","希露","薇拉","莉娅"]
const JOB = ["骑士","游侠","术士","祭司"]
const MAXHP = [125,92,84,90]
const ATK = [17,21,23,13]
const SK = ["守护誓言","贯星连射","坠日炎枪","晨曦祷歌"]
const DESC = ["全队减伤 50%","造成 55 伤害","造成 64 伤害","全队恢复 32 HP"]
var hp = []
var sp = []
var guard = []
var ward = false
var actor = 0
var foe = 365
var encounter = {}
var max_foe = 365
var power = 0
var heavy = 48
var burst = 26
var enemy_name = "碑石守卫"
var retry
var in_world = false
signal finished(victory, health, focus)

func configure(data):
	encounter = data
	enemy_name = data.name
	max_foe = data.life
	heavy = data.heavy
	burst = data.burst
	power = data.bonus
	retry.visible = false
	begin()

func confirm():
	if in_world and phase in ["win","lose"]:
		fx.silence()
		finished.emit(phase=="win",hp.duplicate(),sp.duplicate())
	else:
		begin()

var turn = 1
var phase = "intro"
var logline = ""
const CUT = 1.65
const EXECUTE_HP = 50
var fx = preload("res://effects.gd").new()
var elapsed = 0.0
var hit_at = 0.0
var move_id = -1
var landed = false
var damage = 0
var received = [0,0,0,0]
var trial: Button
var capturing = "--gallery" in OS.get_cmdline_user_args()
var freeze = false
var clock = 0.0
var font = SystemFont.new()
var art: Texture2D
var music = AudioStreamPlayer.new()
var buttons = []
var start: Button
var mute: Button
var testing = "--test" in OS.get_cmdline_user_args()

func button(x,y,w,h,fn):
	var b = Button.new()
	b.position = Vector2(x,y)
	b.size = Vector2(w,h)
	b.focus_mode = FOCUS_NONE
	b.add_theme_font_override("font",font)
	b.add_theme_font_size_override("font_size",17 if h>40 else 14)
	for state in ["normal","hover","pressed","disabled"]:
		var style = StyleBoxFlat.new()
		style.bg_color = Color({"normal":"183049","hover":"29586a","pressed":"946a41","disabled":"141e2c"}[state])
		style.border_color = GOLD if state=="hover" else Color("786748")
		style.set_border_width_all(1)
		style.set_corner_radius_all(4)
		b.add_theme_stylebox_override(state,style)
	b.pressed.connect(fn)
	add_child(b)
	return b

func _ready():
	in_world = get_parent().has_method("on_finished")
	if not in_world: get_tree().auto_accept_quit = false
	font.font_names = PackedStringArray(["Microsoft YaHei","SimHei"])
	var img = Image.load_from_file(ProjectSettings.globalize_path("res://atlas.png"))
	if img:
		img.generate_mipmaps()
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art = ImageTexture.create_from_image(img)
	add_child(music)
	var song = AudioStreamWAV.load_from_file(ProjectSettings.globalize_path("res://IrishWasherwoman.wav"))
	if song:
		song.loop_end = song.data.size() / 2
		song.loop_mode = AudioStreamWAV.LOOP_FORWARD
		music.stream = song
		music.volume_db = -11
		if not testing: music.play()
	for i in 3:
		buttons.append(button(25+371*i,566,360,60,act.bind(i)))
	start = button(421,524,310,60,confirm)
	mute = button(969,18,76,34,toggle)
	mute.text = "声音 开"
	retry=button(1052,18,76,34,reset)
	retry.text = "重来 R"
	trial = button(600,524,288,60,begin_trial)
	trial.text = "专技试玩    [T]"
	add_child(fx)
	fx.setup(self)
	reset()
	if in_world: return
	if testing: check_game()
	if "--realtime" in OS.get_cmdline_user_args(): realtime_check()
	if capturing: gallery()
	if "--shot" in OS.get_cmdline_user_args():
		begin()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("D:/aaa/preview.png")
		shutdown()

func _notification(what):
	if not in_world and what==NOTIFICATION_WM_CLOSE_REQUEST: shutdown()

func shutdown():
	fx.silence()
	music.stop()
	freeze=true
	await get_tree().create_timer(0.15).timeout
	get_tree().quit()

func toggle():
	music.stream_paused = not music.stream_paused
	mute.text = "声音 关" if music.stream_paused else "声音 开"
	if music.stream_paused: fx.silence()

func reset():
	hp = MAXHP.duplicate()
	sp = [1,1,1,1]
	guard = [false,false,false,false]
	ward = false
	foe = max_foe
	turn = 1
	actor = 0
	fx.silence()
	move_id = -1
	elapsed = 0
	landed = false
	phase = "intro"
	logline = "专注满 2 点可施放专技。敌人剩余 50 HP 时，任意专技可斩杀。"
	refresh()

func begin():
	reset()
	if not encounter.is_empty():
		hp = encounter.health.duplicate()
		sp = encounter.focus.duplicate()
		while actor<4 and hp[actor]==0: actor+=1
	phase = "play"
	refresh()

func begin_trial():
	begin()
	# Start from the exact state after four normal attacks and one counter.
	for j in 4:
		act(0)
		advance(5.0)
	advance(5.0)
	fx.silence()
	logline = "已跳过首轮普攻。按 2 依次施放四人的专技。"

func refresh():
	trial.visible = phase=="intro"
	start.position.x = 264 if trial.visible else 421
	start.visible = phase in ["intro","win","lose"]
	start.text = "进入战斗    [Enter]" if phase=="intro" else "再战一次    [Enter]"
	if in_world: start.text = "继续探索    [Enter]" if phase=="win" and not encounter.get("last",false) else "返回公会    [Enter]"
	for b in buttons:
		b.visible = phase=="play" || phase=="fx"
		b.disabled = phase!="play"
	if phase=="play":
		buttons[0].text = "1    普通攻击     %d 伤害   ·   专注 +1" % (ATK[actor]+power)
		buttons[1].text = "2    "+SK[actor]+"    "+DESC[actor]+"   ·   −2"
		buttons[1].disabled = sp[actor]<2
		var lethal = sp[actor]>=2 and foe<=maxi(EXECUTE_HP,[0,55,64,0][actor])
		if lethal: buttons[1].text = "2    "+SK[actor]+"     可斩杀   ·   −2"
		buttons[1].add_theme_color_override("font_color",GOLD if lethal else TEAL)
		buttons[1].tooltip_text = DESC[actor]+"。消耗 2 专注，敌人剩余 50 HP 或以下时必定斩杀。"
		buttons[2].text = "3    防御     自身减伤 75%   ·   专注 +1"
	queue_redraw()

func target():
	for k in 4:
		var i = (turn-1+k)%4
		if hp[i]>0: return i
	return 0

func act(a):
	if freeze and not capturing: return
	if phase!="play" or (a==1 and sp[actor]<2): return
	phase = "fx"
	move_id = a
	landed = false
	elapsed = 0.0
	received.fill(0)
	damage = 0
	match a:
		0:
			damage = ATK[actor]+power
			hit_at = 0.19
		1:
			damage = foe if foe<=EXECUTE_HP else [0,55,64,0][actor]
			hit_at = CUT+[0.2,0.43,0.33,0.21][actor]
		2: hit_at = 0.1
	damage = mini(foe,damage)
	logline = N[actor]+"    /    "+["普通攻击",SK[actor],"防御"][a]
	fx.play(["rush","wind","guard"][a],[1.1,1.45,0.88,1.23][actor])
	refresh()

func prepare_counter():
	phase = "fx"
	move_id = 3
	elapsed = 0
	hit_at = 0.36
	landed = false
	damage = 0
	received.fill(0)
	var victim = target()
	for j in 4:
		if hp[j]==0 or (turn%2 and j!=victim): continue
		var raw = (heavy if turn%2 else burst)*(0.25 if guard[j] else 1.0)*(0.5 if ward else 1.0)
		received[j] = mini(hp[j],roundi(raw))
	logline = enemy_name+"    /    "+("重击" if turn%2 else "震荡")
	fx.play("rush",0.78)
	refresh()

func impact():
	landed = true
	if move_id==3:
		var report = []
		for j in 4:
			if received[j]>0:
				hp[j]-=received[j]
				report.append(N[j]+" −"+str(received[j]))
		logline = "敌方反击    "+"    ".join(report)
		fx.play("hit",0.68)
		return
	if move_id==1:
		sp[actor]-=2
		if actor==0: ward = true
		if actor==3:
			for j in 4:
				if hp[j]>0:
					received[j] = mini(32,MAXHP[j]-hp[j])
					hp[j]+=received[j]
	else:
		sp[actor]=mini(3,sp[actor]+1)
		if move_id==2: guard[actor]=true
	foe-=damage
	if damage>0:
		logline+="    "+("斩杀" if foe==0 else "伤害")+"  %d"%damage
		fx.play("break" if foe==0 else "hit",0.87 if move_id==1 else 1.15)
	elif move_id==1:
		fx.play("wind" if actor==3 else "guard",0.77)

func advance(delta):
	if phase!="fx": return
	var old = elapsed
	elapsed+=delta
	if move_id==1 and old<CUT and elapsed>=CUT: fx.play("rush",1.15)
	if not landed and elapsed>=hit_at: impact()
	var tail = 1.27 if foe==0 else [0.36,0.69,0.29,0.57][move_id]
	if elapsed<hit_at+tail: return
	if foe==0:
		phase = "win"
	elif move_id==3:
		guard.fill(false)
		ward=false
		actor=0
		while actor<4 and hp[actor]==0: actor+=1
		if actor==4: phase="lose"
		else:
			turn+=1
			phase="play"
	else:
		actor+=1
		while actor<4 and hp[actor]==0: actor+=1
		if actor==4:
			prepare_counter()
			return
		phase="play"
	refresh()

func _process(delta):
	if freeze: return
	clock+=delta
	advance(delta)
	queue_redraw()
	fx.queue_redraw()

func _input(e):
	if phase!="fx" or move_id!=1 or elapsed>=CUT: return
	if (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed) or (e is InputEventKey and e.keycode==KEY_SPACE and e.pressed and not e.echo):
		advance(CUT-elapsed+0.001)
		get_viewport().set_input_as_handled()

func _unhandled_key_input(e):
	if not e.pressed or e.echo: return
	match e.keycode:
		KEY_R:
			if not in_world: reset()
		KEY_T:
			if not in_world and phase=="intro": begin_trial()
		KEY_ENTER, KEY_KP_ENTER:
			if start.visible: confirm()
		KEY_1, KEY_2, KEY_3: act(e.keycode-KEY_1)

func box(x,y,w,h,c=INK,border=Color("97805a")):
	var r = Rect2(x,y,w,h)
	draw_rect(r,c)
	draw_rect(r,border,false,1)

func txt(x,y,s,size=18,col=Color.WHITE,w=-1):
	draw_string(font,Vector2(x,y),str(s),HORIZONTAL_ALIGNMENT_CENTER if w>0 else HORIZONTAL_ALIGNMENT_LEFT,w,size,col)

func meter(x,y,w,h,p,c):
	draw_rect(Rect2(x,y,w,h),Color("384052"))
	draw_rect(Rect2(x,y,w*p,h),c)

func _draw():
	draw_rect(Rect2(0,0,1152,648),Color("091321"))
	if encounter.get("sprite",-1)>=0:
		get_parent().paint_arena(self)
	elif art:
		var dt = elapsed-hit_at
		var shake = 0.0
		if phase=="fx" and landed and (damage>0 or move_id==3):
			shake = maxf(0,1-dt/0.25)*(8 if move_id==1 else 4)
		var offset = Vector2(sin(dt*111),cos(dt*83))*shake
		var scene = fx.empty_scene if foe==0 and dt>=0.46 else art
		draw_texture_rect_region(scene,Rect2(Vector2(-10,-9)+offset,Vector2(1172,460)),Rect2(0,0,1536,596))
	for j in 44:
		var p = Vector2(fmod(j*137.7+sin(clock+j)*10,1152),410-fmod(clock*15+j*67,400))
		draw_circle(p,1.4,Color(1,0.89,0.56,0.5+0.4*sin(clock*2+j)))
	box(24,18,262,59)
	txt(40,43,encounter.get("place","B1F    灰烬回廊"),19,GOLD)
	txt(40,65,("首领战" if encounter.get("last",false) else "普通遭遇")+"    /    第 %02d 回合"%turn,14)
	box(382,14,388,51)
	txt(400,41,enemy_name,19,GOLD)
	txt(625,41,"%3d  /  %3d HP"%[foe,max_foe],16)
	meter(398,50,356,6,float(foe)/max_foe,RED)
	var line = 398+356.0*EXECUTE_HP/max_foe
	draw_line(Vector2(line,46),Vector2(line,61),GOLD,2)
	if foe>0 and phase in ["play","fx"]:
		box(432,66,288,28,Color("0a1223db"))
		txt(432,86,"破绽暴露   ·   任意专技可斩杀" if foe<=EXECUTE_HP else "斩杀线   50 HP    /    专技消耗 2 专注",14,GOLD,288)
	if phase in ["intro","win","lose"]:
		draw_rect(Rect2(0,0,1152,648),Color("030b152d"))
		box(0,376,1152,272)
		txt(0,411,{"intro":"E N C O U N T E R","win":"V I C T O R Y","lose":"D E F E A T"}[phase],16,GOLD,1152)
		txt(0,458,{"intro":"灰烬回廊   ·   碑石守卫","win":"战斗胜利   ·   "+enemy_name+" 已击败","lose":"全队倒下"}[phase],31,Color.WHITE,1152)
		txt(0,498,{"intro":"四人依次出手。专技试玩从第 2 回合开始，四人均可施放专技。","win":"历时 %d 回合     /     存活 %d 人     /     遭遇结束"%[turn,4-hp.count(0)],"lose":"重击前让目标防御，震荡前可使用守护誓言。"}[phase],18,TEAL,1152)
		return
	box(25,359,1102,42)
	txt(41,386,"敌人已击败" if foe==0 else "下一招   "+("重击  ·  "+N[target()]+"  "+str(heavy) if turn%2 else "震荡  ·  全队  "+str(burst)),17,RED)
	txt(293,386,logline,16)
	txt(946,386,"敌方行动" if actor==4 else "全队守护中" if ward else "行动  %d / 4"%mini(actor+1,4),16,TEAL)
	for i in 4:
		var x = 25+i*278
		var active = actor==i
		var y = 410 if active else 418
		box(x,y,268,134,Color("203951") if active else INK,GOLD if active else Color("576273"))
		if art:
			draw_texture_rect_region(art,Rect2(x+3,y+3,113,128),Rect2(i*384+8,604,368,415),Color.WHITE if hp[i] else Color("565663"))
		txt(x+126,y+29,N[i],20,GOLD if active else Color.WHITE)
		txt(x+205,y+28,JOB[i],15,TEAL)
		txt(x+126,y+57,"HP   %d / %d"%[hp[i],MAXHP[i]],15)
		meter(x+126,y+66,126,6,float(hp[i])/MAXHP[i],TEAL if hp[i]>30 else RED)
		txt(x+126,y+96,"专注",14)
		for k in 3:
			draw_circle(Vector2(x+182+23*k,y+91),6,GOLD if k<sp[i] else Color("435063"))
		txt(x+126,y+121,"倒下" if not hp[i] else ("行动中" if active else ("防御" if guard[i] else ("已行动" if i<actor else "待命"))),14,GOLD if active else Color("afc1d4"))

func realtime_check():
	await get_tree().process_frame
	begin_trial()
	for i in 4:
		act(1)
		if i==1:
			await get_tree().create_timer(0.32).timeout
			var key = InputEventKey.new()
			key.keycode=KEY_SPACE
			key.pressed=true
			Input.parse_input_event(key)
		while phase=="fx": await get_tree().process_frame
	assert(turn==3 and foe==172)
	for j in 8:
		act(0)
		while phase=="fx": await get_tree().process_frame
	act(1)
	while phase=="fx": await get_tree().process_frame
	assert(phase=="win" and turn==5)
	print("REALTIME PASS: four casts, skip, enemy response, kill")
	shutdown()

func check_game():
	for a in [0,2]:
		begin()
		for j in 240:
			if phase in ["win","lose"]: break
			if phase=="play": act(a)
			advance(4)
		print("mode ",a," ",phase," ",turn," ",hp)
		assert((phase=="win" and turn==6) if a==0 else (phase=="lose" and turn==23))
	begin()
	act(1)
	assert(phase=="play")
	begin_trial()
	assert(hp[0]==77 and turn==2 and foe==291)
	for i in 4:
		act(1)
		act(0)
		advance(CUT)
		assert(not landed and sp[i]==2)
		advance(0.44)
		assert(landed and sp[i]==0)
		advance(2)
	advance(2)
	assert(hp==[96,79,71,77] and foe==172)
	for i in 4:
		begin_trial()
		actor=i
		foe=50
		act(1)
		advance(3.9)
		assert(phase=="win" and foe==0 and sp[i]==0)
	begin_trial()
	act(1)
	advance(0.5)
	reset()
	advance(5)
	assert(phase=="intro" and foe==365 and sp[0]==1)
	print("PASS: trial, focus, lock, guard, heal, execute, reset")
	shutdown()

func capture_frame(file):
	queue_redraw()
	fx.queue_redraw()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("D:/aaa/Preview/"+file+".png")

func gallery():
	freeze=true
	DirAccess.make_dir_recursive_absolute("D:/aaa/Preview")
	await capture_frame("intro")
	begin_trial()
	await capture_frame("commands")
	for i in 4:
		act(1)
		advance(0.86)
		await capture_frame("cast%d"%i)
		advance(hit_at-elapsed+0.085)
		await capture_frame("impact%d"%i)
		advance(1)
	advance(0.48)
	await capture_frame("enemy")
	advance(1)
	for i in 4:
		act(0)
		advance(0.2)
		await capture_frame("strike%d"%i)
		advance(0.6)
	advance(1)
	for j in 3:
		act(0)
		advance(1)
	assert(foe==37 and sp[3]==1)
	act(0)
	advance(1)
	advance(1)
	assert(foe==24 and actor==0 and sp[0]==2)
	await capture_frame("ready")
	
	act(1)
	advance(hit_at+0.64)
	assert(foe==0)
	await capture_frame("finish")
	advance(2)
	await capture_frame("victory")
	shutdown()





