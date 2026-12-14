extends RefCounted
## Pure Phase 9 story logic for all eight Vector Valley regions.
##
## Data-driven from the frozen legacy contract (WorldDefs -> data/legacy/v1)
## and integrated with the existing cores through their public APIs:
##   * core/rpg   RpgCatalog, RpgStageState (flags, e/t bits, crate, sq/vg/fc)
##   * core/math  VectorGate, ForestCurrent, HarborChart
##
## Every interaction returns an Array of event dictionaries; the controller
## applies them (open dialogue, set a flag, start a battle, reward coins...).
## Nothing here touches the scene tree, so the rules are unit-testable headless
## and never drift between a live visit and a reload.
##
## Port ke Rust (gdext): instance ini memegang VvStoryDirector bila ekstensi
## dimuat; objek dunia (WorldDefs/WorldState) dan model puzzle tetap dipakai
## lewat API publiknya. Bila ekstensi tidak dimuat, metode jatuh ke
## implementasi GDScript asli (akhiran _gd).

const VectorGate = preload("res://core/math_model/vector_gate.gd")
const ForestCurrent = preload("res://core/math_model/forest_current.gd")
const HarborChart = preload("res://core/math_model/harbor_chart.gd")
const BasisBridge = preload("res://core/math_model/basis_bridge.gd")
const BasisBridgeData = preload("res://core/math_model/basis_bridge_data.gd")
const WeatherChain = preload("res://core/math_model/weather_chain.gd")
const BASIS_DATA_PATH := "res://resources/math/basis_bridge.tres"

const FOUR_EVIDENCE := ["FLAG_QUEST", "FLAG_KEY", "FLAG_RELIC", "FLAG_TOKEN"]
const SIDE_QUEST_TITLE := "Gema yang Hilang"

var defs: RefCounted
var state: RefCounted

var vector_gate: VectorGate
var forest_current: ForestCurrent
var harbor_chart: HarborChart
var basis_bridge: BasisBridge
## The authored Bab 4 board resource (resources/math/basis_bridge.tres), loaded
## once so tools/tests can still run when the file is not imported yet.
var basis_data: BasisBridgeData

var last_events: Array = []

var _rust: Object = null


func _init(p_defs: RefCounted, p_state: RefCounted) -> void:
	defs = p_defs
	state = p_state
	basis_data = load(BASIS_DATA_PATH) if ResourceLoader.exists(BASIS_DATA_PATH) else BasisBridgeData.new()
	var vg_def: Dictionary = defs.vector_gate_def()
	vector_gate = VectorGate.new(vg_def.get("terms", VectorGate.LEGACY_TERMS))
	var fc_def: Dictionary = defs.forest_current_def()
	forest_current = ForestCurrent.new(fc_def.get("currents", ForestCurrent.LEGACY_CURRENTS))
	var target: Array = fc_def.get("target", [2, 1])
	forest_current.setup(fc_def.get("currents", ForestCurrent.LEGACY_CURRENTS), Vector2i(int(target[0]), int(target[1])))
	var hc_def: Dictionary = defs.harbor_chart_def()
	harbor_chart = HarborChart.new(hc_def.get("terms", HarborChart.LEGACY_TERMS))
	basis_bridge = BasisBridge.new(basis_data)
	if ClassDB.class_exists("VvStoryDirector"):
		_rust = ClassDB.class_call_static(
			"VvStoryDirector",
			"create",
			defs,
			state,
			vector_gate,
			forest_current,
			harbor_chart,
			basis_bridge,
			basis_data
		)
	sync_from_stage()


## Objek terakhir yang sudah didorong ke mirror Rust (hindari set_objects saat
## re-entrant: Rust -> GDScript -> shim akan gagal bind_mut).
var _synced_objects: Array = []


## Dorong objek bersama ke mirror Rust sebelum setiap panggilan.
func _sync() -> void:
	if _rust == null:
		return
	var current: Array = [defs, state, vector_gate, forest_current, harbor_chart, basis_bridge, basis_data]
	if current == _synced_objects:
		return
	_synced_objects = current
	_rust.call(
		"set_objects", defs, state, vector_gate, forest_current, harbor_chart, basis_bridge, basis_data
	)


## Tarik `last_events` dari mirror Rust setelah panggilan yang mengubahnya.
func _pull() -> void:
	if _rust == null:
		return
	last_events = _rust.call("last_events")


## Rebuild every puzzle model from the authoritative stage payload so a loaded
## save behaves exactly like the live session (no drift after reload).
func sync_from_stage() -> void:
	if _rust != null:
		_sync()
		_rust.call("sync_from_stage")
		return
	_gd_sync_from_stage()


func _gd_sync_from_stage() -> void:
	vector_gate.from_dict({"vg": 1 if state.stage.vg else 0})
	forest_current.from_dict({"fc": state.stage.fc})
	harbor_chart.from_dict({
		"chart": 1 if state.stage.chart else 0,
		"report": 1 if state.stage.report else 0,
	})
	if state.stage.is_enemy_cleared("enemy:07-pelabuhan-titik:00"):
		harbor_chart.mark_enemy_cleared()
	basis_bridge.from_dict({
		"basis_open": 1 if state.basis_open else 0,
		"basis_pair": state.basis_pair,
	})


