mod assets;
mod assets_pack;
mod battle_art;
mod clock;
mod effects_gfx;
mod gfx;
mod linalg;
mod party;
mod party_art;
mod props_gfx;
mod schedules;
mod tiles_gfx;
mod wildlife;
mod world;
mod viewport;

use linalg::{trainer_can_see, Vec2};
use party::SkillKind;
use serde::{Deserialize, Serialize};
use wasm_bindgen::prelude::*;
use world::MAPS;

const WIDTH: usize = 240;
const HEIGHT: usize = 160;
/// Faktor pembesaran framebuffer. Tata letak permainan tetap memakai koordinat
/// logis 240x160; gfx mengalikan setiap koordinat dengan SCALE saat menulis
/// piksel. Tes berjalan pada 1 supaya asersi piksel lama tetap bermakna.
const SCALE: usize = if cfg!(test) { 1 } else { 2 };
const SCREEN_W: usize = WIDTH * SCALE;
const SCREEN_H: usize = HEIGHT * SCALE;
/// Batas musuh acak yang boleh hidup bersamaan di satu peta.
const DYNAMIC_ENEMY_CAP: usize = 3;
const BTN_UP: u8 = 1 << 0;
const BTN_DOWN: u8 = 1 << 1;
const BTN_LEFT: u8 = 1 << 2;
const BTN_RIGHT: u8 = 1 << 3;
const BTN_A: u8 = 1 << 4;
const BTN_B: u8 = 1 << 5;
const BTN_P: u8 = 1 << 6;
/// Tahan Shift untuk berlari di lapangan (diabaikan saat pertarungan).
const BTN_SPRINT: u8 = 1 << 7;
/// Stamina yang terkuras tiap frame saat berlari.
const SPRINT_DRAIN: f32 = 0.15;
/// Stamina minimum untuk MULAI berlari; setelah itu boleh lanjut sampai habis
/// (histeresis supaya kecepatan tidak berkedip saat stamina kritis).
const SPRINT_MIN: f32 = 8.0;

const MAX_AP: i32 = 5;
const MAX_BP: i32 = 5;
const MAX_BOOST: u8 = 3;
/// Nilai job sekunder kosong.
const NO_JOB: u8 = 255;
const JP_PER_LEVEL: u8 = 4;
const MAX_JOB_JP: u8 = 12;
/// Versi isi `get_job_progress`. v1 = array JP mentah; v2 = objek
/// `{"v":2,"jp":...,"learned":...}`. Simpanan v1 tetap dibaca dan `learned`
/// default nol, sedangkan JP yang sudah dipakai selalu diturunkan dari bitmask
/// `learned` (lihat `party::spent_jp`) supaya tidak bisa terpakai dua kali.
const JOB_SAVE_VERSION: u8 = 2;
type JobProgress = [[u8; party::JOBS.len()]; party::PARTY.len()];
type JobLearned = [[u32; party::JOBS.len()]; party::PARTY.len()];

#[derive(Deserialize)]
struct JobSaveV2 {
    v: u8,
    jp: JobProgress,
    #[serde(default)]
    learned: JobLearned,
}

fn job_level(jp: u8) -> u8 {
    1 + jp / JP_PER_LEVEL
}

/// Jarak serang yang sama untuk pemain dan musuh saat memicu pertarungan.
const MELEE_RANGE: f32 = 32.0;
const STRIKE_TIME: u16 = 24;
const STRIKE_WINDOW: std::ops::RangeInclusive<u16> = 6..=12;
const DODGE_WINDOW: u16 = 10;
const PARRY_WINDOW: u16 = 5;
const BREAK_MAX: u8 = 3;
/// Bit kelemahan musuh: serangan biasa (TEBAS/PUKUL) dan serangan berat (HANTAM).
const WEAK_ATTACK: u8 = 1 << 0;
const WEAK_HEAVY: u8 = 1 << 1;

fn boosted(value: i32, boost: i32) -> i32 {
    value * (10 + 5 * boost) / 10
}

/// Kelemahan bawaan tiap jenis musuh (0 = tidak punya kelemahan).
fn weakness_for(kind: u8) -> u8 {
    match kind {
        0 => WEAK_ATTACK,
        1 => WEAK_HEAVY,
        2 => WEAK_ATTACK | WEAK_HEAVY,
        4 | 5 | 6 => WEAK_HEAVY,
        _ => 0,
    }
}

fn weakness_bit(kind: SkillKind) -> u8 {
    match kind {
        SkillKind::Attack => WEAK_ATTACK,
        SkillKind::Heavy => WEAK_HEAVY,
        _ => 0,
    }
}

/// Nama aksi jalur dan anggota yang melakukannya.
fn path_name(action: u8) -> &'static str {
    match action {
        world::PATH_INQUIRE => "Selidik",
        world::PATH_STEAL => "Kutil",
        world::PATH_HEAL => "Pulihkan",
        world::PATH_REST => "Istirahat",
        world::PATH_REPORT => "Lapor",
        world::PATH_SIDEQUEST => "Bantu",
        world::PATH_CURRENT => "Coba arus",
        _ => "",
    }
}

fn path_actor(action: u8) -> &'static str {
    match action {
        world::PATH_INQUIRE => "Lina",
        world::PATH_STEAL => "Bram",
        world::PATH_HEAL => "Sari",
        world::PATH_REST => "gratis",
        world::PATH_REPORT => "Juru Catat",
        world::PATH_SIDEQUEST => "Penjaga Mercusuar",
        world::PATH_CURRENT => "Penjaga Arus",
        _ => "",
    }
}

/// Nama lawan per jenis; bos punya nama sendiri, bukan nama slime.
fn foe_name(kind: u8) -> &'static str {
    match kind {
        0 => "Lumut Liar",
        1 => "Roh Danau",
        2 => "Kelelawar Gua",
        3 => "Pengawas",
        4 => "Penjaga Prisma",
        5 => "Arus Penjaga",
        6 => "Gema Karang",
        _ => "Makhluk Liar",
    }
}

/// Hadiah koin per jenis lawan; dipakai pertarungan dan UI hadiah.
fn foe_coin_reward(kind: u8) -> u16 {
    match kind {
        world::SIDE_QUEST_BOSS_KIND => 20,
        5 => 15,
        _ => 5,
    }
}

/// Ringkasan kelemahan untuk teks pertarungan; "?" sampai ikon terungkap.
fn weakness_text(weak: u8, revealed: u8) -> String {
    let mut parts = Vec::new();
    for (bit, name) in [(WEAK_ATTACK, "Serang"), (WEAK_HEAVY, "Berat")] {
        if weak & bit != 0 {
            parts.push(if revealed & bit != 0 {
                format!("{name} ✓")
            } else {
                format!("{name} ?")
            });
        }
    }
    if parts.is_empty() {
        "tidak ada".to_string()
    } else {
        parts.join(" · ")
    }
}

#[derive(Clone, Copy)]
struct Trainer {
    id: usize,
    pos: Vec2,
    dir: Vec2,
    spotted: bool,
    p1: Vec2,
    p2: Vec2,
    to_p2: bool,
    speed: f32,
    pause: u16,
}

struct Dialogue {
    speaker: &'static str,
    lines: Vec<&'static str>,
    line: usize,
    set_flag: u8,
}

/// Adegan pembuka "Kristal di Timur".
/// Fase 1 menggeser kamera ke timur, fase 2 menunggu sisipan anime di
/// peramban, fase 3 mengembalikan kamera lalu melanjutkan dialog Kakek.
struct Cutscene {
    phase: u8,
    timer: u16,
    cam_target: (f32, f32),
}

const CUTSCENE_PAN: u8 = 1;
const CUTSCENE_INSERT: u8 = 2;
const CUTSCENE_RETURN: u8 = 3;
/// Lama geseran kamera ke timur, dalam tick (60 tick = 1 detik).
const CUTSCENE_PAN_TICKS: u16 = 160;
/// Batas aman bila skrip peramban tidak pernah memberi tahu selesainya sisipan.
const CUTSCENE_INSERT_TIMEOUT: u16 = 900;
/// Jarak geser kamera ke arah timur, dalam piksel logis.
const CUTSCENE_PAN_PX: f32 = 170.0;

#[derive(Clone, Copy)]
enum Target {
    Npc(usize),
    Sign(usize),
    Chest(usize),
}

#[derive(Clone, Copy, PartialEq)]
enum EnemyState {
    Chase,
    Windup,
    Stunned,
}

#[derive(Clone, Copy)]
struct Enemy {
    id: usize,
    pos: Vec2,
    hp: i32,
    max_hp: i32,
    state: EnemyState,
    timer: u16,
    speed: f32,
    kind: u8,
    /// Mini-bos misi sampingan: tidak punya bit di cleared_enemies.
    quest: bool,
    /// Muncul dari spawner acak: tidak punya bit di cleared_enemies dan
    /// hilang saat peta dimuat ulang.
    dynamic: bool,
}

#[derive(Clone, Copy)]
enum BattleFoe {
    Enemy(usize),
    Trainer(usize),
    QuestBoss,
}

#[derive(Clone, Copy)]
struct Ally {
    hp: i32,
    max_hp: i32,
    atk: i32,
    def: i32,
    speed: f32,
    variant: u8,
    guarding: bool,
    downed: bool,
}

impl Ally {
    fn from_def(d: &party::AllyDef) -> Self {
        Self {
            hp: d.max_hp,
            max_hp: d.max_hp,
            atk: d.atk,
            def: d.def,
            speed: d.speed,
            variant: d.variant,
            guarding: false,
            downed: false,
        }
    }
}

#[derive(Clone, Copy, PartialEq, Debug)]
enum BattleActor {
    Ally(usize),
    Enemy,
}

#[derive(Clone, Copy, PartialEq)]
enum BattlePhase {
    Intro,
    Menu,
    PlayerPrep,
    PlayerAnim,
    EnemyWindup,
    EnemyAnim,
    Broken,
    Won,
    Lost,
}

#[derive(Clone, Copy, PartialEq, Eq)]
enum Reaction {
    Pending,
    Miss,
    Dodge,
    Parry,
}

struct Battle {
    enemy_hp: i32,
    enemy_max: i32,
    enemy_atk: i32,
    enemy_speed: f32,
    foe: BattleFoe,
    kind: u8,
    phase: BattlePhase,
    timer: u16,
    menu: u8,
    boost: u8,
    boost_fx: u8,
    ap: i32,
    bp: i32,
    order: Vec<BattleActor>,
    turn: usize,
    target: usize,
    reaction: Reaction,
    break_gauge: u8,
    /// Bit kelemahan musuh dan bit yang sudah terungkap.
    weak: u8,
    revealed: u8,
    next_target: usize,
    break_recovery: bool,
    /// Bos sudah masuk fase kedua.
    phase_two: bool,
    heal_target: usize,
    effect: SkillKind,
    strike_status: Option<party::StatusEffect>,
    burn: u8,
    poison: u8,
    strike_damage: i32,
    strike_timing: Option<bool>,
    remove_enemy: bool,
    message: &'static str,
}

#[allow(dead_code)]
#[derive(Serialize, Deserialize)]
pub struct SaveState {
    pub pos_x: f32,
    pub pos_y: f32,
    pub map_id: String,
}

impl Battle {
    fn enemy_pose(&self, reduced: bool) -> battle_art::MonsterPose {
        use battle_art::MonsterPose::*;
        if self.phase == BattlePhase::Broken || self.break_recovery { return Broken; }
        match self.phase {
            BattlePhase::EnemyWindup => Windup,
            BattlePhase::EnemyAnim if reduced || self.timer > 13 =>
                if self.reaction == Reaction::Parry { Hit } else { Strike },
            BattlePhase::PlayerAnim if (reduced || self.timer > 18)
                && matches!(self.effect, SkillKind::Attack | SkillKind::Heavy) => Hit,
            _ => Idle,
        }
    }

    /// Presentation only: action timers remain authoritative in update_battle.
    fn visual_pose(&self, ally: usize, reduced: bool) -> party_art::Pose {
        use party_art::Pose;
        let acting = self.order.get(self.turn) == Some(&BattleActor::Ally(ally));
        let attacking = matches!(self.effect, SkillKind::Attack | SkillKind::Heavy);
        match self.phase {
            BattlePhase::PlayerPrep if acting && attacking => Pose::Windup,
            BattlePhase::PlayerAnim if acting && (reduced || self.timer > 8) => match self.effect {
                SkillKind::Attack | SkillKind::Heavy => if reduced || self.timer > 18 { Pose::Strike } else { Pose::Windup },
                SkillKind::Heal => Pose::Recover,
                _ => Pose::Idle,
            },
            BattlePhase::EnemyAnim if ally == self.target && (reduced || self.timer > 17)
                && !matches!(self.reaction, Reaction::Dodge | Reaction::Parry) => Pose::Hit,
            _ => Pose::Idle,
        }
    }

    fn adjust_boost(&mut self, delta: i32) -> bool {
        let cap = i32::from(MAX_BOOST).min(self.bp);
        let next = i32::from(self.boost).saturating_add(delta).clamp(0, cap) as u8;
        let changed = self.boost != next;
        self.boost = next;
        changed
    }

    fn spend_boost(&mut self) -> i32 {
        self.boost_fx = std::mem::take(&mut self.boost);
        self.bp -= i32::from(self.boost_fx);
        i32::from(self.boost_fx)
    }

    /// Catat serangan yang mengenai kelemahan: ungkap ikonnya dan beri tekanan Break ekstra.
    fn hit_weakness(&mut self, kind: SkillKind) -> bool {
        let bit = weakness_bit(kind);
        if bit == 0 || self.weak & bit == 0 {
            return false;
        }
        self.revealed |= bit;
        self.break_gauge = (self.break_gauge + 1).min(BREAK_MAX);
        true
    }

    /// Musuh yang sedang Break menerima kerusakan tambahan 50%.
    fn broken_bonus(&self, damage: i32) -> i32 {
        if self.break_recovery {
            damage * 3 / 2
        } else {
            damage
        }
    }

    fn phase_two_message(&self) -> &'static str {
        match self.kind {
            5 => "Arus Penjaga menguat! Fase kedua!",
            world::SIDE_QUEST_BOSS_KIND => "Gema Karang memecah! Fase kedua!",
            _ => "Penjaga Prisma memecah! Fase kedua!",
        }
    }

    /// Bos bangkit sekali saat HP tersisa setengah: pulih sebagian,
    /// lebih cepat, dan lebih sakit. Mengembalikan true bila baru bangkit.
    fn awaken_boss(&mut self) -> bool {
        if self.phase_two
            || !matches!(self.kind, 4 | 5 | world::SIDE_QUEST_BOSS_KIND)
            || self.enemy_hp > self.enemy_max / 2
        {
            return false;
        }
        self.phase_two = true;
        self.enemy_hp = (self.enemy_hp + self.enemy_max / 4).min(self.enemy_max);
        self.enemy_atk += 4;
        self.enemy_speed += 1.5;
        self.break_gauge = 0;
        true
    }
}

#[wasm_bindgen]
pub struct GameEngine {
    buffer: Vec<u8>,
    /// Lapisan dunia berukuran peta (bukan layar); jendela kamera disalin ke `buffer`.
    world_buf: Vec<u8>,
    field_view: viewport::FieldViewport,
    /// Piksel per baris dan jumlah baris `world_buf`.
    world_stride: usize,
    world_height: usize,
    /// Titik jendela pandang dalam piksel dunia, mengikuti pemain.
    cam_x: f32,
    cam_y: f32,
    player_pos: Vec2,
    player_vel: Vec2,
    player_dir: Vec2,
    trainers: Vec<Trainer>,
    spotted: bool,
    input_mask: u8,
    frame: u32,
    moving: bool,
    /// Pemain sedang menahan tombol lari sambil bergerak.
    sprinting: bool,
    map_idx: usize,
    flags: u8,
    dialogue: Option<Dialogue>,
    /// Adegan pembuka yang sedang berjalan, bila ada.
    cutscene: Option<Cutscene>,
    prev_a: bool,
    portal_lock: u8,
    crates: Vec<(i32, i32)>,
    /// Posisi peti per peta, bertahan saat pemain keluar-masuk area.
    crate_state: Vec<Vec<(i32, i32)>>,
    push_lock: u8,
    hp: i32,
    max_hp: i32,
    stamina: f32,
    attack_timer: u8,
    parry_timer: u8,
    attack_cd: u8,
    invuln: u8,
    hurt_flash: u8,
    prev_b: bool,
    prev_p: bool,
    prev_left: bool,
    prev_right: bool,
    prev_up: bool,
    prev_down: bool,
    enemies: Vec<Enemy>,
    cleared_enemies: Vec<Vec<bool>>,
    cleared_trainers: Vec<Vec<bool>>,
    allies: Vec<Ally>,
    battle: Option<Battle>,
    encounter_cd: u16,
    /// Musuh yang memicu pertarungan setelah serangan pembuka.
    pending_battle: Option<usize>,
    sfx: u8,
    timing_assist: bool,
    external_battle_hud: bool,
    external_field_hud: bool,
    reduced_battle_motion: bool,
    talisman: u8,
    equipment: [usize; 4],
    /// Job sekunder tiap anggota (NO_JOB = tidak ada).
    secondary_jobs: [u8; 4],
    job_progress: JobProgress,
    /// Bitmask skill pohon job yang sudah dipelajari per anggota/job.
    job_learned: JobLearned,
    coins: u16,
    tonics: u8,
    harbor_chart: bool,
    harbor_reported: bool,
    /// Tahap misi sampingan "Gema yang Hilang" (lihat world::SIDE_QUEST_*).
    side_quest: u8,
    /// Teka-teki Gerbang Vektor Menara Prisma sudah terjawab (kunci `vg`).
    vector_gate_solved: bool,
    /// Tahap jalur arus Hutan Titik (kunci `fc`): 0 belum baca papan,
    /// 1 aktif, 2 hadiah sudah diambil.
    forest_current: u8,
    /// Bitmask arus yang sedang dipilih di kolam (sementara, tidak disimpan).
    forest_pick: u8,
    /// Giliran arus berikutnya saat memakai aksi jalur P (sementara).
    forest_cursor: u8,
    /// Penghitung frame dunia untuk jam dan siklus siang-malam.
    day_frame: u32,
    /// Posisi NPC hasil jadwal harian: (indeks NPC, x, y).
    npc_override: Vec<(usize, f32, f32)>,
    /// Satwa liar ambient di sekitar pemain.
    critters: Vec<wildlife::Critter>,
}

#[wasm_bindgen]
impl GameEngine {
    #[wasm_bindgen(constructor)]
    pub fn new(pos_x: f32, pos_y: f32) -> Self {
        let mut engine = Self {
            buffer: vec![0; SCREEN_W * SCREEN_H * 4],
            world_buf: Vec::new(),
            field_view: viewport::FieldViewport::new(),
            world_stride: 0,
            world_height: 0,
            cam_x: 0.0,
            cam_y: 0.0,
            player_pos: Vec2::new(pos_x, pos_y),
            player_vel: Vec2::new(0.0, 0.0),
            player_dir: Vec2::new(0.0, 1.0),
            trainers: Vec::new(),
            spotted: false,
            input_mask: 0,
            frame: 0,
            moving: false,
            sprinting: false,
            map_idx: 0,
            flags: 0,
            dialogue: None,
            cutscene: None,
            prev_a: false,
            portal_lock: 0,
            crates: Vec::new(),
            crate_state: MAPS
                .iter()
                .map(|m| m.crates.iter().map(|c| (c.x, c.y)).collect())
                .collect(),
            push_lock: 0,
            hp: party::PARTY[0].max_hp,
            max_hp: party::PARTY[0].max_hp,
            stamina: 100.0,
            attack_timer: 0,
            parry_timer: 0,
            attack_cd: 0,
            invuln: 0,
            hurt_flash: 0,
            prev_b: false,
            prev_p: false,
            prev_left: false,
            prev_right: false,
            prev_up: false,
            prev_down: false,
            enemies: Vec::new(),
            cleared_enemies: MAPS.iter().map(|m| vec![false; m.enemies.len()]).collect(),
            cleared_trainers: MAPS.iter().map(|m| vec![false; m.trainers.len()]).collect(),
            allies: party::PARTY.iter().map(Ally::from_def).collect(),
            battle: None,
            encounter_cd: 0,
            pending_battle: None,
            sfx: 0,
            timing_assist: false,
            external_battle_hud: false,
            external_field_hud: false,
            reduced_battle_motion: false,
            talisman: 0,
            equipment: [0; 4],
            secondary_jobs: [NO_JOB; 4],
            job_progress: JobProgress::default(),
            job_learned: JobLearned::default(),
            coins: 10,
            tonics: 1,
            harbor_chart: false,
            harbor_reported: false,
            side_quest: world::SIDE_QUEST_NONE,
            vector_gate_solved: false,
            forest_current: 0,
            forest_pick: 0,
            forest_cursor: 1,
            day_frame: clock::START_FRAME,
            npc_override: Vec::new(),
            critters: Vec::new(),
        };
        let spawn = if pos_x == 0.0 && pos_y == 0.0 {
            MAPS[0].spawn
        } else {
            (pos_x, pos_y)
        };
        engine.load_map(0, spawn);
        engine.render();
        engine
    }

    pub fn set_input(&mut self, mask: u8) {
        self.input_mask = mask;
    }

    pub fn get_buffer_ptr(&self) -> *const u8 {
        self.buffer.as_ptr()
    }

    pub fn is_spotted(&self) -> bool {
        self.spotted
    }

    pub fn get_pos_x(&self) -> f32 {
        self.player_pos.x
    }

    pub fn get_pos_y(&self) -> f32 {
        self.player_pos.y
    }

    pub fn get_map_name(&self) -> String {
        MAPS[self.map_idx].name.to_string()
    }

    pub fn get_map_index(&self) -> usize {
        self.map_idx
    }

    /// Jumlah NPC di peta ini.
    fn npc_count(&self) -> usize {
        MAPS[self.map_idx].npcs.len()
    }

    /// Definisi NPC dengan posisi jadwal harian diterapkan (bila ada).
    fn npc_at(&self, i: usize) -> world::NpcDef {
        let mut npc = MAPS[self.map_idx].npcs[i];
        if let Some((_, x, y)) = self.npc_override.iter().find(|(idx, _, _)| *idx == i) {
            npc.x = *x;
            npc.y = *y;
        }
        npc
    }

    /// Jam dunia saat ini, mis. "08.30 · Pagi".
    pub fn get_clock(&self) -> String {
        clock::clock_text(self.day_frame)
    }

    /// Data peta mini untuk HUD: ubin, penanda, dan posisi pemain dalam satuan petak.
    pub fn get_minimap(&self) -> String {
        let def = &MAPS[self.map_idx];
        let tiles: Vec<u8> = def
            .grid
            .iter()
            .copied()
            .flatten()
            .map(|&tile| match tile {
                1 => 1,
                6 => 2,
                _ => 0,
            })
            .collect();
        let portals: Vec<[i32; 2]> = def
            .portals
            .iter()
            .map(|portal| [(portal.x + portal.w / 2) / 16, (portal.y + portal.h / 2) / 16])
            .collect();
        // Nama tujuan sejajar indeks `portals`, dipakai HUD untuk petunjuk arah.
        let portal_names: Vec<&str> = def
            .portals
            .iter()
            .map(|portal| MAPS[portal.target].name)
            .collect();
        let npcs: Vec<[i32; 2]> = (0..self.npc_count())
            .map(|i| {
                let npc = self.npc_at(i);
                [((npc.x + 8.0) / 16.0) as i32, ((npc.y + 8.0) / 16.0) as i32]
            })
            .collect();
        // Nama NPC sejajar indeks `npcs`, dipakai HUD untuk petunjuk tujuan.
        let npc_names: Vec<&str> = (0..self.npc_count()).map(|i| self.npc_at(i).name).collect();
        let chests: Vec<[i32; 2]> = def.chests.iter().map(|chest| [chest.x, chest.y]).collect();
        let enemies: Vec<[i32; 2]> = self
            .enemies
            .iter()
            .map(|enemy| [(enemy.pos.x / 16.0) as i32, (enemy.pos.y / 16.0) as i32])
            .collect();
        // Jejak vektor dari papan arus: setelah papan dibaca, minimap/HUD
        // menerima arah nyata menuju kolam rahasia lewat data ini.
        let clue = if self.map_idx == world::FOREST_CURRENT_MAP && self.forest_current > 0 {
            serde_json::json!({
                "x": world::FOREST_CURRENT_POND_X,
                "y": world::FOREST_CURRENT_POND_Y,
                "dx": world::FOREST_CURRENT_HINT.0,
                "dy": world::FOREST_CURRENT_HINT.1,
                "label": "Kolam arus",
            })
        } else {
            serde_json::Value::Null
        };
        serde_json::json!({
            "w": def.w, "h": def.h, "tiles": tiles,
            "px": ((self.player_pos.x + 8.0) / 16.0) as i32,
            "py": ((self.player_pos.y + 8.0) / 16.0) as i32,
            "portals": portals, "portalNames": portal_names, "npcs": npcs, "npcNames": npc_names, "chests": chests, "enemies": enemies,
            "clue": clue,
        })
        .to_string()
    }

    /// Pindahkan pemain ke peta tertentu (dipakai saat memuat progres tersimpan).
    pub fn set_map(&mut self, map_idx: usize, x: f32, y: f32) {
        if map_idx < MAPS.len() {
            self.load_map(map_idx, (x, y));
            self.render();
        }
    }

    /// Serialisasi progres panggung: flag cerita, musuh/pengawas yang sudah
    /// dikalahkan, dan posisi peti yang didorong. Disimpan bersama progres lain.
    pub fn get_stage_state(&self) -> String {
        let bits = |grid: &[Vec<bool>]| {
            grid.iter()
                .flatten()
                .map(|b| if *b { '1' } else { '0' })
                .collect::<String>()
        };
        let crates = self
            .crate_state
            .iter()
            .map(|items| {
                items
                    .iter()
                    .map(|c| format!("{},{}", c.0, c.1))
                    .collect::<Vec<_>>()
                    .join(";")
            })
            .collect::<Vec<_>>()
            .join("/");
        format!(
            "v1|f={}|e={}|t={}|c={}|coins={}|tonics={}|chart={}|report={}|sq={}|vg={}|fc={}",
            self.flags,
            bits(&self.cleared_enemies),
            bits(&self.cleared_trainers),
            crates, self.coins, self.tonics, u8::from(self.harbor_chart),
            u8::from(self.harbor_reported),
            self.side_quest,
            u8::from(self.vector_gate_solved),
            self.forest_current
        )
    }

    /// Pulihkan progres panggung dari string tersimpan. Panggil setelah set_map.
    pub fn restore_stage_state(&mut self, state: &str) {
        if state.is_empty() {
            return;
        }
        for part in state.split('|') {
            let Some((key, value)) = part.split_once('=') else {
                continue;
            };
            match key {
                "f" => {
                    if let Ok(flags) = value.parse::<u8>() {
                        self.flags = flags;
                    }
                }
                "e" => Self::apply_bits(&mut self.cleared_enemies, value),
                "t" => Self::apply_bits(&mut self.cleared_trainers, value),
                "coins" => self.coins = value.parse().unwrap_or(10),
                "tonics" => self.tonics = value.parse::<u8>().unwrap_or(1).min(9),
                "chart" => self.harbor_chart = value == "1",
                "report" => self.harbor_reported = value == "1",
                // Kunci tambahan v1; simpanan lama tanpa `sq` tetap 0.
                "sq" => self.side_quest = value.parse::<u8>().unwrap_or(0).min(world::SIDE_QUEST_DONE),
                // Kunci tambahan v1; simpanan lama tanpa `vg` = gerbang tertutup.
                "vg" => self.vector_gate_solved = value == "1",
                // Kunci tambahan v1; simpanan lama tanpa `fc` = jalur belum ditemukan.
                "fc" => self.forest_current = value.parse::<u8>().unwrap_or(0).min(2),
                "c" => {
                    if value.contains('/') {
                        for (i, group) in value.split('/').enumerate() {
                            if let Some(slot) = self.crate_state.get_mut(i) {
                                *slot = Self::parse_pairs(group);
                            }
                        }
                    } else {
                        self.crate_state[self.map_idx] = Self::parse_pairs(value);
                    }
                    self.crates = self.crate_state[self.map_idx].clone();
                    self.sanitize_crates();
                }
                _ => {}
            }
        }
        self.refresh_spawns();
    }

    fn apply_bits(target: &mut [Vec<bool>], bits: &str) {
        let mut chars = bits.chars();
        for map in target.iter_mut() {
            for slot in map.iter_mut() {
                *slot = matches!(chars.next(), Some('1'));
            }
        }
    }

    fn parse_pairs(value: &str) -> Vec<(i32, i32)> {
        value
            .split(';')
            .filter_map(|pair| {
                let (x, y) = pair.split_once(',')?;
                Some((x.parse().ok()?, y.parse().ok()?))
            })
            .collect()
    }

    pub fn get_quest_text(&self) -> String {
        if self.flags & world::FLAG_ENDING != 0 {
            "Selesai: Kristal Proyeksi telah ditemukan.".to_string()
        } else if self.flags & world::FLAG_KEY != 0 {
            "Buka gerbang timur hutan, lalu cari Kristal di Gua Proyeksi.".to_string()
        } else if self.flags & world::FLAG_QUEST != 0 {
            "Cari Kunci Danau di peti tua hutan selatan.".to_string()
        } else {
            "Bicaralah dengan Kakek Vektor di Kampung Vektor.".to_string()
        }
    }

