## Store — every file this game keeps on the device, in one place (COMPLIANCE.md #4 and #20).
## PC: %APPDATA%\CampSurvivorDefense\ · Android: the app's private storage · web build: the browser's IndexedDB
## (/userfs). Files:
## Three save slots (title screen → "Save slot"): each slot has its own meta.cfg and run.cfg in
## user://save/slot<N>/ (the slot in use is kept in settings.cfg [ui] slot). The first start after this change moves
## an older user://meta.cfg / run.cfg into slot 1.
##   settings.cfg  sound, enhanced graphics, screen shake, language, full screen, text size, keys, save slot
##   mp_char.cfg   your hero when you join someone's camp (class, promotion, level, gold, gear, upgrades …), so
##                 joining again carries on (web dmp.js csd-mp-dc-v1)
##   meta.cfg      embers, the augment codex (cards, levels, shards), draw pity counters, starting augments,
##                 "first time" rewards, Ember Altar levels, round 100 cleared (web csd-meta-v1, autoload/meta.gd)
##   run.cfg       the run in progress as of this morning, for Continue and lives (web csd-save-v1 / -am, RunSave)
##   <file>.bak    the save before the last one of each file above, used when the newest can't be read
## With Steam running, the same files are copied to Steam Cloud (SteamLink) and pulled back when the device has none.
## Steam Cloud names: cloud_name() — the path under user:// with "/" → "_" ("save_slot2_meta.cfg"). For Steam
## Auto-Cloud instead, the folder to list is %APPDATA%\CampSurvivorDefense, pattern *.cfg, recursive (STEAM.md).
## "Delete my data" (Settings) calls wipe_all(): every file under user:// and the Steam Cloud copies.
extends Node

const SETTINGS := "user://settings.cfg"
const SLOTS := 3
var slot := 1
var META := "user://save/slot1/meta.cfg"
var RUN := "user://save/slot1/run.cfg"
## --slot=<name> (tests: several windows on one PC each keep their own hero) → user://mp_char_<name>.cfg
var MP_CHAR := "user://mp_char.cfg"
var FILES: Array[String] = []

var wiped := 0                 # files removed by the last wipe_all (tests)


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slot="):
			MP_CHAR = "user://mp_char_%s.cfg" % a.trim_prefix("--slot=").validate_filename()
	var sc := ConfigFile.new()
	if sc.load(SETTINGS) == OK:
		slot = clampi(int(sc.get_value("ui", "slot", 1)), 1, SLOTS)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save-slot="):
			slot = clampi(int(a.trim_prefix("--save-slot=")), 1, SLOTS)
	FILES = [SETTINGS, MP_CHAR]
	for n in range(1, SLOTS + 1):
		FILES.append(slot_path(n, "meta.cfg"))
		FILES.append(slot_path(n, "run.cfg"))
	_migrate()
	_set_paths()
	# a fresh device (or a new PC) gets the Steam Cloud copies back before anything reads them
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		for f in FILES:
			if not FileAccess.file_exists(f):
				var b: PackedByteArray = st.cloud_read(cloud_name(f))
				if b.size() == 0 and f.begins_with(slot_dir(1)):
					b = st.cloud_read(f.get_file())     # the older cloud copy from before the slots
				DirAccess.make_dir_recursive_absolute(f.get_base_dir())
				if b.size() > 0:
					var fa := FileAccess.open(f, FileAccess.WRITE)
					if fa:
						fa.store_buffer(b)
						fa.close()
						print("[store] restored %s from Steam Cloud" % cloud_name(f))


static func slot_dir(n: int) -> String:
	return "user://save/slot%d" % n


static func slot_path(n: int, file: String) -> String:
	return slot_dir(n).path_join(file)


## The Steam Cloud file name of a save file: its path under user:// with "/" → "_".
static func cloud_name(path: String) -> String:
	return path.trim_prefix("user://").replace("/", "_")


func _set_paths() -> void:
	META = slot_path(slot, "meta.cfg")
	RUN = slot_path(slot, "run.cfg")
	DirAccess.make_dir_recursive_absolute(slot_dir(slot))


## Before the slots, meta.cfg and run.cfg sat in user:// itself: they move into slot 1 (with their .bak copies).
func _migrate() -> void:
	DirAccess.make_dir_recursive_absolute(slot_dir(1))
	for f in ["meta.cfg", "run.cfg"]:
		var old: String = "user://" + f
		if FileAccess.file_exists(old) and not FileAccess.file_exists(slot_path(1, f)):
			for ext in ["", ".bak"]:
				if FileAccess.file_exists(old + ext):
					DirAccess.rename_absolute(old + ext, slot_path(1, f) + ext)
			print("[store] moved %s into save slot 1" % f)


## Switch to another save slot (title screen). The caller reloads Meta and the title.
func use_slot(n: int) -> void:
	slot = clampi(n, 1, SLOTS)
	_set_paths()


## A slot at a glance without switching: {em, best, day (the run to continue, 0 for none), used}.
func slot_info(n: int) -> Dictionary:
	var out := {"em": 0, "best": 0, "day": 0, "used": false}
	var m := load_cfg(slot_path(n, "meta.cfg"))
	if m:
		out["em"] = int(m.get_value("meta", "em", 0))
		out["best"] = int(m.get_value("meta", "best", 0))
		out["used"] = true
	var r := load_cfg(slot_path(n, "run.cfg"))
	if r:
		out["day"] = int(r.get_value("run", "day", 0))
		out["used"] = true
	return out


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
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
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
		st.cloud_write(cloud_name(path), FileAccess.get_file_as_bytes(path))


func has(path: String) -> bool:
	return FileAccess.file_exists(path)


## One file gone (here and in Steam Cloud): the run save when a run ends.
func remove(path: String) -> void:
	for f in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		st.cloud_delete(cloud_name(path))


## Deletes everything this game wrote on the device (all of user://, folders included) and the Steam Cloud copies.
## Returns how many files went.
func wipe_all() -> int:
	wiped = _wipe_dir("user://")
	var st := get_node_or_null("/root/SteamLink")
	if st and st.on:
		for f in FILES:
			st.cloud_delete(cloud_name(f))
			st.cloud_delete(f.get_file())
	_set_paths()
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
