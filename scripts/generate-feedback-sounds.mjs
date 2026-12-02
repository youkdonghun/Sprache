import fs from 'node:fs';
import path from 'node:path';

const root = path.resolve(import.meta.dirname, '..');
const output = path.join(root, 'apps', 'client', 'assets', 'sounds');
fs.mkdirSync(output, { recursive: true });
const sampleRate = 22050;
const cues = {
  correct: [[660, 0.09], [880, 0.14]],
  combo: [[523, 0.08], [659, 0.08], [784, 0.08], [1046, 0.17]],
  stamp: [[392, 0.09], [784, 0.1]],
  complete: [[523, 0.11], [659, 0.11], [784, 0.11], [1046, 0.23]],
  encourage: [[392, 0.08], [440, 0.13]],
};

for (const [name, notes] of Object.entries(cues)) {
  const samples = [];
  for (const [frequency, seconds] of notes) {
    const count = Math.round(seconds * sampleRate);
    for (let index = 0; index < count; index++) {
      const time = index / sampleRate;
      const envelope = Math.min(1, index / (sampleRate * 0.012)) *
        Math.min(1, (count - index) / (sampleRate * 0.045));
      const wave = Math.sin(2 * Math.PI * frequency * time) +
        0.16 * Math.sin(2 * Math.PI * frequency * 2 * time);
      samples.push(Math.round(9000 * envelope * wave));
    }
  }
  const dataSize = samples.length * 2;
  const wav = Buffer.alloc(44 + dataSize);
  wav.write('RIFF', 0);
  wav.writeUInt32LE(36 + dataSize, 4);
  wav.write('WAVEfmt ', 8);
  wav.writeUInt32LE(16, 16);
  wav.writeUInt16LE(1, 20);
  wav.writeUInt16LE(1, 22);
  wav.writeUInt32LE(sampleRate, 24);
  wav.writeUInt32LE(sampleRate * 2, 28);
  wav.writeUInt16LE(2, 32);
  wav.writeUInt16LE(16, 34);
  wav.write('data', 36);
  wav.writeUInt32LE(dataSize, 40);
  samples.forEach((sample, index) => wav.writeInt16LE(Math.max(-32768, Math.min(32767, sample)), 44 + index * 2));
  fs.writeFileSync(path.join(output, `${name}.wav`), wav);
}
console.log(`Generated ${Object.keys(cues).length} original feedback cues.`);