    /// Baris dialog misi sampingan sesuai tahapnya; dipakai untuk tombol A.
    fn side_quest_lines(&self) -> &'static [&'static str] {
        match self.side_quest {
            world::SIDE_QUEST_ACTIVE => &[
                "Gema Karang masih mengaum di teluk tersegel.",
                "Gerbang teluk dibuka Juru Catat bila catatan ekspedisimu lengkap.",
            ],
            world::SIDE_QUEST_BOSS_DOWN => &[
                "Gema yang tenang itu kau bawa pulang!",
                "Tekan P untuk menyerahkannya dan menerima hadiah.",
            ],
            world::SIDE_QUEST_DONE => &["Teluk sudah bernyanyi dengan nada yang benar. Terima kasih, pengembara."],
            _ => &[
                "Gema di teluk tersegel terdengar seperti lonceng yang salah nada.",
                "Tenangkan Gema Karang di sana. Tekan P kalau kau menerima misi ini.",
            ],
        }
    }

    fn side_quest_objective(&self) -> &'static str {
        match self.side_quest {
            world::SIDE_QUEST_ACTIVE => "Buka gerbang teluk lewat Juru Catat, lalu kalahkan Gema Karang.",
            world::SIDE_QUEST_BOSS_DOWN => "Kembali ke Penjaga Mercusuar dan serahkan gema.",
            world::SIDE_QUEST_DONE => "Selesai. Teluk Titik kembali tenang.",
            _ => "Cari Penjaga Mercusuar di Pelabuhan Titik.",
        }
    }

    /// Status misi sampingan terstruktur untuk UI jurnal.
    pub fn get_side_quest_ui(&self) -> String {
        let state_name = match self.side_quest {
            world::SIDE_QUEST_ACTIVE => "active",
            world::SIDE_QUEST_BOSS_DOWN => "boss_down",
            world::SIDE_QUEST_DONE => "done",
            _ => "none",
        };
        serde_json::json!({
            "state": self.side_quest,
            "state_name": state_name,
            "title": "Gema yang Hilang",
            "objective": self.side_quest_objective(),
            "boss_active": self.enemies.iter().any(|enemy| enemy.quest),
            "gate_open": self.map_idx == world::SIDE_QUEST_MAP
                && self.is_gate_open(world::SIDE_QUEST_GATE),
            "reward_claimed": self.side_quest == world::SIDE_QUEST_DONE,
        })
        .to_string()
    }

    /// Muat progres bab dari peramban. Flag cerita hanya pernah bertambah
    /// (misi, kunci, relik, akhir), jadi nilai dari penyimpanan peramban
    /// digabung, bukan menimpa: stage_state yang lebih baru tidak boleh
    /// kehilangan progres hanya karena localStorage masih kosong atau lama.
    pub fn set_story_flags(&mut self, flags: u8) {
        self.flags |= flags;
        if self.map_idx >= 4 && self.flags & world::FLAG_QUEST == 0 {
            self.flags |= world::FLAG_QUEST;
        }
    }

    pub fn get_story_flags(&self) -> u8 {
        self.flags
    }

    pub fn get_item_text(&self) -> String {
        if self.flags & world::FLAG_KEY != 0 {
            "Kunci Danau".to_string()
        } else {
            String::new()
        }
    }

    pub fn get_dialogue_speaker(&self) -> String {
        self.dialogue
            .as_ref()
            .map(|d| d.speaker.to_string())
            .unwrap_or_default()
    }

    pub fn get_dialogue_text(&self) -> String {
        self.dialogue
            .as_ref()
            .map(|d| d.lines.get(d.line).copied().unwrap_or("").to_string())
            .unwrap_or_default()
    }

    pub fn get_near_name(&self) -> String {
        match self.nearest_target() {
            Some(Target::Npc(i)) => self.npc_at(i).name.to_string(),
            Some(Target::Sign(_)) => "Papan".to_string(),
            Some(Target::Chest(_)) => "Peti Tua".to_string(),
            None => String::new(),
        }
    }

    /// Petunjuk aksi jalur untuk HUD (kosong bila tidak relevan).
    pub fn get_path_hint(&self) -> String {
        match self.nearest_target() {
            Some(Target::Npc(i)) => {
                let action = self.npc_at(i).path_action;
                if action == world::PATH_NONE {
                    String::new()
                } else {
                    format!("P: {} ({})", path_name(action), path_actor(action))
                }
            }
            Some(Target::Sign(i)) => {
                let sign = &MAPS[self.map_idx].signs[i];
                if (sign.x, sign.y) == (world::VECTOR_GATE_SIGN_X, world::VECTOR_GATE_SIGN_Y) {
                    "Menu → Jurnal: Gerbang Vektor".to_string()
                } else if self.map_idx == world::FOREST_CURRENT_MAP
                    && (sign.x, sign.y) == (world::FOREST_CURRENT_SIGN_X, world::FOREST_CURRENT_SIGN_Y)
                    && self.forest_current > 0
                {
                    format!("Jejak arus: {}", self.forest_hint_text())
                } else {
                    String::new()
                }
            }
            _ => String::new(),
        }
    }

    pub fn is_ending(&self) -> bool {
        self.flags & world::FLAG_ENDING != 0
    }

    pub fn is_gate_open(&self, id: u8) -> bool {
        MAPS[self.map_idx]
            .gates
            .iter()
            .any(|g| g.id == id && self.gate_open(g))
    }

    pub fn get_hp(&self) -> i32 {
        self.hp
    }

    pub fn get_stamina(&self) -> f32 {
        self.stamina
    }

    pub fn get_enemy_count(&self) -> usize {
        self.enemies.len()
    }

    /// Jumlah satwa liar ambient aktif (untuk QA/debug).
    pub fn get_critter_count(&self) -> usize {
        self.critters.len()
    }

    /// Hash deterministik dari frame, peta, dan salt untuk sebaran acak
    /// tanpa dependensi RNG tambahan di WASM.
    fn spawn_hash(&self, salt: u32) -> u32 {
        let mut n = (self.frame)
            .wrapping_mul(0x9E37_79B1)
            ^ salt.wrapping_mul(0x85EB_CA6B)
            ^ (self.map_idx as u32);
        n ^= n >> 15;
        n = n.wrapping_mul(0x2C1B_3C6D);
        n ^ (n >> 12)
    }

    /// Munculkan satu musuh acak di wilayah liar (bukan kampung atau kota).
    /// Dipanggil halaman game secara berkala; true bila ada musuh baru.
    pub fn spawn_random_enemy(&mut self) -> bool {
        if !matches!(self.map_idx, 1..=5) || self.battle.is_some() {
            return false;
        }
        if self.enemies.iter().filter(|enemy| enemy.dynamic).count() >= DYNAMIC_ENEMY_CAP {
            return false;
        }
        let (kind, hp, speed) = match self.map_idx {
            1 => (0, 40, 0.25),
            2 => (1, 45, 0.25),
            3 => (2, 50, 0.2),
            4 => (if self.frame % 2 == 0 { 1 } else { 2 }, 50, 0.25),
            _ => (4, 120, 0.4),
        };
        let def = &MAPS[self.map_idx];
        for salt in 1..=32u32 {
            let n = self.spawn_hash(salt);
            let tx = (n % def.w as u32) as i32;
            let ty = ((n / 7) % def.h as u32) as i32;
            let cx = tx as f32 * 16.0 + 8.0;
            let cy = ty as f32 * 16.0 + 8.0;
            if def.solid_at(tx, ty) {
                continue;
            }
            let far = |x: f32, y: f32, r: f32| {
                let (dx, dy) = (x - cx, y - cy);
                dx * dx + dy * dy >= r * r
            };
            // Jangan muncul dekat pemain, entitas lain, atau portal.
            if !far(self.player_pos.x, self.player_pos.y, 120.0)
                || self.enemies.iter().any(|enemy| !far(enemy.pos.x, enemy.pos.y, 32.0))
                || self.trainers.iter().any(|t| !far(t.pos.x, t.pos.y, 32.0))
                || (0..self.npc_count()).any(|i| {
                    let npc = self.npc_at(i);
                    !far(npc.x, npc.y, 32.0)
                })
            {
                continue;
            }
            if def.portals.iter().any(|p| {
                tx >= p.x / 16 - 2
                    && tx <= (p.x + p.w) / 16 + 2
                    && ty >= p.y / 16 - 2
                    && ty <= (p.y + p.h) / 16 + 2
            }) {
                continue;
            }
            self.enemies.push(Enemy {
                id: usize::MAX,
                pos: Vec2::new(cx, cy),
                hp,
                max_hp: hp,
                state: EnemyState::Chase,
                timer: 0,
                speed,
                kind,
                quest: false,
                dynamic: true,
            });
            return true;
        }
        false
    }

    pub fn is_battle(&self) -> bool {
        self.battle.is_some()
    }

    pub fn set_timing_assist(&mut self, enabled: bool) {
        self.timing_assist = enabled;
    }

    pub fn set_talisman(&mut self, index: u8) -> bool {
        if index > 3 || self.battle.is_some() { return false; }
        self.talisman = index;
        true
    }

    /// Ganti satu slot perlengkapan per anggota, hanya di luar pertarungan.
    pub fn set_equipment(&mut self, ally: usize, item: usize) -> bool {
        if self.battle.is_some() || ally >= self.equipment.len() || item >= party::EQUIPMENT.len() {
            return false;
        }
        self.equipment[ally] = item;
        true
    }

    pub fn get_supplies(&self) -> String {
        let near = self.get_near_name();
        serde_json::json!({
            "coins": self.coins, "tonics": self.tonics,
            "merchant": near == "Pedagang Titik",
            "captain": near == "Kapten Perahu",
            "chart": self.harbor_chart,
            "cleared": self.cleared_enemies[7][0],
            "reported": self.harbor_reported,
        }).to_string()
    }

    pub fn buy_tonic(&mut self) -> bool {
        if self.battle.is_some() || self.get_near_name() != "Pedagang Titik"
            || self.coins < 5 || self.tonics >= 9 {
            return false;
        }
        self.coins -= 5;
        self.tonics += 1;
        true
    }

    pub fn use_tonic(&mut self) -> bool {
        if self.battle.is_some() || self.tonics == 0 {
            return false;
        }
        let Some(index) = self.injured_ally() else { return false };
        self.tonics -= 1;
        let ally = &mut self.allies[index];
        ally.hp = (ally.hp + 20).min(ally.max_hp);
        self.hp = self.allies[0].hp;
        true
    }

    pub fn solve_harbor_chart(&mut self, answer: i32) -> bool {
        if self.battle.is_some() || self.harbor_chart || self.get_near_name() != "Kapten Perahu"
            || answer != Vec2::new(3.0, -1.0).dot(Vec2::new(2.0, 4.0)) as i32 {
            return false;
        }
        self.harbor_chart = true;
        self.refresh_spawns();
        self.encounter_cd = 120;
        true
    }

    pub fn report_harbor_quest(&mut self) -> bool {
        if self.battle.is_some() || self.harbor_reported || !self.cleared_enemies[7][0]
            || self.get_near_name() != "Kapten Perahu" {
            return false;
        }
        self.harbor_reported = true;
        self.coins = self.coins.saturating_add(30);
        true
    }

    /// Pemain berdiri di jangkauan papan juru ukur gerbang vektor.
    fn near_vector_sign(&self) -> bool {
        matches!(
            self.nearest_target(),
            Some(Target::Sign(i))
                if (MAPS[self.map_idx].signs[i].x, MAPS[self.map_idx].signs[i].y)
                    == (world::VECTOR_GATE_SIGN_X, world::VECTOR_GATE_SIGN_Y)
        )
    }

    /// Keadaan teka-teki gerbang vektor untuk Jurnal (JSON terstruktur).
    pub fn get_vector_gate(&self) -> String {
        serde_json::json!({
            "near": self.near_vector_sign(),
            "solved": self.vector_gate_solved,
            "gate_open": self.map_idx == world::VECTOR_GATE_MAP
                && self.is_gate_open(world::VECTOR_GATE),
            "terms": world::VECTOR_TERMS,
        })
        .to_string()
    }

    /// Cocokkan resultan arus. Hanya dari dekat papan dan hanya sekali.
    pub fn solve_vector_gate(&mut self, x: i32, y: i32) -> bool {
        if self.battle.is_some() || self.vector_gate_solved || !self.near_vector_sign() {
            return false;
        }
        let sum = world::VECTOR_TERMS
            .iter()
            .fold((0, 0), |(ax, ay), (bx, by)| (ax + bx, ay + by));
        if (x, y) != sum {
            return false;
        }
        self.vector_gate_solved = true;
        true
    }

    /// Pemain berdiri di jangkauan Penjaga Arus di kolam rahasia.
    fn near_forest_guard(&self) -> bool {
        self.map_idx == world::FOREST_CURRENT_MAP
            && matches!(
                self.nearest_target(),
                Some(Target::Npc(i))
                    if (self.npc_at(i).x, self.npc_at(i).y)
                        == (world::FOREST_CURRENT_NPC_X, world::FOREST_CURRENT_NPC_Y)
            )
    }

    /// Jumlah arus yang sedang dipilih (0,0 bila belum ada).
    fn selected_current_sum(&self) -> (i32, i32) {
        world::FOREST_CURRENTS
            .iter()
            .enumerate()
            .filter(|(i, _)| self.forest_pick & (1u8 << *i) != 0)
            .fold((0, 0), |(ax, ay), (_, current)| (ax + current.0, ay + current.1))
    }

    /// Arah papan dalam kata: "3 petak timur, 2 petak utara".
    fn forest_hint_text(&self) -> String {
        let (dx, dy) = world::FOREST_CURRENT_HINT;
        let mut parts = Vec::new();
        if dx != 0 {
            parts.push(format!("{} petak {}", dx.abs(), if dx > 0 { "timur" } else { "barat" }));
        }
        if dy != 0 {
            parts.push(format!("{} petak {}", dy.abs(), if dy > 0 { "selatan" } else { "utara" }));
        }
        parts.join(", ")
    }

    /// Keadaan jalur arus untuk HUD/Jurnal: arus terpilih, pratinjau petak
    /// tujuan, dan status hadiah.
    pub fn get_forest_current(&self) -> String {
        let (dx, dy) = self.selected_current_sum();
        serde_json::json!({
            "near": self.near_forest_guard(),
            "stage": self.forest_current,
            "solved": self.forest_current >= 2,
            "selected": self.forest_pick,
            "currents": world::FOREST_CURRENTS,
            "target": [world::FOREST_CURRENT_TARGET.0, world::FOREST_CURRENT_TARGET.1],
            "preview": [
                world::FOREST_CURRENT_POND_X + dx,
                world::FOREST_CURRENT_POND_Y + dy
            ],
            "reward": world::FOREST_CURRENT_COINS,
        })
        .to_string()
    }

    /// Pilih/lepas satu arus (indeks FOREST_CURRENTS), maksimal dua.
    pub fn toggle_forest_current(&mut self, index: usize) -> bool {
        if self.forest_current != 1 || index >= world::FOREST_CURRENTS.len() {
            return false;
        }
        let bit = 1u8 << index;
        if self.forest_pick & bit != 0 {
            self.forest_pick &= !bit;
            return true;
        }
        if self.forest_pick.count_ones() >= 2 {
            return false;
        }
        self.forest_pick |= bit;
        true
    }

    /// Coba jumlah dua arus terpilih. Salah boleh diulang gratis; hadiah
    /// hanya diberikan sekali saat jumlahnya tepat.
    pub fn try_forest_current(&mut self) -> bool {
        if self.forest_current != 1 || self.forest_pick.count_ones() != 2 {
            return false;
        }
        let sum = self.selected_current_sum();
        self.forest_pick = 0;
        if sum != world::FOREST_CURRENT_TARGET {
            return false;
        }
        self.forest_current = 2;
        self.coins = self.coins.saturating_add(world::FOREST_CURRENT_COINS);
        true
    }

    /// Teks aksi jalur P: bergilir memilih arus, lalu mencoba saat dua
    /// terpilih. Jawaban salah tidak mengubah tahap sehingga bisa diulang.
    fn forest_current_action_text(&mut self) -> &'static str {
        if self.forest_current == 0 {
            return "Penjaga Arus: baca dulu patok arus di jalur utama; timur menambah X, utara menambah Y.";
        }
        if self.forest_current >= 2 {
            return "Penjaga Arus: kolam sudah tenang. Hadiahmu sudah kau bawa.";
        }
        let index = (self.forest_cursor % 3) as usize;
        self.forest_cursor = self.forest_cursor.wrapping_add(1);
        self.toggle_forest_current(index);
        if self.forest_pick.count_ones() == 2 {
            let pair = self.forest_pick;
            self.try_forest_current();
            match pair {
                0b110 => world::FOREST_CURRENT_TRY_TEXTS[0],
                0b101 => world::FOREST_CURRENT_TRY_TEXTS[1],
                _ => world::FOREST_CURRENT_TRY_TEXTS[2],
            }
        } else {
            "Penjaga Arus: satu arus dipilih. Tekan P lagi untuk memilih arus kedua."
        }
    }

    pub fn get_equipment_ui(&self) -> String {
        serde_json::json!({"items": party::EQUIPMENT, "equipped": self.equipment}).to_string()
    }

    /// Statistik efektif tiap anggota (sudah termasuk perlengkapan) untuk halaman Status.
    pub fn get_party_status(&self) -> String {
        let allies: Vec<_> = (0..party::PARTY.len())
            .map(|i| {
                let ally = &self.allies[i];
                serde_json::json!({
                    "ally": i,
                    "name": party::PARTY[i].name,
                    "role": party::PARTY[i].role,
                    "hp": ally.hp,
                    "max_hp": ally.max_hp,
                    "atk": self.attack_stat(i),
                    "def": self.defense_stat(i),
                    "speed": ally.speed,
                    "equipment": party::EQUIPMENT[self.equipment[i]].name,
                    "downed": ally.downed,
                })
            })
            .collect();
        serde_json::json!({"allies": allies}).to_string()
    }

    fn attack_stat(&self, ally: usize) -> i32 {
        self.allies[ally].atk + party::EQUIPMENT[self.equipment[ally]].atk
    }

    fn defense_stat(&self, ally: usize) -> i32 {
        self.allies[ally].def + party::EQUIPMENT[self.equipment[ally]].def
    }

    /// Skill yang tersedia bagi satu anggota: job utama + job sekunder.
    fn skills_for(&self, ally: usize) -> Vec<party::SkillDef> {
        let secondary = match self.secondary_jobs.get(ally).copied().unwrap_or(NO_JOB) {
            NO_JOB => None,
            job => Some(job as usize),
        };
        let mut skills = party::skills_with_secondary(ally, secondary);
        if let Some(progress) = self.job_progress.get(ally) {
            let base = party::base_job(ally);
            for skill in &mut skills {
                let owner = if party::JOBS[base].skills.iter().any(|base_skill| base_skill.name == skill.name) {
                    base
                } else {
                    secondary.unwrap_or(base)
                };
                if skill.power > 0 {
                    skill.power += i32::from(job_level(progress[owner]) - 1);
                }
            }
            if progress[base] >= MAX_JOB_JP {
                let mut mastery = party::MASTERY_SKILLS[base];
                mastery.power += i32::from(job_level(progress[base]) - 1);
                skills.push(mastery);
            }
            for job in std::iter::once(base).chain(secondary) {
                let mask = self.job_learned[ally][job];
                for (index, entry) in party::tree(job).iter().enumerate() {
                    if mask & (1 << index) == 0
                        || skills.iter().any(|skill| skill.name == entry.skill.name)
                    {
                        continue;
                    }
                    let mut skill = entry.skill;
                    if skill.power > 0 {
                        skill.power += i32::from(job_level(progress[job]) - 1);
                    }
                    skills.push(skill);
                }
            }
        }
        skills
    }

    /// Pasang job sekunder. Ditolak saat bertarung atau bila sama dengan job utama.
    pub fn set_secondary_job(&mut self, ally: usize, job: u8) -> bool {
        if ally >= self.secondary_jobs.len()
            || job as usize >= party::JOBS.len()
            || self.battle.is_some()
            || job as usize == party::base_job(ally)
        {
            return false;
        }
        self.secondary_jobs[ally] = job;
        true
    }

    pub fn clear_secondary_job(&mut self, ally: usize) -> bool {
        if ally >= self.secondary_jobs.len() || self.battle.is_some() {
            return false;
        }
        self.secondary_jobs[ally] = NO_JOB;
        true
    }

    /// Apakah `job` sedang terpasang untuk `ally` (utama atau sekunder).
    fn owns_job(&self, ally: usize, job: usize) -> bool {
        ally < party::PARTY.len()
            && job < party::JOBS.len()
            && (job == party::base_job(ally)
                || self.secondary_jobs.get(ally).copied() == Some(job as u8))
    }

    fn learned_mask(&self, ally: usize, job: usize) -> u32 {
        self.job_learned.get(ally).and_then(|row| row.get(job)).copied().unwrap_or(0)
    }

    /// Pelajari satu skill pohon job. JP tidak dikurangi; JP terpakai
    /// diturunkan dari bitmask yang sudah dipelajari sehingga tidak ada
    /// pembayaran ganda. Ditolak saat bertarung, untuk job yang tidak
    /// terpasang, tanpa prasyarat, atau bila sisa JP kurang.
    pub fn learn_job_skill(&mut self, ally: usize, job: usize, index: usize) -> bool {
        if self.battle.is_some() || !self.owns_job(ally, job) {
            return false;
        }
        let Some(entry) = party::tree(job).get(index) else { return false };
        let mask = self.job_learned[ally][job];
        if mask & (1 << index) != 0 {
            return false;
        }
        if let Some(req) = entry.requires {
            if mask & (1 << req) == 0 {
                return false;
            }
        }
        let available = self.job_progress[ally][job].saturating_sub(party::spent_jp(job, mask));
        if available < entry.jp_cost {
            return false;
        }
        self.job_learned[ally][job] |= 1 << index;
        true
    }

    pub fn get_job_progress(&self) -> String {
        serde_json::json!({
            "v": JOB_SAVE_VERSION,
            "jp": self.job_progress,
            "learned": self.job_learned,
        })
        .to_string()
    }

    pub fn restore_job_progress(&mut self, raw: &str) -> bool {
        if self.battle.is_some() {
            return false;
        }
        let (progress, learned) = if raw.is_empty() {
            (JobProgress::default(), JobLearned::default())
        } else if let Ok(progress) = serde_json::from_str::<JobProgress>(raw) {
            // Simpanan v1: array JP lama, tanpa skill pohon yang dipelajari.
            (progress, JobLearned::default())
        } else {
            let Ok(save) = serde_json::from_str::<JobSaveV2>(raw) else { return false };
            if save.v != JOB_SAVE_VERSION {
                return false;
            }
            (save.jp, save.learned)
        };
        if progress.iter().flatten().any(|&jp| jp > MAX_JOB_JP) {
            return false;
        }
        for (ally, row) in learned.iter().enumerate() {
            for (job, &mask) in row.iter().enumerate() {
                if !party::valid_learned(job, mask)
                    || party::spent_jp(job, mask) > progress[ally][job]
                {
                    return false;
                }
            }
        }
        self.job_progress = progress;
        self.job_learned = learned;
        true
    }

    /// Pohon skill terstruktur untuk menu: hanya job yang terpasang, lengkap
    /// dengan biaya, prasyarat, dan alasan ketersediaan (aturan dari Rust).
    pub fn get_skill_tree_ui(&self) -> String {
        let allies: Vec<_> = (0..party::PARTY.len())
            .map(|ally| {
                let base = party::base_job(ally);
                let secondary = self.secondary_jobs[ally];
                let jobs: Vec<_> = std::iter::once(base)
                    .chain((secondary != NO_JOB).then_some(secondary as usize))
                    .map(|job| {
                        let mask = self.learned_mask(ally, job);
                        let jp = self.job_progress[ally][job];
                        let spent = party::spent_jp(job, mask);
                        let skills: Vec<_> = party::tree(job)
                            .iter()
                            .enumerate()
                            .map(|(index, entry)| {
                                let learned = mask & (1 << index) != 0;
                                let prerequisite = entry
                                    .requires
                                    .map(|req| mask & (1 << req) != 0)
                                    .unwrap_or(true);
                                let affordable = jp.saturating_sub(spent) >= entry.jp_cost;
                                let reason = if learned {
                                    "learned"
                                } else if !prerequisite {
                                    "requires"
                                } else if !affordable {
                                    "jp"
                                } else {
                                    "ok"
                                };
                                serde_json::json!({
                                    "index": index,
                                    "name": entry.skill.name,
                                    "cost": entry.jp_cost,
                                    "requires": entry.requires
                                        .map(|req| party::tree(job)[req as usize].skill.name),
                                    "learned": learned,
                                    "available": reason == "ok",
                                    "reason": reason,
                                })
                            })
                            .collect();
                        serde_json::json!({
                            "job": job,
                            "name": party::JOBS[job].name,
                            "role": if job == base { "primary" } else { "secondary" },
                            "jp": jp,
                            "spent": spent,
                            "available_jp": jp.saturating_sub(spent),
                            "skills": skills,
                        })
                    })
                    .collect();
                serde_json::json!({
                    "ally": ally,
                    "name": party::PARTY[ally].name,
                    "jobs": jobs,
                })
            })
            .collect();
        serde_json::json!({"max_jp": MAX_JOB_JP, "allies": allies}).to_string()
    }

    /// Status job seluruh regu untuk menu peramban (JSON).
    pub fn get_job_ui(&self) -> String {
        let allies: Vec<_> = (0..party::PARTY.len())
            .map(|i| {
                let secondary = self.secondary_jobs[i];
                let base = party::base_job(i);
                let progress = |job: usize| {
                    let jp = self.job_progress[i][job];
                    serde_json::json!({"jp": jp, "level": job_level(jp)})
                };
                serde_json::json!({
                    "ally": i,
                    "name": party::PARTY[i].name,
                    "base": party::JOBS[base].name,
                    "secondary": if secondary == NO_JOB {
                        serde_json::Value::Null
                    } else {
                        serde_json::json!(party::JOBS[secondary as usize].name)
                    },
                    "primary_progress": progress(base),
                    "secondary_progress": (secondary != NO_JOB).then(|| progress(secondary as usize)),
                    "skills": self.skills_for(i).iter().map(|s| s.name).collect::<Vec<_>>(),
                })
            })
            .collect();
        serde_json::json!({
            "jobs": party::JOBS.iter().map(|j| j.name).collect::<Vec<_>>(),
            "max_jp": MAX_JOB_JP,
            "allies": allies,
        })
        .to_string()
    }

    pub fn set_external_field_hud(&mut self, enabled: bool) {
        self.external_field_hud = enabled;
        if self.battle.is_none() {
            self.render();
        }
    }

    pub fn set_external_battle_hud(&mut self, enabled: bool) {
        self.external_battle_hud = enabled;
    }

    pub fn set_reduced_battle_motion(&mut self, enabled: bool) {
        self.reduced_battle_motion = enabled;
    }

    pub fn get_active_ally(&self) -> i32 {
        self.battle.as_ref().map_or(-1, |b| match b.phase {
            BattlePhase::EnemyWindup | BattlePhase::EnemyAnim => b.target as i32,
            BattlePhase::Menu | BattlePhase::PlayerPrep | BattlePhase::PlayerAnim => {
                match b.order.get(b.turn) {
                    Some(BattleActor::Ally(i)) => *i as i32,
                    _ => -1,
                }
            }
            _ => -1,
        })
    }

    pub fn get_ally_hp(&self, index: usize) -> i32 {
        self.allies.get(index).map_or(0, |a| a.hp)
    }

    pub fn get_ally_max_hp(&self, index: usize) -> i32 {
        self.allies.get(index).map_or(0, |a| a.max_hp)
    }

    pub fn get_battle_ui(&self) -> String {
        let Some(b) = self.battle.as_ref() else { return "null".into() };
        let phase = match b.phase {
            BattlePhase::Intro => "intro",
            BattlePhase::Menu => "menu",
            BattlePhase::PlayerPrep => "strike",
            BattlePhase::PlayerAnim => "player",
            BattlePhase::EnemyWindup => "enemy",
            BattlePhase::EnemyAnim => "resolve",
            BattlePhase::Broken => "broken",
            BattlePhase::Won => "won",
            BattlePhase::Lost => "lost",
        };
        let foe = foe_name(b.kind);
        let actor = self.get_active_ally();
        let mut preview = serde_json::Value::Null;
        let skills: Vec<_> = if b.phase == BattlePhase::Menu && actor >= 0 {
            let available = self.skills_for(actor as usize);
            if let Some(skill) = available.get(b.menu as usize) {
                let boost = i32::from(b.boost);
                preview = match skill.kind {
                    SkillKind::Attack | SkillKind::Heavy => {
                        let dmg = boosted(skill.power + self.attack_stat(actor as usize) / 2, boost);
                        serde_json::json!({"kind":"damage", "normal":b.broken_bonus(dmg), "precise":b.broken_bonus(dmg * 5 / 4)})
                    }
                    SkillKind::Heal => {
                        let target = self.injured_ally();
                        let amount = target.map_or(0, |i| boosted(skill.power, boost).min(self.allies[i].max_hp - self.allies[i].hp));
                        serde_json::json!({"kind":"heal", "target":target, "amount":amount})
                    }
                    SkillKind::Guard => {
                        let normal = self.incoming_damage(b, actor as usize);
                        serde_json::json!({"kind":"guard", "normal":normal, "guarded":(normal / 2).max(1)})
                    }
                };
            }
            available.iter().map(|s| {
                serde_json::json!({"name": s.name, "cost": s.cost, "status": s.status.map(party::StatusEffect::label)})
            }).collect()
        } else { Vec::new() };
        let order: Vec<_> = b.order.iter().skip(b.turn).filter_map(|actor| match actor {
            BattleActor::Ally(i) if !self.allies[*i].downed => Some(*i as i32),
            BattleActor::Enemy => Some(-1),
            _ => None,
        }).collect();
        let reward = if b.phase == BattlePhase::Won && b.remove_enemy {
            serde_json::json!({"coins": foe_coin_reward(b.kind), "jp": 2})
        } else {
            serde_json::Value::Null
        };
        serde_json::json!({"phase": phase, "actor": actor, "foe": foe, "reward": reward,
            "hp": b.enemy_hp.max(0), "max_hp": b.enemy_max, "ap": b.ap, "bp": b.bp,
            "boost": b.boost, "boost_fx": b.boost_fx, "break_gauge": b.break_gauge,
            "weak": b.weak, "revealed": b.revealed, "broken": b.break_recovery,
            "burn": b.burn, "poison": b.poison,
            "skills": skills, "preview": preview, "selected": b.menu, "order": order}).to_string()
    }

    pub fn select_battle_skill(&mut self, index: usize) -> bool {
        let Some(actor) = self.battle.as_ref().and_then(|b| match b.order.get(b.turn) {
            Some(BattleActor::Ally(i)) => Some(*i),
            _ => None,
        }) else {
            return false;
        };
        if index >= self.skills_for(actor).len() {
            return false;
        }
        let Some(b) = self.battle.as_mut() else { return false };
        if b.phase != BattlePhase::Menu {
            return false;
        }
        if b.menu as usize != index {
            b.menu = index as u8;
            b.message = "Pilih aksi.";
            self.sfx = 6;
        }
        true
    }

    pub fn adjust_battle_boost(&mut self, delta: i32) -> bool {
        let Some(b) = self.battle.as_mut() else { return false };
        if b.phase != BattlePhase::Menu || !b.adjust_boost(delta) { return false; }
        self.sfx = if delta > 0 { 9 } else { 6 };
        true
    }

    /// Ambil dan kosongkan kode efek suara terakhir (0 = tidak ada).
    pub fn take_sfx(&mut self) -> u8 {
        let code = self.sfx;
        self.sfx = 0;
        code
    }

    pub fn get_battle_text(&self) -> String {
        let Some(b) = self.battle.as_ref() else {
            return String::new();
        };
        if b.phase == BattlePhase::Menu {
            let Some(BattleActor::Ally(idx)) = b.order.get(b.turn).copied() else {
                return b.message.to_string();
            };
            let def = &party::PARTY[idx];
            let ally = &self.allies[idx];
            let skills = self.skills_for(idx);
            let selected = (b.menu as usize).min(skills.len().saturating_sub(1));
            let mut text = format!(
                "{} ({})  HP {}/{}  AP {}  BP {}\n",
                def.name, def.role, ally.hp, ally.max_hp, b.ap, b.bp
            );
            text.push_str(&format!(
                "Boost x{} · Break {}/{} · Lemah: {}{}\n",
                b.boost,
                b.break_gauge,
                BREAK_MAX,
                weakness_text(b.weak, b.revealed),
                if b.break_recovery { " · BREAK!" } else { "" }
            ));
            for (i, skill) in skills.iter().enumerate() {
                if i == selected {
                    text.push_str(&format!("[{} · {} AP] ", skill.name, skill.cost));
                } else {
                    text.push_str(&format!("{} ", skill.name));
                }
            }
            if skills[selected].kind == SkillKind::Heal {
                if let Some(target) = self.injured_ally() {
                    text.push_str(&format!("\nPulihkan {}", party::PARTY[target].name));
                }
            }
            if b.message != "Pilih aksi." {
                text.push_str(&format!("\n{}", b.message));
            }
            text
        } else if b.phase == BattlePhase::PlayerPrep {
            match b.strike_timing {
                Some(true) => "Timing tepat!".into(),
                Some(false) => "Timing meleset — serangan normal.".into(),
                None if self.strike_ready(b.timer) => "SEKARANG · Spasi / A!".into(),
                None => "Tekan Spasi sekali saat indikator berubah emas.".into(),
            }
        } else if b.phase == BattlePhase::EnemyWindup {
            let prompt = match b.reaction {
                Reaction::Dodge => "Elak siap!",
                Reaction::Parry => "Parry siap!",
                Reaction::Miss => "Terlalu cepat!",
                Reaction::Pending if b.timer <= self.parry_window() => "SEKARANG · P: Parry / Z/B: Elak",
                Reaction::Pending if b.timer <= self.dodge_window() => "Z/B: Elak sekarang · Tunggu kilat untuk P",
                Reaction::Pending => "Bersiap · Z: Elak / P: Parry",
            };
            if b.message == "Musuh menyerang!" {
                format!("Target: {}\n{}", party::PARTY[b.target].name, prompt)
            } else {
                format!("{}\nTarget: {}\n{}", b.message, party::PARTY[b.target].name, prompt)
            }
        } else {
            b.message.to_string()
        }
    }

    pub fn update(&mut self) {
        self.frame = self.frame.wrapping_add(1);

        let a = self.input_mask & BTN_A != 0;
        let a_pressed = a && !self.prev_a;
        self.prev_a = a;

        let b = self.input_mask & BTN_B != 0;
        let b_pressed = b && !self.prev_b;
        self.prev_b = b;

        let p = self.input_mask & BTN_P != 0;
        let p_pressed = p && !self.prev_p;
        self.prev_p = p;

        let left = self.input_mask & BTN_LEFT != 0;
        let left_pressed = left && !self.prev_left;
        self.prev_left = left;

        let right = self.input_mask & BTN_RIGHT != 0;
        let right_pressed = right && !self.prev_right;
        self.prev_right = right;

        let up = self.input_mask & BTN_UP != 0;
        let up_pressed = up && !self.prev_up;
        self.prev_up = up;

        let down = self.input_mask & BTN_DOWN != 0;
        let down_pressed = down && !self.prev_down;
        self.prev_down = down;

        if self.cutscene.is_some() {
            // Selama adegan berjalan semua input ditahan; satu tombol tidak
            // boleh memicu aksi lain (dialog, menu, gerak).
            self.update_cutscene();
            self.render();
            return;
        }

        if self.dialogue.is_some() {
            if a_pressed {
                self.advance_dialogue();
            }
            self.render();
            return;
        }

        if self.battle.is_some() {
            self.update_battle(
                a_pressed,
                b_pressed,
                p_pressed,
                left_pressed,
                right_pressed,
                up_pressed,
                down_pressed,
            );
            return;
        }

        // Dunia hidup: jam berjalan, jadwal NPC dan satwa liar diperbarui.
        self.tick_clock();
        self.sync_npc_schedule();
        self.update_wildlife();

        let mut input = Vec2::new(0.0, 0.0);
        if self.input_mask & BTN_UP != 0 {
            input.y -= 1.0;
        }
        if self.input_mask & BTN_DOWN != 0 {
            input.y += 1.0;
        }
        if self.input_mask & BTN_LEFT != 0 {
            input.x -= 1.0;
        }
        if self.input_mask & BTN_RIGHT != 0 {
            input.x += 1.0;
        }

        if input.norm() > 0.0 {
            self.player_dir = input.normalize();
        }

        let tile = self.tile_at(self.player_pos.x + 8.0, self.player_pos.y + 8.0);
        // Lari menguras stamina sedikit demi sedikit; mulai butuh cadangan,
        // melanjutkan boleh sampai habis.
        let wants_sprint = self.input_mask & BTN_SPRINT != 0 && input.norm() > 0.0;
        let sprinting = wants_sprint
            && if self.sprinting { self.stamina > 0.0 } else { self.stamina >= SPRINT_MIN };
        self.sprinting = sprinting;
        if sprinting {
            self.stamina = (self.stamina - SPRINT_DRAIN).max(0.0);
        }
        if tile == 2 {
            if input.norm() > 0.0 {
                let target = input.normalize().scale(if sprinting { 1.9 } else { 1.1 });
                self.player_vel = self.player_vel.add(target.sub(self.player_vel).scale(0.1));
            }
        } else {
            self.player_vel = input.normalize().scale(if sprinting { 1.5 } else { 0.9 });
        }

        if tile == 3 {
            let wind_force = Vec2::new(0.65, 0.0);
            self.player_vel = self.player_vel.add(wind_force);
        }

        let mut next = self.player_pos.add(self.player_vel);
        if self.hits_wall(next.x, self.player_pos.y)
            || !self.try_clear_crate(next.x, self.player_pos.y, self.player_vel.x, 0.0)
        {
            self.player_vel = self.player_vel.slide_along_wall(Vec2::new(1.0, 0.0));
            next.x = self.player_pos.x;
        }
        if self.hits_wall(next.x, next.y)
            || !self.try_clear_crate(next.x, next.y, 0.0, self.player_vel.y)
        {
            self.player_vel = self.player_vel.slide_along_wall(Vec2::new(0.0, 1.0));
            next.y = self.player_pos.y;
        }
        self.player_pos = next;
        self.moving = self.player_vel.norm() > 0.25;

        if self.push_lock > 0 {
            self.push_lock -= 1;
        }

        if self.portal_lock > 0 {
            self.portal_lock -= 1;
        }

        if self.portal_lock == 0 {
            let cx = self.player_pos.x + 8.0;
            let cy = self.player_pos.y + 8.0;
            let mut teleport = None;
            for p in MAPS[self.map_idx].portals {
                if cx >= p.x as f32
                    && cx < (p.x + p.w) as f32
                    && cy >= p.y as f32
                    && cy < (p.y + p.h) as f32
                {
                    teleport = Some((p.target, p.spawn));
                    break;
                }
            }
            if let Some((target, spawn)) = teleport {
                self.sfx = 8;
                self.load_map(target, spawn);
                self.render();
                return;
            }
        }

        if a_pressed {
            match self.nearest_target() {
                Some(Target::Npc(i)) => {
                    let npc = &MAPS[self.map_idx].npcs[i];
                    if self.map_idx == 0
                        && npc.name == "Kakek Vektor"
                        && self.flags & (world::FLAG_QUEST | world::FLAG_CUTSCENE_EAST) == 0
                    {
                        self.begin_east_crystal_cutscene();
                        self.render();
                        return;
                    }
                    let lines = if npc.path_action == world::PATH_SIDEQUEST {
                        self.side_quest_lines()
                    } else if npc.set_flag != 0 && self.flags & npc.set_flag != 0 {
                        npc.repeat_lines
                    } else {
                        npc.lines
                    };
                    if !lines.is_empty() {
                        self.dialogue = Some(Dialogue {
                            speaker: npc.name,
                            lines: lines.to_vec(),
                            line: 0,
                            set_flag: npc.set_flag,
                        });
                    }
                }
                Some(Target::Sign(i)) => {
                    let sign = &MAPS[self.map_idx].signs[i];
                    // Membaca papan arus membuka jejak vektor di HUD/minimap.
                    if self.map_idx == world::FOREST_CURRENT_MAP
                        && (sign.x, sign.y) == (world::FOREST_CURRENT_SIGN_X, world::FOREST_CURRENT_SIGN_Y)
                    {
                        self.forest_current = self.forest_current.max(1);
                    }
                    self.dialogue = Some(Dialogue {
                        speaker: "Papan",
                        lines: vec![sign.text],
                        line: 0,
                        set_flag: 0,
                    });
                }
                Some(Target::Chest(i)) => {
                    let chest = &MAPS[self.map_idx].chests[i];
                    let text = if self.flags & chest.flag != 0 {
                        "Peti tua itu sudah kosong."
                    } else {
                        self.flags |= chest.flag;
                        chest.text
                    };
                    self.dialogue = Some(Dialogue {
                        speaker: "Peti Tua",
                        lines: vec![text],
                        line: 0,
                        set_flag: 0,
                    });
                }
                None => {}
            }
        }

        let used_path = p_pressed && self.try_path_action();
        self.update_combat(b_pressed, p_pressed && !used_path);

        if self.encounter_cd > 0 {
            self.encounter_cd -= 1;
        }

        let mut any_spotted = false;
        let mut seen_trainer: Option<usize> = None;
        let trainer_los: Vec<bool> = self
            .trainers
            .iter()
            .map(|t| {
                self.sight_clear(
                    t.pos.x + 8.0,
                    t.pos.y + 8.0,
                    self.player_pos.x + 8.0,
                    self.player_pos.y + 8.0,
                )
            })
            .collect();
        for (i, t) in self.trainers.iter_mut().enumerate() {
            if t.pause > 0 {
                t.pause -= 1;
                if t.pause == 0 {
                    t.to_p2 = !t.to_p2;
                }
            } else {
                let target = if t.to_p2 { t.p2 } else { t.p1 };
                let delta = target.sub(t.pos);
                if delta.norm() < 2.0 {
                    // Berhenti sebentar dan berbalik, seperti karakter hidup.
                    t.pause = 36;
                } else {
                    let dir = delta.normalize();
                    t.dir = dir;
                    t.pos = t.pos.add(dir.scale(t.speed));
                }
            }

            t.spotted = trainer_can_see(t.pos, t.dir, self.player_pos, 72.0, 60.0) && trainer_los[i];
            if t.spotted {
                any_spotted = true;
                let dx = t.pos.x - self.player_pos.x;
                let dy = t.pos.y - self.player_pos.y;
                if (dx * dx + dy * dy).sqrt() < 40.0 && seen_trainer.is_none() {
                    seen_trainer = Some(i);
                }
            }
        }
        self.spotted = any_spotted;

        if let Some(i) = seen_trainer {
            if self.battle.is_none() && self.encounter_cd == 0 && self.invuln == 0 {
                self.start_trainer_battle(i);
            }
        }

        self.update_camera();
        self.render();
    }

    fn load_map(&mut self, idx: usize, spawn: (f32, f32)) {
        self.map_idx = idx;
        self.player_pos = Vec2::new(spawn.0, spawn.1);
        self.player_vel = Vec2::new(0.0, 0.0);
        // Sesuaikan lapisan dunia dengan ukuran peta, lalu snap kamera ke
        // target supaya transisi peta tidak memperlihatkan geseran lama.
        let def = &MAPS[idx];
        let (pw, ph) = (def.px_w(), def.px_h());
        if self.world_stride != pw || self.world_height != ph || self.world_buf.len() != pw * ph * SCALE * SCALE * 4 {
            self.world_stride = pw;
            self.world_height = ph;
            self.world_buf = vec![0; pw * ph * SCALE * SCALE * 4];
        }
        let (tx, ty) = Self::camera_target(def, &self.player_pos);
        self.cam_x = tx;
        self.cam_y = ty;
        self.portal_lock = 24;
        self.dialogue = None;
        self.battle = None;
        self.pending_battle = None;
        self.push_lock = 0;
        self.crates = self.crate_state[idx].clone();
        self.sanitize_crates();
        self.npc_override.clear();
        self.critters.clear();
        self.sync_npc_schedule();
        self.refresh_spawns();
    }

    /// Posisi kamera ideal agar pemain tetap di tengah layar, dibatasi peta.
    fn camera_target(def: &world::MapDef, pos: &Vec2) -> (f32, f32) {
        let max_x = def.px_w().saturating_sub(WIDTH) as f32;
        let max_y = def.px_h().saturating_sub(HEIGHT) as f32;
        let tx = (pos.x + 8.0 - WIDTH as f32 / 2.0).clamp(0.0, max_x);
        let ty = (pos.y + 8.0 - HEIGHT as f32 / 2.0).clamp(0.0, max_y);
        (tx, ty)
    }

    /// Rentang petak yang masuk jendela kamera (sudah dibatasi ukuran peta).
    fn visible_tile_range(def: &world::MapDef, cam_x: f32, cam_y: f32) -> (usize, usize, usize, usize) {
        let cx = cam_x.floor().max(0.0) as usize;
        let cy = cam_y.floor().max(0.0) as usize;
        let tx0 = (cx / 16).min(def.w);
        let ty0 = (cy / 16).min(def.h);
        let tx1 = ((cx + WIDTH + 15) / 16 + 1).min(def.w);
        let ty1 = ((cy + HEIGHT + 15) / 16 + 1).min(def.h);
        (tx0, ty0, tx1, ty1)
    }

    /// Kamera mengikuti pemain dengan gerak halus; snap saat hampir pas.
    fn update_camera(&mut self) {
        let def = &MAPS[self.map_idx];
        let (tx, ty) = Self::camera_target(def, &self.player_pos);
        self.cam_x += (tx - self.cam_x) * 0.18;
        self.cam_y += (ty - self.cam_y) * 0.18;
        if (tx - self.cam_x).abs() < 0.4 {
            self.cam_x = tx;
        }
        if (ty - self.cam_y).abs() < 0.4 {
            self.cam_y = ty;
        }
    }

    /// Salin jendela pandang dari lapisan dunia ke buffer layar.
    /// Lapisan dunia dan layar sama-sama diperbesar SCALE; kamera tetap
    /// bergerak dalam koordinat logis.
    fn blit_camera_view(&mut self) {
        self.buffer.fill(0);
        if self.world_stride == 0 || self.world_buf.is_empty() {
            return;
        }
        let stride = self.world_stride * SCALE;
        let height = self.world_height * SCALE;
        let cx = (self.cam_x.floor() as usize).min(self.world_stride.saturating_sub(WIDTH)) * SCALE;
        let cy = (self.cam_y.floor() as usize).min(self.world_height.saturating_sub(HEIGHT)) * SCALE;
        for yy in 0..SCREEN_H {
            let sy = cy + yy;
            if sy >= height || cx + SCREEN_W > stride {
                break;
            }
            let src = (sy * stride + cx) * 4;
            let dst = yy * SCREEN_W * 4;
            let n = SCREEN_W * 4;
            if src + n <= self.world_buf.len() {
                self.buffer[dst..dst + n].copy_from_slice(&self.world_buf[src..src + n]);
            }
        }
    }

    /// Buat ulang musuh dan pengawas dari definisi peta, melewati yang sudah dikalahkan.
    fn refresh_spawns(&mut self) {
        let idx = self.map_idx;
        self.enemies = self.spawn_enemies();
        self.trainers = MAPS[idx]
            .trainers
            .iter()
            .enumerate()
            .filter(|(i, _)| !self.cleared_trainers[idx][*i])
            .map(|(i, t)| Trainer {
                id: i,
                pos: Vec2::new(t.p1.0, t.p1.1),
                dir: Vec2::new(1.0, 0.0),
                spotted: false,
                p1: Vec2::new(t.p1.0, t.p1.1),
                p2: Vec2::new(t.p2.0, t.p2.1),
                to_p2: true,
                speed: t.speed,
                pause: 0,
            })
            .collect();
    }

    /// Aksi jalur (tombol P) pada NPC terdekat. Mengembalikan true bila dipakai.
    fn try_path_action(&mut self) -> bool {
        let Some(Target::Npc(i)) = self.nearest_target() else {
            return false;
        };
        let npc = self.npc_at(i);
        if npc.path_action == world::PATH_NONE {
            return false;
        }
        let mut text = npc.path_text;
        match npc.path_action {
            world::PATH_HEAL | world::PATH_REST => {
                self.hp = self.max_hp;
                self.stamina = 100.0;
                for ally in &mut self.allies {
                    ally.hp = ally.max_hp;
                    ally.downed = false;
                }
            }
            world::PATH_STEAL => self.flags |= world::FLAG_KEY,
            world::PATH_REPORT => {
                if self.flags & (world::FLAG_QUEST | world::FLAG_KEY | world::FLAG_RELIC | world::FLAG_TOKEN)
                    == world::FLAG_QUEST | world::FLAG_KEY | world::FLAG_RELIC | world::FLAG_TOKEN
                {
                    self.flags |= world::FLAG_BLESSING;
                }
            }
            world::PATH_SIDEQUEST => {
                text = match self.side_quest {
                    world::SIDE_QUEST_NONE => {
                        self.side_quest = world::SIDE_QUEST_ACTIVE;
                        self.refresh_spawns();
                        "Misi diterima: Gema yang Hilang. Gema Karang kini menunggu di teluk tersegel."
                    }
                    world::SIDE_QUEST_ACTIVE => {
                        "Gema Karang masih mengaum di teluk tersegel. Gerbangnya dibuka Juru Catat."
                    }
                    world::SIDE_QUEST_BOSS_DOWN => {
                        self.side_quest = world::SIDE_QUEST_DONE;
                        self.coins = self.coins.saturating_add(world::SIDE_QUEST_COINS);
                        self.tonics = (self.tonics + world::SIDE_QUEST_TONICS).min(9);
                        "Gema Karang telah tenang. Terima 25 koin dan satu tonik."
                    }
                    _ => "Teluk sudah tenang. Tak ada yang perlu kau lakukan lagi.",
                };
            }
            world::PATH_CURRENT => text = self.forest_current_action_text(),
            _ => {}
        }
        let text = if npc.path_action == world::PATH_REPORT && self.flags & world::FLAG_BLESSING != 0 {
            "Juru Catat: catatan lengkap! Gerbang teluk tersegel kini terbuka."
        } else {
            text
        };
        self.dialogue = Some(Dialogue {
            speaker: npc.name,
            lines: vec![text],
            line: 0,
            set_flag: 0,
        });
        self.sfx = 2;
        true
    }

    fn advance_dialogue(&mut self) {
        let Some(mut d) = self.dialogue.take() else {
            return;
        };
        d.line += 1;
        self.sfx = 7;
        if d.line >= d.lines.len() {
            self.flags |= d.set_flag;
        } else {
            self.dialogue = Some(d);
        }
    }

    // ── Adegan pembuka "Kristal di Timur" ────────────────────────────────

    /// Mulai adegan: kamera bergeser ke timur, lalu menunggu sisipan anime
    /// yang dimainkan UI peramban.
    fn begin_east_crystal_cutscene(&mut self) {
        let def = &MAPS[self.map_idx];
        let max_x = def.px_w().saturating_sub(WIDTH) as f32;
        let target_x = (self.cam_x + CUTSCENE_PAN_PX).min(max_x);
        let target_y = self.cam_y;
        self.cutscene = Some(Cutscene {
            phase: CUTSCENE_PAN,
            timer: 0,
            cam_target: (target_x, target_y),
        });
        self.dialogue = Some(Dialogue {
            speaker: "Kakek Vektor",
            lines: vec!["Ke timur, Vektor. Lihat kristal di perbukitan itu."],
            line: 0,
            set_flag: 0,
        });
        self.sfx = 2;
    }

    /// Satu tick adegan: geser kamera, tunggu sisipan, lalu kembalikan kamera.
    fn update_cutscene(&mut self) {
        let Some(mut cs) = self.cutscene.take() else {
            return;
        };
        cs.timer = cs.timer.saturating_add(1);
        match cs.phase {
            CUTSCENE_PAN => {
                self.cam_x += (cs.cam_target.0 - self.cam_x) * 0.035;
                self.cam_y += (cs.cam_target.1 - self.cam_y) * 0.035;
                if cs.timer >= CUTSCENE_PAN_TICKS {
                    cs.phase = CUTSCENE_INSERT;
                    cs.timer = 0;
                }
                self.cutscene = Some(cs);
            }
            CUTSCENE_INSERT => {
                // Sisipan anime dimainkan peramban; batas waktu menjamin
                // adegan tidak pernah mengunci permainan bila UI gagal.
                self.cutscene = Some(cs);
                if self.cutscene.as_ref().is_some_and(|c| c.timer >= CUTSCENE_INSERT_TIMEOUT) {
                    self.finish_east_crystal_insert();
                }
            }
            CUTSCENE_RETURN => {
                let (tx, ty) = Self::camera_target(&MAPS[self.map_idx], &self.player_pos);
                self.cam_x += (tx - self.cam_x) * 0.12;
                self.cam_y += (ty - self.cam_y) * 0.12;
                let arrived = (tx - self.cam_x).abs() < 1.0 && (ty - self.cam_y).abs() < 1.0;
                if arrived || cs.timer >= 90 {
                    self.cam_x = tx;
                    self.cam_y = ty;
                    self.end_east_crystal_cutscene();
                } else {
                    self.cutscene = Some(cs);
                }
            }
            _ => self.cutscene = Some(cs),
        }
    }

    /// Sisipan selesai (ditonton atau dilewati): tandai langkah cerita satu
    /// kali, lalu kembalikan kamera.
    fn finish_east_crystal_insert(&mut self) {
        self.flags |= world::FLAG_CUTSCENE_EAST;
        if let Some(cs) = self.cutscene.as_mut() {
            cs.phase = CUTSCENE_RETURN;
            cs.timer = 0;
        }
    }

    /// Kembalikan kontrol: buka dialog Kakek yang biasa, lalu pemain bebas
    /// bergerak setelah baris terakhir.
    fn end_east_crystal_cutscene(&mut self) {
        self.cutscene = None;
        if let Some(npc) = MAPS[0].npcs.iter().find(|npc| npc.name == "Kakek Vektor") {
            let lines = if npc.set_flag != 0 && self.flags & npc.set_flag != 0 {
                npc.repeat_lines
            } else {
                npc.lines
            };
            if !lines.is_empty() {
                self.dialogue = Some(Dialogue {
                    speaker: npc.name,
                    lines: lines.to_vec(),
                    line: 0,
                    set_flag: npc.set_flag,
                });
            }
        }
    }

    /// Fase adegan untuk UI peramban: 0 tidak ada, 1 kamera bergeser,
    /// 2 sisipan anime, 3 kamera kembali.
    pub fn get_cutscene_phase(&self) -> u8 {
        self.cutscene.as_ref().map(|c| c.phase).unwrap_or(0)
    }

    /// Dipanggil UI saat sisipan anime selesai diputar.
    pub fn cutscene_insert_done(&mut self) {
        if self.cutscene.as_ref().is_some_and(|c| c.phase == CUTSCENE_INSERT) {
            self.finish_east_crystal_insert();
        }
    }

    /// Lewati adegan (tombol Lewati / Esc). Menonton dan melewati sama-sama
    /// menandai langkah cerita satu kali.
    pub fn skip_cutscene(&mut self) {
        if self.cutscene.is_some() {
            self.flags |= world::FLAG_CUTSCENE_EAST;
            if let Some(cs) = self.cutscene.as_mut() {
                if cs.phase != CUTSCENE_RETURN {
                    cs.phase = CUTSCENE_RETURN;
                    cs.timer = 0;
                }
            }
        }
    }

    fn make_enemy(id: usize, d: &world::EnemyDef) -> Enemy {
        Enemy {
            id,
            pos: Vec2::new(d.x, d.y),
            hp: d.hp,
            max_hp: d.hp,
            state: EnemyState::Chase,
            timer: 0,
            speed: d.speed,
            kind: d.kind,
            quest: d.kind == world::SIDE_QUEST_BOSS_KIND,
            dynamic: false,
        }
    }

    /// Daftar musuh aktif untuk peta ini, termasuk mini-bos misi bila relevan.
    fn spawn_enemies(&self) -> Vec<Enemy> {
        let idx = self.map_idx;
        MAPS[idx]
            .enemies
            .iter()
            .enumerate()
            .filter(|(i, enemy)| {
                !self.cleared_enemies[idx][*i]
                    && (enemy.kind != 5 || self.harbor_chart)
                    && (enemy.kind != world::SIDE_QUEST_BOSS_KIND
                        || self.side_quest == world::SIDE_QUEST_ACTIVE)
            })
            .map(|(i, d)| Self::make_enemy(i, d))
            .collect()
    }

    fn update_combat(&mut self, b_pressed: bool, p_pressed: bool) {
        if b_pressed && self.attack_cd == 0 && self.stamina >= 20.0 {
            self.stamina -= 20.0;
            self.attack_timer = 12;
            self.attack_cd = 18;
            self.player_attack();
        }
        if p_pressed && self.parry_timer == 0 && self.stamina >= 25.0 {
            self.parry_timer = 14;
            // Parry dinilai terhadap ancang-ancang musuh yang sedang berlangsung,
            // bukan terhadap saat tombol ditekan.
            let mut parried = false;
            for e in &mut self.enemies {
                if e.state == EnemyState::Windup && e.timer <= 22 {
                    e.state = EnemyState::Stunned;
                    e.timer = 45;
                    parried = true;
                }
            }
            if parried {
                self.stamina -= 25.0;
                self.sfx = 26;
            }
        }
        if self.attack_timer > 0 {
            self.attack_timer -= 1;
        }
        if self.parry_timer > 0 {
            self.parry_timer -= 1;
        }
        if self.attack_cd > 0 {
            self.attack_cd -= 1;
        }
        if self.invuln > 0 {
            self.invuln -= 1;
        }
        if self.hurt_flash > 0 {
            self.hurt_flash -= 1;
        }
        if self.attack_timer == 0 && self.parry_timer == 0 && !self.sprinting {
            self.stamina = (self.stamina + 0.1).min(100.0);
        }
        self.update_enemies();
        if self.battle.is_none() {
            if let Some(i) = self.pending_battle.take() {
                if i < self.enemies.len() {
                    self.start_enemy_battle(i);
                }
            }
        }
    }

    /// Kode efek suara per karakter (10-25) dan parry (26-29).
    /// Harus tetap sinkron dengan `sfx()` di public/index.html.
    fn skill_sfx(&mut self, variant: u8, kind: SkillKind) {
        let base = match kind {
            SkillKind::Attack => 10,
            SkillKind::Heavy => 14,
            SkillKind::Heal => 18,
            SkillKind::Guard => 22,
        };
        self.sfx = base + variant.min(3);
    }

    fn parry_sfx(&mut self, variant: u8) {
        self.sfx = 26 + variant.min(3);
    }

    fn player_attack(&mut self) {
        self.sfx = 10;
        let px = self.player_pos.x + 8.0;
        let py = self.player_pos.y + 8.0;
        let mut struck = None;
        for (i, e) in self.enemies.iter_mut().enumerate() {
            if e.hp <= 0 {
                continue;
            }
            let dx = e.pos.x + 8.0 - px;
            let dy = e.pos.y + 8.0 - py;
            let d = (dx * dx + dy * dy).sqrt();
            // Bisa diserang dari sudut mana pun selama masih dalam jarak serang.
            if d > MELEE_RANGE {
                continue;
            }
            // Serangan pembuka: musuh terluka lalu pertarungan turn-based dimulai.
            e.hp = (e.hp - 15).max(1);
            e.state = EnemyState::Stunned;
            e.timer = 18;
            struck = Some(i);
            break;
        }
        if struck.is_some() {
            self.pending_battle = struck;
        }
    }

    fn update_enemies(&mut self) {
        let pcx = self.player_pos.x + 8.0;
        let pcy = self.player_pos.y + 8.0;
        let grid = &MAPS[self.map_idx].grid;
        let mut damage = 0;
        let mut attacker = None;
        let mut parried = false;
        let can_see: Vec<bool> = self
            .enemies
            .iter()
            .map(|e| self.sight_clear(pcx, pcy, e.pos.x + 8.0, e.pos.y + 8.0))
            .collect();
        for (i, e) in self.enemies.iter_mut().enumerate() {
            if e.hp <= 0 {
                continue;
            }
            let dx = pcx - (e.pos.x + 8.0);
            let dy = pcy - (e.pos.y + 8.0);
            let d = (dx * dx + dy * dy).sqrt();
            match e.state {
                EnemyState::Stunned => {
                    if e.timer > 0 {
                        e.timer -= 1;
                    } else {
                        e.state = EnemyState::Chase;
                    }
                }
                EnemyState::Windup => {
                    if e.timer > 0 {
                        e.timer -= 1;
                    }
                    if e.timer == 0 {
                        if d < MELEE_RANGE && can_see[i] {
                            if self.parry_timer > 0 {
                                parried = true;
                                e.state = EnemyState::Stunned;
                                e.timer = 45;
                            } else {
                                damage += 10;
                                attacker = Some(i);
                                e.state = EnemyState::Chase;
                                e.timer = 50;
                            }
                        } else {
                            e.state = EnemyState::Chase;
                            e.timer = 20;
                        }
                    }
                }
                EnemyState::Chase => {
                    if d < 80.0 && can_see[i] {
                        if d > 20.0 {
                            let vx = dx / d * e.speed;
                            let vy = dy / d * e.speed;
                            let nx = e.pos.x + vx;
                            let ny = e.pos.y + vy;
                            let tx = ((nx + 8.0) as i32).div_euclid(16).clamp(0, 14) as usize;
                            let ty = ((ny + 8.0) as i32).div_euclid(16).clamp(0, 9) as usize;
                            if !matches!(grid[ty][tx], 1 | 6) {
                                e.pos = Vec2::new(nx, ny);
                            }
                        } else if e.timer == 0 {
                            e.state = EnemyState::Windup;
                            e.timer = 34;
                        } else {
                            e.timer -= 1;
                        }
                    } else if e.timer > 0 {
                        e.timer -= 1;
                    }
                }
            }
        }
        if parried {
            self.stamina = (self.stamina + 20.0).min(100.0);
        }
        if damage > 0 && self.invuln == 0 {
            self.hp -= damage;
            self.allies[0].hp = self.hp.max(0);
            self.invuln = 50;
            self.hurt_flash = 12;
            self.sfx = 3;
            if self.hp <= 0 {
                self.respawn();
            } else if let Some(i) = attacker {
                // Musuh menyerang lebih dulu: HP pemain sudah berkurang saat battle dimulai.
                self.pending_battle = Some(i);
            }
        }
    }

    fn respawn(&mut self) {
        self.hp = self.max_hp;
        self.stamina = 100.0;
        self.invuln = 90;
        self.attack_timer = 0;
        self.parry_timer = 0;
        self.allies = party::PARTY.iter().map(Ally::from_def).collect();
        self.max_hp = self.allies[0].max_hp;
        let spawn = MAPS[self.map_idx].spawn;
        self.player_pos = Vec2::new(spawn.0, spawn.1);
        self.player_vel = Vec2::new(0.0, 0.0);
        self.enemies = self.spawn_enemies();
    }

    fn start_enemy_battle(&mut self, idx: usize) {
        let e = self.enemies[idx];
        self.pending_battle = None;
        self.sfx = 5;
        // Patrol speed is measured in pixels per frame, not initiative points.
        let (enemy_speed, enemy_atk) = match e.kind {
            1 => (8.0, 13),
            2 => (8.5, 15),
            5 => (9.0, 16),
            world::SIDE_QUEST_BOSS_KIND => (9.5, 18),
            _ => (7.5, 11),
        };
        self.battle = Some(Battle {
            enemy_hp: e.hp,
            enemy_max: e.max_hp,
            enemy_atk,
            enemy_speed,
            foe: if e.quest {
                BattleFoe::QuestBoss
            } else {
                BattleFoe::Enemy(idx)
            },
            kind: e.kind,
            weak: weakness_for(e.kind),
            revealed: 0,
            phase: BattlePhase::Intro,
            timer: 50,
            menu: 0,
            boost: 0,
            ap: 3 + i32::from(self.talisman == 1),
            bp: 1 + i32::from(self.talisman == 3),
            order: self.build_order(enemy_speed),
            turn: 0,
            target: 0,
            reaction: Reaction::Pending,
            effect: SkillKind::Attack,
            strike_damage: 0,
            strike_timing: None,
            break_gauge: 0,
            next_target: 0,
            break_recovery: false,
            phase_two: false,
            heal_target: 0,
            remove_enemy: false,
            boost_fx: 0,
            message: "Musuh menghadang!",
            strike_status: None,
            burn: 0,
            poison: 0,
        });
    }

    fn start_trainer_battle(&mut self, idx: usize) {
        self.sfx = 5;
        let enemy_speed = 6.5;
        self.battle = Some(Battle {
            enemy_hp: 50,
            enemy_max: 50,
            enemy_atk: 8,
            enemy_speed,
            foe: BattleFoe::Trainer(idx),
            kind: 3,
            weak: 0,
            revealed: 0,
            phase: BattlePhase::Intro,
            timer: 50,
            menu: 0,
            boost: 0,
            ap: 3 + i32::from(self.talisman == 1),
            bp: 1 + i32::from(self.talisman == 3),
            order: self.build_order(enemy_speed),
            turn: 0,
            target: 0,
            reaction: Reaction::Pending,
            effect: SkillKind::Attack,
            strike_damage: 0,
            strike_timing: None,
            break_gauge: 0,
            next_target: 0,
            break_recovery: false,
            phase_two: false,
            heal_target: 0,
            remove_enemy: false,
            boost_fx: 0,
            message: "Pengawas menghadang!",
            strike_status: None,
            burn: 0,
            poison: 0,
        });
    }

    fn build_order(&self, enemy_speed: f32) -> Vec<BattleActor> {
        let mut order: Vec<BattleActor> = self
            .allies
            .iter()
            .enumerate()
            .filter(|(_, a)| !a.downed)
            .map(|(i, _)| BattleActor::Ally(i))
            .collect();
        order.push(BattleActor::Enemy);
        order.sort_by(|a, b| {
            let sa = match a {
                BattleActor::Ally(i) => self.allies[*i].speed,
                BattleActor::Enemy => enemy_speed,
            };
            let sb = match b {
                BattleActor::Ally(i) => self.allies[*i].speed,
                BattleActor::Enemy => enemy_speed,
            };
            sb.partial_cmp(&sa).unwrap_or(std::cmp::Ordering::Equal)
        });
        order
    }

    fn begin_turn(&mut self, b: &mut Battle) {
        if self.allies.iter().all(|a| a.downed) {
            b.phase = BattlePhase::Lost;
            b.timer = 50;
            b.message = "Party pingsan...";
            return;
        }
        while b.turn < b.order.len() {
            match b.order[b.turn] {
                BattleActor::Ally(i) if self.allies[i].downed => b.turn += 1,
                _ => break,
            }
        }
        if b.turn >= b.order.len() {
            b.bp = (b.bp + 1).min(MAX_BP);
            b.order = self.build_order(b.enemy_speed);
            b.turn = 0;
            while b.turn < b.order.len() {
                match b.order[b.turn] {
                    BattleActor::Ally(i) if self.allies[i].downed => b.turn += 1,
                    _ => break,
                }
            }
        }
        if b.turn >= b.order.len() {
            return;
        }
        b.boost_fx = 0;
        match b.order[b.turn] {
            BattleActor::Ally(i) => {
                self.allies[i].guarding = false;
                b.phase = BattlePhase::Menu;
                b.menu = self
                    .skills_for(i)
                    .iter()
                    .position(|skill| skill.cost <= b.ap)
                    .unwrap_or(0) as u8;
                b.boost = 0;
                b.message = "Pilih aksi.";
            }
            BattleActor::Enemy => {
                use party::StatusEffect::{Burn, Poison};
                let status_damage = Burn.tick(&mut b.burn) + Poison.tick(&mut b.poison);
                let mut awakened = false;
                if status_damage > 0 {
                    b.enemy_hp = (b.enemy_hp - status_damage).max(0);
                    awakened = b.awaken_boss();
                    if b.enemy_hp == 0 {
                        b.remove_enemy = true;
                        b.phase = BattlePhase::Won;
                        b.timer = 40;
                        b.message = "Musuh kalah karena efek status!";
                        return;
                    }
                }
                if b.break_gauge == BREAK_MAX && !b.break_recovery {
                    b.break_gauge = 0;
                    b.break_recovery = true;
                    b.phase = BattlePhase::Broken;
                    b.timer = 35;
                    b.message = "Break! Musuh kehilangan giliran.";
                    self.sfx = 2;
                    return;
                }
                b.target = self
                    .allies
                    .iter()
                    .enumerate()
                    .filter(|(_, a)| !a.downed)
                    .min_by_key(|(i, _)| (*i + self.allies.len() - b.next_target) % self.allies.len())
                    .map(|(i, _)| i)
                    .unwrap_or(0);
                b.next_target = (b.target + 1) % self.allies.len();
                b.break_recovery = false;
                b.phase = BattlePhase::EnemyWindup;
                b.timer = 45;
                b.reaction = Reaction::Pending;
                b.message = if awakened {
                    b.phase_two_message()
                } else if status_damage > 0 {
                    "Efek status mengurangi HP musuh. Musuh menyerang!"
                } else {
                    "Musuh menyerang!"
                };
            }
        }
    }

    fn next_turn(&mut self, b: &mut Battle) {
        b.turn += 1;
        self.begin_turn(b);
    }

    fn incoming_damage(&self, battle: &Battle, target: usize) -> i32 {
        let armor = if self.talisman == 2 { 3 } else { 0 };
        (battle.enemy_atk - self.defense_stat(target) / 2 - armor).max(1)
    }

    fn injured_ally(&self) -> Option<usize> {
        self.allies.iter().enumerate()
            .filter(|(_, ally)| !ally.downed && ally.hp < ally.max_hp)
            .min_by(|(_, a), (_, b)| (a.hp * b.max_hp).cmp(&(b.hp * a.max_hp)))
            .map(|(i, _)| i)
    }

    fn strike_ready(&self, timer: u16) -> bool {
        if self.timing_assist { (3..=18).contains(&timer) } else { STRIKE_WINDOW.contains(&timer) }
    }

    fn parry_window(&self) -> u16 {
        if self.timing_assist { 13 } else { PARRY_WINDOW }
    }

    fn dodge_window(&self) -> u16 {
        if self.timing_assist { 21 } else { DODGE_WINDOW }
    }

    #[allow(clippy::too_many_arguments)]
    fn update_battle(
        &mut self,
        a: bool,
        b_btn: bool,
        p: bool,
        left: bool,
        right: bool,
        up: bool,
        down: bool,
    ) {
        let Some(mut b) = self.battle.take() else {
            return;
        };
        match b.phase {
            BattlePhase::Intro => {
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    self.begin_turn(&mut b);
                }
            }
            BattlePhase::Menu => {
                let BattleActor::Ally(idx) = b.order[b.turn] else {
                    self.battle = Some(b);
                    return;
                };
                let skills = self.skills_for(idx);
                let count = skills.len() as u8;
                b.menu = b.menu.min(count.saturating_sub(1));
                if left || right {
                    b.menu = (b.menu + if right { 1 } else { count - 1 }) % count;
                    b.message = "Pilih aksi.";
                    self.sfx = 6;
                }
                if up != down && b.adjust_boost(if up { 1 } else { -1 }) {
                    self.sfx = if up { 9 } else { 6 };
                }

                if a {
                    let skill = skills[b.menu as usize];
                    let recipient = if skill.kind == SkillKind::Heal { self.injured_ally() } else { None };
                    if skill.kind == SkillKind::Heal && recipient.is_none() {
                        b.message = "Tidak memakai AP.";
                        self.sfx = 6;
                    } else if b.ap < skill.cost {
                        b.message = "AP tidak cukup!";
                        self.sfx = 6;
                    } else {
                        b.ap -= skill.cost;
                        let boost = if skill.kind == SkillKind::Guard { 0 } else { b.spend_boost() };
                        b.effect = skill.kind;
                        b.phase = BattlePhase::PlayerAnim;
                        b.timer = 30;
                        match skill.kind {
                            SkillKind::Attack | SkillKind::Heavy => {
                                b.strike_damage = boosted(skill.power + self.attack_stat(idx) / 2, boost);
                                b.strike_status = skill.status;
                                b.strike_timing = None;
                                b.phase = BattlePhase::PlayerPrep;
                                b.timer = STRIKE_TIME;
                            }
                            SkillKind::Heal => {
                                let heal = boosted(skill.power, boost);
                                b.heal_target = recipient.unwrap_or(idx);
                                let ally = &mut self.allies[b.heal_target];
                                ally.hp = (ally.hp + heal).min(ally.max_hp);
                                b.message = "HP pulih!";
                                let variant = self.allies[idx].variant;
                                self.skill_sfx(variant, SkillKind::Heal);
                            }
                            SkillKind::Guard => {
                                self.allies[idx].guarding = true;
                                b.message = "Bersiap menangkis.";
                                let variant = self.allies[idx].variant;
                                self.skill_sfx(variant, SkillKind::Guard);
                            }
                        }
                        b.boost = 0;
                    }
                } else if b_btn {
                    let atk = self.attack_stat(idx);
                    b.ap = (b.ap + 1).min(MAX_AP);
                    let boost = b.spend_boost();
                    b.enemy_hp -= b.broken_bonus(boosted(8 + atk / 2, boost));
                    b.break_gauge = (b.break_gauge + 1).min(BREAK_MAX);
                    let weak = b.hit_weakness(SkillKind::Attack);
                    let awakened = b.awaken_boss();
                    b.message = if awakened {
                        b.phase_two_message()
                    } else if weak {
                        "KELEMAHAN! Break bertambah."
                    } else if boost > 0 {
                        "Serangan Boost!"
                    } else {
                        "Serangan cepat!"
                    };
                    let variant = self.allies[idx].variant;
                    self.skill_sfx(variant, SkillKind::Attack);
                    b.phase = BattlePhase::PlayerAnim;
                    b.effect = SkillKind::Attack;
                    b.timer = 25;
                } else if p {
                    self.allies[idx].guarding = true;
                    b.ap = (b.ap + 1).min(MAX_AP);
                    b.message = "Bersiap menangkis.";
                    let variant = self.allies[idx].variant;
                    self.skill_sfx(variant, SkillKind::Guard);
                    b.phase = BattlePhase::PlayerAnim;
                    b.effect = SkillKind::Guard;
                    b.timer = 20;
                }
            }
            BattlePhase::PlayerPrep => {
                if a && b.strike_timing.is_none() {
                    b.strike_timing = Some(self.strike_ready(b.timer));
                }
                b.timer = b.timer.saturating_sub(1);
                if b.timer == 0 {
                    let precise = b.strike_timing == Some(true);
                    let damage = if precise { b.strike_damage * 5 / 4 } else { b.strike_damage };
                    b.enemy_hp -= b.broken_bonus(damage);
                    let pressure = if b.effect == SkillKind::Heavy { 2 } else { 1 };
                    b.break_gauge = (b.break_gauge + pressure).min(BREAK_MAX);
                    let weak = b.hit_weakness(b.effect);
                    let awakened = b.awaken_boss();
                    if let Some(status) = b.strike_status.take().filter(|_| b.enemy_hp > 0) {
                        let turns = match status {
                            party::StatusEffect::Burn => &mut b.burn,
                            party::StatusEffect::Poison => &mut b.poison,
                        };
                        *turns = status.turns();
                    }
                    b.message = if awakened {
                        b.phase_two_message()
                    } else if weak {
                        "KELEMAHAN! Break bertambah."
                    } else if precise {
                        "Tepat waktu · +25% daya!"
                    } else if b.boost_fx > 0 {
                        "Serangan Boost!"
                    } else {
                        "Serangan kena!"
                    };
                    let variant = match b.order.get(b.turn) {
                        Some(BattleActor::Ally(i)) => self.allies[*i].variant,
                        _ => 0,
                    };
                    self.skill_sfx(variant, b.effect);
                    b.phase = BattlePhase::PlayerAnim;
                    b.timer = 30;
                }
            }
            BattlePhase::PlayerAnim => {
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    if b.enemy_hp <= 0 {
                        b.remove_enemy = true;
                        b.phase = BattlePhase::Won;
                        b.timer = 40;
                        b.message = "Musuh kalah!";
                    } else {
                        self.next_turn(&mut b);
                    }
                }
            }
            BattlePhase::EnemyWindup => {
                if b.reaction == Reaction::Pending && (p || b_btn) {
                    b.reaction = if p && b.timer <= self.parry_window() {
                        Reaction::Parry
                    } else if !p && b.timer <= self.dodge_window() {
                        Reaction::Dodge
                    } else {
                        Reaction::Miss
                    };
                }
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    let t = b.target.min(self.allies.len().saturating_sub(1));
                    let guarding = self.allies[t].guarding;
                    let mut dmg = self.incoming_damage(&b, t);
                    if guarding {
                        dmg = (dmg / 2).max(1);
                    }
                    self.allies[t].guarding = false;
                    match b.reaction {
                        Reaction::Parry => {
                            b.ap = (b.ap + 1).min(MAX_AP);
                            b.enemy_hp -= 5 + self.attack_stat(t) / 2;
                            let variant = self.allies[t].variant;
                            self.parry_sfx(variant);
                            b.message = "Parry! Serangan balik · +1 AP";
                        }
                        Reaction::Dodge => {
                            self.sfx = 8;
                            b.message = "Berhasil mengelak!";
                        }
                        _ => {
                            let ally = &mut self.allies[t];
                            ally.hp = (ally.hp - dmg).max(0);
                            ally.downed = ally.hp == 0;
                            self.sfx = 3;
                            b.message = if guarding { "Ditangkis sebagian!" } else { "Serangan musuh kena!" };
                        }
                    }
                    b.phase = BattlePhase::EnemyAnim;
                    b.timer = 35;
                }
            }
            BattlePhase::EnemyAnim => {
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    if b.enemy_hp <= 0 {
                        b.remove_enemy = true;
                        b.phase = BattlePhase::Won;
                        b.timer = 40;
                        b.message = "Musuh kalah oleh serangan balik!";
                    } else if self.allies.iter().all(|ally| ally.downed) {
                        b.phase = BattlePhase::Lost;
                        b.timer = 50;
                        b.message = "Party pingsan...";
                    } else {
                        self.next_turn(&mut b);
                    }
                }
            }
            BattlePhase::Broken => {
                b.timer = b.timer.saturating_sub(1);
                if b.timer == 0 {
                    self.next_turn(&mut b);
                }
            }
            BattlePhase::Won => {
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    self.sfx = 4;
                    if b.remove_enemy {
                        self.coins = self.coins.saturating_add(foe_coin_reward(b.kind));
                        for (i, progress) in self.job_progress.iter_mut().enumerate() {
                            let base = party::base_job(i);
                            progress[base] = (progress[base] + 2).min(MAX_JOB_JP);
                            if let Some(jp) = progress.get_mut(self.secondary_jobs[i] as usize) {
                                *jp = (*jp + 1).min(MAX_JOB_JP);
                            }
                        }
                    }
                    match b.foe {
                        BattleFoe::Enemy(i) => {
                            if b.remove_enemy && i < self.enemies.len() {
                                let id = self.enemies[i].id;
                                if let Some(cleared) = self.cleared_enemies[self.map_idx].get_mut(id) {
                                    *cleared = true;
                                }
                                self.enemies.remove(i);
                            } else if let Some(e) = self.enemies.get_mut(i) {
                                e.state = EnemyState::Stunned;
                                e.timer = 120;
                            }
                        }
                        BattleFoe::Trainer(i) => {
                            if b.remove_enemy && i < self.trainers.len() {
                                let id = self.trainers[i].id;
                                self.cleared_trainers[self.map_idx][id] = true;
                                self.trainers.remove(i);
                            } else if let Some(t) = self.trainers.get_mut(i) {
                                t.speed = 0.0;
                                t.spotted = false;
                            }
                        }
                        BattleFoe::QuestBoss => {
                            if b.remove_enemy {
                                self.side_quest = world::SIDE_QUEST_BOSS_DOWN;
                                if let Some(pos) = self.enemies.iter().position(|enemy| enemy.quest) {
                                    let id = self.enemies[pos].id;
                                    if let Some(cleared) = self.cleared_enemies[self.map_idx].get_mut(id) {
                                        *cleared = true;
                                    }
                                    self.enemies.remove(pos);
                                }
                            }
                        }
                    }
                    for ally in self.allies.iter_mut() {
                        if ally.downed {
                            ally.downed = false;
                            ally.hp = (ally.max_hp / 4).max(1);
                        }
                    }
                    self.hp = self.allies[0].hp.max(1);
                    self.max_hp = self.allies[0].max_hp;
                    // Jeda aman agar pemain tidak langsung terseret pertarungan berikutnya.
                    self.encounter_cd = 240;
                    self.invuln = 60;
                    self.battle = None;
                    self.render();
                    return;
                }
            }
            BattlePhase::Lost => {
                if b.timer > 0 {
                    b.timer -= 1;
                }
                if b.timer == 0 {
                    self.battle = None;
                    self.respawn();
                    self.render();
                    return;
                }
            }
        }
        self.battle = Some(b);
        self.render();
    }

    fn nearest_target(&self) -> Option<Target> {
        let pcx = self.player_pos.x + 8.0;
        let pcy = self.player_pos.y + 8.0;
        let mut best: Option<(Target, f32)> = None;
        let mut consider = |target: Target, cx: f32, cy: f32| {
            let d = ((cx - pcx).powi(2) + (cy - pcy).powi(2)).sqrt();
            if d < 24.0 && best.map_or(true, |(_, bd)| d < bd) {
                best = Some((target, d));
            }
        };
        for i in 0..self.npc_count() {
            let npc = self.npc_at(i);
            consider(Target::Npc(i), npc.x + 8.0, npc.y + 8.0);
        }
        for (i, sign) in MAPS[self.map_idx].signs.iter().enumerate() {
            consider(
                Target::Sign(i),
                sign.x as f32 * 16.0 + 8.0,
                sign.y as f32 * 16.0 + 8.0,
            );
        }
        for (i, chest) in MAPS[self.map_idx].chests.iter().enumerate() {
            consider(
                Target::Chest(i),
                chest.x as f32 * 16.0 + 8.0,
                chest.y as f32 * 16.0 + 8.0,
            );
        }
        best.map(|(t, _)| t)
    }

    fn plate_active(&self, p: &world::PlateDef) -> bool {
        self.crates.iter().any(|c| (c.0, c.1) == (p.x, p.y))
    }

    fn plate_pressed(&self, gate: u8) -> bool {
        MAPS[self.map_idx]
            .plates
            .iter()
            .any(|p| p.gate == gate && self.plate_active(p))
    }

    fn gate_open(&self, g: &world::GateDef) -> bool {
        (g.requires_flag != 0 && self.flags & g.requires_flag != 0)
            || self.plate_pressed(g.id)
            // Gerbang teka-teki vektor: id-nya hanya ada di Menara Prisma.
            || (self.map_idx == world::VECTOR_GATE_MAP
                && g.id == world::VECTOR_GATE
                && self.vector_gate_solved)
    }

    fn gate_closed_at(&self, px: f32, py: f32) -> bool {
        MAPS[self.map_idx].gates.iter().any(|g| {
            if self.gate_open(g) {
                return false;
            }
            let x0 = (g.x * 16) as f32;
            let y0 = (g.y * 16) as f32;
            px >= x0
                && px < x0 + (g.w * 16) as f32
                && py >= y0
                && py < y0 + (g.h * 16) as f32
        })
    }

    fn crate_overlapping(&self, x: f32, y: f32) -> Option<usize> {
        let min_x = x + 2.0;
        let max_x = x + 13.9;
        let min_y = y + 2.0;
        let max_y = y + 13.9;
        self.crates.iter().position(|c| {
            let cx = (c.0 * 16) as f32;
            let cy = (c.1 * 16) as f32;
            max_x > cx && min_x < cx + 16.0 && max_y > cy && min_y < cy + 16.0
        })
    }

    fn try_clear_crate(&mut self, x: f32, y: f32, vx: f32, vy: f32) -> bool {
        let Some(ci) = self.crate_overlapping(x, y) else {
            return true;
        };
        if self.push_lock > 0 {
            return false;
        }
        let dx = if vx > 0.1 {
            1
        } else if vx < -0.1 {
            -1
        } else {
            0
        };
        let dy = if vy > 0.1 {
            1
        } else if vy < -0.1 {
            -1
        } else {
            0
        };
        if dx == 0 && dy == 0 {
            return false;
        }
        self.try_push(ci, dx, dy)
    }

    fn try_push(&mut self, ci: usize, dx: i32, dy: i32) -> bool {
        let (cx, cy) = self.crates[ci];
        let (nx, ny) = (cx + dx, cy + dy);
        let def = &MAPS[self.map_idx];
        if nx < 0 || ny < 0 || nx as usize >= def.w || ny as usize >= def.h {
            return false;
        }
        if def.solid_at(nx, ny) {
            return false;
        }
        if self.crates.iter().any(|c| (c.0, c.1) == (nx, ny)) {
            return false;
        }
        if self.gate_closed_at(nx as f32 * 16.0 + 8.0, ny as f32 * 16.0 + 8.0) {
            return false;
        }
        // Jangan biarkan peti masuk pojok buntu: peti yang terjepit di sudut
        // tidak bisa didorong lagi (kecuali memang sedang di lempeng).
        if !self.crate_on_plate(nx, ny) && self.crate_deadlocked(nx, ny, ci) {
            return false;
        }
        self.crates[ci] = (nx, ny);
        self.crate_state[self.map_idx][ci] = (nx, ny);
        self.push_lock = 10;
        true
    }

    /// Petak tujuan peti yang terhalang dinding, gerbang tertutup, atau peti lain.
    fn crate_blocked(&self, x: i32, y: i32, ignore: usize) -> bool {
        let def = &MAPS[self.map_idx];
        if x < 0 || y < 0 || x as usize >= def.w || y as usize >= def.h {
            return true;
        }
        def.solid_at(x, y)
            || self
                .crates
                .iter()
                .enumerate()
                .any(|(i, c)| i != ignore && (c.0, c.1) == (x, y))
            || self.gate_closed_at(x as f32 * 16.0 + 8.0, y as f32 * 16.0 + 8.0)
    }

    fn crate_deadlocked(&self, x: i32, y: i32, ignore: usize) -> bool {
        let left = self.crate_blocked(x - 1, y, ignore);
        let right = self.crate_blocked(x + 1, y, ignore);
        let up = self.crate_blocked(x, y - 1, ignore);
        let down = self.crate_blocked(x, y + 1, ignore);
        (left && up) || (left && down) || (right && up) || (right && down)
    }

    fn crate_on_plate(&self, x: i32, y: i32) -> bool {
        MAPS[self.map_idx].plates.iter().any(|p| (p.x, p.y) == (x, y))
    }

    /// Simpanan lama bisa berisi peti di pojok buntu (macet permanen).
    /// Saat peta dimuat, peti seperti itu dikembalikan ke posisi awalnya.
    fn sanitize_crates(&mut self) {
        let initial: Vec<(i32, i32)> = MAPS[self.map_idx].crates.iter().map(|c| (c.x, c.y)).collect();
        for i in 0..self.crates.len() {
            let (x, y) = self.crates[i];
            if self.crate_on_plate(x, y) || !self.crate_deadlocked(x, y, i) {
                continue;
            }
            if let Some(start) = initial.get(i).copied() {
                self.crates[i] = start;
                self.crate_state[self.map_idx][i] = start;
            }
        }
    }

    fn tile_at(&self, px: f32, py: f32) -> u8 {
        let tx = (px.floor() as i32).div_euclid(16);
        let ty = (py.floor() as i32).div_euclid(16);
        MAPS[self.map_idx].tile(tx, ty)
    }

    fn is_solid(&self, px: f32, py: f32) -> bool {
        matches!(self.tile_at(px, py), 1 | 6) || self.gate_closed_at(px, py)
    }

    /// Apakah garis pandang antara dua titik bebas dari pohon, dinding, dan gerbang?
    fn sight_clear(&self, ax: f32, ay: f32, bx: f32, by: f32) -> bool {
        let dx = bx - ax;
        let dy = by - ay;
        let dist = (dx * dx + dy * dy).sqrt();
        if dist < 1.0 {
            return true;
        }
        let steps = (dist / 4.0).ceil() as i32;
        for i in 1..steps {
            let t = i as f32 / steps as f32;
            let x = ax + dx * t;
            let y = ay + dy * t;
            let tx = (x.floor() as i32).div_euclid(16);
            let ty = (y.floor() as i32).div_euclid(16);
            if MAPS[self.map_idx].tile(tx, ty) == 1 || self.gate_closed_at(x, y) {
                return false;
            }
        }
        true
    }

    /// Radius pandang, kepekatan gelap tepi, dan warna bayangan per wilayah.
    /// Ukuran lingkaran cahaya sama di semua wilayah, meniru area terakhir.
    fn vision(&self) -> (f32, u8, [u8; 3]) {
        match self.map_idx {
            0 => (40.0, 130, [34, 26, 62]),
            1 => (40.0, 160, [8, 20, 14]),
            2 => (40.0, 145, [10, 22, 44]),
            4 => (40.0, 165, [26, 16, 10]),
            5 => (40.0, 185, [12, 8, 26]),
            _ => (40.0, 200, [6, 4, 16]),
        }
    }

    fn hits_wall(&self, x: f32, y: f32) -> bool {
        let min_x = x + 2.0;
        let max_x = x + 13.9;
        let min_y = y + 2.0;
        let max_y = y + 13.9;
        self.is_solid(min_x, min_y)
            || self.is_solid(max_x, min_y)
            || self.is_solid(min_x, max_y)
            || self.is_solid(max_x, max_y)
    }

    /// Karakter paket aset untuk NPC tertentu (0 desa, 1 pedagang, 2 penjaga, 3 anak).
    fn npc_pack_sprite(name: &str) -> Option<u8> {
        match name {
            "Kakek Vektor" => Some(0),
            "Penginapan Vektor" | "Ibu Pasar" | "Pedagang Titik" | "Pedagang Kain" | "Penjual Rempah" => Some(1),
            "Penjaga Gerbang" | "Penjaga Kristal" | "Penjaga Mercusuar" => Some(2),
            "Anak Vektor" | "Anak Pasar" | "Anak Alun" | "Anak Dermaga" => Some(3),
            _ => None,
        }
    }

    /// Arah pandang NPC: menoleh ke pemain bila dekat, selain itu arah semula.
    fn npc_look_dir(npc: &world::NpcDef, player: Vec2) -> Vec2 {
        let to_player = player.sub(Vec2::new(npc.x, npc.y));
        let distance = to_player.norm();
        if distance > 0.5 && distance < 40.0 {
            to_player.normalize()
        } else {
            Vec2::new(npc.dir_x, npc.dir_y)
        }
    }

    fn facing(dir: Vec2) -> gfx::Facing {
        if dir.x.abs() > dir.y.abs() {
            if dir.x < 0.0 {
                gfx::Facing::Left
            } else {
                gfx::Facing::Right
            }
        } else if dir.y < 0.0 {
            gfx::Facing::Up
        } else {
            gfx::Facing::Down
        }
    }

    /// Napas pelan: bergeser 1 px naik-turun, satu siklus `period` frame.
    fn breath(frame: u32, period: u32) -> i32 {
        let t = (frame % period) as f32 / period as f32;
        if (t * std::f32::consts::TAU).sin() > 0.0 {
            1
        } else {
            0
        }
    }

    /// Fase animasi lingkungan (air, angin, kilau, ayun properti).
    /// Dibekukan saat pengguna meminta gerak berkurang; kedip mata, masukan,
    /// dan ritme pertarungan tetap memakai frame asli.
    fn anim_frame(&self) -> u32 {
        if self.reduced_battle_motion {
            0
        } else {
            self.frame
        }
    }

    /// Kedip mata sesekali (6 frame setiap ~4 detik pada 60 fps).
    fn blinking(frame: u32) -> bool {
        frame % 220 < 6
    }

    /// Tutup mata sprite menghadap bawah dengan warna kulit.
    fn draw_blink(&mut self, x: i32, y: i32) {
        let skin = [248, 216, 168, 255];
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 8, 1, 1, skin);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 8, 1, 1, skin);
    }

    /// Detail pahlawan: ikat kepala, kilau mata, dan syal berkibar.
    fn draw_hero_details(&mut self, x: i32, y: i32, facing: gfx::Facing) {
        let flap = ((self.anim_frame() / 10) % 2) as i32;
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 6, 6, 1, [200, 150, 40, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 5, 4, 1, [250, 210, 90, 255]);
        if facing != gfx::Facing::Up {
            let glint = if (self.anim_frame() / 20) % 2 == 0 {
                [255, 255, 255, 255]
            } else {
                [190, 220, 255, 255]
            };
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 8, 1, 1, glint);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 8, 1, 1, glint);
        }
        let s = if facing == gfx::Facing::Left { 1 } else { -1 };
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 11, 6, 1, [200, 60, 55, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6 + s * 3, y + 11 + flap, 2, 1, [235, 95, 80, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7 + s * 5, y + 12 - flap, 2, 1, [160, 45, 45, 255]);
    }

    /// Bangunan dan penanda khas tiap wilayah, digambar di atas petak dinding
    /// (tile 1) supaya tidak mengubah collision maupun susunan peta.
    fn draw_structures(&mut self) {
        let map = self.map_idx;
        let grid = &MAPS[map].grid;
        let (mw, mh) = (MAPS[map].w, MAPS[map].h);
        let (tx0, ty0, tx1, ty1) = self.field_tile_range(&MAPS[map]);
        for ty in ty0..ty1 {
            for tx in tx0..tx1 {
                if grid[ty][tx] != 1 {
                    continue;
                }
                let x = tx as i32 * 16;
                let y = ty as i32 * 16;
                let h = (tx as u32 * 7 + ty as u32 * 13) as u32;
                let interior = ty > 0 && ty < mh - 1 && tx > 0 && tx < mw - 1;
                match map {
                    0 => {
                        if interior {
                            // Rumah-rumah di dalam kampung, bukan hanya di tepi peta.
                            if h % 3 == 0 {
                                self.hedge(x, y, h);
                            } else {
                                self.house(x, y, h);
                            }
                        } else if ty == 0 && tx % 3 == 0 {
                            self.house(x, y, h);
                        } else if ty == 0 || ty == mh - 1 {
                            self.hedge(x, y, h);
                        } else {
                            self.big_tree(x, y, h);
                        }
                    }
                    1 => {
                        if h % 3 == 0 {
                            self.mushrooms(x, y, h);
                        } else {
                            self.big_tree(x, y, h);
                        }
                    }
                    2 => self.lake_rocks(x, y, h),
                    3 => self.cave_wall(x, y, h),
                    4 => self.ruin_pillar(x, y, h),
                    6 => {
                        if ty == 0 {
                            self.house(x, y, h);
                        } else if interior && h % 4 == 0 {
                            self.house(x, y, h);
                        } else if h % 3 == 0 {
                            self.market_stall(x, y, h);
                        } else {
                            self.hedge(x, y, h);
                        }
                    }
                    7 => {
                        if ty >= 7 {
                            self.lake_rocks(x, y, h);
                        } else if h % 4 == 0 {
                            self.house(x, y, h);
                        } else if h % 4 == 1 {
                            self.lantern_post(x, y);
                        } else {
                            self.hedge(x, y, h);
                        }
                    }
                    _ => self.prism_pillar(x, y, h),
                }
            }
        }
    }

    fn market_stall(&mut self, x: i32, y: i32, _h: u32) {
        // Tenda bergaris dengan meja kayu dan dagangan kecil.
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 3, 14, 4, [176, 66, 54, 255]);
        for i in (2..14).step_by(4) {
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + i, y + 3, 2, 4, [238, 222, 190, 255]);
        }
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 7, 1, 7, [90, 62, 36, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 13, y + 7, 1, 7, [90, 62, 36, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 8, 12, 6, [110, 76, 44, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 8, 12, 2, [150, 106, 60, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 11, 3, 2, [210, 160, 70, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 11, 3, 2, [120, 180, 140, 255]);
    }

    fn lantern_post(&mut self, x: i32, y: i32) {
        // Tiang lentera pelabuhan dengan cahaya hangat yang tembus gelap.
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 6, 2, 9, [56, 48, 42, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 2, 4, 4, [255, 214, 130, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 3, 2, 2, [255, 250, 220, 255]);
        gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y - 1, 12, 12, [255, 214, 130, 255], 34);
    }

    fn big_tree(&mut self, x: i32, y: i32, h: u32) {
        let sway = ((self.anim_frame() / 24 + h) % 3) as i32 - 1;
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 8, 3, 8, [88, 58, 34, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 12, 3, 4, [66, 42, 24, 255]);
        let leaf = if h % 2 == 0 { [48, 120, 64, 255] } else { [40, 104, 56, 255] };
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2 + sway, y + 3, 12, 7, leaf);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4 + sway, y + 1, 8, 3, leaf);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4 + sway, y + 3, 8, 1, [104, 192, 104, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3 + sway, y + 6, 10, 1, [32, 84, 48, 255]);
    }

    fn house(&mut self, x: i32, y: i32, h: u32) {
        let (roof, roof_hi) = match h % 3 {
            0 => ([168, 64, 58, 255], [224, 110, 96, 255]),
            1 => ([64, 92, 140, 255], [104, 150, 200, 255]),
            _ => ([70, 116, 84, 255], [112, 170, 118, 255]),
        };
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 8, 14, 8, [234, 222, 196, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 15, 14, 1, [176, 154, 124, 255]);
        for k in 0..6 {
            let w = 16 - k * 2;
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + k, y + 2 + k, w, 1, roof);
        }
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 3, 12, 1, roof_hi);
        if h % 2 == 0 {
            // Cerobong asap kecil.
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 11, y, 2, 4, [120, 108, 96, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 11, y, 2, 1, [90, 80, 72, 255]);
        }
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 11, 4, 5, [92, 60, 36, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 12, 2, 3, [140, 96, 56, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 9, 3, 3, [124, 192, 232, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 9, 3, 3, [124, 192, 232, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 9, 1, 1, [220, 245, 255, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 9, 1, 1, [220, 245, 255, 255]);
    }

    fn hedge(&mut self, x: i32, y: i32, h: u32) {
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + 9, 16, 5, [52, 120, 64, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + 9, 16, 1, [96, 180, 96, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + 13, 16, 1, [32, 84, 48, 255]);
        if h % 2 == 0 {
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 7, 2, 2, [232, 112, 160, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 8, 2, 2, [255, 220, 120, 255]);
        }
    }

    fn mushrooms(&mut self, x: i32, y: i32, h: u32) {
        let cx = x + 4 + (h % 8) as i32;
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx, y + 9, 2, 5, [234, 226, 200, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx - 2, y + 7, 6, 3, [200, 64, 72, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx - 1, y + 7, 2, 1, [255, 220, 220, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx + 6, y + 11, 2, 3, [234, 226, 200, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx + 5, y + 9, 4, 2, [160, 96, 200, 255]);
    }

    fn lake_rocks(&mut self, x: i32, y: i32, h: u32) {
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 10, 12, 6, [104, 118, 130, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 9, 9, 2, [146, 162, 172, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 13, 8, 2, [72, 84, 96, 255]);
        for k in 0..3 {
            let bx = x + 4 + k * 4 + (h % 2) as i32;
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, bx, y + 3, 1, 8, [64, 144, 88, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, bx, y + 2, 1, 2, [120, 96, 52, 255]);
        }
    }

    fn cave_wall(&mut self, x: i32, y: i32, h: u32) {
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 4, 14, 12, [58, 44, 76, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 5, 10, 2, [84, 66, 106, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 9, 8, 3, [42, 30, 58, 255]);
        if h % 3 == 0 {
            let pulse = if (self.anim_frame() / 10 + h) % 3 == 0 {
                [200, 250, 255, 255]
            } else {
                [120, 220, 255, 255]
            };
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 7, 3, 7, pulse);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 5, 1, 2, pulse);
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 5, 7, 9, [130, 230, 255, 255], 30);
        }
    }

    fn ruin_pillar(&mut self, x: i32, y: i32, h: u32) {
        let tall = 6 + (h % 6) as i32;
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 16 - tall, 8, tall, [198, 170, 118, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 16 - tall, 2, tall, [232, 208, 154, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 16 - tall, 2, tall, [158, 130, 86, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 14, 10, 2, [172, 144, 98, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 12, 6, 2, [120, 96, 62, 255]);
        if h % 2 == 0 {
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 16 - tall, 3, 2, [88, 132, 72, 255]);
        }
    }

    fn prism_pillar(&mut self, x: i32, y: i32, h: u32) {
        for k in 0..12u32 {
            let c = match (k + h) % 3 {
                0 => [180, 240, 255, 255],
                1 => [200, 160, 255, 255],
                _ => [120, 110, 190, 255],
            };
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 3 + k as i32, 4, 1, c);
        }
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 15, 8, 1, [90, 84, 140, 255]);
        let glow = if (self.anim_frame() / 12 + h) % 2 == 0 { 60 } else { 24 };
        gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 1, 6, 14, [200, 220, 255, 255], glow);
    }

    fn draw_ambient(&mut self) {
        let f = self.anim_frame() as i32;
        let map = self.map_idx;
        let grid = &MAPS[map].grid;
        let (tx0, ty0, tx1, ty1) = self.field_tile_range(&MAPS[map]);
        for ty in ty0..ty1 {
            for tx in tx0..tx1 {
                let (px, py) = (tx as i32 * 16, ty as i32 * 16);
                match grid[ty][tx] {
                    // Wind zone: garis dorong bergerak ke kanan (arah vektor w).
                    3 => {
                        let phase = (f * 2) % 16;
                        for k in 0..2 {
                            let x = px + (phase + k * 7) % 16;
                            let y = py + k * 6 + 3;
                            gfx::rect_blend(
                                &mut self.world_buf,
                                self.world_stride,
                                self.world_height,
                                x,
                                y,
                                5,
                                1,
                                [235, 245, 255, 255],
                                110,
                            );
                        }
                    }
                    // Lantai es: kilau sesekali.
                    2 => {
                        if f % 50 < 7 {
                            let seed =
                                (tx as u32 * 37 + ty as u32 * 91 + self.frame / 50) as i32;
                            let sx = px + (seed * 7 % 13) + 1;
                            let sy = py + (seed * 13 % 13) + 1;
                            gfx::rect_blend(
                                &mut self.world_buf,
                                self.world_stride,
                                self.world_height,
                                sx,
                                sy,
                                2,
                                1,
                                [255, 255, 255, 255],
                                150,
                            );
                        }
                    }
                    // Air: gelombang menyambung antar petak, buih hanya di tepi darat.
                    6 => self.draw_water(tx, ty, &MAPS[self.map_idx], f / 8),
                    _ => {}
                }
            }
        }
    }

    /// Sisi petak yang berbatasan dengan darat: bit 1 kiri, 2 kanan, 4 atas, 8 bawah.
    fn shore_edges(map: &world::MapDef, tx: usize, ty: usize) -> u8 {
        let grid = map.grid;
        let mut edges = 0;
        if tx > 0 && grid[ty][tx - 1] != 6 {
            edges |= 1;
        }
        if tx + 1 < map.w && grid[ty][tx + 1] != 6 {
            edges |= 2;
        }
        if ty > 0 && grid[ty - 1][tx] != 6 {
            edges |= 4;
        }
        if ty + 1 < map.h && grid[ty + 1][tx] != 6 {
            edges |= 8;
        }
        edges
    }

    /// Ada petak air di sebelah petak ini?
    fn touches_water(map: &world::MapDef, tx: usize, ty: usize) -> bool {
        let grid = map.grid;
        (tx > 0 && grid[ty][tx - 1] == 6)
            || (tx + 1 < map.w && grid[ty][tx + 1] == 6)
            || (ty > 0 && grid[ty - 1][tx] == 6)
            || (ty + 1 < map.h && grid[ty + 1][tx] == 6)
    }

    /// Warna detail tanah per wilayah: (gelap, terang).
    fn ground_palette(theme: u8) -> ([u8; 4], [u8; 4]) {
        match theme {
            1 => ([32, 88, 48, 255], [110, 176, 108, 255]),
            2 => ([40, 96, 88, 255], [124, 190, 176, 255]),
            3 => ([48, 40, 70, 255], [116, 136, 166, 255]),
            4 => ([96, 76, 48, 255], [190, 164, 118, 255]),
            5 => ([64, 56, 100, 255], [148, 138, 210, 255]),
            6 => ([96, 72, 44, 255], [198, 156, 104, 255]),
            7 => ([56, 92, 84, 255], [136, 196, 184, 255]),
            _ => ([56, 130, 64, 255], [134, 204, 124, 255]),
        }
    }

    /// Air: puncak gelombang memakai posisi x global supaya tidak putus di batas
    /// petak. Buih hanya digambar pada sisi yang menghadap darat.
    fn draw_water(&mut self, tx: usize, ty: usize, map: &world::MapDef, phase: i32) {
        let (px, py) = (tx as i32 * 16, ty as i32 * 16);
        for (row, alpha) in [(4, 95u8), (11, 70)] {
            for x in 0..16 {
                if (px + x + phase).rem_euclid(6) < 2 {
                    gfx::rect_blend(
                        &mut self.world_buf,
                        self.world_stride,
                        self.world_height,
                        px + x,
                        py + row,
                        1,
                        1,
                        [150, 205, 245, 255],
                        alpha,
                    );
                }
            }
        }
        let edges = Self::shore_edges(map, tx, ty);
        let foam = [246, 251, 255, 255];
        let shallow = [120, 190, 240, 255];
        if edges & 1 != 0 {
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px, py + 2, 1, 12, foam, 190);
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 1, py + 3, 1, 10, shallow, 60);
        }
        if edges & 2 != 0 {
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 15, py + 2, 1, 12, foam, 190);
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 14, py + 3, 1, 10, shallow, 60);
        }
        if edges & 4 != 0 {
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 2, py, 12, 1, foam, 190);
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 3, py + 1, 10, 1, shallow, 60);
        }
        if edges & 8 != 0 {
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 2, py + 15, 12, 1, foam, 190);
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px + 3, py + 14, 10, 1, shallow, 60);
        }
        // Daun teratai di tengah kolam; diam agar tidak menambah derau gerak.
        let h = tx as u32 * 31 + ty as u32 * 57;
        if edges == 0 && h % 5 == 0 {
            let (lx, ly) = (px + 4 + (h % 6) as i32, py + 5 + (h / 6 % 5) as i32);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, lx, ly, 5, 2, [80, 160, 96, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, lx + 1, ly - 1, 3, 1, [104, 188, 116, 255]);
            if h % 15 == 0 {
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, lx + 2, ly - 2, 1, 1, [244, 168, 204, 255]);
            }
        }
    }

    /// Detail tanah terbuka: rumpun rumput, kerikil, dan gelagah di tepi air.
    /// Hanya digambar di petak non-solid sehingga collision tidak berubah.
    fn draw_ground_detail(&mut self) {
        let map = self.map_idx;
        let grid = &MAPS[map].grid;
        let (tx0, ty0, tx1, ty1) = self.field_tile_range(&MAPS[map]);
        for ty in ty0..ty1 {
            for tx in tx0..tx1 {
                if matches!(grid[ty][tx], 1 | 3 | 4 | 6 | 7) {
                    continue;
                }
                let h = tx as u32 * 73 + ty as u32 * 151 + map as u32 * 17;
                let (px, py) = (tx as i32 * 16, ty as i32 * 16);
                if Self::touches_water(&MAPS[map], tx, ty) && h % 2 == 0 {
                    self.reed(px, py, h, map as u8);
                } else {
                    match h % 5 {
                        0 => self.grass_tuft(px, py, h, map as u8),
                        1 => self.pebble(px, py, h),
                        _ => {}
                    }
                }
            }
        }
    }

    fn grass_tuft(&mut self, px: i32, py: i32, h: u32, theme: u8) {
        let (dark, light) = Self::ground_palette(theme);
        let (x, y) = (px + 2 + (h % 11) as i32, py + 5 + (h / 7 % 8) as i32);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 1, 3, dark);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 1, 1, 3, dark);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 2, 1, 2, light);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y, 1, 1, light);
    }

    fn pebble(&mut self, px: i32, py: i32, h: u32) {
        let (x, y) = (px + 3 + (h % 9) as i32, py + 6 + (h / 5 % 7) as i32);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 3, 2, [96, 96, 104, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 2, 1, [154, 154, 164, 255]);
    }

    fn reed(&mut self, px: i32, py: i32, h: u32, theme: u8) {
        let (dark, light) = Self::ground_palette(theme);
        let x = px + 3 + (h % 10) as i32;
        let base = py + 14;
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, base - 7, 1, 7, dark);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, base - 9, 1, 2, [150, 110, 60, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, base - 5, 1, 5, light);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, base - 1, 3, 1, dark);
    }

    /// Suasana lapangan: tint per wilayah, partikel, dan gelap gua.
    fn draw_field_overlay(&mut self) {
        let map = self.map_idx;
        // Saat reduced motion, partikel dan cuaca dibekukan di fase yang sama.
        let f = if self.reduced_battle_motion { 0 } else { self.frame };
        match map {
            0 => {
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [255, 220, 170, 255], 10);
                for i in 0..8u32 {
                    let seed = i * 61 + 5;
                    let x = ((seed * 43 + f / 3) % 240) as i32;
                    let y = ((seed * 29 + f / 7) % 160) as i32;
                    let a = if (f / 10 + i) % 3 == 0 { 150 } else { 60 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 1, 1, [255, 240, 190, 255], a);
                }
            }
            1 => {
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [80, 160, 90, 255], 12);
                for i in 0..10u32 {
                    let seed = i * 83 + 17;
                    let x = ((seed * 31 + f / 2) % 240) as i32;
                    let y = ((seed * 47 + f / 2) % 160) as i32;
                    let c = if i % 2 == 0 { [180, 230, 130, 255] } else { [120, 200, 110, 255] };
                    let a = if (f / 7 + i) % 4 == 0 { 210 } else { 70 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 2, 1, c, a);
                }
                // Hujan rimbun: garis miring pendek yang jatuh cepat.
                for i in 0..24u32 {
                    let seed = i * 37 + 11;
                    let x = ((seed * 29 + f) % 248) as i32 - 4;
                    let y = ((seed * 53 + f * 3) % 176) as i32 - 12;
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 2, 6, [220, 240, 255, 255], 200);
                }
            }
            2 => {
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [120, 190, 240, 255], 10);
                for i in 0..9u32 {
                    let seed = i * 71 + 23;
                    let x = ((seed * 41 + f / 2) % 240) as i32;
                    let y = ((seed * 33 + f / 4) % 160) as i32;
                    let a = if (f / 9 + i) % 3 == 0 { 220 } else { 60 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 2, 1, [235, 250, 255, 255], a);
                }
            }
            4 => {
                // Reruntuhan: debu batu pasir dan sisa cahaya kuno.
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [230, 190, 120, 255], 12);
                for i in 0..9u32 {
                    let seed = i * 73 + 11;
                    let x = ((seed * 37 + f / 3) % 240) as i32;
                    let y = ((seed * 41 + f / 6) % 160) as i32;
                    let a = if (f / 9 + i) % 3 == 0 { 170 } else { 55 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 1, 1, [255, 220, 150, 255], a);
                }
            }
            5 => {
                // Menara Prisma: kilau ungu-biru yang bergeser.
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [160, 150, 255, 255], 12);
                for i in 0..9u32 {
                    let seed = i * 59 + 7;
                    let x = ((seed * 43 + f / 2) % 240) as i32;
                    let y = ((seed * 31 + f / 5) % 160) as i32;
                    let c = if i % 2 == 0 { [180, 240, 255, 255] } else { [240, 180, 255, 255] };
                    let a = if (f / 7 + i) % 3 == 0 { 200 } else { 60 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 2, 1, c, a);
                }
                // Butir salju yang melayang turun perlahan.
                for i in 0..14u32 {
                    let seed = i * 41 + 13;
                    let drift = ((f / 30 + i) % 5) as i32 - 2;
                    let x = ((seed * 33) as i32 + drift).rem_euclid(240);
                    let y = ((seed * 57 + f / 2) % 168) as i32 - 8;
                    let a = if i % 3 == 0 { 210 } else { 130 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 1, 1, [235, 245, 255, 255], a);
                }
            }
            6 => {
                // Pasar Titik: cahaya lentera warung dan serbuk kayu.
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [255, 205, 140, 255], 12);
                for i in 0..9u32 {
                    let seed = i * 61 + 19;
                    let x = ((seed * 37 + f / 3) % 240) as i32;
                    let y = ((seed * 43 + f / 5) % 160) as i32;
                    let a = if (f / 10 + i) % 3 == 0 { 170 } else { 55 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 1, 1, [255, 230, 180, 255], a);
                }
            }
            7 => {
                // Pelabuhan Titik: semilir laut dan buih di tepi dermaga.
                gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, HEIGHT as i32, [120, 200, 210, 255], 10);
                for i in 0..9u32 {
                    let seed = i * 53 + 31;
                    let x = ((seed * 41 + f / 2) % 240) as i32;
                    let y = ((seed * 29 + f / 4) % 160) as i32;
                    let a = if (f / 8 + i) % 3 == 0 { 190 } else { 55 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 2, 1, [190, 240, 245, 255], a);
                }
            }
            _ => {
                for i in 0..7u32 {
                    let seed = i * 67 + 9;
                    let x = ((seed * 39 + f / 4) % 240) as i32;
                    let y = ((seed * 51 + f / 5) % 160) as i32;
                    let a = if (f / 12 + i) % 3 == 0 { 160 } else { 50 };
                    gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, x, y, 1, 1, [150, 220, 255, 255], a);
                }
            }
        }
        // Lingkaran cahaya: makin kecil radiusnya, makin sempit pandangan.
        let px = self.player_pos.x as i32 + 8;
        let py = self.player_pos.y as i32 + 8;
        let (radius, alpha, color) = self.vision();
        gfx::vignette_around(
            &mut self.buffer,
            WIDTH,
            HEIGHT,
            px,
            py,
            radius,
            [color[0], color[1], color[2], 255],
            alpha,
        );
    }

    /// Aksesori khas tiap NPC: kakek bertongkat, anak bertopi, penjaga berhelm.
    fn draw_npc_details(&mut self, x: i32, y: i32, facing: gfx::Facing, variant: u8) {
        match variant {
            1 => {
                // Kakek Vektor: janggut putih dan tongkat berkilau.
                if facing != gfx::Facing::Up {
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 9, 6, 2, [238, 238, 230, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 11, 4, 1, [210, 210, 205, 255]);
                }
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 12, y + 5, 1, 10, [120, 84, 40, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 11, y + 4, 3, 2, [150, 220, 255, 255]);
                if (self.anim_frame() / 16) % 4 == 0 {
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 12, y + 2, 1, 1, [255, 255, 255, 255]);
                }
            }
            2 => {
                // Anak Vektor: topi jerami dan tas kecil.
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 4, 10, 2, [235, 200, 90, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 2, 6, 2, [245, 214, 110, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 12, y + 10, 3, 4, [150, 100, 50, 255]);
            }
            4 => {
                // Penjaga penginapan: celemek dan saku.
                if facing != gfx::Facing::Up {
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 9, 6, 5, [240, 221, 180, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 11, 3, 2, [170, 133, 93, 255]);
                }
            }
            _ => {
                // Penjaga Kristal: helm dan tombak.
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 4, 8, 2, [150, 160, 190, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 2, 6, 2, [190, 200, 225, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 13, y + 2, 1, 13, [140, 110, 70, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 12, y + 1, 3, 2, [170, 240, 255, 255]);
            }
        }
    }

    fn draw_battle(&mut self) {
        let Some(b) = self.battle.as_ref() else { return; };
        let (enemy_hp, enemy_max, ap, bp) = (b.enemy_hp, b.enemy_max, b.ap, b.bp);
        let (phase, timer, order, turn) = (b.phase, b.timer, &b.order, b.turn);
        let active = order.get(turn).copied();
        let gold = [255, 219, 136, 255];
        let ice = [107, 229, 252, 255];
        let (strike_ready, parry_window, dodge_window) = (self.strike_ready(timer), self.parry_window(), self.dodge_window());
        let reduced = self.reduced_battle_motion;
        let anim_frame = if reduced { 0 } else { self.frame };
        let camera = if reduced { 0 } else { match phase {
            BattlePhase::Intro => timer as i32 / 3,
            BattlePhase::PlayerPrep => -i32::from(STRIKE_TIME - timer) / 3,
            BattlePhase::PlayerAnim => -i32::from(timer) / 3,
            BattlePhase::EnemyWindup => (45 - i32::from(timer)) / 4,
            BattlePhase::EnemyAnim => i32::from(timer) / 3,
            _ => 0,
        }};
        let mut stage = battle_art::Stage(&mut self.buffer);
        stage.backdrop(self.map_idx, camera, anim_frame, reduced);
        let spots = [(60, 40), (93, 49), (60, 72), (93, 81)];
        let mut actor_pos = (82, 70);
        let mut heal_pos = actor_pos;
        let mut target_pos = (spots[b.target].0 + camera + 16, spots[b.target].1 + 17);
        for (i, ally) in self.allies.iter().enumerate() {
            let (x, y) = spots[i];
            let acting = active == Some(BattleActor::Ally(i));
            let attacking = matches!(b.effect, SkillKind::Attack | SkillKind::Heavy);
            let slide = if reduced { 0 } else { match phase {
                BattlePhase::PlayerPrep if acting => (STRIKE_TIME - timer) as i32,
                BattlePhase::PlayerAnim if acting && attacking => i32::from(timer) * 2,
                BattlePhase::EnemyAnim if i == b.target && b.reaction == Reaction::Dodge => -i32::from(timer) / 2,
                _ => 0,
            }};
            let (x, y) = (x + camera + slide, y);
            stage.floor_shadow(x + 2, y + 30, 27);
            if ally.downed {
                stage.veil(x + 8, y + 22, 17, 4, [169, 110, 129, 255], 175);
                continue;
            }
            let bob = Self::breath(anim_frame + i as u32 * 11, 50);
            if acting && matches!(phase, BattlePhase::Menu | BattlePhase::PlayerPrep) {
                let tier = if phase == BattlePhase::Menu { b.boost } else { b.boost_fx };
                stage.boost_aura((x + 16, y + 16), tier, anim_frame);
            }
            let pose = b.visual_pose(i, reduced);
            party_art::draw_pose(
                &mut stage, x + 4, y + 7 - bob, ally.variant, pose,
            );
            if acting {
                actor_pos = (x + 16, y + 16);
                stage.block(x + 13, y - 6, 6, 2, gold);
                stage.block(x + 15, y - 4, 2, 2, gold);
            }
            if i == b.target {
                target_pos = (x + 16, y + 17);
            }
            if i == b.heal_target {
                heal_pos = (x + 16, y + 16);
            }
            if ally.guarding {
                stage.halo((x + 17, y + 18), 16, ice, 90, true);
            }
        }

        let ex = if reduced { 166 } else { 166 + camera - match phase {
            BattlePhase::EnemyWindup => (45 - i32::from(timer)) / 2,
            BattlePhase::EnemyAnim => (i32::from(timer) - 13).max(0) * 3,
            _ => 0,
        } + if matches!(phase, BattlePhase::PlayerAnim | BattlePhase::EnemyAnim) && timer > 25 {
            i32::from(timer % 4) - 2
        } else { 0 }};
        let enemy_pose = b.enemy_pose(reduced);
        let ey = 57 - if enemy_pose == battle_art::MonsterPose::Broken { 0 } else { Self::breath(anim_frame, 46) };
        let foe_pos = (ex + 20, ey + 17);
        stage.floor_shadow(ex + 2, ey + 37, 37);
        if b.kind == 3 {
            stage.trainer_pose(ex - 5, ey - 9, enemy_pose);
        } else {
            stage.monster_pose(ex, ey, b.kind, anim_frame, !reduced && phase == BattlePhase::PlayerAnim && timer >= 28 && matches!(b.effect, SkillKind::Attack | SkillKind::Heavy), enemy_pose);
        }
        if enemy_pose == battle_art::MonsterPose::Broken {
            // A still stun crown stays outside the sprite, including its recovery turn.
            // The previous central spark burst hid the folded wings at native resolution.
            for i in 0..3 {
                let (x, y) = (ex + 9 + i * 10, ey - 8 - if i == 1 { 3 } else { 0 });
                stage.block(x - 2, y, 5, 1, gold);
                stage.block(x, y - 2, 1, 5, gold);
            }
        }
        match phase {
            BattlePhase::Intro => {
                stage.veil(0, 0, 240, 160, [12, 17, 25, 255], (timer * 4) as u8);
                stage.halo((120, 76), 14 + (50 - timer) as i32 / 2, gold, (timer * 5) as u8, true);
            }
            BattlePhase::PlayerPrep => {
                let color = match b.strike_timing {
                    Some(true) => ice,
                    Some(false) => [198, 120, 130, 255],
                    None if strike_ready => gold,
                    None => [163, 185, 201, 255],
                };
                stage.halo(foe_pos, 15 + i32::from(timer), color, 230, true);
                if strike_ready && b.strike_timing.is_none() {
                    stage.halo(foe_pos, 15, gold, 225, false);
                }
            }
            BattlePhase::PlayerAnim => {
                let age = 30 - i32::from(timer);
                let impact = if b.effect == SkillKind::Heal { heal_pos } else { foe_pos };
                if reduced && b.boost_fx > 0 {
                    stage.halo(impact, 15 + i32::from(b.boost_fx) * 3, gold, 120, true);
                } else {
                    stage.boost_impact(impact, b.boost_fx, age);
                }
                match b.effect {
                    SkillKind::Attack => {
                        let color = if active == Some(BattleActor::Ally(3)) { ice } else { gold };
                        stage.slash(foe_pos, age, color, false);
                        stage.impact(foe_pos, age, color, false, reduced);
                    }
                    SkillKind::Heavy => {
                        let color = if active == Some(BattleActor::Ally(1)) { [255, 125, 71, 255] } else { [230, 185, 245, 255] };
                        stage.slash(foe_pos, age, color, true);
                        stage.halo(foe_pos, 10 + age, color, (230 - age * 8).max(0) as u8, false);
                        stage.impact(foe_pos, age, color, true, reduced);
                    }
                    SkillKind::Heal => stage.heal_bloom(heal_pos, age, reduced),
                    SkillKind::Guard => stage.halo(actor_pos, 16 + age / 4, ice, (255 - age * 5) as u8, true),
                }
            }
            BattlePhase::EnemyWindup => {
                let color = if timer <= parry_window { gold } else if timer <= dodge_window { ice } else { [255, 155, 126, 255] };
                stage.halo(target_pos, 17 + i32::from(timer) / 3, color, 215, true);
                stage.block(ex + 19, ey - 13, 2, 7, color);
                stage.block(ex + 19, ey - 4, 2, 2, color);
            }
            BattlePhase::EnemyAnim => {
                let age = 35 - i32::from(timer);
                match b.reaction {
                    Reaction::Parry => {
                        stage.halo(target_pos, 12 + age, ice, (240 - age * 7).max(0) as u8, true);
                        stage.slash(foe_pos, age, gold, true);
                    }
                    Reaction::Dodge => stage.sparks(target_pos, age, ice),
                    _ => stage.slash(target_pos, age, [255, 116, 105, 255], true),
                }
            }
            BattlePhase::Broken => {
                let age = 35 - i32::from(timer);
                stage.break_burst((ex + 20, ey + 17), age, reduced);
            }
            BattlePhase::Won => {
                let age = 40 - i32::from(timer);
                stage.victory((120, 92), age, reduced);
            }
            _ => {}
        }

        // Leave the status strip and turn timeline stationary while the stage moves.
        if self.external_battle_hud {
            return;
        }
        stage.veil(0, 0, 240, 34, [12, 18, 29, 255], 205);
        stage.block(0, 34, 240, 1, [96, 100, 104, 255]);
        stage.block(168, 6, 64, 8, [20, 20, 30, 255]);
        stage.block(169, 7, 62, 6, [60, 20, 25, 255]);
        let ew = (62.0 * enemy_hp as f32 / enemy_max as f32).clamp(0.0, 62.0) as i32;
        stage.block(169, 7, ew, 6, [232, 101, 110, 255]);
        for pip in 0..BREAK_MAX {
            let color = if pip < b.break_gauge { gold } else { [58, 64, 77, 255] };
            stage.block(170 + i32::from(pip) * 20, 18, 17, 3, color);
        }
        // Ikon kelemahan: terang setelah terkena, gelap selama belum terungkap.
        let mut wx = 170;
        for bit in [WEAK_ATTACK, WEAK_HEAVY] {
            if b.weak & bit == 0 {
                continue;
            }
            let color = if b.revealed & bit != 0 {
                gold
            } else {
                [58, 64, 77, 255]
            };
            stage.block(wx, 24, 6, 6, [20, 20, 30, 255]);
            stage.block(wx + 1, 25, 4, 4, color);
            wx += 9;
        }

        for (i, actor) in order.iter().enumerate() {
            let x = 6 + i as i32 * 9;
            let col = match actor {
                BattleActor::Ally(idx) => match self.allies[*idx].variant {
                    1 => [90, 150, 230, 255],
                    2 => [90, 200, 120, 255],
                    3 => [180, 110, 230, 255],
                    4 => [80, 200, 210, 255],
                    _ => [230, 120, 90, 255],
                },
                BattleActor::Enemy => [220, 70, 70, 255],
            };
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, 6, 6, 6, [20, 20, 30, 255]);
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 1, 7, 4, 4, col);
            if Some(*actor) == active {
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x - 1, 5, 8, 8, [255, 255, 255, 255]);
                gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, 6, 6, 6, col);
            }
        }

        for (i, ally) in self.allies.iter().enumerate() {
            let x = 6 + (i as i32 % 2) * 60;
            let y = 18 + (i as i32 / 2) * 9;
            let col = match ally.variant {
                1 => [90, 150, 230, 255],
                2 => [90, 200, 120, 255],
                3 => [180, 110, 230, 255],
                4 => [80, 200, 210, 255],
                _ => [230, 120, 90, 255],
            };
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, y, 6, 6, col);
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 8, y + 1, 50, 4, [20, 20, 30, 255]);
            let w = (50.0 * ally.hp as f32 / ally.max_hp as f32).clamp(0.0, 50.0) as i32;
            let hp_col = if ally.downed {
                [70, 40, 50, 255]
            } else if ally.hp * 3 < ally.max_hp {
                [230, 90, 70, 255]
            } else {
                [90, 200, 120, 255]
            };
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 8, y + 1, w, 4, hp_col);
        }

        for i in 0..MAX_AP {
            let x = 130 + i * 8;
            let c = if i < ap {
                [90, 180, 250, 255]
            } else {
                [40, 45, 60, 255]
            };
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, 18, 6, 6, c);
        }
        for i in 0..MAX_BP {
            let x = 130 + i * 8;
            let c = if i < bp {
                [250, 210, 90, 255]
            } else {
                [40, 45, 60, 255]
            };
            gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, 28, 6, 6, c);
        }
    }

    fn draw_enemies(&mut self) {
        let enemies = self.enemies.clone();
        let f = self.anim_frame();
        let pcx = self.player_pos.x + 8.0;
        let pcy = self.player_pos.y + 8.0;
        let (vision, _, _) = self.vision();
        for e in &enemies {
            // Musuh di luar lingkaran cahaya atau di balik penghalang tidak digambar.
            let dx = e.pos.x + 8.0 - pcx;
            let dy = e.pos.y + 8.0 - pcy;
            if (dx * dx + dy * dy).sqrt() > vision + 4.0 {
                continue;
            }
            if !self.sight_clear(pcx, pcy, e.pos.x + 8.0, e.pos.y + 8.0) {
                continue;
            }
            let hop = match e.kind {
                0 => {
                    let p = (f + e.pos.x as u32) % 40;
                    if p < 6 {
                        2
                    } else {
                        0
                    }
                }
                1 => {
                    if (f / 12) % 2 == 0 {
                        1
                    } else {
                        0
                    }
                }
                _ => {
                    if (f / 6) % 2 == 0 {
                        1
                    } else {
                        0
                    }
                }
            };
            let (x, y) = (e.pos.x as i32, e.pos.y as i32 - hop);
            let x = if e.state == EnemyState::Windup {
                x + if (f / 3) % 2 == 0 { 1 } else { -1 }
            } else {
                x
            };
            let base = match e.kind {
                1 => [90, 200, 230, 255],
                5 => [97, 246, 188, 255],
                world::SIDE_QUEST_BOSS_KIND => [235, 190, 92, 255],
                2 => [150, 90, 200, 255],
                _ => [90, 180, 90, 255],
            };
            let body = match e.state {
                EnemyState::Windup => [230, 130, 60, 255],
                EnemyState::Stunned => [120, 160, 230, 255],
                EnemyState::Chase => base,
            };
            gfx::shadow(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 14);
            match e.kind {
                1 | 5 | 6 => {
                    gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 2, 12, 12, body, 50);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 2, 2, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 4, 6, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 6, 10, 4, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 10, 6, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 12, 2, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 6, 2, 2, [255, 255, 255, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 6, 2, 2, [255, 255, 255, 255]);
                }
                2 => {
                    let flap = if (f / 6) % 2 == 0 { 0 } else { 2 };
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 5, 4, 6, [30, 30, 40, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 4 - flap, 4, 3 + flap, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 4 - flap, 4, 3 + flap, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 7, 3, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 10, y + 7, 3, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 3, 3, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 3, 3, 2, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 6, 2, 2, [255, 80, 80, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 8, y + 6, 2, 2, [255, 80, 80, 255]);
                }
                4 => {
                    // Penjaga Prisma: berlian berfaset dengan inti bercahaya.
                    let glow = if (f / 8) % 2 == 0 { 46 } else { 24 };
                    gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y, 14, 16, [140, 220, 255, 255], glow);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 1, 4, 14, [110, 180, 240, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 3, 8, 10, [150, 210, 255, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 5, 12, 6, [120, 170, 235, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 5, 4, 4, [255, 255, 255, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 10, 2, 2, [220, 160, 255, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 10, 2, 2, [220, 160, 255, 255]);
                }
                _ => {
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 4, 12, 10, [30, 50, 30, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 5, 10, 8, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 4, y + 2, 8, 4, body);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 6, 2, 2, [255, 255, 255, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 9, y + 6, 2, 2, [255, 255, 255, 255]);
                }
            }
            if e.hp < e.max_hp {
                let w = (10 * e.hp / e.max_hp).clamp(0, 10);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y - 3, 12, 2, [60, 20, 20, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y - 2, w, 1, [230, 70, 70, 255]);
            }
            if e.state == EnemyState::Windup {
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y - 11, 2, 5, [255, 220, 80, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y - 5, 2, 2, [255, 220, 80, 255]);
            }
        }
    }

    fn draw_combat_fx(&mut self) {
        let cx = self.player_pos.x as i32 + 8;
        let cy = self.player_pos.y as i32 + 8;
        let base = self.player_dir.y.atan2(self.player_dir.x);
        if self.attack_timer > 0 {
            for i in 0..3 {
                let r = 14.0 + i as f32 * 4.0;
                for s in [-0.5f32, 0.0, 0.5] {
                    let a = base + s;
                    let x = cx + (a.cos() * r) as i32;
                    let y = cy + (a.sin() * r) as i32;
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 2, 2, [255, 255, 220, 255]);
                }
            }
        }
        if self.parry_timer > 0 {
            for s in [-0.7f32, -0.35, 0.0, 0.35, 0.7] {
                let a = base + s;
                let x = cx + (a.cos() * 12.0) as i32;
                let y = cy + (a.sin() * 12.0) as i32;
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 2, 2, [140, 200, 255, 255]);
            }
        }
    }

    fn draw_bars(&mut self) {
        let x = 6;
        let y = 6;
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, y, 64, 8, [20, 20, 30, 255]);
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 1, y + 1, 62, 6, [60, 20, 25, 255]);
        let hpw = (62.0 * self.hp as f32 / self.max_hp as f32).clamp(0.0, 62.0) as i32;
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 1, y + 1, hpw, 6, [220, 60, 70, 255]);

        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x, y + 10, 64, 8, [20, 20, 30, 255]);
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 1, y + 11, 62, 6, [30, 40, 60, 255]);
        let sw = (62.0 * self.stamina / 100.0).clamp(0.0, 62.0) as i32;
        gfx::rect(&mut self.buffer, WIDTH, HEIGHT, x + 1, y + 11, sw, 6, [90, 200, 230, 255]);
    }

    fn draw_objects(&mut self) {
        // Lempeng batu: menyala saat peti menekannya.
        for p in MAPS[self.map_idx].plates {
            let active = self.plate_active(p);
            let (x, y) = (p.x * 16 + 3, p.y * 16 + 3);
            let color = if active {
                [130, 230, 170, 255]
            } else {
                [120, 120, 150, 255]
            };
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 10, 10, [40, 40, 60, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 1, 8, 8, color);
        }

        // Gerbang yang masih tertutup.
        for g in MAPS[self.map_idx].gates {
            if self.gate_open(g) {
                continue;
            }
            for gy in 0..g.h {
                for gx in 0..g.w {
                    let x = (g.x + gx) * 16;
                    let y = (g.y + gy) * 16;
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y, 12, 16, [50, 50, 70, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y, 2, 16, [150, 150, 175, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 8, y, 2, 16, [150, 150, 175, 255]);
                    gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 13, y, 1, 16, [150, 150, 175, 255]);
                }
            }
        }

        // Peti kayu yang bisa didorong.
        for c in &self.crates {
            let (x, y) = (c.0 * 16 + 1, c.1 * 16 + 1);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 14, 14, [80, 50, 25, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 1, 12, 12, [165, 115, 55, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 6, 12, 2, [80, 50, 25, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 6, y + 1, 2, 12, [80, 50, 25, 255]);
        }

        // Peti hadiah.
        for chest in MAPS[self.map_idx].chests {
            let opened = self.flags & chest.flag != 0;
            let (x, y) = (chest.x * 16 + 2, chest.y * 16 + 4);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + 4, 12, 8, [110, 70, 30, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 1, y + 5, 10, 6, [150, 100, 45, 255]);
            if opened {
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 12, 3, [90, 55, 25, 255]);
            } else {
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 12, 5, [130, 85, 35, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 3, 2, 4, [240, 200, 80, 255]);
            }
        }

        // Papan petunjuk.
        for sign in MAPS[self.map_idx].signs {
            let (x, y) = (sign.x * 16, sign.y * 16);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 7, y + 9, 2, 6, [110, 70, 30, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 2, y + 3, 12, 7, [90, 60, 25, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 3, y + 4, 10, 5, [190, 140, 65, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + 5, y + 6, 6, 1, [90, 60, 25, 255]);
        }
    }

    /// Portal antarwilayah: bingkai batu dengan pusaran energi beranimasi.
    fn draw_portals(&mut self) {
        let f = self.anim_frame() as i32;
        let portals = MAPS[self.map_idx].portals;
        for p in portals {
            let (x, y, w, h) = (p.x, p.y, p.w, p.h);
            let (core, glow) = match p.target {
                0 => ([255, 226, 140, 255], [255, 190, 90, 255]),
                1 => ([150, 245, 170, 255], [90, 200, 120, 255]),
                2 => ([150, 225, 255, 255], [80, 170, 240, 255]),
                3 => ([200, 160, 255, 255], [140, 90, 220, 255]),
                4 => ([255, 190, 120, 255], [220, 130, 60, 255]),
                _ => ([255, 170, 230, 255], [220, 90, 190, 255]),
            };
            let cx = x + w / 2;
            let cy = y + h / 2;

            // Alas dan bingkai batu.
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + h - 3, w, 3, [52, 48, 66, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y + h - 3, w, 1, [96, 90, 118, 255]);
            let pillar = if w >= 24 { 4 } else { 3 };
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, pillar, h, [64, 60, 82, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + w - pillar, y, pillar, h, [64, 60, 82, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, w, 2, [64, 60, 82, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x, y, 1, h, [92, 88, 112, 255]);
            gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, x + w - pillar, y, 1, h, [92, 88, 112, 255]);

            // Rune di kedua pilar, berdenyut.
            let rune_alpha = 90 + ((f / 10) % 4) as u8 * 40;
            for k in 0..3 {
                let ry = y + 6 + k * ((h - 12).max(4) / 3);
                gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + 1, ry, 2, 2, core, rune_alpha);
                gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, x + w - 3, ry, 2, 2, core, rune_alpha);
            }

            // Pusaran energi: dua cincin elips berputar berlawanan arah.
            let rx = ((w - 2 * pillar) / 2 - 2).clamp(2, 12);
            let ry = ((h - 6) / 2 - 2).clamp(2, 12);
            for ring in 0..2 {
                let rr_x = rx - ring * 2;
                let rr_y = ry - ring * 2;
                if rr_x < 1 || rr_y < 1 {
                    continue;
                }
                let steps = 18 + ring * 6;
                for i in 0..steps {
                    let a = (i as f32 / steps as f32) * std::f32::consts::TAU
                        + f as f32 * 0.05 * if ring == 0 { 1.0 } else { -1.4 };
                    let px = cx as f32 + a.cos() * rr_x as f32;
                    let py = cy as f32 - 2.0 + a.sin() * rr_y as f32;
                    let alpha = if (i + f / 3) % 3 == 0 { 200 } else { 80 };
                    gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, px as i32, py as i32, 1, 1, glow, alpha);
                }
            }
            // Percikan yang mengorbit di tepi pusaran.
            for i in 0..4 {
                let a = f as f32 * 0.09 + i as f32 * std::f32::consts::TAU / 4.0;
                let px = cx as f32 + a.cos() * (rx as f32 - 1.0);
                let py = cy as f32 - 2.0 + a.sin() * (ry as f32 - 1.0);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, px as i32, py as i32, 2, 2, core);
            }
            // Inti cahaya di tengah pusaran.
            gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, cx - 1, cy - 3, 2, 2, core, 120);
        }
    }

    fn draw_crystal(&mut self) {
        if self.map_idx != 3 {
            return;
        }
        let f = self.anim_frame();
        let bob = ((f as f32 * 0.08).sin() * 2.0) as i32;
        let (cx, cy) = (212, 96 + bob);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx + 3, cy, 2, 2, [220, 250, 255, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx + 1, cy + 2, 6, 4, [120, 220, 255, 255]);
        gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, cx + 3, cy + 6, 2, 2, [80, 160, 220, 255]);
        gfx::rect_blend(&mut self.world_buf, self.world_stride, self.world_height, cx + 2, cy + 2, 2, 2, [255, 255, 255, 255], 220);
        let sparkle = (f / 12) % 4;
        gfx::rect_blend(
            &mut self.world_buf,
            self.world_stride,
            self.world_height,
            cx + 8 + sparkle as i32,
            cy - 2,
            1,
            1,
            [255, 255, 255, 255],
            160,
        );
    }

    fn render(&mut self) {
        if self.battle.is_some() {
            self.draw_battle();
            return;
        }
        self.render_world();
        self.blit_camera_view();
        self.render_screen_overlay();
        self.render_field_view();
    }

    /// Lapisan dunia: seluruhnya koordinat peta, digambar ke world_buf.
    fn render_world(&mut self) {
        if self.battle.is_some() {
            self.draw_battle();
            return;
        }
        let grid = &MAPS[self.map_idx].grid;
        let theme = self.map_idx as u8;
        // Culling: hanya petak yang masuk jendela kamera digambar.
        let (tx0, ty0, tx1, ty1) = self.field_tile_range(&MAPS[self.map_idx]);
        for ty in ty0..ty1 {
            for tx in tx0..tx1 {
                gfx::tile_themed(
                    &mut self.world_buf,
                    self.world_stride,
                    self.world_height,
                    tx as i32,
                    ty as i32,
                    grid[ty][tx],
                    theme,
                );
            }
        }

        self.draw_structures();
        self.draw_field_pack_props();
        self.draw_ambient();
        self.draw_ground_detail();
        self.draw_field_pack_effects();
        self.draw_objects();
        self.draw_wildlife();
        self.draw_enemies();
        // Langkah dianimasikan pada kaki, bukan dengan mengangkat badan.
        let bob = 0;

        let trainers_snapshot = self.trainers.clone();
        let (vision, _, _) = self.vision();
        for (i, t) in trainers_snapshot.iter().enumerate() {
            let (tx, ty) = (t.pos.x as i32, t.pos.y as i32);

            // Pengawas di luar lingkaran cahaya tidak terlihat.
            let tdx = t.pos.x + 8.0 - (self.player_pos.x + 8.0);
            let tdy = t.pos.y + 8.0 - (self.player_pos.y + 8.0);
            if (tdx * tdx + tdy * tdy).sqrt() > vision + 4.0 {
                continue;
            }

            // Kerucut pandang: visualisasi range + FOV yang dipakai trainer_can_see.
            let cone_color = if t.spotted {
                [255, 70, 70, 255]
            } else {
                [255, 226, 120, 255]
            };
            let cone_alpha = if t.spotted { 140 } else { 50 };
            gfx::cone(
                &mut self.world_buf,
                self.world_stride,
                self.world_height,
                tx as f32 + 8.0,
                ty as f32 + 8.0,
                t.dir.x,
                t.dir.y,
                72.0,
                std::f32::consts::PI / 6.0,
                cone_color,
                cone_alpha,
            );

            let tf = self.anim_frame();
            let tbob = if t.pause > 0 {
                Self::breath(tf, 40)
            } else {
                ((tf / 8 + i as u32) % 2) as i32
            };
            let sway = if t.pause > 0 && Self::breath(tf + 20, 40) == 1 { 1 } else { 0 };
            gfx::shadow(&mut self.world_buf, self.world_stride, self.world_height, tx + 3, ty + 14);
            gfx::trainer_variant(
                &mut self.world_buf,
                self.world_stride,
                self.world_height,
                tx + sway,
                ty - tbob,
                Self::facing(t.dir),
                (self.map_idx % 3) as u8 + 1,
            );
            if t.pause > 0 && Self::facing(t.dir) == gfx::Facing::Down && Self::blinking(self.frame) {
                self.draw_blink(tx + sway, ty - tbob);
            }

            if t.spotted {
                // Gelembung tanda seru ala GBA.
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, tx + 6, ty - 5, 3, 3, [32, 32, 48, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, tx + 4, ty - 16, 8, 12, [32, 32, 48, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, tx + 5, ty - 15, 6, 10, [255, 255, 255, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, tx + 7, ty - 13, 2, 5, [220, 40, 50, 255]);
                gfx::rect(&mut self.world_buf, self.world_stride, self.world_height, tx + 7, ty - 7, 2, 2, [220, 40, 50, 255]);
            }
        }

        for i in 0..self.npc_count() {
            let npc = self.npc_at(i);
            let nf = self.anim_frame();
            let nbob = Self::breath(nf, 44);
            let nsway = if Self::breath(nf + 22, 88) == 1 { 1 } else { 0 };
            let facing = Self::facing(Self::npc_look_dir(&npc, self.player_pos));
            gfx::shadow(&mut self.world_buf, self.world_stride, self.world_height, npc.x as i32 + 3, npc.y as i32 + 14);
            if let Some(sprite) = Self::npc_pack_sprite(npc.name) {
                gfx::npc_pack(
                    &mut self.world_buf,
                    self.world_stride,
                    self.world_height,
                    npc.x as i32 + nsway,
                    npc.y as i32 - nbob,
                    facing,
                    sprite,
                );
            } else {
                gfx::npc(
                    &mut self.world_buf,
                    self.world_stride,
                    self.world_height,
                    npc.x as i32 + nsway,
                    npc.y as i32 - nbob,
                    facing,
                    npc.variant,
                );
                if facing == gfx::Facing::Down && Self::blinking(self.frame) {
                    self.draw_blink(npc.x as i32 + nsway, npc.y as i32 - nbob);
                }
                // Aksesori NPC sesuai karakternya.
                self.draw_npc_details(npc.x as i32 + nsway, npc.y as i32 - nbob, facing, npc.variant);
            }
        }

        self.draw_portals();
        self.draw_crystal();

        let blink = self.invuln > 0 && (self.frame / 3) % 2 == 0;
        if !blink {
            let breathe = if self.moving { 0 } else { Self::breath(self.anim_frame(), 48) };
            let lean = 0;
            let lunge = if self.attack_timer > 0 {
                let d = self.player_dir.normalize();
                ((d.x * 2.0) as i32, (d.y * 2.0) as i32)
            } else {
                (0, 0)
            };
            gfx::shadow(
                &mut self.world_buf,
                self.world_stride,
                self.world_height,
                self.player_pos.x as i32 + 3,
                self.player_pos.y as i32 + 14,
            );
            let step = if self.moving && !self.reduced_battle_motion {
                ((self.frame / if self.sprinting { 3 } else { 6 }) % 4) as i32
            } else {
                -1
            };
            gfx::player_walk(
                &mut self.world_buf,
                self.world_stride,
                self.world_height,
                self.player_pos.x as i32 + lean + lunge.0,
                self.player_pos.y as i32 - bob - breathe + lunge.1,
                Self::facing(self.player_dir),
                step,
            );
        }

        self.draw_combat_fx();

    }

    /// Lapisan layar: atmosfer wilayah, kilat damage, bingkai deteksi, bar HUD.
    fn render_screen_overlay(&mut self) {
        // Lapisan waktu (pagi/siang/sore/malam) di atas dunia, di bawah HUD.
        if let Some((color, alpha)) = clock::tint(self.day_frame) {
            gfx::rect_blend(
                &mut self.buffer,
                WIDTH,
                HEIGHT,
                0,
                0,
                WIDTH as i32,
                HEIGHT as i32,
                color,
                alpha,
            );
        }
        if self.hurt_flash > 0 {
            gfx::rect_blend(
                &mut self.buffer,
                WIDTH,
                HEIGHT,
                0,
                0,
                WIDTH as i32,
                HEIGHT as i32,
                [220, 40, 50, 255],
                40,
            );
        }

        if self.spotted {
            let pulse = ((self.frame as f32 * 0.3).sin() * 0.5 + 0.5) as u8;
            let a = 50 + pulse / 2;
            let red = [220, 40, 50, 255];
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, WIDTH as i32, 2, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, HEIGHT as i32 - 2, WIDTH as i32, 2, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, 0, 0, 2, HEIGHT as i32, red, a);
            gfx::rect_blend(&mut self.buffer, WIDTH, HEIGHT, WIDTH as i32 - 2, 0, 2, HEIGHT as i32, red, a);
        }

        if !self.external_field_hud {
            self.draw_bars();
        }
    }
}

