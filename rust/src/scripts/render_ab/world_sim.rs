use std::collections::{HashMap, HashSet, VecDeque};

use godot::prelude::*;

use crate::core::rpg::result::{
    array_dict, dict_array, variant_array, variant_bool, variant_f64, variant_i64, variant_str,
};

/// Port of `scripts/render_ab/world_sim.gd`: authoritative world simulation
/// for the Phase 3 renderer A/B proof.
///
/// Owns player movement, tile collision, portals, flags and the scripted test
/// route. Both renderers only read this state, so coordinates, pivots and
/// collision are identical by construction.
///
/// The GDScript fields stay the visible source of truth (other scripts read and
/// write them directly), so the shim syncs them in before every call and pulls
/// the mutated state back out afterwards - same pattern as party_state.
///
/// Conventions are copied from the legacy Rust engine:
/// - player_pos is the TOP-LEFT of the 16x16 actor cell (center = pos + 8,8)
/// - collision box is pos + (2,2) .. pos + (13.9,13.9)
/// - solid tiles are 1 and 6, out of bounds is solid, closed gates block
/// - map origin is (0,0) top-left, 16px logical tiles
#[derive(GodotClass)]
#[class(base = RefCounted, init)]
pub(crate) struct VvWorldSim {
    base: Base<RefCounted>,
    maps: Array<Variant>,
    entities: Dictionary<Variant, Variant>,
    map_index: i64,
    player_pos: Vector2,
    flags: Dictionary<Variant, Variant>,
    chest_taken: Dictionary<Variant, Variant>,
    route_legs: Array<Variant>,
    route_index: i64,
    route_loops: i64,
    path: Array<Variant>,
    path_index: i64,
    auto_route: bool,
    arrived: bool,
    portal_uses: i64,
    portal_lock: f64,
    station: GString,
    station_index: i64,
    stuck_time: f64,
}

const TILE: i64 = 16;
const BOX_MIN: f64 = 2.0;
const BOX_MAX: f64 = 13.9;
const ROUTE_SPEED: f64 = 90.0;

fn dict_i64(dict: &Dictionary<Variant, Variant>, key: &str) -> i64 {
    dict.get(key)
        .map(|value| variant_i64(&value))
        .unwrap_or(0)
}

fn dict_f64(dict: &Dictionary<Variant, Variant>, key: &str) -> f64 {
    dict.get(key)
        .map(|value| variant_f64(&value))
        .unwrap_or(0.0)
}

fn array_f64(array: &Array<Variant>, index: usize) -> f64 {
    array
        .get(index)
        .map(|value| variant_f64(&value))
        .unwrap_or(0.0)
}

fn array_i64(array: &Array<Variant>, index: usize) -> i64 {
    array
        .get(index)
        .map(|value| variant_i64(&value))
        .unwrap_or(0)
}

fn as_dict(value: &Variant) -> Dictionary<Variant, Variant> {
    value
        .try_to::<Dictionary<Variant, Variant>>()
        .unwrap_or_default()
}

/// `_gate_open`: no `requires_flag` -> open, else the named flag decides.
fn gate_open(
    gate: &Dictionary<Variant, Variant>,
    flags: &Dictionary<Variant, Variant>,
) -> bool {
    match gate.get("requires_flag") {
        None => true,
        Some(value) if value.is_nil() => true,
        Some(value) => {
            let name = as_dict(&value)
                .get("name")
                .map(|raw| variant_str(&raw))
                .unwrap_or_default();
            flags
                .get(name.to_string().as_str())
                .map(|raw| variant_bool(&raw))
                .unwrap_or(false)
        }
    }
}

fn landmark(kind: &str, center: Vector2) -> Dictionary<Variant, Variant> {
    let mut entry: Dictionary<Variant, Variant> = Dictionary::new();
    entry.insert("kind", &kind.to_variant());
    entry.insert("center", &center.to_variant());
    entry
}

