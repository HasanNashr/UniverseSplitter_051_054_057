// Prototipe HD-2D dengan Three.js: sprite piksel 2D di dunia 3D, kamera miring,
// lalu post-processing 2D di atas hasil render. Terisolasi dari game utama.
export const VIEW_W = 480;
export const VIEW_H = 320;

// Kemiringan kamera dibatasi agar sprite tetap terbaca dan horizon tidak berputar liar.
export function cameraTilt(degrees) {
  const value = Number(degrees);
  if (!Number.isFinite(value)) return 22;
  return Math.min(35, Math.max(10, value));
}

// Kedalaman dipakai untuk mengurutkan kabut dan skala sprite.
export function depthBand(z) {
  if (!Number.isFinite(z)) return 0;
  return Math.max(0, Math.min(2, Math.floor((z + 6) / 5)));
}

export function windowScale(width, target = 960) {
  if (!(width > 0) || !(target > 0)) return 1;
  return Math.max(1, Math.floor(target / width));
}

// Zona mati ala JRPG: kamera diam selama pemain di dalam kotak, lalu mengikuti
// hanya sejauh yang diperlukan agar pemain tetap di tepi kotak.
export function deadZoneTarget(camera, player, halfSize) {
  if (![camera, player, halfSize].every(Number.isFinite) || halfSize < 0) return camera;
  if (player > camera + halfSize) return player - halfSize;
  if (player < camera - halfSize) return player + halfSize;
  return camera;
}

// Peredam frame-rate independent untuk kamera yang mengikuti pemain.
export function damp(current, target, dt, speed = 4) {
  if (![current, target, dt, speed].every(Number.isFinite) || dt <= 0) return Number.isFinite(current) ? current : 0;
  return current + (target - current) * (1 - Math.exp(-speed * dt));
}

// Gerak delapan arah: vektor dinormalisasi agar diagonal tidak lebih cepat.
export function moveVector(keys, speed = 3.2) {
  const x = (keys?.right ? 1 : 0) - (keys?.left ? 1 : 0);
  const z = (keys?.down ? 1 : 0) - (keys?.up ? 1 : 0);
  const length = Math.hypot(x, z);
  if (!length) return { x: 0, z: 0 };
  return { x: x / length * speed, z: z / length * speed };
}

// Tabrakan lingkaran sederhana dengan batas dunia.
export function blocked(x, z, obstacles = [], radius = 0.5, bound = 15) {
  if (!Number.isFinite(x) || !Number.isFinite(z) || Math.abs(x) > bound || Math.abs(z) > bound) return true;
  return obstacles.some(item => Math.hypot(x - item.x, z - item.z) < item.r + radius);
}

// Palet siang-malam: empat jangkar, diinterpolasi melingkar 24 jam.
const DAY_ANCHORS = [
  { hour: 0, sky: '#101a33', sunColor: '#8fa6ff', sunIntensity: 0.5, hemiIntensity: 0.5, lantern: 1.4 },
  { hour: 6, sky: '#3a2a3a', sunColor: '#ffb27a', sunIntensity: 1.2, hemiIntensity: 0.9, lantern: 0.8 },
  { hour: 12, sky: '#2a4a6a', sunColor: '#fff2d0', sunIntensity: 2.4, hemiIntensity: 1.6, lantern: 0.2 },
  { hour: 18, sky: '#4a2a3a', sunColor: '#ff9a5a', sunIntensity: 1.4, hemiIntensity: 1.0, lantern: 1.0 },
  { hour: 24, sky: '#101a33', sunColor: '#8fa6ff', sunIntensity: 0.5, hemiIntensity: 0.5, lantern: 1.4 },
];

function mixHex(a, b, t) {
  const parse = value => [1, 3, 5].map(i => parseInt(value.slice(i, i + 2), 16));
  const [ar, ag, ab] = parse(a);
  const [br, bg, bb] = parse(b);
  const channel = (x, y) => Math.round(x + (y - x) * t).toString(16).padStart(2, '0');
  return `#${channel(ar, br)}${channel(ag, bg)}${channel(ab, bb)}`;
}

