#!/usr/bin/env node
/**
 * In-memory oracle for the extracted legacy contract.
 *
 * Loads the legacy wasm-bindgen bundle (`public/pkg/game_wasm.js` +
 * `game_wasm_bg.wasm`) with `initSync({ module: bytes })` in plain Node - no
 * server, no SQLite, no browser. Then it cross-checks every extracted JSON
 * document against live engine output and replays the seeded movement/battle
 * traces.
 *
 * Usage:
 *   node tools/legacy_oracle.mjs [--legacy PATH] [--data PATH] [--write]
 *
 * `--write` (re)generates data/legacy/v1/traces/*.json from the oracle.
 * Without it, the tool verifies the stored traces and prints a PASS/FAIL
 * summary (exit code 1 on any failure).
 */

import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '..');
const argv = process.argv.slice(2);
const has = (flag) => argv.includes(flag);
const opt = (name, fallback) => {
  const i = argv.indexOf(name);
  return i >= 0 && i + 1 < argv.length ? argv[i + 1] : fallback;
};

const LEGACY = resolve(opt('--legacy', process.env.VECTOR_VALLEY_LEGACY || join(REPO, '..', 'UniverseSplitter_051_054_057')));
const DATA = resolve(opt('--data', join(REPO, 'data', 'legacy', 'v1')));
const WRITE = has('--write');

const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'));
const load = (name) => readJson(join(DATA, `${name}.json`));

const mapsDoc = load('maps');
const entitiesDoc = load('entities');
const dialoguesDoc = load('dialogues');
const partyDoc = load('party');
const itemsDoc = load('items_skills');
const flagsDoc = load('flags');
const questsDoc = load('quests');
const progressionDoc = load('progression');
const formulasDoc = load('formulas');
const codecDoc = load('save_codec');

// ---------------------------------------------------------------------------
// wasm oracle
// ---------------------------------------------------------------------------

const wasmJs = join(LEGACY, 'public', 'pkg', 'game_wasm.js');
const wasmBin = join(LEGACY, 'public', 'pkg', 'game_wasm_bg.wasm');
const wasmBytes = readFileSync(wasmBin);
const WASM_SHA256 = createHash('sha256').update(wasmBytes).digest('hex');
const wasmModule = await import(pathToFileURL(wasmJs).href);
wasmModule.initSync({ module: wasmBytes });
const Engine = wasmModule.GameEngine;

const fresh = () => new Engine(0, 0);
const at = (map, x, y) => {
  const engine = fresh();
  engine.set_map(map, x, y);
  return engine;
};

const results = [];
function check(id, ok, detail = '') {
  results.push({ id, ok: Boolean(ok), detail });
}
function checkEqual(id, expected, actual) {
  const e = JSON.stringify(expected);
  const a = JSON.stringify(actual);
  check(id, e === a, e === a ? '' : `expected ${e.slice(0, 300)} got ${a.slice(0, 300)}`);
}
function checkDeep(id, expected, actual, path = '') {
  if (typeof expected === 'number' && typeof actual === 'number') {
    check(id, Math.abs(expected - actual) < 1e-6, `${path}: expected ${expected} got ${actual}`);
    return;
  }
  if (Array.isArray(expected) && Array.isArray(actual)) {
    if (expected.length !== actual.length) {
      check(id, false, `${path}: length ${expected.length} != ${actual.length}`);
      return;
    }
    for (let i = 0; i < expected.length; i++) checkDeep(id, expected[i], actual[i], `${path}[${i}]`);
    return;
  }
  if (expected && actual && typeof expected === 'object' && typeof actual === 'object') {
    const keys = new Set([...Object.keys(expected), ...Object.keys(actual)]);
    for (const key of keys) checkDeep(id, expected[key], actual[key], `${path}.${key}`);
    return;
  }
  check(id, expected === actual, `${path}: expected ${JSON.stringify(expected)} got ${JSON.stringify(actual)}`);
}
const truncDiv = (n, d) => Math.trunc(n / d);

// ---------------------------------------------------------------------------
// 1. maps + minimap landmarks
// ---------------------------------------------------------------------------

function stopFor(schedule, hour) {
  return schedule.stops.find((stop) =>
    stop.from_hour < stop.to_hour
      ? hour >= stop.from_hour && hour < stop.to_hour
      : hour >= stop.from_hour || hour < stop.to_hour);
}

