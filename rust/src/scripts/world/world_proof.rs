use godot::prelude::*;

/// Port of `scripts/world/world_proof.gd`: Phase 4 world proof root.
///
/// The script stays the Node that wires the data layer, controller, view, HUD,
/// menus, QA bridge and save service. This helper owns the pure decisions:
/// logical viewport sizing, touch detection, the command-line plan, QA command
/// splitting, shot keys and the small text formats the proof prints.
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldProof {
    base: Base<RefCounted>,
}

fn plain_array(value: Variant) -> Array<Variant> {
    if let Ok(array) = value.try_to::<Array<Variant>>() {
        return array;
    }
    let mut out = Array::<Variant>::new();
    if let Ok(any) = value.try_to::<AnyArray>() {
        for entry in any.iter_shared() {
            out.push(&entry);
        }
    }
    out
}

fn dict_of(value: Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

fn to_int(value: &Variant) -> i64 {
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value;
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value as i64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<i64>().unwrap_or(0);
    }
    0
}

fn to_float(value: &Variant) -> f64 {
    if let Ok(float_value) = value.try_to::<f64>() {
        return float_value;
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value as f64;
    }
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string().trim().parse::<f64>().unwrap_or(0.0);
    }
    0.0
}

fn to_text(value: &Variant) -> String {
    if let Ok(text) = value.try_to::<GString>() {
        return text.to_string();
    }
    if let Ok(int_value) = value.try_to::<i64>() {
        return int_value.to_string();
    }
    if let Ok(float_value) = value.try_to::<f64>() {
        return format!("{}", float_value);
    }
    String::new()
}