export function timeOfDayPalette(hour) {
  const value = Number(hour);
  const h = Number.isFinite(value) ? ((value % 24) + 24) % 24 : 12;
  const index = DAY_ANCHORS.findIndex(anchor => anchor.hour > h);
  const from = DAY_ANCHORS[(index < 0 ? DAY_ANCHORS.length - 2 : index - 1)];
  const to = DAY_ANCHORS[index < 0 ? DAY_ANCHORS.length - 1 : index];
  const t = (h - from.hour) / (to.hour - from.hour);
  const number = (a, b) => a + (b - a) * t;
  return {
    sky: mixHex(from.sky, to.sky, t),
    sunColor: mixHex(from.sunColor, to.sunColor, t),
    sunIntensity: number(from.sunIntensity, to.sunIntensity),
    hemiIntensity: number(from.hemiIntensity, to.hemiIntensity),
    lantern: number(from.lantern, to.lantern),
  };
}

// Pohon di depan kamera memudar agar pahlawan tidak tertutup.
export function foregroundOpacity(distance) {
  if (!Number.isFinite(distance)) return 1;
  if (distance <= 2) return 0.3;
  if (distance >= 6) return 1;
  return 0.3 + (distance - 2) / 4 * 0.7;
}

// Satu tetes hujan deterministik: jatuh lalu membungkus di ketinggian 0-20.
export function rainDrop(elapsed, seed, speed, frozen = false) {
  const base = (seed * 37) % 200 / 10;
  const y = frozen ? base : ((base - elapsed * speed) % 20 + 20) % 20;
  return { x: -14 + ((seed * 53) % 280) / 10, z: -14 + ((seed * 71) % 280) / 10, y };
}

// ---- Bagian peramban ----
if (typeof document !== 'undefined' && document.getElementById('scene')) {
  start(document.getElementById('scene')).catch(error => console.error(error));
}