#[cfg(test)]
mod battle_tests {
    use super::*;

    fn enemy_windup() -> GameEngine {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(1, 112.0, 24.0);
        engine.start_trainer_battle(0);
        let battle = engine.battle.as_mut().unwrap();
        battle.phase = BattlePhase::EnemyWindup;
        battle.target = 1;
        battle.timer = 45;
        engine
    }

    fn battle_tick(engine: &mut GameEngine, input: u8) {
        engine.set_input(input);
        engine.update();
    }

    #[test]
    fn battle_action_pose_transitions_respect_reactions_and_reduced_motion() {
        use party_art::Pose;
        let mut engine = enemy_windup();
        let b = engine.battle.as_mut().unwrap();
        b.order = vec![BattleActor::Ally(0)];
        b.turn = 0;
        b.effect = SkillKind::Attack;
        b.phase = BattlePhase::PlayerPrep;
        assert_eq!(b.visual_pose(0, false), Pose::Windup);
        assert_eq!(b.visual_pose(1, false), Pose::Idle);
        b.phase = BattlePhase::PlayerAnim;
        for (timer, expected) in [(30, Pose::Strike), (18, Pose::Windup), (8, Pose::Idle)] {
            b.timer = timer;
            assert_eq!(b.visual_pose(0, false), expected);
            assert_eq!(b.visual_pose(0, true), Pose::Strike);
        }
        b.effect = SkillKind::Heal;
        b.timer = 30;
        assert_eq!(b.visual_pose(0, false), Pose::Recover);
        b.phase = BattlePhase::EnemyAnim;
        b.target = 1;
        for reaction in [Reaction::Dodge, Reaction::Parry, Reaction::Miss] {
            b.reaction = reaction;
            assert_eq!(b.visual_pose(1, false), if reaction == Reaction::Miss { Pose::Hit } else { Pose::Idle });
        }
        b.timer = 1;
        assert_eq!(b.visual_pose(1, false), Pose::Idle);
        assert_eq!(b.visual_pose(1, true), Pose::Hit);
    }