function effectiveNpcPosition(mapId, npc, hour = 8) {
  const schedule = entitiesDoc.schedules.find((s) => s.map === mapId && s.npc_index === npc.index);
  if (schedule) {
    const stop = stopFor(schedule, hour);
    if (stop) return stop.position;
  }
  return npc.position;
}

for (const map of mapsDoc.maps) {
  const engine = at(map.id, map.spawn[0], map.spawn[1]);
  const mm = JSON.parse(engine.get_minimap());
  checkEqual(`maps.${map.id}.size`, [map.w, map.h], [mm.w, mm.h]);
  const expectedTiles = map.tiles.map((t) => (t === 1 ? 1 : t === 6 ? 2 : 0));
  let tileMismatch = -1;
  for (let i = 0; i < expectedTiles.length; i++) {
    if (expectedTiles[i] !== mm.tiles[i]) { tileMismatch = i; break; }
  }
  check(`maps.${map.id}.tiles`, tileMismatch === -1 && expectedTiles.length === mm.tiles.length,
    tileMismatch === -1 ? '' : `first mismatch at ${tileMismatch}: expected ${expectedTiles[tileMismatch]} got ${mm.tiles[tileMismatch]}`);
  checkEqual(`maps.${map.id}.spawn_tile`, [truncDiv(map.spawn[0] + 8, 16), truncDiv(map.spawn[1] + 8, 16)], [mm.px, mm.py]);

  const portals = entitiesDoc.portals.filter((p) => p.map === map.id);
  checkEqual(`maps.${map.id}.portals`, portals.map((p) => p.center_tile), mm.portals);
  checkEqual(`maps.${map.id}.portal_names`, portals.map((p) => mapsDoc.maps[p.target_map].name), mm.portalNames);

  const npcs = entitiesDoc.npcs.filter((n) => n.map === map.id);
  const npcPositions = npcs.map((n) => {
    const [x, y] = effectiveNpcPosition(map.id, n);
    return [truncDiv(x + 8, 16), truncDiv(y + 8, 16)];
  });
  checkEqual(`maps.${map.id}.npcs`, npcPositions, mm.npcs);
  checkEqual(`maps.${map.id}.npc_names`, npcs.map((n) => n.name), mm.npcNames);

  const chests = entitiesDoc.chests.filter((c) => c.map === map.id);
  checkEqual(`maps.${map.id}.chests`, chests.map((c) => c.tile), mm.chests);

  const activeEnemies = entitiesDoc.enemies.filter((e) => e.map === map.id && e.spawn_gate === null);
  checkEqual(`maps.${map.id}.enemies`, activeEnemies.map((e) => [truncDiv(e.position[0], 16), truncDiv(e.position[1], 16)]), mm.enemies);
}

// ---------------------------------------------------------------------------
// 2. party / jobs / equipment / supplies / puzzles
// ---------------------------------------------------------------------------

