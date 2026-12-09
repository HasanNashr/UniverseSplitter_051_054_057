#!/usr/bin/env node
/**
 * Schema + golden validation for the extracted legacy contract.
 *
 * Usage: node tests/fixtures/legacy/validate.mjs
 *
 * Validates every data/legacy/v1/*.json against data/legacy/schema/v1.schema.json,
 * then checks cross-file invariants (stable ids, references, save-bit layout,
 * map shapes, manifest hashes) and the golden values in golden.json.
 * No legacy checkout or WASM is needed here; tools/legacy_oracle.mjs is the
 * independent oracle check.
 */

import { readFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const HERE = dirname(fileURLToPath(import.meta.url));
const REPO = resolve(HERE, '..', '..', '..');
const DATA = join(REPO, 'data', 'legacy', 'v1');
const SCHEMA = JSON.parse(readFileSync(join(REPO, 'data', 'legacy', 'schema', 'v1.schema.json'), 'utf8'));
const GOLDEN = JSON.parse(readFileSync(join(HERE, 'golden.json'), 'utf8'));

const errors = [];
const fail = (message) => errors.push(message);
const assert = (condition, message) => { if (!condition) fail(message); };
const canonical = (value) => {
  if (Array.isArray(value)) return value.map(canonical);
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.keys(value).sort().map((key) => [key, canonical(value[key])]));
  }
  return value;
};
const equal = (actual, expected, message) => {
  const a = JSON.stringify(canonical(actual));
  const e = JSON.stringify(canonical(expected));
  assert(a === e, `${message}: expected ${e}, got ${a}`);
};
const readJson = (path) => JSON.parse(readFileSync(path, 'utf8'));
const sha256 = (data) => createHash('sha256').update(data).digest('hex');

// ---------------------------------------------------------------------------
// Minimal JSON Schema (draft 2020-12 subset) validator
// ---------------------------------------------------------------------------

function typeOf(value) {
  if (value === null) return 'null';
  if (Array.isArray(value)) return 'array';
  if (Number.isInteger(value)) return 'integer';
  return typeof value;
}
function matchesType(value, type) {
  if (type === 'number') return typeof value === 'number';
  return typeOf(value) === type;
}
function resolveRef(root, ref) {
  if (!ref.startsWith('#/')) throw new Error(`unsupported $ref ${ref}`);
  return ref.slice(2).split('/').reduce((node, part) => {
    if (node === undefined) throw new Error(`unresolved $ref ${ref}`);
    return node[part.replace(/~1/g, '/').replace(/~0/g, '~')];
  }, root);
}
function formatPath(path) {
  return path.length ? path.join('.') : '<root>';
}
function validate(value, schema, root, path) {
  if (!schema || typeof schema !== 'object') return;
  const localErrors = [];
  const push = (message) => localErrors.push(`${formatPath(path)}: ${message}`);
  if (schema.$ref) {
    validate(value, resolveRef(root, schema.$ref), root, path);
    return;
  }
  for (const sub of schema.allOf ?? []) validate(value, sub, root, path);
  if (schema.anyOf) {
    const ok = schema.anyOf.some((sub) => {
      const before = errors.length;
      validate(value, sub, root, path);
      const passed = errors.length === before;
      if (!passed) errors.splice(before);
      return passed;
    });
    if (!ok) push('does not match any anyOf branch');
  }
  if (schema.oneOf) {
    const matches = schema.oneOf.filter((sub) => {
      const before = errors.length;
      validate(value, sub, root, path);
      const passed = errors.length === before;
      if (!passed) errors.splice(before);
      return passed;
    }).length;
    if (matches !== 1) push(`matches ${matches} oneOf branches`);
  }
  if (schema.type !== undefined) {
    const types = Array.isArray(schema.type) ? schema.type : [schema.type];
    if (!types.some((type) => matchesType(value, type))) push(`expected type ${types.join('|')}, got ${typeOf(value)}`);
  }
  if ('const' in schema) equal(value, schema.const, `${formatPath(path)} const`);
  if (schema.enum && !schema.enum.some((option) => JSON.stringify(option) === JSON.stringify(value))) {
    push(`value ${JSON.stringify(value)} not in enum ${JSON.stringify(schema.enum)}`);
  }
  if (typeof value === 'string') {
    if (schema.pattern && !new RegExp(schema.pattern, 'u').test(value)) push(`string does not match ${schema.pattern}`);
    if (schema.minLength !== undefined && [...value].length < schema.minLength) push(`shorter than ${schema.minLength}`);
  }
  if (typeof value === 'number') {
    if (schema.minimum !== undefined && value < schema.minimum) push(`number below ${schema.minimum}`);
    if (schema.maximum !== undefined && value > schema.maximum) push(`number above ${schema.maximum}`);
  }
  if (Array.isArray(value)) {
    if (schema.minItems !== undefined && value.length < schema.minItems) push(`fewer than ${schema.minItems} items`);
    if (schema.maxItems !== undefined && value.length > schema.maxItems) push(`more than ${schema.maxItems} items`);
    if (schema.items) value.forEach((item, i) => validate(item, schema.items, root, [...path, String(i)]));
  }
  if (value && typeof value === 'object' && !Array.isArray(value)) {
    if (schema.minProperties !== undefined && Object.keys(value).length < schema.minProperties) push(`fewer than ${schema.minProperties} properties`);
    for (const key of schema.required ?? []) {
      if (!(key in value)) push(`missing required property ${key}`);
    }
    for (const [key, sub] of Object.entries(schema.properties ?? {})) {
      if (key in value) validate(value[key], sub, root, [...path, key]);
    }
    if (schema.additionalProperties === false) {
      for (const key of Object.keys(value)) {
        if (!(key in (schema.properties ?? {}))) push(`unexpected property ${key}`);
      }
    }
  }
  for (const message of localErrors) errors.push(message);
}