# --- Gates ---------------------------------------------------------------

## Interaction radius from formulas.json (interaction.radius).
const NEAR_RADIUS := 24.0


func near_tile(tile: Vector2i, radius := NEAR_RADIUS) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("near_tile", tile, radius)
		return result
	return _gd_near_tile(tile, radius)


func _gd_near_tile(tile: Vector2i, radius := NEAR_RADIUS) -> bool:
	var c: Vector2 = state.player_pos + Vector2(8, 8)
	var t := Vector2(float(tile.x) * 16.0 + 8.0, float(tile.y) * 16.0 + 8.0)
	return c.distance_to(t) < radius


func captain_tile() -> Vector2i:
	if _rust != null:
		_sync()
		var result: Vector2i = _rust.call("captain_tile")
		return result
	return _gd_captain_tile()


func _gd_captain_tile() -> Vector2i:
	for npc in defs.npcs_on(HarborChart.MAP_INDEX):
		if str(npc.get("name", "")) == "Kapten Perahu":
			var t: Array = npc["tile"]
			return Vector2i(int(t[0]), int(t[1]))
	return Vector2i(-1, -1)


func near_vector_sign() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("near_vector_sign")
		return result
	return _gd_near_vector_sign()


func _gd_near_vector_sign() -> bool:
	return state.map_index == VectorGate.MAP_INDEX and near_tile(VectorGate.SIGN_TILE)


func near_captain() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("near_captain")
		return result
	return _gd_near_captain()


func _gd_near_captain() -> bool:
	return state.map_index == HarborChart.MAP_INDEX and near_tile(captain_tile())


## Legacy gate parity: a flag gate uses its requires_flag; the Danau gate is
## opened by the crate on the plate; the Menara gate by the vector puzzle.
func gate_open(gate: Dictionary) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("gate_open", gate)
		return result
	return _gd_gate_open(gate)


func _gd_gate_open(gate: Dictionary) -> bool:
	if gate.is_empty():
		return false
	var req: Variant = gate.get("requires_flag")
	if req is Dictionary:
		var raw_name: Variant = (req as Dictionary).get("name")
		if raw_name != null and str(raw_name) != "":
			return state.has_flag_name(str(raw_name))
	match int(gate.get("map", -1)):
		2:
			return state.plate_gate_open()
		5:
			return state.stage.vg
	return true


func gate_open_by_id(map_index: int, gate_id: int) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("gate_open_by_id", map_index, gate_id)
		return result
	return _gd_gate_open_by_id(map_index, gate_id)


func _gd_gate_open_by_id(map_index: int, gate_id: int) -> bool:
	return gate_open(defs.gate_by_id(map_index, gate_id))


# --- NPC dialogue --------------------------------------------------------

func dialogue_pages_for(id: String, source_id: String) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("dialogue_pages_for", id, source_id)
		return result
	return _gd_dialogue_pages_for(id, source_id)


func _gd_dialogue_pages_for(id: String, source_id: String) -> Array:
	if state.was_talked(source_id):
		var repeat: Array = defs.dialogue_repeat_pages(id)
		if not repeat.is_empty():
			return repeat
	return defs.dialogue_pages(id)


func talk(npc: Dictionary) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("talk", npc)
		_pull()
		return result
	return _gd_talk(npc)


func _gd_talk(npc: Dictionary) -> Array:
	last_events = []
	var id := str(npc.get("dialogue_id", ""))
	var source := str(npc.get("stable_id", ""))
	if id == "":
		return last_events
	var pages: Array = dialogue_pages_for(id, source)
	var set_flag := ""
	if not state.was_talked(source):
		var doc: Dictionary = defs.dialogue_doc(id)
		var flag_name: Variant = doc.get("set_flag_name")
		if flag_name == null:
			var sf: Dictionary = npc.get("set_flag", {})
			flag_name = sf.get("name")
		if flag_name != null and str(flag_name) != "":
			set_flag = str(flag_name)
	last_events.append({
		"type": "dialogue", "id": id, "speaker": defs.dialogue_speaker(id),
		"pages": pages, "source": source, "set_flag": set_flag,
	})
	state.mark_talked(source)
	return last_events


# --- Signs ---------------------------------------------------------------

func read_sign(sign: Dictionary) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("read_sign", sign)
		_pull()
		return result
	return _gd_read_sign(sign)