#[godot_api]
impl VvWorldSim {
    #[func]
    fn create() -> Gd<Self> {
        Gd::from_init_fn(|base| Self {
            base,
            maps: Array::new(),
            entities: Dictionary::new(),
            map_index: 0,
            player_pos: Vector2::ZERO,
            flags: Dictionary::new(),
            chest_taken: Dictionary::new(),
            route_legs: Array::new(),
            route_index: 0,
            route_loops: 0,
            path: Array::new(),
            path_index: 0,
            auto_route: false,
            arrived: false,
            portal_uses: 0,
            portal_lock: 0.0,
            station: "kampung-spawn".into(),
            station_index: 0,
            stuck_time: 0.0,
        })
    }

    /// Push the GDScript-side fields before every call.
    #[func]
    fn sync(&mut self, state: Dictionary<Variant, Variant>) {
        if let Some(value) = state.get("maps") {
            self.maps = variant_array(&value);
        }
        if let Some(value) = state.get("entities") {
            self.entities = as_dict(&value);
        }
        self.map_index = dict_i64(&state, "map_index");
        self.player_pos = state
            .get("player_pos")
            .and_then(|value| value.try_to::<Vector2>().ok())
            .unwrap_or(Vector2::ZERO);
        if let Some(value) = state.get("flags") {
            self.flags = as_dict(&value);
        }
        if let Some(value) = state.get("chest_taken") {
            self.chest_taken = as_dict(&value);
        }
        if let Some(value) = state.get("route_legs") {
            self.route_legs = variant_array(&value);
        }
        self.route_index = dict_i64(&state, "route_index");
        self.route_loops = dict_i64(&state, "route_loops");
        if let Some(value) = state.get("path") {
            self.path = variant_array(&value);
        }
        self.path_index = dict_i64(&state, "path_index");
        self.auto_route = state
            .get("auto_route")
            .map(|value| variant_bool(&value))
            .unwrap_or(false);
        self.arrived = state
            .get("arrived")
            .map(|value| variant_bool(&value))
            .unwrap_or(false);
        self.portal_uses = dict_i64(&state, "portal_uses");
        self.portal_lock = dict_f64(&state, "portal_lock");
        self.station = state
            .get("station")
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        self.station_index = dict_i64(&state, "station_index");
        self.stuck_time = dict_f64(&state, "stuck_time");
    }

    /// Pull the mutated state back into the GDScript fields.
    #[func]
    fn pull(&self) -> Dictionary<Variant, Variant> {
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map_index", &self.map_index.to_variant());
        out.insert("player_pos", &self.player_pos.to_variant());
        out.insert("flags", &self.flags.to_variant());
        out.insert("chest_taken", &self.chest_taken.to_variant());
        out.insert("route_legs", &self.route_legs.to_variant());
        out.insert("route_index", &self.route_index.to_variant());
        out.insert("route_loops", &self.route_loops.to_variant());
        out.insert("path", &self.path.to_variant());
        out.insert("path_index", &self.path_index.to_variant());
        out.insert("auto_route", &self.auto_route.to_variant());
        out.insert("arrived", &self.arrived.to_variant());
        out.insert("portal_uses", &self.portal_uses.to_variant());
        out.insert("portal_lock", &self.portal_lock.to_variant());
        out.insert("station", &self.station.to_variant());
        out.insert("station_index", &self.station_index.to_variant());
        out.insert("stuck_time", &self.stuck_time.to_variant());
        out
    }

    // --- Map and collision ------------------------------------------------

    #[func]
    fn map_def(&self) -> Dictionary<Variant, Variant> {
        self.maps
            .get(self.map_index as usize)
            .map(|value| as_dict(&value))
            .unwrap_or_default()
    }

    #[func]
    fn map_name(&self) -> GString {
        self.map_def()
            .get("name")
            .map(|value| variant_str(&value))
            .unwrap_or_default()
    }

    #[func]
    fn map_size(&self) -> Vector2i {
        let def = self.map_def();
        Vector2i::new(
            (dict_i64(&def, "w") * TILE) as i32,
            (dict_i64(&def, "h") * TILE) as i32,
        )
    }

