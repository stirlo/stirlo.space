import { sectorWords } from './sectors.js';

let wasmFill;
const ORDER_SIZE = 8;
const parameters = new URL(import.meta.url).searchParams;
const mode = parameters.get('wasm');
const ready = mode === '1' || mode === 'bench' ? loadWasm() : Promise.resolve();

/** Use the SIMD implementation only after checking it against the JS oracle. */
async function loadWasm() {
  try {
    const response = await fetch(new URL('./sectors.wasm', import.meta.url));
    if (!response.ok) throw new Error('WASM unavailable');
    const copy = response.clone();
    const { instance } = await WebAssembly.instantiateStreaming(response).catch(async () =>
      WebAssembly.instantiate(await copy.arrayBuffer()));
    const { memory, fill } = instance.exports;
    const generate = (seed, index, count) => {
      fill(seed, index, count);
      return new Uint32Array(memory.buffer, 0, count * ORDER_SIZE).slice();
    };
    const expected = sectorWords(0xdeadbeef, 1024, 64);
    if (!generate(0xdeadbeef, 1024, 64).every((word, i) => word === expected[i])) return;
    if (mode === 'bench') {
      const trials = { js: [], wasm: [] };
      for (let trial = 0; trial < 7; trial++) {
        for (const [label, fn] of [['js', sectorWords], ['wasm', generate]]) {
          const start = performance.now();
          for (let i = 0; i < 128; i++) fn(trial, i, 64);
          trials[label].push(performance.now() - start);
        }
      }
      postMessage({ benchmark: Object.fromEntries(Object.entries(trials).map(([key, times]) =>
        [key, times.sort((a, b) => a - b)[3]])) });
    } else {
      wasmFill = generate;
    }
  } catch {
    wasmFill = undefined;
  }
}

self.onmessage = async ({ data: { seed, index } }) => {
  await ready;
  const words = (wasmFill ?? sectorWords)(seed, index, 2);
  postMessage({ index, words, backend: wasmFill ? 'wasm' : 'js' }, [words.buffer]);
};