func _gd_read_sign(sign: Dictionary) -> Array:
	last_events = []
	var id := str(sign.get("text_id", ""))
	if id == "":
		return last_events
	var pages: Array = defs.dialogue_pages(id)
	if pages.is_empty():
		return last_events
	var clue_text := str(pages[0])
	if state.add_clue(id, clue_text):
		last_events.append({"type": "clue", "id": id, "text": clue_text})
	if id == str(defs.forest_current_def().get("sign_dialogue_id", "")):
		state.stage.fc = maxi(state.stage.fc, ForestCurrent.STAGE_ACTIVE)
		forest_current.from_dict({"fc": state.stage.fc})
		last_events.append({"type": "toast", "text": "Patok arus: dua arus di tepi kolam menunggu dijumlahkan."})
	last_events.append({
		"type": "dialogue", "id": id, "speaker": defs.dialogue_speaker(id),
		"pages": pages, "source": str(sign.get("stable_id", "")), "set_flag": "",
	})
	return last_events


# --- Chests --------------------------------------------------------------

func open_chest(chest: Dictionary) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("open_chest", chest)
		_pull()
		return result
	return _gd_open_chest(chest)


func _gd_open_chest(chest: Dictionary) -> Array:
	last_events = []
	var id := str(chest.get("text_id", ""))
	var doc: Dictionary = defs.dialogue_doc(id)
	var grant: Dictionary = chest.get("grant_flag", {})
	var flag_name := str(grant.get("name", ""))
	if state.chest_taken.has(str(chest.get("stable_id", ""))) or (flag_name != "" and state.has_flag_name(flag_name)):
		last_events.append({
			"type": "dialogue", "id": id, "speaker": defs.dialogue_speaker(id),
			"pages": [str(doc.get("empty_text", "Peti tua itu sudah kosong."))],
			"source": str(chest.get("stable_id", "")), "set_flag": "",
		})
		return last_events
	state.chest_taken[str(chest.get("stable_id", ""))] = true
	if flag_name != "" and state.set_flag_name(flag_name):
		last_events.append({"type": "flag", "name": flag_name, "bit": state.flag_bit(flag_name)})
		var item_text := item_text_for_flag(flag_name)
		if item_text != "":
			last_events.append({"type": "toast", "text": "Barang: " + item_text})
	var pages: Array = defs.dialogue_pages(id)
	last_events.append({
		"type": "dialogue", "id": id, "speaker": defs.dialogue_speaker(id),
		"pages": pages, "source": str(chest.get("stable_id", "")), "set_flag": "",
	})
	return last_events


func item_text_for_flag(flag_name: String) -> String:
	if _rust != null:
		_sync()
		var result: String = _rust.call("item_text_for_flag", flag_name)
		return result
	return _gd_item_text_for_flag(flag_name)


func _gd_item_text_for_flag(flag_name: String) -> String:
	var table: Dictionary = defs.flags_doc().get("item_text_by_flag", {})
	if table.has(flag_name):
		return str(table[flag_name])
	return ""


# --- NPC path actions (P) -------------------------------------------------

func path_action(npc: Dictionary) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("path_action", npc)
		_pull()
		return result
	return _gd_path_action(npc)


func _gd_path_action(npc: Dictionary) -> Array:
	last_events = []
	var pa: Dictionary = npc.get("path_action", {})
	if pa.is_empty():
		return last_events
	var action := str(pa.get("name", ""))
	var text_id := str(pa.get("text_id", ""))
	var pages: Array = defs.dialogue_pages(text_id)
	match action:
		"Selidik":
			_finish_path(npc, pages)
			var clue := str(pages[0]) if not pages.is_empty() else ""
			if state.add_clue(text_id, clue):
				last_events.append({"type": "clue", "id": text_id, "text": clue})
		"Kutil":
			_finish_path(npc, pages)
			if state.set_flag_name("FLAG_KEY"):
				last_events.append({"type": "flag", "name": "FLAG_KEY", "bit": state.flag_bit("FLAG_KEY")})
				last_events.append({"type": "toast", "text": "Barang: Kunci Danau"})
		"Pulihkan", "Istirahat":
			var healed := _heal_party()
			_finish_path(npc, pages)
			last_events.append({"type": "heal", "amount": healed})
		"Coba arus":
			_finish_path(npc, pages)
			if state.stage.fc == ForestCurrent.STAGE_LOCKED:
				last_events.append({"type": "toast", "text": str(defs.forest_current_def().get("action_texts", {}).get("before_reading", "Baca dulu patok arus."))})
			else:
				last_events.append({"type": "toast", "text": "P: pilih arus · P lagi: coba jumlah · maks 2 arus"})
		"Lapor":
			_finish_path(npc, pages)
			if state.all_flags(FOUR_EVIDENCE):
				if state.set_flag_name("FLAG_BLESSING"):
					last_events.append({"type": "flag", "name": "FLAG_BLESSING", "bit": state.flag_bit("FLAG_BLESSING")})
					last_events.append({"type": "toast", "text": "Juru Catat membuka gerbang teluk tersegel."})
			else:
				last_events.append({"type": "toast", "text": "Catatan belum lengkap: butuh cerita kampung, kunci danau, relik reruntuhan, kenang-kenangan pasar."})
		"Bantu":
			_side_quest_action()
		_:
			_finish_path(npc, pages)
	return last_events


