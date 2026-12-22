extends Control
## Positions of the typeset labels. Pins, roads and footprints are projected
## from the same world data as the playable street.
const Plan = preload("res://scripts/kilnside/plan.gd")
const LABELS := {
	"wall":Vector2(45,99),"pottery":Vector2(131,89),"arch":Vector2(169,53),
	"ginnel":Vector2(288,65),"clay_step":Vector2(195,119),"pub":Vector2(89,130),
	"cars":Vector2(502,111),"platform":Vector2(548,59),"lucky_star":Vector2(141,157),
	"market":Vector2(242,154),"laundrette":Vector2(331,140),"lyles":Vector2(405,158),
	"stage":Vector2(270,202),"bench":Vector2(371,244),"phone_bench":Vector2(420,191),
	"library":Vector2(544,221),"returns":Vector2(556,188),"job_club":Vector2(548,260),
	"school":Vector2(105,193),"boiler":Vector2(109,230),"garden":Vector2(288,256),
	"canal":Vector2(44,245),"cafe":Vector2(185,268),"boat":Vector2(77,283),
}
const INK := Color("182639")
const GOLD := Color("ffc55b")
const CREAM := Color("fff0cb")
var buildings: Array[Building]
var here: Vector2
var _target := ""


func mark(id: String) -> void:
	_target = id
	queue_redraw()


func project(p: Vector2) -> Vector2:
	return (Vector2(325,160)+p*Vector2(4.44,2.01)).round()


func _draw() -> void:
	draw_rect(Rect2(0,36,640,256),Color("265468"))
	for i in 120:
		var p := Vector2(posmod(i*187,640),38+posmod(i*33,251))
		draw_rect(Rect2(p,Vector2(5+i%13,1)),Color("3b7281"))
	draw_rect(Rect2(21,46,581,242),Color("73615c"))
	draw_rect(Rect2(21,178,231,110),Color("416959"))
	draw_rect(Rect2(252,178,350,110),Color("5c5a6c"))
	draw_rect(Rect2(422,46,180,132),Color("5d636b"))
	for i in 3:
		draw_line(Vector2(15,40+i*3),Vector2(616,40+i*3),INK)
	for i in 74:
		draw_rect(Rect2(23+i*8,39,3,10),INK)
	for r in Plan.ROADS:
		var size3 := Vector2(r[2],r[3])*Vector2(4.44,2.01)
		var center := project(Vector2(r[0],r[1]))
		draw_rect(Rect2(center-size3/2,size3),Color("cbbb9d"))
		draw_dashed_line(center-size3*0.5*Vector2(int(r[2]>r[3]),int(r[3]>r[2])),
				center+size3*0.5*Vector2(int(r[2]>r[3]),int(r[3]>r[2])),Color("f4dbae"),1,4)
	for b in buildings:
		var a := b.global_position
		var opposite := b.to_global(Vector3(b.width,0,-b.depth))
		var rect := Rect2(project(Vector2(a.x,a.z)),Vector2.ZERO).expand(project(Vector2(opposite.x,opposite.z))).grow(-1)
		draw_rect(rect,Color("453846"))
		rect.position.y -= 2
		draw_rect(rect,Color("b27359") if a.x < 23 else Color("8c8690"))
		draw_rect(rect,Color("d4a47b"),false,1)
	for i in 52:
		var point := Vector2(205+posmod(i*61,231),189+posmod(i*31,96))
		draw_circle(point,4,Color("28494b"))
		draw_circle(point+Vector2.UP*2,3,Color("7d9c71"))
	for id in LABELS:
		var p := project(Plan.PLACES[id])
		draw_line(LABELS[id],p,CREAM,1)
		draw_circle(p,3,INK)
		draw_circle(p,2,CREAM)
	if _target != "":
		var dest := project(Plan.PLACES[_target])
		draw_dashed_line(project(here),dest,GOLD,2,5)
		draw_circle(dest,6,GOLD,false,2)
	var you := project(here)
	draw_circle(you,7,INK)
	draw_circle(you,5,GOLD)
	draw_circle(you,2,INK)
