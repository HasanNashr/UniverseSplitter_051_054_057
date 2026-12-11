class_name Vol2IconMap
extends RefCounted
## Registry for the Vol.2 Batch D UI icon candidates.
##
## Maps actual game ids to icon names, instead of blind filename replacement.
## Only defensible mappings are listed: an unmapped id returns "" and the
## caller keeps its text-only presentation.
##
## Input prompts were checked against the real InputMap in project.godot:
##   interact = E, Space, Enter      menu = Escape, M
## There are no gamepad or mouse-button actions in the InputMap, so the
## A/B and mouse glyphs from the batch are intentionally NOT mapped. The
## localized action text stays authoritative; glyphs are decoration only.

const ICON_DIR := "res://assets/ui/icons/vol2/"
const PROMPT_DIR := "res://assets/ui/prompts/vol2/"

## Items (stable ids from resources/legacy/items_skills.tres).
const ITEMS := {
	"item:tonik": "ui_icon_potion_red",
}

## Skills: matched by name meaning. Provisional until a designer approves;
## the batch does not carry per-skill metadata.
const SKILLS := {
	"skill:tebas": "ui_icon_sword_silver",
	"skill:hantam": "ui_icon_axe",
	"skill:hantam-besi": "ui_icon_axe",
	"skill:pukul": "ui_icon_sword_bronze",
	"skill:tangkis": "ui_icon_armor",
	"skill:tameng": "ui_icon_armor",
	"skill:benteng-baja": "ui_icon_helmet",
	"skill:hantaman-perisai": "ui_icon_target",
	"skill:tumbukan-normal": "ui_icon_target",
	"skill:pulih": "ui_icon_potion_green",
	"skill:pulih-harmonik": "ui_icon_potion_green",
	"skill:sembuh": "ui_icon_potion_green",
	"skill:angin-sembuh": "ui_icon_potion_green",
	"skill:embun-pagi": "ui_icon_potion_blue",
	"skill:api": "ui_icon_crystal_red",
	"skill:nyala-membara": "ui_icon_crystal_red",
	"skill:angin": "ui_icon_feather",
	"skill:putaran-vektor": "ui_icon_vortex",
	"skill:sayatan-resultan": "ui_icon_vector_strike",
	"skill:ledakan-resonansi": "ui_icon_star",
	"skill:kabut-racun": "ui_icon_vial",
	"skill:bisa": "ui_icon_vial",
}

## Verified InputMap actions -> prompt glyph.
const INPUT_PROMPTS := {
	"interact": "ui_prompt_space",
	"menu": "ui_prompt_menu",
}


static func icon_for_item(stable_id: String) -> String:
	return str(ITEMS.get(stable_id, ""))


static func icon_for_skill(stable_id: String) -> String:
	return str(SKILLS.get(stable_id, ""))


static func prompt_for_action(action: String) -> String:
	return str(INPUT_PROMPTS.get(action, ""))


static func icon_texture(name: String) -> Texture2D:
	if name == "":
		return null
	var path := ICON_DIR + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func prompt_texture(name: String) -> Texture2D:
	if name == "":
		return null
	var path := PROMPT_DIR + name + ".png"
	return load(path) as Texture2D if ResourceLoader.exists(path) else null