func _finish_path(npc: Dictionary, pages: Array) -> void:
	var pa: Dictionary = npc.get("path_action", {})
	var text_id := str(pa.get("text_id", ""))
	last_events.append({
		"type": "dialogue", "id": text_id, "speaker": defs.dialogue_speaker(text_id),
		"pages": pages, "source": str(npc.get("stable_id", "")), "set_flag": "",
	})


func _heal_party() -> int:
	var healed := 0
	for i in range(state.party.hp.size()):
		var before := int(state.party.hp[i])
		state.party.hp[i] = state.party.max_hp(i)
		healed += int(state.party.hp[i]) - before
	state.stamina = 100.0
	return healed


func _side_quest_action() -> void:
	var sq_def: Dictionary = defs.side_quest_def()
	var texts: Dictionary = sq_def.get("action_texts", {})
	var stage := int(state.stage.sq)
	if stage == 0:
		state.stage.sq = 1
		last_events.append({"type": "toast", "text": str(texts.get("accept", "Misi diterima."))})
		last_events.append({"type": "quest", "id": str(sq_def.get("id", ""))})
	elif stage == 2:
		state.stage.sq = 3
		var reward: Dictionary = sq_def.get("reward", {})
		state.stage.coins += int(reward.get("coins", 0))
		state.stage.tonics = mini(RpgStageState.MAX_TONICS, state.stage.tonics + int(reward.get("tonics", 0)))
		last_events.append({"type": "reward", "coins": int(reward.get("coins", 0)), "tonics": int(reward.get("tonics", 0))})
		last_events.append({"type": "toast", "text": str(texts.get("turn_in", "Hadiah diterima."))})
	else:
		var lines: Array = sq_def.get("lines_by_stage", {}).get(_sq_label(stage), [])
		if lines.is_empty():
			lines = [str(texts.get("active", SIDE_QUEST_TITLE))]
		last_events.append({
			"type": "dialogue", "id": "dlg:path:07-pelabuhan-titik:05", "speaker": "Penjaga Mercusuar",
			"pages": lines, "source": "npc:07-pelabuhan-titik:05", "set_flag": "",
		})


func _sq_label(stage: int) -> String:
	match stage:
		0:
			return "none"
		1:
			return "active"
		2:
			return "boss_down"
		3:
			return "done"
	return "none"


# --- Forest current puzzle ----------------------------------------------

func toggle_forest_current(index: int) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("toggle_forest_current", index)
		_pull()
		return result
	return _gd_toggle_forest_current(index)


func _gd_toggle_forest_current(index: int) -> Array:
	last_events = []
	if state.stage.fc == ForestCurrent.STAGE_LOCKED:
		last_events.append({"type": "toast", "text": str(defs.forest_current_def().get("action_texts", {}).get("before_reading", "Baca dulu patok arus."))})
		return last_events
	if state.stage.fc >= ForestCurrent.STAGE_DONE:
		last_events.append({"type": "toast", "text": str(defs.forest_current_def().get("action_texts", {}).get("done", "Kolam sudah tenang."))})
		return last_events
	forest_current.from_dict({"fc": state.stage.fc})
	var result := forest_current.toggle(index)
	last_events.append({"type": "toast", "text": _forest_toggle_text(result)})
	return last_events


func _forest_toggle_text(result: Dictionary) -> String:
	match str(result.get("reason", "")):
		"selected":
			if (result.get("selected", []) as Array).size() == 2:
				return "Dua arus dipilih: P lagi untuk mencoba jumlah."
			return "Arus dipilih: %s." % _current_name(result)
		"deselected":
			return "Arus dilepas."
		"full":
			return "Maksimal dua arus. Lepas satu dulu."
		"locked":
			return "Kolam belum bisa diakses."
	return "Arus tidak dikenal."


func _current_name(result: Dictionary) -> String:
	var selected: Array = result.get("selected", [])
	if selected.is_empty():
		return "?"
	var index := int(selected[selected.size() - 1])
	var names: Array = ForestCurrent.CURRENT_NAMES
	return str(names[index]) if index < names.size() else "arus"


func try_forest_current() -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("try_forest_current")
		_pull()
		return result
	return _gd_try_forest_current()


func _gd_try_forest_current() -> Array:
	last_events = []
	if state.stage.fc != ForestCurrent.STAGE_ACTIVE:
		last_events.append({"type": "toast", "text": "Baca patok dulu / hadiah sudah diambil."})
		return last_events
	forest_current.from_dict({"fc": state.stage.fc})
	var result := forest_current.try_sum()
	if not bool(result.get("tried", false)):
		var msg := "Pilih tepat dua arus dulu." if str(result.get("reason", "")) == "need_two" else "Kolam belum aktif."
		last_events.append({"type": "toast", "text": msg})
		return last_events
	var texts: Array = defs.forest_current_def().get("try_texts", [])
	var idx := int(result.get("text_index", 2))
	if idx >= 0 and idx < texts.size():
		last_events.append({"type": "toast", "text": str(texts[idx])})
	if bool(result.get("correct", false)):
		state.stage.fc = ForestCurrent.STAGE_DONE
		state.stage.coins += ForestCurrent.REWARD_COINS
		last_events.append({"type": "reward", "coins": ForestCurrent.REWARD_COINS, "tonics": 0})
	return last_events


