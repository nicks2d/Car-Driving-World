class_name Lang
extends RefCounted
## Sprache des Spiels: Deutsch oder Englisch (Einstellungen > Anzeige > Sprache; beim ersten Start nach der
## Systemsprache). Alle Bedienungstexte laufen über Godots Übersetzung: translations/texte.csv mit dem deutschen
## Text als Schlüssel und der Spalte „en“. Beschriftungen und Knöpfe übersetzt Godot von selbst, selbst gezeichnete
## Texte übersetzt UiStyle.draw_text, Texte mit Zahlen über Lang.t("… %d …") % wert (erst die Vorlage übersetzen,
## dann einsetzen). Die Welt bleibt deutsch (Ortsnamen, Schilder): Ihre Knoten übersetzen nicht (game.gd).

const LANGUAGES: Array[String] = ["de", "en"]


## Sprache des Systems (de oder en; alles andere wird Englisch)
static func system_language() -> String:
	return "de" if OS.get_locale_language() == "de" else "en"


static func set_language(code: String) -> void:
	TranslationServer.set_locale(code if code in LANGUAGES else "de")


## Aktuelle Sprache: "de" oder "en"
static func current() -> String:
	return "en" if TranslationServer.get_locale().begins_with("en") else "de"


static func is_english() -> bool:
	return current() == "en"


## Text übersetzen (deutscher Text als Schlüssel; ohne Eintrag bleibt er, wie er ist)
static func t(text: String) -> String:
	if text == "" or not is_english():
		return text
	return str(TranslationServer.translate(text))


## Zahl mit Tausendertrennung: 1.530 (Deutsch) bzw. 1,530 (Englisch), Nachkommastellen mit Komma bzw. Punkt
static func number(value: float, decimals: int = 0) -> String:
	var english := is_english()
	var text := ("%." + str(decimals) + "f") % absf(value)
	var whole := text.get_slice(".", 0)
	var fraction := text.get_slice(".", 1) if decimals > 0 else ""
	var grouped := ""
	for i in whole.length():
		if i > 0 and (whole.length() - i) % 3 == 0:
			grouped += "," if english else "."
		grouped += whole[i]
	if fraction != "":
		grouped += ("." if english else ",") + fraction
	return ("-" if value < 0.0 else "") + grouped
