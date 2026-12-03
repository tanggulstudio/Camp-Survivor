## Store — every file this game keeps on the device, in one place (COMPLIANCE.md #4 and #20).
## PC: %APPDATA%\CampSurvivorDefense\ · Android: the app's private storage · web build: the browser's IndexedDB
## (/userfs). Files:
##   settings.cfg  sound, enhanced graphics, screen shake, language, full screen
##   mp_char.cfg   your hero when you join someone's camp (class, promotion, level, gold, gear, upgrades …), so
##                 joining again carries on (web dmp.js csd-mp-dc-v1)
##   meta.cfg      embers, the augment codex (cards, levels, shards), draw pity counters, starting augments,
##                 "first time" rewards, Ember Altar levels, round 100 cleared (web csd-meta-v1, autoload/meta.gd)
##   run.cfg       the run in progress as of this morning, for Continue and lives (web csd-save-v1 / -am, RunSave)
## With Steam running, the same files are copied to Steam Cloud (SteamLink) and pulled back when the device has none.
## "Delete my data" (Settings) calls wipe_all(): every file under user:// and the Steam Cloud copies.
extends Node

const SETTINGS := "user://settings.cfg"
const META := "user://meta.cfg"
const RUN := "user://run.cfg"
## --slot=<name> (tests: several windows on one PC each keep their own hero) → user://mp_char_<name>.cfg
var MP_CHAR := "user://mp_char.cfg"
var FILES: Array[String] = []

var wiped := 0                 # files removed by the last wipe_all (tests)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slot="):
			MP_CHAR = "user://mp_char_%s.cfg" % a.trim_prefix("--slot=").validate_filename()
	FILES = [SETTINGS, MP_CHAR, META, RUN]
	# a fresh device (or a new PC) gets the Steam Cloud copies back before anything reads them
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		for f in FILES:
			if not FileAccess.file_exists(f):
				var b: PackedByteArray = st.cloud_read(f.get_file())
				if b.size() > 0:
					var fa := FileAccess.open(f, FileAccess.WRITE)
					if fa:
						fa.store_buffer(b)
						fa.close()
						print("[store] restored %s from Steam Cloud" % f.get_file())


func load_cfg(path: String) -> ConfigFile:
	var c := ConfigFile.new()
	if c.load(path) != OK:
		return null
	return c


func save_cfg(path: String, c: ConfigFile) -> void:
	if c.save(path) != OK:
		push_warning("[store] could not write " + path)
		return
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		st.cloud_write(path.get_file(), FileAccess.get_file_as_bytes(path))


func has(path: String) -> bool:
	return FileAccess.file_exists(path)


## One file gone (here and in Steam Cloud): the run save when a run ends.
func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		st.cloud_delete(path.get_file())


## Deletes everything this game wrote on the device (all of user://, folders included) and the Steam Cloud copies.
## Returns how many files went.
func wipe_all() -> int:
	wiped = _wipe_dir("user://")
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		for f in FILES:
			st.cloud_delete(f.get_file())
	print("[store] deleted %d files" % wiped)
	return wiped


func _wipe_dir(dir: String) -> int:
	var n := 0
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	d.include_hidden = true
	for f in d.get_files():
		if d.remove(f) == OK:
			n += 1
	for sub in d.get_directories():
		n += _wipe_dir(dir.path_join(sub))
		d.remove(sub)
	return n


## Files left under user:// (tests: should be 0 right after wipe_all, apart from what the engine reopens).
func count_files(dir := "user://") -> int:
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	d.include_hidden = true
	var n := d.get_files().size()
	for sub in d.get_directories():
		n += count_files(dir.path_join(sub))
	return n
