// Two-Car Garages: the installer's helper (Node.js). No game files are in this package; everything is made from
// the player's own copy.
//
//   node twocar.js build <catalog_sp.zmt.xml> <realestate_data.zmt.xml> <garages.json> <mod folder>
//       Writes the two edited files into a vicerpf mod folder (pack/story000/story000.rpf/...): for each garage, its
//       contents template's indoor garage_01 becomes garage_02 (2 spots), the game's own spot (slotid_vehicle_0) moves
//       to car 1's place when one was recorded, and a slotid_vehicle_1 point is added for car 2. Both spots use the
//       floor height of the game's own spot. The input is the XML `vicerpf convert` writes; edits are made line by line,
//       so everything else stays as it was.
//   node twocar.js extract-core <editor.html> <folder>
//       Takes the save core (savecore.js, wbsign.js) out of the GTA VI save editor's page (0x000NULL/gta6-save-editor,
//       MIT), downloaded by the installer from its official address.
//   node twocar.js saves <core folder> <saves folder> <garages.json> [--write]
//       In every story save under the folder (the newest version of each slot), turns the garage_01 item of each listed
//       garage the save owns into garage_02. Checks the rebuilt save reads back with only those values changed before
//       writing anything. Without --write it only reports. The installer backs up the whole saves folder first.
'use strict';
const fs = require('fs'), path = require('path');

const GARAGE_01 = 0xb614395b, GARAGE_02 = 0x87d55cde;
const le = h => Buffer.from([h & 255, (h >>> 8) & 255, (h >>> 16) & 255, h >>> 24]).toString('hex');
const SLOT_INDOOR_LE = le(0x8d67a626);          // slotid_garage_container
const VEHICLE_0 = '0x2255FA35', VEHICLE_1 = '0x1142580E';
const CATALOG_IN_MOD = 'pack/story000/story000.rpf/data/itemdatabase/catalog_sp.rpf/catalog_sp.zmt.xml';
const REALESTATE_IN_MOD = 'pack/story000/story000.rpf/levels/americas/script_data.rpf/realestate_data.zmt.xml';

function fail(msg) { console.error('ERROR: ' + msg); process.exit(1); }
const lines = file => fs.readFileSync(file, 'utf8').split(/(?<=\n)/);
const indent = l => l.length - l.trimStart().length;
const fmt = v => (Math.round(v * 10000) / 10000).toString();

// ---- build ---------------------------------------------------------------------------------------------------

function editCatalog(L, g) {
  const want = '<kEY hex="1">' + g.template + '00000000</kEY>';
  const starts = [];
  L.forEach((l, i) => { if (l.trim() === want && i > 0 && L[i - 1].includes('_0x6B6CD5A2')) starts.push(i); });
  if (starts.length !== 1) fail(g.name + ': its catalog template ' + g.template + ' was found ' + starts.length + ' times');
  const i = starts[0], ind = indent(L[i - 1]);
  let end = i;
  while (end < L.length && !(L[end].trim() === '</_0x063FA3F2>' && indent(L[end]) === ind)) end++;
  let indoor = false, changed = 0;
  for (let j = i; j < end; j++) {
    const s = L[j].trim();
    if (s === '<_0xAC2F285C hex="1">' + SLOT_INDOOR_LE + '</_0xAC2F285C>') indoor = true;
    if (indoor && s === '<kEY hex="1">' + le(GARAGE_01) + '</kEY>') {
      L[j] = L[j].replace(le(GARAGE_01), le(GARAGE_02)); changed++; indoor = false;
    } else if (indoor && s === '<kEY hex="1">' + le(GARAGE_02) + '</kEY>') fail(g.name + ': already 2-car in this catalog (was it edited before?)');
  }
  if (changed !== 1) fail(g.name + ': ' + changed + ' indoor 1-car garage items in its template, expected 1');
}