# --- Vector gate ---------------------------------------------------------

func submit_vector_gate(answer: Vector2i) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("submit_vector_gate", answer)
		_pull()
		return result
	return _gd_submit_vector_gate(answer)


func _gd_submit_vector_gate(answer: Vector2i) -> Array:
	last_events = []
	if state.stage.vg:
		last_events.append({"type": "toast", "text": "Gerbang vektor sudah terbuka."})
		return last_events
	vector_gate.from_dict({"vg": 0})
	var near: bool = near_vector_sign()
	var result := vector_gate.solve(answer, near)
	if bool(result.get("accepted", false)):
		state.stage.vg = true
		last_events.append({"type": "toast", "text": "Resultan tepat. Gerbang vektor terbuka!"})
	else:
		match str(result.get("reason", "")):
			"not_near":
				last_events.append({"type": "toast", "text": "Tulis jawaban saat dekat papan Menara Prisma."})
			"wrong_x":
				last_events.append({"type": "toast", "text": "Komponen X belum tepat."})
			"wrong_y":
				last_events.append({"type": "toast", "text": "Komponen Y belum tepat."})
			"wrong_xy":
				last_events.append({"type": "toast", "text": "Kedua komponen belum tepat."})
			_:
				last_events.append({"type": "toast", "text": "Jawaban ditolak."})
	return last_events


# --- Harbor chart --------------------------------------------------------

func submit_harbor_chart(answer: int) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("submit_harbor_chart", answer)
		_pull()
		return result
	return _gd_submit_harbor_chart(answer)


func _gd_submit_harbor_chart(answer: int) -> Array:
	last_events = []
	if state.stage.chart:
		last_events.append({"type": "toast", "text": "Bagan sudah selesai."})
		return last_events
	harbor_chart.from_dict({"chart": 0, "report": 0})
	if state.stage.is_enemy_cleared("enemy:07-pelabuhan-titik:00"):
		harbor_chart.mark_enemy_cleared()
	var near: bool = near_captain()
	var result := harbor_chart.solve_chart(answer, near, false)
	if bool(result.get("accepted", false)):
		state.stage.chart = true
		last_events.append({"type": "toast", "text": "Bagan pelabuhan cocok. Kapten mengangguk."})
	else:
		match str(result.get("reason", "")):
			"not_near":
				last_events.append({"type": "toast", "text": "Temui Kapten Perahu dulu."})
			_:
				last_events.append({"type": "toast", "text": "Hasil titik belum tepat."})
	return last_events


func submit_harbor_report() -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("submit_harbor_report")
		_pull()
		return result
	return _gd_submit_harbor_report()


func _gd_submit_harbor_report() -> Array:
	last_events = []
	if state.stage.report:
		last_events.append({"type": "toast", "text": "Laporan sudah diserahkan."})
		return last_events
	harbor_chart.from_dict({"chart": 1 if state.stage.chart else 0, "report": 0})
	if state.stage.is_enemy_cleared("enemy:07-pelabuhan-titik:00"):
		harbor_chart.mark_enemy_cleared()
	var near: bool = near_captain()
	var result := harbor_chart.report(near, false)
	if bool(result.get("accepted", false)):
		state.stage.report = true
		state.stage.coins += int(result.get("reward_coins", HarborChart.REWARD_COINS))
		last_events.append({"type": "reward", "coins": int(result.get("reward_coins", HarborChart.REWARD_COINS)), "tonics": 0})
		last_events.append({"type": "toast", "text": "Laporan diterima: 30 koin."})
	elif str(result.get("reason", "")) == "enemy_not_cleared":
		last_events.append({"type": "toast", "text": "Kalahkan Arus Penjaga di pelabuhan dulu."})
	else:
		last_events.append({"type": "toast", "text": "Temui Kapten Perahu untuk melapor."})
	return last_events


# --- Basis bridge (Bab 4) ------------------------------------------------

## The authored board marker in Hutan, with the resource fallback when the
## region scene has no marker.
func basis_board_tile() -> Vector2i:
	if _rust != null:
		_sync()
		var result: Vector2i = _rust.call("basis_board_tile")
		return result
	return _gd_basis_board_tile()


func _gd_basis_board_tile() -> Vector2i:
	var point: Variant = null
	if defs.has_method("puzzle_point"):
		point = defs.puzzle_point(basis_data.map_index, basis_data.marker_id)
	var px: Vector2 = basis_data.board_fallback
	if point is Vector2:
		px = point
	return Vector2i(floori(px.x / 16.0), floori(px.y / 16.0))


func near_basis_board() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("near_basis_board")
		return result
	return _gd_near_basis_board()