// ---------------------------------------------------------------------------
// Load documents
// ---------------------------------------------------------------------------

const docs = {};
for (const [file, schema] of Object.entries(SCHEMA.documents)) {
  const doc = readJson(join(DATA, file));
  docs[file.replace(/\.json$/, '')] = doc;
  validate(doc, schema, SCHEMA, [file]);
}
const {
  manifest, maps, entities, dialogues, party, items_skills: items,
  flags, quests, progression, formulas, save_codec: codec,
} = docs;

// ---------------------------------------------------------------------------
// Version metadata
// ---------------------------------------------------------------------------

for (const [name, doc] of Object.entries(docs)) {
  equal([doc.schema_version, doc.contract_version], ['1.0.0', 'legacy-v1'], `${name} version metadata`);
  assert(doc.generated_by === 'tools/extract_legacy.py', `${name}: generated_by`);
  assert(Array.isArray(doc.legacy_sources) && doc.legacy_sources.length > 0, `${name}: legacy_sources`);
}

// ---------------------------------------------------------------------------
// Stable ids and references
// ---------------------------------------------------------------------------

function uniqueIds(items, label) {
  const seen = new Set();
  for (const item of items) {
    const id = item.stable_id ?? item.id;
    assert(typeof id === 'string' && id.length > 0, `${label}: missing id`);
    assert(!seen.has(id), `${label}: duplicate id ${id}`);
    seen.add(id);
  }
  return seen;
}

const entityIds = {};
for (const key of ['npcs', 'trainers', 'portals', 'signs', 'chests', 'crates', 'plates', 'gates', 'enemies']) {
  entityIds[key] = uniqueIds(entities[key], `entities.${key}`);
}
const dialogueIds = uniqueIds(dialogues.dialogues, 'dialogues');
const skillIds = uniqueIds(items.skills, 'skills');
uniqueIds(party.jobs, 'jobs');
uniqueIds(party.allies, 'allies');

