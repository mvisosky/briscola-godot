class_name Locales
extends RefCounted
## Registry of all 36 supported languages, OS locale resolution, RTL/gloss rules,
## and pure TranslationServer wrappers usable from headless src/core/ code.

const DEFAULT_LOCALE := "en"

## Ordered list of supported locales: English and Italian first, then alphabetical by English name.
const ALL: Array[Dictionary] = [
	{ "code": "en",    "bcp47": "en",    "native": "English",           "english": "English",              "rtl": false },
	{ "code": "it",    "bcp47": "it",    "native": "Italiano",          "english": "Italian",              "rtl": false },
	{ "code": "ar",    "bcp47": "ar",    "native": "العربية",            "english": "Arabic",               "rtl": true  },
	{ "code": "bg",    "bcp47": "bg",    "native": "Български",         "english": "Bulgarian",            "rtl": false },
	{ "code": "ca",    "bcp47": "ca",    "native": "Català",            "english": "Catalan",              "rtl": false },
	{ "code": "zh_CN", "bcp47": "zh-CN", "native": "简体中文",           "english": "Chinese (Simplified)", "rtl": false },
	{ "code": "hr",    "bcp47": "hr",    "native": "Hrvatski",          "english": "Croatian",             "rtl": false },
	{ "code": "cs",    "bcp47": "cs",    "native": "Čeština",           "english": "Czech",                "rtl": false },
	{ "code": "da",    "bcp47": "da",    "native": "Dansk",             "english": "Danish",               "rtl": false },
	{ "code": "nl",    "bcp47": "nl",    "native": "Nederlands",        "english": "Dutch",                "rtl": false },
	{ "code": "et",    "bcp47": "et",    "native": "Eesti",             "english": "Estonian",             "rtl": false },
	{ "code": "fi",    "bcp47": "fi",    "native": "Suomi",             "english": "Finnish",              "rtl": false },
	{ "code": "fr",    "bcp47": "fr",    "native": "Français",          "english": "French",               "rtl": false },
	{ "code": "de",    "bcp47": "de",    "native": "Deutsch",           "english": "German",               "rtl": false },
	{ "code": "el",    "bcp47": "el",    "native": "Ελληνικά",          "english": "Greek",                "rtl": false },
	{ "code": "he",    "bcp47": "he",    "native": "עברית",             "english": "Hebrew",               "rtl": true  },
	{ "code": "hi",    "bcp47": "hi",    "native": "हिन्दी",             "english": "Hindi",                "rtl": false },
	{ "code": "hu",    "bcp47": "hu",    "native": "Magyar",            "english": "Hungarian",            "rtl": false },
	{ "code": "is",    "bcp47": "is",    "native": "Íslenska",          "english": "Icelandic",            "rtl": false },
	{ "code": "ja",    "bcp47": "ja",    "native": "日本語",             "english": "Japanese",             "rtl": false },
	{ "code": "ko",    "bcp47": "ko",    "native": "한국어",             "english": "Korean",               "rtl": false },
	{ "code": "lv",    "bcp47": "lv",    "native": "Latviešu",          "english": "Latvian",              "rtl": false },
	{ "code": "lt",    "bcp47": "lt",    "native": "Lietuvių",          "english": "Lithuanian",           "rtl": false },
	{ "code": "nb",    "bcp47": "nb",    "native": "Norsk",             "english": "Norwegian",            "rtl": false },
	{ "code": "pl",    "bcp47": "pl",    "native": "Polski",            "english": "Polish",               "rtl": false },
	{ "code": "pt",    "bcp47": "pt",    "native": "Português",         "english": "Portuguese",           "rtl": false },
	{ "code": "ro",    "bcp47": "ro",    "native": "Română",            "english": "Romanian",             "rtl": false },
	{ "code": "ru",    "bcp47": "ru",    "native": "Русский",           "english": "Russian",              "rtl": false },
	{ "code": "sk",    "bcp47": "sk",    "native": "Slovenčina",        "english": "Slovak",               "rtl": false },
	{ "code": "sl",    "bcp47": "sl",    "native": "Slovenščina",       "english": "Slovenian",            "rtl": false },
	{ "code": "es",    "bcp47": "es",    "native": "Español",           "english": "Spanish",              "rtl": false },
	{ "code": "sv",    "bcp47": "sv",    "native": "Svenska",           "english": "Swedish",              "rtl": false },
	{ "code": "tr",    "bcp47": "tr",    "native": "Türkçe",            "english": "Turkish",              "rtl": false },
	{ "code": "uk",    "bcp47": "uk",    "native": "Українська",        "english": "Ukrainian",            "rtl": false },
	{ "code": "vi",    "bcp47": "vi",    "native": "Tiếng Việt",        "english": "Vietnamese",           "rtl": false },
	{ "code": "zu",    "bcp47": "zu",    "native": "isiZulu",           "english": "Zulu",                 "rtl": false },
]


