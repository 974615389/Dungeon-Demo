extends RefCounted

# Four directional columns, four walking poses. Each piece is aligned to the feet.
const HAIR = [["172039","303c62","596589","8aa2bb"],["802b29","b94828","e67e42","ffd58b"],["644778","a794c3","e6deff","ffffff"],["ad5928","e59942","ffce72","fff3ab"],["6f291c","a94821","da7139","ffb560"]]
const CLOTH = [["484763","8294b0","dae9f5","c92c3c"],["154747","377c54","a7ce6b","61a344"],["37224f","6b4192","c7a4e9","613583"],["735b70","d8dbe5","fffdeb","fff7d7"],["502f2a","885136","ce9854","7d3933"]]
const FRONT = [
"......kkk....k....",
"....kk222kkkk2k...",
"...k2333332332kk..",
"..k2334443333332k.",
"..k3243323324332k.",
".k233323223333322k",
".k2322s22s2323232k",
".k22ss2sssss22s22k",
".k12skksssskks22k.",
"..k1sfessssfes21k.",
"..k1seessssees1k..",
"...ksppssssppsk...",
"....kksssssskk....",
"......kkkkkk......"]
const BACK = [
"......kkk....k....",
"....kk222kkkk2k...",
"...k2333332332kk..",
"..k2334443333332k.",
"..k3243323324332k.",
".k233323223333322k",
".k232232223223232k",
".k222322222223222k",
"..k2222122122222k.",
"..k1222212221221k.",
"...k12122221211k..",
"...k1112112111k...",
"....k11k111k1k....",
".....kk.kkk.k....."]
const SIDE = [
"......kkk....k....",
"....kk222kkkk2k...",
"...k23333333222k..",
"..k2334443333332k.",
"..k3243323324332k.",
".k233323223333322k",
".k23222232232ss2k.",
".k2222222222sssssk",
"..k12221222ssskksk",
"..k11222122sssfeek",
"...k1112121ssseesk",
"....k111112sssppsk",
".....kk11kssssssk.",
".......kk.kkkkkk.."]
const BODY = [
"...krrrrrrrrk...",
"..kggrrrrrrggk..",
".kcbagccccgacbk.",
".kcbabggggbabbk.",
".kbbabcggcbabbk.",
"..kakabbbaakak..",
"..kskggkkggksk..",
"..kkkabggbakkk..",
"...kabbggbbak...",
"...kggggggggk..."]
const CAPE = [
"...krrrrrrrrk...",
"..kgrrrrrrrrgk..",
".kcbrrrrggrrbck.",
".kcbrrrggrrrbck.",
".kabrrrrgrrrbak.",
"..krrrrrrrrrrk..",
"..krrrarrarrrk..",
"..krrarrrrarrrk.",
".krrarrrrrrarrk.",
".kggggggggggggk."]
const CHEST = [
"..kkkkkkkkkkkkkk..",
".kggggggggggggggk.",
"kgbgddddddddddgbgk",
"kgggbrbbrbbrbbgggk",
"kgagbbbbbbbbbbgagk",
"kggggggggggggggggk",
"kaaaaaaggggaaaaaak",
"kgggggggkkgggggggk",
"kgagbbbgkkgbbbgagk",
"kgagbbbggggbbbgagk",
"kgagbbbbbbbbbbgagk",
"kggggggggggggggggk",
".kkkkkkkkkkkkkkkk."]
var sheets = []
var chest
var ink = {}
var canvas

func stamp(rows,x,y,mirror=false):
	for j in rows.size():
		for h in rows[j].length():
			var token=rows[j][h]
			if token!=".":
				canvas.set_pixel(x+(rows[j].length()-1-h if mirror else h),y+j,ink[token])

func _init():
	for i in 5:
		ink={"k":Color("181526"),"s":Color("ffd199"),"p":Color("f4936e"),"e":Color(["408fcc","318760","9f60ce","3688c5","806340"][i]),"f":Color.WHITE,"g":Color("ffd368"),"d":Color("b84725")}
		for j in 4:
			ink[str(j+1)] = Color(HAIR[i][j])
			ink["abcr"[j]] = Color(CLOTH[i][j])
		canvas = Image.create(112,128,false,Image.FORMAT_RGBA8)
		for dir in 4:
			for step in 4:
				var x=dir*28
				var y=step*32
				var h=y+3+int(step%2==0)
				for foot in 2:
					var lift=int(step==1+foot*2)
					stamp(["kkkkk","kbbak","kbaak","kabbk","kggak","kaakk","kkkkk"],x+8+7*foot,y+24-2*lift)
				if i==1:
					stamp(["..kkk..",".k333k.","k43322k","k33332k","k23222k",".k222k.",".k22k..","k22k...","k2k....",".k....."],x+(19 if dir==2 else 2),h+3)
				if i in [2,3]:
					stamp(["k322222222222223k","k322222222222223k","k332222222222233k","k233322222222332k","k233322222222332k","k223322222223322k","k322222222222223k","k321222222222123k","k21k222222222k12k","kk.k111111111k.kk"],x+5,h+11)
				stamp(CAPE if dir==1 else BODY,x+6,h+12)
				stamp([FRONT,BACK,SIDE,SIDE][dir],x+5,h,dir==2)
				if i==0:
					stamp(["..kk",".kcrk","krrrk","krak.","kak.."],x+(19 if dir!=3 else 3),h+14,dir==3)
				if i==1 and dir==0: stamp(["ksk","kps","kkk"],x+4,h+8)
				if i==2 or i==3:
					stamp([".....g.....","g...gfg...g",".ggggegggg."],x+9,h+3)
				if i==3:
					stamp([".....kkkkkkkk.....","...kkcccccccckk...","..kccggggggggcck..",".kccg........gcck.","kccg..........gcck"],x+5,h)
				if i==4 and dir==0:
					stamp(["k32sssss23k","k33kkkk233k","k232332332k",".k2333322k.","..k23222k..","...k22kk...","....kk....."],x+8,h+10)
		sheets.append(ImageTexture.create_from_image(canvas))
	canvas = Image.create(18,13,false,Image.FORMAT_RGBA8)
	stamp(CHEST,0,0)
	chest=ImageTexture.create_from_image(canvas)