for (const npc of entities.npcs) assert(dialogueIds.has(npc.dialogue_id), `npc ${npc.stable_id}: dialogue ${npc.dialogue_id}`);
for (const sign of entities.signs) assert(dialogueIds.has(sign.text_id), `sign ${sign.stable_id}: text ${sign.text_id}`);
for (const chest of entities.chests) assert(dialogueIds.has(chest.text_id), `chest ${chest.stable_id}: text ${chest.text_id}`);
for (const npc of entities.npcs) {
  if (npc.path_action.text_id) assert(dialogueIds.has(npc.path_action.text_id), `npc ${npc.stable_id}: path text`);
}
for (const skillId of [
  ...party.allies.flatMap((ally) => ally.skill_ids),
  ...party.jobs.flatMap((job) => [...job.skill_ids, ...job.tree.map((entry) => entry.skill_id)]),
  ...party.mastery_skill_ids,
]) {
  assert(skillIds.has(skillId), `unknown skill reference ${skillId}`);
}
for (const ally of party.allies) {
  assert(Number.isInteger(ally.primary_job) && party.jobs[ally.primary_job], `ally ${ally.name}: primary_job`);
  equal(party.jobs[ally.primary_job].name, ally.role, `ally ${ally.name}: role must equal its primary job`);
}
equal(party.mastery_skill_ids.length, party.jobs.length, 'one mastery skill per job');

// ---------------------------------------------------------------------------
// Maps
// ---------------------------------------------------------------------------

const legendIds = new Set(maps.tile_legend.map((tile) => tile.id));
equal(maps.maps.length, 8, 'map count');
maps.maps.forEach((map, index) => {
  equal(map.id, index, `map ${index}: id equals array position`);
  equal(map.tiles.length, map.w * map.h, `map ${map.id}: tile count`);
  equal(map.pixel_size, [map.w * 16, map.h * 16], `map ${map.id}: pixel size`);
  const counts = {};
  for (const tile of map.tiles) {
    assert(legendIds.has(tile), `map ${map.id}: unknown tile ${tile}`);
    counts[tile] = (counts[tile] ?? 0) + 1;
  }
  equal(Object.fromEntries(Object.entries(counts).sort()), map.tile_counts, `map ${map.id}: tile counts`);
});

// ---------------------------------------------------------------------------
// Entities
// ---------------------------------------------------------------------------

const graphEdges = entities.world_graph.edges.map((edge) => [...edge].sort((a, b) => a - b));
equal(graphEdges, GOLDEN.world_graph_edges, 'world graph edges');
for (const portal of entities.portals) {
  assert(portal.target_map >= 0 && portal.target_map < 8, `portal ${portal.stable_id}: target map`);
  assert(portal.target_map !== portal.map, `portal ${portal.stable_id}: must lead to another map`);
  equal(portal.center_tile, [
    Math.trunc((portal.rect[0] + portal.rect[2] / 2) / 16),
    Math.trunc((portal.rect[1] + portal.rect[3] / 2) / 16),
  ], `portal ${portal.stable_id}: centre tile`);
}
for (const edge of GOLDEN.world_graph_edges) {
  assert(graphEdges.some(([a, b]) => a === edge[0] && b === edge[1]), `world graph missing ${edge}`);
}

for (const [label, key] of [['enemies', 'enemies'], ['trainers', 'trainers']]) {
  const offsets = entities[key].map((entity) => entity.save_bit.global_offset).sort((a, b) => a - b);
  equal(offsets, Array.from({ length: offsets.length }, (_, i) => i), `${label}: global save offsets are contiguous`);
  equal(entities.save_bit_totals[key], offsets.length, `${label}: save_bit_totals`);
}
for (const enemy of entities.enemies) {
  if (!['harbor_chart', 'side_quest_active', null].includes(enemy.spawn_gate)) fail(`enemy ${enemy.stable_id}: spawn_gate`);
}

// ---------------------------------------------------------------------------
// Flags
// ---------------------------------------------------------------------------

const flagNames = new Set(flags.story_flags.map((flag) => flag.name));
equal(flags.story_flags.map((flag) => flag.bit), [1, 2, 4, 8, 16, 32, 64, 128], 'story flag bits');
equal(entities.chests.map((chest) => [chest.stable_id, chest.grant_flag.bit]),
  flags.chest_flag_sources.map((entry) => [entry.chest, entry.flag_bit]).sort(),
  'chest flag sources match entities');
for (const flag of flags.story_flags) assert(flagNames.has(flag.name), `flag ${flag.name}`);
equal(flags.progress_keys.map((key) => key.key), ['sq', 'vg', 'fc'], 'progress keys');

// ---------------------------------------------------------------------------
// Party / items
// ---------------------------------------------------------------------------