    #[test]
    fn enemy_pose_tracks_damage_parry_break_and_static_accessible_cues() {
        use battle_art::MonsterPose::*;
        let mut engine = enemy_windup();
        let b = engine.battle.as_mut().unwrap();
        assert_eq!(b.enemy_pose(false), Windup);
        b.phase = BattlePhase::EnemyAnim;
        b.timer = 30;
        b.reaction = Reaction::Miss;
        assert_eq!(b.enemy_pose(false), Strike);
        b.reaction = Reaction::Parry;
        assert_eq!(b.enemy_pose(false), Hit);
        b.timer = 1;
        assert_eq!(b.enemy_pose(false), Idle);
        assert_eq!(b.enemy_pose(true), Hit);
        b.phase = BattlePhase::PlayerAnim;
        b.timer = 30;
        b.effect = SkillKind::Heal;
        assert_eq!(b.enemy_pose(false), Idle);
        b.effect = SkillKind::Heavy;
        assert_eq!(b.enemy_pose(false), Hit);
        b.break_recovery = true;
        assert_eq!(b.enemy_pose(true), Broken);
        b.phase = BattlePhase::Broken;
        b.break_recovery = false;
        assert_eq!(b.enemy_pose(false), Broken);
    }

    #[test]
    fn break_indicator_leaves_the_enemy_silhouette_readable() {
        let mut engine = enemy_windup();
        let b = engine.battle.as_mut().unwrap();
        b.kind = 2;
        b.phase = BattlePhase::Broken;
        b.break_recovery = true;
        b.timer = 35;
        engine.reduced_battle_motion = true;
        engine.render();
        let mut sprite = vec![0; WIDTH * HEIGHT * 4];
        battle_art::Stage(&mut sprite).monster_pose(166, 57, 2, 0, false, battle_art::MonsterPose::Broken);
        for (expected, actual) in sprite.chunks_exact(4).zip(engine.buffer.chunks_exact(4)) {
            if expected[3] != 0 {
                assert_eq!(actual, expected, "Break cue must not paint over the slumped sprite");
            }
        }
    }

