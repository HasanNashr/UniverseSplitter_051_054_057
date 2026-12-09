/* tslint:disable */
/* eslint-disable */

export class GameEngine {
    free(): void;
    [Symbol.dispose](): void;
    adjust_battle_boost(delta: number): boolean;
    buy_tonic(): boolean;
    clear_secondary_job(ally: number): boolean;
    /**
     * Dipanggil UI saat sisipan anime selesai diputar.
     */
    cutscene_insert_done(): void;
    get_active_ally(): number;
    get_ally_hp(index: number): number;
    get_ally_max_hp(index: number): number;
    get_battle_text(): string;
    get_battle_ui(): string;
    get_buffer_ptr(): number;
    /**
     * Jam dunia saat ini, mis. "08.30 · Pagi".
     */
    get_clock(): string;
    /**
     * Jumlah satwa liar ambient aktif (untuk QA/debug).
     */
    get_critter_count(): number;
    /**
     * Fase adegan untuk UI peramban: 0 tidak ada, 1 kamera bergeser,
     * 2 sisipan anime, 3 kamera kembali.
     */
    get_cutscene_phase(): number;
    get_dialogue_speaker(): string;
    get_dialogue_text(): string;
    get_enemy_count(): number;
    get_equipment_ui(): string;
    get_field_buffer_ptr(): number;
    /**
     * Actual integer logical world origin used by the most recent blit.
     */
    get_field_camera_x(): number;
    get_field_camera_y(): number;
    get_field_height(): number;
    /**
     * Physical RGBA framebuffer dimensions (including SCALE).
     */
    get_field_width(): number;
    /**
     * Keadaan jalur arus untuk HUD/Jurnal: arus terpilih, pratinjau petak
     * tujuan, dan status hadiah.
     */
    get_forest_current(): string;
    get_hp(): number;
    get_item_text(): string;
    get_job_progress(): string;
    /**
     * Status job seluruh regu untuk menu peramban (JSON).
     */
    get_job_ui(): string;
    get_map_index(): number;
    get_map_name(): string;
    /**
     * Data peta mini untuk HUD: ubin, penanda, dan posisi pemain dalam satuan petak.
     */
    get_minimap(): string;
    get_near_name(): string;
    /**
     * Center of the nearby interaction target in logical WORLD coordinates.
     * Returns -1 when no target exists; subtract the field camera for screen UI.
     */
    get_near_target_x(): number;
    get_near_target_y(): number;
    /**
     * Statistik efektif tiap anggota (sudah termasuk perlengkapan) untuk halaman Status.
     */
    get_party_status(): string;
    /**
     * Petunjuk aksi jalur untuk HUD (kosong bila tidak relevan).
     */
    get_path_hint(): string;
    get_pos_x(): number;
    get_pos_y(): number;
    get_quest_text(): string;
    /**
     * Status misi sampingan terstruktur untuk UI jurnal.
     */
    get_side_quest_ui(): string;
    /**
     * Pohon skill terstruktur untuk menu: hanya job yang terpasang, lengkap
     * dengan biaya, prasyarat, dan alasan ketersediaan (aturan dari Rust).
     */
    get_skill_tree_ui(): string;
    /**
     * Serialisasi progres panggung: flag cerita, musuh/pengawas yang sudah
     * dikalahkan, dan posisi peti yang didorong. Disimpan bersama progres lain.
     */
    get_stage_state(): string;
    get_stamina(): number;
    get_story_flags(): number;
    get_supplies(): string;
    /**
     * Keadaan teka-teki gerbang vektor untuk Jurnal (JSON terstruktur).
     */
    get_vector_gate(): string;
    is_battle(): boolean;
    is_ending(): boolean;
    is_gate_open(id: number): boolean;
    is_spotted(): boolean;
    /**
     * Pelajari satu skill pohon job. JP tidak dikurangi; JP terpakai
     * diturunkan dari bitmask yang sudah dipelajari sehingga tidak ada
     * pembayaran ganda. Ditolak saat bertarung, untuk job yang tidak
     * terpasang, tanpa prasyarat, atau bila sisa JP kurang.
     */
    learn_job_skill(ally: number, job: number, index: number): boolean;
    constructor(pos_x: number, pos_y: number);
    report_harbor_quest(): boolean;
    restore_job_progress(raw: string): boolean;
    /**
     * Pulihkan progres panggung dari string tersimpan. Panggil setelah set_map.
     */
    restore_stage_state(state: string): void;
    select_battle_skill(index: number): boolean;
    /**
     * Ganti satu slot perlengkapan per anggota, hanya di luar pertarungan.
     */
    set_equipment(ally: number, item: number): boolean;
    set_external_battle_hud(enabled: boolean): void;
    set_external_field_hud(enabled: boolean): void;
    /**
     * Logical pixel size, independently clamped to 120..=512 on both axes.
     * Refreshes immediately in the field. Reacquire the pointer/typed array
     * after resizing or any WASM call which may grow linear memory.
     */
    set_field_view_size(width: number, height: number): void;
    set_input(mask: number): void;
    /**
     * Pindahkan pemain ke peta tertentu (dipakai saat memuat progres tersimpan).
     */
    set_map(map_idx: number, x: number, y: number): void;
    set_reduced_battle_motion(enabled: boolean): void;
    /**
     * Pasang job sekunder. Ditolak saat bertarung atau bila sama dengan job utama.
     */
    set_secondary_job(ally: number, job: number): boolean;
    /**
     * Muat progres bab dari peramban. Flag cerita hanya pernah bertambah
     * (misi, kunci, relik, akhir), jadi nilai dari penyimpanan peramban
     * digabung, bukan menimpa: stage_state yang lebih baru tidak boleh
     * kehilangan progres hanya karena localStorage masih kosong atau lama.
     */
    set_story_flags(flags: number): void;
    set_talisman(index: number): boolean;
    set_timing_assist(enabled: boolean): void;
    /**
     * Lewati adegan (tombol Lewati / Esc). Menonton dan melewati sama-sama
     * menandai langkah cerita satu kali.
     */
    skip_cutscene(): void;
    solve_harbor_chart(answer: number): boolean;
    /**
     * Cocokkan resultan arus. Hanya dari dekat papan dan hanya sekali.
     */
    solve_vector_gate(x: number, y: number): boolean;
    /**
     * Munculkan satu musuh acak di wilayah liar (bukan kampung atau kota).
     * Dipanggil halaman game secara berkala; true bila ada musuh baru.
     */
    spawn_random_enemy(): boolean;
    /**
     * Ambil dan kosongkan kode efek suara terakhir (0 = tidak ada).
     */
    take_sfx(): number;
    /**
     * Pilih/lepas satu arus (indeks FOREST_CURRENTS), maksimal dua.
     */
    toggle_forest_current(index: number): boolean;
    /**
     * Coba jumlah dua arus terpilih. Salah boleh diulang gratis; hadiah
     * hanya diberikan sekali saat jumlahnya tepat.
     */
    try_forest_current(): boolean;
    update(): void;
    use_tonic(): boolean;
}

