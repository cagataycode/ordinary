extends RefCounted
## Checkpoints contain the outstanding choices as well as yesterday's state.
## The story definitions and meshes always come from the installed game.
const VERSION := 1
var path := "user://kilnside.cfg"


func read() -> ConfigFile:
	var file := ConfigFile.new()
	if file.load(path) != OK or file.get_value("day","version",0) != VERSION:
		return null
	for s in Stories.book.all():
		if not file.has_section_key("cast", s.story.id):
			return null
	return file


func write(position: Vector3, spots: Dictionary, town := {}) -> Error:
	var file := ConfigFile.new()
	file.set_value("day","version",VERSION)
	file.set_value("day","day",Clock.day)
	file.set_value("day","minute",Clock.minute)
	file.set_value("day","position",position)
	file.set_value("day","started",Stories.situations_started)
	file.set_value("day","traits",Stories.traits.snapshot())
	file.set_value("town","carried",town)
	for id in spots:
		file.set_value("cast",id,Stories.book.state_of(id).snapshot())
		file.set_value("seen",id,spots[id].contribution_seen)
	var err := file.save(path+".tmp")
	if err != OK:
		return err
	return DirAccess.rename_absolute(path+".tmp",path)


## The bag, the money, the gifts and the cat. Empty in a save from before them.
func town(file: ConfigFile) -> Dictionary:
	return file.get_value("town","carried",{})


func restore(file: ConfigFile, spots: Dictionary) -> Vector3:
	for id in spots:
		Stories.book.state_of(id).restore(file.get_value("cast",id))
		spots[id].contribution_seen = file.get_value("seen",id,false)
	Stories.traits.restore(file.get_value("day","traits"))
	Stories.situations_started = file.get_value("day","started")
	Clock.set_time(file.get_value("day","day"),file.get_value("day","minute"))
	return file.get_value("day","position")