    #[test]
    fn battle_effects_do_not_paint_the_external_status_strip() {
        let mut engine = enemy_windup();
        engine.set_external_battle_hud(true);
        let top = |engine: &GameEngine| engine.buffer[..WIDTH * 35 * 4].to_vec();
        engine.battle.as_mut().unwrap().phase = BattlePhase::Lost;
        engine.battle.as_mut().unwrap().timer = 50;
        engine.render();
        let reference = top(&engine);
        for (label, phase, timer) in [
            ("kemenangan", BattlePhase::Won, 20u16),
            ("break", BattlePhase::Broken, 20),
        ] {
            let b = engine.battle.as_mut().unwrap();
            b.phase = phase;
            b.timer = timer;
            engine.render();
            assert_eq!(top(&engine), reference, "efek {label} menutup strip status");
        }
    }

    #[test]
    fn precise_parry_prevents_damage_and_counters() {
        let mut engine = enemy_windup();
        let hp = engine.allies[1].hp;
        for _ in 0..42 {
            battle_tick(&mut engine, 0);
        }
        battle_tick(&mut engine, BTN_P);
        for _ in 0..2 {
            battle_tick(&mut engine, 0);
        }
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(engine.allies[1].hp, hp);
        assert!(battle.enemy_hp < battle.enemy_max);
        assert_eq!(battle.ap, 4);
        // Parry harus memicu efek suara khas karakter yang menangkis.
        assert_eq!(engine.take_sfx(), 26 + engine.allies[1].variant);
    }

    #[test]
    fn dodge_has_wider_window_but_does_not_counter() {
        let mut engine = enemy_windup();
        let hp = engine.allies[1].hp;
        for _ in 0..36 {
            battle_tick(&mut engine, 0);
        }
        battle_tick(&mut engine, BTN_B);
        for _ in 0..8 {
            battle_tick(&mut engine, 0);
        }
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(engine.allies[1].hp, hp);
        assert_eq!(battle.enemy_hp, battle.enemy_max);
    }