export type InitInput = RequestInfo | URL | Response | BufferSource | WebAssembly.Module;

export interface InitOutput {
    readonly memory: WebAssembly.Memory;
    readonly __wbg_gameengine_free: (a: number, b: number) => void;
    readonly gameengine_adjust_battle_boost: (a: number, b: number) => number;
    readonly gameengine_buy_tonic: (a: number) => number;
    readonly gameengine_clear_secondary_job: (a: number, b: number) => number;
    readonly gameengine_cutscene_insert_done: (a: number) => void;
    readonly gameengine_get_active_ally: (a: number) => number;
    readonly gameengine_get_ally_hp: (a: number, b: number) => number;
    readonly gameengine_get_ally_max_hp: (a: number, b: number) => number;
    readonly gameengine_get_battle_text: (a: number) => [number, number];
    readonly gameengine_get_battle_ui: (a: number) => [number, number];
    readonly gameengine_get_buffer_ptr: (a: number) => number;
    readonly gameengine_get_clock: (a: number) => [number, number];
    readonly gameengine_get_critter_count: (a: number) => number;
    readonly gameengine_get_cutscene_phase: (a: number) => number;
    readonly gameengine_get_dialogue_speaker: (a: number) => [number, number];
    readonly gameengine_get_dialogue_text: (a: number) => [number, number];
    readonly gameengine_get_enemy_count: (a: number) => number;
    readonly gameengine_get_equipment_ui: (a: number) => [number, number];
    readonly gameengine_get_field_buffer_ptr: (a: number) => number;
    readonly gameengine_get_field_camera_x: (a: number) => number;
    readonly gameengine_get_field_camera_y: (a: number) => number;
    readonly gameengine_get_field_height: (a: number) => number;
    readonly gameengine_get_field_width: (a: number) => number;
    readonly gameengine_get_forest_current: (a: number) => [number, number];
    readonly gameengine_get_hp: (a: number) => number;
    readonly gameengine_get_item_text: (a: number) => [number, number];
    readonly gameengine_get_job_progress: (a: number) => [number, number];
    readonly gameengine_get_job_ui: (a: number) => [number, number];
    readonly gameengine_get_map_index: (a: number) => number;
    readonly gameengine_get_map_name: (a: number) => [number, number];
    readonly gameengine_get_minimap: (a: number) => [number, number];
    readonly gameengine_get_near_name: (a: number) => [number, number];
    readonly gameengine_get_near_target_x: (a: number) => number;
    readonly gameengine_get_near_target_y: (a: number) => number;
    readonly gameengine_get_party_status: (a: number) => [number, number];
    readonly gameengine_get_path_hint: (a: number) => [number, number];
    readonly gameengine_get_pos_x: (a: number) => number;
    readonly gameengine_get_pos_y: (a: number) => number;
    readonly gameengine_get_quest_text: (a: number) => [number, number];
    readonly gameengine_get_side_quest_ui: (a: number) => [number, number];
    readonly gameengine_get_skill_tree_ui: (a: number) => [number, number];
    readonly gameengine_get_stage_state: (a: number) => [number, number];
    readonly gameengine_get_stamina: (a: number) => number;
    readonly gameengine_get_story_flags: (a: number) => number;
    readonly gameengine_get_supplies: (a: number) => [number, number];
    readonly gameengine_get_vector_gate: (a: number) => [number, number];
    readonly gameengine_is_battle: (a: number) => number;
    readonly gameengine_is_ending: (a: number) => number;
    readonly gameengine_is_gate_open: (a: number, b: number) => number;
    readonly gameengine_is_spotted: (a: number) => number;
    readonly gameengine_learn_job_skill: (a: number, b: number, c: number, d: number) => number;
    readonly gameengine_new: (a: number, b: number) => number;
    readonly gameengine_report_harbor_quest: (a: number) => number;
    readonly gameengine_restore_job_progress: (a: number, b: number, c: number) => number;
    readonly gameengine_restore_stage_state: (a: number, b: number, c: number) => void;
    readonly gameengine_select_battle_skill: (a: number, b: number) => number;
    readonly gameengine_set_equipment: (a: number, b: number, c: number) => number;
    readonly gameengine_set_external_battle_hud: (a: number, b: number) => void;
    readonly gameengine_set_external_field_hud: (a: number, b: number) => void;
    readonly gameengine_set_field_view_size: (a: number, b: number, c: number) => void;
    readonly gameengine_set_input: (a: number, b: number) => void;
    readonly gameengine_set_map: (a: number, b: number, c: number, d: number) => void;
    readonly gameengine_set_reduced_battle_motion: (a: number, b: number) => void;
    readonly gameengine_set_secondary_job: (a: number, b: number, c: number) => number;
    readonly gameengine_set_story_flags: (a: number, b: number) => void;
    readonly gameengine_set_talisman: (a: number, b: number) => number;
    readonly gameengine_set_timing_assist: (a: number, b: number) => void;
    readonly gameengine_skip_cutscene: (a: number) => void;
    readonly gameengine_solve_harbor_chart: (a: number, b: number) => number;
    readonly gameengine_solve_vector_gate: (a: number, b: number, c: number) => number;
    readonly gameengine_spawn_random_enemy: (a: number) => number;
    readonly gameengine_take_sfx: (a: number) => number;
    readonly gameengine_toggle_forest_current: (a: number, b: number) => number;
    readonly gameengine_try_forest_current: (a: number) => number;
    readonly gameengine_update: (a: number) => void;
    readonly gameengine_use_tonic: (a: number) => number;
    readonly __wbindgen_externrefs: WebAssembly.Table;
    readonly __wbindgen_free: (a: number, b: number, c: number) => void;
    readonly __wbindgen_malloc: (a: number, b: number) => number;
    readonly __wbindgen_realloc: (a: number, b: number, c: number, d: number) => number;
    readonly __wbindgen_start: () => void;
}

export type SyncInitInput = BufferSource | WebAssembly.Module;

/**
 * Instantiates the given `module`, which can either be bytes or
 * a precompiled `WebAssembly.Module`.
 *
 * @param {{ module: SyncInitInput }} module - Passing `SyncInitInput` directly is deprecated.
 *
 * @returns {InitOutput}
 */
export function initSync(module: { module: SyncInitInput } | SyncInitInput): InitOutput;

/**
 * If `module_or_path` is {RequestInfo} or {URL}, makes a request and
 * for everything else, calls `WebAssembly.instantiate` directly.
 *
 * @param {{ module_or_path: InitInput | Promise<InitInput> }} module_or_path - Passing `InitInput` directly is deprecated.
 *
 * @returns {Promise<InitOutput>}
 */
export default function __wbg_init (module_or_path?: { module_or_path: InitInput | Promise<InitInput> } | InitInput | Promise<InitInput>): Promise<InitOutput>;