    #[func]
    fn tile_at(&self, tx: i64, ty: i64) -> i64 {
        let def = self.map_def();
        let w = dict_i64(&def, "w");
        let h = dict_i64(&def, "h");
        if tx < 0 || ty < 0 || tx >= w || ty >= h {
            return 1;
        }
        array_i64(&dict_array(&def, "tiles"), (ty * w + tx) as usize)
    }

    #[func]
    fn is_solid_tile(&self, tx: i64, ty: i64) -> bool {
        let tile = self.tile_at(tx, ty);
        tile == 1 || tile == 6
    }

    #[func]
    fn gate_closed_at(&self, px: f64, py: f64) -> bool {
        let gates = dict_array(&self.entities, "gates");
        for index in 0..gates.len() {
            let gate = array_dict(&gates, index);
            if dict_i64(&gate, "map") != self.map_index {
                continue;
            }
            if gate_open(&gate, &self.flags) {
                continue;
            }
            let rect = dict_array(&gate, "rect_px");
            let (x, y) = (array_f64(&rect, 0), array_f64(&rect, 1));
            let (w, h) = (array_f64(&rect, 2), array_f64(&rect, 3));
            if px >= x && px < x + w && py >= y && py < y + h {
                return true;
            }
        }
        false
    }

    #[func]
    fn is_solid_point(&self, px: f64, py: f64) -> bool {
        let tx = (px / TILE as f64).floor() as i64;
        let ty = (py / TILE as f64).floor() as i64;
        if self.is_solid_tile(tx, ty) {
            return true;
        }
        self.gate_closed_at(px, py)
    }

    #[func]
    fn hits_wall(&self, pos: Vector2) -> bool {
        let corners = [
            Vector2::new(pos.x + BOX_MIN as real, pos.y + BOX_MIN as real),
            Vector2::new(pos.x + BOX_MAX as real, pos.y + BOX_MIN as real),
            Vector2::new(pos.x + BOX_MIN as real, pos.y + BOX_MAX as real),
            Vector2::new(pos.x + BOX_MAX as real, pos.y + BOX_MAX as real),
        ];
        corners
            .into_iter()
            .any(|corner| self.is_solid_point(corner.x as f64, corner.y as f64))
    }

    #[func]
    fn center(&self) -> Vector2 {
        Vector2::new(self.player_pos.x + 8.0, self.player_pos.y + 8.0)
    }

    /// Camera target shared by both renderers: player center clamped to the
    /// map like the legacy camera (view 640x360 logical in this PoC).
    #[func]
    fn camera_target(&self) -> Vector2 {
        let size = self.map_size();
        let (size_x, size_y) = (size.x as f64, size.y as f64);
        let center = self.center();
        let x = if size_x > 640.0 {
            (center.x as f64).clamp(320.0, size_x - 320.0)
        } else {
            size_x * 0.5
        };
        let y = if size_y > 360.0 {
            (center.y as f64).clamp(180.0, size_y - 180.0)
        } else {
            size_y * 0.5
        };
        Vector2::new(x as real, y as real)
    }

    // --- Actors / entities as data ------------------------------------------