func _gd_near_basis_board() -> bool:
	return state.map_index == basis_data.map_index and near_tile(basis_board_tile())


func bridge_open() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("bridge_open")
		return result
	return _gd_bridge_open()


func _gd_bridge_open() -> bool:
	return basis_bridge.is_open()


## Water tiles covered by the bridge, in pixels. Used by the controller for
## collision and by the view for the plank art.
func bridge_rect_px() -> Rect2:
	if _rust != null:
		_sync()
		var result: Rect2 = _rust.call("bridge_rect_px")
		return result
	return _gd_bridge_rect_px()


func _gd_bridge_rect_px() -> Rect2:
	var rect: Rect2i = basis_data.bridge_rect
	return Rect2(
		Vector2(float(rect.position.x), float(rect.position.y)) * 16.0,
		Vector2(float(rect.size.x), float(rect.size.y)) * 16.0,
	)


## True when the tile is water under the bridge and the bridge is still closed.
## The water itself is already solid, so only the open state changes collision.
func bridge_blocks_tile(map_index: int, tile: Vector2i) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("bridge_blocks_tile", map_index, tile)
		return result
	return _gd_bridge_blocks_tile(map_index, tile)


func _gd_bridge_blocks_tile(map_index: int, tile: Vector2i) -> bool:
	if map_index != basis_data.map_index or basis_bridge.is_open():
		return false
	return basis_data.bridge_rect.has_point(tile)


## True when the finished bridge turns that water tile into a walkable plank.
func bridge_walkable_tile(map_index: int, tile: Vector2i) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("bridge_walkable_tile", map_index, tile)
		return result
	return _gd_bridge_walkable_tile(map_index, tile)


func _gd_bridge_walkable_tile(map_index: int, tile: Vector2i) -> bool:
	if map_index != basis_data.map_index or not basis_bridge.is_open():
		return false
	return basis_data.bridge_rect.has_point(tile)


## Drop the selected columns when the player deselects one in the panel.
func clear_basis_pair() -> void:
	if _rust != null:
		_sync()
		_rust.call("clear_basis_pair")
		return
	_gd_clear_basis_pair()


func _gd_clear_basis_pair() -> void:
	basis_bridge.clear_pair()
	state.basis_pair = basis_bridge.pair_indices()


func select_basis_pair(first: int, second: int) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("select_basis_pair", first, second)
		_pull()
		return result
	return _gd_select_basis_pair(first, second)


func _gd_select_basis_pair(first: int, second: int) -> Array:
	last_events = []
	if basis_bridge.is_open():
		last_events.append({"type": "toast", "text": "Jembatan vektor sudah terbuka."})
		return last_events
	var result := basis_bridge.select_pair(first, second)
	state.basis_pair = basis_bridge.pair_indices()
	var letters := BasisBridgeData.letters()
	match str(result.get("reason", "")):
		"ok":
			last_events.append({
				"type": "toast",
				"text": "%s dan %s membentuk basis: det = %.0f. Tentukan koordinat target." % [
					letters[first], letters[second], float(result.get("determinant", 0.0)),
				],
			})
		"dependent":
			last_events.append({
				"type": "toast",
				"text": "%s dan %s sejajar, determinan 0: pasangan ini tidak membentuk basis." % [
					letters[first], letters[second],
				],
			})
		"same_vector":
			last_events.append({"type": "toast", "text": "Pilih dua vektor yang berbeda."})
		_:
			last_events.append({"type": "toast", "text": "Pasangan vektor tidak dikenal."})
	return last_events


## Submit c = (c1, c2) for B c = t. Only accepted next to the board, exactly
## like the other field puzzles.
func submit_basis_coordinates(coordinates: Vector2) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("submit_basis_coordinates", coordinates)
		_pull()
		return result
	return _gd_submit_basis_coordinates(coordinates)


func _gd_submit_basis_coordinates(coordinates: Vector2) -> Array:
	last_events = []
	if basis_bridge.is_open():
		last_events.append({"type": "toast", "text": "Jembatan vektor sudah terbuka."})
		return last_events
	var near: bool = near_basis_board()
	var result := basis_bridge.submit_coordinates(coordinates, near)
	if bool(result.get("accepted", false)):
		state.basis_open = true
		state.basis_pair = []
		state.stage.coins += int(basis_data.reward_coins)
		last_events.append({"type": "reward", "coins": int(basis_data.reward_coins), "tonics": 0})
		last_events.append({"type": "toast", "text": "Koordinat tepat. Jembatan vektor terbuka!"})
		return last_events
	match str(result.get("reason", "")):
		"not_near":
			last_events.append({"type": "toast", "text": "Tulis jawaban saat dekat papan jembatan."})
		"no_pair":
			last_events.append({"type": "toast", "text": "Pilih dulu dua vektor basis."})
		"dependent_basis":
			last_events.append({"type": "toast", "text": "Pasangan itu dependen: pilih basis lain."})
		"wrong_first":
			last_events.append({"type": "toast", "text": "Koordinat pertama belum tepat."})
		"wrong_second":
			last_events.append({"type": "toast", "text": "Koordinat kedua belum tepat."})
		"wrong_both":
			last_events.append({"type": "toast", "text": "Koordinat belum tepat."})
		_:
			last_events.append({"type": "toast", "text": "Jawaban ditolak."})
	return last_events


