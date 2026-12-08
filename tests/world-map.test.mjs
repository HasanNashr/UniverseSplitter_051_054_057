import test from 'node:test';
import assert from 'node:assert/strict';
import { WORLD_MAP_NODES, worldRoutePairs } from '../public/adventure-journal.mjs';

test('world map nodes cover every region exactly once inside the viewBox', () => {
  assert.equal(WORLD_MAP_NODES.length, 8);
  assert.deepEqual(WORLD_MAP_NODES.map(node => node.map).sort((a, b) => a - b), [0, 1, 2, 3, 4, 5, 6, 7]);
  for (const node of WORLD_MAP_NODES) {
    assert.ok(node.x >= 0 && node.x <= 620, `x node ${node.map}`);
    assert.ok(node.y >= 0 && node.y <= 300, `y node ${node.map}`);
  }
});

test('route pairs are unique undirected edges of the world graph', () => {
  const pairs = worldRoutePairs();
  const keys = pairs.map(([a, b]) => `${a}-${b}`);
  assert.equal(new Set(keys).size, keys.length, 'tidak boleh ada jalur ganda');
  assert.ok(pairs.every(([a, b]) => a < b), 'pasangan harus terurut');
  // Delapan wilayah terhubung sebagai satu pohon jalur.
  assert.equal(pairs.length, 7);
  const known = new Set(WORLD_MAP_NODES.map(node => node.map));
  for (const [a, b] of pairs) {
    assert.ok(known.has(a) && known.has(b), `jalur ${a}-${b} harus punya simpul`);
  }
});