static func codes() -> Array[String]:
	var out: Array[String] = []
	for entry in ALL:
		out.append(String(entry["code"]))
	return out


static func is_supported(code: String) -> bool:
	for entry in ALL:
		if String(entry["code"]) == code:
			return true
	return false


static func get_info(code: String) -> Dictionary:
	for entry in ALL:
		if String(entry["code"]) == code:
			return entry
	return ALL[0]


static func index_of(code: String) -> int:
	for i in range(ALL.size()):
		if String(ALL[i]["code"]) == code:
			return i
	return 0


static func native_name(code: String) -> String:
	return String(get_info(code)["native"])


static func english_name(code: String) -> String:
	return String(get_info(code)["english"])


## Maps an OS locale string (e.g. "zh_Hans_CN", "pt-BR", "nb_NO", "iw_IL", "jp")
## to one of the 36 supported locale codes, falling back to "en".
static func resolve_os_locale(raw_locale: String) -> String:
	var norm: String = raw_locale.strip_edges().replace("-", "_")
	if norm.is_empty():
		return DEFAULT_LOCALE
	if is_supported(norm):
		return norm

	var lower: String = norm.to_lower()
	# Explicit regional / legacy / alias mappings
	if lower == "zh" or lower.begins_with("zh_cn") or lower.begins_with("zh_sg") or lower.begins_with("zh_hans"):
		return "zh_CN"
	if lower == "zh_tw" or lower == "zh_hk" or lower == "zh_mo" or lower.begins_with("zh_hant"):
		# Closest supported Chinese variant when only Simplified Chinese is bundled.
		return "zh_CN"
	if lower == "jp" or lower.begins_with("jp_") or lower == "ja" or lower.begins_with("ja_"):
		return "ja"
	if lower == "iw" or lower.begins_with("iw_") or lower == "he" or lower.begins_with("he_"):
		return "he"
	if lower == "nb" or lower.begins_with("nb_") or lower == "nn" or lower.begins_with("nn_") or lower == "no" or lower.begins_with("no_"):
		return "nb"

	# Primary language subtag match (e.g. "es_419" -> "es", "pt_BR" -> "pt", "fr_CA" -> "fr")
	var parts: PackedStringArray = lower.split("_", false)
	if not parts.is_empty() and is_supported(parts[0]):
		return parts[0]

	return DEFAULT_LOCALE


## Returns the currently active supported locale code from TranslationServer.
static func current() -> String:
	return resolve_os_locale(TranslationServer.get_locale())


## True when the given (or active) locale is written right-to-left (Arabic, Hebrew).
static func is_rtl(code: String = "") -> bool:
	var c: String = current() if code.is_empty() else resolve_os_locale(code)
	return bool(get_info(c)["rtl"])


## Authentic deck suit/rank names are already Italian, so hide the secondary gloss in Italian.
static func hide_suit_gloss(code: String = "") -> bool:
	var c: String = current() if code.is_empty() else resolve_os_locale(code)
	return c == "it"


## Translates a message key using Godot's built-in TranslationServer.
static func t(key: String) -> String:
	return TranslationServer.translate(key)


## Translates a pluralized message key using Godot's built-in TranslationServer.
static func tn(singular: String, plural: String, n: int) -> String:
	return TranslationServer.translate_plural(singular, plural, n)
