// Synthesizes the lesson sound effects as small mono WAV files so the app
// ships original audio with no third-party licence.
//
//   node tool/build-sound-effects.mjs
import { mkdir, writeFile } from 'node:fs/promises';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const outDir = join(root, 'apps', 'client', 'assets', 'sounds');
const rate = 22050;

// Each note: [frequency Hz, start s, length s, volume 0–1]
const effects = {
  correct: [
    [784, 0.0, 0.12, 0.5],
    [1175, 0.09, 0.22, 0.5],
  ],
  wrong: [
    [330, 0.0, 0.16, 0.35],
    [262, 0.13, 0.24, 0.35],
  ],
  complete: [
    [523, 0.0, 0.14, 0.45],
    [659, 0.12, 0.14, 0.45],
    [784, 0.24, 0.14, 0.45],
    [1047, 0.36, 0.45, 0.5],
  ],
  sticker: [
    [1319, 0.0, 0.08, 0.35],
    [1568, 0.06, 0.08, 0.35],
    [2093, 0.12, 0.25, 0.35],
  ],
};

function render(notes) {
  const end = Math.max(...notes.map(([, start, length]) => start + length)) + 0.05;
  const samples = new Float32Array(Math.ceil(end * rate));
  for (const [frequency, start, length, volume] of notes) {
    const first = Math.floor(start * rate);
    const count = Math.floor(length * rate);
    for (let index = 0; index < count; index++) {
      const t = index / rate;
      // Quick attack, exponential decay: a soft bell-like tone.
      const envelope = Math.min(1, t / 0.008) * Math.exp((-4 * t) / length);
      const tone =
        Math.sin(2 * Math.PI * frequency * t) +
        0.3 * Math.sin(4 * Math.PI * frequency * t);
      samples[first + index] += (volume * envelope * tone) / 1.3;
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
