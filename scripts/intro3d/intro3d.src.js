// Deckforge's opening, in 3D. A red-hot card lies on the anvil in a dark smithy; the hammer strikes it three times in showers of
// sparks; it cools, rises and turns to face you; five streams of mana (white, blue, black, red, green) spiral into it and light
// its five gems; it's cast: it spins, flares and bursts in a shockwave of all five colours. At the flash the page swaps the card
// for the logo and hands over to the header (index.html does that part).
//
// Everything on screen is worked out from the clock t (seconds), so any moment can be drawn again exactly (seek) for filming.
// Built into the repo's intro3d.js from scripts/intro3d: npm install, then npm run build.
import {
  WebGLRenderer, Scene, PerspectiveCamera, Mesh, Group, BoxGeometry, CylinderGeometry, PlaneGeometry, SphereGeometry, ExtrudeGeometry, Shape,
  MeshStandardMaterial, MeshBasicMaterial, ShaderMaterial, PointLight, HemisphereLight, DirectionalLight, Points, BufferGeometry, BufferAttribute,
  CanvasTexture, RepeatWrapping, SRGBColorSpace, AdditiveBlending, FogExp2, Color, Vector2, Vector3, Quaternion, Matrix4, Euler,
  ACESFilmicToneMapping, LineLoop, LineBasicMaterial, DoubleSide,
} from 'three';
import { EffectComposer } from 'three/addons/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/addons/postprocessing/RenderPass.js';
import { UnrealBloomPass } from 'three/addons/postprocessing/UnrealBloomPass.js';
import { OutputPass } from 'three/addons/postprocessing/OutputPass.js';

// ---------- helpers ----------
const cl = x => x < 0 ? 0 : x > 1 ? 1 : x, span = (t, a, b) => cl((t - a) / (b - a));
const eIO = x => x < .5 ? 4 * x * x * x : 1 - (-2 * x + 2) ** 3 / 2, eO = x => 1 - (1 - x) ** 3, eI = x => x * x;
const smooth = x => x * x * (3 - 2 * x);
const lerp = (a, b, k) => a + (b - a) * k;
// seeded random, so the sparks and embers fall the same way every time
const PM = seed => { let s = seed % 2147483646 + 1; return () => (s = s * 16807 % 2147483647, (s - 1) / 2147483646) };
// metal colour by heat: cold iron, dull red, cherry, orange, yellow, near white (sRGB)
const HEAT = [[0, [60, 52, 48]], [.2, [90, 26, 8]], [.45, [184, 52, 10]], [.7, [255, 122, 26]], [.9, [255, 196, 90]], [1.15, [255, 241, 196]]];
const heatRGB = T => { T = Math.max(0, Math.min(1.15, T)); let i = 1; while (i < HEAT.length - 1 && HEAT[i][0] < T) i++; const [t0, c0] = HEAT[i - 1], [t1, c1] = HEAT[i], f = (T - t0) / (t1 - t0 || 1); return c0.map((v, j) => v + (c1[j] - v) * f) };
const heatColor = (T, out = new Color()) => { const [r, g, b] = heatRGB(T); return out.setRGB(r / 255, g / 255, b / 255, SRGBColorSpace) };
// mana, in the order of the colour wheel: white at the top, then blue, black, red, green going round
const MANA = ['#fff1cf', '#4aa8ff', '#a678ff', '#ff5a36', '#3fd068'].map(h => new Color(h));
const MANA_ANG = [90, 18, -54, -126, 162].map(d => d * Math.PI / 180);

// ---------- the two timelines ----------
const FULL = {
  strikes: [.95, 1.45, 1.95], hammerIn: [.35, .8], hammerOut: [2.15, 2.6], cool: [2.0, 3.0], lift: [2.25, 3.05],
  streams: [3.0, 3.3, 3.6, 3.9, 4.2], travel: .55, charge: [5.15, 6.25], title: 5.5, spin: [6.25, 6.6], cast: 6.6, end: 7.4,
  cam: [ // t, target y, half width and height to keep in view, azimuth and elevation (degrees)
    [0, .0, .78, .46, 16, 38], [2.1, .0, .6, .36, 8, 42], [3.0, .8, .8, .9, 6, 5], [5.1, .8, .78, .9, -10, 3], [6.2, .8, .44, .5, 0, 1]],
};
const SHORT = {
  strikes: [], hammerIn: [-9, -9], hammerOut: [-9, -9], cool: [-2, -1], lift: [-2, -1],
  streams: [0, .04, .08, .12, .16], travel: .32, charge: [.4, .72], title: .25, spin: [.72, 1.0], cast: 1.0, end: 1.7,
  cam: [[0, .8, .78, .98, 8, 3], [.8, .8, .44, .5, 0, 1]],
};

