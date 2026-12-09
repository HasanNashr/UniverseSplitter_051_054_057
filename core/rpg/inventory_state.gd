class_name RpgInventory
extends RefCounted
## Supplies, shop and tonic rules from progression.json#supplies:
##   buy: outside battle, near the merchant, coins >= 5, tonics < 9
##   use: outside battle, tonics > 0, an injured ally exists
## The tonic heals the most injured ally by hp/max_hp ratio (tie: lowest
## index). Previews are pure: they never clamp or spend anything.

var catalog: RpgCatalog
var coins := 10
var tonics := 1
var in_battle := false
var near_merchant := false


func _init(p_catalog: RpgCatalog = null) -> void:
	catalog = p_catalog
	reset()


func reset() -> void:
	var initial := catalog.supplies_initial() if catalog != null else {"coins": 10, "tonics": 1}
	coins = maxi(0, int(initial.get("coins", 10)))
	tonics = clampi(int(initial.get("tonics", 1)), 0, max_tonics())


func max_tonics() -> int:
	return catalog.tonic_max() if catalog != null else 9


func tonic_price() -> int:
	return catalog.tonic_price() if catalog != null else 5


func tonic_heal() -> int:
	return catalog.tonic_heal() if catalog != null else 20


# --- Use ---------------------------------------------------------------

func use_preview(party: RpgParty) -> Dictionary:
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


func use_tonic(party: RpgParty) -> Dictionary:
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


# --- Shop --------------------------------------------------------------

func buy_preview() -> Dictionary:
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


func buy_tonic() -> Dictionary:
	var preview := buy_preview()
	if not bool(preview["can_buy"]):
		return RpgResult.fail(str(preview["buy_reason"]))
	coins -= tonic_price()
	tonics += 1
	return RpgResult.ok({"coins": coins, "tonics": tonics})


# --- Currency ----------------------------------------------------------

func add_coins(amount: int) -> int:
	if amount <= 0:
		return coins
	coins += amount
	return coins


func to_dict() -> Dictionary:
	return {"coins": coins, "tonics": tonics}


func from_dict(data: Dictionary) -> void:
	coins = maxi(0, int(data.get("coins", coins)))
	tonics = clampi(int(data.get("tonics", tonics)), 0, max_tonics())