equal(items.skills.length, skillIds.size, 'skill catalog is deduplicated');
for (const skill of items.skills) {
  assert(['Attack', 'Heavy', 'Heal', 'Guard'].includes(skill.kind), `skill ${skill.name}: kind`);
  assert(skill.owners.length > 0, `skill ${skill.name}: owners`);
}
equal(party.talismans.map((t) => t.index), [0, 1, 2, 3], 'talisman indices');
equal(party.equipment.map((e) => e.index), [0, 1, 2], 'equipment indices');
for (const job of party.jobs) {
  job.tree.forEach((entry, i) => {
    equal(entry.index, i, `job ${job.name}: tree index ${i}`);
    if (entry.requires !== null) assert(entry.requires < entry.index, `job ${job.name}: prerequisite must be earlier`);
  });
}

// ---------------------------------------------------------------------------
// Progression
// ---------------------------------------------------------------------------

equal(progression.job_progression.jp_per_level, GOLDEN.jp_rules.per_level, 'jp per level');
equal(progression.job_progression.max_jp, GOLDEN.jp_rules.max, 'max jp');
equal(progression.job_progression.mastery_threshold, GOLDEN.jp_rules.mastery_threshold, 'mastery threshold');
equal(progression.supplies.initial, GOLDEN.initial_supplies, 'initial supplies');
equal(progression.equipment.default, [0, 0, 0, 0], 'equipment default');

// ---------------------------------------------------------------------------
// Formulas
// ---------------------------------------------------------------------------

const ruleIds = [];
(function walk(value) {
  if (Array.isArray(value)) return value.forEach(walk);
  if (value && typeof value === 'object') {
    if ('snippet_verified' in value) {
      assert(value.snippet_verified === true, `rule ${value.id}: snippet not verified`);
      ruleIds.push(value.id);
    }
    Object.values(value).forEach(walk);
  }
})(formulas);
assert(new Set(ruleIds).size === ruleIds.length, `formula rule ids are unique (${ruleIds.length} rules)`);
assert(ruleIds.length >= GOLDEN.formula_minimum_verified_rules, `expected at least ${GOLDEN.formula_minimum_verified_rules} verified formula rules, got ${ruleIds.length}`);
equal(formulas.coordinates.logical_resolution, [240, 160], 'logical resolution');
equal(formulas.battle.talisman.map((t) => t.armor), [0, 0, 3, 0], 'talisman armor column');
equal(formulas.battle.talisman.map((t) => t.ap_bonus), [0, 1, 0, 0], 'talisman AP column');
equal(formulas.battle.talisman.map((t) => t.bp_bonus), [0, 0, 0, 1], 'talisman BP column');
equal(formulas.vision.per_map['4'].tint, [26, 16, 10], 'vision tint map 4');
equal(formulas.clock.find((rule) => rule.id === 'clock.start_frame').value, 9600, 'start frame');

// ---------------------------------------------------------------------------
// Save codec
// ---------------------------------------------------------------------------

function parseStageState(text) {
  const parts = text.split('|');
  const version = parts.shift();
  const fields = {};
  for (const part of parts) {
    const eq = part.indexOf('=');
    if (eq < 0) continue;
    fields[part.slice(0, eq)] = part.slice(eq + 1);
  }
  return { version, fields };
}

const fresh = parseStageState(codec.stage_state.fresh_value_at_spawn);
equal(fresh.version, 'v1', 'fresh stage_state version');
equal(Object.keys(fresh.fields), codec.stage_state.canonical_field_order, 'fresh stage_state field order');
equal(fresh.fields.e.length, codec.stage_state.bit_string_lengths.e, 'fresh e bit length');
equal(fresh.fields.t.length, codec.stage_state.bit_string_lengths.t, 'fresh t bit length');
equal(fresh.fields.c.split('/').length, codec.stage_state.bit_string_lengths.c_groups, 'fresh c groups');
equal([fresh.fields.f, fresh.fields.coins, fresh.fields.tonics, fresh.fields.chart, fresh.fields.report, fresh.fields.sq, fresh.fields.vg, fresh.fields.fc],
  ['0', '10', '1', '0', '0', '0', '0', '0'], 'fresh stage_state defaults');

