extends Node2D

const TINT = [Color("ffaf67"),Color("69ffbf"),Color("db94ff"),Color("ffdf84")]
const WHITE = Color.WHITE
const C = Vector2(576,164)
const FRAME = Rect2(0,0,1152,648)
const QUOTE = ["我守着这里，你们只管向前。","风啊，替我引路！","让落日，贯穿长夜！","愿晨光照见归途。"]
const TITLE = ["O A T H   O F   I R O N","S T A R F A L L","S O L A R   L A N C E","D A W N   H Y M N"]
var g
var portraits = []
var empty_scene
var brush = SystemFont.new()
var glow
var sound = {}
var voices = []
var voice = 0

func setup(game):
	g = game
	brush.font_names = PackedStringArray(["KaiTi","STKaiti","SimSun"])
	brush.font_weight = 700
	for i in 5:
		var img = Image.load_from_file(ProjectSettings.globalize_path("res://skill%d.png"%i))
		img.generate_mipmaps()
		var tex = ImageTexture.create_from_image(img)
		if i<4: portraits.append(tex)
		else: empty_scene = tex
	var halo = GradientTexture2D.new()
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5,0.5)
	halo.fill_to = Vector2(1,0.5)
	halo.gradient = Gradient.new()
	halo.gradient.offsets = PackedFloat32Array([0,0.16,0.45,1])
	halo.gradient.colors = PackedColorArray([WHITE,Color(1,1,1,0.65),Color(1,1,1,0.19),Color(1,1,1,0)])
	glow = halo
	for k in 4:
		var v = AudioStreamPlayer.new()
		add_child(v)
		voices.append(v)
	# Filtered air rushes and short, unpitched stone impacts.
	var rng = RandomNumberGenerator.new()
	rng.seed = 3291
	for key in ["rush","break","hit","guard","wind"]:
		var sample = AudioStreamWAV.new()
		sample.format = AudioStreamWAV.FORMAT_16_BITS
		sample.mix_rate = 22050
		var bytes = PackedByteArray()
		var length = {"rush":0.32,"break":1.0,"hit":0.21,"guard":0.26,"wind":0.54}[key]
		var count = int(length*22050)
		bytes.resize(count*2)
		var low = 0.0
		var hi = 0.0
		for j in count:
			var p = float(j)/count
			var n = rng.randf_range(-1,1)
			low = lerpf(low,n,0.043)
			hi = lerpf(hi,n,0.43)
			var s = (low*3.4+hi*0.35+n*0.32*exp(-p*40))*exp(-5*p)
			match key:
				"break": s = (low*4.2+hi*0.7*pow(maxf(0,sin(48*p)),5))*exp(-3.8*p)
				"rush","wind": s = (hi-low)*sin(PI*p)*0.6
				"guard": s = (n*0.35+hi*0.6)*exp(-8*p)
			bytes.encode_s16(j*2,int(clampf(s,-1,1)*30000))
		sample.data = bytes
		sound[key] = sample

func play(key,rate=1.0):
	if g.testing or g.music.stream_paused: return
	var v = voices[voice]
	voice = (voice+1)%voices.size()
	v.stream = sound[key]
	v.pitch_scale = rate
	v.volume_db = -6
	v.play()

func silence():
	for v in voices: v.stop()

func light(pos,r,col):
	draw_texture_rect(glow,Rect2(pos-Vector2.ONE*r,Vector2.ONE*2*r),false,col)

func streak(a,b,w,col):
	for m in [6,3,1]:
		draw_line(a,b,Color(col,col.a*(0.09 if m>1 else 0.87)),w*m,true)
	draw_line(a,b,Color(WHITE,col.a),maxf(1,w*0.38),true)

func label(p,words,size,col=WHITE,f=null,width=-1):
	if f==null: f = g.font
	var align = HORIZONTAL_ALIGNMENT_CENTER if width>0 else HORIZONTAL_ALIGNMENT_LEFT
	draw_string_outline(f,p,words,align,width,size,5,Color(0.02,0.03,0.08,col.a*0.8))
	draw_string(f,p,words,align,width,size,col)

func jewel(p,r,c):
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*0.58,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.58]),c)

func sigil(p,r,c,t):
	draw_arc(p,r,0,TAU,100,c,1.8,true)
	draw_arc(p,r*0.87,0,TAU,100,c,1,true)
	for j in 12:
		var a = t+j*PI/6
		var dir = Vector2.from_angle(a)
		draw_line(p+dir*r*0.88,p+dir*r,c,2,true)
		if j%2==0:
			draw_line(p+dir*r*0.87,p+Vector2.from_angle(a+2*PI/3)*r*0.87,c,1.5,true)
			jewel(p+dir*r,6,c)

