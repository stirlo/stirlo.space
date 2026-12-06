import { createWebGPU } from './webgpu.js';
import { createQuality, reducedMotion } from './quality.js';

const destination = 'https://stirlo.be/?from=space';
const original = document.querySelector('#starfield');
let canvas = document.querySelector('#nebula');
const exit = document.querySelector('#continue');
let renderer;
let frame;
let scale = 0.75;
let previous = 0;
let rendered = 0;
let work = 0;
let elapsed = 0.001;
let warp;
let warpStarted = 0;
let targetX = 0;
let targetY = 0;
let x = 0;
let y = 0;
const impact = [0, 0, 0];
const quality = createQuality((tier, resolution) => {
  canvas.dataset.quality = tier;
  scale = resolution;
});

/** Bind the handoff shader to a full-screen triangle using WebGL2. */
async function webGL() {
  const response = await fetch(new URL('./nebula.frag.glsl', import.meta.url));
  if (!response.ok) throw new Error('Missing nebula shader');
  // GLSL pow is undefined for a negative base even when the exponent is 2.
  const source = (await response.text()).replace('pow((d-age*0.7)*16.,2.)', 'pow(abs(d-age*0.7)*16.,2.)')
    .replace('uniform vec2 uRes;', 'uniform float uMotion; uniform vec2 uRes;')
    .replace('col+=shoot(uv,uT);', 'if(uMotion>0.)col+=shoot(uv,uT);');
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, depth: false });
  if (!gl) throw new Error('WebGL2 unavailable');
  const program = gl.createProgram();
  for (const [type, code] of [
    [gl.VERTEX_SHADER, `#version 300 es
    void main() {
      vec2 p = vec2(float((gl_VertexID << 1) & 2), float(gl_VertexID & 2));
      gl_Position = vec4(p * 2.0 - 1.0, 0.0, 1.0);
    }`],
    [gl.FRAGMENT_SHADER, source],
  ]) {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, code);
    gl.compileShader(shader);
    if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(shader));
    gl.attachShader(program, shader);
    gl.deleteShader(shader);
  }
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(program));
  gl.useProgram(program);
  const [resolution, time, mouse, impulse, motion] = ['uRes', 'uT', 'uM', 'uI', 'uMotion'].map(name => gl.getUniformLocation(program, name));
  canvas.addEventListener('webglcontextlost', fallback, { once: true });
  return () => {
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.uniform2f(resolution, canvas.width, canvas.height);
    gl.uniform1f(time, elapsed);
    gl.uniform2f(mouse, x, y);
    gl.uniform3fv(impulse, impact);
    gl.uniform1f(motion, Number(!reducedMotion.matches));
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  };
}

/** Resume the original starfield when initialization or rendering fails. */
function fallback() {
  cancelAnimationFrame(frame);
  frame = undefined;
  renderer = null;
  canvas.classList.remove('ready');
  exit.classList.remove('ready');
  original.hidden = false;
  canvas.dataset.renderer = 'canvas2d';
  if (!document.querySelector('script[data-legacy-stars]')) {
    const legacy = document.createElement('script');
    legacy.dataset.legacyStars = '';
    legacy.src = new URL('../starfield.js', import.meta.url);
    document.body.append(legacy);
  }
}

/** Advance only during visible frames, keeping the shockwave on the scene clock. */
function draw(now) {
  frame = undefined;
  const interval = previous ? now - previous : 0;
  previous = now;
  const limit = quality.frame(now, interval, work);
  if (now - rendered >= 1000 / limit - 1) {
    const start = performance.now();
    elapsed += Math.min(0.05, (now - rendered) / 1000) * (reducedMotion.matches ? 0.15 : 1);
    rendered = now;
    const ratio = Math.min(devicePixelRatio, 2) * scale;
    const width = Math.max(1, Math.round(canvas.clientWidth * ratio));
    const height = Math.max(1, Math.round(canvas.clientHeight * ratio));
    if (canvas.width !== width) canvas.width = width;
    if (canvas.height !== height) canvas.height = height;
    x += (targetX - x) * 0.08;
    y += (targetY - y) * 0.08;
    if (impact[2] && elapsed - impact[2] > 4) impact[2] = 0;
    try {
      const jump = warpStarted && !reducedMotion.matches ? Math.min(1, (now - warpStarted) / 550) : 0;
      renderer(elapsed, x, y, impact, jump, scale, !reducedMotion.matches);
    } catch {
      void useWebGL();
      return;
    }
    work = performance.now() - start;
    canvas.classList.add('ready');
    exit.classList.add('ready');
  }
  if (!document.hidden) frame = requestAnimationFrame(draw);
}

exit.addEventListener('pointermove', event => {
  quality.interact();
  if (reducedMotion.matches) return;
  targetX = (event.clientX - innerWidth / 2) / innerHeight;
  targetY = (innerHeight / 2 - event.clientY) / innerHeight;
});

exit.addEventListener('click', event => {
  if (!renderer || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
  event.preventDefault();
  if (warp) return;
  if (!reducedMotion.matches) {
    impact[0] = event.detail ? (event.clientX - innerWidth / 2) / innerHeight : 0;
    impact[1] = event.detail ? (innerHeight / 2 - event.clientY) / innerHeight : 0;
    impact[2] = elapsed;
    warpStarted = performance.now();
    canvas.classList.add('warp');
  } else {
    canvas.classList.add('depart');
  }
  warp = setTimeout(() => location.assign(destination), reducedMotion.matches ? 180 : 600);
});

document.addEventListener('keydown', event => {
  if (event.code !== 'Space' || event.repeat || !renderer) return;
  event.preventDefault();
  exit.click();
});

document.addEventListener('visibilitychange', () => {
  cancelAnimationFrame(frame);
  frame = undefined;
  previous = rendered = 0;
  quality.reset();
  if (!document.hidden && renderer) frame = requestAnimationFrame(draw);
});

/** Replace a claimed GPU canvas before switching rendering APIs. */
async function useWebGL() {
  cancelAnimationFrame(frame);
  frame = undefined;
  renderer = null;
  if (canvas.dataset.renderer === 'webgl2') {
    fallback();
    return;
  }
  const replacement = canvas.cloneNode();
  replacement.className = '';
  canvas.replaceWith(replacement);
  canvas = replacement;
  try {
    renderer = await webGL();
    canvas.dataset.renderer = 'webgl2';
    if (!document.hidden && frame === undefined) frame = requestAnimationFrame(draw);
  } catch {
    fallback();
  }
}

try {
  renderer = await createWebGPU(canvas, useWebGL);
  if (!document.hidden && frame === undefined) frame = requestAnimationFrame(draw);
} catch {
  await useWebGL();
}