{
  const engine = fresh();
  const status = JSON.parse(engine.get_party_status()).allies;
  for (const [i, ally] of partyDoc.allies.entries()) {
    const live = status[i];
    checkEqual(`party.${i}.identity`, [ally.name, ally.role, ally.index], [live.name, live.role, live.ally]);
    checkDeep(`party.${i}.stats`, [ally.base_stats.max_hp, ally.base_stats.max_hp, ally.base_stats.atk, ally.base_stats.def, ally.base_stats.speed],
      [live.max_hp, live.hp, live.atk, live.def, live.speed]);
    check(`party.${i}.equipment`, live.equipment === partyDoc.equipment[0].name && live.downed === false, live.equipment);
  }
  const jobUi = JSON.parse(engine.get_job_ui());
  checkEqual('party.jobs', partyDoc.jobs.map((j) => j.name), jobUi.jobs);
  checkEqual('party.max_jp', progressionDoc.job_progression.max_jp, jobUi.max_jp);
  for (const [i, ally] of partyDoc.allies.entries()) {
    checkEqual(`party.job.${i}.base`, ally.role, jobUi.allies[i].base);
    const skillNames = ally.skill_ids.map((id) => itemsDoc.skills.find((s) => s.stable_id === id).name);
    checkEqual(`party.job.${i}.skills`, skillNames, jobUi.allies[i].skills);
  }
  const treeUi = JSON.parse(engine.get_skill_tree_ui());
  for (const [i, ally] of partyDoc.allies.entries()) {
    const job = partyDoc.jobs[ally.primary_job];
    const live = treeUi.allies[i].jobs[0];
    checkEqual(`party.tree.${i}.job`, job.name, live.name);
    checkEqual(`party.tree.${i}.entries`, job.tree.map((entry) => {
      const skill = itemsDoc.skills.find((s) => s.stable_id === entry.skill_id);
      const requires = entry.requires === null ? null : itemsDoc.skills.find((s) => s.stable_id === job.tree[entry.requires].skill_id).name;
      return { name: skill.name, cost: entry.jp_cost, requires };
    }), live.skills.map((s) => ({ name: s.name, cost: s.cost, requires: s.requires })));
  }
  const equipUi = JSON.parse(engine.get_equipment_ui());
  checkEqual('party.equipment.items', partyDoc.equipment.map((e) => [e.name, e.atk_bonus, e.def_bonus]), equipUi.items.map((e) => [e.name, e.atk, e.def]));
  checkEqual('party.equipment.equipped', [0, 0, 0, 0], equipUi.equipped);

  const supplies = JSON.parse(engine.get_supplies());
  checkEqual('supplies.initial', [itemsDoc.supplies_initial.coins, itemsDoc.supplies_initial.tonics, false, false],
    [supplies.coins, supplies.tonics, supplies.merchant, supplies.captain]);

  const gate = JSON.parse(engine.get_vector_gate());
  checkEqual('puzzle.vector.terms', questsDoc.vector_gate.terms, gate.terms);
  checkEqual('puzzle.vector.initial', [false, false], [gate.solved, gate.gate_open]);

  const current = JSON.parse(engine.get_forest_current());
  checkEqual('puzzle.forest.currents', questsDoc.forest_current.currents, current.currents);
  checkEqual('puzzle.forest.target', questsDoc.forest_current.target, current.target);
  checkEqual('puzzle.forest.preview', questsDoc.forest_current.pond_tile, current.preview);
  checkEqual('puzzle.forest.reward', questsDoc.forest_current.reward_coins, current.reward);
  checkEqual('puzzle.forest.stage', 0, current.stage);

  const side = JSON.parse(engine.get_side_quest_ui());
  checkEqual('quest.side.initial', [0, 'none', 'Gema yang Hilang', false, false, false],
    [side.state, side.state_name, side.title, side.boss_active, side.gate_open, side.reward_claimed]);
  checkEqual('quest.side.objective.none', questsDoc.side_quest.objective_by_stage.none, side.objective);
}

// ---------------------------------------------------------------------------
// 2b. NPC schedules at 13:00 (the clock advances one frame per field update)
// ---------------------------------------------------------------------------

{
  // Map 6 (Pasar Titik) has no enemies or trainers, so 6000 idle updates are
  // safe there: 08:00 + 5h = 13:00. The clock survives set_map, so afterwards
  // every scheduled NPC can be checked at the 12..18 stop.
  const engine = at(6, mapsDoc.maps[6].spawn[0], mapsDoc.maps[6].spawn[1]);
  for (let i = 0; i < 6000; i++) {
    engine.set_input(0);
    engine.update();
  }
  checkEqual('clock.text_13', '13.00 · Siang', engine.get_clock());
  for (const schedule of entitiesDoc.schedules) {
    const stop = stopFor(schedule, 13);
    if (!stop) continue;
    engine.set_map(schedule.map, mapsDoc.maps[schedule.map].spawn[0], mapsDoc.maps[schedule.map].spawn[1]);
    const mm = JSON.parse(engine.get_minimap());
    const npc = entitiesDoc.npcs.find((n) => n.stable_id === schedule.npc_stable_id);
    const expected = [truncDiv(stop.position[0] + 8, 16), truncDiv(stop.position[1] + 8, 16)];
    checkEqual(`schedule.${schedule.stable_id}.hour13`, expected, mm.npcs[npc.index]);
  }
}

// ---------------------------------------------------------------------------
// 3. stage_state codec cases
// ---------------------------------------------------------------------------

