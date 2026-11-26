class_name SaveFiles
extends RefCounted
## Alle Speicherdateien an einer Stelle: Pfade, Versionsnummern, Umwandeln alter Dateien, kaputte Dateien sichern.
##
## Dateien (im Spieldaten-Ordner user://, siehe docs/mac-app.md):
##   einstellungen.cfg   Einstellungen, Tasten, Garage (Auto, Lack, HUD-Farbe), Kennzeichen, Prüfstand-Läufe,
##                       Rennen, Wetter/Jahreszeit/Mondalter, „Was ist neu“
##   orte.cfg            Orte-Sammlung        aussichtspunkte.cfg  entdeckte Aussichtspunkte
##   spielstand.cfg      wo es weitergeht (Position, Auto, Uhrzeit, Wetter …)
##   karte/              Entdecker-Karte (Bilder)   fotos/  Fotos aus dem Fotomodus
## Jede .cfg bekommt [datei] version, die Ordner eine version.cfg. Dateien aus Version 1.0 haben keine Nummer
## (= Version 1): Sie werden beim ersten Lesen umgewandelt, vorher kommt eine Kopie nach sicherung-v1/.
## Lässt sich eine Datei nicht lesen, wird sie als „….kaputt-DATUM“ beiseitegelegt und neu angefangen
## (Meldung über problems, game.gd zeigt sie als Toast). Geschrieben wird erst in eine Zwischendatei, die dann
## die alte ersetzt: Ein Absturz mitten im Schreiben zerstört nichts.
## Testläufe (Argumente) lesen und schreiben die echten Dateien nicht; mit --savedir=ORDNER nehmen sie einen
## eigenen Ordner, dort wird ganz normal gelesen und geschrieben (zum Prüfen von Spielstand und Umwandlung).

## Welten (Pausemenü > Neue Welt): Die Standard-Welt 1337 nutzt die Dateien wie bisher; jede andere Welt hat ihren
## eigenen Fortschritt in welten/SEED/ (Spielstand, Entdecker-Karte, Orte, Aussichtspunkte). Einstellungen, Fotos,
## Kennzeichen, Prüfstand und Rennen gelten für alle Welten.
const STANDARD_SEED: int = 1337
const WORLD_FILES: Array[String] = ["spielstand.cfg", "orte.cfg", "aussichtspunkte.cfg", "karte"]
static var world_seed: int = STANDARD_SEED

## Aktuelle Version jeder Datei bzw. jedes Ordners (erhöhen, wenn sich ihr Aufbau ändert, und _migrate ergänzen)
const VERSIONS := {"einstellungen.cfg": 4, "orte.cfg": 2, "aussichtspunkte.cfg": 2, "spielstand.cfg": 1,
	"karte": 2, "fotos": 2}

## Kaputte Dateien, die ersetzt wurden (Dateinamen; game.gd zeigt sie nach dem Laden als Toast)
static var problems: Array[String] = []
static var _base: String = ""
static var _checked: Dictionary = {}


## Ordner für alle Speicherdateien (user:// oder der Ordner aus --savedir)
static func base() -> String:
	if _base == "":
		_base = "user://"
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--savedir="):
				_base = arg.trim_prefix("--savedir=")
				DirAccess.make_dir_recursive_absolute(_base)
	return _base


static func path(file_name: String) -> String:
	_init_world()
	if world_seed != STANDARD_SEED and file_name.get_slice("/", 0) in WORLD_FILES:
		return base().path_join("welten").path_join(str(world_seed)).path_join(file_name)
	return base().path_join(file_name)


static var _world_known: bool = false


## Welt beim ersten Zugriff bestimmen (vor allen Knoten, die Dateien lesen): --seed=N, sonst die zuletzt gespielte
## Welt aus einstellungen.cfg (Testläufe ohne --savedir: Standard-Welt)
static func _init_world() -> void:
	if _world_known:
		return
	_world_known = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			world_seed = clampi(int(arg.trim_prefix("--seed=")), 0, 2147483647)
			return
	if not can_save():
		return
	var config := ConfigFile.new()
	if config.load(base().path_join("einstellungen.cfg")) == OK:
		world_seed = clampi(int(config.get_value("welt", "seed", STANDARD_SEED)), 0, 2147483647)


## Aktuelle Welt (Seed)
static func current_world() -> int:
	_init_world()
	return world_seed


## Welt wechseln: ab jetzt die Dateien dieser Welt (und sie beim nächsten Lesen neu prüfen)
static func set_world(seed_value: int) -> void:
	_world_known = true
	world_seed = seed_value
	for file_name in WORLD_FILES:
		_checked.erase(file_name)


## Eigener Prüf-Ordner (--savedir) statt der echten Spieldaten?
static func is_test_folder() -> bool:
	return base() != "user://"


## Darf gespeichert (und ein Spielstand geladen) werden? Normaler Start ja, Testläufe mit Argumenten nein (außer
## --quitafter, das ist ein normaler Start), mit --savedir ja (eigener Ordner)
static func can_save() -> bool:
	if is_test_folder():
		return true
	for arg in OS.get_cmdline_user_args():
		if not arg.begins_with("--quitafter"):
			return false
	return true