# --- Weather (Bab 5) -----------------------------------------------------

func weather_label() -> String:
	if _rust != null:
		_sync()
		var result: String = _rust.call("weather_label")
		return result
	return _gd_weather_label()


func _gd_weather_label() -> String:
	return WeatherChain.label(int(state.weather_index))


func weather_tint() -> Color:
	if _rust != null:
		_sync()
		var result: Color = _rust.call("weather_tint")
		return result
	return _gd_weather_tint()


func _gd_weather_tint() -> Color:
	return WeatherChain.tint(int(state.weather_index))


func weather_odds() -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("weather_odds")
		return result
	return _gd_weather_odds()


func _gd_weather_odds() -> Array:
	return WeatherChain.next_odds(int(state.weather_index))


## One Markov step for the weather. `roll` keeps the call deterministic in
## tests; the live field passes randf().
func advance_weather(roll: float) -> int:
	if _rust != null:
		_sync()
		var result: int = _rust.call("advance_weather", roll)
		return result
	return _gd_advance_weather(roll)


func _gd_advance_weather(roll: float) -> int:
	var next_index: int = WeatherChain.next_index(int(state.weather_index), roll)
	state.weather_index = next_index
	state.weather_turn += 1
	return next_index


# --- Encounters / boss ---------------------------------------------------

func enemy_spawn_allowed(enemy: Dictionary) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("enemy_spawn_allowed", enemy)
		return result
	return _gd_enemy_spawn_allowed(enemy)


func _gd_enemy_spawn_allowed(enemy: Dictionary) -> bool:
	if state.enemy_cleared(str(enemy.get("stable_id", ""))):
		return false
	match str(enemy.get("spawn_gate", "")):
		"harbor_chart":
			return state.stage.chart
		"side_quest_active":
			return int(state.stage.sq) == 1
	return true


func trainer_spawn_allowed(trainer: Dictionary) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("trainer_spawn_allowed", trainer)
		return result
	return _gd_trainer_spawn_allowed(trainer)


func _gd_trainer_spawn_allowed(trainer: Dictionary) -> bool:
	return not state.trainer_cleared(str(trainer.get("stable_id", "")))


func is_boss(enemy: Dictionary) -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("is_boss", enemy)
		return result
	return _gd_is_boss(enemy)


func _gd_is_boss(enemy: Dictionary) -> bool:
	return str(enemy.get("stable_id", "")) == "enemy:07-pelabuhan-titik:01"


func on_enemy_defeated(enemy: Dictionary) -> Array:
	if _rust != null:
		_sync()
		var result: Array = _rust.call("on_enemy_defeated", enemy)
		_pull()
		return result
	return _gd_on_enemy_defeated(enemy)


func _gd_on_enemy_defeated(enemy: Dictionary) -> Array:
	last_events = []
	var id := str(enemy.get("stable_id", ""))
	state.mark_enemy_cleared(id)
	if is_boss(enemy):
		state.stage.sq = 2
		last_events.append({"type": "toast", "text": "Gema Karang tenang. Kembali ke Penjaga Mercusuar."})
	return last_events


# --- Crates --------------------------------------------------------------

const CRATE_PUSH_LOCK := 10

func crate_on_plate() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("crate_on_plate")
		return result
	return _gd_crate_on_plate()


func _gd_crate_on_plate() -> bool:
	return state.plate_gate_open()


## Corner rule: a push is refused when it corners the crate (blocked on a
## horizontal and a vertical side) unless the landing tile is the plate.
func crate_push(dir: Vector2i, solid: Callable) -> Dictionary:
	if _rust != null:
		_sync()
		var result: Dictionary = _rust.call("crate_push", dir, solid)
		return result
	return _gd_crate_push(dir, solid)


func _gd_crate_push(dir: Vector2i, solid: Callable) -> Dictionary:
	var crate: Vector2i = state.crate_tile(2)
	if crate.x < 0:
		return {"moved": false, "reason": "no_crate"}
	var target := crate + dir
	if bool(solid.call(float(target.x) * 16.0 + 8.0, float(target.y) * 16.0 + 8.0)):
		return {"moved": false, "reason": "blocked"}
	var blocked_x := bool(solid.call(float(target.x + 1) * 16.0 + 8.0, float(target.y) * 16.0 + 8.0)) or bool(solid.call(float(target.x - 1) * 16.0 + 8.0, float(target.y) * 16.0 + 8.0))
	var blocked_y := bool(solid.call(float(target.x) * 16.0 + 8.0, float(target.y + 1) * 16.0 + 8.0)) or bool(solid.call(float(target.x) * 16.0 + 8.0, float(target.y - 1) * 16.0 + 8.0))
	var plate := _plate_tile(2)
	if blocked_x and blocked_y and target != plate:
		return {"moved": false, "reason": "corner"}
	state.set_crate_tile(2, target)
	return {"moved": true, "tile": target, "on_plate": target == plate}


