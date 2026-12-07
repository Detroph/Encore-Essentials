// Refreshes Encore-Professions' recipe source data (tools/data/Recipes.lua) in the project's source order, so an update
// needs no Claude session: ForeverDB first, then everything checked against Wowhead Forever
// (loot/build-recipes.mjs, loot/check-recipes.mjs). tools/professions/build.py then writes the addon's own files.
// Settings: tools/refresh.config.json (copy refresh.config.example.json). See tools/README.md, "Refreshing the data".
//
// Usage: node tools/refresh.mjs <step> [--download]
//   professions     rebuild tools/data/Recipes.lua and check it against Wowhead Forever
//   all             the same as professions
// --download first downloads the sources again: the ForeverDB files and missing Wowhead item tooltips (slow: one
// page every few seconds). Without it the cached downloads in tools/cache and tools/out are used.
import fs from 'node:fs';
import path from 'node:path';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { refreshConfig } from './refresh-config.mjs';

const DIR = path.dirname(fileURLToPath(import.meta.url));
const cfg = refreshConfig();
const [step = 'help', ...rest] = process.argv.slice(2);
const download = rest.includes('--download');
const env = { ...process.env };

function run(script, ...args) {
  const file = path.join(DIR, script);
  if (!fs.existsSync(file)) { console.log(`skipped: ${script} is not in this checkout`); return false; }
  console.log(`\n> node tools/${script} ${args.join(' ')}`);
  const r = spawnSync(process.execPath, [file, ...args], { stdio: 'inherit', env });
  if (r.status) { console.error(`${script} failed (exit ${r.status})`); process.exit(r.status); }
  return true;
}

const steps = {
  professions() {
    if (download) run('loot/foreverdb-files.mjs');
    run('loot/build-recipes.mjs');
    run('loot/check-recipes.mjs', ...(download ? ['--fetch'] : []));
  },
  all() { steps.professions(); },
  help() {
    console.log(fs.readFileSync(fileURLToPath(import.meta.url), 'utf8').split('\n').filter((l) => l.startsWith('//')).map((l) => l.slice(3)).join('\n'));
  },
};
if (!steps[step]) { console.error(`Unknown step "${step}".`); steps.help(); process.exit(1); }
if (!cfg.file) console.log('No tools/refresh.config.json: using the defaults (see refresh.config.example.json).');
else if (path.basename(cfg.file) !== 'refresh.config.json') console.log('Using refresh.config.example.json: copy it to refresh.config.json and set your paths.');
steps[step]();