    #[test]
    fn early_input_cannot_be_spammed_into_a_counter() {
        let mut engine = enemy_windup();
        let hp = engine.allies[1].hp;
        battle_tick(&mut engine, BTN_P);
        for _ in 1..42 {
            battle_tick(&mut engine, 0);
        }
        battle_tick(&mut engine, BTN_P);
        for _ in 0..2 {
            battle_tick(&mut engine, 0);
        }
        assert!(engine.allies[1].hp < hp);
    }

    #[test]
    fn party_status_reports_stats_with_equipment_bonuses() {
        let mut engine = GameEngine::new(0.0, 0.0);
        let data: serde_json::Value = serde_json::from_str(&engine.get_party_status()).unwrap();
        let vektor = &data["allies"][0];
        assert_eq!(vektor["name"], "Vektor");
        assert_eq!(vektor["role"], "Penebas");
        assert_eq!(vektor["atk"], party::PARTY[0].atk);
        assert_eq!(vektor["def"], party::PARTY[0].def);
        assert_eq!(vektor["equipment"], "Tanpa perlengkapan");
        assert!(engine.set_equipment(0, 1));
        let boosted: serde_json::Value = serde_json::from_str(&engine.get_party_status()).unwrap();
        assert_eq!(boosted["allies"][0]["atk"], party::PARTY[0].atk + party::EQUIPMENT[1].atk);
        assert_eq!(boosted["allies"][0]["equipment"], party::EQUIPMENT[1].name);
    }

    #[test]
    fn minimap_reports_tiles_landmarks_and_player_tile() {
        let engine = GameEngine::new(0.0, 0.0);
        let data: serde_json::Value = serde_json::from_str(&engine.get_minimap()).unwrap();
        assert_eq!(data["w"], world::MAPS[0].w);
        assert_eq!(data["h"], world::MAPS[0].h);
        assert_eq!(data["tiles"].as_array().unwrap().len(), world::MAPS[0].w * world::MAPS[0].h);
        assert_eq!(data["px"], (world::MAPS[0].spawn.0 as i32) / 16);
        assert_eq!(data["py"], (world::MAPS[0].spawn.1 as i32) / 16);
        assert!(!data["portals"].as_array().unwrap().is_empty(), "portal kampung harus tampil");
        assert_eq!(
            data["portalNames"].as_array().unwrap().len(),
            data["portals"].as_array().unwrap().len(),
            "setiap portal punya nama tujuan"
        );
        assert!(!data["npcs"].as_array().unwrap().is_empty(), "NPC kampung harus tampil");
        let walls = data["tiles"].as_array().unwrap().iter().filter(|tile| tile == &&serde_json::json!(1)).count();
        assert!(walls > 0, "dinding peta harus terwakili");
    }

    #[test]
     fn menu_starts_on_an_affordable_skill() {
        let mut engine = enemy_windup();
        let mut battle = engine.battle.take().unwrap();
        battle.order = vec![BattleActor::Ally(3), BattleActor::Enemy];
        battle.turn = 0;
        battle.ap = 1;
        engine.begin_turn(&mut battle);
        let skills = engine.skills_for(3);
        let cheapest = skills.iter().position(|skill| skill.cost <= 1).unwrap();
        assert!(skills[0].cost > 1, "uji ini butuh skill pertama yang tak terjangkau");
        assert_eq!(battle.menu as usize, cheapest);
    }

    #[test]
    fn victory_reports_its_reward_once_before_leaving_the_arena() {
        let mut engine = enemy_windup();
        let coins = engine.coins;
        {
            let b = engine.battle.as_mut().unwrap();
            b.enemy_hp = 0;
            b.phase = BattlePhase::Won;
            b.remove_enemy = true;
            b.timer = 40;
        }
        let ui: serde_json::Value = serde_json::from_str(&engine.get_battle_ui()).unwrap();
        let reward = ui["reward"].clone();
        assert_eq!(reward, serde_json::json!({"coins": 5, "jp": 2}));
        engine.battle.as_mut().unwrap().timer = 1;
        battle_tick(&mut engine, 0);
        assert!(!engine.is_battle());
        assert_eq!(engine.coins, coins + 5, "hadiah koin hanya sekali");
        assert!(serde_json::from_str::<serde_json::Value>(&engine.get_battle_ui()).unwrap()["reward"].is_null());
    }

    #[test]
    fn victory_grants_a_grace_period_before_the_next_encounter() {
        let mut engine = enemy_windup();
        let b = engine.battle.as_mut().unwrap();
        b.enemy_hp = 0;
        b.phase = BattlePhase::Won;
        b.remove_enemy = true;
        b.timer = 1;
        battle_tick(&mut engine, 0);
        assert!(!engine.is_battle());
        assert!(engine.encounter_cd >= 240, "jeda pasca-pertarungan terlalu pendek");
        assert!(engine.invuln > 0, "pemain rentan langsung setelah menang");
    }

    #[test]
    fn a_battle_that_wipes_the_party_always_terminates() {
        let mut engine = enemy_windup();
        let spawn = MAPS[engine.map_idx].spawn;
        for ally in engine.allies.iter_mut() {
            ally.hp = 1;
            ally.downed = false;
        }
        {
            let b = engine.battle.as_mut().unwrap();
            b.enemy_hp = 9999;
            b.enemy_max = 9999;
            b.enemy_atk = 999;
            b.enemy_speed = 99.0;
            b.phase = BattlePhase::Intro;
            b.timer = 1;
        }
        let mut saw_lost = false;
        let mut ticks = 0;
        while ticks < 5000 {
            let phase = engine.battle.as_ref().map(|b| b.phase);
            if phase == Some(BattlePhase::Lost) {
                saw_lost = true;
            }
            if saw_lost && !engine.is_battle() {
                break;
            }
            let input = if phase == Some(BattlePhase::Menu) && ticks % 2 == 0 { BTN_B } else { 0 };
            battle_tick(&mut engine, input);
            ticks += 1;
        }
        assert!(saw_lost, "party tidak pernah kalah dalam {ticks} tick");
        assert!(!engine.is_battle(), "pertarungan tidak berakhir setelah Lost ({ticks} tick)");
        assert!(engine.allies.iter().all(|ally| !ally.downed && ally.hp > 0));
        assert_eq!(engine.hp, engine.max_hp);
        assert_eq!((engine.player_pos.x, engine.player_pos.y), (spawn.0, spawn.1));
    }

    #[test]
    fn a_party_already_wiped_when_its_turn_starts_also_leaves_the_arena() {
        let mut engine = enemy_windup();
        for ally in engine.allies.iter_mut() {
            ally.hp = 0;
            ally.downed = true;
        }
        {
            let b = engine.battle.as_mut().unwrap();
            b.order = vec![BattleActor::Enemy];
            b.turn = 0;
            b.phase = BattlePhase::Broken;
            b.timer = 1;
        }
        // Giliran musuh dimulai dengan party yang sudah pingsan semua.
        battle_tick(&mut engine, 0);
        assert!(
            matches!(engine.battle.as_ref().map(|b| b.phase), Some(BattlePhase::Lost)),
            "begin_turn harus mendeteksi party yang pingsan dan masuk Lost"
        );
        let lost_timer = engine.battle.as_ref().unwrap().timer;
        for _ in 0..lost_timer {
            battle_tick(&mut engine, 0);
        }
        assert!(!engine.is_battle(), "fase Lost harus berakhir dan menutup pertarungan");
        assert!(engine.allies.iter().all(|ally| !ally.downed && ally.hp > 0));
    }

    #[test]
    fn losing_a_battle_ends_it_and_restores_the_party_at_spawn() {
        let mut engine = enemy_windup();
        let spawn = MAPS[engine.map_idx].spawn;
        let party_len = engine.allies.len();
        engine.invuln = 0;
        engine.encounter_cd = 0;
        // Hanya ally 1 yang tersisa; serangan musuh berikutnya menjatuhkannya.
        for i in 0..party_len {
            let downed = i != 1;
            engine.allies[i].hp = if downed { 0 } else { 1 };
            engine.allies[i].downed = downed;
        }
        {
            let b = engine.battle.as_mut().unwrap();
            b.phase = BattlePhase::EnemyWindup;
            b.timer = 1;
            b.target = 1;
            b.enemy_atk = 999;
            b.reaction = Reaction::Pending;
        }
        battle_tick(&mut engine, 0);
        assert!(engine.allies[1].downed, "serangan terakhir harus menjatuhkan ally terakhir");
        let mut guard = 0;
        while !matches!(engine.battle.as_ref().map(|b| b.phase), Some(BattlePhase::Lost)) {
            battle_tick(&mut engine, 0);
            guard += 1;
            assert!(guard < 200, "party yang pingsan harus masuk fase Lost");
        }
        let lost_timer = engine.battle.as_ref().unwrap().timer;
        assert!(lost_timer > 0);
        let ui: serde_json::Value = serde_json::from_str(&engine.get_battle_ui()).unwrap();
        assert_eq!(ui["phase"], "lost", "UI pertarungan harus melaporkan kekalahan");
        for _ in 0..lost_timer - 1 {
            battle_tick(&mut engine, 0);
        }
        assert!(engine.is_battle(), "fase Lost harus bertahan sampai timernya habis");
        battle_tick(&mut engine, 0);
        assert!(!engine.is_battle(), "fase Lost harus berakhir dan menutup pertarungan");
        assert!(
            engine.allies.iter().all(|ally| !ally.downed && ally.hp > 0),
            "seluruh party dipulihkan setelah kalah"
        );
        assert_eq!(engine.hp, engine.max_hp);
        assert_eq!((engine.player_pos.x, engine.player_pos.y), (spawn.0, spawn.1));
        assert!(engine.invuln > 0, "pemulihan harus memberi masa aman");
    }

    #[test]
    fn victory_levels_equipped_jobs_and_preserves_jp_when_switching() {
        let mut engine = enemy_windup();
        engine.battle = None;
        assert!(engine.set_secondary_job(0, 1));
        let progress = |engine: &GameEngine| serde_json::from_str::<serde_json::Value>(&engine.get_job_ui()).unwrap();
        let state = progress(&engine);
        assert_eq!(state["allies"][0]["primary_progress"]["jp"], 0);
        let base_power = engine.skills_for(0)[0].power;
        for _ in 0..2 {
            engine.start_trainer_battle(0);
            let b = engine.battle.as_mut().unwrap();
            b.enemy_hp = 0;
            b.phase = BattlePhase::Won;
            b.remove_enemy = true;
            b.timer = 1;
            battle_tick(&mut engine, 0);
            assert!(!engine.is_battle());
            battle_tick(&mut engine, 0);
        }
        let state = progress(&engine);
        assert_eq!(state["allies"][0]["primary_progress"], serde_json::json!({"jp": 4, "level": 2}));
        assert_eq!(state["allies"][0]["secondary_progress"]["jp"], 2);
        assert_eq!(state["allies"][1]["primary_progress"]["jp"], 4);
        assert_eq!(engine.skills_for(0)[0].power, base_power + 1);
        assert!(engine.set_secondary_job(0, 2));
        assert_eq!(progress(&engine)["allies"][0]["secondary_progress"]["jp"], 0);
        assert!(engine.set_secondary_job(0, 1));
        assert_eq!(progress(&engine)["allies"][0]["secondary_progress"]["jp"], 2);
    }

    #[test]
    fn job_progress_round_trips_without_accepting_invalid_or_in_battle_saves() {
        let mut engine = GameEngine::new(0.0, 0.0);
        let mut saved = JobProgress::default();
        saved[0][1] = 12;
        let legacy = serde_json::to_string(&saved).unwrap();
        assert!(engine.restore_job_progress(&legacy), "simpanan v1 lama tetap diterima");
        let current = engine.get_job_progress();
        assert!(current.contains("\"v\":2"), "format baru memakai versi 2");
        assert!(engine.set_secondary_job(0, 1));
        let fire = engine.skills_for(0).into_iter().find(|skill| skill.name == "API").unwrap();
        assert_eq!(fire.power, party::JOBS[1].skills[0].power + 3);
        assert!(!engine.restore_job_progress("[[13]]"));
        saved[0][1] = 13;
        assert!(!engine.restore_job_progress(&serde_json::to_string(&saved).unwrap()));
        engine.set_map(1, 40.0, 40.0);
        engine.start_trainer_battle(0);
        assert!(!engine.restore_job_progress(""));
        assert_eq!(engine.get_job_progress(), current);
    }

    #[test]
    fn learnable_tree_requires_jp_and_prerequisite() {
        let mut game = GameEngine::new(0.0, 0.0);
        let job = party::base_job(0);
        assert!(!game.learn_job_skill(0, job, 0), "tanpa JP tidak bisa belajar");
        game.job_progress[0][job] = 5;
        assert!(game.learn_job_skill(0, job, 0));
        assert!(!game.learn_job_skill(0, job, 1), "prasyarat ada tapi sisa JP kurang");
        game.job_progress[0][job] = MAX_JOB_JP;
        assert!(game.learn_job_skill(0, job, 1), "prasyarat dan JP terpenuhi");
        let names: Vec<_> = game.skills_for(0).iter().map(|skill| skill.name).collect();
        for entry in party::tree(job) {
            assert!(names.contains(&entry.skill.name), "{} masuk daftar skill", entry.skill.name);
        }
    }

    #[test]
    fn learning_never_double_spends_or_repeats_a_skill() {
        let mut game = GameEngine::new(0.0, 0.0);
        let job = party::base_job(0);
        game.job_progress[0][job] = MAX_JOB_JP;
        assert!(game.learn_job_skill(0, job, 0));
        let spent = party::spent_jp(job, game.learned_mask(0, job));
        assert_eq!(spent, party::tree(job)[0].jp_cost);
        assert!(!game.learn_job_skill(0, job, 0), "skill sama tidak bisa dipelajari dua kali");
        assert_eq!(party::spent_jp(job, game.learned_mask(0, job)), spent);
    }

    #[test]
    fn tree_skills_are_limited_to_equipped_jobs_and_outside_battle() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.job_progress[0] = [MAX_JOB_JP; party::JOBS.len()];
        let base = party::base_job(0);
        let other = (base + 1) % party::JOBS.len();
        assert!(!game.learn_job_skill(0, other, 0), "job tidak terpasang");
        assert!(game.set_secondary_job(0, other as u8));
        assert!(game.learn_job_skill(0, other, 0));
        assert!(game.learn_job_skill(0, base, 0));
        game.start_trainer_battle(0);
        assert!(!game.learn_job_skill(0, base, 1), "tidak bisa belajar saat bertarung");
    }

    #[test]
    fn job_save_v2_round_trips_learned_skills_and_v1_defaults_to_none() {
        let mut game = GameEngine::new(0.0, 0.0);
        let job = party::base_job(0);
        game.job_progress[0][job] = MAX_JOB_JP;
        assert!(game.learn_job_skill(0, job, 0));
        let saved = game.get_job_progress();
        let mut restored = GameEngine::new(0.0, 0.0);
        assert!(restored.restore_job_progress(&saved));
        assert_eq!(restored.job_progress, game.job_progress);
        assert_eq!(restored.learned_mask(0, job), game.learned_mask(0, job));
        assert!(restored.skills_for(0).iter().any(|skill| skill.name == party::tree(job)[0].skill.name));

        let legacy = "[[12,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]";
        let mut old = GameEngine::new(0.0, 0.0);
        assert!(old.restore_job_progress(legacy));
        assert_eq!(old.job_progress[0][0], 12);
        assert!(old.job_learned.iter().flatten().all(|&mask| mask == 0), "v1 tanpa learned");
    }

    #[test]
    fn job_save_rejects_unknown_or_unaffordable_learned_bits() {
        let mut game = GameEngine::new(0.0, 0.0);
        let mut jp = JobProgress::default();
        jp[0][0] = MAX_JOB_JP;
        let learned = |mask: u32| {
            let mut row = JobLearned::default();
            row[0][0] = mask;
            row
        };
        let save = |jp: &JobProgress, learned: &JobLearned| {
            serde_json::json!({"v": 2, "jp": jp, "learned": learned}).to_string()
        };
        assert!(!game.restore_job_progress(&save(&jp, &learned(0b100))), "bit di luar pohon");
        assert!(!game.restore_job_progress(&save(&jp, &learned(0b10))), "prasyarat belum ada");
        let mut poor = JobProgress::default();
        poor[0][0] = 5;
        assert!(!game.restore_job_progress(&save(&poor, &learned(0b11))), "JP terpakai melebihi JP");
        assert!(game.restore_job_progress(&save(&jp, &learned(0b11))));
        assert!(!game.restore_job_progress(
            &serde_json::json!({"v": 1, "jp": jp, "learned": learned(0)}).to_string()
        ), "versi tak dikenal ditolak");
    }

    #[test]
    fn equipment_changes_damage_for_its_owner_and_cannot_be_swapped_in_battle() {
        let duel = |item| {
            let mut engine = enemy_windup();
            engine.battle = None;
            assert!(engine.set_equipment(1, item));
            assert!(engine.set_equipment(1, item), "memasang ulang tidak menumpuk bonus");
            assert!(!engine.set_equipment(4, 1));
            assert!(!engine.set_equipment(1, 99));
            engine.start_trainer_battle(0);
            assert!(!engine.set_equipment(1, 0));
            engine
        };
        let strike_power = |item| {
            let mut engine = duel(item);
            let battle = engine.battle.as_mut().unwrap();
            battle.phase = BattlePhase::Menu;
            assert_eq!(battle.order[0], BattleActor::Ally(1));
            battle_tick(&mut engine, BTN_A);
            engine.battle.as_ref().unwrap().strike_damage
        };
        assert_eq!(strike_power(1), strike_power(0) + 2);
        let damage_taken = |item, target| {
            let mut engine = duel(item);
            let battle = engine.battle.as_mut().unwrap();
            battle.phase = BattlePhase::EnemyWindup;
            battle.timer = 1;
            battle.target = target;
            let before = engine.get_ally_hp(target);
            battle_tick(&mut engine, 0);
            before - engine.get_ally_hp(target)
        };
        assert_eq!(damage_taken(2, 1), damage_taken(0, 1) - 2);
        assert_eq!(damage_taken(2, 0), damage_taken(0, 0));
    }

    #[test]
    fn fire_burns_the_foe_for_two_enemy_turns() {
        let mut engine = enemy_windup();
        let battle = engine.battle.as_mut().unwrap();
        battle.order = vec![BattleActor::Ally(1), BattleActor::Enemy];
        battle.phase = BattlePhase::Menu;
        battle_tick(&mut engine, BTN_A);
        let state = |engine: &GameEngine| serde_json::from_str::<serde_json::Value>(&engine.get_battle_ui()).unwrap();
        assert_eq!(state(&engine)["burn"], 0, "belum mengenai musuh");
        for _ in 0..STRIKE_TIME {
            battle_tick(&mut engine, 0);
        }
        assert_eq!(state(&engine)["burn"], 2);
        let mut battle = engine.battle.take().unwrap();
        let hp = battle.enemy_hp;
        battle.turn = 1;
        for (turns, damage) in [(1, 4), (0, 8), (0, 8)] {
            engine.begin_turn(&mut battle);
            assert_eq!(battle.enemy_hp, hp - damage);
            engine.battle = Some(battle);
            assert_eq!(state(&engine)["burn"], turns);
            battle = engine.battle.take().unwrap();
        }
    }

    #[test]
    fn poison_ticks_alongside_burn_even_during_break() {
        let mut engine = enemy_windup();
        let battle = engine.battle.as_mut().unwrap();
        battle.order = vec![BattleActor::Ally(1), BattleActor::Enemy];
        battle.phase = BattlePhase::Menu;
        battle.enemy_hp = 80;
        battle.enemy_max = 80;
        battle.burn = 1;
        let index = engine.skills_for(1).iter().position(|skill| skill.name == "BISA");
        assert!(engine.select_battle_skill(index.expect("Penyihir punya skill BISA")));
        battle_tick(&mut engine, BTN_A);
        for _ in 0..STRIKE_TIME {
            battle_tick(&mut engine, 0);
        }
        let state: serde_json::Value = serde_json::from_str(&engine.get_battle_ui()).unwrap();
        assert_eq!(state["poison"], 3);

        let mut battle = engine.battle.take().unwrap();
        let hp = battle.enemy_hp;
        battle.turn = 1;
        battle.break_gauge = BREAK_MAX;
        engine.begin_turn(&mut battle);
        assert!(battle.phase == BattlePhase::Broken);
        assert_eq!(battle.enemy_hp, hp - 7);
        engine.battle = Some(battle);
        let state: serde_json::Value = serde_json::from_str(&engine.get_battle_ui()).unwrap();
        assert_eq!(state["burn"], 0);
        assert_eq!(state["poison"], 2);
    }

    #[test]
    fn offensive_skill_waits_for_timing_and_rewards_a_precise_press() {
        fn cast(timed: bool) -> i32 {
            let mut engine = enemy_windup();
            let mut battle = engine.battle.take().unwrap();
            engine.begin_turn(&mut battle);
            let hp = battle.enemy_hp;
            engine.battle = Some(battle);
            battle_tick(&mut engine, BTN_A);
            assert_eq!(engine.battle.as_ref().unwrap().enemy_hp, hp);
            for _ in 0..15 {
                battle_tick(&mut engine, 0);
            }
            battle_tick(&mut engine, if timed { BTN_A } else { 0 });
            for _ in 0..8 {
                battle_tick(&mut engine, 0);
            }
            hp - engine.battle.as_ref().unwrap().enemy_hp
        }

        let base = cast(false);
        assert!(base > 0);
        assert!(cast(true) > base);
    }

    fn ui_state(engine: &GameEngine) -> serde_json::Value {
        serde_json::from_str(&engine.get_battle_ui()).unwrap()
    }

    #[test]
    fn skill_forecast_matches_committed_boosted_broken_strikes() {
        for precise in [false, true] {
            let mut e = enemy_windup();
            let mut b = e.battle.take().unwrap();
            e.begin_turn(&mut b);
            b.break_recovery = true;
            b.bp = 2;
            let initial_hp = b.enemy_hp;
            e.battle = Some(b);
            assert!(e.adjust_battle_boost(1));
            let preview = ui_state(&e)["preview"].clone();
            assert_eq!(preview["kind"], "damage");
            assert_eq!(ui_state(&e)["bp"], 2);
            battle_tick(&mut e, BTN_A);
            for _ in 0..15 { battle_tick(&mut e, 0); }
            battle_tick(&mut e, if precise { BTN_A } else { 0 });
            for _ in 0..8 { battle_tick(&mut e, 0); }
            assert_eq!(preview[if precise { "precise" } else { "normal" }], initial_hp - e.battle.unwrap().enemy_hp);
        }
    }

    #[test]
    fn skill_forecast_caps_healing_and_shows_guarded_damage() {
        let mut e = enemy_windup();
        let mut b = e.battle.take().unwrap();
        e.begin_turn(&mut b);
        b.menu = 1;
        e.battle = Some(b);
        assert_eq!(ui_state(&e)["preview"], serde_json::json!({"kind":"heal","target":null,"amount":0}));
        e.allies[2].hp -= 4;
        assert_eq!(ui_state(&e)["preview"], serde_json::json!({"kind":"heal","target":2,"amount":4}));
        let b = e.battle.as_mut().unwrap();
        b.order[b.turn] = BattleActor::Ally(0);
        b.menu = 2;
        let preview = ui_state(&e)["preview"].clone();
        assert_eq!(preview["kind"], "guard");
        battle_tick(&mut e, BTN_A);
        let b = e.battle.as_mut().unwrap();
        b.phase = BattlePhase::EnemyWindup;
        b.timer = 1;
        b.target = 0;
        let hp = e.allies[0].hp;
        battle_tick(&mut e, 0);
        assert_eq!(preview["guarded"], hp - e.allies[0].hp);
    }

    #[test]
    fn player_strike_starts_battle_with_enemy_damaged() {
        let mut engine = GameEngine::new(112.0, 24.0);
        engine.set_map(1, 112.0, 24.0);
        engine.enemies[0].pos = Vec2::new(112.0, 40.0);
        engine.player_dir = Vec2::new(0.0, 1.0);
        let hp = engine.enemies[0].hp;
        battle_tick(&mut engine, BTN_B);
        assert!(engine.battle.is_some(), "battle tidak dimulai dari serangan pemain");
        assert!(engine.enemies[0].hp < hp);
        assert!(engine.enemies[0].hp >= 1);
    }

    #[test]
    fn player_can_strike_an_enemy_from_any_angle() {
        let mut engine = GameEngine::new(112.0, 24.0);
        engine.set_map(1, 112.0, 24.0);
        // Musuh di bawah, tapi pemain menghadap ke atas.
        engine.enemies[0].pos = Vec2::new(112.0, 40.0);
        engine.player_dir = Vec2::new(0.0, -1.0);
        battle_tick(&mut engine, BTN_B);
        assert!(engine.battle.is_some(), "musuh di belakang tidak bisa diserang");
    }

    #[test]
    fn enemy_strike_starts_battle_with_ally_damaged() {
        let mut engine = GameEngine::new(112.0, 24.0);
        engine.set_map(1, 112.0, 24.0);
        engine.enemies[0].pos = Vec2::new(112.0, 40.0);
        engine.enemies[0].state = EnemyState::Windup;
        engine.enemies[0].timer = 1;
        let hp = engine.allies[0].hp;
        battle_tick(&mut engine, 0);
        assert!(engine.battle.is_some(), "battle tidak dimulai saat musuh menyerang");
        assert!(engine.allies[0].hp < hp);
    }

    #[test]
    fn party_starts_with_four_members() {
        let engine = GameEngine::new(112.0, 120.0);
        assert_eq!(engine.allies.len(), 4);
        assert!(engine.allies.iter().all(|ally| ally.hp > 0 && !ally.downed));
    }

    #[test]
    fn heal_targets_injured_teammate_instead_of_full_health_caster() {
        let mut engine = enemy_windup();
        let mut battle = engine.battle.take().unwrap();
        engine.begin_turn(&mut battle);
        engine.allies[2].hp = 20;
        battle.menu = 1;
        engine.battle = Some(battle);
        battle_tick(&mut engine, BTN_A);
        assert_eq!(engine.allies[2].hp, 45);
        assert_eq!(engine.allies[1].hp, 70);
    }

    #[test]
    fn healing_a_full_party_does_not_consume_ap_or_turn() {
        let mut engine = enemy_windup();
        let mut battle = engine.battle.take().unwrap();
        engine.begin_turn(&mut battle);
        battle.menu = 1;
        engine.battle = Some(battle);
        battle_tick(&mut engine, BTN_A);
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(battle.ap, 3);
        assert!(battle.phase == BattlePhase::Menu);
    }

    #[test]
    fn sustained_pressure_skips_one_enemy_action_then_recovers() {
        let mut engine = enemy_windup();
        let mut battle = engine.battle.take().unwrap();
        battle.enemy_hp = 200;
        engine.begin_turn(&mut battle);
        engine.battle = Some(battle);
        // Lina's heavy attack, then Sari's quick attack, fill the Break gauge.
        battle_tick(&mut engine, BTN_A);
        for _ in 0..54 { battle_tick(&mut engine, 0); }
        battle_tick(&mut engine, BTN_B);
        for _ in 0..25 { battle_tick(&mut engine, 0); }
        assert!(engine.get_battle_text().contains("giliran"));
        for _ in 0..35 { battle_tick(&mut engine, 0); }
        let mut battle = engine.battle.take().unwrap();
        battle.break_gauge = BREAK_MAX;
        battle.turn = battle.order.iter().position(|a| *a == BattleActor::Enemy).unwrap();
        engine.begin_turn(&mut battle);
        assert!(battle.phase == BattlePhase::EnemyWindup);
    }

    #[test]
    fn early_encounter_gives_a_player_without_qte_a_chance_to_react() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.set_map(1, 112.0, 24.0);
        engine.start_enemy_battle(0);
        for _ in 0..50 { battle_tick(&mut engine, 0); }
        battle_tick(&mut engine, BTN_A);
        for _ in 0..54 { battle_tick(&mut engine, 0); }
        assert!(engine.battle.as_ref().unwrap().phase == BattlePhase::EnemyWindup);
    }

    #[test]
    fn timing_assist_accepts_parry_earlier_and_matches_the_prompt() {
        let mut engine = enemy_windup();
        engine.set_timing_assist(true);
        let hp = engine.get_ally_hp(1);
        for _ in 0..33 { battle_tick(&mut engine, 0); }
        assert!(engine.get_battle_text().contains("SEKARANG"));
        assert_eq!(engine.get_active_ally(), 1);
        battle_tick(&mut engine, BTN_P);
        for _ in 0..11 { battle_tick(&mut engine, 0); }
        assert_eq!(engine.get_ally_hp(1), hp);
        assert!(engine.get_battle_text().contains("+1 AP"));
    }

    #[test]
    fn turn_order_sorts_by_speed_descending() {
        let engine = GameEngine::new(112.0, 120.0);
        let order = engine.build_order(5.0);
        assert_eq!(order.len(), 5);
        assert_eq!(order[0], BattleActor::Ally(1));
        assert_eq!(order[1], BattleActor::Ally(3));
        assert_eq!(order[2], BattleActor::Ally(0));
        assert_eq!(order[3], BattleActor::Enemy);
        assert_eq!(order[4], BattleActor::Ally(2));
    }

    #[test]
    fn downed_allies_are_skipped() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.allies[1].downed = true;
        let order = engine.build_order(5.0);
        assert!(!order.contains(&BattleActor::Ally(1)));
        assert_eq!(order.len(), 4);
    }

    #[test]
    fn boost_scales_values() {
        assert_eq!(boosted(20, 0), 20);
        assert_eq!(boosted(20, 1), 30);
        assert_eq!(boosted(20, 3), 50);
    }

    fn pixel(engine: &GameEngine, x: usize, y: usize) -> (u8, u8, u8) {
        let i = (y * WIDTH + x) * 4;
        (engine.buffer[i], engine.buffer[i + 1], engine.buffer[i + 2])
    }

    /// Piksel pada lapisan dunia (world_buf) dalam koordinat peta.
    fn wpixel(engine: &GameEngine, x: usize, y: usize) -> (u8, u8, u8) {
        let i = (y * engine.world_stride + x) * 4;
        (engine.world_buf[i], engine.world_buf[i + 1], engine.world_buf[i + 2])
    }

    #[test]
    fn every_map_renders_without_panicking() {
        for map in 0..4 {
            let mut engine = GameEngine::new(112.0, 120.0);
            engine.set_map(map, 40.0, 40.0);
            for _ in 0..3 {
                engine.update();
                engine.render();
            }
        }
    }

    #[test]
    fn stage_state_round_trips() {
        let mut a = GameEngine::new(112.0, 120.0);
        a.cleared_enemies[1][0] = true;
        a.cleared_trainers[1][0] = true;
        a.flags = 5;
        a.crate_state[1] = vec![(7, 8)];
        a.crates = vec![(7, 8)];
        let saved = a.get_stage_state();

        let mut b = GameEngine::new(0.0, 0.0);
        b.set_map(1, 40.0, 40.0);
        b.restore_stage_state(&saved);
        assert_eq!(b.flags, 5);
        assert_eq!(b.enemies.len(), world::MAPS[1].enemies.len() - 1);
        assert_eq!(b.trainers.len(), world::MAPS[1].trainers.len() - 1);
        assert_eq!(b.crates, vec![(7, 8)]);
        assert_eq!(b.get_stage_state(), saved);
    }

    #[test]
    fn pushed_crate_survives_map_reload() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(2, 40.0, 40.0);
        engine.crate_state[2][0] = (9, 8);
        engine.set_map(0, 112.0, 120.0);
        engine.set_map(2, 40.0, 40.0);
        assert_eq!(engine.crates, vec![(9, 8)]);
    }

    #[test]
    fn walls_block_line_of_sight() {
        let engine = GameEngine::new(112.0, 120.0);
        // Sebelah selatan pemain masih terbuka (kolam tidak menghalangi pandangan).
        assert!(engine.sight_clear(112.0, 120.0, 112.0, 132.0));
        // Menembus dinding peta di baris paling bawah.
        assert!(!engine.sight_clear(112.0, 120.0, 112.0, 152.0));
    }

    #[test]
    fn cleared_enemies_and_trainers_do_not_respawn() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(1, 40.0, 40.0);
        assert_eq!(engine.enemies.len(), world::MAPS[1].enemies.len());
        assert_eq!(engine.trainers.len(), world::MAPS[1].trainers.len());
        engine.cleared_enemies[1][0] = true;
        engine.cleared_trainers[1][0] = true;
        engine.set_map(0, 112.0, 120.0);
        engine.set_map(1, 40.0, 40.0);
        assert_eq!(engine.enemies.len(), world::MAPS[1].enemies.len() - 1, "musuh yang sudah dikalahkan muncul lagi");
        assert_eq!(engine.trainers.len(), world::MAPS[1].trainers.len() - 1, "pengawas yang sudah dikalahkan muncul lagi");
    }

    #[test]
    fn skill_sounds_are_character_specific() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.skill_sfx(0, SkillKind::Attack);
        assert_eq!(engine.sfx, 10);
        engine.skill_sfx(1, SkillKind::Attack);
        assert_eq!(engine.sfx, 11);
        engine.skill_sfx(2, SkillKind::Heavy);
        assert_eq!(engine.sfx, 16);
        engine.skill_sfx(3, SkillKind::Heal);
        assert_eq!(engine.sfx, 21);
        engine.skill_sfx(1, SkillKind::Guard);
        assert_eq!(engine.sfx, 23);
        engine.parry_sfx(2);
        assert_eq!(engine.sfx, 28);
    }

    #[test]
    fn regions_draw_their_own_structures() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.cam_x = 0.0;
        engine.cam_y = 0.0;
        engine.world_buf.fill(0);
        engine.draw_structures();
        // Atap rumah di pojok kiri atas Kampung Vektor.
        assert_eq!(wpixel(&engine, 0, 2), (168, 64, 58));
        engine.set_map(5, 40.0, 40.0);
        engine.world_buf.fill(0);
        engine.draw_structures();
        // Menara Prisma memakai pilar berkilau kebiruan, bukan atap rumah.
        let p = wpixel(&engine, 6, 3);
        assert!(p != (0, 0, 0) && p.2 > p.0, "pilar menara tidak tergambar: {p:?}");
    }

    #[test]
    fn themed_tiles_render_every_asset_frame() {
        let render = |tile| {
            let mut buf = vec![0u8; 16 * 16 * 4];
            gfx::tile_themed(&mut buf, 16, 16, 0, 0, tile, 0);
            buf
        };
        let cobble = render(9);
        assert!(cobble.chunks(4).any(|p| p[3] > 0), "ubin batu tidak tergambar");
        assert_ne!(cobble, render(7), "ubin baru tersamar sebagai ubin bunga");
        assert_ne!(render(10), render(0), "ubin dermaga tersamar sebagai rumput");
    }

    #[test]
    fn regions_recolor_the_same_tiles() {
        let mut plain = vec![0u8; 16 * 16 * 4];
        gfx::tile(&mut plain, 16, 16, 0, 0, 0);
        let mut village = vec![0u8; 16 * 16 * 4];
        gfx::tile_themed(&mut village, 16, 16, 0, 0, 0, 0);
        assert_eq!(plain, village);
        let mut forest = vec![0u8; 16 * 16 * 4];
        gfx::tile_themed(&mut forest, 16, 16, 0, 0, 0, 1);
        assert_ne!(village, forest);
        let mut ruins = vec![0u8; 16 * 16 * 4];
        gfx::tile_themed(&mut ruins, 16, 16, 0, 0, 0, 4);
        assert_ne!(forest, ruins);
    }

    #[test]
    fn ruins_and_tower_have_their_own_atmosphere() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(4, 40.0, 40.0);
        let ruins = engine.vision();
        engine.set_map(5, 40.0, 40.0);
        let tower = engine.vision();
        engine.set_map(3, 40.0, 40.0);
        let cave = engine.vision();
        assert_eq!(ruins.0, cave.0, "ukuran lingkaran cahaya harus sama");
        assert_ne!(ruins.2, cave.2, "reruntuhan tidak boleh sewarna gua");
        assert_ne!(tower.2, cave.2, "menara tidak boleh sewarna gua");
        assert_ne!(ruins.2, tower.2);
    }

    #[test]
    fn portals_have_a_frame_and_energy() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.render();
        // Bingkai batu portal kampung kini di tepi selatan (160..192, 752..768).
        assert_eq!(wpixel(&engine, 160, 752), (92, 88, 112));
        let mut core = 0;
        for y in 752..768 {
            for x in 160..192 {
                if wpixel(&engine, x, y) == (150, 245, 170) {
                    core += 1;
                }
            }
        }
        assert!(core >= 8, "energi portal hanya {core} piksel");
    }

    #[test]
    fn forest_rain_is_drawn() {
        let mut engine = GameEngine::new(0.0, 0.0);
        let bluish = |engine: &GameEngine| {
            engine.buffer.chunks(4).filter(|p| p[2] > 190 && p[1] > 180 && p[0] > 140).count()
        };
        engine.load_map(1, MAPS[1].spawn);
        engine.frame = 40;
        engine.buffer.fill(0);
        engine.draw_field_overlay();
        assert!(bluish(&engine) > 40, "garis hujan tidak tergambar: {}", bluish(&engine));
        engine.load_map(0, MAPS[0].spawn);
        engine.frame = 40;
        engine.buffer.fill(0);
        engine.draw_field_overlay();
        assert_eq!(bluish(&engine), 0, "kampung tidak boleh punya hujan");
    }

    #[test]
    fn walk_cycle_uses_pack_frames_in_every_direction() {
        let row = |buf: &[u8], y: usize| buf[y * 16 * 4..(y + 1) * 16 * 4].to_vec();
        for facing in [gfx::Facing::Down, gfx::Facing::Up, gfx::Facing::Left, gfx::Facing::Right] {
            let render = |step| {
                let mut buf = vec![0; 16 * 16 * 4];
                gfx::player_walk(&mut buf, 16, 16, 0, 0, facing, step);
                buf
            };
            let mut plain = vec![0; 16 * 16 * 4];
            gfx::player(&mut plain, 16, 16, 0, 0, facing);
            assert_eq!(render(-1), plain, "fase negatif sama dengan pose diam");
            // Fase kontak (1 dan 3) hanya mengubah baris kaki.
            for step in [1, 3] {
                let frame = render(step);
                for y in 0..13 {
                    assert_eq!(row(&frame, y), row(&plain, y), "baris atas bergeser di baris {y}");
                }
                assert!((13..16).any(|y| row(&frame, y) != row(&plain, y)), "kaki harus bergerak");
            }
            // Fase 2 mengayun badan, bukan hanya kaki.
            let swing = render(2);
            assert!((0..13).any(|y| row(&swing, y) != row(&plain, y)), "fase 2 mengayun badan");
            // Tampilan belakang simetris; arah lain berganti kaki.
            if facing != gfx::Facing::Up {
                assert_ne!(render(1), render(3), "kaki berganti antar fase kontak");
            }
        }
    }

    #[test]
    fn walk_cycle_clips_to_the_viewport_without_erasing_background() {
        for facing in [gfx::Facing::Down, gfx::Facing::Up, gfx::Facing::Left, gfx::Facing::Right] {
            for step in [-1, 0, 1, 2, 3] {
                let mut full = vec![0; 16 * 16 * 4];
                gfx::player_walk(&mut full, 16, 16, 0, 0, facing, step);
                for (x, y) in [(-9, -13), (5, -12), (-8, 4), (7, 6), (-20, 0), (0, 20)] {
                    let mut actual = vec![37; 9 * 9 * 4];
                    gfx::player_walk(&mut actual, 9, 9, x, y, facing, step);
                    for dy in 0..9_i32 {
                        for dx in 0..9_i32 {
                            let (sx, sy) = (dx - x, dy - y);
                            let expected = if (0..16).contains(&sx) && (0..16).contains(&sy) {
                                let i = (sy as usize * 16 + sx as usize) * 4;
                                if full[i + 3] != 0 { &full[i..i + 4] } else { &[37; 4] }
                            } else { &[37; 4] };
                            let i = (dy as usize * 9 + dx as usize) * 4;
                            assert_eq!(&actual[i..i + 4], expected);
                        }
                    }
                }
            }
        }
    }

    #[test]
    fn walk_cycle_shifts_only_the_legs_on_contact_frames() {
        let render = |step| {
            let mut buf = vec![0u8; 16 * 16 * 4];
            gfx::player_walk(&mut buf, 16, 16, 0, 0, gfx::Facing::Down, step);
            buf
        };
        let mut plain = vec![0u8; 16 * 16 * 4];
        gfx::player(&mut plain, 16, 16, 0, 0, gfx::Facing::Down);
        let row = |buf: &[u8], y: usize| buf[y * 16 * 4..(y + 1) * 16 * 4].to_vec();
        for step in [1, 3] {
            let frame = render(step);
            for y in 0..13 {
                assert_eq!(row(&frame, y), row(&plain, y), "baris atas tidak boleh bergeser di baris {y}");
            }
            assert!((13..16).any(|y| row(&frame, y) != row(&plain, y)), "kaki harus bergerak");
        }
        assert_ne!(render(1), render(3));
    }

    #[test]
    fn reduced_motion_freezes_field_particles_and_weather() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(1, MAPS[1].spawn);
        let frame = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.buffer.fill(0);
            engine.draw_field_overlay();
            engine.buffer.clone()
        };
        engine.set_reduced_battle_motion(true);
        assert_eq!(frame(&mut engine, 10), frame(&mut engine, 40));
        engine.set_reduced_battle_motion(false);
        assert_ne!(frame(&mut engine, 10), frame(&mut engine, 40));
    }

    #[test]
    fn water_waves_bridge_seams_and_foam_only_faces_land() {
        let grid = &MAPS[2].grid;
        assert_eq!(grid[4][2], 6);
        assert_eq!(grid[4][1], 0);
        assert_ne!(GameEngine::shore_edges(&MAPS[2], 2, 4) & 1, 0, "tepi kiri menghadap darat");
        assert_eq!(GameEngine::shore_edges(&MAPS[2], 3, 4) & 2, 0, "sambungan air tanpa buih");

        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(2, MAPS[2].spawn);
        engine.frame = 0;
        engine.render();
        let shore = pixel(&engine, 32, 66);
        let seam = pixel(&engine, 48, 66);
        // Buih nyaris putih; air bertema danau tetap kebiruan dengan merah rendah.
        assert!(shore.0 > 150 && shore.1 > 200, "buih tepi tidak tergambar: {shore:?}");
        assert!(seam.0 < 150 && seam.1 < 200, "buih bocor ke sambungan air: {seam:?}");
    }

    #[test]
    fn ambient_animation_is_frozen_by_reduced_motion() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(2, MAPS[2].spawn);
        let ambient = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.world_buf.fill(0);
            engine.draw_ambient();
            engine.world_buf.clone()
        };
        assert_ne!(ambient(&mut engine, 0), ambient(&mut engine, 8), "gelombang air harus bergerak");
        engine.set_reduced_battle_motion(true);
        assert_eq!(ambient(&mut engine, 0), ambient(&mut engine, 8));
        engine.set_reduced_battle_motion(false);

        engine.load_map(0, MAPS[0].spawn);
        let portal = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.world_buf.fill(0);
            engine.draw_portals();
            engine.world_buf.clone()
        };
        assert_ne!(portal(&mut engine, 0), portal(&mut engine, 9));
        engine.set_reduced_battle_motion(true);
        assert_eq!(portal(&mut engine, 0), portal(&mut engine, 9));
        engine.set_reduced_battle_motion(false);

        engine.load_map(3, MAPS[3].spawn);
        let crystal = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.world_buf.fill(0);
            engine.draw_crystal();
            engine.world_buf.clone()
        };
        assert_ne!(crystal(&mut engine, 0), crystal(&mut engine, 12));
        engine.set_reduced_battle_motion(true);
        assert_eq!(crystal(&mut engine, 0), crystal(&mut engine, 12));
        engine.set_reduced_battle_motion(false);

        engine.load_map(0, MAPS[0].spawn);
        let structures = |engine: &mut GameEngine, frame: u32| {
            engine.frame = frame;
            engine.world_buf.fill(0);
            engine.draw_structures();
            engine.world_buf.clone()
        };
        assert_ne!(structures(&mut engine, 0), structures(&mut engine, 24), "ayunan pohon");
        engine.set_reduced_battle_motion(true);
        assert_eq!(structures(&mut engine, 0), structures(&mut engine, 24));
    }

    #[test]
    fn ground_detail_never_covers_walls_or_water() {
        for map in 0..MAPS.len() {
            let mut engine = GameEngine::new(112.0, 120.0);
            engine.set_map(map, MAPS[map].spawn.0, MAPS[map].spawn.1);
            engine.world_buf.fill(0);
            engine.draw_ground_detail();
            for ty in 0..MAPS[map].h {
                for tx in 0..MAPS[map].w {
                    if !matches!(MAPS[map].grid[ty][tx], 1 | 6) {
                        continue;
                    }
                    for y in ty * 16..(ty + 1) * 16 {
                        for x in tx * 16..(tx + 1) * 16 {
                            assert_eq!(
                                wpixel(&engine, x, y),
                                (0, 0, 0),
                                "map {map} petak solid ({tx},{ty}) tertimpa detail"
                            );
                        }
                    }
                }
            }
            assert!(
                engine.world_buf.chunks(4).any(|p| p[3] != 0),
                "map {map} tidak punya detail tanah"
            );
        }
    }

    #[test]
    fn environment_decorations_do_not_change_collision() {
        for map in 0..MAPS.len() {
            let mut engine = GameEngine::new(112.0, 120.0);
            engine.set_map(map, MAPS[map].spawn.0, MAPS[map].spawn.1);
            let grid = MAPS[map].grid;
            let (mw, mh) = (MAPS[map].w, MAPS[map].h);
            let sample = |engine: &GameEngine| {
                (0..mh)
                    .flat_map(|ty| (0..mw).map(move |tx| (tx, ty)))
                    .map(|(tx, ty)| engine.hits_wall(tx as f32 * 16.0, ty as f32 * 16.0))
                    .collect::<Vec<_>>()
            };
            let before = sample(&engine);
            for frame in 0..6 {
                engine.frame = frame;
                engine.render();
            }
            assert_eq!(before, sample(&engine), "map {map} collision berubah setelah render");
            assert_eq!(MAPS[map].grid, grid, "map {map} grid berubah setelah render");
            for ty in 0..mh {
                for tx in 0..mw {
                    if matches!(grid[ty][tx], 1 | 6) {
                        continue;
                    }
                    let (x, y) = (tx as f32 * 16.0, ty as f32 * 16.0);
                    if engine.gate_closed_at(x, y) {
                        continue;
                    }
                    assert!(!engine.hits_wall(x, y), "map {map} petak terbuka ({tx},{ty}) menghalangi");
                }
            }
        }
    }

    #[test]
    fn environment_polish_is_deterministic_and_distinct_from_plain_tiles() {
        let crop = |buf: &[u8], stride: usize| -> Vec<u8> {
            let mut out = Vec::new();
            for y in 64..80 {
                let start = (y * stride + 32) * 4;
                out.extend_from_slice(&buf[start..start + 16 * 4]);
            }
            out
        };
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(2, MAPS[2].spawn);
        engine.frame = 0;
        engine.world_buf.fill(0);
        gfx::tile_themed(&mut engine.world_buf, engine.world_stride, engine.world_height, 2, 4, 6, 2);
        let plain = crop(&engine.world_buf, engine.world_stride);
        engine.draw_ambient();
        let decorated = crop(&engine.world_buf, engine.world_stride);
        assert_ne!(plain, decorated, "air harus punya detail di atas ubin dasar");
        engine.world_buf.fill(0);
        gfx::tile_themed(&mut engine.world_buf, engine.world_stride, engine.world_height, 2, 4, 6, 2);
        engine.draw_ambient();
        assert_eq!(decorated, crop(&engine.world_buf, engine.world_stride), "fase air harus deterministik");

        engine.set_map(0, MAPS[0].spawn.0, MAPS[0].spawn.1);
        engine.world_buf.fill(0);
        engine.draw_ground_detail();
        let detailed = engine.world_buf.clone();
        assert_ne!(detailed, vec![0u8; engine.world_buf.len()], "detail tanah kosong");
        engine.world_buf.fill(0);
        engine.draw_ground_detail();
        assert_eq!(detailed, engine.world_buf.clone(), "detail tanah harus deterministik");
    }

    #[test]
    fn battle_scene_is_not_blank_black() {
        let mut skies = Vec::new();
        for map in 1..4 {
            let mut engine = GameEngine::new(112.0, 120.0);
            engine.set_map(map, 40.0, 40.0);
            engine.start_enemy_battle(0);
            engine.render();
            let sky = pixel(&engine, 120, 12);
            let ground = pixel(&engine, 120, 104);
            assert!(sky != (0, 0, 0), "map {map} sky hitam: {sky:?}");
            assert!(ground != (0, 0, 0), "map {map} tanah hitam: {ground:?}");
            assert!(sky != ground, "map {map} langit dan tanah sama");
            skies.push(sky);
        }
        // Tiap wilayah punya tema langit sendiri.
        assert_ne!(skies[0], skies[1]);
        assert_ne!(skies[1], skies[2]);
    }

    #[test]
    fn battle_scene_has_rich_detail() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(1, 40.0, 40.0);
        engine.start_enemy_battle(0);
        engine.render();
        let mut colors = std::collections::HashSet::new();
        for y in 0..110 {
            for x in 0..WIDTH {
                colors.insert(pixel(&engine, x, y));
            }
        }
        assert!(colors.len() > 18, "hanya {} warna, latar terlalu datar", colors.len());
    }

    #[test]
    fn talisman_changes_battle_resources_without_stacking() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.set_map(1, 112.0, 24.0);
        assert!(engine.set_talisman(1));
        assert!(!engine.set_talisman(99));
        engine.start_enemy_battle(0);
        assert!(!engine.set_talisman(3));
        assert_eq!(engine.battle.as_ref().unwrap().ap, 4);
        assert_eq!(engine.battle.as_ref().unwrap().bp, 1);
        engine.battle = None;
        assert!(engine.set_talisman(3));
        engine.start_trainer_battle(0);
        assert_eq!(engine.battle.as_ref().unwrap().ap, 3);
        assert_eq!(engine.battle.as_ref().unwrap().bp, 2);
    }

    #[test]
    fn command_ui_is_phase_aware_and_mouse_selection_is_bounded() {
        let mut engine = enemy_windup();
        assert!(engine.get_battle_ui().contains("\"phase\":\"enemy\""));
        assert!(!engine.select_battle_skill(1));
        let mut battle = engine.battle.take().unwrap();
        engine.begin_turn(&mut battle);
        battle.bp = 2;
        engine.battle = Some(battle);
        assert!(engine.select_battle_skill(1));
        assert!(!engine.select_battle_skill(99));
        assert!(engine.adjust_battle_boost(99));
        assert!(!engine.adjust_battle_boost(1));
        let ui: serde_json::Value = serde_json::from_str(&engine.get_battle_ui()).unwrap();
        assert_eq!(ui["actor"], 1);
        assert_eq!(ui["selected"], 1);
        assert_eq!(ui["boost"], 2);
        assert_eq!(ui["skills"][1]["name"], "SEMBUH");
    }

    #[test]
    fn boost_preview_and_released_attack_have_distinct_frames() {
        let mut engine = enemy_windup();
        let mut battle = engine.battle.take().unwrap();
        engine.begin_turn(&mut battle);
        battle.bp = 3;
        engine.battle = Some(battle);
        engine.render();
        let normal = engine.buffer.clone();
        engine.adjust_battle_boost(3);
        engine.render();
        assert_ne!(engine.buffer, normal);
        battle_tick(&mut engine, BTN_B);
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(battle.bp, 0);
        assert_eq!(battle.boost_fx, 3);
        assert!(battle.enemy_hp < 50 - 15);
        assert_eq!(battle.boost, 0);
    }

    #[test]
    fn battle_stage_uses_the_region_palette() {
        let mut engine = enemy_windup();
        engine.buffer.fill(0);
        engine.render();
        let x = WIDTH * 58 * 4;
        let first = engine.buffer[x..x + 3].to_vec();
        engine.map_idx = 2;
        engine.buffer.fill(0);
        engine.render();
        assert_ne!(engine.buffer[x..x + 3], first);
    }
}

