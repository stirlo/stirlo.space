import { describeSector, regionOrder, sectorWords } from './sectors.js';

const KEY = 'stirlo-voyage-v1';
const DAY = 86_400_000;
const LIGHT_YEARS_PER_MINUTE = 12;
const MAX_LOG = 50;

function load() {
  try {
    const saved = JSON.parse(localStorage.getItem(KEY));
    return saved && typeof saved === 'object' && !Array.isArray(saved) ? saved : {};
  } catch { return {}; }
}
function store(data) {
  try { localStorage.setItem(KEY, JSON.stringify(data)); } catch {}
}
function seed() {
  return crypto.getRandomValues(new Uint32Array(1))[0];
}

/** Own the ambient route, its bounded discovery log and one-sector lookahead. */
export function createVoyage(onInteraction) {
  const panel = document.querySelector('#voyage');
  const toggle = document.querySelector('#voyage-toggle');
  const speed = document.querySelector('#cruise-speed');
  const readout = document.querySelector('#voyage-status');
  const odometer = document.querySelector('#voyage-distance');
  const log = document.querySelector('#voyage-log');
  const benchmark = document.querySelector('#voyage-benchmark');
  const query = new URLSearchParams(location.search);
  const data = load();
  data.seed = Number.isInteger(data.seed) ? data.seed >>> 0 : seed();
  data.distance = Number.isFinite(data.distance) && data.distance >= 0 ? data.distance : 0;
  data.log = Array.isArray(data.log) ? data.log.filter(entry => typeof entry === 'string').slice(0, MAX_LOG) : [];
  const today = Math.floor(Date.now() / DAY);
  const dailySeed = (data.seed ^ today) >>> 0;
  const previous = data.day === today && Number.isInteger(data.next) ? data.next : 0;
  let index = Math.max(0, Math.min(1_000_000, previous));
  let sector;
  let cache;
  let worker;
  let workerRequest;
  let active = false;
  let progress = 0.028;
  let rate = 1;
  let target = 1;
  let savedDistance = Math.floor(data.distance);
  const order = regionOrder(dailySeed);

  function save() {
    data.day = today;
    data.next = index;
    store(data);
  }
  function renderLog() {
    log.replaceChildren(...data.log.map(entry => {
      const item = document.createElement('li');
      item.textContent = entry;
      return item;
    }));
  }
  function prefetch() {
    if (!worker || workerRequest === index + 1) return;
    workerRequest = index + 1;
    worker.postMessage({ seed: dailySeed, index: workerRequest });
  }
  function discover() {
    const batch = cache;
    const available = batch && index >= batch.index && index <= batch.index + 1;
    const words = available ? batch.words.subarray((index - batch.index) * 8, (index - batch.index + 1) * 8)
      : sectorWords(dailySeed, index, 1);
    sector = describeSector(index, words, order);
    readout.textContent = sector.region + ' · ' + sector.name;
    panel.dataset.region = sector.region;
    if (data.log[0] !== readout.textContent) {
      data.log.unshift(readout.textContent);
      data.log.length = Math.min(data.log.length, MAX_LOG);
      renderLog();
      save();
    }
    prefetch();
  }
  function change(activeNext) {
    active = activeNext;
    toggle.setAttribute('aria-pressed', String(active));
    panel.hidden = !active;
    toggle.textContent = active ? 'End voyage' : 'Voyage';
    document.body.classList.toggle('voyaging', active);
    if (!active) {
      save();
      return;
    }
    if (!worker) {
      try {
        const wasmOption = query.get('wasm');
        const url = new URL('./sector-worker.js', import.meta.url);
        if (wasmOption === '1' || wasmOption === 'bench') url.searchParams.set('wasm', wasmOption);
        worker = new Worker(url, { type: 'module' });
        worker.onmessage = ({ data: response }) => {
          if (response.benchmark) {
            const { js, wasm } = response.benchmark;
            panel.dataset.catalogBenchmark = JSON.stringify(response.benchmark);
            benchmark.textContent = `Catalog · JS ${js.toFixed(2)} ms · WASM ${wasm.toFixed(2)} ms`;
            benchmark.hidden = false;
          } else {
            panel.dataset.catalog = response.backend;
            if (!cache || response.index >= cache.index) cache = response;
          }
        };
        worker.onerror = () => { worker?.terminate(); worker = null; workerRequest = undefined; };
      } catch {}
    }
    if (!sector) discover();
    updateDistance();
  }
  function updateDistance() {
    odometer.textContent = Math.floor(data.distance).toLocaleString('en-US') + ' ly';
  }
  toggle.addEventListener('click', () => {
    onInteraction();
    if (active && panel.hidden) {
      panel.hidden = false;
      toggle.textContent = 'End voyage';
    } else {
      change(!active);
    }
  });
  document.querySelector('#voyage-hide').addEventListener('click', () => {
    panel.hidden = true;
    toggle.textContent = 'Voyage controls';
    toggle.focus();
  });
  speed.addEventListener('change', () => { onInteraction(); target = Number(speed.value); });
  window.addEventListener('pagehide', save);
  if (query.get('voyage') === '1') change(true);

  return {
    get active() { return active; },
    tick(dt, motion) {
      if (!active || !sector) return null;
      rate += (target - rate) * (1 - Math.exp(-2.5 * dt));
      const advance = dt * rate * (motion ? 1 : 0.25);
      progress += advance / sector.duration;
      data.distance += advance * LIGHT_YEARS_PER_MINUTE / 60;
      if (Math.floor(data.distance) !== savedDistance) {
        updateDistance();
        savedDistance = Math.floor(data.distance);
        if (savedDistance % 12 === 0) save();
      }
      if (progress >= 1) {
        progress -= 1;
        index += 1;
        discover();
      }
      const passage = Math.min(1, 0.32 + progress * 1.2);
      return { sector, passage, progress, rate };
    },
  };
}
