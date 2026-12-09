/* @ts-self-types="./game_wasm.d.ts" */

export class GameEngine {
    __destroy_into_raw() {
        const ptr = this.__wbg_ptr;
        this.__wbg_ptr = 0;
        GameEngineFinalization.unregister(this);
        return ptr;
    }
    free() {
        const ptr = this.__destroy_into_raw();
        wasm.__wbg_gameengine_free(ptr, 0);
    }
    /**
     * @param {number} delta
     * @returns {boolean}
     */
    adjust_battle_boost(delta) {
        const ret = wasm.gameengine_adjust_battle_boost(this.__wbg_ptr, delta);
        return ret !== 0;
    }
    /**
     * @returns {boolean}
     */
    buy_tonic() {
        const ret = wasm.gameengine_buy_tonic(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * @param {number} ally
     * @returns {boolean}
     */
    clear_secondary_job(ally) {
        const ret = wasm.gameengine_clear_secondary_job(this.__wbg_ptr, ally);
        return ret !== 0;
    }
    /**
     * Dipanggil UI saat sisipan anime selesai diputar.
     */
    cutscene_insert_done() {
        wasm.gameengine_cutscene_insert_done(this.__wbg_ptr);
    }
    /**
     * @returns {number}
     */
    get_active_ally() {
        const ret = wasm.gameengine_get_active_ally(this.__wbg_ptr);
        return ret;
    }
    /**
     * @param {number} index
     * @returns {number}
     */
    get_ally_hp(index) {
        const ret = wasm.gameengine_get_ally_hp(this.__wbg_ptr, index);
        return ret;
    }
    /**
     * @param {number} index
     * @returns {number}
     */
    get_ally_max_hp(index) {
        const ret = wasm.gameengine_get_ally_max_hp(this.__wbg_ptr, index);
        return ret;
    }
    /**
     * @returns {string}
     */
    get_battle_text() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_battle_text(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    get_battle_ui() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_battle_ui(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_buffer_ptr() {
        const ret = wasm.gameengine_get_buffer_ptr(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * Jam dunia saat ini, mis. "08.30 · Pagi".
     * @returns {string}
     */
    get_clock() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_clock(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Jumlah satwa liar ambient aktif (untuk QA/debug).
     * @returns {number}
     */
    get_critter_count() {
        const ret = wasm.gameengine_get_critter_count(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * Fase adegan untuk UI peramban: 0 tidak ada, 1 kamera bergeser,
     * 2 sisipan anime, 3 kamera kembali.
     * @returns {number}
     */
    get_cutscene_phase() {
        const ret = wasm.gameengine_get_cutscene_phase(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {string}
     */
    get_dialogue_speaker() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_dialogue_speaker(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    get_dialogue_text() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_dialogue_text(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_enemy_count() {
        const ret = wasm.gameengine_get_enemy_count(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * @returns {string}
     */
    get_equipment_ui() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_equipment_ui(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_field_buffer_ptr() {
        const ret = wasm.gameengine_get_field_buffer_ptr(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * Actual integer logical world origin used by the most recent blit.
     * @returns {number}
     */
    get_field_camera_x() {
        const ret = wasm.gameengine_get_field_camera_x(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {number}
     */
    get_field_camera_y() {
        const ret = wasm.gameengine_get_field_camera_y(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {number}
     */
    get_field_height() {
        const ret = wasm.gameengine_get_field_height(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * Physical RGBA framebuffer dimensions (including SCALE).
     * @returns {number}
     */
    get_field_width() {
        const ret = wasm.gameengine_get_field_width(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * Keadaan jalur arus untuk HUD/Jurnal: arus terpilih, pratinjau petak
     * tujuan, dan status hadiah.
     * @returns {string}
     */
    get_forest_current() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_forest_current(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_hp() {
        const ret = wasm.gameengine_get_hp(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {string}
     */
    get_item_text() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_item_text(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    get_job_progress() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_job_progress(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Status job seluruh regu untuk menu peramban (JSON).
     * @returns {string}
     */
    get_job_ui() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_job_ui(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_map_index() {
        const ret = wasm.gameengine_get_map_index(this.__wbg_ptr);
        return ret >>> 0;
    }
    /**
     * @returns {string}
     */
    get_map_name() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_map_name(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Data peta mini untuk HUD: ubin, penanda, dan posisi pemain dalam satuan petak.
     * @returns {string}
     */
    get_minimap() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_minimap(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {string}
     */
    get_near_name() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_near_name(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Center of the nearby interaction target in logical WORLD coordinates.
     * Returns -1 when no target exists; subtract the field camera for screen UI.
     * @returns {number}
     */
    get_near_target_x() {
        const ret = wasm.gameengine_get_near_target_x(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {number}
     */
    get_near_target_y() {
        const ret = wasm.gameengine_get_near_target_y(this.__wbg_ptr);
        return ret;
    }
    /**
     * Statistik efektif tiap anggota (sudah termasuk perlengkapan) untuk halaman Status.
     * @returns {string}
     */
    get_party_status() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_party_status(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Petunjuk aksi jalur untuk HUD (kosong bila tidak relevan).
     * @returns {string}
     */
    get_path_hint() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_path_hint(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_pos_x() {
        const ret = wasm.gameengine_get_pos_x(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {number}
     */
    get_pos_y() {
        const ret = wasm.gameengine_get_pos_y(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {string}
     */
    get_quest_text() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_quest_text(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Status misi sampingan terstruktur untuk UI jurnal.
     * @returns {string}
     */
    get_side_quest_ui() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_side_quest_ui(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Pohon skill terstruktur untuk menu: hanya job yang terpasang, lengkap
     * dengan biaya, prasyarat, dan alasan ketersediaan (aturan dari Rust).
     * @returns {string}
     */
    get_skill_tree_ui() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_skill_tree_ui(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Serialisasi progres panggung: flag cerita, musuh/pengawas yang sudah
     * dikalahkan, dan posisi peti yang didorong. Disimpan bersama progres lain.
     * @returns {string}
     */
    get_stage_state() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_stage_state(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {number}
     */
    get_stamina() {
        const ret = wasm.gameengine_get_stamina(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {number}
     */
    get_story_flags() {
        const ret = wasm.gameengine_get_story_flags(this.__wbg_ptr);
        return ret;
    }
    /**
     * @returns {string}
     */
    get_supplies() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_supplies(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * Keadaan teka-teki gerbang vektor untuk Jurnal (JSON terstruktur).
     * @returns {string}
     */
    get_vector_gate() {
        let deferred1_0;
        let deferred1_1;
        try {
            const ret = wasm.gameengine_get_vector_gate(this.__wbg_ptr);
            deferred1_0 = ret[0];
            deferred1_1 = ret[1];
            return getStringFromWasm0(ret[0], ret[1]);
        } finally {
            wasm.__wbindgen_free(deferred1_0, deferred1_1, 1);
        }
    }
    /**
     * @returns {boolean}
     */
    is_battle() {
        const ret = wasm.gameengine_is_battle(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * @returns {boolean}
     */
    is_ending() {
        const ret = wasm.gameengine_is_ending(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * @param {number} id
     * @returns {boolean}
     */
    is_gate_open(id) {
        const ret = wasm.gameengine_is_gate_open(this.__wbg_ptr, id);
        return ret !== 0;
    }
    /**
     * @returns {boolean}
     */
    is_spotted() {
        const ret = wasm.gameengine_is_spotted(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * Pelajari satu skill pohon job. JP tidak dikurangi; JP terpakai
     * diturunkan dari bitmask yang sudah dipelajari sehingga tidak ada
     * pembayaran ganda. Ditolak saat bertarung, untuk job yang tidak
     * terpasang, tanpa prasyarat, atau bila sisa JP kurang.
     * @param {number} ally
     * @param {number} job
     * @param {number} index
     * @returns {boolean}
     */
    learn_job_skill(ally, job, index) {
        const ret = wasm.gameengine_learn_job_skill(this.__wbg_ptr, ally, job, index);
        return ret !== 0;
    }
    /**
     * @param {number} pos_x
     * @param {number} pos_y
     */
    constructor(pos_x, pos_y) {
        const ret = wasm.gameengine_new(pos_x, pos_y);
        this.__wbg_ptr = ret;
        GameEngineFinalization.register(this, this.__wbg_ptr, this);
        return this;
    }
    /**
     * @returns {boolean}
     */
    report_harbor_quest() {
        const ret = wasm.gameengine_report_harbor_quest(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * @param {string} raw
     * @returns {boolean}
     */
    restore_job_progress(raw) {
        const ptr0 = passStringToWasm0(raw, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        const ret = wasm.gameengine_restore_job_progress(this.__wbg_ptr, ptr0, len0);
        return ret !== 0;
    }
    /**
     * Pulihkan progres panggung dari string tersimpan. Panggil setelah set_map.
     * @param {string} state
     */
    restore_stage_state(state) {
        const ptr0 = passStringToWasm0(state, wasm.__wbindgen_malloc, wasm.__wbindgen_realloc);
        const len0 = WASM_VECTOR_LEN;
        wasm.gameengine_restore_stage_state(this.__wbg_ptr, ptr0, len0);
    }
    /**
     * @param {number} index
     * @returns {boolean}
     */
    select_battle_skill(index) {
        const ret = wasm.gameengine_select_battle_skill(this.__wbg_ptr, index);
        return ret !== 0;
    }
    /**
     * Ganti satu slot perlengkapan per anggota, hanya di luar pertarungan.
     * @param {number} ally
     * @param {number} item
     * @returns {boolean}
     */
    set_equipment(ally, item) {
        const ret = wasm.gameengine_set_equipment(this.__wbg_ptr, ally, item);
        return ret !== 0;
    }
    /**
     * @param {boolean} enabled
     */
    set_external_battle_hud(enabled) {
        wasm.gameengine_set_external_battle_hud(this.__wbg_ptr, enabled);
    }
    /**
     * @param {boolean} enabled
     */
    set_external_field_hud(enabled) {
        wasm.gameengine_set_external_field_hud(this.__wbg_ptr, enabled);
    }
    /**
     * Logical pixel size, independently clamped to 120..=512 on both axes.
     * Refreshes immediately in the field. Reacquire the pointer/typed array
     * after resizing or any WASM call which may grow linear memory.
     * @param {number} width
     * @param {number} height
     */
    set_field_view_size(width, height) {
        wasm.gameengine_set_field_view_size(this.__wbg_ptr, width, height);
    }
    /**
     * @param {number} mask
     */
    set_input(mask) {
        wasm.gameengine_set_input(this.__wbg_ptr, mask);
    }
    /**
     * Pindahkan pemain ke peta tertentu (dipakai saat memuat progres tersimpan).
     * @param {number} map_idx
     * @param {number} x
     * @param {number} y
     */
    set_map(map_idx, x, y) {
        wasm.gameengine_set_map(this.__wbg_ptr, map_idx, x, y);
    }
    /**
     * @param {boolean} enabled
     */
    set_reduced_battle_motion(enabled) {
        wasm.gameengine_set_reduced_battle_motion(this.__wbg_ptr, enabled);
    }
    /**
     * Pasang job sekunder. Ditolak saat bertarung atau bila sama dengan job utama.
     * @param {number} ally
     * @param {number} job
     * @returns {boolean}
     */
    set_secondary_job(ally, job) {
        const ret = wasm.gameengine_set_secondary_job(this.__wbg_ptr, ally, job);
        return ret !== 0;
    }
    /**
     * Muat progres bab dari peramban. Flag cerita hanya pernah bertambah
     * (misi, kunci, relik, akhir), jadi nilai dari penyimpanan peramban
     * digabung, bukan menimpa: stage_state yang lebih baru tidak boleh
     * kehilangan progres hanya karena localStorage masih kosong atau lama.
     * @param {number} flags
     */
    set_story_flags(flags) {
        wasm.gameengine_set_story_flags(this.__wbg_ptr, flags);
    }
    /**
     * @param {number} index
     * @returns {boolean}
     */
    set_talisman(index) {
        const ret = wasm.gameengine_set_talisman(this.__wbg_ptr, index);
        return ret !== 0;
    }
    /**
     * @param {boolean} enabled
     */
    set_timing_assist(enabled) {
        wasm.gameengine_set_timing_assist(this.__wbg_ptr, enabled);
    }
    /**
     * Lewati adegan (tombol Lewati / Esc). Menonton dan melewati sama-sama
     * menandai langkah cerita satu kali.
     */
    skip_cutscene() {
        wasm.gameengine_skip_cutscene(this.__wbg_ptr);
    }
    /**
     * @param {number} answer
     * @returns {boolean}
     */
    solve_harbor_chart(answer) {
        const ret = wasm.gameengine_solve_harbor_chart(this.__wbg_ptr, answer);
        return ret !== 0;
    }
    /**
     * Cocokkan resultan arus. Hanya dari dekat papan dan hanya sekali.
     * @param {number} x
     * @param {number} y
     * @returns {boolean}
     */
    solve_vector_gate(x, y) {
        const ret = wasm.gameengine_solve_vector_gate(this.__wbg_ptr, x, y);
        return ret !== 0;
    }
    /**
     * Munculkan satu musuh acak di wilayah liar (bukan kampung atau kota).
     * Dipanggil halaman game secara berkala; true bila ada musuh baru.
     * @returns {boolean}
     */
    spawn_random_enemy() {
        const ret = wasm.gameengine_spawn_random_enemy(this.__wbg_ptr);
        return ret !== 0;
    }
    /**
     * Ambil dan kosongkan kode efek suara terakhir (0 = tidak ada).
     * @returns {number}
     */
    take_sfx() {
        const ret = wasm.gameengine_take_sfx(this.__wbg_ptr);
        return ret;
    }
    /**
     * Pilih/lepas satu arus (indeks FOREST_CURRENTS), maksimal dua.
     * @param {number} index
     * @returns {boolean}
     */
    toggle_forest_current(index) {
        const ret = wasm.gameengine_toggle_forest_current(this.__wbg_ptr, index);
        return ret !== 0;
    }
    /**
     * Coba jumlah dua arus terpilih. Salah boleh diulang gratis; hadiah
     * hanya diberikan sekali saat jumlahnya tepat.
     * @returns {boolean}
     */
    try_forest_current() {
        const ret = wasm.gameengine_try_forest_current(this.__wbg_ptr);
        return ret !== 0;
    }
    update() {
        wasm.gameengine_update(this.__wbg_ptr);
    }
    /**
     * @returns {boolean}
     */
    use_tonic() {
        const ret = wasm.gameengine_use_tonic(this.__wbg_ptr);
        return ret !== 0;
    }
}
if (Symbol.dispose) GameEngine.prototype[Symbol.dispose] = GameEngine.prototype.free;
function __wbg_get_imports() {
    const import0 = {
        __proto__: null,
        __wbg___wbindgen_throw_4c88d8bf264fd984: function(arg0, arg1) {
            throw new Error(getStringFromWasm0(arg0, arg1));
        },
        __wbindgen_init_externref_table: function() {
            const table = wasm.__wbindgen_externrefs;
            table.set(0, undefined);
            table.set(1024, undefined);
            table.set(1025, null);
            table.set(1026, true);
            table.set(1027, false);
        },
    };
    return {
        __proto__: null,
        "./game_wasm_bg.js": import0,
    };
}

const GameEngineFinalization = (typeof FinalizationRegistry === 'undefined')
    ? { register: () => {}, unregister: () => {} }
    : new FinalizationRegistry(ptr => wasm.__wbg_gameengine_free(ptr, 1));

function getStringFromWasm0(ptr, len) {
    ptr = ptr >>> 0;
    return decodeText(getUint8ArrayMemory0().subarray(ptr, ptr + len));
}

let cachedUint8ArrayMemory0 = null;
function getUint8ArrayMemory0() {
    if (cachedUint8ArrayMemory0 === null || cachedUint8ArrayMemory0.byteLength === 0) {
        cachedUint8ArrayMemory0 = new Uint8Array(wasm.memory.buffer);
    }
    return cachedUint8ArrayMemory0;
}

function passStringToWasm0(arg, malloc, realloc) {
    if (realloc === undefined) {
        const buf = cachedTextEncoder.encode(arg);
        const ptr = malloc(buf.length, 1) >>> 0;
        getUint8ArrayMemory0().subarray(ptr, ptr + buf.length).set(buf);
        WASM_VECTOR_LEN = buf.length;
        return ptr;
    }

    let len = arg.length;
    let ptr = malloc(len, 1) >>> 0;

    const mem = getUint8ArrayMemory0();

    let offset = 0;

    for (; offset < len; offset++) {
        const code = arg.charCodeAt(offset);
        if (code > 0x7F) break;
        mem[ptr + offset] = code;
    }
    if (offset !== len) {
        if (offset !== 0) {
            arg = arg.slice(offset);
        }
        ptr = realloc(ptr, len, len = offset + arg.length * 3, 1) >>> 0;
        const view = getUint8ArrayMemory0().subarray(ptr + offset, ptr + len);
        const ret = cachedTextEncoder.encodeInto(arg, view);

        offset += ret.written;
        ptr = realloc(ptr, len, offset, 1) >>> 0;
    }

    WASM_VECTOR_LEN = offset;
    return ptr;
}

let cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true });
cachedTextDecoder.decode();
const MAX_SAFARI_DECODE_BYTES = 2146435072;
let numBytesDecoded = 0;
function decodeText(bytes) {
    numBytesDecoded += bytes.length;
    if (numBytesDecoded >= MAX_SAFARI_DECODE_BYTES) {
        cachedTextDecoder = new TextDecoder('utf-8', { ignoreBOM: true });
        cachedTextDecoder.decode();
        numBytesDecoded = bytes.length;
    }
    return cachedTextDecoder.decode(bytes);
}

const cachedTextEncoder = new TextEncoder();

if (!('encodeInto' in cachedTextEncoder)) {
    cachedTextEncoder.encodeInto = function (arg, view) {
        const buf = cachedTextEncoder.encode(arg);
        view.set(buf);
        return {
            read: arg.length,
            written: buf.length
        };
    };
}

let WASM_VECTOR_LEN = 0;

let wasmModule, wasmInstance, wasm;
function __wbg_finalize_init(instance, module) {
    wasmInstance = instance;
    wasm = instance.exports;
    wasmModule = module;
    cachedUint8ArrayMemory0 = null;
    wasm.__wbindgen_start();
    return wasm;
}

async function __wbg_load(module, imports) {
    if (typeof Response === 'function' && module instanceof Response) {
        if (!module.ok) {
            throw new Error(`failed to fetch Wasm: ${module.status} ${module.statusText} fetching '${module.url}'`);
        }

        if (typeof WebAssembly.instantiateStreaming === 'function') {
            try {
                return await WebAssembly.instantiateStreaming(module, imports);
            } catch (e) {
                const validResponse = expectedResponseType(module.type);

                if (validResponse && module.headers.get('Content-Type') !== 'application/wasm') {
                    console.warn("`WebAssembly.instantiateStreaming` failed because your server does not serve Wasm with `application/wasm` MIME type. Falling back to `WebAssembly.instantiate` which is slower. Original error:\n", e);

                } else { throw e; }
            }
        }

        const bytes = await module.arrayBuffer();
        return await WebAssembly.instantiate(bytes, imports);
    } else {
        const instance = await WebAssembly.instantiate(module, imports);

        if (instance instanceof WebAssembly.Instance) {
            return { instance, module };
        } else {
            return instance;
        }
    }

    function expectedResponseType(type) {
        switch (type) {
            case 'basic': case 'cors': case 'default': return true;
        }
        return false;
    }
}

function initSync(module) {
    if (wasm !== undefined) return wasm;


    if (module !== undefined) {
        if (Object.getPrototypeOf(module) === Object.prototype) {
            ({module} = module)
        } else {
            console.warn('using deprecated parameters for `initSync()`; pass a single object instead')
        }
    }

    const imports = __wbg_get_imports();
    if (!(module instanceof WebAssembly.Module)) {
        module = new WebAssembly.Module(module);
    }
    const instance = new WebAssembly.Instance(module, imports);
    return __wbg_finalize_init(instance, module);
}

let __wbg_init_promise;
async function __wbg_init(module_or_path) {
    if (wasm !== undefined) return wasm;
    if (__wbg_init_promise === undefined) {
        __wbg_init_promise = __wbg_init_once(module_or_path);
        __wbg_init_promise.catch(() => { __wbg_init_promise = undefined; });
    }
    return __wbg_init_promise;
}

async function __wbg_init_once(module_or_path) {

    if (module_or_path !== undefined) {
        if (Object.getPrototypeOf(module_or_path) === Object.prototype) {
            ({module_or_path} = module_or_path)
        } else {
            console.warn('using deprecated parameters for the initialization function; pass a single object instead')
        }
    }

    if (module_or_path === undefined) {
        module_or_path = new URL('game_wasm_bg.wasm', import.meta.url);
    }
    const imports = __wbg_get_imports();

    if (typeof module_or_path === 'string' || (typeof Request === 'function' && module_or_path instanceof Request) || (typeof URL === 'function' && module_or_path instanceof URL)) {
        module_or_path = fetch(module_or_path);
    }

    const { instance, module } = await __wbg_load(await module_or_path, imports);

    return __wbg_finalize_init(instance, module);
}

export { initSync, __wbg_init as default };