func sanitize_crates(map_index: int) -> void:
	if _rust != null:
		_sync()
		_rust.call("sanitize_crates", map_index)
		return
	_gd_sanitize_crates(map_index)


func _gd_sanitize_crates(map_index: int) -> void:
	var crate: Vector2i = state.crate_tile(map_index)
	if crate.x < 0:
		return
	var plate := _plate_tile(map_index)
	if crate == plate:
		return
	var blocked_x := _solid_tile(map_index, crate + Vector2i(1, 0)) or _solid_tile(map_index, crate + Vector2i(-1, 0))
	var blocked_y := _solid_tile(map_index, crate + Vector2i(0, 1)) or _solid_tile(map_index, crate + Vector2i(0, -1))
	if blocked_x and blocked_y:
		var crates: Array = defs.crates_on(map_index)
		if not crates.is_empty():
			var t: Array = crates[0]["tile"]
			state.set_crate_tile(map_index, Vector2i(int(t[0]), int(t[1])))


func _plate_tile(map_index: int) -> Vector2i:
	var plates: Array = defs.plates_on(map_index)
	if plates.is_empty():
		return Vector2i(-1, -1)
	var t: Array = plates[0]["tile"]
	return Vector2i(int(t[0]), int(t[1]))


func _solid_tile(map_index: int, tile: Vector2i) -> bool:
	return defs.is_solid_tile(map_index, tile.x, tile.y)


# --- Objective / journal ------------------------------------------------

func objective_text() -> String:
	if _rust != null:
		_sync()
		var result: String = _rust.call("objective_text")
		return result
	return _gd_objective_text()


func _gd_objective_text() -> String:
	return defs.main_quest_text(state.flags)


func side_quest_objective() -> String:
	if _rust != null:
		_sync()
		var result: String = _rust.call("side_quest_objective")
		return result
	return _gd_side_quest_objective()


func _gd_side_quest_objective() -> String:
	var sq_def: Dictionary = defs.side_quest_def()
	var by_stage: Dictionary = sq_def.get("objective_by_stage", {})
	return str(by_stage.get(_sq_label(int(state.stage.sq)), ""))


func side_quest_state_name() -> String:
	if _rust != null:
		_sync()
		var result: String = _rust.call("side_quest_state_name")
		return result
	return _gd_side_quest_state_name()


func _gd_side_quest_state_name() -> String:
	return _sq_label(int(state.stage.sq))


func boss_active() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("boss_active")
		return result
	return _gd_boss_active()


func _gd_boss_active() -> bool:
	return int(state.stage.sq) == 1


func ending_reached() -> bool:
	if _rust != null:
		_sync()
		var result: bool = _rust.call("ending_reached")
		return result
	return _gd_ending_reached()


func _gd_ending_reached() -> bool:
	return state.has_flag_name("FLAG_ENDING")


func objective_target() -> Dictionary:
	if _rust != null:
		_sync()
		var result: Dictionary = _rust.call("objective_target")
		return result
	return _gd_objective_target()


func _gd_objective_target() -> Dictionary:
	if not state.has_flag_name("FLAG_QUEST"):
		for npc in defs.npcs_on(0):
			if str(npc.get("name", "")).contains("Kakek"):
				return {"map": 0, "pos": _center_of(npc), "label": "Kakek Vektor"}
	if not state.has_flag_name("FLAG_KEY"):
		for chest in defs.chests_on(1):
			return {"map": 1, "pos": _center_of(chest), "label": "Peti tua"}
	if not state.has_flag_name("FLAG_ENDING"):
		for npc in defs.npcs_on(3):
			if str(npc.get("name", "")).contains("Kristal"):
				return {"map": 3, "pos": _center_of(npc), "label": "Penjaga Kristal"}
	if int(state.stage.sq) == 1:
		for enemy in defs.enemies_on(7):
			if is_boss(enemy):
				return {"map": 7, "pos": _center_of(enemy), "label": "Gema Karang"}
	return {"map": state.map_index, "pos": _center_of_player(), "label": ""}


func _center_of_player() -> Vector2:
	return state.player_pos + Vector2(8, 8)


func _center_of(rec: Dictionary) -> Vector2:
	if rec.has("center"):
		var c: Array = rec["center"]
		return Vector2(float(c[0]), float(c[1]))
	if rec.has("tile"):
		var t: Array = rec["tile"]
		return Vector2(float(t[0]) * 16.0 + 8.0, float(t[1]) * 16.0 + 8.0)
	if rec.has("position"):
		var p: Array = rec["position"]
		return Vector2(float(p[0]) + 8.0, float(p[1]) + 8.0)
	return Vector2.ZERO