#[godot_api]
impl VvWorldProof {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self { base })
    }

    /// `_layout`: logical world size for the current viewport. Portrait
    /// framing is visual-only; game rules and collision keep 16px tiles.
    #[func]
    fn layout_logical(viewport: Vector2, base: Vector2) -> Vector2 {
        let vp_x = viewport.x as f64;
        let vp_y = viewport.y as f64;
        if vp_x < vp_y && vp_x > 0.0 {
            return Vector2::new(160.0, (160.0 * vp_y / vp_x).round().clamp(160.0, 350.0) as f32);
        }
        if vp_y > 0.0 {
            return Vector2::new((160.0 * vp_x / vp_y).round().clamp(240.0, 360.0) as f32, 160.0);
        }
        base
    }

    /// `_touch_enabled`: touchscreen available or a narrow window.
    #[func]
    fn touch_enabled(touch_available: bool, window_size: Vector2i) -> bool {
        touch_available || window_size.x < 600
    }

    /// `_parse_cmdline`: native proof run plan. `commands` keeps the argument
    /// order (`--cmd=` payloads are appended as they appear).
    #[func]
    fn parse_cmdline(args: Array<Variant>) -> Dictionary<Variant, Variant> {
        let mut autoroute = false;
        let mut debug_log = false;
        let mut exit_on_route = false;
        let mut auto_shots = false;
        let mut no_encounters = false;
        let mut shot_dir = GString::new();
        let mut commands = Array::<Variant>::new();
        for raw in args.iter_shared() {
            let arg = to_text(&raw);
            if arg == "--autoroute" {
                autoroute = true;
            } else if arg == "--log" {
                debug_log = true;
            } else if arg == "--exit-on-route" {
                exit_on_route = true;
            } else if let Some(rest) = arg.strip_prefix("--cmd=") {
                commands.push(&GString::from(rest).to_variant());
            } else if let Some(rest) = arg.strip_prefix("--shot-dir=") {
                shot_dir = GString::from(rest);
            } else if arg == "--shots" {
                auto_shots = true;
            } else if arg == "--no-encounters" {
                no_encounters = true;
            }
        }
        let mut out = Dictionary::new();
        out.insert("autoroute", &autoroute.to_variant());
        out.insert("debug_log", &debug_log.to_variant());
        out.insert("exit_on_route", &exit_on_route.to_variant());
        out.insert("auto_shots", &auto_shots.to_variant());
        out.insert("no_encounters", &no_encounters.to_variant());
        out.insert("shot_dir", &shot_dir.to_variant());
        out.insert("commands", &commands.to_variant());
        out
    }

    /// `cmd.split(":", true, 1)` -> {"head", "arg"}.
    #[func]
    fn split_command(cmd: GString) -> Dictionary<Variant, Variant> {
        let text = cmd.to_string();
        let mut parts = text.splitn(2, ':');
        let head = parts.next().unwrap_or("").to_string();
        let arg = parts.next().unwrap_or("").to_string();
        let mut out = Dictionary::new();
        out.insert("head", &GString::from(head.as_str()).to_variant());
        out.insert("arg", &GString::from(arg.as_str()).to_variant());
        out
    }

    #[func]
    fn region_toast_text(from_map: GString, to_map: GString) -> GString {
        GString::from(format!("Portal: {} -> {}", from_map, to_map).as_str())
    }

    /// Auto-shot key for a region change.
    #[func]
    fn shot_key_for_map(index: i64, map_name: GString) -> GString {
        GString::from(
            format!(
                "04-map-{}-{}",
                index,
                map_name.to_string().to_lowercase().replace(' ', "-")
            )
            .as_str(),
        )
    }

    /// Auto-shot key for an opened dialogue (source id after the first colon).
    #[func]
    fn dialogue_shot_key(id: GString) -> GString {
        let text = id.to_string();
        let mut sid = text.split(':').nth(1).unwrap_or("").to_string();
        if sid.is_empty() {
            sid = "open".to_string();
        }
        GString::from(format!("03-dialogue-{}", sid).as_str())
    }

    /// `_on_route_stage` arrival/stuck report line.
    #[func]
    fn route_log_line(stage: GString, state: Dictionary<Variant, Variant>) -> GString {
        let map = state.get("map").map(|value| to_int(&value)).unwrap_or(0);
        let map_name = state
            .get("map_name")
            .map(|value| to_text(&value))
            .unwrap_or_default();
        let x = state.get("x").map(|value| to_float(&value)).unwrap_or(0.0);
        let y = state.get("y").map(|value| to_float(&value)).unwrap_or(0.0);
        let tile_x = state
            .get("tile_x")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let tile_y = state
            .get("tile_y")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let flags = state
            .get("flags")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let portal_uses = state
            .get("portal_uses")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        let ticks = state
            .get("ticks")
            .map(|value| to_int(&value))
            .unwrap_or(0);
        GString::from(
            format!(
                "[ROUTE] {} map={} ({}) pos={:.2},{:.2} tile={},{} flags={} portal_uses={} ticks={}",
                stage, map, map_name, x, y, tile_x, tile_y, flags, portal_uses, ticks
            )
            .as_str(),
        )
    }

    /// Menu hub scene choice: V2 when enabled and present, legacy otherwise.
    #[func]
    fn menu_hub_path(
        use_v2: bool,
        v2_exists: bool,
        legacy_path: GString,
        v2_path: GString,
    ) -> GString {
        if use_v2 && v2_exists {
            v2_path
        } else {
            legacy_path
        }
    }

    /// `_publish_state` merge: the controller snapshot plus display metrics.
    #[func]
    fn merge_state(
        mut state: Dictionary<Variant, Variant>,
        viewport: Vector2,
        display_position: Vector2,
        display_size: Vector2,
        fps: i64,
        debug_log: bool,
        exploration_v2: bool,
        puzzle_open: bool,
        menu_open: bool,
    ) -> Dictionary<Variant, Variant> {
        state.insert("viewport_w", &(viewport.x as f64).to_variant());
        state.insert("viewport_h", &(viewport.y as f64).to_variant());
        state.insert("display_x", &(display_position.x as f64).to_variant());
        state.insert("display_y", &(display_position.y as f64).to_variant());
        state.insert("display_w", &(display_size.x as f64).to_variant());
        state.insert("display_h", &(display_size.y as f64).to_variant());
        state.insert("fps", &fps.to_variant());
        state.insert("debug_log", &debug_log.to_variant());
        state.insert("exploration_v2", &exploration_v2.to_variant());
        state.insert("puzzle_open", &puzzle_open.to_variant());
        state.insert("menu_open", &menu_open.to_variant());
        state
    }

    /// `quick_save_payload` session block (the world block is the controller's
    /// own save payload).
    #[func]
    fn session_save_block(
        position: Vector2,
        spotted_count: i64,
        current_slot: i64,
        revision: i64,
        journal: Dictionary<Variant, Variant>,
    ) -> Dictionary<Variant, Variant> {
        let mut out = Dictionary::new();
        out.insert(
            "position",
            &Array::<Variant>::from(&[
                (position.x as f64).to_variant(),
                (position.y as f64).to_variant(),
            ])
            .to_variant(),
        );
        out.insert("spotted_count", &spotted_count.to_variant());
        out.insert("slot", &current_slot.to_variant());
        out.insert("revision", &revision.to_variant());
        out.insert("journal", &journal.to_variant());
        out
    }

    /// `apply_quick_save` session read: {"ok", "journal", "position",
    /// "spotted_count", "slot", "revision"}. Values fall back to the caller's
    /// current session when the payload omits them.
    #[func]
    fn read_session_block(
        data: Dictionary<Variant, Variant>,
        current_spotted: i64,
        current_slot: i64,
        current_revision: i64,
    ) -> Dictionary<Variant, Variant> {
        let rpg = data.get("session").map(dict_of).unwrap_or_default();
        let mut out = Dictionary::new();
        out.insert("present", &(!rpg.is_empty()).to_variant());
        out.insert(
            "journal",
            &rpg.get("journal").map(dict_of).unwrap_or_default().to_variant(),
        );
        let pos = rpg.get("position").map(plain_array).unwrap_or_default();
        out.insert(
            "position",
            &if pos.len() == 2 {
                Vector2::new(
                    to_float(&pos.get(0).unwrap_or_default()) as f32,
                    to_float(&pos.get(1).unwrap_or_default()) as f32,
                )
                .to_variant()
            } else {
                Variant::nil()
            },
        );
        out.insert(
            "spotted_count",
            &rpg
                .get("spotted_count")
                .map(|value| to_int(&value))
                .unwrap_or(current_spotted)
                .to_variant(),
        );
        out.insert(
            "slot",
            &rpg.get("slot")
                .map(|value| to_int(&value))
                .unwrap_or(current_slot)
                .to_variant(),
        );
        out.insert(
            "revision",
            &rpg
                .get("revision")
                .map(|value| to_int(&value))
                .unwrap_or(current_revision)
                .to_variant(),
        );
        out
    }
}
