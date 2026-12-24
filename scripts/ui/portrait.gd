extends Control
## Small, two-pixel brush portraits. The coat palette is shared with the
## street actors. Blink and mouth changes stop when a bubble goes away.
const INK := Color("20192c")
const CAST := {
	# Skin, hair, coat, cut, detail.
	"hero":[2,"493134","hero-coat","part","scarf"],
	"fiona":[3,"572a32","cloth-cream","bun","band"],
	"gary":[5,"261d27","cloth-mustard","crop","beard"],
	"winston":[3,"beb4a4","cloth-olive","bald","moustache"],
	"edna":[2,"e4d5ba","cloth-burgundy","bun","glasses"],
	"dev":[4,"211927","paint-green","part","beard"],
	"kez":[3,"482937","cloth-denim","bob","cap"],
	"leon":[5,"291d2c","cloth-burgundy","curls","stud"],
	"ball":[1,"973e26","cloth-mustard","tuft","freckles"],
	"nadia":[4,"2c2028","cloth-burgundy","long","hoops"],
	"train":[4,"353141","cloth-charcoal","bald","glasses"],
	"iris":[1,"aa4729","cloth-mustard","long","freckles"],
	"pete":[2,"b8b2a1","cloth-navy","bald","beard"],
	"ruth":[5,"524958","paint-green","curls","glasses"],
	"malcolm":[2,"6b483b","cloth-navy","part","tie"],
	"book":[4,"4b2e31","cloth-olive","bob","glasses"],
	"priya":[4,"271b29","cloth-denim","bun","hoops"],
	"hamid":[3,"42242a","paint-green","part","moustache"],
	"callum":[2,"633f2b","cloth-denim","crop","cap"],
	"sofia":[3,"59333b","paint-oxblood","curls","hoops"],
	"trolley":[5,"221825","cloth-cream","tuft","cap"],
}
var subject := "hero"
var _tick := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(44,48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var before := floori(_tick)
	_tick += delta*7
	if floori(_tick) != before:
		queue_redraw()


func _p(x: int,y: int,w: int,h: int,c: Color) -> void:
	draw_rect(Rect2(x*2,y*2,w*2,h*2),c)


func _draw() -> void:
	var spec: Array = CAST.get(subject,CAST.hero)
	var skin := Palette.color("skin-"+str(spec[0]))
	var hair := Color(spec[1])
	var coat := Palette.color(spec[2])
	var hi := skin.lightened(0.19)
	var shade := skin.lerp(Color("702d35"),0.43)
	var shine := hair.lerp(Color("ffb473"),0.34)
	var style: String = spec[3]
	var trim: String = spec[4]
	var brass := Color("ffc464")
	_p(0,0,22,24,Color("3c475f"))
	_p(1,1,20,22,Color("647787"))
	_p(3,3,16,19,Color("86a199"))
	_p(4,5,14,13,INK)
	_p(6,3,11,15,INK)
	_p(7,2,8,2,INK)
	_p(5,5,12,11,hair)
	if style in ["long","bob","curls"]:
		_p(3,6,16,13,INK)
		_p(4,6,14,12,hair)
		if style == "long":
			_p(3,12,15,10,hair)
	if style == "bun":
		_p(3,2,6,5,INK)
		_p(4,1,4,5,hair)
		_p(4,2,2,1,shine)
	_p(2,21,18,3,INK)
	_p(5,19,12,3,INK)
	_p(3,22,16,2,coat)
	_p(5,20,12,4,coat)
	_p(5,20,5,1,coat.lightened(0.32))
	_p(9,16,5,5,shade)
	_p(10,21,3,1,hi)
	_p(7,6,10,10,skin)
	_p(8,15,8,2,skin)
	_p(10,17,5,1,shade)
	_p(5,11,2,3,shade)
	_p(7,10,2,5,shade)
	_p(10,6,6,4,hi)
	_p(12,12,1,2,shade)
	_p(13,13,1,1,hi)
	_p(14,12,2,1,hi)
	if style != "bald":
		_p(6,4,11,3,hair)
		_p(7,3,9,2,hair)
		_p(6,6,3,4,hair)
		_p(7,4,5,1,shine)
		_p(6,5,2,1,shine)
		if style in ["part","bob","long","bun"]:
			_p(8,6,4,2,hair)
			_p(10,6,4,1,hair)
			_p(15,6,2,2,hair)
		elif style == "curls":
			for i in 4:
				_p(4+i*4,4-i%2,3,5,hair)
				_p(4+i*4,4-i%2,2,1,shine)
		elif style == "tuft":
			_p(11,1,4,4,hair)
			_p(14,1,3,2,hair)
			_p(12,6,3,2,hair)
	else:
		_p(8,4,7,3,hi)
		_p(9,3,5,2,hi)
		_p(9,7,6,1,skin)
	if trim == "band":
		_p(6,5,10,1,Color("e65949"))
		_p(6,6,2,2,Color("ff9960"))
	if trim == "cap":
		_p(4,4,14,3,coat)
		_p(6,2,10,3,coat)
		_p(5,5,15,2,brass)
		_p(13,3,2,2,INK)
	if trim in ["stud","hoops"]:
		_p(5,13,1,1 if trim == "stud" else 3,brass)
	if trim in ["beard","moustache"]:
		_p(10,14,6,1,hair)
		_p(9,15,1,1,hair)
		if trim == "beard":
			_p(8,13,2,4,hair)
			_p(9,16,7,2,hair)
			_p(10,18,5,1,hair)
	for x in [9,14]:
		_p(x,9,3,1,hair)
		_p(x+1,11,1,1 if int(_tick)%25==20 else 2,INK)
		if trim == "glasses":
			draw_rect(Rect2((x-1)*2,20,8,8),INK,false,2)
		if trim == "freckles":
			_p(x,13,1,1,shade)
			_p(x+2,13,1,1,shade)
	if trim == "glasses":
		_p(12,11,1,1,INK)
	if trim == "scarf":
		_p(7,19,9,3,brass)
		_p(8,22,2,2,brass)
	if trim == "tie":
		_p(11,21,2,3,Color("c14a44"))
	_p(11,15,3,2 if _tick < 7 and int(_tick)%3 == 1 else 1,INK)
