## Store — every file this game keeps on the device, in one place (COMPLIANCE.md #4 and #20).
## PC: %APPDATA%\CampSurvivorDefense\ · Android: the app's private storage · web build: the browser's IndexedDB
## (/userfs). Files:
##   settings.cfg  sound, enhanced graphics, screen shake, language, full screen
##   mp_char.cfg   your hero when you join someone's camp (class, promotion, level, gold, gear, upgrades …), so
##                 joining again carries on (web dmp.js csd-mp-dc-v1)
##   meta.cfg      embers, the augment codex (cards, levels, shards), draw pity counters, starting augments,
##                 "first time" rewards, Ember Altar levels, round 100 cleared (web csd-meta-v1, autoload/meta.gd)
##   run.cfg       the run in progress as of this morning, for Continue and lives (web csd-save-v1 / -am, RunSave)
##   <file>.bak    the save before the last one of each file above, used when the newest can't be read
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


## Safe saving: each file is written to <file>.tmp first and read back; only then the old file becomes
## <file>.bak (the save before) and the new one takes its place. If a file can't be read (cut off by a crash or
## a full disk), load_cfg quietly falls back to the .bak copy.
var recovered: Array[String] = []    # files that came back from their .bak this session


func load_cfg(path: String) -> ConfigFile:
	var c := ConfigFile.new()
	if FileAccess.file_exists(path) and c.load(path) == OK:
		return c
	var bak := path + ".bak"
	if FileAccess.file_exists(bak):
		var b := ConfigFile.new()
		if b.load(bak) == OK:
			push_warning("[store] %s could not be read, using the previous save" % path.get_file())
			recovered.append(path.get_file())
			return b
	return null


func save_cfg(path: String, c: ConfigFile) -> void:
	var tmp := path + ".tmp"
	if c.save(tmp) != OK:
		push_warning("[store] could not write " + path)
		return
	var chk := ConfigFile.new()
	if chk.load(tmp) != OK:
		push_warning("[store] the new %s did not read back, keeping the old one" % path.get_file())
		DirAccess.remove_absolute(tmp)
		return
	if FileAccess.file_exists(path):
		var old := ConfigFile.new()
		# only a good old file becomes the backup (a broken one would replace a good .bak)
		if old.load(path) == OK:
			DirAccess.rename_absolute(path, path + ".bak")
		else:
			DirAccess.remove_absolute(path)
	if DirAccess.rename_absolute(tmp, path) != OK:
		push_warning("[store] could not move the new " + path.get_file() + " in place")
		return
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		st.cloud_write(path.get_file(), FileAccess.get_file_as_bytes(path))


func has(path: String) -> bool:
	return FileAccess.file_exists(path)


## One file gone (here and in Steam Cloud): the run save when a run ends.
func remove(path: String) -> void:
	for f in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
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
