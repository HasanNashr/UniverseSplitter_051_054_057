// Run with PLAYWRIGHT_MODULE pointing to playwright-core/index.mjs if not installed locally.
// Login/save are intercepted fixtures; the production WASM engine is not mocked.
import { mkdir, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';
import assert from 'node:assert/strict';
const { chromium } = await import(process.env.PLAYWRIGHT_MODULE ? pathToFileURL(process.env.PLAYWRIGHT_MODULE).href : 'playwright-core');
const output=resolve(process.env.VV_QA_OUTPUT || 'artifacts/viewport');
await mkdir(output,{recursive:true});
const browser=await chromium.launch({headless:true,...(process.env.CHROME_PATH?{executablePath:process.env.CHROME_PATH}:{})});
const sizes=[[1920,1080],[1366,768],[1280,720],[390,844],[844,390],[360,740]];
const reports=[];
async function enter(page,battle,position={}){
  await page.route('**/api/login',r=>r.fulfill({json:{user_id:'qa-viewport-only',slot:3,pos_x:position.x??(battle?88:112),pos_y:position.y??(battle?64:96),map_id:String(position.map??(battle?1:0)),stage_state:'',spotted_count:0}}));
  await page.route('**/api/save',r=>r.fulfill({json:{ok:true}}));
  await page.goto((process.env.VV_URL || 'http://localhost:3000/')+'?qa=viewport');
  await page.waitForFunction(()=>window.__moduleReady===true);
  await page.evaluate(async()=>{
    const mod=await import('./pkg/game_wasm.js');
    const set=mod.GameEngine.prototype.set_input;
    mod.GameEngine.prototype.set_input=function(bits){window.__qaEngine=this;return set.call(this,bits);};
    document.getElementById('save-slot').value='3';
    document.getElementById('login-form').dispatchEvent(new Event('submit',{bubbles:true,cancelable:true}));
  });
  await page.waitForFunction(()=>document.getElementById('login-box').hidden&&window.__qaEngine);
  if(battle) await page.waitForFunction(()=>!document.getElementById('battle-commands').hidden);
  await page.waitForTimeout(180);
}
async function measure(page){
 return page.evaluate(()=>{
  const rect=el=>{const r=el.getBoundingClientRect();return{x:r.x,y:r.y,width:r.width,height:r.height,right:r.right,bottom:r.bottom};};
  const visible=el=>!el.closest('[hidden]')&&getComputedStyle(el).display!=='none'&&el.getBoundingClientRect().width>0&&el.getBoundingClientRect().height>0;
  const canvas=document.getElementById('gba'),c=rect(canvas);
  const buttons=[...document.querySelectorAll('#battle-panel button')].filter(visible).map(el=>({text:el.textContent.trim(),...rect(el)}));
  const clipped=buttons.filter(r=>r.x<-.5||r.y<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5);
  const critical=[...document.querySelectorAll('#battle-actor,#battle-resources,#battle-order,#battle-foe,#battle-foe-hp,.battle-enemy-details,.party-panel')].filter(visible).map(el=>({id:el.id||el.className,...rect(el)}));
  const clippedCritical=critical.filter(r=>r.x<-.5||r.y<-.5||r.right>innerWidth+.5||r.bottom>innerHeight+.5);
  return {width:innerWidth,height:innerHeight,scrollHeight:document.documentElement.scrollHeight,scrollWidth:document.documentElement.scrollWidth,canvas:{...c,bufferWidth:canvas.width,bufferHeight:canvas.height},buttons,clipped,critical,clippedCritical,navbar:document.querySelector('.topbar')!==null,debugVisible:visible(document.getElementById('status')),inBattle:document.getElementById('game-shell').classList.contains('in-battle'),layers:[...document.querySelectorAll('[data-layer]')].map(el=>({name:el.dataset.layer,...rect(el)}))};
 });
}
try{
 for(const [width,height] of sizes){
  for(const battle of [false,true]){
   const page=await browser.newPage({viewport:{width,height},isMobile:width<=844&&height<=844,hasTouch:width<=844});
   const errors=[];page.on('pageerror',e=>errors.push(e.message));
   await enter(page,battle);
   const report={scene:battle?'battle':'exploration',...(await measure(page)),errors};
   assert.equal(await page.locator('#field-menu').isVisible(),false,'closed pause menu must not paint over gameplay');
   await page.screenshot({path:resolve(output,`${report.scene}-${width}x${height}.png`)});
   assert.ok(report.scrollHeight<=height,`vertical page overflow ${JSON.stringify(report)}`);
   assert.ok(report.scrollWidth<=width,'horizontal page overflow');
   assert.equal(report.navbar,false);assert.equal(report.debugVisible,false);assert.deepEqual(report.clipped,[]);
   assert.deepEqual(report.clippedCritical,[]);
   assert.ok(Math.abs(report.canvas.width/report.canvas.bufferWidth-report.canvas.height/report.canvas.bufferHeight)<.01,'distorted pixel ratio');
   assert.deepEqual(errors,[]);
   if(battle){
    const initial=await page.evaluate(()=>JSON.parse(__qaEngine.get_battle_ui()));
    assert.equal(await page.locator('#battle-skills').isVisible(),false,'no permanent skill grid');
    await page.locator('[data-nav="items"]').click();
    assert.match(await page.locator('.battle-navigation-items').textContent(),/luar pertarungan/);
    await page.keyboard.press('Escape');
    await page.locator('[data-nav="skills"]').click();
    assert.equal(await page.locator('#battle-skills').isVisible(),true);
    await page.locator('[data-command="select"]').first().click();
    const preview=await page.evaluate(()=>JSON.parse(__qaEngine.get_battle_ui()));
    assert.equal(preview.ap,initial.ap,'selection must not spend AP');
    await page.locator('[data-command="boost-up"]').click();
    assert.equal((await page.evaluate(()=>JSON.parse(__qaEngine.get_battle_ui()))).boost,1);
    const skillBounds=await measure(page);
    assert.deepEqual(skillBounds.clipped,[],`skill submenu clipped at ${width}x${height}: ${JSON.stringify(skillBounds.clipped)}`);
    assert.deepEqual(skillBounds.clippedCritical,[],`critical skill HUD clipped at ${width}x${height}`);
    await page.screenshot({path:resolve(output,`skills-${width}x${height}.png`)});
    await page.locator('[data-command="confirm"]').click();
    assert.equal(await page.locator('#battle-commands').getAttribute('data-navigation'),'target');
    const targetBounds=await measure(page);assert.deepEqual(targetBounds.clipped,[]);
    await page.screenshot({path:resolve(output,`target-${width}x${height}.png`)});
    await page.keyboard.press('Escape');
    assert.equal(await page.locator('#battle-commands').getAttribute('data-navigation'),'skills');
    await page.locator('[data-command="confirm"]').click();
    await page.locator('.battle-navigation-target [data-nav="confirm"]').click();
    await page.waitForFunction(()=>JSON.parse(__qaEngine.get_battle_ui()).phase==='strike');
    await page.waitForFunction(()=>__qaEngine.get_battle_text().includes('SEKARANG'),{},{polling:'raf'});
    await page.keyboard.press('Space');
    await page.waitForFunction(()=>JSON.parse(__qaEngine.get_battle_ui()).hp<50);
    report.functional={mainHierarchy:true,itemsHonest:true,previewNonConsuming:true,boost:true,targetConfirmation:true,cancel:true,skillExecution:true,timingInput:true};
   }
   if(!battle){
    const before=await page.evaluate(()=>({x:__qaEngine.get_pos_x(),y:__qaEngine.get_pos_y()}));
    await page.keyboard.down('d');await page.waitForTimeout(180);await page.keyboard.up('d');
    const after=await page.evaluate(()=>({x:__qaEngine.get_pos_x(),y:__qaEngine.get_pos_y()}));
    assert.ok(after.x!==before.x||after.y!==before.y,'movement regression');
    await page.keyboard.press('Escape');await page.waitForFunction(()=>document.getElementById('field-menu').open);
    const paused=await page.evaluate(()=>({x:__qaEngine.get_pos_x(),y:__qaEngine.get_pos_y()}));
    await page.keyboard.press('d');await page.waitForTimeout(80);
    assert.deepEqual(await page.evaluate(()=>({x:__qaEngine.get_pos_x(),y:__qaEngine.get_pos_y()})),paused,'pause must stop simulation');
    const menu=await page.locator('#field-menu').boundingBox();assert.ok(menu.y>=0&&menu.y+menu.height<=height+.5);
    await page.locator('[data-menu-target="map"]').click();await page.screenshot({path:resolve(output,`pause-${width}x${height}.png`)});
    await page.locator('[data-menu-target="save"]').click();await page.locator('#btn-save').click();await page.waitForFunction(()=>document.getElementById('save-msg').textContent.includes('tersimpan'));
    await page.keyboard.press('Escape');await page.waitForFunction(()=>!document.getElementById('field-menu').open);
    assert.equal(await page.evaluate(()=>document.activeElement.id),'gba');
    report.functional={movement:true,pauseStopsSimulation:true,pauseFits:true,map:true,saveRequest:true,focusRestored:true};
   }
   reports.push(report);await page.close();
   await writeFile(resolve(output,'results.json'),JSON.stringify(reports,null,2));
   console.log(`PASS ${report.scene} ${width}x${height}: document ${report.scrollWidth}x${report.scrollHeight}, ${report.buttons.length} battle buttons in bounds`);
  }
 }
 const flow=await browser.newPage({viewport:{width:1366,height:768},reducedMotion:'reduce'});
 await enter(flow,false,{x:64,y:80});
 await flow.keyboard.press('Space');
 await flow.waitForFunction(()=>__qaEngine.get_cutscene_phase()>0);
 await flow.keyboard.press('Escape');
 await flow.waitForFunction(()=>__qaEngine.get_cutscene_phase()===0);
 assert.equal(await flow.locator('#field-menu').isVisible(),false,'skip must not also open pause');
 await flow.screenshot({path:resolve(output,'dialogue-after-cinematic-skip.png')});
 for(let i=0;i<12&&await flow.evaluate(()=>Boolean(__qaEngine.get_dialogue_text()));i++){
   await flow.keyboard.press('Space');await flow.waitForTimeout(100);
 }
 assert.equal(await flow.evaluate(()=>__qaEngine.get_dialogue_text()),'');
 await flow.keyboard.down('d');await flow.waitForTimeout(200);await flow.keyboard.up('d');
 await flow.keyboard.press('Escape');await flow.waitForFunction(()=>document.getElementById('field-menu').open);
 for(const name of ['journal','inventory','gear','jobs','status','settings','save','map']){
   await flow.locator(`[data-menu-target="${name}"]`).click();
   assert.equal(await flow.locator(`[data-menu-page="${name}"]`).first().isVisible(),true);
 }
 await flow.keyboard.press('Escape');
 for(const [width,height] of [[390,844],[844,390],[1920,1080]]){
   await flow.setViewportSize({width,height});await flow.waitForTimeout(100);
   const r=await measure(flow);assert.ok(r.scrollHeight<=height&&r.scrollWidth<=width);
   assert.ok(Math.abs(r.canvas.width/r.canvas.bufferWidth-r.canvas.height/r.canvas.bufferHeight)<.01);
 }
 reports.push({scene:'regression-flows',cinematicSkip:true,dialogueReturns:true,allPauseCategories:true,resizeAndRotate:true,reducedMotion:true});
 await writeFile(resolve(output,'results.json'),JSON.stringify(reports,null,2));
 console.log('PASS cinematic skip → dialogue, all pause categories, reduced motion and live resize/rotation');
 await flow.close();
}finally{await browser.close();}
console.log(`Evidence: ${output}`);
