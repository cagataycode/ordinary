extends Node
## A small acoustic score. All samples are synthesized locally. Each part
## enters on its own beat, so even one participant can carry the last walk.
const Plan = preload("res://scripts/kilnside/plan.gd")
const RATE := 16000
# Pitch, decay, noise and the gap between the two attacks of a street sound.
const SOUNDS := {
	"edna":[760,8,0.04,0.27], "dev":[130,30,0.7,0.13], "kez":[97,12,0.7,0.36],
	"leon":[640,46,0.35,0.08], "ball":[86,19,0.18,0.48], "fiona":[1760,12,0.2,0.09],
	"gary":[207,13,0.6,0.13], "winston":[392,4,0.08,0.27], "nadia":[820,32,0.3,0.22],
	"train":[878,7,0.01,0.26], "iris":[196,3,0.015,0.45], "pete":[1060,14,0.33,0.22],
	"ruth":[170,20,0.48,0.12], "malcolm":[440,5,0.005,0.3], "book":[90,15,0.5,0.19],
	"hamid":[125,13,0.2,0.28], "priya":[78,6,0.18,0.16], "callum":[810,23,0.4,0.17],
	"sofia":[1397,9,0.02,0.16], "trolley":[222,14,0.47,0.08]
}
# The bag and the shops, in the same terms, and how loud.
const EFFECTS := {
	"coins":[2349,18,0.12,0.07,-20], "thump":[70,16,0.45,0.0,-14], "dial":[425,3,0.01,0.4,-24],
	"crunch":[240,26,0.85,0.16,-22], "purr":[31,1.6,0.35,0.0,-16], "warm":[587,3,0.005,0.16,-18],
}
const CHORD := [146.83,220.0,293.66,329.63,369.99,440.0,493.88,587.33]
const PHRASE := [0,2,4,1,6,5,3,1,0,4,7,5,2,1,3,2]
var _silent := DisplayServer.get_name() == "headless"
var _notes: Array[AudioStreamPlayer] = []
var _beds: Array[AudioStreamPlayer] = []
var _bell: AudioStreamPlayer
var _feet: AudioStreamPlayer
var _effects := {}
var _step := 0.0
var _beat := 0
var _until_beat := 0.0
var _rng := RandomNumberGenerator.new()


func _clip(samples: PackedByteArray, loop := false) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.data = samples
	stream.mix_rate = RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	if loop:
		stream.loop_begin = 0
		stream.loop_end = samples.size() >> 1
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream


func _strike(hz: float, decay: float, noise: float, gap := 0.0) -> AudioStreamWAV:
	var length := mini(int(RATE*(gap+6.0/decay)),RATE*3)
	var data := PackedByteArray()
	data.resize(length*2)
	for i in length:
		var t := float(i)/RATE
		var second := gap>0 and t>=gap
		if second: t -= gap
		var phase := t*TAU*hz*(1.125 if second else 1.0)
		var sample := sin(phase)+sin(phase*2.002)*0.25+sin(phase*3.01)*0.12
		sample = lerpf(sample,_rng.randf_range(-1,1),noise)
		var env := exp(-t*decay)*minf(1,t*240)
		if gap>0 and not second:
			env *= minf(1,(gap-t)*200)
		data.encode_s16(i*2,int(sample*env*16000))
	return _clip(data)


func _bed(index: int) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(RATE*8)
	var wind := 0.0
	for i in RATE*4:
		var t := float(i)/RATE
		wind = lerpf(wind,_rng.randf_range(-1,1),[0.04,0.09,0.018,0.16][index])
		var wave := sin(t*TAU*(55+index*11))*0.15+sin(t*TAU*(110+index*22))*0.07
		var swell := 0.65+0.3*sin(t*PI)
		data.encode_s16(i*2,int((wave+wind*swell)*12000))
	return _clip(data,true)


func _player(stream: AudioStream, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = volume
	p.max_polyphony = 3
	add_child(p)
	return p


func setup(hero: Player) -> void:
	_rng.seed = 713
	var ear := AudioListener3D.new()
	hero.add_child(ear)
	ear.position.y = 1.5
	ear.make_current()
	for id in SOUNDS:
		var spec: Array = SOUNDS[id]
		Stories.book.state_of(id).story.cue.sound = _strike(spec[0],spec[1],spec[2],spec[3])
	if _silent:
		return
	for hz in CHORD:
		_notes.append(_player(_strike(hz,2.1,0.002),-21))
	for i in 4:
		var p := _player(_bed(i),-65)
		p.play()
		_beds.append(p)
	_feet = _player(_strike(72,38,0.64),-27)
	for name: String in EFFECTS:
		var e: Array = EFFECTS[name]
		_effects[name] = _player(_strike(e[0],e[1],e[2],e[3]),e[4])
	_bell = _player(_strike(523.25,2.7,0.025,0.62),-22)
	Clock.hour_struck.connect(func(_h: int): _bell.play())


func update(delta: float, hero: Player, festival: bool) -> void:
	if _silent:
		return
	var district := Plan.district(hero.position)
	var warmth := Stories.book.area_warmth(Plan.AREAS[district])
	for i in 4:
		var volume := -27.0+warmth*6 if i == district else -65.0
		_beds[i].volume_db = move_toward(_beds[i].volume_db,volume,delta*24)
	_step -= delta
	if hero.is_moving() and _step <= 0:
		_feet.pitch_scale = _rng.randf_range(0.9,1.08)
		_feet.play()
		_step = 0.23 if hero.hurrying else 0.32
	_until_beat -= delta
	if _until_beat > 0:
		return
	_until_beat += 0.425
	_beat = (_beat+1)%16
	var square := hero.position.distance_to(Plan.point("chimney")) < 20
	if not festival and not square:
		if warmth>=0.3 and _beat%4==0:
			_notes[district].play()
		return
	if festival or warmth >= 0.6:
		if _beat%4 == 0:
			_notes[PHRASE[_beat]].play()
	var part := 0
	for s in Stories.book.all():
		if not s.story.required:
			continue
		if s.is_done() and part==_beat:
			_notes[PHRASE[part]].play()
		part += 1


func arrival(index: int) -> void:
	if not _silent:
		_notes[PHRASE[index%PHRASE.size()]].play()
		_notes[0].play()


## A small sound of the hero's own: coins, a thump, the cat.
func effect(name: String) -> void:
	if _effects.has(name):
		_effects[name].play()
