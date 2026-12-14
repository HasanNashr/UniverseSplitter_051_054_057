class_name RpgInventory
extends RefCounted
## Supplies, shop and tonic rules from progression.json#supplies:
##   buy: outside battle, near the merchant, coins >= 5, tonics < 9
##   use: outside battle, tonics > 0, an injured ally exists
## The tonic heals the most injured ally by hp/max_hp ratio (tie: lowest
## index). Previews are pure: they never clamp or spend anything.
##
## Port ke Rust (gdext): VvInventoryState memegang coins/tonics dan seluruh
## aturan. Shim menyinkronkan field GDScript (bisa ditulis langsung oleh
## pemanggil) sebelum tiap panggilan, lalu menarik hasilnya kembali. Bila
## ekstensi tidak dimuat, metode jatuh ke implementasi GDScript asli (_gd).

var catalog: RpgCatalog
var coins := 10
var tonics := 1
var in_battle := false
var near_merchant := false

var _rust: Object = null


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	if ClassDB.class_exists("VvInventoryState"):
		_rust = ClassDB.class_call_static("VvInventoryState", "create", coins, tonics)
	reset()


func reset() -> void:
	var initial := catalog.supplies_initial() if catalog != null else {"coins": 10, "tonics": 1}
	if _rust != null:
		_sync()
		_rust.call("reset", int(initial.get("coins", 10)), int(initial.get("tonics", 1)))
		_pull()
		return
	coins = maxi(0, int(initial.get("coins", 10)))
	tonics = clampi(int(initial.get("tonics", 1)), 0, max_tonics())


func max_tonics() -> int:
	if _rust != null:
		_sync()
		return _rust.call("max_tonics")
	return _gd_max_tonics()


func tonic_price() -> int:
	if _rust != null:
		_sync()
		return _rust.call("tonic_price")
	return _gd_tonic_price()


func tonic_heal() -> int:
	if _rust != null:
		_sync()
		return _rust.call("tonic_heal")
	return _gd_tonic_heal()


# --- Use ---------------------------------------------------------------

func use_preview(party: RpgParty) -> Dictionary:
	if _rust != null:
		_sync()
		var target := party.most_injured() if party != null else -1
		var target_name := ""
		var before := 0
		var maximum := 0
		if target >= 0:
			target_name = str(catalog.ally(target).get("name", "Anggota"))
			before = party.hp[target]
			maximum = party.max_hp(target)
		return _rust.call("use_preview", target, target_name, before, maximum)
	return _gd_use_preview(party)


func use_tonic(party: RpgParty) -> Dictionary:
	if _rust == null:
		return _gd_use_tonic(party)
	var preview := use_preview(party)
	if str(preview["use_reason"]) != "":
		return RpgResult.fail(str(preview["use_reason"]))
	var heal_amount := tonic_heal()
	_rust.call("consume_tonic")
	var healed := party.heal(int(preview["target"]), heal_amount)
	var out: Dictionary = _rust.call(
		"use_tonic_result",
		int(preview["target"]),
		preview["target_name"],
		int(healed.get("heal", 0)),
		int(healed.get("after", 0))
	)
	_pull()
	return out


# --- Shop --------------------------------------------------------------

func buy_preview() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("buy_preview")
	return _gd_buy_preview()


func buy_tonic() -> Dictionary:
	if _rust == null:
		return _gd_buy_tonic()
	_sync()
	var out: Dictionary = _rust.call("buy_tonic")
	_pull()
	return out


# --- Currency ----------------------------------------------------------

func add_coins(amount: int) -> int:
	if _rust == null:
		return _gd_add_coins(amount)
	_sync()
	var out: int = _rust.call("add_coins", amount)
	_pull()
	return out


func to_dict() -> Dictionary:
	if _rust != null:
		_sync()
		return _rust.call("to_dict")
	return _gd_to_dict()