#[cfg(test)]
mod world_tests {
    #[test]
    fn every_map_tile_has_pixel_art() {
        for map in super::world::MAPS {
            for row in map.grid {
                for &tile in row.iter() {
                    assert!(
                        (tile as usize) < super::assets::TILES.len(),
                        "ubin {} di {} belum punya gambar",
                        tile,
                        map.name
                    );
                }
            }
        }
    }

    #[test]
    fn nearby_npcs_turn_toward_the_player() {
        let kakek = &super::world::MAPS[0].npcs[0];
        let far = super::GameEngine::npc_look_dir(kakek, super::Vec2::new(220.0, 150.0));
        assert_eq!((far.x, far.y), (kakek.dir_x, kakek.dir_y), "di luar jangkauan, NPC kembali ke arah semula");
        let below = super::GameEngine::npc_look_dir(kakek, super::Vec2::new(64.0, 120.0));
        assert_eq!((below.x, below.y), (0.0, 1.0), "pemain di bawah, NPC menoleh ke bawah");
        let left = super::GameEngine::npc_look_dir(kakek, super::Vec2::new(30.0, 64.0));
        assert_eq!((left.x, left.y), (-1.0, 0.0), "pemain di kiri, NPC menoleh ke kiri");
    }

    #[test]
    fn gate_tiles_are_not_solid() {
        for map in super::world::MAPS {
            for gate in map.gates {
                for gy in 0..gate.h {
                    for gx in 0..gate.w {
                        let tx = (gate.x + gx) as usize;
                        let ty = (gate.y + gy) as usize;
                        let tile = map.grid[ty][tx];
                        assert!(
                            !matches!(tile, 1 | 6),
                            "gerbang {} di {} berdiri di petak solid",
                            gate.id,
                            map.name
                        );
                    }
                }
            }
        }
    }
}

#[cfg(test)]
mod sprint_tests {
    use super::*;

    fn move_player(frames: usize, mask: u8) -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(0, (112.0, 96.0));
        game.set_input(mask);
        for _ in 0..frames {
            game.update();
        }
        game
    }

    #[test]
    fn sprint_moves_faster_than_walking() {
        let walked = move_player(10, BTN_RIGHT).get_pos_x();
        let sprinted = move_player(10, BTN_RIGHT | BTN_SPRINT).get_pos_x();
        assert!(
            sprinted > walked + 4.0,
            "lari ({sprinted}) harus jelas lebih jauh dari jalan ({walked})"
        );
    }

    #[test]
    fn sprint_still_stops_at_walls() {
        let game = move_player(400, BTN_RIGHT | BTN_SPRINT);
        assert!(!game.hits_wall(game.get_pos_x(), game.get_pos_y()));
        assert!(game.get_pos_x() < 224.0, "pemain menembus dinding barat peta 0");
        assert_eq!(game.get_map_index(), 0);
    }

    #[test]
    fn sprint_drains_stamina_and_stops_when_empty() {
        let mut game = GameEngine::new(112.0, 120.0);
        game.stamina = 100.0;
        game.set_input(BTN_RIGHT | BTN_SPRINT);
        for _ in 0..60 {
            game.update();
        }
        // 60 frame x 0,15 = 9 poin; regenerasi tidak berlaku saat berlari.
        assert!(
            (85.0..92.0).contains(&game.stamina),
            "stamina harus turun bertahap, bukan langsung habis: {}",
            game.stamina
        );
        game.stamina = 0.0;
        game.update();
        assert!(!game.sprinting, "tidak bisa berlari tanpa stamina");
        game.set_input(0);
        let before = game.stamina;
        game.update();
        assert!(game.stamina > before, "stamina pulih saat tidak berlari");
    }
}

#[cfg(test)]
mod weakness_tests {
    use super::*;

    fn enemy_battle(kind: u8) -> GameEngine {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.set_map(1, 112.0, 24.0);
        engine.start_enemy_battle(0);
        let mut battle = engine.battle.take().unwrap();
        battle.kind = kind;
        battle.weak = weakness_for(kind);
        battle.enemy_hp = 500;
        battle.enemy_max = 500;
        battle.phase = BattlePhase::Menu;
        battle.order = vec![BattleActor::Ally(0)];
        battle.turn = 0;
        battle.menu = 0;
        engine.battle = Some(battle);
        engine
    }

    fn tick(engine: &mut GameEngine, input: u8, frames: usize) {
        engine.set_input(input);
        for _ in 0..frames {
            engine.update();
        }
    }

    #[test]
    fn weakness_hit_reveals_icon_and_adds_break_pressure() {
        // Roh Danau (kind 1) lemah terhadap serangan berat: HANTAM dari Vektor.
        let mut engine = enemy_battle(1);
        tick(&mut engine, BTN_RIGHT, 1);
        tick(&mut engine, BTN_A, 1);
        tick(&mut engine, 0, STRIKE_TIME as usize + 5);
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(battle.revealed, WEAK_HEAVY);
        assert_eq!(battle.break_gauge, 3, "tekanan berat 2 + bonus kelemahan 1");
    }

    #[test]
    fn non_matching_hit_keeps_the_weakness_hidden() {
        // Lumut Liar (kind 0) lemah terhadap serangan biasa, bukan serangan berat.
        let mut engine = enemy_battle(0);
        tick(&mut engine, BTN_RIGHT, 1);
        tick(&mut engine, BTN_A, 1);
        tick(&mut engine, 0, STRIKE_TIME as usize + 5);
        let battle = engine.battle.as_ref().unwrap();
        assert_eq!(battle.revealed, 0);
        assert_eq!(battle.break_gauge, 2, "hanya tekanan serangan berat");
    }

    #[test]
    fn broken_enemies_take_half_again_damage() {
        let mut engine = enemy_battle(0);
        let mut battle = engine.battle.take().unwrap();
        assert_eq!(battle.broken_bonus(40), 40);
        battle.break_recovery = true;
        assert_eq!(battle.broken_bonus(40), 60);
    }

    #[test]
    fn prism_boss_awakens_once_at_half_health() {
        let mut engine = enemy_battle(4);
        let mut battle = engine.battle.take().unwrap();
        battle.enemy_hp = 10;
        battle.enemy_max = 100;
        let atk = battle.enemy_atk;
        assert!(battle.awaken_boss());
        assert!(battle.phase_two);
        assert!(battle.enemy_hp > 10, "bos memulihkan sebagian HP");
        assert_eq!(battle.enemy_atk, atk + 4);
        assert!(!battle.awaken_boss(), "fase kedua hanya sekali");

        let mut slime = enemy_battle(0);
        let mut slime = slime.battle.take().unwrap();
        slime.enemy_hp = 1;
        assert!(!slime.awaken_boss(), "musuh biasa tidak punya fase kedua");
    }

    #[test]
    fn each_enemy_kind_knows_its_weakness() {
        assert_eq!(weakness_for(0), WEAK_ATTACK);
        assert_eq!(weakness_for(1), WEAK_HEAVY);
        assert_eq!(weakness_for(2), WEAK_ATTACK | WEAK_HEAVY);
        assert_eq!(weakness_for(3), 0);
        assert_eq!(weakness_bit(SkillKind::Heal), 0);
    }

    #[test]
    fn secondary_job_extends_the_battle_skill_list() {
        let mut engine = GameEngine::new(0.0, 0.0);
        let base = engine.skills_for(0).len();
        assert!(engine.set_secondary_job(0, 1));
        assert!(engine.skills_for(0).len() > base);
        assert!(engine.get_job_ui().contains("Penyihir"));
        assert!(engine.get_job_ui().contains("TEBAS"));
    }

    #[test]
    fn base_job_out_of_range_and_battle_job_changes_are_rejected() {
        let mut engine = GameEngine::new(0.0, 0.0);
        assert!(!engine.set_secondary_job(0, party::base_job(0) as u8));
        assert!(!engine.set_secondary_job(0, 99));
        assert!(!engine.set_secondary_job(9, 1));
        assert!(engine.clear_secondary_job(0));

        engine.set_map(1, 112.0, 24.0);
        engine.start_enemy_battle(0);
        assert!(!engine.set_secondary_job(0, 1));
        assert!(!engine.clear_secondary_job(0));
    }

    #[test]
    fn prism_boss_has_its_own_name_and_art() {
        assert_eq!(foe_name(4), "Penjaga Prisma");
        assert_ne!(foe_name(4), foe_name(0), "bos tidak boleh memakai nama slime");
        assert_eq!(foe_name(3), "Pengawas");

        let mut engine = GameEngine::new(0.0, 0.0);
        engine.set_map(5, 190.0, 80.0);
        // Palet cahaya wilayah sedikit menggeser warna, jadi cek keluarga biru berlian.
        let drawn = engine
            .buffer
            .chunks(4)
            .any(|p| p[0] < 160 && p[1] > 160 && p[2] > 225);
        assert!(drawn, "sprite Penjaga Prisma tidak tergambar di kanvas");
    }
}

#[cfg(test)]
mod path_tests {
    use super::*;

    fn near(map: usize, npc: usize) -> GameEngine {
        let mut engine = GameEngine::new(0.0, 0.0);
        let def = &MAPS[map].npcs[npc];
        engine.load_map(map, (def.x, def.y + 8.0));
        engine
    }

    #[test]
    fn inquire_opens_the_hidden_hint() {
        let mut engine = near(0, 0);
        assert_eq!(engine.get_path_hint(), "P: Selidik (Lina)");
        engine.set_input(BTN_P);
        engine.update();
        let dialogue = engine.dialogue.as_ref().expect("dialog aksi jalur");
        assert_eq!(dialogue.speaker, MAPS[0].npcs[0].name);
        assert!(dialogue.lines[0].contains("menyelidik"));
    }

    #[test]
    fn heal_restores_the_party() {
        let mut engine = near(0, 1);
        engine.hp = 5;
        engine.stamina = 10.0;
        engine.allies[0].hp = 1;
        engine.set_input(BTN_P);
        engine.update();
        assert_eq!(engine.hp, engine.max_hp);
        assert_eq!(engine.stamina, 100.0, "aksi jalur tidak boleh memotong stamina parry");
        assert_eq!(engine.allies[0].hp, engine.allies[0].max_hp);
    }

    #[test]
    fn resting_at_the_village_inn_revives_the_party_without_changing_progress() {
        let inn = MAPS[0].npcs.iter().find(|npc| npc.name == "Penginapan Vektor");
        let inn = inn.expect("penginapan tersedia di Kampung Vektor");
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(0, (inn.x, inn.y + 8.0));
        assert!(!engine.hits_wall(inn.x, inn.y + 8.0));
        assert_eq!(engine.get_path_hint(), "P: Istirahat (gratis)");
        engine.flags = world::FLAG_KEY;
        engine.hp = 5;
        engine.stamina = 10.0;
        engine.allies[0].hp = 0;
        engine.allies[0].downed = true;

        engine.set_input(BTN_P);
        engine.update();

        assert_eq!(engine.hp, engine.max_hp);
        assert_eq!(engine.stamina, 100.0);
        assert!(engine.allies.iter().all(|ally| ally.hp == ally.max_hp && !ally.downed));
        assert_eq!(engine.flags, world::FLAG_KEY);
        assert_eq!(engine.dialogue.as_ref().unwrap().speaker, inn.name);
    }

    #[test]
    fn steal_grants_the_lake_key() {
        let mut engine = near(3, 0);
        engine.set_input(BTN_P);
        engine.update();
        assert_ne!(engine.flags & world::FLAG_KEY, 0);
        assert_eq!(engine.get_item_text(), "Kunci Danau");
    }

    #[test]
    fn pressing_p_away_from_an_npc_does_not_open_dialogue() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(0, (112.0, 96.0));
        engine.set_input(BTN_P);
        engine.update();
        assert!(engine.dialogue.is_none());
        assert_eq!(engine.get_path_hint(), "");
    }
}

#[cfg(test)]
mod cutscene_tests {
    use super::*;

    fn near_kakek() -> GameEngine {
        let mut engine = GameEngine::new(0.0, 0.0);
        let kakek = MAPS[0].npcs.iter().find(|npc| npc.name == "Kakek Vektor").unwrap();
        engine.load_map(0, (kakek.x, kakek.y + 10.0));
        engine
    }

    fn tick(engine: &mut GameEngine, n: usize) {
        for _ in 0..n {
            engine.set_input(0);
            engine.update();
        }
    }

    #[test]
    fn talking_to_kakek_starts_the_east_crystal_cutscene() {
        let mut engine = near_kakek();
        let start_cam = engine.cam_x;
        engine.set_input(BTN_A);
        engine.update();
        assert_eq!(engine.get_cutscene_phase(), CUTSCENE_PAN);
        assert_eq!(engine.dialogue.as_ref().unwrap().speaker, "Kakek Vektor");
        assert_eq!(engine.flags & world::FLAG_CUTSCENE_EAST, 0, "belum ditandai selama adegan");

        // Selama fase geser, A tidak memajukan dialog.
        let line_before = engine.dialogue.as_ref().unwrap().line;
        engine.set_input(BTN_A);
        engine.update();
        assert_eq!(engine.dialogue.as_ref().unwrap().line, line_before);

        tick(&mut engine, CUTSCENE_PAN_TICKS as usize);
        assert_eq!(engine.get_cutscene_phase(), CUTSCENE_INSERT);
        assert!(engine.cam_x > start_cam, "kamera harus bergeser ke timur");
    }

    #[test]
    fn insert_done_marks_the_story_step_once_and_returns_control() {
        let mut engine = near_kakek();
        engine.set_input(BTN_A);
        engine.update();
        tick(&mut engine, CUTSCENE_PAN_TICKS as usize);
        engine.cutscene_insert_done();
        assert_eq!(engine.flags & world::FLAG_CUTSCENE_EAST, world::FLAG_CUTSCENE_EAST);
        assert_eq!(engine.get_cutscene_phase(), CUTSCENE_RETURN);

        tick(&mut engine, 100);
        assert_eq!(engine.get_cutscene_phase(), 0);
        let kakek = MAPS[0].npcs.iter().find(|npc| npc.name == "Kakek Vektor").unwrap();
        assert_eq!(engine.dialogue.as_ref().unwrap().lines.len(), kakek.lines.len());
        let (tx, ty) = GameEngine::camera_target(&MAPS[0], &engine.player_pos);
        assert!((engine.cam_x - tx).abs() < 0.5 && (engine.cam_y - ty).abs() < 0.5);
    }

    #[test]
    fn skipping_completes_the_step_once_and_never_replays() {
        let mut engine = near_kakek();
        engine.set_input(BTN_A);
        engine.update();
        engine.skip_cutscene();
        assert_eq!(engine.flags & world::FLAG_CUTSCENE_EAST, world::FLAG_CUTSCENE_EAST);
        tick(&mut engine, 100);
        assert_eq!(engine.get_cutscene_phase(), 0);

        // Tuntaskan dialog Kakek (persis sebanyak barisnya).
        let lines = engine.dialogue.as_ref().unwrap().lines.len();
        for _ in 0..lines {
            engine.set_input(0);
            engine.update();
            engine.set_input(BTN_A);
            engine.update();
        }
        assert!(engine.dialogue.is_none());
        assert_ne!(engine.flags & world::FLAG_QUEST, 0);

        // Bicara lagi: adegan tidak diulang.
        engine.set_input(0);
        engine.update();
        engine.set_input(BTN_A);
        engine.update();
        assert_eq!(engine.get_cutscene_phase(), 0);
        assert_eq!(engine.dialogue.as_ref().unwrap().speaker, "Kakek Vektor");
    }

    #[test]
    fn old_saves_past_the_story_step_are_not_forced_to_watch() {
        let mut engine = near_kakek();
        engine.flags = world::FLAG_QUEST;
        engine.set_input(BTN_A);
        engine.update();
        assert_eq!(engine.get_cutscene_phase(), 0);
        let kakek = MAPS[0].npcs.iter().find(|npc| npc.name == "Kakek Vektor").unwrap();
        assert_eq!(engine.dialogue.as_ref().unwrap().lines, kakek.repeat_lines.to_vec());
    }
}

#[cfg(test)]
mod prop_tests {
    use super::*;

    fn structure_colors(map: usize) -> std::collections::BTreeSet<(u8, u8, u8)> {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.load_map(map, MAPS[map].spawn);
        engine.world_buf.fill(0);
        engine.draw_structures();
        engine.world_buf.chunks(4).map(|p| (p[0], p[1], p[2])).collect()
    }

    #[test]
    fn market_stalls_and_harbor_lanterns_have_their_own_props() {
        let market = structure_colors(6);
        let harbor = structure_colors(7);
        assert!(market.contains(&(176, 66, 54)), "warung pasar bertenda merah");
        assert!(!market.contains(&(255, 214, 130)), "pasar tidak memakai lentera pelabuhan");
        assert!(harbor.contains(&(255, 214, 130)), "lentera pelabuhan");
        assert!(!harbor.contains(&(176, 66, 54)), "pelabuhan tidak memakai tenda pasar");
    }
}

#[cfg(test)]
mod supplies_tests {
    use super::*;

    #[test]
    fn commerce_is_local_and_round_trips_in_stage_state() {
        let mut game = GameEngine::new(32.0, 112.0);
        assert!(!game.buy_tonic());
        game.set_map(6, 192.0, 112.0);
        assert!(game.buy_tonic());
        assert!(game.buy_tonic());
        assert!(!game.buy_tonic());
        assert!(!game.use_tonic());
        game.allies[1].hp -= 30;
        assert!(game.use_tonic());
        assert_eq!(game.allies[1].hp, game.allies[1].max_hp - 10);
        let save = game.get_stage_state();
        let mut restored = GameEngine::new(32.0, 112.0);
        restored.restore_stage_state(&save);
        assert_eq!((restored.coins, restored.tonics), (0, 2));
    }

    #[test]
    fn harbor_chart_unlocks_encounter_and_report_rewards_only_once() {
        let mut game = GameEngine::new(32.0, 112.0);
        game.set_map(7, 96.0, 32.0);
        assert_eq!(game.get_enemy_count(), 0);
        assert!(!game.solve_harbor_chart(10));
        assert!(game.solve_harbor_chart(2));
        assert_eq!(game.get_enemy_count(), 1);
        assert!(!game.report_harbor_quest());
        game.start_enemy_battle(0);
        let battle = game.battle.as_mut().unwrap();
        assert_eq!(battle.kind, 5);
        battle.phase = BattlePhase::Won;
        battle.timer = 1;
        battle.remove_enemy = true;
        game.update();
        assert_eq!(game.get_enemy_count(), 0);
        assert!(game.report_harbor_quest());
        assert!(!game.report_harbor_quest());
        let mut restored = GameEngine::new(32.0, 112.0);
        restored.set_map(7, 96.0, 32.0);
        restored.restore_stage_state(&game.get_stage_state());
        assert_eq!(restored.get_enemy_count(), 0);
        assert!(restored.harbor_chart && restored.harbor_reported);
        assert_eq!(restored.coins, 55);
    }

    #[test]
    fn job_mastery_unlocks_one_skill_at_twelve_jp() {
        let mut game = GameEngine::new(32.0, 112.0);
        let job = party::base_job(0);
        let old = game.skills_for(0).len();
        game.job_progress[0][job] = MAX_JOB_JP - 1;
        assert_eq!(game.skills_for(0).len(), old);
        game.job_progress[0][job] = MAX_JOB_JP;
        assert_eq!(game.skills_for(0).last().unwrap().name, party::MASTERY_SKILLS[job].name);
    }
}

#[cfg(test)]
mod side_quest_tests {
    use super::*;

    fn near_keeper(game: &mut GameEngine) {
        let index = MAPS[world::SIDE_QUEST_MAP]
            .npcs
            .iter()
            .position(|npc| npc.name == "Penjaga Mercusuar")
            .expect("Penjaga Mercusuar ada di pelabuhan");
        let npc = &MAPS[world::SIDE_QUEST_MAP].npcs[index];
        game.load_map(world::SIDE_QUEST_MAP, (npc.x, npc.y + 8.0));
    }

    fn press(game: &mut GameEngine, mask: u8) {
        game.set_input(mask);
        game.update();
        game.set_input(0);
        game.update();
    }