async function start(canvas) {
  const THREE = await import('./vendor/three.module.js');
  const renderer = new THREE.WebGLRenderer({ canvas, antialias: false });
  renderer.setPixelRatio(1);
  renderer.setSize(VIEW_W, VIEW_H, false);
  renderer.shadowMap.enabled = true;
  renderer.shadowMap.type = THREE.PCFSoftShadowMap;
  renderer.toneMapping = THREE.ACESFilmicToneMapping;
  renderer.toneMappingExposure = 1.25;

  const scene = new THREE.Scene();
  scene.background = new THREE.Color(0x1b2740);
  scene.fog = new THREE.Fog(0x1b2740, 24, 52);

  const camera = new THREE.PerspectiveCamera(30, VIEW_W / VIEW_H, 0.1, 120);
  const tilt = cameraTilt(Number(document.getElementById('tilt')?.value));
  camera.position.set(0, Math.cos(tilt * Math.PI / 180) * 28, Math.sin(tilt * Math.PI / 180) * 28 + 6);
  camera.lookAt(0, 1.4, 0);

  function texture(size, paint, repeat = 1) {
    const c = document.createElement('canvas');
    c.width = c.height = size;
    const ctx = c.getContext('2d');
    paint(ctx, size);
    const tex = new THREE.CanvasTexture(c);
    tex.magFilter = THREE.NearestFilter;
    tex.minFilter = THREE.NearestFilter;
    tex.wrapS = tex.wrapT = THREE.RepeatWrapping;
    tex.repeat.set(repeat, repeat);
    return tex;
  }
  const noiseFill = (palette) => (ctx, size) => {
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
      ctx.fillStyle = palette[Math.floor(((x * 7 + y * 13) % 11) / 11 * palette.length)];
      ctx.fillRect(x, y, 1, 1);
    }
  };
  const grass = texture(16, noiseFill(['#3f6b3a', '#4a7a42', '#35592f', '#5b8a4b']), 16);
  const stone = texture(16, noiseFill(['#6b6257', '#7a7063', '#585046', '#8a8071']), 3);
  const roof = texture(16, noiseFill(['#8c3f33', '#a34e3d', '#6f2f27', '#b45f48']), 2);
  const path = texture(16, noiseFill(['#8a6d45', '#9c7d50', '#755b38', '#ab8c5c']), 8);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(40, 40), new THREE.MeshLambertMaterial({ map: grass }));
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);
  for (const [x, z, w, h] of [[0, 2, 30, 4], [0, -8, 30, 4], [-7, 0, 4, 22], [8, 0, 4, 22]]) {
    const strip = new THREE.Mesh(new THREE.PlaneGeometry(w, h), new THREE.MeshLambertMaterial({ map: path }));
    strip.rotation.x = -Math.PI / 2;
    strip.position.set(x, 0.02, z);
    strip.receiveShadow = true;
    scene.add(strip);
  }

  const obstacles = [];
  function house(x, z, rotation = 0, scale = 1) {
    obstacles.push({ x, z, r: 2.4 * scale });
    const group = new THREE.Group();
    const base = new THREE.Mesh(new THREE.BoxGeometry(4, 3, 3.4), new THREE.MeshLambertMaterial({ map: stone }));
    base.position.y = 1.5;
    base.castShadow = base.receiveShadow = true;
    group.add(base);
    const roofMesh = new THREE.Mesh(new THREE.ConeGeometry(3.2, 1.8, 4), new THREE.MeshLambertMaterial({ map: roof, flatShading: true }));
    roofMesh.position.y = 3.9;
    roofMesh.rotation.y = Math.PI / 4;
    roofMesh.castShadow = true;
    group.add(roofMesh);
    const door = new THREE.Mesh(new THREE.PlaneGeometry(0.9, 1.6), new THREE.MeshLambertMaterial({ color: 0x3a2a1c }));
    door.position.set(0, 0.8, 1.72);
    group.add(door);
    group.position.set(x, 0, z);
    group.rotation.y = rotation;
    group.scale.setScalar(scale);
    scene.add(group);
  }
  house(-7, -8, 0.25);
  house(6, -9, -0.35, 0.9);
  house(-8, 4, 0.9, 0.8);
  house(8, 5, -0.7, 1.1);

  const spriteTexture = (paint) => {
    const tex = texture(16, paint);
    tex.wrapS = tex.wrapT = THREE.ClampToEdgeWrapping;
    return tex;
  };
  const heroTex = spriteTexture((ctx) => {
    ctx.clearRect(0, 0, 16, 16);
    ctx.fillStyle = '#1a1a2e'; ctx.fillRect(5, 3, 6, 7); ctx.fillRect(4, 10, 8, 5);
    ctx.fillStyle = '#5a3a22'; ctx.fillRect(5, 3, 6, 3);
    ctx.fillStyle = '#f8d8a8'; ctx.fillRect(6, 6, 4, 3);
    ctx.fillStyle = '#3860c8'; ctx.fillRect(5, 9, 6, 5);
    ctx.fillStyle = '#d83840'; ctx.fillRect(5, 9, 6, 1);
    ctx.fillStyle = '#303038'; ctx.fillRect(5, 14, 2, 2); ctx.fillRect(9, 14, 2, 2);
  });
  const heroTex2 = spriteTexture((ctx) => {
    ctx.clearRect(0, 0, 16, 16);
    ctx.fillStyle = '#1a1a2e'; ctx.fillRect(5, 3, 6, 7); ctx.fillRect(4, 10, 8, 5);
    ctx.fillStyle = '#5a3a22'; ctx.fillRect(5, 3, 6, 3);
    ctx.fillStyle = '#f8d8a8'; ctx.fillRect(6, 6, 4, 3);
    ctx.fillStyle = '#3860c8'; ctx.fillRect(5, 9, 6, 5);
    ctx.fillStyle = '#d83840'; ctx.fillRect(5, 9, 6, 1);
    ctx.fillStyle = '#303038'; ctx.fillRect(6, 14, 2, 2); ctx.fillRect(9, 13, 2, 3);
  });
  const npcTex = spriteTexture((ctx) => {
    ctx.clearRect(0, 0, 16, 16);
    ctx.fillStyle = '#1a1a2e'; ctx.fillRect(5, 3, 6, 7); ctx.fillRect(4, 10, 8, 5);
    ctx.fillStyle = '#e0e0d0'; ctx.fillRect(5, 3, 6, 3);
    ctx.fillStyle = '#f8d8a8'; ctx.fillRect(6, 6, 4, 3);
    ctx.fillStyle = '#2f8a6a'; ctx.fillRect(5, 9, 6, 5);
    ctx.fillStyle = '#303038'; ctx.fillRect(5, 14, 2, 2); ctx.fillRect(9, 14, 2, 2);
  });
  const treeTex = spriteTexture((ctx) => {
    ctx.clearRect(0, 0, 16, 16);
    ctx.fillStyle = '#5a3a22'; ctx.fillRect(7, 10, 2, 6);
    ctx.fillStyle = '#2f6b3a'; ctx.fillRect(4, 2, 8, 9);
    ctx.fillStyle = '#3f8a4a'; ctx.fillRect(5, 1, 6, 7);
    ctx.fillStyle = '#579e5a'; ctx.fillRect(6, 2, 3, 3);
  });
  const sprites = [];
  function sprite(map, x, z, sx, sy, name) {
    const mesh = new THREE.Sprite(new THREE.SpriteMaterial({ map, transparent: true }));
    mesh.position.set(x, sy / 2, z);
    mesh.scale.set(sx, sy, 1);
    mesh.name = name;
    scene.add(mesh);
    sprites.push(mesh);
    return mesh;
  }
  const hero = sprite(heroTex, 0, 3, 1.2, 1.8, 'hero');
  const npc1 = sprite(npcTex, -3, -1, 1.1, 1.7, 'npc-1');
  const npc2 = sprite(npcTex, 4, -4, 1.1, 1.7, 'npc-2');
  const trees = [];
  for (const [x, z] of [[-10, -3], [10, 2], [-5, -12], [5, 9], [11, -7]]) { trees.push(sprite(treeTex, x, z, 3.2, 4.2, 'tree')); obstacles.push({ x, z, r: 1.1 }); }

  const shadowTex = spriteTexture((ctx) => {
    const gradient = ctx.createRadialGradient(8, 8, 1, 8, 8, 8);
    gradient.addColorStop(0, 'rgba(0,0,0,.55)');
    gradient.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, 16, 16);
  });
  const heroShadow = new THREE.Mesh(new THREE.PlaneGeometry(1.8, 1.8), new THREE.MeshBasicMaterial({ map: shadowTex, transparent: true, depthWrite: false }));
  heroShadow.rotation.x = -Math.PI / 2;
  heroShadow.position.y = 0.04;
  scene.add(heroShadow);

  const RAIN_COUNT = 260;
  const rainGeometry = new THREE.BufferGeometry();
  const rainPositions = new Float32Array(RAIN_COUNT * 3);
  for (let i = 0; i < RAIN_COUNT; i++) {
    const drop = rainDrop(0, i, 6, true);
    rainPositions.set([drop.x, drop.y, drop.z], i * 3);
  }
  rainGeometry.setAttribute('position', new THREE.BufferAttribute(rainPositions, 3));
  const rain = new THREE.Points(rainGeometry, new THREE.PointsMaterial({ color: 0xcfe4ff, size: .09, transparent: true, opacity: .7 }));
  rain.visible = false;
  scene.add(rain);

  const npcLines = [
    { sprite: npc1, name: 'Penjaga Pasar', lines: ['Hati-hati di jalan batu.', 'Cermin sinyal masih retak, tapi cahayanya hangat.'] },
    { sprite: npc2, name: 'Musafir', lines: ['Kota ini kecil, tapi jalannya bercabang.', 'Istirahat dulu sebelum ke menara.'] },
  ];
  addEventListener('keydown', event => {
    if (event.code !== 'KeyE' || event.repeat) return;
    const speech = document.getElementById('speech');
    if (!speech) return;
    if (!speech.hidden) { speech.hidden = true; return; }
    const near = npcLines
      .map(item => ({ ...item, distance: Math.hypot(item.sprite.position.x - player.x, item.sprite.position.z - player.z) }))
      .filter(item => item.distance < 2.4)
      .sort((a, b) => a.distance - b.distance)[0];
    if (near) {
      speech.textContent = `${near.name}: ${near.lines[Math.floor(Math.random() * near.lines.length)]}`;
      speech.hidden = false;
    }
  });

  const hemi = new THREE.HemisphereLight(0xbcd2ff, 0x4a3a28, 1.7);
  scene.add(hemi);
  const sun = new THREE.DirectionalLight(0xffd9a0, 3.2);
  sun.position.set(8, 14, 9);
  sun.castShadow = true;
  sun.shadow.mapSize.set(1024, 1024);
  sun.shadow.camera.left = -20;
  sun.shadow.camera.right = 20;
  sun.shadow.camera.top = 20;
  sun.shadow.camera.bottom = -20;
  scene.add(sun);
  const waterTex = texture(16, (ctx, size) => {
    for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
      const wave = Math.sin((x + y * 2) / 3) > 0.3;
      ctx.fillStyle = wave ? '#4f8fc0' : '#3a6f9e';
      ctx.fillRect(x, y, 1, 1);
    }
  }, 3);
  const pond = new THREE.Mesh(new THREE.PlaneGeometry(8, 5), new THREE.MeshPhongMaterial({ map: waterTex, transparent: true, opacity: .85, shininess: 80 }));
  pond.rotation.x = -Math.PI / 2;
  pond.position.set(-5, 0.03, -3);
  scene.add(pond);

  const lantern = new THREE.PointLight(0xffc27a, 14, 10, 2);
  lantern.position.set(-4, 2, 2);
  scene.add(lantern);
  const lamp = new THREE.Mesh(new THREE.BoxGeometry(0.4, 0.6, 0.4), new THREE.MeshBasicMaterial({ color: 0xffd08a }));
  lamp.position.copy(lantern.position);
  scene.add(lamp);

  // Post-processing 2D di atas hasil render WebGL.
  const view = document.getElementById('view');
  const vctx = view.getContext('2d');
  const work = document.createElement('canvas');
  work.width = VIEW_W;
  work.height = VIEW_H;
  const wctx = work.getContext('2d');
  const blur = document.createElement('canvas');
  blur.width = VIEW_W;
  blur.height = VIEW_H;
  const bctx = blur.getContext('2d');
  const small = document.createElement('canvas');
  small.width = VIEW_W / 2;
  small.height = VIEW_H / 2;
  const sctx = small.getContext('2d');
  const options = id => document.getElementById(id)?.checked ?? false;
  const player = { x: 0, z: 3, speed: 3.2 };
  const keys = {};
  addEventListener('keydown', event => {
    const code = event.code;
    if (code === 'ArrowUp' || code === 'KeyW') keys.up = true;
    if (code === 'ArrowDown' || code === 'KeyS') keys.down = true;
    if (code === 'ArrowLeft' || code === 'KeyA') keys.left = true;
    if (code === 'ArrowRight' || code === 'KeyD') keys.right = true;
  });
  addEventListener('keyup', event => {
    const code = event.code;
    if (code === 'ArrowUp' || code === 'KeyW') keys.up = false;
    if (code === 'ArrowDown' || code === 'KeyS') keys.down = false;
    if (code === 'ArrowLeft' || code === 'KeyA') keys.left = false;
    if (code === 'ArrowRight' || code === 'KeyD') keys.right = false;
  });
  const cameraState = { x: 0, z: 0, last: performance.now() };
  let frame = 0;
  let counted = 0;
  let since = performance.now();

  function post() {
    wctx.clearRect(0, 0, VIEW_W, VIEW_H);
    wctx.drawImage(renderer.domElement, 0, 0);
    if (options('dof')) {
      bctx.clearRect(0, 0, VIEW_W, VIEW_H);
      bctx.filter = 'blur(2px)';
      bctx.drawImage(work, 0, 0);
      bctx.filter = 'none';
      const band = bctx.createLinearGradient(0, 0, 0, VIEW_H);
      band.addColorStop(0, 'rgba(0,0,0,.85)');
      band.addColorStop(.38, 'rgba(0,0,0,.5)');
      band.addColorStop(.5, 'rgba(0,0,0,0)');
      band.addColorStop(.62, 'rgba(0,0,0,.5)');
      band.addColorStop(1, 'rgba(0,0,0,.85)');
      bctx.globalCompositeOperation = 'destination-in';
      bctx.fillStyle = band;
      bctx.fillRect(0, 0, VIEW_W, VIEW_H);
      bctx.globalCompositeOperation = 'source-over';
      wctx.save();
      wctx.globalAlpha = .7;
      wctx.drawImage(blur, 0, 0);
      wctx.restore();
    }
    if (options('bloom')) {
      sctx.clearRect(0, 0, small.width, small.height);
      sctx.filter = 'brightness(1.4) contrast(1.6) blur(2px)';
      sctx.drawImage(work, 0, 0, small.width, small.height);
      sctx.filter = 'none';
      wctx.save();
      wctx.globalCompositeOperation = 'screen';
      wctx.globalAlpha = .28;
      wctx.imageSmoothingEnabled = true;
      wctx.drawImage(small, 0, 0, VIEW_W, VIEW_H);
      wctx.restore();
    }
    if (options('grade')) {
      wctx.save();
      wctx.globalCompositeOperation = 'soft-light';
      wctx.globalAlpha = .3;
      wctx.fillStyle = '#dfa963';
      wctx.fillRect(0, 0, VIEW_W, VIEW_H);
      wctx.restore();
    }
    const gradient = wctx.createRadialGradient(VIEW_W / 2, VIEW_H / 2, VIEW_H * .3, VIEW_W / 2, VIEW_H / 2, VIEW_W * .7);
    gradient.addColorStop(0, 'rgba(5,6,11,0)');
    gradient.addColorStop(1, 'rgba(5,6,11,.3)');
    wctx.fillStyle = gradient;
    wctx.fillRect(0, 0, VIEW_W, VIEW_H);
    vctx.drawImage(work, 0, 0);
  }

  function loop(now) {
    frame += 1;
    const reduced = options('motion');
    const exposure = Number(document.getElementById('exposure')?.value ?? 120);
    renderer.toneMappingExposure = exposure / 100;
    const dt = Math.min(.05, Math.max(0, (now - cameraState.last) / 1000));
    cameraState.last = now;
    const follow = document.getElementById('follow')?.checked ?? true;
    const deadZone = Number(document.getElementById('deadzone')?.value ?? 2.5);
    const targetX = follow ? deadZoneTarget(cameraState.x, player.x, deadZone) : 0;
    const targetZ = follow ? deadZoneTarget(cameraState.z, player.z, deadZone) : 0;
    cameraState.x = damp(cameraState.x, targetX, dt, 3.5);
    cameraState.z = damp(cameraState.z, targetZ, dt, 3.5);
    const angle = options('rotate') && !reduced ? Math.sin(now / 4000) * .22 : 0;
    const radius = 28;
    camera.position.set(
      cameraState.x + Math.sin(angle) * radius,
      Math.cos(tilt * Math.PI / 180) * radius,
      cameraState.z + Math.cos(angle) * radius + 6,
    );
    camera.lookAt(cameraState.x, 1.4, cameraState.z);
    const delta = moveVector(keys, player.speed * dt);
    const nextX = player.x + delta.x;
    const nextZ = player.z + delta.z;
    if (!blocked(nextX, player.z, obstacles)) player.x = nextX;
    if (!blocked(player.x, nextZ, obstacles)) player.z = nextZ;
    const moving = delta.x !== 0 || delta.z !== 0;
    hero.position.x = player.x;
    hero.position.z = player.z;
    const bob = reduced || !moving ? 0 : Math.sin(frame / 6) * .08;
    hero.position.y = 0.9 + bob;
    hero.material.rotation = moving ? Math.sin(frame / 6) * .04 : 0;
    heroShadow.position.x = player.x;
    heroShadow.position.z = player.z;
    const walkFrame = moving && !reduced && Math.floor(frame / 8) % 2 === 0 ? heroTex2 : heroTex;
    if (hero.material.map !== walkFrame) {
      hero.material.map = walkFrame;
      hero.material.needsUpdate = true;
    }
    // Siang-malam: warna langit, matahari, ambient, dan lentera.
    const palette = timeOfDayPalette(document.getElementById('hour')?.value ?? 10);
    scene.background.set(palette.sky);
    scene.fog.color.set(palette.sky);
    sun.color.set(palette.sunColor);
    sun.intensity = palette.sunIntensity;
    hemi.intensity = palette.hemiIntensity;
    lantern.intensity = palette.lantern * 12;
    // Hujan: partikel deterministik yang membeku saat reduced motion.
    rain.visible = options('rain');
    if (rain.visible) {
      const attribute = rainGeometry.getAttribute('position');
      for (let i = 0; i < RAIN_COUNT; i++) {
        const drop = rainDrop(now / 1000, i, 6, reduced);
        attribute.setXYZ(i, drop.x, drop.y, drop.z);
      }
      attribute.needsUpdate = true;
    }
    // Pohon di depan kamera memudar agar pemain tetap terlihat.
    for (const tree of trees) {
      tree.material.opacity = options('occlude')
        ? foregroundOpacity(Math.hypot(tree.position.x - player.x, tree.position.z - player.z))
        : 1;
    }
    waterTex.offset.x = (now / 8000) % 1;
    const readout = document.getElementById('pos');
    if (readout) readout.textContent = `x ${player.x.toFixed(1)} · z ${player.z.toFixed(1)} · kamera ${cameraState.x.toFixed(1)}, ${cameraState.z.toFixed(1)}`;
    renderer.render(scene, camera);
    post();
    counted += 1;
    if (now - since > 1000) {
      document.getElementById('fps').textContent = `${Math.round(counted * 1000 / (now - since))} fps`;
      counted = 0;
      since = now;
    }
    requestAnimationFrame(loop);
  }
  // Debug ringan untuk QA prototipe; tidak dipakai game utama.
  window.__hd2d = { player, cameraState, trees, hero, rain, pond };
  requestAnimationFrame(loop);
}
