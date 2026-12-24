extends RefCounted
## Twelve-pixel pictures of what's in the bag. Each shape is drawn once and
## recoloured: k outline, a main colour, b second colour, c light.
const SHAPES := {
	"box": "............/.kkkkkkkkkk./.kccccccccck/.kaaaaaaaack/.kaabbbbaack/.kabccccback/.kabccccback/.kaabbbbaack/.kaaaaaaaack/.kaaaaaaaack/.kkkkkkkkkkk/............",
	"carton": "....kkkk..../....kbbk..../...kcccck.../..kccccaak../..kccccaak../..kbbbbbbk../..kcbbbbak../..kccbbaak../..kccccaak../..kccccaak../..kkkkkkkk../............",
	"can": "............/...kkkkkk.../..kcccccck../..kkkkkkkk../..kacaaaak../..kacbbbak../..kabbbbak../..kacbbbak../..kacaaaak../..kcccccck../...kkkkkk.../............",
	"tin": "............/.kkkkkkkkkk./kccccccccck./kkkkkkkkkkk./kacaaaaaaak./kacbbbbbaak./kaccccccaak./kacbbbbbaak./kacaaaaaaak./kccccccccck./.kkkkkkkkk../............",
	"wedge": "............/.........kk./.......kkck./.....kkccck./...kkcccbbk./.kkcccbbaak./kccccbbaack./kcccbbaacck./kccbbaaccck./kkkkkkkkkkk./............/............",
	"cells": "............/..kk....kk../.kcckkkkcck./.kaaakkaaak./.kacakkacak./.kacakkacak./.kacakkacak./.kbbbkkbbbk./.kbcbkkbcbk./.kbbbkkbbbk./.kkkkkkkkkk./............",
	"paper": "............/.kkkkkkkkk../.kcccccccck./.kbbbbbbbck./.kcccccccck./.kaaackkkck./.kaaacccccck/.kaaackkkck./.kcccccccck./.kckkkkkkck./.kkkkkkkkkk./............",
	"tube": "............/.......kkk../......kaack./.....kabaak./....kabcbak./...kaabbak../..kaaaaak.../.kaaaaak..../.kccaak...../..kcck....../...kk......./............",
	"pencils": "............/..k..k..k.../.kck.kck.kck/.kak.kbk.kak/.kak.kbk.kak/.kak.kbk.kak/.kak.kbk.kak/.kak.kbk.kak/.kak.kbk.kak/.kkk.kkk.kkk/.kck.kck.kck/.kkk.kkk.kkk",
	"book": "............/..kkkkkkkk../.kaaaaaaack./.kabbbbback./.kabcccback./.kabbbbback./.kaaaaaaack./.kaaaaaaack./.kabbbaaack./.kaaaaaaack./.kkkkkkkkkk./............",
	"card": "............/............/kkkkkkkkkkkk/kccccccccccck/kcaaaaaaaack/kcaacaaaaack/kcaaaaaccack/kcbbabbbbbck/kcbbbbbbbbck/kcccccccccck/kkkkkkkkkkkk/............",
	"record": "...kkkkkk.../..kaaaaaak../.kaakkkkcak./kaakaaaakaak/kakakkkkacak/kakakbbkakak/kakakbbkakak/kakakkkkakak/kaakaaaakaak/.kaakkkkaak./..kaaaaaak../...kkkkkk...",
	"ball": "...kkkkkk.../..kccccccK../.kcckkkccck./kccckkkcccck/kcccckccccck/kkccccccckkk/kkkccccccckk/kkccckkkcckk/kccckkkkkcck/.kccckkkcck./..kccccccK../...kkkkkk...",
	"gloves": "............/..k.k..k.k../.kakak.kakak/.kakakkakakk/.kaaaakaaaak/kkaaaakaaaak/kaaaaakaaaak/kaaaaakaaaak/.kaaaakaaaak/.kbbbbkbbbbk/.kbbbbkbbbbk/..kkkk.kkkk.",
	"cream": "............/....kkkk..../....kbbk..../...kkkkkk.../...kccccak../...kcbbcak../...kcbbcak../...kccccak../...kccccak../....kccak.../....kkkkk.../............",
	"fruit": "......kk..../.....kbk..../...kkbkkk.../..kaaaaaak../.kacaaaaaak./.kccaaaaaak./.kcaaaaaaak./.kaaaaaaaak./.kaaaaaaaak./..kaaaaaak../...kkkkkk.../............",
	"net": ".....kk...../....kbbk..../...kkkkkk.../..kaakkaak../.kacakacaak./.kaaakaaaak./..kkkkkkkk../..kaakkaak../.kacakacaak./.kaaakaaaak./..kkkkkkkk../............",
	"flowers": "..kk..kk..../.kaakkaakkk./.kacaaacaaak/..kaaaaaacak/..kkaacaaaak/...kkbbbkkk./....kbbbk.../...kccbcck../...kcccccck./....kcccck../....kccck.../.....kkk....",
	"packet": "............/..kkkkkkkk../..kcccccck../..kaaaaaak../..kabbbbak../..kabccbak../..kabccbak../..kabbbbak../..kaaaaaak../..kaaaaaak../..kcccccck../..kkkkkkkk..",
	"chips": "..k.kk.k..../.kakaakakk../.kakaakakak./.kakaakakak./kkaaaaaaaakk/kcckkkkkkcck/kccccccccck./.kcbbbbbbk../.kccccccck../..kcccccck../..kkkkkkk.../............",
	"cup": "...b..b...../..b..b....../...b..b...../.kkkkkkkk.../.kbbbbbbkkk./.kccccccakck/.kccccccakck/.kccccccakk./.kaaaaaak.../..kccccak.../..kkkkkk..../............",
	"bar": "............/............/.kkkkkkkkkk./.kbbbaaaaak./.kbbbaacaak./.kbbbaaaaak./.kbbbacccak./.kbbbaaaaak./.kbbbaacaak./.kkkkkkkkkk./............/............",
	"loaf": "............/............/...kkkkkk.../..kaaaaaakk./.kacaacaacak/kaacaacaacak/kaaaaaaaaaak/kabaabaabaak/kbbbbbbbbbbk/.kkkkkkkkkk./............/............",
	"bun": "............/............/...kkkkkk.../..kcccccck../.kcccccccck./kcccbcccbcck/kaccacccacak/kaaaaaaaaaak/kbaaaaaaaabk/.kkkkkkkkkk./............/............",
}
const ITEMS := {
	&"tea": ["box", "paint-green", "rust"], &"milk": ["carton", "render-grey", "cloth-denim"],
	&"biscuits": ["box", "paint-oxblood", "cloth-mustard"], &"soup": ["tin", "paint-oxblood", "frame"],
	&"sandwich": ["wedge", "grass", "cloth-mustard"], &"batteries": ["cells", "cloth-mustard", "slate"],
	&"catfood": ["tin", "cloth-denim", "ember"], &"paper": ["paper", "render-grey", "slate"],
	&"mints": ["tube", "neon-cyan", "cloth-navy"], &"pencils": ["pencils", "cloth-mustard", "paint-oxblood"],
	&"puzzles": ["book", "cloth-mustard", "slate"], &"postcard": ["card", "neon-cyan", "cloth-denim"],
	&"paperback": ["book", "cloth-burgundy", "cloth-cream"], &"record": ["record", "slate", "paint-oxblood"],
	&"football": ["ball", "frame", "slate"], &"gloves": ["gloves", "cloth-burgundy", "cloth-cream"],
	&"cream": ["cream", "render-grey", "neon-rose"], &"lozenges": ["tube", "ember", "cloth-cream"],
	&"oranges": ["net", "ember", "rust"], &"apple": ["fruit", "paint-oxblood", "grass"],
	&"flowers": ["flowers", "cloth-mustard", "grass"], &"seeds": ["packet", "grass", "paint-oxblood"],
	&"chips": ["chips", "cloth-mustard", "render-grey"], &"cuppa": ["cup", "render-grey", "bark"],
	&"cola": ["can", "paint-oxblood", "frame"], &"crisps": ["packet", "cloth-denim", "cloth-mustard"],
	&"chocolate": ["bar", "bark", "neon-rose"], &"loaf": ["loaf", "wood", "bark"],
	&"bun": ["bun", "wood", "neon-rose"],
}
const INK := Color("141b2e")
static var _drawn := {}


static func of(item: StringName) -> Texture2D:
	if not _drawn.has(item):
		var spec: Array = ITEMS[item]
		var paint := {"k": INK, "K": INK, "a": Palette.color(spec[1]), "b": Palette.color(spec[2]), "c": Color("fff1cf")}
		var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		var rows: PackedStringArray = String(SHAPES[spec[0]]).split("/")
		for y in mini(12, rows.size()):
			for x in mini(12, rows[y].length()):
				if paint.has(rows[y][x]):
					img.set_pixel(x, y, paint[rows[y][x]])
		_drawn[item] = ImageTexture.create_from_image(img)
	return _drawn[item]
