extends Control
## Animated day break or return journey, drawn on the 640-pixel grid.
var travelling := false
var time := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(640,360)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	time += delta
	queue_redraw()


func _draw() -> void:
	var now := minf(1.0,time/2.5)
	var upper := Color("1d2541")
	var lower := Color("f6ae66") if not travelling else Color("ea7f6a").lerp(Color("757bba"),now)
	for y in range(0,200,5):
		draw_rect(Rect2(0,y,640,5),upper.lerp(lower,pow(y/205.0,1.8)))
	draw_circle(Vector2(449,roundf(140+43*now if travelling else 136-62*now)),21,Color("ffe0a2"))
	for i in 12:
		var x := posmod(i*193-roundi(time*8),700)-70
		draw_rect(Rect2(x,45+posmod(i*87,100),27+i*3,2),Color("ffcc8f50"))
	for k in 2:
		var near := k == 1
		var speed := 29.0 if near else 8.0
		for i in 23:
			var x := posmod(32*i-roundi(time*speed if travelling else 0),736)-48
			var y := 178+22*k-posmod(51*i,57)
			var col := Color("192238") if near else Color("47405a")
			draw_rect(Rect2(x,y,34,205-y),col)
			draw_rect(Rect2(x+8,y-(14 if i%5 else 59),8,60),col)
			for j in 3:
				if (i+j+k)%3:
					draw_rect(Rect2(x+6+7*j,y+6,3,6),Color("ffcb83") if i%4 else Color("8ba1ac"))
	draw_rect(Rect2(0,196,640,164),Color("101728"))
	if travelling:
		for i in 5:
			var x := roundi(-78+time*311)-i*151
			draw_rect(Rect2(x,169,149,25),Color("852e3b"))
			draw_rect(Rect2(x,166,149,4),Color("3c3850"))
			draw_rect(Rect2(x,190,149,2),Color("fab366"))
			for j in 8:
				draw_rect(Rect2(x+7+j*17,173,12,10),Color("ffd595") if j%3 else Color("a6c2ce"))
			for j in [17,130]:
				draw_rect(Rect2(x+j,194,16,5),Color("0c1121"))
	for i in range(0,640,11):
		draw_rect(Rect2(i,199,8,2),Color("3c4656"))
	var line := "K I L N S I D E   H A L T     /     08:20    –    17:30" if travelling else "P O T T E R Y   R O W      /      " + GameTime.format(Clock.minute)
	draw_string(ThemeDB.fallback_font,Vector2(0,292),line,HORIZONTAL_ALIGNMENT_CENTER,640,11,Color("ffc678"))
