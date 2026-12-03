// Synthesizes the lesson sound effects as small mono WAV files so the app
// ships original audio with no third-party licence.
//
//   node tool/build-sound-effects.mjs
//
// Each effect uses its own timbre so they stay distinct to a child's ear:
// bright bells for success, a soft low "boop" for a miss, a marimba-like
// fanfare for the end of a lesson and a pop + sparkle for the gift box.
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const outDir = join(root, 'apps', 'client', 'assets', 'sounds');
const rate = 22050;

// Timbres: harmonic weights and decay speed.
const timbres = {
  bell: { harmonics: [1, 0.45, 0.25, 0.12], decay: 4.5 },
  marimba: { harmonics: [1, 0, 0.35, 0, 0.1], decay: 7 },
  soft: { harmonics: [1, 0.15], decay: 3 },
  glass: { harmonics: [1, 0.6, 0, 0.3], decay: 6 },
};

// Each note: [frequency Hz, start s, length s, volume 0–1, timbre]
const effects = {
  // A rising two-note chime; correct2/correct3 climb higher for combos.
  correct: [
    [784, 0.0, 0.12, 0.45, 'bell'],
    [1175, 0.08, 0.26, 0.45, 'bell'],
  ],
  correct2: [
    [880, 0.0, 0.11, 0.45, 'bell'],
    [1319, 0.07, 0.26, 0.45, 'bell'],
  ],
  correct3: [
    [988, 0.0, 0.1, 0.42, 'bell'],
    [1319, 0.06, 0.1, 0.42, 'bell'],
    [1760, 0.12, 0.3, 0.42, 'bell'],
  ],
  // Gentle, low and short: a miss should never sound like a punishment.
  wrong: [
    [392, 0.0, 0.14, 0.3, 'soft'],
    [330, 0.12, 0.22, 0.3, 'soft'],
  ],
  complete: [
    [523, 0.0, 0.14, 0.4, 'marimba'],
    [659, 0.12, 0.14, 0.4, 'marimba'],
    [784, 0.24, 0.14, 0.4, 'marimba'],
    [1047, 0.36, 0.5, 0.45, 'bell'],
    [1319, 0.36, 0.5, 0.25, 'bell'],
  ],
  // Box opening: a quick pop that slides upward.
  pop: [
    [300, 0.0, 0.06, 0.5, 'soft'],
    [600, 0.03, 0.08, 0.4, 'soft'],
  ],
  sticker: [
    [1319, 0.0, 0.08, 0.32, 'glass'],
    [1568, 0.06, 0.08, 0.32, 'glass'],
    [2093, 0.12, 0.08, 0.32, 'glass'],
    [2637, 0.18, 0.3, 0.3, 'glass'],
  ],
  // A tiny tick for tapping stickers and pictures.
  tap: [[1200, 0.0, 0.05, 0.25, 'glass']],
};

function render(notes) {
  const end =
    Math.max(...notes.map(([, start, length]) => start + length)) + 0.05;
  const samples = new Float32Array(Math.ceil(end * rate));
  for (const [frequency, start, length, volume, timbreName] of notes) {
    const timbre = timbres[timbreName];
    const first = Math.floor(start * rate);
    const count = Math.floor(length * rate);
    const norm = timbre.harmonics.reduce((sum, weight) => sum + weight, 0);
    for (let index = 0; index < count; index++) {
      const t = index / rate;
      const envelope =
        Math.min(1, t / 0.006) * Math.exp((-timbre.decay * t) / length);
      let tone = 0;
      timbre.harmonics.forEach((weight, harmonic) => {
        if (weight === 0) return;
        tone += weight * Math.sin(2 * Math.PI * frequency * (harmonic + 1) * t);
      });
      samples[first + index] += (volume * envelope * tone) / norm;
    }
  }
  return samples;
}

function wav(samples) {
  const data = Buffer.alloc(samples.length * 2);
  samples.forEach((value, index) => {
    const clamped = Math.max(-1, Math.min(1, value));
    data.writeInt16LE(Math.round(clamped * 32767), index * 2);
  });
  const header = Buffer.alloc(44);
  header.write('RIFF', 0);
  header.writeUInt32LE(36 + data.length, 4);
  header.write('WAVE', 8);
  header.write('fmt ', 12);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(rate, 24);
  header.writeUInt32LE(rate * 2, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write('data', 36);
  header.writeUInt32LE(data.length, 40);
  return Buffer.concat([header, data]);
}

await mkdir(outDir, { recursive: true });
for (const [name, notes] of Object.entries(effects)) {
  const bytes = wav(render(notes));
  await writeFile(join(outDir, `${name}.wav`), bytes);
  console.log(`wrote ${name}.wav (${bytes.length} bytes)`);
}