func cutin(i,t):
	var tint = TINT[i]
	var z = minf(t/1.65,1)
	var enter = pow(maxf(0,1-t/0.32),3)
	var out = smoothstep(1.44,1.65,t)
	var rect = FRAME.grow_individual(48*(1-z),25*(1-z),116*enter+60*(1-z),35*(1-z))
	rect.position.x -= 116*enter
	draw_texture_rect(portraits[i],rect,false)
	# Tinted shadow behind the title, leaving faces and hands unobscured.
	draw_polygon(PackedVector2Array([Vector2(0,160),Vector2(570,160),Vector2(570,648),Vector2(0,648)]),PackedColorArray([Color("03082100"),Color("03082100"),Color("03082100"),Color("030821fa")]))
	for j in 55:
		var x = fposmod(j*191-t*(160+j*6),1340)-80
		var p = Vector2(x,fposmod(j*79.2-t*45,648))
		if x>640 and x<915 and p.y>104 and p.y<340: continue
		if j%4==0: light(p,12,tint)
		if j%3==0: draw_line(p,p+Vector2(50,-10),Color(tint,0.5),1.4,true)
		else: jewel(p,2+j%4,Color(tint,0.75))
	var dx = -110*enter
	var a = smoothstep(0.02,0.26,t)
	var ink = Color(WHITE,a)
	var c = Color(tint,a)
	draw_rect(Rect2(0,0,1152,21),Color("060817"))
	draw_rect(Rect2(0,616,1152,32),Color("060817"))
	for y in [21,615]: draw_line(Vector2(0,y),Vector2(1152,y),tint,1)
	sigil(Vector2(77+dx,369),24,c,t)
	label(Vector2(118+dx,378),g.JOB[i]+"   /   "+g.N[i],23,ink)
	label(Vector2(57+dx,466),g.SK[i],84,ink,brush)
	var line_end = 57+378*smoothstep(0.06,0.38,t)
	streak(Vector2(57+dx,488),Vector2(line_end,488),1.6,c)
	jewel(Vector2(line_end,488),7,c)
	label(Vector2(57+dx,519),TITLE[i],16,c)
	label(Vector2(56+dx,573),QUOTE[i],23,ink,brush)
	label(Vector2(982,638),"空格 / 点击跳过",14,WHITE)
	draw_rect(FRAME,Color(tint,0.46*enter+out*0.62))

func spark(p,t,col,large=false):
	if t<0 or t>0.56: return
	var f = t/0.56
	var power = pow(1-f,2)
	var extent = 2.0 if large else 1.0
	light(p,195*extent*power,col)
	light(p,92*extent*power,WHITE)
	draw_arc(p,12+140*(1-power)*extent,0,TAU,90,Color(col,power),4*power+0.2,true)
	for j in 32:
		var d = Vector2.from_angle(j*2.4)
		var end = p+d*(40+j%8*26)*extent*(1-power)+Vector2(0,f*f*58)
		draw_line(end,end-d*(5+j%6*5)*power,Color(WHITE if j%3==1 else col,1-f),1+j%3,true)

func fracture(t):
	var p = clampf(t/0.92,0,1)
	var c = Color("ffcc74")
	draw_rect(Rect2(0,0,1152,358),Color(0.02,0.025,0.08,0.6*sin(p*PI)))
	if p<0.48:
		for j in 11:
			var a = C
			for k in 7:
				var b = C+Vector2.from_angle(j*0.57+sin(k*17+j)*0.095)*(k+1)*minf(26,p*135)
				streak(a,b,1.6,c)
				a = b
	light(C,480*sin(p*PI),Color(c,0.84))
	var f = smoothstep(0.24,1,p)
	for j in 86:
		var d = Vector2.from_angle(j*2.4)
		var point = C+d*(j%11*8+f*(130+j%13*28))+Vector2(0,145*f*f)
		var w = d*(j%8+4)*(1-f)
		if w.length()>0.6:
			draw_colored_polygon(PackedVector2Array([point+w*2.4,point-w+w.orthogonal(),point-w*0.4-w.orthogonal()]),Color(c if j%3==0 else Color("34324a"),1-f))
	draw_rect(FRAME,Color(1,0.94,0.78,0.74*maxf(0,1-absf(p-0.4)*6)))
	if p>0.4:
		label(Vector2(0,242),"斩  杀",68,g.GOLD,brush,1152)