func from_dict(data: Dictionary) -> void:
	if _rust != null:
		_sync()
		_rust.call("from_dict", data)
		_pull()
		return
	_gd_from_dict(data)


# --- Sinkronisasi Rust ---------------------------------------------------

func _sync() -> void:
	if _rust == null:
		return
	_rust.call(
		"sync",
		coins,
		tonics,
		in_battle,
		near_merchant,
		catalog.tonic_max() if catalog != null else 9,
		catalog.tonic_price() if catalog != null else 5,
		catalog.tonic_heal() if catalog != null else 20
	)


func _pull() -> void:
	if _rust == null:
		return
	var state: Dictionary = _rust.call("state")
	coins = int(state.get("coins", coins))
	tonics = int(state.get("tonics", tonics))


## --- Implementasi GDScript asli (fallback saat ekstensi tidak dimuat) ---


func _gd_max_tonics() -> int:
	return catalog.tonic_max() if catalog != null else 9


func _gd_tonic_price() -> int:
	return catalog.tonic_price() if catalog != null else 5


func _gd_tonic_heal() -> int:
	return catalog.tonic_heal() if catalog != null else 20


func _gd_use_preview(party: RpgParty) -> Dictionary:
	var target := party.most_injured() if party != null else -1
	var preview := {
		"target": target,
		"target_name": "",
		"before": 0,
		"max": 0,
		"after": 0,
		"heal": 0,
		"use_reason": "",
	}
	if target >= 0:
		preview["target_name"] = str(catalog.ally(target).get("name", "Anggota"))
		preview["before"] = party.hp[target]
		preview["max"] = party.max_hp(target)
		preview["after"] = mini(int(preview["max"]), int(preview["before"]) + tonic_heal())
		preview["heal"] = int(preview["after"]) - int(preview["before"])
	if in_battle:
		preview["use_reason"] = "Tonik tidak bisa dipakai saat pertarungan."
	elif tonics <= 0:
		preview["use_reason"] = "Tonik habis."
	elif target < 0:
		preview["use_reason"] = "Semua anggota ber-HP penuh."
	return preview


func _gd_use_tonic(party: RpgParty) -> Dictionary:
	var preview := use_preview(party)
	if str(preview["use_reason"]) != "":
		return RpgResult.fail(str(preview["use_reason"]))
	tonics -= 1
	var healed := party.heal(int(preview["target"]), tonic_heal())
	return RpgResult.ok({
		"target": int(preview["target"]),
		"target_name": preview["target_name"],
		"heal": int(healed.get("heal", 0)),
		"after": int(healed.get("after", 0)),
		"tonics": tonics,
	})


func _gd_buy_preview() -> Dictionary:
	var reason := ""
	if in_battle:
		reason = "Tidak bisa berbelanja saat pertarungan."
	elif not near_merchant:
		reason = "Belanja hanya di dekat Pedagang Titik (Pasar Titik)."
	elif coins < tonic_price():
		reason = "Koin kurang: butuh %d, punya %d." % [tonic_price(), coins]
	elif tonics >= max_tonics():
		reason = "Persediaan tonik penuh (%d)." % max_tonics()
	return {
		"price": tonic_price(),
		"can_buy": reason == "",
		"buy_reason": reason,
		"coins": coins,
		"tonics": tonics,
	}


func _gd_buy_tonic() -> Dictionary:
	var preview := buy_preview()
	if not bool(preview["can_buy"]):
		return RpgResult.fail(str(preview["buy_reason"]))
	coins -= tonic_price()
	tonics += 1
	return RpgResult.ok({"coins": coins, "tonics": tonics})


func _gd_add_coins(amount: int) -> int:
	if amount <= 0:
		return coins
	coins += amount
	return coins


func _gd_to_dict() -> Dictionary:
	return {"coins": coins, "tonics": tonics}


func _gd_from_dict(data: Dictionary) -> void:
	coins = maxi(0, int(data.get("coins", coins)))
	tonics = clampi(int(data.get("tonics", tonics)), 0, max_tonics())