function editRealestate(L, g) {
  const at = [];
  L.forEach((l, i) => { if (l.trim() === '<_0x18C30179>' + g.id + '</_0x18C30179>') at.push(i); });
  if (at.length !== 1) fail(g.name + ': found ' + at.length + ' times in the real-estate data');
  let arr = at[0];
  while (!L[arr].trim().startsWith('<_0xC24408FC n="')) arr++;
  let arrEnd = arr;
  while (L[arrEnd].trim() !== '</_0xC24408FC>') arrEnd++;
  const isId = (l, id) => l.trim() === '<_0xACEC22BE>' + id + '</_0xACEC22BE>';
  if (L.slice(arr, arrEnd).some(l => isId(l, VEHICLE_1))) fail(g.name + ': already has a second spot (was it edited before?)');
  let v0 = arr;
  while (v0 < arrEnd && !isId(L[v0], VEHICLE_0)) v0++;
  if (v0 === arrEnd) fail(g.name + ': no parking spot in the real-estate data');
  let s = v0; while (!L[s].trim().startsWith('<Item type="_0xC2801431">')) s--;
  let e = v0; while (L[e].trim() !== '</Item>') e++;
  const set = (item, tag, value) => {
    const k = item.findIndex(l => l.trim().startsWith('<' + tag + '>'));
    if (k < 0) fail(g.name + ': no ' + tag + ' in the parking spot');
    const nl = item[k].endsWith('\r\n') ? '\r\n' : '\n';
    item[k] = ' '.repeat(indent(item[k])) + '<' + tag + '>' + value + '</' + tag + '>' + nl;
  };
  const posLine = L.slice(s, e + 1).find(l => l.includes('<_0x0C928991>'));
  const z = /<_0x0C928991>([^<]*)</.exec(posLine)[1].split(',')[2].trim();   // the game's floor height, as written
  const pos = c => fmt(c.x) + ', ' + fmt(c.y) + ', ' + z + ', ' + fmt(c.x);
  if (g.car1) {
    const item = L.slice(s, e + 1);
    set(item, '_0x0C928991', pos(g.car1)); set(item, '_0xE8ABC762', fmt(g.car1.heading));
    L.splice(s, item.length, ...item);
  }
  const item = L.slice(s, e + 1);
  set(item, '_0xACEC22BE', VEHICLE_1); set(item, '_0x0C928991', pos(g.car2)); set(item, '_0xE8ABC762', fmt(g.car2.heading));
  L.splice(arrEnd, 0, ...item);
  const n = parseInt(/n="(\d+)"/.exec(L[arr])[1], 10);
  L[arr] = L[arr].replace('n="' + n + '"', 'n="' + (n + 1) + '"');
}

function build(catalog, realestate, garagesFile, out) {
  const G = JSON.parse(fs.readFileSync(garagesFile, 'utf8')).garages;
  const cat = lines(catalog), rea = lines(realestate);
  for (const g of G) { editCatalog(cat, g); editRealestate(rea, g); console.log('  ' + g.name); }
  for (const [rel, L] of [[CATALOG_IN_MOD, cat], [REALESTATE_IN_MOD, rea]]) {
    const p = path.join(out, ...rel.split('/'));
    fs.mkdirSync(path.dirname(p), {recursive: true});
    fs.writeFileSync(p, L.join(''));
  }
  console.log(G.length + ' garages written to ' + out);
}

// ---- the save editor's core ------------------------------------------------------------------------------------

function extractCore(html, outDir) {
  const page = fs.readFileSync(html, 'utf8');
  const scripts = [...page.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m => m[1]);
  const i = scripts.findIndex(s => s.includes('const SaveCore = (() =>'));
  if (i < 1) fail('the save editor page has no save core (has the page changed?)');
  if (!/module\.exports/.test(scripts[i]) || !/module\.exports/.test(scripts[i - 1])) fail('the save editor core has an unknown shape');
  fs.mkdirSync(outDir, {recursive: true});
  fs.writeFileSync(path.join(outDir, 'savecore.js'), scripts[i]);
  fs.writeFileSync(path.join(outDir, 'wbsign.js'), scripts[i - 1]);
  global.WBSIGN = require(path.resolve(outDir, 'wbsign.js'));
  const C = require(path.resolve(outDir, 'savecore.js'));
  for (const f of ['openContainer', 'buildContainer']) if (typeof C[f] !== 'function') fail('the save editor core has no ' + f);
  console.log('save core ready in ' + outDir);
}

// ---- saves -----------------------------------------------------------------------------------------------------

const exact = t => JSON.parse(t.replace(/([\[,:]\s*)(-?\d{16,})(?=\s*[,\]}])/g, '$1"$2"'));
const col = (t, k) => t[k].$data || t[k];
const hex8 = h => (h >>> 0).toString(16).padStart(8, '0');
const H = v => '0x' + hex8(v).toUpperCase();

function mainRows(text) {
  const inv = Object.values(Object.values(exact(text))[0])[0]['$0x789bdd41'][0];
  const parents = col(inv, '$0xd558e4da'), t = inv['$0xfc8f2620'];
  const G = col(t, '$0xb4bfeab1'), P = col(t, '$0xc5730137'), I = col(t, '$0xbe8e255c'), S = col(t, '$0x12ae4287');
  return G.map((g, i) => ({pos: i, guid: String(g), pguid: String(parents[P[i]]), item: I[i] >>> 0, slot: S[i] >>> 0, raw: I[i]}));
}

function itemIdsSpan(text) {
  const a = text.indexOf('"$0x789bdd41"'), b = text.indexOf('"$0xfc8f2620"', a), c = text.indexOf('"$0xbe8e255c"', b);
  const d = text.indexOf('"$data"', c);
  if (a < 0 || b < 0 || c < 0 || d < 0) throw new Error('unknown inventory layout');
  const open = text.indexOf('[', d), close = text.indexOf(']', open);
  return [open + 1, close];
}

// The newest complete version folder of every save slot under the folder.
function containers(root) {
  const out = [];
  const walk = d => {
    for (const e of fs.readdirSync(d, {withFileTypes: true})) {
      if (!e.isDirectory()) continue;
      const p = path.join(d, e.name);
      const vs = fs.readdirSync(p, {withFileTypes: true}).filter(x => x.isDirectory() && /^v\d+$/.test(x.name)
        && fs.existsSync(path.join(p, x.name, '0')) && fs.existsSync(path.join(p, x.name, '1')));
      if (vs.length) out.push(path.join(p, vs.sort((x, y) => parseInt(y.name.slice(1)) - parseInt(x.name.slice(1)))[0].name));
      else walk(p);
    }
  };
  walk(root);
  return out;
}