func boons(i,t,defend):
	for j in 4:
		if g.hp[j]==0 or (defend and j!=i): continue
		var p = Vector2(85+278*j,493)
		var a = clampf(1.0-absf(t-0.23)*2,0,1)
		var heal = i==3 and not defend
		var tint = g.TEAL if heal else g.GOLD
		light(p,130,Color(tint,a*0.6))
		for k in 12:
			var x = p+Vector2(k*10-55,70-fposmod(t*192+k*31,157))
			jewel(x,6,Color(tint,a))
		if heal and t<0: continue
		if heal:
			label(p+Vector2(-100,-t*70),"+%d"%g.received[j] if g.received[j] else "满血",29,Color(tint,a),null,200)
		else:
			var pts = PackedVector2Array()
			for u in [Vector2(0,-39),Vector2(34,-26),Vector2(29,12),Vector2(0,39),Vector2(-29,12),Vector2(-34,-26),Vector2(0,-39)]: pts.append(p+u)
			draw_colored_polygon(pts,Color(0.05,0.13,0.24,a*0.9))
			draw_polyline(pts,Color(tint,a),3,true)
			jewel(p,18,Color(tint,a))

func _draw():
	if g.phase!="fx": return
	var i = g.actor
	var t = g.elapsed-g.hit_at
	var skill = g.move_id==1
	if skill and g.elapsed<g.CUT:
		cutin(i,g.elapsed)
		return
	if g.move_id==3:
		for j in 4:
			if g.received[j]<=0: continue
			var end = Vector2(85+278*j,498)
			if t<0:
				var pos = C.lerp(end,clampf(1+t/0.29,0,1))
				streak(C,pos,5,g.RED)
				light(pos,70,g.RED)
			else:
				spark(end,t,g.RED)
				label(end+Vector2(-100,-58*t),"−%d"%g.received[j],36,g.RED,null,200)
		return
	var tint = TINT[i]
	if skill and g.elapsed<g.CUT+0.15:
		draw_rect(FRAME,Color(tint,0.6*(1-(g.elapsed-g.CUT)/0.15)))
	if g.move_id==2 or (skill and i in [0,3]):
		boons(i,t,g.move_id==2)
		if not g.damage: return
	var strength = clampf(1-t*3,0,1)
	if skill: draw_rect(Rect2(0,0,1152,358),Color(0.03,0.01,0.1,0.39*strength))
	if i==0:
		for k in (2 if skill else 1):
			var d = Vector2(240,150 if k else -150)
			var q = clampf((t+0.12-k*0.08)*5,0,1)
			if q>0 and strength>0:
				streak(C-d,C-d+d*2*q,9*strength,Color(tint,strength))
	elif i==1:
		for k in (3 if skill else 1):
			var dt = t+(2-k)*0.115 if skill else t
			var offset = Vector2((k-2)*29,11*(k-2)) if skill else Vector2.ZERO
			var v = Vector2(660,145-k*120)
			var tip = C+offset+v*clampf(-dt/0.19,0,1)
			if dt>=-0.19 and dt<0.14:
				streak(tip,tip+v*0.57,4,Color(tint,1-maxf(0,dt)/0.14))
				light(tip,48,WHITE)
			if skill and k<2: spark(C+offset,dt,tint)
	elif i==2:
		var v = Vector2(-270,-260)
		var pos = C+v*clampf(-t/0.3,0,1)
		if strength>0:
			sigil(C,105+25*t,Color(tint,strength),t*3)
			streak(pos,pos+v,18 if skill else 6,Color(tint,strength))
			light(pos,105,Color(g.RED,strength))
		if skill: spark(C+Vector2(0,36),t-0.08,Color("ff7639"),true)
	else:
		if strength>0:
			sigil(C,85+60*t,Color(tint,strength),-t*2)
			streak(C+Vector2(0,-160),C+Vector2(0,100),12*strength,Color(tint,strength))
			streak(C+Vector2(-97,0),C+Vector2(97,0),5*strength,Color(tint,strength))
	spark(C,t,tint,skill)
	if g.foe==0 and t>0.1: fracture(t-0.1)
	if t>=0 and t<0.52:
		label(Vector2(0,234-65*t),"−%d"%g.damage,56 if skill else 42,g.GOLD if skill else WHITE,null,1152)