for (const item of codec.stage_state.cases) {
  const parsed = parseStageState(item.expected_encoded);
  equal(parsed.fields.e.length, codec.stage_state.bit_string_lengths.e, `case ${item.id}: e length`);
  equal(parsed.fields.t.length, codec.stage_state.bit_string_lengths.t, `case ${item.id}: t length`);
  equal(parsed.fields.c.split('/').length, 8, `case ${item.id}: c groups`);
  assert(item.map >= 0 && item.map < 8, `case ${item.id}: map index`);
}

// ---------------------------------------------------------------------------
// Manifest determinism
// ---------------------------------------------------------------------------

const generated = readdirSync(DATA).filter((name) => name.endsWith('.json') && name !== 'manifest.json').sort();
equal(manifest.generated_files.map((entry) => entry.path).sort(), generated, 'manifest lists every generated document');
for (const entry of manifest.generated_files) {
  const data = readFileSync(join(DATA, entry.path));
  equal([entry.bytes, entry.sha256], [data.length, sha256(data)], `manifest hash for ${entry.path}`);
}
assert(manifest.source_files.every((entry) => !entry.path.includes('\\') && !entry.path.startsWith('/')), 'manifest source paths are relative POSIX paths');

// ---------------------------------------------------------------------------
// Golden values
// ---------------------------------------------------------------------------

equal(maps.maps.map((map) => ({ id: map.id, name: map.name, w: map.w, h: map.h, spawn: map.spawn })), GOLDEN.maps, 'golden maps');
equal(Object.fromEntries(Object.entries(manifest.record_counts.entities).sort()), Object.fromEntries(Object.entries(GOLDEN.entity_counts).sort()), 'golden entity counts');
equal(entities.save_bit_totals, GOLDEN.save_bit_totals, 'golden save bit totals');
equal(party.allies.map((ally) => ({ name: ally.name, role: ally.role, ...ally.base_stats })), GOLDEN.party, 'golden party stats');
equal(items.skills.length, GOLDEN.skills_count, 'golden skill count');
equal(dialogues.dialogues.length, GOLDEN.dialogues_count, 'golden dialogue count');
equal(entities.schedules.length, GOLDEN.schedule_count, 'golden schedule count');
equal(codec.stage_state.fresh_value_at_spawn, GOLDEN.fresh_stage_state, 'golden fresh stage_state');
equal(quests.vector_gate.resultant, GOLDEN.vector_gate_resultant, 'golden vector gate resultant');
equal(quests.forest_current.target, GOLDEN.forest_current_target, 'golden forest current target');
equal(quests.forest_current.pond_tile, GOLDEN.forest_current_preview, 'golden forest pond/preview');
equal(quests.forest_current.reward_coins, GOLDEN.forest_current_reward, 'golden forest reward');
equal(quests.harbor_chart.answer, GOLDEN.harbor_chart_answer, 'golden harbor answer');
equal(quests.harbor_chart.reward_coins, GOLDEN.harbor_chart_reward, 'golden harbor reward');
equal(quests.vector_gate.resultant, quests.vector_gate.terms.reduce(([ax, ay], [bx, by]) => [ax + bx, ay + by], [0, 0]), 'vector resultant equals term sum');
equal(quests.forest_current.target, quests.forest_current.currents[0].map((v, i) => v + quests.forest_current.currents[1][i]), 'forest target equals west+north');
equal(quests.harbor_chart.answer, quests.harbor_chart.terms[0][0] * quests.harbor_chart.terms[1][0] + quests.harbor_chart.terms[0][1] * quests.harbor_chart.terms[1][1], 'harbor answer equals dot product');

// ---------------------------------------------------------------------------
// Report
// ---------------------------------------------------------------------------

if (errors.length) {
  console.error(`FAIL: ${errors.length} validation error(s)`);
  for (const message of errors.slice(0, 60)) console.error(`  - ${message}`);
  process.exit(1);
}
console.log(`OK: ${Object.keys(SCHEMA.documents).length} documents validated against the schema`);
console.log(`OK: ${ruleIds.length} verified formula rules, ${maps.maps.length} maps, ${entityIds.npcs.size} NPCs, ${dialogueIds.size} dialogues, ${skillIds.size} skills`);
console.log('OK: cross-file references, save-bit layout, manifest hashes and golden values');