function saves(coreDir, root, garagesFile, write) {
  global.WBSIGN = require(path.resolve(coreDir, 'wbsign.js'));
  const C = require(path.resolve(coreDir, 'savecore.js'));
  const ids = new Map(JSON.parse(fs.readFileSync(garagesFile, 'utf8')).garages.map(g => [parseInt(g.id, 16) >>> 0, g.name]));
  const read = d => C.openContainer(new Uint8Array(fs.readFileSync(path.join(d, '0'))), new Uint8Array(fs.readFileSync(path.join(d, '1'))));
  let upgraded = 0, problems = 0;
  for (const dir of containers(root)) {
    const slot = path.basename(path.dirname(dir)).split('~')[0] + '/' + path.basename(dir);
    let c;
    try { c = read(dir); } catch (e) { console.log('  ' + slot + ': could not be opened, left alone (' + e.message + ')'); problems++; continue; }
    const entry = c.jsav && c.jsav.entries.find(e => hex8(e.hash) === 'd3f59a5e');
    if (!entry) continue;                                   // not a story save
    try {
      const text = entry.text, rows = mainRows(text);
      const changes = [];
      for (const [pid, name] of ids) {
        const prop = rows.find(r => r.item === pid && r.slot === 0xe99f1e83);
        if (!prop) continue;                                // not owned in this save
        const cont = rows.filter(r => r.pguid === prop.guid && r.slot === 0x8d67a626);
        const gar = cont.flatMap(k => rows.filter(r => r.pguid === k.guid && r.slot === 0x48c26615));
        if (gar.length !== 1) { console.log('  ' + slot + ': ' + name + ' has an unexpected layout, left alone'); continue; }
        if (gar[0].item === GARAGE_01) changes.push({row: gar[0].pos, raw: gar[0].raw, name});
      }
      if (!changes.length) { console.log('  ' + slot + ' (' + c.label + '): nothing to change'); continue; }
      const [s0, s1] = itemIdsSpan(text);
      const el = text.slice(s0, s1).split(',');
      if (el.length !== rows.length) throw new Error('inventory columns disagree');
      for (const ch of changes) {
        const old = el[ch.row].trim();
        if (Number(old) >>> 0 !== GARAGE_01) throw new Error('row ' + ch.row + ' is not a 1-car garage');
        el[ch.row] = el[ch.row].replace(old, Number(old) < 0 ? String(GARAGE_02 | 0) : String(GARAGE_02));
      }
      entry.text = text.slice(0, s0) + el.join(',') + text.slice(s1);
      const after = mainRows(entry.text), before = rows;
      const diff = after.filter((r, i) => r.item !== before[i].item || r.guid !== before[i].guid || r.pguid !== before[i].pguid || r.slot !== before[i].slot);
      if (diff.length !== changes.length || diff.some(r => r.item !== GARAGE_02)) throw new Error('unexpected changes');
      const {b0, b1} = C.buildContainer(c);
      const back = C.openContainer(b0, b1), orig = read(dir);
      const k = orig.jsav.entries.findIndex(e => hex8(e.hash) === 'd3f59a5e');
      if (!orig.jsav.entries.every((e, j) => j === k || e.text === back.jsav.entries[j].text)) throw new Error('other parts of the save would change');
      const backRows = mainRows(back.jsav.entries[k].text);
      if (changes.some(ch => backRows[ch.row].item !== GARAGE_02)) throw new Error('the rebuilt save does not read back');
      const what = changes.map(ch => ch.name).join(', ');
      if (!write) { console.log('  ' + slot + ' (' + c.label + '): would make 2-car: ' + what); upgraded++; continue; }
      fs.writeFileSync(path.join(dir, '0'), b0);
      fs.writeFileSync(path.join(dir, '1'), b1);
      const check = mainRows(read(dir).jsav.entries[k].text);
      if (changes.some(ch => check[ch.row].item !== GARAGE_02)) throw new Error('the written save does not read back: restore the backup');
      console.log('  ' + slot + ' (' + c.label + '): now 2-car: ' + what);
      upgraded++;
    } catch (e) {
      console.log('  ' + slot + ': left alone (' + e.message + ')');
      problems++;
    }
  }
  console.log((write ? 'saves upgraded: ' : 'saves to upgrade: ') + upgraded + (problems ? ', left alone with a problem: ' + problems : ''));
  if (problems) process.exitCode = 2;
}

const [cmd, ...a] = process.argv.slice(2);
if (cmd === 'build' && a.length === 4) build(...a);
else if (cmd === 'extract-core' && a.length === 2) extractCore(...a);
else if (cmd === 'saves' && a.length >= 3) saves(a[0], a[1], a[2], a.includes('--write'));
else fail('usage: build | extract-core | saves (see the top of this file)');