## Datei lesen (umgewandelt auf die aktuelle Version). Fehlt sie, kommt eine leere zurück.
static func load_config(file_name: String) -> ConfigFile:
	var config := ConfigFile.new()
	var file := path(file_name)
	if not FileAccess.file_exists(file):
		return config
	var error := config.load(file)
	if error != OK:
		_set_aside(file_name, error)
		return ConfigFile.new()
	var version: int = config.get_value("datei", "version", 1)
	var wanted: int = VERSIONS.get(file_name, 1)
	if version < wanted:
		_migrate(config, file_name, version)
		if can_save() and not _checked.has(file_name):
			_backup(file_name, version)
			_write(config, file_name)
			print("Speicher: %s von Version %d auf %d umgewandelt" % [file_name, version, wanted])
	_checked[file_name] = true
	return config


## Datei schreiben (mit Versionsnummer, sicher über eine Zwischendatei). In Testläufen nicht.
static func save_config(config: ConfigFile, file_name: String) -> void:
	if can_save():
		_write(config, file_name)


## Ordner (karte, fotos): anlegen, Versionsnummer prüfen, Pfad zurückgeben
static func folder(folder_name: String) -> String:
	var dir := path(folder_name)
	if not can_save():
		return dir
	DirAccess.make_dir_recursive_absolute(dir)
	if not _checked.has(folder_name):
		_checked[folder_name] = true
		var info := ConfigFile.new()
		var info_path := dir.path_join("version.cfg")
		var version := 1
		if info.load(info_path) == OK:
			version = info.get_value("datei", "version", 1)
		var wanted: int = VERSIONS.get(folder_name, 1)
		if version < wanted:
			# Bisher hat sich am Inhalt der Ordner nichts geändert: nur die Nummer eintragen
			info.set_value("datei", "version", wanted)
			info.save(info_path)
	return dir


## Bild aus einem Speicher-Ordner laden; kaputte Bilder werden beiseitegelegt (null zurück)
static func load_image(file: String) -> Image:
	if not FileAccess.file_exists(file):
		return null
	var image := Image.new()
	if image.load(ProjectSettings.globalize_path(file)) == OK:
		return image
	if can_save():
		var broken := file.get_base_dir().path_join("kaputt")
		DirAccess.make_dir_recursive_absolute(broken)
		DirAccess.rename_absolute(file, broken.path_join(file.get_file()))
		problems.append(file.get_file())
	return null


# ---------------------------------------------------------------------------
# Umwandeln, Sichern, Schreiben
# ---------------------------------------------------------------------------

## Alte Dateien auf den neuen Aufbau bringen. from = Version der Datei (1 = aus Spielversion 1.0)
static func _migrate(config: ConfigFile, file_name: String, from: int) -> void:
	if file_name == "einstellungen.cfg" and from < 2:
		# 1.1: Der Chill-Modus heißt jetzt Autopilot
		if config.has_section_key("spiel", "chill_zeit"):
			config.set_value("spiel", "autopilot_zeit", config.get_value("spiel", "chill_zeit"))
			config.erase_section_key("spiel", "chill_zeit")
	if file_name == "einstellungen.cfg" and from < 4:
		# 1.2: Abschnitt [welt] mit dem Seed der zuletzt gespielten Welt (fehlt er, gilt die Standard-Welt)
		if not config.has_section_key("welt", "seed"):
			config.set_value("welt", "seed", STANDARD_SEED)
	if file_name == "einstellungen.cfg" and from < 3:
		# 1.2: Der Schalter „Tacho“ (Stil des Autos / Glas) ist weg, das HUD zeigt immer den Glas-Tacho
		if config.has_section_key("spiel", "tacho_stil"):
			config.erase_section_key("spiel", "tacho_stil")
	# orte.cfg, aussichtspunkte.cfg 1 → 2: Aufbau gleich, nur die Versionsnummer kommt dazu


## Vor dem ersten Umwandeln: Kopie der alten Datei nach sicherung-vN/ (nur einmal)
static func _backup(file_name: String, version: int) -> void:
	var folder_path := path("sicherung-v%d" % version)
	DirAccess.make_dir_recursive_absolute(folder_path)
	var target := folder_path.path_join(file_name)
	if not FileAccess.file_exists(target):
		DirAccess.copy_absolute(path(file_name), target)


## Kaputte Datei beiseitelegen (in Testläufen nur melden) und eine Meldung merken
static func _set_aside(file_name: String, error: Error) -> void:
	var t := Time.get_datetime_dict_from_system()
	var stamp := "%04d%02d%02d-%02d%02d%02d" % [t.year, t.month, t.day, t.hour, t.minute, t.second]
	var broken := "%s.kaputt-%s" % [file_name, stamp]
	push_warning("Speicher: %s ließ sich nicht lesen (%s)" % [file_name, error_string(error)])
	if can_save():
		DirAccess.rename_absolute(path(file_name), path(broken))
		problems.append(file_name)
		print("Speicher: %s war beschädigt, gesichert als %s, es geht mit einer neuen Datei weiter" % [file_name, broken])


static func _write(config: ConfigFile, file_name: String) -> void:
	config.set_value("datei", "version", VERSIONS.get(file_name, 1))
	var file := path(file_name)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var temp := file + ".neu"
	if config.save(temp) != OK:
		push_warning("Speicher: %s ließ sich nicht schreiben" % file_name)
		return
	DirAccess.rename_absolute(temp, file)
