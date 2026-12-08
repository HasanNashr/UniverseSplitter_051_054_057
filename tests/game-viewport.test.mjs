import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { viewportPlan } from '../public/ui/game-viewport.mjs';

const sizes = [[1920,1080],[1366,768],[1280,720],[390,844],[844,390],[360,740]];
for (const [width,height] of sizes) {
  test(`field ${width}x${height} expands the camera without distorting pixels`, () => {
    const p = viewportPlan(width,height);
    assert.equal(p.crop,null);
    assert.ok(p.width >= 240 && p.width <= 1024);
    assert.ok(p.height >= 240 && p.height <= 1024);
    assert.equal(p.width % 2,0);
    assert.equal(p.height % 2,0);
    assert.ok(p.width*p.scale <= width+.001);
    assert.ok(p.height*p.scale <= height+.001);
    assert.ok((p.width*p.scale)*(p.height*p.scale)/(width*height) > .98);
    if (width/height>1.7) assert.ok(p.width>480, 'desktop must expose more world, not stretch 480px');
  });
  test(`battle ${width}x${height} preserves both formations and safe vertical band`, () => {
    const p = viewportPlan(width,height,{battle:true});
    assert.equal(p.crop.x,0);
    assert.equal(p.crop.width,480);
    assert.ok(p.crop.y <= 34*2);
    assert.ok(p.crop.y+p.crop.height>=128*2);
    assert.ok(p.width*p.scale<=width+.001);
    assert.ok(p.height*p.scale<=height+.001);
  });
}
test('cinematic uses the complete original 3:2 frame', () => {
  assert.deepEqual(viewportPlan(1366,768,{cinematic:true}).crop,{x:0,y:0,width:480,height:320});
});
test('scene layers replace the page header; controls reside in the pause scene', () => {
  const html=readFileSync(new URL('../public/index.html',import.meta.url),'utf8');
  for(const layer of ['world-layer','hud-layer','battle-layer','menu-layer','dialogue-layer','cinematic-layer']) assert.ok(html.includes(`id="${layer}"`));
  assert.ok(!html.includes('<header class="topbar">'));
  assert.match(html,/data-menu-page="settings"[\s\S]*?id="btn-fullscreen"/);
  assert.match(html,/data-menu-page="save"[\s\S]*?id="btn-save"/);
  assert.match(html,/gameInput.clear\(\);[\s\S]*?fieldMenu.showModal\(\)/);
  assert.match(html,/fieldMenu.addEventListener\('close',[\s\S]*?focusGame\(\)/);
});