for (const item of codecDoc.stage_state.cases) {
  const map = mapsDoc.maps[item.map];
  const engine = at(item.map, map.spawn[0], map.spawn[1]);
  engine.restore_stage_state(item.input);
  checkEqual(`codec.${item.id}.encoded`, item.expected_encoded, engine.get_stage_state());
  const expected = item.expected;
  checkEqual(`codec.${item.id}.flags`, expected.flags, engine.get_story_flags());
  const supplies = JSON.parse(engine.get_supplies());
  checkEqual(`codec.${item.id}.supplies`, [expected.coins, expected.tonics, expected.chart, expected.report],
    [supplies.coins, supplies.tonics, supplies.chart, supplies.reported]);
  checkEqual(`codec.${item.id}.sq`, expected.sq, JSON.parse(engine.get_side_quest_ui()).state);
  checkEqual(`codec.${item.id}.vg`, expected.vg, JSON.parse(engine.get_vector_gate()).solved);
  checkEqual(`codec.${item.id}.fc`, expected.fc, JSON.parse(engine.get_forest_current()).stage);
  checkEqual(`codec.${item.id}.enemy_count`, expected.enemy_count, engine.get_enemy_count());
  if (expected.gate2_open !== undefined) {
    checkEqual(`codec.${item.id}.gate2`, expected.gate2_open, engine.is_gate_open(2));
  }
  if (expected.cleared_enemy_ids) {
    const mm = JSON.parse(engine.get_minimap());
    const positions = mm.enemies;
    for (const id of expected.cleared_enemy_ids) {
      const enemy = entitiesDoc.enemies.find((e) => e.stable_id === id);
      const tile = [truncDiv(enemy.position[0], 16), truncDiv(enemy.position[1], 16)];
      check(`codec.${item.id}.cleared.${id}`, !positions.some((p) => p[0] === tile[0] && p[1] === tile[1]), JSON.stringify(tile));
    }
  }
}
{
  const engine = fresh();
  checkEqual('codec.fresh', codecDoc.stage_state.fresh_value_at_spawn, engine.get_stage_state());
}

// ---------------------------------------------------------------------------
// 4. job progress codec + progression API rules
// ---------------------------------------------------------------------------

for (const item of codecDoc.job_progress.cases) {
  const engine = fresh();
  checkEqual(`codec.job.${item.id}`, item.accepted, engine.restore_job_progress(item.input));
  if (item.accepted) {
    const saved = JSON.parse(engine.get_job_progress());
    checkEqual(`codec.job.${item.id}.version`, 2, saved.v);
  }
}
{
  const engine = fresh();
  check('api.set_secondary_job.same_as_primary', engine.set_secondary_job(0, 0) === false);
  check('api.set_secondary_job.other', engine.set_secondary_job(0, 1) === true);
  check('api.clear_secondary_job', engine.clear_secondary_job(0) === true);
  check('api.learn_job_skill.no_jp', engine.learn_job_skill(0, 0, 0) === false);
  engine.restore_job_progress('{"v":2,"jp":[[5,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]],"learned":[[0,0,0,0],[0,0,0,0],[0,0,0,0],[0,0,0,0]]}');
  check('api.learn_job_skill.first', engine.learn_job_skill(0, 0, 0) === true);
  check('api.learn_job_skill.no_double_pay', engine.learn_job_skill(0, 0, 0) === false);
  check('api.learn_job_skill.prerequisite', engine.learn_job_skill(0, 0, 1) === false);
  check('api.set_talisman.out_of_range', engine.set_talisman(4) === false);
  check('api.set_talisman.valid', engine.set_talisman(2) === true);
  check('api.set_equipment.valid', engine.set_equipment(0, 2) === true);
  check('api.set_equipment.out_of_range', engine.set_equipment(0, 3) === false);
  check('api.buy_tonic.not_near_merchant', engine.buy_tonic() === false);
  check('api.use_tonic.full_hp', engine.use_tonic() === false);
  check('api.solve_harbor_chart.not_near_captain', engine.solve_harbor_chart(2) === false);
}

// ---------------------------------------------------------------------------
// 5. seeded movement trace
// ---------------------------------------------------------------------------

function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const round3 = (v) => Math.round(v * 1000) / 1000;