// ---------- textures, drawn once on canvases ----------
function canvasTex(w, h, draw, srgb = true) {
  const c = document.createElement('canvas'); c.width = w; c.height = h; const g = c.getContext('2d'); draw(g, w, h);
  const t = new CanvasTexture(c); if (srgb) t.colorSpace = SRGBColorSpace; t.anisotropy = 4; return t;
}
const rr = (g, x, y, w, h, r) => { g.beginPath(); g.moveTo(x + r, y); g.arcTo(x + w, y, x + w, y + h, r); g.arcTo(x + w, y + h, x, y + h, r); g.arcTo(x, y + h, x, y, r); g.arcTo(x, y, x + w, y, r); g.closePath() };
function bricks(tint) {
  return canvasTex(512, 512, (g, w, h) => {
    const R = PM(7); g.fillStyle = '#0d0907'; g.fillRect(0, 0, w, h);
    for (let y = 0, row = 0; y < h; y += 64, row++) for (let x = -(row % 2) * 60; x < w; ) {
      const bw = 110 + R() * 30, l = 22 + R() * 16; g.fillStyle = `hsl(${18 + R() * 10},${tint}%,${l * .5}%)`; rr(g, x + 3, y + 3, bw - 6, 58, 6); g.fill();
      g.fillStyle = 'rgba(255,255,255,.03)'; g.fillRect(x + 6, y + 6, bw - 12, 4); x += bw }
  });
}
function flagstones() {
  return canvasTex(512, 512, (g, w, h) => {
    const R = PM(19); g.fillStyle = '#080605'; g.fillRect(0, 0, w, h);
    for (let y = 0; y < h; y += 128) for (let x = 0; x < w; x += 128) { g.fillStyle = `hsl(20,10%,${6 + R() * 5}%)`; rr(g, x + 4, y + 4, 120, 120, 10); g.fill() }
  });
}
// the card's face: blackened iron, a stamped frame, a title bar, an art window with five gem sockets, and a text box
const CW = .44, CH = .62, CT = .012;
const GEMS = MANA_ANG.map(a => [Math.cos(a) * .105, .085 + Math.sin(a) * .105]); // in card units, round the art window's centre
function cardFace(glow) {
  return canvasTex(512, 722, (g, w, h) => {
    const k = w / CW, X = x => w / 2 + x * k, Y = y => h / 2 - y * k;
    if (glow) { g.fillStyle = '#2a2a2a'; g.fillRect(0, 0, w, h) }
    else { const bg = g.createLinearGradient(0, 0, 0, h); bg.addColorStop(0, '#3a332e'); bg.addColorStop(1, '#1b1613'); g.fillStyle = bg; g.fillRect(0, 0, w, h) }
    g.strokeStyle = glow ? '#fff' : '#6a4a32'; g.lineWidth = glow ? 10 : 6; rr(g, 22, 22, w - 44, h - 44, 18); g.stroke();
    g.lineWidth = glow ? 6 : 4; rr(g, 50, 52, w - 100, 52, 8); g.stroke();
    rr(g, 50, 122, w - 100, 300, 10); if (!glow) { g.fillStyle = 'rgba(8,5,4,.6)'; g.fill() } g.stroke();
    for (const [x, y] of GEMS) { g.beginPath(); g.arc(X(x), Y(y), 26, 0, 7); g.fillStyle = glow ? '#555' : '#0c0806'; g.fill(); g.lineWidth = glow ? 5 : 4; g.strokeStyle = glow ? '#fff' : '#7a5a40'; g.stroke() }
    g.lineWidth = glow ? 5 : 3; rr(g, 50, 446, w - 100, 222, 10); g.stroke();
    for (const [y, wd] of [[500, .7], [540, .78], [580, .55]]) { g.beginPath(); g.moveTo(78, y); g.lineTo(78 + (w - 156) * wd, y); g.stroke() }
  }, !glow);
}
function cardBack(img) {
  return canvasTex(512, 722, (g, w, h) => {
    const bg = g.createLinearGradient(0, 0, 0, h); bg.addColorStop(0, '#2e2622'); bg.addColorStop(1, '#151110'); g.fillStyle = bg; g.fillRect(0, 0, w, h);
    g.strokeStyle = '#6a4a32'; g.lineWidth = 6; rr(g, 22, 22, w - 44, h - 44, 18); g.stroke();
    if (img) { const s = 300; g.globalAlpha = .9; g.drawImage(img, (w - s) / 2, (h - s) / 2, s, s); g.globalAlpha = 1 }
  });
}
function softDisc() { // round soft sprite, white, for glows
  return canvasTex(128, 128, (g, w) => { const r = g.createRadialGradient(64, 64, 0, 64, 64, 64); r.addColorStop(0, 'rgba(255,255,255,1)'); r.addColorStop(.25, 'rgba(255,255,255,.55)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, w, w) }, false);
}
function ringTex() {
  return canvasTex(256, 256, (g, w) => { const r = g.createRadialGradient(128, 128, 0, 128, 128, 128); r.addColorStop(0, 'rgba(255,255,255,0)'); r.addColorStop(.86, 'rgba(255,255,255,0)'); r.addColorStop(.92, 'rgba(255,255,255,1)'); r.addColorStop(.96, 'rgba(255,255,255,.25)'); r.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = r; g.fillRect(0, 0, w, w) }, false);
}

// ---------- particles: one shader for every glowing point (sparks, embers, mana, the burst) ----------
const PV = `attribute float size;attribute float alpha;attribute vec3 tint;varying float vA;varying vec3 vC;uniform float scale;
void main(){vA=alpha;vC=tint;vec4 mv=modelViewMatrix*vec4(position,1.);gl_PointSize=size*scale/max(.1,-mv.z);gl_Position=projectionMatrix*mv;}`;
const PF = `varying float vA;varying vec3 vC;void main(){vec2 p=gl_PointCoord-.5;float d=length(p);if(d>.5)discard;float a=smoothstep(.5,.0,d);a=a*a;gl_FragColor=vec4(vC*a*vA,1.);}`;
class Pool {
  constructor(n) {
    this.n = n; this.p = new Float32Array(n * 3); this.c = new Float32Array(n * 3); this.s = new Float32Array(n); this.a = new Float32Array(n); this.i = 0;
    const g = new BufferGeometry(); g.setAttribute('position', new BufferAttribute(this.p, 3)); g.setAttribute('tint', new BufferAttribute(this.c, 3));
    g.setAttribute('size', new BufferAttribute(this.s, 1)); g.setAttribute('alpha', new BufferAttribute(this.a, 1)); this.g = g;
    this.mat = new ShaderMaterial({ vertexShader: PV, fragmentShader: PF, uniforms: { scale: { value: 300 } }, transparent: true, depthWrite: false, blending: AdditiveBlending });
    this.obj = new Points(g, this.mat); this.obj.frustumCulled = false;
  }
  begin() { this.i = 0 }
  add(x, y, z, col, size, alpha, mul = 1) { if (this.i >= this.n || alpha <= .003) return; const i = this.i++, j = i * 3; this.p[j] = x; this.p[j + 1] = y; this.p[j + 2] = z; this.c[j] = col.r * mul; this.c[j + 1] = col.g * mul; this.c[j + 2] = col.b * mul; this.s[i] = size; this.a[i] = alpha }
  end() { for (let i = this.i; i < this.n; i++) this.a[i] = 0; for (const k of ['position', 'tint', 'size', 'alpha']) this.g.attributes[k].needsUpdate = true; this.g.setDrawRange(0, Math.max(1, this.i)) }
}

// the forge fire, a flickering shader on a plane in the hearth mouth
const FIRE_V = `varying vec2 vU;void main(){vU=uv;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}`;
const FIRE_F = `varying vec2 vU;uniform float t;uniform float k;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){float s=0.,a=.5;for(int i=0;i<4;i++){s+=a*n(p);p*=2.03;a*=.5;}return s;}
void main(){vec2 u=vU;float q=fb(vec2(u.x*5.,u.y*3.-t*2.2))*1.25;float f=clamp((1.-u.y)*1.35-q*.85+.15,0.,1.);f*=smoothstep(0.,.18,u.x)*smoothstep(1.,.82,u.x);
vec3 c=mix(vec3(.55,.08,.01),vec3(1.,.42,.05),smoothstep(.15,.55,f));c=mix(c,vec3(1.,.86,.5),smoothstep(.6,.95,f));gl_FragColor=vec4(c*f*k*2.2,1.);}`;

export function play(o) {
  const host = o.host, S = o.short ? SHORT : FULL;
  let W = innerWidth, H = innerHeight;
  const renderer = new WebGLRenderer({ antialias: false, alpha: false, powerPreference: 'high-performance', preserveDrawingBuffer: !!o.film });
  let pr = Math.min(devicePixelRatio || 1, o.film ? 2 : 1.6); renderer.setPixelRatio(pr); renderer.setSize(W, H);
  renderer.toneMapping = ACESFilmicToneMapping; renderer.toneMappingExposure = 1.05;
  renderer.domElement.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block';
  host.append(renderer.domElement);
  const scene = new Scene(); scene.background = new Color('#070403'); scene.fog = new FogExp2('#070403', .09);
  const cam = new PerspectiveCamera(42, W / H, .05, 60);

  // ---- the smithy ----
  const stone = new MeshStandardMaterial({ map: bricks(22), roughness: .95, metalness: 0, color: '#9a8a80' });
  stone.map.wrapS = stone.map.wrapT = RepeatWrapping; stone.map.repeat.set(5, 2.4);
  const wall = new Mesh(new PlaneGeometry(16, 8), stone); wall.position.set(0, 1.4, -3.6); scene.add(wall);
  const floorM = new MeshStandardMaterial({ map: flagstones(), roughness: .9, color: '#8a7a70' }); floorM.map.wrapS = floorM.map.wrapT = RepeatWrapping; floorM.map.repeat.set(8, 8);
  const floor = new Mesh(new PlaneGeometry(20, 20), floorM); floor.rotation.x = -Math.PI / 2; floor.position.y = -1.0; scene.add(floor);
  // hearth: a stone block with a hood and a chimney, the fire in its mouth
  const hs = new MeshStandardMaterial({ map: bricks(18), roughness: .95, color: '#8a7a70' }); hs.map.wrapS = hs.map.wrapT = RepeatWrapping; hs.map.repeat.set(1.6, 1);
  const hearth = new Group(); hearth.position.set(-1.75, 0, -2.55); scene.add(hearth);
  const block = (w, h, d, x, y, z) => { const m = new Mesh(new BoxGeometry(w, h, d), hs); m.position.set(x, y, z); hearth.add(m); return m };
  block(.55, 1.15, 1.1, -.62, -.42, 0); block(.55, 1.15, 1.1, .62, -.42, 0); block(1.8, .3, 1.1, 0, -.86, 0); block(2.05, .42, 1.3, 0, .36, .05); block(.85, 3.0, .8, 0, 2.0, -.1);
  const back = new Mesh(new PlaneGeometry(.7, .95), new MeshBasicMaterial({ color: '#120604' })); back.position.set(0, -.3, -.3); hearth.add(back);
  const fireM = new ShaderMaterial({ vertexShader: FIRE_V, fragmentShader: FIRE_F, uniforms: { t: { value: 0 }, k: { value: 1 } }, transparent: true, depthWrite: false, blending: AdditiveBlending });
  const fire = new Mesh(new PlaneGeometry(.72, .78), fireM); fire.position.set(0, -.32, .2); hearth.add(fire);
  const coal = new Mesh(new PlaneGeometry(.66, .2), new MeshBasicMaterial({ color: '#ff6a1a' })); coal.position.set(0, -.66, .18); hearth.add(coal);
  const forgeLight = new PointLight('#ff7a2a', 14, 9, 1.4); forgeLight.position.set(-1.75, -.25, -1.95); scene.add(forgeLight);
  scene.add(new HemisphereLight('#3a4a6a', '#1a0c06', .55));
  const rim = new DirectionalLight('#8aa4ff', .65); rim.position.set(1.2, 3.2, -2.6); scene.add(rim);
  const key = new DirectionalLight('#ffc89a', .7); key.position.set(1.2, 3, 2.6); scene.add(key);

  // anvil, from the same outline as the header's drawing, on a wooden stump
  const ANV = [90, 456, 30, 452, 48, 438, 72, 430, 286, 420, 306, 448, 306 ,474, 270, 480, 258, 500, 264, 524, 292, 548, 96, 556, 124, 528, 132, 500, 118, 484, 90, 484];
  const sh = new Shape(); for (let i = 0; i < ANV.length; i += 2) { const x = (ANV[i] - 188) / 200, y = -(ANV[i + 1] - 425) / 200; i ? sh.lineTo(x, y) : sh.moveTo(x, y) }
  const ag = new ExtrudeGeometry(sh, { depth: .42, bevelEnabled: true, bevelThickness: .03, bevelSize: .022, bevelSegments: 3, curveSegments: 1 }); ag.translate(0, 0, -.21);
  const anvilM = new MeshStandardMaterial({ color: '#6a625c', metalness: .35, roughness: .45 });
  const anvil = new Mesh(ag, [anvilM, new MeshStandardMaterial({ color: '#726a64', metalness: .5, roughness: .3 })]); scene.add(anvil);
  const stump = new Mesh(new CylinderGeometry(.34, .4, .36, 18), new MeshStandardMaterial({ color: '#3a2414', roughness: .85 })); stump.position.set(.05, -.84, 0); scene.add(stump);

  // ---- the card ----
  const faceT = cardFace(false), glowT = cardFace(true);
  const frontM = new MeshStandardMaterial({ map: faceT, emissiveMap: glowT, emissive: new Color('#000'), roughness: .6, metalness: .25 });
  const backM = new MeshStandardMaterial({ map: cardBack(null), emissive: new Color('#000'), roughness: .6, metalness: .25 });
  const edgeM = new MeshStandardMaterial({ color: '#2a2220', emissive: new Color('#000'), roughness: .5, metalness: .3 });
  const img = new Image(); img.onload = () => { backM.map = cardBack(img); backM.needsUpdate = true }; img.src = o.logo || 'icons/favicon.svg';
  // BoxGeometry faces: +x, -x, +y, -y, +z (front), -z (back)
  const cardMesh = new Mesh(new BoxGeometry(CW, CH, CT), [edgeM, edgeM, edgeM, edgeM, frontM, backM]);
  const card = new Group(); card.add(cardMesh); scene.add(card);
  const gems = GEMS.map(([x, y], i) => { const m = new Mesh(new SphereGeometry(.024, 16, 10), new MeshBasicMaterial({ color: MANA[i].clone().multiplyScalar(.04) })); m.position.set(x, y, CT / 2 + .004); m.scale.z = .5; card.add(m); return m });
  const disc = softDisc();
  const aura = new Mesh(new PlaneGeometry(CW * 1.9, CH * 1.6), new MeshBasicMaterial({ map: disc, color: '#fff', transparent: true, opacity: 0, depthWrite: false, blending: AdditiveBlending, side: DoubleSide }));
  aura.position.z = -.02; card.add(aura);
  const cardLight = new PointLight('#ff8a2a', 0, 3.5, 1.6); scene.add(cardLight);
  const manaLight = new PointLight('#ffffff', 0, 2.4, 1.6); scene.add(manaLight);

  // ---- hammer ----
  const hammer = new Group(), swing = new Group(); hammer.add(swing); scene.add(hammer);
  const handleM = new MeshStandardMaterial({ color: '#6a4426', roughness: .7 }), headM = new MeshStandardMaterial({ color: '#7a726c', metalness: .4, roughness: .35 });
  const PIV = new Vector3(1.35, 1.25, .35), IMP = new Vector3(0, .04 + .15, 0), d = IMP.clone().sub(PIV), L = d.length();
  const handle = new Mesh(new CylinderGeometry(.03, .036, L - .06, 12), handleM); handle.rotation.z = -Math.PI / 2; handle.position.x = (L - .06) / 2; swing.add(handle);
  const head = new Mesh(new BoxGeometry(.16, .3, .16), headM); head.position.x = L; swing.add(head);
  { const x = d.clone().normalize(), z = new Vector3().crossVectors(x, new Vector3(0, 1, 0)).normalize(), y = new Vector3().crossVectors(z, x);
    hammer.quaternion.setFromRotationMatrix(new Matrix4().makeBasis(x, y, z)); hammer.position.copy(PIV) }

  // ---- glowing things ----
  const pts = new Pool(4200); scene.add(pts.obj);
  const orbs = new Pool(40); scene.add(orbs.obj);
  const shock = new Mesh(new PlaneGeometry(1, 1), new MeshBasicMaterial({ map: ringTex(), transparent: true, opacity: 0, depthWrite: false, blending: AdditiveBlending, color: '#fff' })); scene.add(shock);
  const core = new Mesh(new PlaneGeometry(1, 1), new MeshBasicMaterial({ map: disc, transparent: true, opacity: 0, depthWrite: false, blending: AdditiveBlending, color: '#fff' })); scene.add(core);
  const ringM = new LineBasicMaterial({ color: '#ffffff', transparent: true, opacity: 0, blending: AdditiveBlending, depthWrite: false });
  const ringG = new BufferGeometry(); ringG.setAttribute('position', new BufferAttribute(new Float32Array(96 * 3), 3)); const ring = new LineLoop(ringG, ringM); scene.add(ring);

  // ---- post: bloom makes hot metal and mana glow ----
  const composer = new EffectComposer(renderer); composer.addPass(new RenderPass(scene, cam));
  const bloom = new UnrealBloomPass(new Vector2(W / 2, H / 2), .8, .5, .82); composer.addPass(bloom); composer.addPass(new OutputPass());

  // ---- layout: keep a box in view whatever the screen shape ----
  const asp = () => W / H, ellipse = () => { const a = Math.min(1, asp()); return [lerp(.56, .9, cl((a - .45) / .55)), lerp(.82, .9, cl((a - .45) / .55))] };
  function camAt(t, out) {
    const K = S.cam; let i = 0; while (i < K.length - 2 && t > K[i + 1][0]) i++;
    const a = K[i], b = K[Math.min(i + 1, K.length - 1)], k = b === a ? 0 : smooth(span(t, a[0], b[0])), f = j => lerp(a[j], b[j], k);
    const ty = f(1), hw = f(2), hh = f(3), az = f(4) * Math.PI / 180, el = f(5) * Math.PI / 180, vf = 42 * Math.PI / 180, tn = Math.tan(vf / 2);
    const dist = Math.max(hh / tn, hw / (tn * asp())) + .2;
    out.target.set(0, ty, 0); out.pos.set(Math.sin(az) * Math.cos(el) * dist, ty + Math.sin(el) * dist, Math.cos(az) * Math.cos(el) * dist); return out;
  }
  const CAM = { pos: new Vector3(), target: new Vector3() };

  // ---- the card's pose ----
  const qLie = new Quaternion().setFromAxisAngle(new Vector3(0, 0, 1), .047).multiply(new Quaternion().setFromEuler(new Euler(-Math.PI / 2, 0, Math.PI / 2))), qUp = new Quaternion(), tmpQ = new Quaternion(), spinQ = new Quaternion(), yAx = new Vector3(0, 1, 0);
  const posLie = new Vector3(0, .028 + CT / 2, 0), posUp = new Vector3(0, .8, 0);
  const hc = new Color(), mix = new Color(), tmpV = new Vector3(), tmpV2 = new Vector3(), basisX = new Vector3(), basisY = new Vector3(), basisZ = new Vector3();
  const arrive = i => S.streams[i] + S.travel;

  let fired = { title: false, cast: false };
  function draw(t) {
    // camera, with a small shake on each strike and on the cast
    camAt(t, CAM); let shake = 0; for (const s of S.strikes) if (t >= s) shake = Math.max(shake, 1 - span(t, s, s + .12)); if (t >= S.cast - .05) shake = Math.max(shake, 1 - span(t, S.cast - .05, S.cast + .3));
    cam.position.copy(CAM.pos).add(tmpV.set(Math.sin(t * 91) * .012 * shake, Math.cos(t * 77) * .01 * shake, 0)); cam.aspect = asp(); cam.updateProjectionMatrix(); cam.lookAt(CAM.target);
    // which way the card faces when upright: toward the camera's side, a little
    tmpQ.setFromRotationMatrix(new Matrix4().lookAt(new Vector3(0, 0, 0), new Vector3(CAM.pos.x * .25, 0, CAM.pos.z).normalize().negate(), yAx)); qUp.copy(tmpQ);
    const lift = eIO(span(t, S.lift[0], S.lift[1])), up = o.short ? 1 : lift;
    card.quaternion.copy(qLie).slerp(qUp, up); card.position.lerpVectors(posLie, posUp, up); card.position.y += Math.sin(Math.PI * up) * .12 + (up >= 1 ? Math.sin(t * 2.2) * .012 : 0);
    // the cast: one full spin, then it's gone in the flash
    const sp = eIO(span(t, S.spin[0], S.spin[1])); if (sp > 0) { spinQ.setFromAxisAngle(yAx, sp * Math.PI * 2); card.quaternion.premultiply(spinQ) }
    const pulse = 1 + .1 * Math.sin(Math.PI * sp); card.scale.setScalar(pulse); card.visible = t < S.cast + .02;
    // heat: red-hot on the anvil, flaring at each strike, cooling as it rises
    let spike = 0; for (const s of S.strikes) if (t >= s) spike = Math.max(spike, Math.exp(-(t - s) * 6));
    const struck = S.strikes.filter(s => t >= s).length, T = o.short ? .18 : (.82 + struck * .08 + spike * .25) * (1 - span(t, S.cool[0], S.cool[1]) * .75);
    heatColor(T + .1, hc); const hg = cl((T - .15) / .9);
    edgeM.emissive.copy(hc).multiplyScalar(hg * 1.6); frontM.emissive.copy(hc).multiplyScalar(hg * 2.2); backM.emissive.copy(hc).multiplyScalar(hg * .9);
    // mana: each colour arrives, lights its gem and tints the card's aura; the charge builds to the cast
    let lit = 0; mix.setRGB(0, 0, 0);
    for (let i = 0; i < 5; i++) { const a = span(t, arrive(i), arrive(i) + .25); lit += a; mix.add(MANA[i].clone().multiplyScalar(a)); gems[i].material.color.copy(MANA[i]).multiplyScalar(lerp(.04, 2.6 + .8 * Math.sin(t * 9 + i), a)) }
    const charge = span(t, S.charge[0], S.charge[1]), fadeMana = 1 - span(t, S.spin[0], S.spin[0] + .15);
    if (lit > 0) mix.multiplyScalar(1 / Math.max(1, lit));
    const cyc = MANA[Math.floor(t * 4) % 5], auraCol = mix.clone().lerp(cyc, .35 * charge);
    aura.material.color.copy(auraCol); aura.material.opacity = cl(lit / 5) * (.25 + .4 * charge) * (t < S.cast ? 1 : 0);
    frontM.emissive.add(auraCol.clone().multiplyScalar(.5 * charge + .12 * lit / 5));
    edgeM.emissive.add(auraCol.clone().multiplyScalar(1.2 * charge));
    cardLight.position.copy(card.position).add(tmpV.set(0, 0, .25)); cardLight.color.copy(hc); cardLight.intensity = hg * (1.6 + spike * 2.2) * (1 - up * .8);
    manaLight.position.copy(card.position).add(tmpV.set(0, .15, .7)); manaLight.color.copy(auraCol); manaLight.intensity = (lit / 5 * 2 + charge * 4) * fadeMana + (t > S.cast - .1 ? 8 * (1 - span(t, S.cast - .1, S.cast + .4)) : 0);
    // the forge breathes, and flares with each strike
    let flare = 0; for (const s of S.strikes) if (t >= s) flare = Math.max(flare, Math.exp(-(t - s) * 8));
    forgeLight.intensity = 13 + 2.5 * Math.sin(t * 7.3) + 1.6 * Math.sin(t * 13.1 + 1) + 10 * flare; fireM.uniforms.t.value = t; fireM.uniforms.k.value = 1 + .4 * flare;
    // hammer: swings in, three strikes, swings away
    const hin = eO(span(t, S.hammerIn[0], S.hammerIn[1])), hout = eI(span(t, S.hammerOut[0], S.hammerOut[1]));
    hammer.visible = hin > 0 && hout < 1; hammer.position.copy(PIV).add(tmpV.set(.9, 1.1, .2).multiplyScalar(1 - hin + hout));
    let ang = .85; for (const s of S.strikes) { if (t >= s - .3 && t < s - .09) ang = lerp(.85, 1.05, span(t, s - .3, s - .09)); else if (t >= s - .09 && t < s) ang = 1.05 * (1 - eI(span(t, s - .09, s))); else if (t >= s && t < s + .04) ang = 0; else if (t >= s + .04 && t < s + .22) ang = .85 * eO(span(t, s + .04, s + .22)) }
    swing.rotation.z = ang;

    // ---- points ----
    pts.begin(); const R = PM(5);
    // embers drifting up from the hearth
    for (let i = 0; i < 180; i++) { const life = 3 + R() * 4, ph = R() * life, x0 = -1.75 + (R() - .5) * .7, z0 = -2.3 + (R() - .5) * .4, sp2 = .25 + R() * .35, age = (t + ph) % life, k = age / life;
      pts.add(x0 + age * .12 + Math.sin(age * 2 + i) * .08, -.5 + age * sp2, z0 + age * .16, heatColor(.75 - k * .4, hc), 3 + R() * 3, (1 - k) * .9 * cl(age * 3), 1.6) }
    // sparks off each strike
    S.strikes.forEach((s, j) => { const age0 = t - s; if (age0 < 0 || age0 > 1) return; const Rs = PM(97 + j * 31);
      for (let i = 0; i < 130; i++) { const a = Rs() * Math.PI * 2, el = .25 + Rs() * 1.1, v = 1.4 + Rs() * 2.8, life = .35 + Rs() * .55; if (age0 > life) continue; const k = age0 / life;
        const vx = Math.cos(a) * Math.cos(el) * v, vz = Math.sin(a) * Math.cos(el) * v, vy = Math.sin(el) * v;
        pts.add(vx * age0, .05 + vy * age0 - 4.5 * age0 * age0, vz * age0, heatColor(1.15 - k * .8, hc), 4 + 3 * (1 - k), 1 - k, 2.2) } });
    // the five streams of mana, spiralling into the card
    const [rx, ry] = ellipse(), C = card.position; basisX.set(1, 0, 0).applyQuaternion(qUp); basisY.set(0, 1, 0).applyQuaternion(qUp); basisZ.set(0, 0, 1).applyQuaternion(qUp);
    const conv = 1 - .55 * charge, live = fadeMana;
    for (let i = 0; i < 5; i++) { const st = S.streams[i], run = (t - st) / S.travel; if (run < 0 || live <= 0) continue; const Rm = PM(300 + i * 17), col = MANA[i];
      for (let p = 0; p < 240; p++) { const u = Rm(), jit = (Rm() - .5) * .07, jz = (Rm() - .5) * .06, sz = 3 + Rm() * 4; let s = run * 1 - u; if (s < 0) continue; s = s % 1;
        const f = Math.pow(1 - s, 1.25) * conv, th = MANA_ANG[i] + 2.1 * s, x = Math.cos(th) * rx * f + jit * (1 - s), y = Math.sin(th) * ry * f + jit * (1 - s), z = .32 * Math.sin(Math.PI * s) * conv + jz;
        tmpV2.copy(C).addScaledVector(basisX, x).addScaledVector(basisY, y).addScaledVector(basisZ, z);
        pts.add(tmpV2.x, tmpV2.y, tmpV2.z, col, sz * (1 - .5 * s), live * cl(run * 2) * (.6 + .4 * Math.sin(p + t * 6)), 1.5) } }
    // the cast: a burst of all five colours
    const ba = t - S.cast; if (ba >= 0 && ba < 1.4) { const Rb = PM(777);
      for (let p = 0; p < 650; p++) { const i = p % 5, a = Rb() * Math.PI * 2, el = (Rb() - .5) * 1.2, v = 2.2 + Rb() * 5, life = .7 + Rb() * .7; if (ba > life) continue; const k = ba / life, dist = v * (1 - Math.exp(-3.2 * ba)) / 3.2;
        const dx = Math.cos(a) * Math.cos(el), dy = Math.sin(a) * Math.cos(el), dz = Math.sin(el) * .6 + .25;
        tmpV2.copy(posUp).addScaledVector(basisX, dx * dist).addScaledVector(basisY, dy * dist).addScaledVector(basisZ, dz * dist);
        pts.add(tmpV2.x, tmpV2.y, tmpV2.z, MANA[i], 6 * (1 - k * .6), (1 - k) * (1 - k), 2) } }
    pts.end();
    // the five mana sources, round the card on a faint ring
    orbs.begin(); ringM.opacity = 0;
    { const pos = ringG.attributes.position.array;
      for (let i = 0; i < 96; i++) { const th = i / 96 * Math.PI * 2; tmpV2.copy(posUp).addScaledVector(basisX, Math.cos(th) * rx).addScaledVector(basisY, Math.sin(th) * ry).addScaledVector(basisZ, -.05); pos[i * 3] = tmpV2.x; pos[i * 3 + 1] = tmpV2.y; pos[i * 3 + 2] = tmpV2.z }
      ringG.attributes.position.needsUpdate = true; ringM.opacity = .22 * span(t, S.streams[0] - .3, S.streams[0] + .3) * fadeMana; ringM.color.copy(auraCol.r + auraCol.g + auraCol.b > 0 ? auraCol : MANA[0]);
      for (let i = 0; i < 5; i++) { const a = span(t, S.streams[i] - .35, S.streams[i]) * fadeMana; if (a <= 0) continue; const f = conv;
        tmpV2.copy(posUp).addScaledVector(basisX, Math.cos(MANA_ANG[i]) * rx * f).addScaledVector(basisY, Math.sin(MANA_ANG[i]) * ry * f).addScaledVector(basisZ, -.05);
        orbs.add(tmpV2.x, tmpV2.y, tmpV2.z, MANA[i], 60 + 8 * Math.sin(t * 5 + i), a * .55, 1.2); orbs.add(tmpV2.x, tmpV2.y, tmpV2.z, MANA[i], 16, a, 3) } }
    orbs.end();
    // the charge's core glow, and the cast's shockwave
    core.position.copy(card.position).addScaledVector(basisZ, .05); core.quaternion.copy(cam.quaternion); core.scale.setScalar(.18 + .5 * charge); core.material.opacity = charge * .5 * fadeMana; core.material.color.copy(auraCol).lerp(new Color('#fff'), .5);
    shock.position.copy(posUp); shock.quaternion.copy(cam.quaternion); const sa = span(t, S.cast - .02, S.cast + .65); shock.scale.setScalar(.4 + 5 * eO(sa)); shock.material.opacity = sa > 0 ? (1 - sa) * .8 : 0; shock.material.color.copy(MANA[Math.floor(t * 12) % 5]).lerp(new Color('#fff'), .5);
    const pxScale = H * pr / (2 * Math.tan(cam.fov * Math.PI / 360)); pts.mat.uniforms.scale.value = orbs.mat.uniforms.scale.value = pxScale * .0035;
    composer.render();
    if (!o.film) { if (!fired.title && t >= S.title) { fired.title = true; o.onTitle?.() }
      if (!fired.cast && t >= S.cast) { fired.cast = true; o.onCast?.(cardRect()) } }
  }
  // where the card is on screen at the cast, in CSS pixels: centre and half-height
  function cardRect() {
    const c = posUp.clone().project(cam), top = posUp.clone().addScaledVector(basisY, CH / 2).project(cam);
    const cx = (c.x + 1) / 2 * W, cy = (1 - c.y) / 2 * H, ty = (1 - top.y) / 2 * H; return { cx, cy, hh: Math.abs(cy - ty) };
  }
  const onResize = () => { W = innerWidth; H = innerHeight; renderer.setSize(W, H); composer.setSize(W, H); bloom.resolution.set(W / 2, H / 2) };
  addEventListener('resize', onResize);
  let raf = 0, t0 = 0, stopped = false, slow = 0, frames = 0;
  const tick = now => { if (stopped) return; if (!t0) t0 = now; const t = (now - t0) / 1000; const a = performance.now(); draw(t);
    // a phone struggling with the glow gets a lighter version straight away
    frames++; if (frames > 3 && frames < 30 && performance.now() - a > 40 && ++slow > 4 && pr > 1) { pr = 1; renderer.setPixelRatio(1); onResize() }
    if (t < S.end) raf = requestAnimationFrame(tick); else o.onEnd?.() };
  draw(0);
  if (!o.film) raf = requestAnimationFrame(tick);
  return {
    seek: t => draw(t), end: S.end, cast: S.cast, canvas: renderer.domElement, rect: cardRect,
    stop() { stopped = true; cancelAnimationFrame(raf); removeEventListener('resize', onResize); renderer.dispose(); composer.dispose?.(); renderer.domElement.remove() },
  };
}
