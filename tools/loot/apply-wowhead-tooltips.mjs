// Applies what Wowhead Forever's tooltips say to the built data files, after build-loot.mjs and build-extras.mjs:
//   - Data/Loot.lua and Data/Extras.lua items: flag 16 (binds when picked up) from each item's tooltip.
//   - Data/Loot.lua bosses with an NPC but no level: the level on Wowhead Forever's NPC tooltip, when it shows one.
//   - Data/Extras.lua item sets: the Tier 0 sets (Dungeon Set 1, dropped in Upper and Lower Blackrock Spire, Scholomance,
//     Stratholme and Blackrock Depths), with the pieces each item tooltip lists for its set. Only pieces Loot.lua lists
//     (a confirmed drop) are kept. Tier 1-3 stay out: no raid is open in WoW Forever yet (Det, 2026-12-01).
//   - Data/Extras.lua raid set groups (Zul'Gurub, Ahn'Qiraj): marked with the raid, so the Collections tab says the
//     sets drop there once WoW Forever opens it.
// Sources: tools/out/wowhead-items.json (wowhead-items.mjs, Wowhead Forever item tooltips) and tools/out/wowhead-npcs.json
// (wowhead-npcs.mjs, NPC tooltips). Both scripts are in encore-data-tools. Running this again changes nothing more.
// Usage: node tools/loot/apply-wowhead-tooltips.mjs  ->  report in tools/out/wowhead-tooltips-applied.json
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { readJson, writeJson } from './net.mjs';

const REPO = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..', '..');
const LOOT = path.join(REPO, 'EncoreEssentials_DB', 'Data', 'Loot.lua');
const EXTRAS = path.join(REPO, 'EncoreEssentials_DB', 'Data', 'Extras.lua');
const F_BOP = 16;

let items = {}, npcs = {};
try { items = readJson('out/wowhead-items.json'); } catch { console.log('no tools/out/wowhead-items.json: item flags and sets left as they are'); }
try { npcs = readJson('out/wowhead-npcs.json'); } catch { /* no NPC tooltips read */ }
const report = { bop: 0, bopCleared: 0, levels: [], tier0: [], raidGroups: [] };

// ---- Item flags ---------------------------------------------------------------------------------------------------
function flagItems(src) {
  return src.replace(/^(\s*\[(\d+)\] = \{ .*, )(\d+)( \},)$/gm, (all, head, id, flags, tail) => {
    const t = items[id];
    if (!t || t.unknown) return all;
    let f = +flags;
    const bop = t.bind === 'Binds when picked up';
    if (bop && !(f & F_BOP)) { f |= F_BOP; report.bop++; }
    else if (!bop && f & F_BOP) { f &= ~F_BOP; report.bopCleared++; }
    return `${head}${f}${tail}`;
  });
}

// ---- Boss levels --------------------------------------------------------------------------------------------------
function bossLevels(src) {
  return src.replace(/^(\s*\{ name = "(?:[^"\\]|\\.)*"(?:, trash = true)?(?:, rare = true)?)(, npc = (\d+))/gm, (all, head, npcPart, npc) => {
    const l = npcs[npc]?.level;
    if (l == null) return all;
    const level = l === -1 ? -1 : l[l.length - 1];
    report.levels.push({ npc: +npc, level });
    return `${head}, level = ${level}${npcPart}`;
  });
}

let loot = fs.readFileSync(LOOT, 'utf8');
loot = bossLevels(flagItems(loot));
loot = loot.replace("--   flags: 1 = new in Forever, 2 = recipe, 4 = quest item, 8 = changed in Forever.",
  '--   flags: 1 = new in Forever, 2 = recipe, 4 = quest item, 8 = changed in Forever, 16 = binds when picked up.');
fs.writeFileSync(LOOT, loot);

// ---- Item sets ----------------------------------------------------------------------------------------------------
// Dungeon Set 1 (Tier 0): set ID -> class. The class of each set is fixed by the game; the pieces come from Wowhead Forever.
const TIER0 = { 181: 'Mage', 182: 'Priest', 183: 'Warlock', 184: 'Rogue', 185: 'Druid', 186: 'Hunter', 187: 'Shaman', 188: 'Paladin', 189: 'Warrior' };
const lootIds = new Set([...loot.matchAll(/^\s*\[(\d+)\] = \{/gm)].map((m) => +m[1]));
const found = {};
for (const t of Object.values(items)) {
  if (t.set && TIER0[t.set.id] && !found[t.set.id]) found[t.set.id] = t.set;
}
const q = (s) => JSON.stringify(s);
const tierLines = [];
for (const sid of Object.keys(TIER0).map(Number).sort((a, b) => TIER0[a].localeCompare(TIER0[b]))) {
  const set = found[sid];
  if (!set) continue;
  const pieces = set.pieces.filter((id) => lootIds.has(id));
  if (!pieces.length) continue;
  const quality = Math.max(...pieces.map((id) => items[id]?.quality || 0)) || 3;
  const level = Math.max(...pieces.map((id) => items[id]?.ilvl || 0)) || null;
  report.tier0.push({ id: sid, name: set.name, cls: TIER0[sid], pieces: pieces.length, of: set.pieces.length, missing: set.pieces.filter((id) => !lootIds.has(id)) });
  tierLines.push(`    { id = ${sid}, name = ${q(set.name)}, class = ${q(TIER0[sid])}, quality = ${quality}, level = ${level ?? 'nil'}, pieces = { ${pieces.join(', ')} } },`);
}

let extras = flagItems(fs.readFileSync(EXTRAS, 'utf8'));
// Replace an earlier Tier 0 group, then put the new one first.
extras = extras.replace(/^  \{ text = "Tier 0", cat = "tier", sets = \{\n(?:    .*\n)*?  \} \},\n/m, '');
if (tierLines.length) {
  extras = extras.replace(/^ns\.ItemSets = \{\n/m, (m) => `${m}  { text = "Tier 0", cat = "tier", sets = {\n${tierLines.join('\n')}\n  } },\n`);
}
for (const raid of ["Zul'Gurub", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj"]) {
  const plain = `  { text = ${q(raid)}, sets = {`;
  if (extras.includes(plain)) { extras = extras.replace(plain, `  { text = ${q(raid)}, cat = "raid", raid = ${q(raid)}, sets = {`); report.raidGroups.push(raid); }
}
fs.writeFileSync(EXTRAS, extras);

console.log(`bind on pickup: ${report.bop} flagged, ${report.bopCleared} cleared; boss levels: ${report.levels.length}; ` +
  `Tier 0 sets: ${report.tier0.length}; raid groups marked: ${report.raidGroups.length}`);
console.log('wrote', writeJson('out/wowhead-tooltips-applied.json', report));