function runMovementTrace(spec) {
  const engine = at(spec.setup.map, spec.setup.position[0], spec.setup.position[1]);
  const rng = mulberry32(spec.input.seed);
  const frames = [];
  let mask = 0;
  for (let frame = 0; frame < spec.input.frames; frame++) {
    if (frame % spec.input.change_every === 0) {
      mask = spec.input.direction_masks[Math.floor(rng() * spec.input.direction_masks.length)];
      if (rng() < spec.input.sprint_probability) mask |= 128;
    }
    engine.set_input(mask);
    engine.update();
    frames.push([frame, mask, Math.round(engine.get_pos_x() * 1000), Math.round(engine.get_pos_y() * 1000), Math.round(engine.get_stamina() * 1000)]);
  }
  return {
    final: {
      map: engine.get_map_index(),
      map_name: engine.get_map_name(),
      x: round3(engine.get_pos_x()),
      y: round3(engine.get_pos_y()),
      stamina: round3(engine.get_stamina()),
    },
    frames,
  };
}

const MOVEMENT_SPEC = {
  trace_id: 'movement.seed1',
  generator: 'tools/legacy_oracle.mjs',
  oracle: 'legacy public/pkg/game_wasm.js via initSync({module: bytes})',
  setup: { map: 0, position: [112.0, 96.0] },
  input: {
    kind: 'mulberry32 seeded walk',
    seed: 1,
    frames: 360,
    change_every: 6,
    direction_masks: [0, 1, 2, 4, 8, 5, 6, 9, 10],
    sprint_probability: 0.35,
    mask_bits: { up: 1, down: 2, left: 4, right: 8, a: 16, b: 32, p: 64, sprint: 128 },
  },
  sample_fields: ['frame', 'input_mask', 'x_milli', 'y_milli', 'stamina_milli'],
};

// ---------------------------------------------------------------------------
// 6. seeded battle trace
// ---------------------------------------------------------------------------

function battleState(engine) {
  if (!engine.is_battle()) return null;
  return JSON.parse(engine.get_battle_ui());
}

function findBattleStart() {
  const candidates = [[5, 208, 96], [5, 192, 80], [5, 224, 80], [5, 208, 64], [4, 40, 144], [3, 160, 128]];
  for (const [map, x, y] of candidates) {
    const engine = at(map, x, y);
    engine.set_input(32);
    engine.update();
    if (engine.is_battle()) return { engine, map, x, y };
  }
  throw new Error('no candidate position triggered a battle');
}

const BATTLE_SPEC = {
  trace_id: 'battle.seed7',
  generator: 'tools/legacy_oracle.mjs',
  oracle: 'legacy public/pkg/game_wasm.js via initSync({module: bytes})',
  trigger: 'stand within melee range of a map enemy and press B (opening strike starts the battle)',
  input: {
    kind: 'mulberry32 seeded battle policy',
    seed: 7,
    frames: 2000,
    mask_bits: { up: 1, down: 2, left: 4, right: 8, a: 16, b: 32, p: 64, sprint: 128 },
    policy: {
      menu: '45% A, 10% left, 10% right, 10% up (boost), 10% B quick attack, 10% P guard, 5% none',
      strike: 'A every 5th frame of the phase',
      enemy: 'P or B every 4th frame of the phase',
      other: 'no input',
    },
  },
  sample_fields: ['frame', 'input_mask', 'phase', 'actor', 'enemy_hp', 'ap', 'bp', 'boost', 'break_gauge', 'ally_hp'],
};