    #[func]
    fn actors_on_map(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for entry in dict_array(&self.entities, "npcs").iter_shared() {
            let npc = as_dict(&entry);
            if dict_i64(&npc, "map") != self.map_index {
                continue;
            }
            let center = dict_array(&npc, "center");
            let mut item: Dictionary<Variant, Variant> = Dictionary::new();
            item.insert(
                "stable_id",
                &variant_str(&npc.get("stable_id").unwrap_or_default()).to_variant(),
            );
            item.insert("kind", &"npc".to_variant());
            item.insert(
                "name",
                &variant_str(&npc.get("name").unwrap_or_default()).to_variant(),
            );
            item.insert(
                "center",
                &Vector2::new(array_f64(&center, 0) as real, array_f64(&center, 1) as real)
                    .to_variant(),
            );
            item.insert("sprite", &"npc".to_variant());
            item.insert(
                "variant",
                &npc
                    .get("variant")
                    .map(|value| variant_i64(&value))
                    .unwrap_or(0)
                    .to_variant(),
            );
            out.push(&item.to_variant());
        }
        for entry in dict_array(&self.entities, "enemies").iter_shared() {
            let enemy = as_dict(&entry);
            if dict_i64(&enemy, "map") != self.map_index {
                continue;
            }
            let center = dict_array(&enemy, "center");
            let mut item: Dictionary<Variant, Variant> = Dictionary::new();
            item.insert(
                "stable_id",
                &variant_str(&enemy.get("stable_id").unwrap_or_default()).to_variant(),
            );
            item.insert("kind", &"enemy".to_variant());
            item.insert(
                "name",
                &enemy
                    .get("visual_kind_name")
                    .map(|value| variant_str(&value))
                    .unwrap_or_else(|| "Musuh".into())
                    .to_variant(),
            );
            item.insert(
                "center",
                &Vector2::new(array_f64(&center, 0) as real, array_f64(&center, 1) as real)
                    .to_variant(),
            );
            item.insert("sprite", &"enemy".to_variant());
            item.insert("variant", &0.to_variant());
            out.push(&item.to_variant());
        }
        for entry in dict_array(&self.entities, "trainers").iter_shared() {
            let trainer = as_dict(&entry);
            if dict_i64(&trainer, "map") != self.map_index {
                continue;
            }
            let patrol = as_dict(&trainer.get("patrol").unwrap_or_default());
            let a = dict_array(&patrol, "a");
            let mut item: Dictionary<Variant, Variant> = Dictionary::new();
            item.insert(
                "stable_id",
                &variant_str(&trainer.get("stable_id").unwrap_or_default()).to_variant(),
            );
            item.insert("kind", &"trainer".to_variant());
            item.insert("name", &"Pelatih".to_variant());
            item.insert(
                "center",
                &Vector2::new(array_f64(&a, 0) as real, array_f64(&a, 1) as real).to_variant(),
            );
            item.insert("sprite", &"trainer".to_variant());
            item.insert("variant", &0.to_variant());
            out.push(&item.to_variant());
        }
        out
    }

    #[func]
    fn portals_on_map(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        let portals = dict_array(&self.entities, "portals");
        for index in 0..portals.len() {
            let portal = array_dict(&portals, index);
            if dict_i64(&portal, "map") == self.map_index {
                out.push(&portal.to_variant());
            }
        }
        out
    }

    #[func]
    fn landmarks_on_map(&self) -> Array<Variant> {
        // Visual landmarks anchored in legacy data: the crystal sits near the
        // village sign plaza / forest pond clue board.
        let mut out = Array::<Variant>::new();
        if self.map_index == 0 {
            out.push(&landmark("crystal", Vector2::new(216.0, 440.0)).to_variant());
            out.push(&landmark("crystal_light", Vector2::new(216.0, 440.0)).to_variant());
        } else if self.map_index == 1 {
            out.push(&landmark("crystal", Vector2::new(704.0, 288.0)).to_variant());
            out.push(&landmark("crystal_light", Vector2::new(704.0, 288.0)).to_variant());
        }
        out
    }

    #[func]
    fn chests_on_map(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        for entry in dict_array(&self.entities, "chests").iter_shared() {
            let chest = as_dict(&entry);
            if dict_i64(&chest, "map") != self.map_index {
                continue;
            }
            let sid = variant_str(&chest.get("stable_id").unwrap_or_default());
            let center = dict_array(&chest, "center");
            let mut item: Dictionary<Variant, Variant> = Dictionary::new();
            item.insert("stable_id", &sid.to_variant());
            item.insert(
                "center",
                &Vector2::new(array_f64(&center, 0) as real, array_f64(&center, 1) as real)
                    .to_variant(),
            );
            item.insert(
                "taken",
                &self
                    .chest_taken
                    .get(sid.to_string().as_str())
                    .map(|value| variant_bool(&value))
                    .unwrap_or(false)
                    .to_variant(),
            );
            out.push(&item.to_variant());
        }
        out
    }