    #[test]
    fn side_quest_runs_from_accept_to_reward_once() {
        let mut game = GameEngine::new(0.0, 0.0);
        near_keeper(&mut game);
        assert_eq!(game.side_quest, world::SIDE_QUEST_NONE);
        assert!(!game.enemies.iter().any(|enemy| enemy.quest));

        press(&mut game, BTN_P);
        assert_eq!(game.side_quest, world::SIDE_QUEST_ACTIVE);
        assert!(
            game.enemies.iter().any(|enemy| enemy.quest),
            "Gema Karang muncul setelah misi diterima"
        );
        assert!(game
            .dialogue
            .as_ref()
            .unwrap()
            .lines[0]
            .contains("Misi diterima"));
        press(&mut game, BTN_A);

        let index = game.enemies.iter().position(|enemy| enemy.quest).unwrap();
        game.start_enemy_battle(index);
        {
            let battle = game.battle.as_mut().unwrap();
            assert_eq!(battle.kind, world::SIDE_QUEST_BOSS_KIND);
            assert!(matches!(battle.foe, BattleFoe::QuestBoss));
            assert_eq!(foe_name(battle.kind), "Gema Karang");
            battle.enemy_hp = 0;
            battle.phase = BattlePhase::Won;
            battle.remove_enemy = true;
            battle.timer = 1;
        }
        let coins_before = game.coins;
        game.update();
        assert!(!game.is_battle());
        assert_eq!(game.side_quest, world::SIDE_QUEST_BOSS_DOWN);
        assert!(!game.enemies.iter().any(|enemy| enemy.quest));
        assert!(game.coins > coins_before, "kemenangan memberi koin");

        near_keeper(&mut game);
        press(&mut game, BTN_P);
        assert_eq!(game.side_quest, world::SIDE_QUEST_DONE);
        let coins_after_reward = game.coins;
        press(&mut game, BTN_P);
        assert_eq!(game.coins, coins_after_reward, "hadiah hanya diberikan sekali");
    }

    #[test]
    fn sealed_bay_gate_is_closed_without_records_and_open_with_blessing() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(world::SIDE_QUEST_MAP, (192.0, 80.0));
        let gate_center = (12.0 * 16.0 + 8.0, 5.0 * 16.0 + 8.0);
        assert!(!game.is_gate_open(world::SIDE_QUEST_GATE));
        assert!(game.gate_closed_at(gate_center.0, gate_center.1));

        game.flags |= world::FLAG_BLESSING;
        assert!(game.is_gate_open(world::SIDE_QUEST_GATE));
        assert!(!game.gate_closed_at(gate_center.0, gate_center.1));
    }

    #[test]
    fn stage_state_keeps_old_saves_and_round_trips_side_quest() {
        let mut legacy = GameEngine::new(0.0, 0.0);
        legacy.restore_stage_state("v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0");
        assert_eq!(legacy.flags, 69);
        assert_eq!(legacy.coins, 42);
        assert_eq!(legacy.tonics, 2);
        assert!(legacy.harbor_chart);
        assert_eq!(legacy.side_quest, world::SIDE_QUEST_NONE, "simpanan lama = belum mulai");

        legacy.side_quest = world::SIDE_QUEST_BOSS_DOWN;
        legacy.coins = 77;
        let saved = legacy.get_stage_state();
        assert!(saved.starts_with("v1|f=69|"), "format lama tetap di depan");
        assert!(saved.contains("|sq=2"));
        let mut restored = GameEngine::new(0.0, 0.0);
        restored.restore_stage_state(&saved);
        assert_eq!(restored.side_quest, world::SIDE_QUEST_BOSS_DOWN);
        assert_eq!(restored.coins, 77);
        assert_eq!(restored.flags, 69);
    }

    #[test]
    fn old_enemy_bits_keep_their_meaning_when_the_side_boss_is_added() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.set_map(
            world::SIDE_QUEST_MAP,
            MAPS[world::SIDE_QUEST_MAP].spawn.0,
            MAPS[world::SIDE_QUEST_MAP].spawn.1,
        );
        game.cleared_enemies[world::SIDE_QUEST_MAP][0] = true;
        let saved = game.get_stage_state();
        let mut restored = GameEngine::new(0.0, 0.0);
        restored.set_map(
            world::SIDE_QUEST_MAP,
            MAPS[world::SIDE_QUEST_MAP].spawn.0,
            MAPS[world::SIDE_QUEST_MAP].spawn.1,
        );
        restored.restore_stage_state(&saved);
        assert!(restored.cleared_enemies[world::SIDE_QUEST_MAP][0], "bit bos pelabuhan lama tetap");
        assert!(
            !restored.cleared_enemies[world::SIDE_QUEST_MAP][1],
            "bit Gema Karang yang baru default belum dikalahkan"
        );
    }

    #[test]
    fn quest_boss_starts_a_battle_within_melee_range() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.side_quest = world::SIDE_QUEST_ACTIVE;
        game.load_map(world::SIDE_QUEST_MAP, (192.0, 48.0));
        assert!(game.enemies.iter().any(|enemy| enemy.quest));
        for _ in 0..240 {
            game.set_input(0);
            game.update();
            if game.is_battle() {
                break;
            }
        }
        let battle = game.battle.as_ref().expect("Gema Karang memicu pertarungan");
        assert_eq!(battle.kind, world::SIDE_QUEST_BOSS_KIND);
        assert!(matches!(battle.foe, BattleFoe::QuestBoss));
        let boss = game.enemies.iter().find(|enemy| enemy.quest).unwrap();
        let dx = boss.pos.x - game.player_pos.x;
        let dy = boss.pos.y - game.player_pos.y;
        assert!((dx * dx + dy * dy).sqrt() < 32.0, "pertemuan di dalam jarak serang");
    }
}

#[cfg(test)]
mod vector_gate_tests {
    use super::*;

    fn gate_center() -> (f32, f32) {
        (13.0 * 16.0 + 8.0, 3.0 * 16.0 + 8.0)
    }

    fn at_sign() -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(world::VECTOR_GATE_MAP, (176.0, 48.0));
        game.enemies.clear();
        game
    }

    #[test]
    fn vector_sign_is_reachable_at_the_radius_and_gate_starts_closed() {
        let mut game = at_sign();
        assert!(!game.hits_wall(176.0, 48.0), "posisi baca papan harus lapang");
        assert_eq!(game.get_near_name(), "Papan");
        assert!(game.get_path_hint().contains("Jurnal"), "HUD menunjuk Jurnal");
        assert!(!game.is_gate_open(world::VECTOR_GATE));
        assert!(game.gate_closed_at(gate_center().0, gate_center().1));
        let state = game.get_vector_gate();
        assert!(state.contains("\"near\":true"));
        assert!(state.contains("\"solved\":false"));

        // Tepat 24 px dari pusat papan: di luar jangkauan.
        game.load_map(world::VECTOR_GATE_MAP, (168.0, 48.0));
        assert_ne!(game.get_near_name(), "Papan");
        // 8 px lebih dekat: masuk jangkauan.
        game.load_map(world::VECTOR_GATE_MAP, (176.0, 48.0));
        assert_eq!(game.get_near_name(), "Papan");
    }

    #[test]
    fn vector_gate_accepts_only_the_resultant_and_opens_both_states() {
        let mut game = at_sign();
        assert!(!game.solve_vector_gate(3, 5), "jawaban salah ditolak");
        assert!(!game.is_gate_open(world::VECTOR_GATE));
        assert!(game.gate_closed_at(gate_center().0, gate_center().1));

        assert!(game.solve_vector_gate(4, 5), "jumlah (2,-1)+(3,2)+(-1,4)");
        assert!(game.is_gate_open(world::VECTOR_GATE));
        assert!(!game.gate_closed_at(gate_center().0, gate_center().1));
        assert!(!game.solve_vector_gate(4, 5), "hanya sekali");
        assert!(game.get_vector_gate().contains("\"solved\":true"));
    }

    #[test]
    fn vector_gate_requires_the_sign_and_blocks_the_nook_until_solved() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(world::VECTOR_GATE_MAP, MAPS[world::VECTOR_GATE_MAP].spawn);
        assert!(!game.solve_vector_gate(4, 5), "tidak bisa dari jauh");
        assert!(!game.is_gate_open(world::VECTOR_GATE));

        game.load_map(world::VECTOR_GATE_MAP, (192.0, 48.0));
        game.enemies.clear();
        game.set_input(BTN_RIGHT);
        for _ in 0..60 {
            game.update();
        }
        assert!(
            game.get_pos_x() < 195.0,
            "gerbang tertutup menahan pemain di {}, ",
            game.get_pos_x()
        );

        game.load_map(world::VECTOR_GATE_MAP, (176.0, 48.0));
        game.enemies.clear();
        assert!(game.solve_vector_gate(4, 5));
        game.load_map(world::VECTOR_GATE_MAP, (192.0, 48.0));
        game.enemies.clear();
        game.set_input(BTN_RIGHT);
        for _ in 0..60 {
            game.update();
        }
        assert!(
            game.get_pos_x() > 200.0,
            "gerbang terbuka membiarkan pemain lewat (x={})",
            game.get_pos_x()
        );
    }

    #[test]
    fn stage_state_round_trips_vector_gate_and_keeps_old_saves() {
        let mut legacy = GameEngine::new(0.0, 0.0);
        legacy.load_map(world::VECTOR_GATE_MAP, MAPS[world::VECTOR_GATE_MAP].spawn);
        legacy.restore_stage_state("v1|f=69|e=|t=|c=|coins=42|tonics=2|chart=1|report=0|sq=1");
        assert!(!legacy.vector_gate_solved, "simpanan lama = gerbang tertutup");
        assert!(!legacy.is_gate_open(world::VECTOR_GATE));

        let mut game = at_sign();
        assert!(game.solve_vector_gate(4, 5));
        let saved = game.get_stage_state();
        assert!(saved.contains("|vg=1"), "progres ditulis sebagai kunci vg");
        let mut restored = GameEngine::new(0.0, 0.0);
        restored.load_map(world::VECTOR_GATE_MAP, MAPS[world::VECTOR_GATE_MAP].spawn);
        restored.restore_stage_state(&saved);
        assert!(restored.vector_gate_solved);
        assert!(restored.is_gate_open(world::VECTOR_GATE));
    }
}

#[cfg(test)]
mod story_tests {
    use super::*;

    fn press(game: &mut GameEngine, mask: u8) {
        game.set_input(mask);
        game.update();
        game.set_input(0);
        game.update();
    }

    fn tick(game: &mut GameEngine, mask: u8, frames: usize) {
        game.set_input(mask);
        for _ in 0..frames {
            game.update();
        }
        game.set_input(0);
    }

    /// Tekan A sampai dialog yang sedang terbuka habis.
    fn finish_dialogue(game: &mut GameEngine) {
        let mut guard = 0;
        while game.dialogue.is_some() {
            press(game, BTN_A);
            guard += 1;
            assert!(guard < 64, "dialog tidak pernah selesai");
        }
    }

    /// Jalan lurus ke titik target (koordinat kiri-atas pemain).
    fn walk_to(game: &mut GameEngine, tx: f32, ty: f32, max_frames: usize) -> bool {
        for _ in 0..max_frames {
            let dx = tx - game.player_pos.x;
            let dy = ty - game.player_pos.y;
            if dx.abs() <= 0.5 && dy.abs() <= 0.5 {
                game.set_input(0);
                return true;
            }
            let mut mask = 0;
            if dx > 0.5 {
                mask |= BTN_RIGHT;
            } else if dx < -0.5 {
                mask |= BTN_LEFT;
            }
            if dy > 0.5 {
                mask |= BTN_DOWN;
            } else if dy < -0.5 {
                mask |= BTN_UP;
            }
            game.set_input(mask);
            game.update();
        }
        game.set_input(0);
        false
    }

    #[test]
    fn stale_story_flags_from_the_browser_do_not_erase_saved_progress() {
        // Urutan muat di peramban: set_map → restore_stage_state →
        // restoreStoryProgress (set_story_flags dari localStorage).
        let mut game = GameEngine::new(0.0, 0.0);
        game.set_map(1, MAPS[1].spawn.0, MAPS[1].spawn.1);
        game.restore_stage_state("v1|f=4|e=|t=|c=|coins=10|tonics=1|chart=0|report=0|sq=0|vg=0");
        assert_eq!(game.flags, world::FLAG_KEY);

        // localStorage masih kosong/stale: dulu nilai ini menimpa f=4 jadi 0.
        game.set_story_flags(0);
        assert_eq!(
            game.flags & world::FLAG_KEY,
            world::FLAG_KEY,
            "set_story_flags tidak boleh menghapus progres yang sudah dipulihkan dari stage_state"
        );

        // Berpindah peta tetap membawa kunci itu.
        game.load_map(2, MAPS[2].spawn);
        assert_eq!(game.flags & world::FLAG_KEY, world::FLAG_KEY, "flag hilang saat berpindah peta");
        assert!(game.get_stage_state().starts_with("v1|f=4|"), "stage_state: {}", game.get_stage_state());
    }

    #[test]
    fn story_flags_survive_portal_changes_and_stage_state_round_trips() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.flags = world::FLAG_QUEST | world::FLAG_KEY;
        let saved = game.get_stage_state();

        // Kampung → Hutan lewat portal selatan.
        game.load_map(0, (168.0, 736.0));
        game.set_input(BTN_DOWN);
        for _ in 0..120 {
            game.update();
            if game.get_map_index() == 1 {
                break;
            }
        }
        game.set_input(0);
        assert_eq!(game.get_map_index(), 1, "portal kampung menuju hutan");
        assert_eq!(
            game.flags,
            world::FLAG_QUEST | world::FLAG_KEY,
            "load_map lewat portal tidak mereset flag"
        );

        // Hutan → Danau → Gua langsung; flag tetap utuh di tiap peta.
        for map in [2usize, 3] {
            game.load_map(map, MAPS[map].spawn);
            assert_eq!(game.flags, world::FLAG_QUEST | world::FLAG_KEY);
        }

        // Simpanan panggung memulihkan flag yang sama di sesi baru.
        let mut restored = GameEngine::new(0.0, 0.0);
        restored.set_map(3, MAPS[3].spawn.0, MAPS[3].spawn.1);
        restored.restore_stage_state(&saved);
        assert_eq!(restored.flags, world::FLAG_QUEST | world::FLAG_KEY);
    }

    #[test]
    fn main_story_reaches_the_crystal_ending() {
        let mut game = GameEngine::new(0.0, 0.0);

        // 1. Kakek Vektor memberi misi; adegan timur dilewati.
        let kakek = MAPS[0].npcs.iter().find(|npc| npc.name == "Kakek Vektor").unwrap();
        game.load_map(0, (kakek.x, kakek.y + 10.0));
        press(&mut game, BTN_A);
        assert_eq!(game.get_cutscene_phase(), CUTSCENE_PAN);
        game.skip_cutscene();
        tick(&mut game, 0, 120);
        assert_eq!(game.get_cutscene_phase(), 0);
        finish_dialogue(&mut game);
        assert_eq!(game.flags & world::FLAG_QUEST, world::FLAG_QUEST, "misi utama diterima");
        assert_eq!(game.flags & world::FLAG_ENDING, 0, "akhir cerita belum tercapai");

        // 2. Peti tua hutan selatan memberi Kunci Danau.
        let chest = &MAPS[1].chests[0];
        assert_eq!(chest.flag, world::FLAG_KEY);
        let before = game.flags;
        let (cx, cy) = (chest.x as f32 * 16.0, chest.y as f32 * 16.0);
        game.load_map(1, (cx, cy));
        assert_eq!(game.flags, before, "load_map tidak boleh mereset flag");
        assert!(!game.hits_wall(game.get_pos_x(), game.get_pos_y()), "posisi peti harus lapang");
        press(&mut game, BTN_A);
        assert_eq!(game.flags & world::FLAG_KEY, world::FLAG_KEY, "Kunci Danau diperoleh");
        finish_dialogue(&mut game);
        assert!(game.get_item_text().contains("Kunci"));

        // 3. Gerbang timur hutan terbuka; portal membawa pemain ke Danau.
        assert!(game.is_gate_open(1), "gerbang hutan butuh FLAG_KEY");
        game.load_map(1, (192.0, 112.0));
        assert!(!game.hits_wall(192.0, 112.0));
        game.set_input(BTN_RIGHT);
        let mut reached_lake = false;
        for _ in 0..240 {
            game.update();
            if game.get_map_index() == 2 {
                reached_lake = true;
                break;
            }
        }
        game.set_input(0);
        assert!(reached_lake, "gerbang terbuka menuju Danau Titik");
        assert_eq!(
            game.flags & world::FLAG_KEY,
            world::FLAG_KEY,
            "flag bertahan menyeberang portal"
        );

        // 4. Gua Proyeksi: Penjaga Kristal menutup cerita utama.
        let keeper = MAPS[3].npcs.iter().find(|npc| npc.name == "Penjaga Kristal").unwrap();
        assert_eq!((keeper.x, keeper.y), (200.0, 112.0));
        let before = game.flags;
        game.load_map(3, (keeper.x, keeper.y + 8.0));
        assert_eq!(game.flags, before, "load_map gua tidak mereset flag");
        assert!(!game.hits_wall(game.get_pos_x(), game.get_pos_y()));
        assert_eq!(game.get_near_name(), "Penjaga Kristal");
        press(&mut game, BTN_A);
        assert!(game.dialogue.is_some(), "Penjaga Kristal berbicara");
        finish_dialogue(&mut game);
        assert_eq!(
            game.flags & world::FLAG_ENDING,
            world::FLAG_ENDING,
            "FLAG_ENDING dinyalakan Penjaga Kristal"
        );
        assert!(game.is_ending());
        assert!(game.get_quest_text().starts_with("Selesai"));

        // Akhir cerita ikut tersimpan dan dipulihkan.
        let saved = game.get_stage_state();
        let mut restored = GameEngine::new(0.0, 0.0);
        restored.set_map(3, MAPS[3].spawn.0, MAPS[3].spawn.1);
        restored.restore_stage_state(&saved);
        assert_eq!(restored.flags, game.flags);
        assert!(restored.is_ending());
    }

    #[test]
    fn vector_gate_opens_after_walking_from_the_tower_spawn_to_the_sign() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(world::VECTOR_GATE_MAP, MAPS[world::VECTOR_GATE_MAP].spawn);
        game.enemies.clear();
        game.trainers.clear();

        // Jalan dari spawn (2,5) ke papan juru ukur di (12,3).
        assert!(walk_to(&mut game, 96.0, 80.0, 400), "spawn → lorong tengah");
        assert!(walk_to(&mut game, 96.0, 48.0, 400), "lorong tengah → baris papan");
        assert!(walk_to(&mut game, 192.0, 48.0, 400), "baris papan → papan (12,3)");
        assert_eq!(game.get_near_name(), "Papan");
        assert!(game.get_path_hint().contains("Jurnal"));
        assert!(!game.is_gate_open(world::VECTOR_GATE));
        assert!(!game.get_vector_gate().contains("\"near\":false"));

        // Gerbang tertutup menahan langkah ke timur.
        game.set_input(BTN_RIGHT);
        for _ in 0..60 {
            game.update();
        }
        game.set_input(0);
        let blocked_x = game.get_pos_x();
        assert!(blocked_x < 195.0, "gerbang tertutup menahan pemain di {blocked_x}");

        // Kembali ke papan dan jawab resultan (2,-1)+(3,2)+(-1,4) = (4,5).
        assert!(walk_to(&mut game, 192.0, 48.0, 200));
        assert!(game.solve_vector_gate(4, 5), "jawaban (4,5) diterima dari papan");
        assert!(game.is_gate_open(world::VECTOR_GATE));

        // Lewati gerbang, lalu baca papan hadiah di baliknya.
        assert!(walk_to(&mut game, 208.0, 48.0, 200), "masuk ke gerbang (x={}, y={})", game.get_pos_x(), game.get_pos_y());
        assert!(game.get_pos_x() > 200.0, "pemain melewati gerbang (x={})", game.get_pos_x());
        assert!(walk_to(&mut game, 208.0, 16.0, 400), "naik ke ceruk hadiah");
        press(&mut game, BTN_A);
        let reward = game.dialogue.as_ref().expect("papan hadiah di balik gerbang");
        assert!(reward.lines[0].contains("(4, 5)"), "papan: {}", reward.lines[0]);
    }

    #[test]
    fn harbor_side_quest_uses_the_dot_product_and_the_bay_gate() {
        let mut game = GameEngine::new(0.0, 0.0);

        // Terima misi dari Penjaga Mercusuar.
        let keeper = MAPS[world::SIDE_QUEST_MAP]
            .npcs
            .iter()
            .find(|npc| npc.name == "Penjaga Mercusuar")
            .unwrap();
        game.load_map(world::SIDE_QUEST_MAP, (keeper.x, keeper.y + 8.0));
        press(&mut game, BTN_P);
        assert_eq!(game.side_quest, world::SIDE_QUEST_ACTIVE);
        finish_dialogue(&mut game);

        // Kapten Perahu menguji hasil kali titik: (3,-1)·(2,4) = 3*2 + (-1)*4 = 2.
        game.load_map(world::SIDE_QUEST_MAP, (96.0, 40.0));
        assert_eq!(game.get_near_name(), "Kapten Perahu");
        assert!(!game.solve_harbor_chart(10), "bukan hasil kali titik");
        assert!(game.solve_harbor_chart(2), "hasil kali titik (3,-1)·(2,4) = 2");
        assert!(!game.solve_harbor_chart(2), "peta hanya disusun sekali");

        // Gerbang teluk: tertutup sampai Juru Catat mencatat empat cerita.
        let gate = (12.0 * 16.0 + 8.0, 5.0 * 16.0 + 8.0);
        game.load_map(world::SIDE_QUEST_MAP, (144.0, 104.0));
        assert!(!game.is_gate_open(world::SIDE_QUEST_GATE));
        assert!(game.gate_closed_at(gate.0, gate.1));
        press(&mut game, BTN_P);
        assert_eq!(game.flags & world::FLAG_BLESSING, 0, "catatan belum lengkap");
        finish_dialogue(&mut game);

        game.flags |= world::FLAG_QUEST | world::FLAG_KEY | world::FLAG_RELIC | world::FLAG_TOKEN;
        press(&mut game, BTN_P);
        assert_ne!(game.flags & world::FLAG_BLESSING, 0, "restu Juru Catat");
        assert!(game.is_gate_open(world::SIDE_QUEST_GATE));
        assert!(!game.gate_closed_at(gate.0, gate.1));
        finish_dialogue(&mut game);

        // Teluk benar-benar bisa dilewati setelah gerbang terbuka.
        game.load_map(world::SIDE_QUEST_MAP, (192.0, 112.0));
        assert!(!game.hits_wall(192.0, 112.0));
        assert!(walk_to(&mut game, 192.0, 64.0, 400), "gerbang terbuka membiarkan pemain lewat");
        assert!(game.get_pos_y() < 80.0, "pemain melewati gerbang teluk (y={})", game.get_pos_y());
    }
}

#[cfg(test)]
mod camera_tests {
    use super::*;

    #[test]
    fn camera_snaps_to_the_player_on_the_big_village() {
        // Kampung kini 64x48 petak (1024x768 px): kamera langsung mengikuti pemain.
        let engine = GameEngine::new(0.0, 0.0);
        let (tx, ty) = GameEngine::camera_target(&MAPS[0], &Vec2::new(112.0, 96.0));
        assert_eq!((tx, ty), (0.0, 24.0), "target spawn kampung");
        assert_eq!((engine.cam_x, engine.cam_y), (0.0, 24.0), "load_map men-snap kamera");
    }

    #[test]
    fn random_spawner_skips_towns_and_caps_wild_enemies() {
        let mut engine = GameEngine::new(112.0, 120.0);
        engine.set_map(0, 112.0, 120.0);
        assert!(!engine.spawn_random_enemy(), "kampung tidak boleh diisi spawner");
        engine.set_map(6, 112.0, 24.0);
        assert!(!engine.spawn_random_enemy(), "pasar juga kota yang aman");
        engine.set_map(1, 112.0, 24.0);
        let before = engine.enemies.len();
        let mut spawned = 0;
        for _ in 0..48 {
            engine.frame += 7;
            if engine.spawn_random_enemy() {
                spawned += 1;
            }
        }
        assert_eq!(spawned, DYNAMIC_ENEMY_CAP, "spawner berhenti di batas");
        assert_eq!(engine.enemies.len(), before + spawned);
        for enemy in engine.enemies.iter().filter(|enemy| enemy.dynamic) {
            let (tx, ty) = ((enemy.pos.x / 16.0) as i32, (enemy.pos.y / 16.0) as i32);
            assert!(!world::MAPS[1].solid_at(tx, ty), "musuh acak tidak boleh di dinding");
            let (dx, dy) = (enemy.pos.x - engine.player_pos.x, enemy.pos.y - engine.player_pos.y);
            assert!(dx * dx + dy * dy >= 120.0 * 120.0, "jangan muncul menempel pemain");
        }
        // Musuh acak yang kalah tidak boleh menyentuh bitmask cleared_enemies.
        let index = engine.enemies.iter().position(|enemy| enemy.dynamic).unwrap();
        let count = engine.enemies.len();
        engine.start_enemy_battle(index);
        {
            let battle = engine.battle.as_mut().unwrap();
            battle.phase = BattlePhase::Won;
            battle.timer = 1;
            battle.remove_enemy = true;
        }
        for _ in 0..3 {
            engine.update();
        }
        assert_eq!(engine.enemies.len(), count - 1, "musuh acak yang kalah dibuang tanpa bit simpanan");
    }

    #[test]
    fn camera_stays_at_zero_on_screen_sized_maps() {
        // Tidak ada peta tetap seukuran layar lagi, jadi uji langsung dengan
        // MapDef kecil: peta lebih kecil dari layar tidak boleh menggeser kamera.
        static SMALL_GRID: &[&[u8]] = &[&[1, 1, 1], &[1, 0, 1], &[1, 1, 1]];
        let def = world::MapDef {
            name: "uji",
            grid: SMALL_GRID,
            w: 3,
            h: 3,
            spawn: (0.0, 0.0),
            npcs: &[],
            trainers: &[],
            portals: &[],
            signs: &[],
            chests: &[],
            crates: &[],
            plates: &[],
            gates: &[],
            enemies: &[],
        };
        assert_eq!(
            GameEngine::camera_target(&def, &Vec2::new(16.0, 16.0)),
            (0.0, 0.0),
            "peta seukuran layar atau lebih kecil tidak boleh bergeser"
        );
    }

    #[test]
    fn camera_clamps_at_the_village_border() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.set_map(0, 900.0, 700.0);
        engine.update();
        let max_x = (MAPS[0].px_w() - WIDTH) as f32;
        let max_y = (MAPS[0].px_h() - HEIGHT) as f32;
        assert_eq!(engine.cam_x, max_x, "kamera berhenti di tepi timur");
        assert_eq!(engine.cam_y, max_y, "kamera berhenti di tepi selatan");
        // Pemain di tengah peta: kamera mengikuti dengan lebar layar terpusat.
        engine.set_map(0, 500.0, 380.0);
        engine.update();
        assert_eq!(engine.cam_x, 500.0 + 8.0 - WIDTH as f32 / 2.0);
        assert_eq!(engine.cam_y, 380.0 + 8.0 - HEIGHT as f32 / 2.0);
    }

    #[test]
    fn blit_copies_the_world_window_to_the_screen() {
        let mut engine = GameEngine::new(0.0, 0.0);
        engine.world_buf.fill(0);
        gfx::rect(
            &mut engine.world_buf,
            engine.world_stride,
            engine.world_height,
            400,
            300,
            4,
            4,
            [255, 0, 0, 255],
        );
        engine.cam_x = 300.0;
        engine.cam_y = 250.0;
        engine.blit_camera_view();
        let hit = (50 * WIDTH + 100) * 4;
        assert_eq!(&engine.buffer[hit..hit + 4], &[255, 0, 0, 255], "penanda dunia (400,300) harus muncul di layar (100,50)");
        let outside = (10 * WIDTH + 10) * 4;
        assert_ne!(&engine.buffer[outside..outside + 4], &[255, 0, 0, 255], "di luar jendela tidak boleh ada penanda");
        // Buffer layar selalu 240x160 penuh (tidak ada sisa baris dunia).
        assert_eq!(engine.buffer.len(), WIDTH * HEIGHT * 4);
    }

    #[test]
    fn village_has_room_to_explore_beyond_one_screen() {
        // Persyaratan fondasi: kampung jauh lebih besar dari satu layar.
        assert!(MAPS[0].w >= 48 && MAPS[0].h >= 32, "kampung {}x{} belum memadai", MAPS[0].w, MAPS[0].h);
        assert!(MAPS[0].px_w() > WIDTH && MAPS[0].px_h() > HEIGHT);
        // Jarak spawn ke gerbang selatan lebih dari dua layar vertikal.
        let (sx, sy) = MAPS[0].spawn;
        assert!(752.0 - sy > 2.0 * HEIGHT as f32, "gerbang terlalu dekat spawn");
    }
}

#[cfg(test)]
mod crate_tests {
    use super::*;

    fn lake() -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(2, (32.0, 112.0));
        game
    }

    #[test]
    fn a_crate_is_not_pushed_into_a_dead_corner() {
        let mut game = lake();
        game.crates[0] = (12, 8);
        game.crate_state[2][0] = (12, 8);
        assert!(!game.try_push(0, 1, 0), "dorongan ke pojok buntu harus ditolak");
        assert_eq!(game.crates[0], (12, 8));
    }

    #[test]
    fn a_crate_can_still_reach_the_plate() {
        let mut game = lake();
        game.crates[0] = (7, 8);
        game.crate_state[2][0] = (7, 8);
        assert!(game.try_push(0, 1, 0), "peti harus bisa masuk lempeng");
        assert_eq!(game.crates[0], (8, 8));
        assert!(game.plate_active(&MAPS[2].plates[0]));
    }

    #[test]
    fn a_saved_crate_stuck_in_a_corner_is_returned_to_its_start() {
        let mut game = lake();
        game.restore_stage_state(
            "v1|f=0|e=000000000000000000000000|t=000000000|c=//13,8/////|coins=1",
        );
        assert_eq!(game.crates[0], (5, 8), "peti macet harus kembali ke awal");
        assert!(game.get_stage_state().contains("c=//5,8"));
    }
}

#[cfg(test)]
mod forest_current_tests {
    use super::*;

    fn press(game: &mut GameEngine, mask: u8) {
        game.set_input(mask);
        game.update();
        game.set_input(0);
        game.update();
    }

    /// Tekan A sampai dialog yang terbuka habis.
    fn finish_dialogue(game: &mut GameEngine) {
        let mut guard = 0;
        while game.dialogue.is_some() {
            press(game, BTN_A);
            guard += 1;
            assert!(guard < 64, "dialog tidak pernah selesai");
        }
    }

    fn at_sign() -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(
            world::FOREST_CURRENT_MAP,
            (
                (world::FOREST_CURRENT_SIGN_X * 16) as f32,
                (world::FOREST_CURRENT_SIGN_Y * 16) as f32,
            ),
        );
        game.enemies.clear();
        game
    }

    fn at_pond() -> GameEngine {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(
            world::FOREST_CURRENT_MAP,
            (world::FOREST_CURRENT_NPC_X, world::FOREST_CURRENT_NPC_Y),
        );
        game.enemies.clear();
        game
    }

    #[test]
    fn board_introduces_xy_and_marks_the_minimap() {
        let mut game = at_sign();
        assert_eq!(game.get_near_name(), "Papan");
        let before: serde_json::Value = serde_json::from_str(&game.get_minimap()).unwrap();
        assert!(before["clue"].is_null(), "belum ada jejak sebelum papan dibaca");
        press(&mut game, BTN_A);
        assert_eq!(game.forest_current, 1, "membaca papan membuka jalur");
        let sign = game.dialogue.as_ref().expect("papan terbaca");
        assert!(sign.lines[0].contains("timur") && sign.lines[0].contains("utara"));
        let after: serde_json::Value = serde_json::from_str(&game.get_minimap()).unwrap();
        assert_eq!(after["clue"]["x"], world::FOREST_CURRENT_POND_X);
        assert_eq!(after["clue"]["y"], world::FOREST_CURRENT_POND_Y);
        assert_eq!(after["clue"]["dx"], world::FOREST_CURRENT_HINT.0);
        assert_eq!(after["clue"]["dy"], world::FOREST_CURRENT_HINT.1);
        assert_eq!(
            (
                world::FOREST_CURRENT_SIGN_X + world::FOREST_CURRENT_HINT.0,
                world::FOREST_CURRENT_SIGN_Y + world::FOREST_CURRENT_HINT.1
            ),
            (world::FOREST_CURRENT_POND_X, world::FOREST_CURRENT_POND_Y),
            "petunjuk papan harus benar-benar menuju kolam"
        );
        assert!(game.get_path_hint().contains("timur"), "HUD menampilkan arah");
    }

    #[test]
    fn wrong_current_is_repeatable_and_preview_is_real() {
        let mut game = at_pond();
        game.forest_current = 1;
        assert!(game.toggle_forest_current(1));
        assert!(game.toggle_forest_current(2));
        let state: serde_json::Value = serde_json::from_str(&game.get_forest_current()).unwrap();
        assert_eq!(state["near"], true, "pemain berada di jangkauan Penjaga Arus");
        assert_eq!(
            state["preview"],
            serde_json::json!([44, 21]),
            "pratinjau (0,1)+(1,1) dari kolam"
        );
        let coins = game.coins;
        assert!(!game.try_forest_current(), "jumlah salah ditolak");
        assert_eq!(game.forest_current, 1, "salah tidak menyelesaikan jalur");
        assert_eq!(game.coins, coins, "salah tidak memberi hadiah");
        // Ulangi bebas dengan pasangan benar.
        assert!(game.toggle_forest_current(0));
        assert!(game.toggle_forest_current(1));
        let state: serde_json::Value = serde_json::from_str(&game.get_forest_current()).unwrap();
        assert_eq!(state["preview"], serde_json::json!([45, 20]), "pratinjau (2,1)");
        assert!(game.try_forest_current());
        assert_eq!(game.coins, coins + world::FOREST_CURRENT_COINS);
        assert_eq!(game.forest_current, 2);
    }

    #[test]
    fn reward_is_once_and_survives_restore_stage_state() {
        let mut game = at_pond();
        game.forest_current = 1;
        game.toggle_forest_current(0);
        game.toggle_forest_current(1);
        assert!(game.try_forest_current());
        let coins = game.coins;
        let saved = game.get_stage_state();
        assert!(saved.contains("|fc=2"), "tahap hadiah ditulis: {saved}");
        // Percobaan baru setelah selesai tidak menggandakan hadiah.
        assert!(!game.toggle_forest_current(0), "arus terkunci setelah selesai");
        assert!(!game.try_forest_current());
        assert_eq!(game.coins, coins);

        let mut restored = at_pond();
        restored.restore_stage_state(&saved);
        assert_eq!(restored.forest_current, 2);
        assert_eq!(restored.coins, coins);
        assert!(!restored.toggle_forest_current(0));
        assert!(!restored.try_forest_current());

        let mut legacy = GameEngine::new(0.0, 0.0);
        legacy.restore_stage_state("v1|f=0|e=|t=|c=|coins=5|tonics=1|chart=0|report=0|sq=0|vg=0");
        assert_eq!(legacy.forest_current, 0, "simpanan lama = jalur belum ditemukan");
    }

    #[test]
    fn lake_key_chest_and_gate_still_work() {
        let mut game = GameEngine::new(0.0, 0.0);
        game.load_map(world::FOREST_CURRENT_MAP, (32.0, 112.0));
        game.enemies.clear();
        assert_eq!(game.get_near_name(), "Peti Tua");
        press(&mut game, BTN_A);
        assert_ne!(game.flags & world::FLAG_KEY, 0, "peti lama tetap memberi Kunci Danau");
        assert!(game.is_gate_open(1), "gerbang timur hutan terbuka dengan kunci");
        assert!(game.dialogue.as_ref().unwrap().lines[0].contains("Kunci Danau"));
    }

    #[test]
    fn path_action_offers_currents_and_can_retry() {
        let mut game = at_pond();
        // Tanpa membaca papan, penjaga hanya menunjuk papan.
        press(&mut game, BTN_P);
        assert!(game.dialogue.as_ref().unwrap().lines[0].contains("patok arus"));
        assert_eq!(game.forest_current, 0);
        finish_dialogue(&mut game);
        // Setelah papan dibaca, P bergilir memilih arus; salah lalu benar.
        game.forest_current = 1;
        game.forest_cursor = 1;
        let coins = game.coins;
        press(&mut game, BTN_P); // pilih arus utara
        assert!(game.dialogue.as_ref().unwrap().lines[0].contains("arus kedua"));
        finish_dialogue(&mut game);
        press(&mut game, BTN_P); // pilih pusar -> (1,2) salah
        assert!(game.dialogue.as_ref().unwrap().lines[0].contains("Bukan kolam"));
        assert_eq!(game.coins, coins);
        assert_eq!(game.forest_current, 1, "salah bisa diulang");
        finish_dialogue(&mut game);
        press(&mut game, BTN_P); // pilih barat
        finish_dialogue(&mut game);
        press(&mut game, BTN_P); // pilih utara -> (2,1) benar
        assert!(game.dialogue.as_ref().unwrap().lines[0].contains("Hadiah"));
        assert_eq!(game.forest_current, 2);
        assert_eq!(game.coins, coins + world::FOREST_CURRENT_COINS);
    }
}
