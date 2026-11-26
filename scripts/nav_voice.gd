class_name NavVoice
extends Node
## Navi-Sprachansagen mit der Stimme des Systems (macOS: Anna auf Deutsch, Samantha auf Englisch), passend zur
## eingestellten Sprache: „In 400 Metern links abbiegen“, „Jetzt links abbiegen“, „Ziel erreicht“. Gesprochen wird
## zur selben Zeit wie der Signalton (SoundMix, 400 m und 80 m vor der Abbiegung).
## Abschaltbar: Einstellungen > Audio > Navi-Sprachansagen. In Testläufen still (außer mit --tts).
## Die Systemstimme läuft nicht über die Audio-Busse des Spiels: Lautstärke folgt dem Regler „Gesamt“.

@export var navigation: Navigation
@export var settings: GameSettings
@export var debug_tools: DebugTools
## Ansagen bei diesen Entfernungen vor der Abbiegung (Meter, wie der Signalton)
@export var distances := Vector2(400.0, 80.0)

## Bevorzugte Stimmen je Sprache (die erste, die es gibt; sonst irgendeine, aber keine Spaß-Stimmen)
const VOICES := {"de": ["Anna", "Helena", "Markus", "Petra", "Yannick"],
	"en": ["Samantha", "Alex", "Daniel", "Karen", "Moira", "Tessa", "Fred"]}
const NOVELTY := ["Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos", "Good News", "Jester", "Organ",
	"Superstar", "Trinoids", "Whisper", "Wobble", "Zarvox", "Albert"]

var _timer: float = 0.0
var _last_distance: float = INF
var _voice_cache: Dictionary = {}


func _ready() -> void:
	if navigation:
		navigation.arrived.connect(func() -> void: say("Ziel erreicht"))
		navigation.tour_message.connect(say)


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or navigation == null:
		return
	_timer = 0.25
	if not navigation.has_target:
		_last_distance = INF
		return
	var turn := navigation.next_turn()
	var distance: float = turn.get("distance", INF)
	if not turn.is_empty():
		for threshold in [distances.x, distances.y]:
			if distance < threshold and _last_distance >= threshold:
				var action: String = turn["text"] if turn["text"] != "" else NavBanner.action_text(turn["direction"])
				if threshold == distances.y:
					say(Lang.t("Jetzt %s") % Lang.t(action))
				else:
					say(Lang.t("In %d Metern %s") % [roundi(threshold), Lang.t(action)])
				break
	_last_distance = distance


## Text sprechen (schon übersetzt oder ein deutscher Schlüssel)
func say(text: String) -> void:
	if not _enabled():
		return
	var voice := _voice()
	if voice == "":
		return
	var volume: float = settings.get_value("audio", "gesamt") if settings else 1.0
	DisplayServer.tts_stop()
	DisplayServer.tts_speak(Lang.t(text), voice, clampi(roundi(volume * 90.0), 0, 100))


func _enabled() -> bool:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH):
		return false
	if debug_tools and debug_tools.is_active() and not OS.get_cmdline_user_args().has("--tts"):
		return false
	return settings == null or bool(settings.get_value("audio", "navi_stimme"))


## Stimme für die aktuelle Sprache
func _voice() -> String:
	var language := Lang.current()
	if _voice_cache.has(language):
		return _voice_cache[language]
	var found := ""
	var fallback := ""
	for voice: Dictionary in DisplayServer.tts_get_voices():
		var voice_language: String = voice.get("language", "")
		if not voice_language.begins_with(language):
			continue
		var voice_name: String = voice.get("name", "")
		if VOICES[language].has(voice_name) and (found == "" or VOICES[language].find(voice_name) < VOICES[language].find(
				_name_of(found))):
			found = voice["id"]
		elif fallback == "" and not NOVELTY.has(voice_name):
			fallback = voice["id"]
	_voice_cache[language] = found if found != "" else fallback
	return _voice_cache[language]


func _name_of(voice_id: String) -> String:
	for voice: Dictionary in DisplayServer.tts_get_voices():
		if voice["id"] == voice_id:
			return voice["name"]
	return ""