    #[func]
    fn gates_on_map(&self) -> Array<Variant> {
        let mut out = Array::<Variant>::new();
        let gates = dict_array(&self.entities, "gates");
        for index in 0..gates.len() {
            let gate = array_dict(&gates, index);
            if dict_i64(&gate, "map") != self.map_index {
                continue;
            }
            let rect = dict_array(&gate, "rect_px");
            let mut item: Dictionary<Variant, Variant> = Dictionary::new();
            item.insert(
                "stable_id",
                &variant_str(&gate.get("stable_id").unwrap_or_default()).to_variant(),
            );
            item.insert(
                "rect",
                &Rect2::new(
                    Vector2::new(array_f64(&rect, 0) as real, array_f64(&rect, 1) as real),
                    Vector2::new(array_f64(&rect, 2) as real, array_f64(&rect, 3) as real),
                )
                .to_variant(),
            );
            item.insert("open", &gate_open(&gate, &self.flags).to_variant());
            out.push(&item.to_variant());
        }
        out
    }

    // --- Route -------------------------------------------------------------

    #[func]
    fn start_leg(&mut self) {
        if self.route_legs.is_empty() || self.route_index < 0 || self.route_index >= self.route_legs.len() as i64 {
            return;
        }
        let leg = array_dict(&self.route_legs, self.route_index as usize);
        if dict_i64(&leg, "map") != self.map_index {
            return; // waiting for a portal to finish
        }
        let goal = leg
            .get("goal")
            .and_then(|value| value.try_to::<Vector2i>().ok())
            .unwrap_or(Vector2i::ZERO);
        self.build_path(goal);
    }

    #[func]
    fn build_path(&mut self, goal: Vector2i) {
        let start = Vector2i::new(
            ((self.player_pos.x as f64) as i64 / TILE) as i32,
            ((self.player_pos.y as f64) as i64 / TILE) as i32,
        );
        let mut came: HashMap<(i32, i32), Vector2i> = HashMap::new();
        let mut visited: HashSet<(i32, i32)> = HashSet::new();
        let mut queue: VecDeque<Vector2i> = VecDeque::new();
        queue.push_back(start);
        visited.insert((start.x, start.y));
        let mut found = false;
        while let Some(current) = queue.pop_front() {
            if current == goal {
                found = true;
                break;
            }
            for dir in [
                Vector2i::new(1, 0),
                Vector2i::new(-1, 0),
                Vector2i::new(0, 1),
                Vector2i::new(0, -1),
            ] {
                let next = current + dir;
                if visited.contains(&(next.x, next.y)) {
                    continue;
                }
                if !self.walkable_for_path(next) {
                    continue;
                }
                visited.insert((next.x, next.y));
                came.insert((next.x, next.y), current);
                queue.push_back(next);
            }
        }
        self.path.clear();
        self.path_index = 0;
        if !found {
            godot_warn!(
                "AB route: no path to ({}, {}) on map {}",
                goal.x,
                goal.y,
                self.map_index
            );
            self.path.push(
                &Vector2::new((goal.x * TILE as i32) as real, (goal.y * TILE as i32) as real)
                    .to_variant(),
            );
            return;
        }
        let mut node = goal;
        let mut reversed: Vec<Vector2i> = Vec::new();
        while node != start {
            reversed.push(node);
            node = came[&(node.x, node.y)];
        }
        for tile in reversed.iter().rev() {
            // player_pos is the TOP-LEFT of the 16x16 cell; its center is pos+8.
            self.path.push(
                &Vector2::new(
                    (tile.x * TILE as i32) as real,
                    (tile.y * TILE as i32) as real,
                )
                .to_variant(),
            );
        }
    }

    #[func]
    fn walkable_for_path(&self, tile: Vector2i) -> bool {
        if self.is_solid_tile(tile.x as i64, tile.y as i64) {
            return false;
        }
        let px = tile.x as f64 * TILE as f64 + 8.0;
        let py = tile.y as f64 * TILE as f64 + 8.0;
        !self.gate_closed_at(px, py)
    }

