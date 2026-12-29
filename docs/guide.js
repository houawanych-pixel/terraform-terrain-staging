// What Aurora knows about Terraform Terrain Staging. Aurora herself is the shared aurora.js on Hova Matrix, the same one in every game.
// What's going on in the game comes from scripts/aurora_link.gd as window.TTS.
(() => {
'use strict';
const TEST = true;                                                                                   // set to false for launch: then she's only the guide, with no code help or problem reports
if (!window.AURORA) return;
const VER = 'v' + ((document.querySelector('script[src*="guide.js"]') || {}).src || '').split('v=')[1];
const now = () => window.TTS || { screen: 'loading', buttons: [] }, tell = q => (window.TTS_DO = window.TTS_DO || []).push(q);
const FACTS = `Terraform Terrain Staging. Hova's stage maker: you build a 3D platform stage out of blocks and parts, then press Play and run through it. It is an early test build. Aurora reads the screen aloud and helps.
Title screen. The game opens on a small playground you can run around in. MAKE opens the editor to build your own stage. PLAY shows a list of ready-made stages. AUTO builds a stage for you.
Building. Pick a part from the top bar, then tap or drag on the board to paint it. The Parts button opens the full list in four groups: Terrain, Items, Enemies and Gizmos. Build is the tool for placing parts.
Tools on the right. Build places parts. Move picks a part up so you can slide it with the arrows. Extrude pulls a block out longer. Erase rubs parts out as you drag. Terrain opens the land brush. Turn spins a part. Type changes its kind or colour. Undo takes back the last thing.
Buttons on the left. World switches between the Main world and the Under world. View changes between Angled, Top and Side. Turn L and Turn R swing the camera. Zoom plus and Zoom minus move it in and out. Up and Down change the height you build at, shown as Height.
Start and goal. Every stage needs one Start pad and at least one Goal beacon. Both are in Parts under Gizmos. Play starts you on the Start pad, and touching the Goal beacon wins.
Checkpoint flag. In Parts under Gizmos. After you touch one, you restart there when you lose a life.
Slopes. There are two: a steep slope and a gentle slope. Pick one and drag to draw a ramp.
Wall panel. A thin flat wall in Parts under Terrain, for rooms and hallways. Panels next to each other join and close their corners. Type changes the colour; there are eight.
Water. In Parts under Terrain. The hero swims in it: tap Jump to stroke up. Coins and other small parts can sit inside water.
Terrain brush. The Terrain button opens it. Raise pushes the land up, Dig pushes it down, Smooth evens it out, Snow and Grass paint it. Brush minus and Brush plus change the size. Steep snow is a slide the hero rides. It works in the Main world only.
Under world. Every stage has two worlds, Main and Under. Build in each one with the World button. Rift gates join them: step into a gate and you come out of the other gate of the same colour. Type changes a gate's colour; there are six.
Keys and doors. A key opens the door with the same card suit: heart, spade, diamond or club.
Power-ups. Grow makes the hero big. Ember shoots fire that bounces. Frost shoots ice that freezes enemies and water. Glide and Shield are there too. A Spark box gives what is set inside it; Type changes that.
Enemies. Grub walks, Bramble is spiky, Scrap bot gets back up after a stomp, Iron cap is fireproof, Shellback, Flit flies, Shade, Snapper, Lobber throws, and the Mech boss. Type makes many of them big or winged.
Gizmos. Springs, lifts, cannons, a power switch, seesaws, a swinging claw, rails with a cart, glass tubes, burners, conveyors and more are in Parts under Gizmos.
Limits, size and how big a stage can be. The board, in each world, is 48 blocks wide, 32 deep and 16 high. Each world holds 3000 parts, and a stage holds 60 enemies. The top right corner shows how many you have used.
Stage rules. Menu, then Stage rules. Set a time limit, what it takes to clear the stage, the theme of each world, the hero and the music.
Heroes. Runner is the all-rounder. Puff floats and inhales enemies. Bolt has a blaster arm and a dash. Blade has an energy sword and a double jump. Noct has a sword and turns into a bat. Veil has a sword and gathers souls. Nova has a blaster and rolls into a ball that drops bombs.
Playing. The stick moves the hero. Jump jumps, and jumping three times in a row while running goes higher each time. Twirl spins. Pound slams down from the air. Fire uses the hero's power or weapon. EDIT goes back to the editor. CAM switches the camera between chase and free. Pinch with two fingers to zoom.
Auto build. Menu, then Auto build. Easy is a short straight run to a boss. Medium is twice as long. Hard is three times as long and nasty.
Saving. Menu has Save and Load. They keep one stage on this device. New stage clears the board.
Sharing. Menu, then Share stage. First you must beat your own stage: from the Start, and again from every checkpoint flag, with one life each. Then you get a link that holds the whole stage. Anyone who opens the link plays it. If you change the stage you must beat it again.
Enter code. Menu, then Enter code. Paste a stage link or code someone gave you and it loads.
No stage list yet. There is no list of everyone's stages yet. Sharing is by link for now.
Text size and help. Tap Aurora and ask her to read the screen, or ask what any button does.
Slow or choppy. Use fewer parts and enemies, and hold the phone sideways.`;
const an = (n, w) => n + ' ' + w + (n === 1 ? '' : 's');
function state() {
  const g = now(); if (g.screen === 'loading') return 'waiting for the game to load.';
  const r = g.rules || {}, btn = [...new Set((g.buttons || []).filter(b => !b.off).map(b => b.t + (b.on ? ' (picked)' : '')))].join(', ');
  const stage = 'The stage has ' + an(g.parts[0], 'part') + ' in the Main world and ' + g.parts[1] + ' in the Under world, out of ' + g.parts[2] + ' each, and ' + an(g.enemies[0], 'enemy').replace('enemys', 'enemies') + ' out of ' + g.enemies[1] + '. ' + (g.has_start ? '' : 'It has no Start pad yet. ') + (g.has_goal ? '' : 'It has no Goal beacon yet. ') + 'Checkpoint flags: ' + g.flags + '. Rules: ' + (r.time ? 'time limit ' + r.time + ' seconds' : 'no time limit') + ', hero ' + (r.hero || 'runner') + ', theme ' + (r.theme || 'meadow') + ', music ' + (r.music || 'bright') + '. ';
  if (g.screen === 'title') return 'On the title screen. The words on screen say: "Terraform Terrain Staging. Run around, this is your playground." The hero can run around the playground. Buttons on screen: ' + btn + '. MAKE opens the editor, PLAY lists the ready-made stages, AUTO builds a stage, CAM switches the camera.';
  if (g.screen === 'edit') return 'In the editor, building in the ' + g.world + ' world at height ' + g.height + ', view ' + g.view + '. Tool: ' + g.tool + '. Picked part: ' + g.part + (g.kind ? ' (' + g.kind + ')' : '') + (g.note ? ', which means: ' + g.note : '') + '. ' + (g.brush && g.tool === 'terrain' ? 'Terrain brush: ' + g.brush[0] + ', size ' + g.brush[1] + '. ' : '') + (g.open && g.open.length ? 'Open panel: ' + g.open.join(', ') + '. ' : '') + 'The words at the bottom of the screen say: "' + (g.words || '') + '". The corner says: ' + g.count + '. ' + stage + (g.cleared ? 'The maker has beaten this stage, so it can be shared. ' : 'The stage has not been beaten yet, so Share will ask for that first. ') + 'Buttons on screen: ' + btn + '.';
  const h = g.hero || {};
  return (g.check && g.check.length ? 'In the clear check before sharing, run ' + g.check[0] + ' of ' + g.check[1] + '. ' : 'Playing the stage. ') + 'Hero: ' + (h.kind || 'Runner') + ', power ' + (h.power || 'small') + ', coins ' + (h.coins || 0) + (h.under ? ', in the Under world' : '') + '. ' + (g.time >= 0 ? 'Time left ' + g.time + ' seconds. ' : '') + (g.left >= 0 ? 'Still to get: ' + g.left + '. ' : '') + (g.words ? 'The screen says: "' + g.words + '". ' : '') + (g.paused ? 'The game is paused while you two talk. ' : '') + 'Camera: ' + g.cam + '. Buttons on screen: ' + btn + ', Jump, Twirl, Pound, Fire.';
}
/* ---------- the light on the game's own buttons ---------- */
const spot = document.createElement('i'); spot.id = 'tts-spot'; spot.style.cssText = 'position:fixed;z-index:2;pointer-events:none;display:none;border-radius:12px'; document.body.append(spot);
const button = t => (now().buttons || []).find(b => !b.off && b.t.toUpperCase().startsWith(t)); let lit = null;
function aim() { const b = lit && button(lit), c = document.getElementById('canvas'), q = c ? c.getBoundingClientRect() : { left: 0, top: 0, width: innerWidth, height: innerHeight }; spot.style.display = b ? 'block' : 'none'; if (b) { const [x, y, w, h] = b.r; Object.assign(spot.style, { left: q.left + x * q.width + 'px', top: q.top + y * q.height + 'px', width: w * q.width + 'px', height: h * q.height + 'px' }); } } setInterval(aim, 200);
/* ---------- the next step: the tutorial, and "What do I do next?" ---------- */
let did = {}, base = null, last = null;
function step() {
  const g = now(), S = (id, text, on) => ({ id, text, on }); if (g.screen === 'loading') return null;
  if (g.screen === 'title') return S('title', 'This is your playground. Tap MAKE to build your own stage, PLAY to try one that is ready, or AUTO and one gets built for you.', 'MAKE');
  if (g.screen === 'play') { did.play = true; if (g.check && g.check.length) return S('check', 'Beat your stage to share it. This is run ' + g.check[0] + ' of ' + g.check[1] + ', and you get one life.'); return S('play', 'The stick moves you and Jump jumps. Reach the goal beacon. EDIT takes you back to building.', 'EDIT'); }
  const n = g.parts[0] + g.parts[1]; if (base === null) base = n; if (n > base) did.place = true; if (g.tool === 'terrain') did.terrain = true; base = Math.min(base, n);
  const open = g.open || [];
  if (open.includes('Parts list')) return S('list', 'Tap a part to pick it. The groups are Terrain, Items, Enemies and Gizmos. Then drag on the board to place it.');
  if (open.includes('Stage rules')) return S('rules', 'Tap a rule to change it. The stage limits are written at the top. Done closes this.', 'DONE');
  if (open.includes('Menu')) return S('menu', 'Home goes to the title. Auto build makes a stage for you. Share stage gives you a link once you beat your stage.');
  if (!did.place) return S('place', 'Pick a block in the top bar, then drag your finger on the board to paint it. Parts has everything else.', 'PARTS');
  if (!g.has_start) return S('start', 'Your stage needs a Start pad. Tap Parts, then Gizmos, and place the Start pad.', 'PARTS');
  if (!g.has_goal) return S('goal', 'Now it needs a Goal beacon. Tap Parts, then Gizmos, and place the Goal beacon where the stage ends.', 'PARTS');
  if (!did.play) return S('try', 'Tap PLAY to try your stage.', 'PLAY');
  if (!did.terrain) return S('terrain', 'Try the Terrain button to raise hills and dig valleys, so the land is not flat.', 'TERRAIN');
  if (!g.cleared) return S('share', 'When you like your stage, tap Menu and then Share stage. You beat it first, then you get a link to send.', 'MENU');
  return null;
}
function coach() { const s = step(); if (!s) { last = lit = null; return null; } last = s; lit = s.on || null; aim(); return { id: s.id, text: s.text, sel: s.on ? '#tts-spot' : '' }; }
function finish() { const g = now(); return g.screen === 'edit' && g.cleared && did.play ? 'Your stage is beaten and ready to share. Tap me any time you want something read or explained.' : null; }
/* ---------- for reports and code questions ---------- */
const RAW = 'https://raw.githubusercontent.com/houawanych-pixel/terraform-terrain-staging/main/scripts/', CODE = ['main', 'editor', 'stage', 'hero', 'parts', 'play_ui', 'title_ui', 'terrain', 'autobuild', 'stages', 'aurora_link']; let got = null;
function code() { if (!got) got = Promise.all(CODE.map(f => fetch(RAW + f + '.gd').then(r => r.ok ? r.text() : '').catch(() => '').then(t => [f + '.gd', t]))).then(a => Object.fromEntries(a.filter(x => x[1]))); return got; }
function extra() { const g = now(); return ['Game data: ' + JSON.stringify({ ...g, buttons: undefined }).slice(0, 2600), 'Game buttons: ' + (g.buttons || []).map(b => b.t + (b.off ? ' (off)' : '') + (b.on ? ' (on)' : '')).join(' | ')]; }
let heard = '', scr = ''; setInterval(() => { const g = now(), t = g.words || ''; if (t && t !== heard) { heard = t; window.AURORA.log(t); } if (g.screen !== scr) { scr = g.screen; window.AURORA.log('screen: ' + scr); window.AURORA.ui && window.AURORA.ui.place && window.AURORA.ui.place(); } }, 500);
if (!window.SOUND) window.SOUND = { duck: on => tell({ do: 'duck', on }) };
let up = false; const ready = setInterval(() => {                                                      // she comes in once the game is on the screen
  if (up || now().screen === 'loading') return; up = true; clearInterval(ready);
  window.AURORA.start({ id: 'terraform-terrain-staging', game: 'Terraform Terrain Staging', version: VER, test: TEST,
    persona: 'In this stage maker you are the builder’s helper. You read the words on the screen aloud when asked, because the text is small on a phone, and you explain what each button and part does. You are warm, bright and encouraging.',
    spot: () => now().screen === 'edit' ? [0, .3] : now().screen === 'title' ? [1, .3] : [1, .16],
    welcome: 'Hi, I’m Aurora. Want me to show you how to build a stage?', hello: 'Hi, I’m Aurora. I can read the screen to you, or tell you what any button does. Ask me anything.',
    facts: () => FACTS, state, coach, finish, extra, code, save: () => window.TTS_SAVE || '', ask: ['Read the screen to me', 'What does this part do?', 'How do I share my stage?'],
    opened: () => tell({ do: 'pause', on: true }), closed: () => { tell({ do: 'pause', on: false }); const c = document.getElementById('canvas'); if (c) c.focus(); } });
}, 300);
})();
