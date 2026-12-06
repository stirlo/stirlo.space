export const regions = [
  'Open stars', 'Emission nebula', 'Star cluster', 'Binary stars',
  'Rocky world', 'Ocean world', 'Ringed giant', 'Black hole',
  'Pulsar', 'Supernova remnant', 'Spiral galaxy', 'Comet',
];
const syllables = ['Ae', 'Al', 'Ba', 'Ca', 'Da', 'En', 'Ha', 'Io', 'Ke', 'Lo', 'Ma', 'Ne', 'Or', 'Sa', 'Ta', 'Ve'];
const endings = ['bora', 'cara', 'dara', 'dera', 'eris', 'esta', 'ira', 'ka', 'lara', 'mira', 'nora', 'phos', 'ra', 'ron', 'tis', 'via'];

export function mixWord(value) {
  let n = value >>> 0;
  n = Math.imul(n ^ (n >>> 16), 0x7feb352d);
  n = Math.imul(n ^ (n >>> 15), 0x846ca68b);
  return (n ^ (n >>> 16)) >>> 0;
}

/** Produce packed sector words; the SIMD worker uses the same unsigned arithmetic. */
export function sectorWords(seed, first, count) {
  const words = new Uint32Array(count * 8);
  for (let i = 0; i < words.length; i++) {
    words[i] = mixWord((seed + Math.imul(first * 8 + i + 1, 0x9e3779b9)) >>> 0);
  }
  return words;
}

export function regionOrder(seed) {
  const order = regions.map((_, index) => index);
  for (let i = order.length - 1; i > 0; i--) {
    const slot = mixWord(seed ^ i) % (i + 1);
    [order[i], order[slot]] = [order[slot], order[i]];
  }
  return order;
}

/** Convert a bounded worker record into one reproducible flyby. */
export function describeSector(index, words, order) {
  const shape = order[index % order.length];
  const number = String(index + 1).padStart(3, '0');
  return {
    type: shape + 1,
    name: syllables[words[0] % 16] + endings[words[1] % 16] + ' ' + number,
    region: regions[shape],
    duration: 60 + (words[2] % 61),
    shade: (words[3] % 1000) / 1000,
    x: ((words[4] % 1000) / 1000 - 0.5) * 0.42,
    y: ((words[5] % 1000) / 1000 - 0.5) * 0.24,
    size: 0.12 + (words[6] % 1000) / 10000,
    tilt: ((words[7] % 1000) / 1000 - 0.5) * 1.2,
  };
}