    // --- Per-frame step ------------------------------------------------------

    #[func]
    fn step(&mut self, delta: f64) {
        if self.portal_lock > 0.0 {
            self.portal_lock = (self.portal_lock - delta).max(0.0);
        }
        if !self.auto_route || self.arrived {
            return;
        }
        let mut remaining = ROUTE_SPEED * delta;
        let mut guard = 0;
        while remaining > 0.0 && guard < 64 {
            guard += 1;
            if self.path_index >= self.path.len() as i64 {
                self.complete_leg(true);
                if self.arrived || self.path_index >= self.path.len() as i64 {
                    return;
                }
            }
            let target = self
                .path
                .get(self.path_index as usize)
                .and_then(|value| value.try_to::<Vector2>().ok())
                .unwrap_or(Vector2::ZERO);
            let to = Vector2::new(target.x - self.player_pos.x, target.y - self.player_pos.y);
            let dist = to.length() as f64;
            if dist < 0.5 {
                self.path_index += 1;
                continue;
            }
            let travel = remaining.min(dist);
            let before = self.player_pos;
            let motion = Vector2::new(
                (to.x as f64 / dist * travel) as real,
                (to.y as f64 / dist * travel) as real,
            );
            self.move_with_collision(motion);
            remaining -= travel;
            if (self.player_pos.distance_to(before) as f64) < travel * 0.2 {
                self.stuck_time += delta;
                if self.stuck_time > 1.0 {
                    self.path_index = self.path.len() as i64;
                    self.stuck_time = 0.0;
                }
            } else {
                self.stuck_time = 0.0;
            }
        }
    }

    #[func]
    fn move_with_collision(&mut self, motion: Vector2) {
        // Legacy axis order: X first, then Y, sliding along walls.
        let nx = self.player_pos.x + motion.x;
        if !self.hits_wall(Vector2::new(nx, self.player_pos.y)) {
            self.player_pos.x = nx;
        }
        let ny = self.player_pos.y + motion.y;
        if !self.hits_wall(Vector2::new(self.player_pos.x, ny)) {
            self.player_pos.y = ny;
        }
        self.check_portal();
        self.check_chests();
    }

    #[func]
    fn check_portal(&mut self) {
        if self.portal_lock > 0.0 {
            return;
        }
        let center = self.center();
        for entry in self.portals_on_map().iter_shared() {
            let portal = as_dict(&entry);
            let rect = dict_array(&portal, "rect");
            let (x, y) = (array_f64(&rect, 0), array_f64(&rect, 1));
            let (w, h) = (array_f64(&rect, 2), array_f64(&rect, 3));
            if center.x as f64 >= x
                && (center.x as f64) < x + w
                && center.y as f64 >= y
                && (center.y as f64) < y + h
            {
                let leg = array_dict(&self.route_legs, self.route_index as usize);
                let spawn = dict_array(&portal, "spawn");
                self.load_map(
                    dict_i64(&portal, "target_map"),
                    Vector2::new(array_f64(&spawn, 0) as real, array_f64(&spawn, 1) as real),
                );
                self.portal_uses += 1;
                self.portal_lock = 0.5;
                if leg
                    .get("expect_portal")
                    .map(|value| variant_bool(&value))
                    .unwrap_or(false)
                {
                    self.complete_leg(false);
                }
                return;
            }
        }
    }

    #[func]
    fn check_chests(&mut self) {
        let center = self.center();
        for entry in self.chests_on_map().iter_shared() {
            let chest = as_dict(&entry);
            if chest
                .get("taken")
                .map(|value| variant_bool(&value))
                .unwrap_or(false)
            {
                continue;
            }
            let chest_center = chest
                .get("center")
                .and_then(|value| value.try_to::<Vector2>().ok())
                .unwrap_or(Vector2::ZERO);
            if (center.distance_to(chest_center) as f64) < 28.0 {
                let sid = variant_str(&chest.get("stable_id").unwrap_or_default());
                self.chest_taken
                    .insert(sid.to_string().as_str(), &true.to_variant());
                // chest 01-hutan:00 grants FLAG_KEY (bit 4)
                self.flags.insert("FLAG_KEY", &true.to_variant());
                self.flags.insert("key", &true.to_variant());
            }
        }
    }

