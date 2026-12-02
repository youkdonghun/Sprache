import fs from 'node:fs/promises';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const widget = await fs.readFile(path.join(root, 'apps/client/lib/src/widgets/elementary_picture_cue.dart'), 'utf8');
const list = widget.match(/const _symbols = \[([\s\S]*?)\];/)?.[1];
if (!list) throw new Error('Could not read the elementary picture mapping.');
const symbols = [...list.matchAll(/'([^']+)'/g)].flatMap((match) => match[1].split(' '));
if (symbols.length !== 120) throw new Error(`Expected 120 picture cues, got ${symbols.length}.`);
const additional = widget.match(/const _supplementalSymbols = <String, String>\{([\s\S]*?)\};/)?.[1];
if (!additional) throw new Error('Could not read supplemental picture mapping.');
const wordSymbols = [...additional.matchAll(/'([^']+)': '([^']+)'/g)];
if (new Set(wordSymbols.map((match) => match[1])).size !== wordSymbols.length) {
  throw new Error('Duplicate supplemental picture word.');
}
const content = await fs.readFile(path.join(root, 'apps/client/lib/src/data/elementary_english_content.dart'), 'utf8');
const words = new Set([...content.matchAll(/^  \("([^\"]+)",/gm)].map((match) => match[1]));
for (const [, word] of wordSymbols) {
  if (!words.has(word)) throw new Error(`Picture cue has no elementary word: ${word}`);
}
symbols.push(...wordSymbols.map((match) => match[2]));

const directory = path.join(root, 'apps/client/assets/elementary/pictures');
await fs.mkdir(directory, { recursive: true });
const checkOnly = process.argv.includes('--check');
const codepointName = (symbol) => [...symbol].map((character) => character.codePointAt(0).toString(16).toUpperCase().padStart(4, '0')).join('-');
const names = [...new Set(symbols.map(codepointName))];
const failures = [];
let next = 0;

async function worker() {
  while (next < names.length) {
    const name = names[next++];
    const destination = path.join(directory, `${name}.png`);
    if (checkOnly) {
      try {
        const image = await fs.readFile(destination);
        if (image.subarray(1, 4).toString('ascii') !== 'PNG') failures.push(name);
      } catch {
        failures.push(name);
      }
      continue;
    }
    try {
      const existing = await fs.readFile(destination);
      if (existing.subarray(1, 4).toString('ascii') === 'PNG') continue;
    } catch {
      // Missing asset: fetch it below.
    }
    const candidates = [name, name.replaceAll('-FE0F', '').replace(/^FE0F-/, '')];
    let image;
    for (const candidate of [...new Set(candidates)]) {
      const url = `https://raw.githubusercontent.com/hfg-gmuend/openmoji/17.0.0/color/72x72/${candidate}.png`;
      const response = await fetch(url);
      if (response.ok) {
        image = Buffer.from(await response.arrayBuffer());
        break;
      }
    }
    if (!image || image.subarray(1, 4).toString('ascii') !== 'PNG') {
      failures.push(name);
      continue;
    }
    await fs.writeFile(destination, image);
  }
}

await Promise.all(Array.from({ length: 6 }, worker));
if (failures.length) throw new Error(`Missing OpenMoji art: ${failures.join(', ')}`);
console.log(`${checkOnly ? 'Verified' : 'Vendored'} ${names.length} unique OpenMoji 17.0.0 pictures for ${symbols.length} word cues.`);