function runBattleTrace(spec) {
  const start = findBattleStart();
  const engine = start.engine;
  const rng = mulberry32(spec.input.seed);
  const frames = [];
  let phaseStart = 0;
  let previousPhase = null;
  for (let frame = 0; frame < spec.input.frames; frame++) {
    const state = battleState(engine);
    if (!state) {
      frames.push([frame, 0, 'ended']);
      break;
    }
    if (state.phase !== previousPhase) {
      phaseStart = frame;
      previousPhase = state.phase;
    }
    const inPhase = frame - phaseStart;
    let mask = 0;
    if (state.phase === 'menu') {
      const r = rng();
      if (r < 0.45) mask = 16;
      else if (r < 0.55) mask = 4;
      else if (r < 0.65) mask = 8;
      else if (r < 0.75) mask = 1;
      else if (r < 0.85) mask = 32;
      else if (r < 0.95) mask = 64;
    } else if (state.phase === 'strike') {
      mask = inPhase % 5 === 0 ? 16 : 0;
    } else if (state.phase === 'enemy') {
      mask = inPhase % 4 === 0 ? (rng() < 0.5 ? 64 : 32) : 0;
    }
    engine.set_input(mask);
    engine.update();
    const after = battleState(engine);
    frames.push([
      frame, mask,
      after ? after.phase : 'ended',
      after ? after.actor : -2,
      after ? after.hp : -1,
      after ? after.ap : -1,
      after ? after.bp : -1,
      after ? after.boost : -1,
      after ? after.break_gauge : -1,
      [0, 1, 2, 3].map((i) => engine.get_ally_hp(i)),
    ]);
    if (!after) break;
  }
  return {
    setup: { map: start.map, position: [start.x, start.y] },
    frames,
    outcome: frames[frames.length - 1][2],
  };
}

// ---------------------------------------------------------------------------
// write / verify traces
// ---------------------------------------------------------------------------

const tracesDir = join(DATA, 'traces');

function writeTrace(name, payload) {
  mkdirSync(tracesDir, { recursive: true });
  writeFileSync(join(tracesDir, `${name}.json`), `${JSON.stringify(payload, null, 2)}\n`);
}

function verifyTrace(name, spec, runner) {
  const expected = readJson(join(tracesDir, `${name}.json`));
  check(`trace.${name}.trace_id`, expected.trace_id === name, `${expected.trace_id}`);
  check(`trace.${name}.wasm_sha256`, expected.wasm_sha256 === WASM_SHA256,
    `trace was generated from ${expected.wasm_sha256}, current wasm is ${WASM_SHA256} (rerun with --write)`);
  const actual = runner(spec);
  checkDeep(`trace.${name}.final`, expected.final, actual.final);
  checkEqual(`trace.${name}.frame_count`, expected.frames.length, actual.frames.length);
  const n = Math.min(expected.frames.length, actual.frames.length);
  let mismatch = -1;
  for (let i = 0; i < n; i++) {
    if (JSON.stringify(expected.frames[i]) !== JSON.stringify(actual.frames[i])) { mismatch = i; break; }
  }
  check(`trace.${name}.frames`, mismatch === -1, mismatch === -1 ? '' : `first mismatch at frame index ${mismatch}: expected ${JSON.stringify(expected.frames[mismatch])} got ${JSON.stringify(actual.frames[mismatch])}`);
}

if (WRITE) {
  const movement = runMovementTrace(MOVEMENT_SPEC);
  writeTrace('movement.seed1', { contract_version: 'legacy-v1', wasm_sha256: WASM_SHA256, ...MOVEMENT_SPEC, ...movement });
  const battle = runBattleTrace(BATTLE_SPEC);
  writeTrace('battle.seed7', { contract_version: 'legacy-v1', wasm_sha256: WASM_SHA256, ...BATTLE_SPEC, ...battle });
  console.log(`wrote traces to ${tracesDir}`);
} else {
  verifyTrace('movement.seed1', MOVEMENT_SPEC, runMovementTrace);
  verifyTrace('battle.seed7', BATTLE_SPEC, runBattleTrace);
}

// ---------------------------------------------------------------------------
// summary
// ---------------------------------------------------------------------------

const failed = results.filter((r) => !r.ok);
const byPrefix = {};
for (const r of results) {
  const prefix = r.id.split('.')[0];
  byPrefix[prefix] ??= { pass: 0, fail: 0 };
  byPrefix[prefix][r.ok ? 'pass' : 'fail'] += 1;
}
for (const [prefix, counts] of Object.entries(byPrefix)) {
  console.log(`${counts.fail === 0 ? 'PASS' : 'FAIL'} ${prefix.padEnd(12)} ${counts.pass} passed, ${counts.fail} failed`);
}
if (failed.length) {
  console.error(`\n${failed.length} failing assertion(s):`);
  for (const r of failed.slice(0, 40)) console.error(`  - ${r.id}: ${r.detail}`);
  process.exit(1);
}
console.log(`\nOK: ${results.length} oracle assertions passed against ${wasmBin}`);