    #[func]
    fn load_map(&mut self, index: i64, pos: Vector2) {
        self.map_index = index;
        self.player_pos = pos;
        self.path.clear();
        self.path_index = 0;
    }

    #[func]
    fn complete_leg(&mut self, advance: bool) {
        let _ = advance;
        if self.route_legs.is_empty() {
            return;
        }
        self.station = array_dict(&self.route_legs, self.route_index as usize)
            .get("name")
            .map(|value| variant_str(&value))
            .unwrap_or_default();
        self.station_index += 1;
        self.route_index += 1;
        if self.route_index >= self.route_legs.len() as i64 {
            self.route_index = 0;
            self.route_loops += 1;
            // replay loop: gate closes again
            self.flags.remove("FLAG_KEY");
            self.flags.remove("key");
            self.chest_taken.clear();
        }
        self.start_leg();
    }

    #[func]
    fn reset_route(&mut self, full: bool) {
        if full {
            let spawn = self.map_spawn(0);
            self.load_map(0, spawn);
            self.flags.clear();
            self.chest_taken.clear();
            self.portal_uses = 0;
            self.route_loops = 0;
            self.station_index = 0;
            self.station = "kampung-spawn".into();
        }
        self.route_index = 0;
        self.portal_lock = 0.0;
        self.stuck_time = 0.0;
        self.start_leg();
    }

    // --- QA state ------------------------------------------------------------

    #[func]
    fn get_state(&self) -> Dictionary<Variant, Variant> {
        let def = self.map_def();
        let mut out: Dictionary<Variant, Variant> = Dictionary::new();
        out.insert("map", &self.map_index.to_variant());
        out.insert("map_name", &self.map_name().to_variant());
        out.insert("player_x", &self.player_pos.x.to_variant());
        out.insert("player_y", &self.player_pos.y.to_variant());
        let center = self.center();
        out.insert("center_x", &center.x.to_variant());
        out.insert("center_y", &center.y.to_variant());
        out.insert(
            "tile_x",
            &((self.player_pos.x as f64) as i64 / TILE).to_variant(),
        );
        out.insert(
            "tile_y",
            &((self.player_pos.y as f64) as i64 / TILE).to_variant(),
        );
        out.insert("station", &self.station.to_variant());
        out.insert("station_index", &self.station_index.to_variant());
        out.insert("route_index", &self.route_index.to_variant());
        out.insert("route_loops", &self.route_loops.to_variant());
        out.insert("portal_uses", &self.portal_uses.to_variant());
        out.insert("auto_route", &self.auto_route.to_variant());
        out.insert("path_index", &self.path_index.to_variant());
        out.insert("path_size", &(self.path.len() as i64).to_variant());
        out.insert(
            "key_flag",
            &self
                .flags
                .get("FLAG_KEY")
                .map(|value| variant_bool(&value))
                .unwrap_or(false)
                .to_variant(),
        );
        out.insert("map_w", &dict_i64(&def, "w").to_variant());
        out.insert("map_h", &dict_i64(&def, "h").to_variant());
        out
    }

    #[func]
    fn route_leg_names(&self) -> Array<Variant> {
        self.route_legs
            .iter_shared()
            .map(|leg| {
                as_dict(&leg)
                    .get("name")
                    .map(|value| variant_str(&value))
                    .unwrap_or_default()
                    .to_variant()
            })
            .collect()
    }
}

impl VvWorldSim {
    fn map_spawn(&self, index: i64) -> Vector2 {
        let def = self
            .maps
            .get(index as usize)
            .map(|value| as_dict(&value))
            .unwrap_or_default();
        let spawn = dict_array(&def, "spawn");
        Vector2::new(
            array_f64(&spawn, 0) as real,
            array_f64(&spawn, 1) as real,
        )
    }
}
