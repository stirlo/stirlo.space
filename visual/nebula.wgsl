struct Scene {
  resolution: vec2f,
  time: f32,
  hdr: f32,
  mouse: vec2f,
  impact: vec2f,
  impactTime: f32,
  warp: f32,
  quality: f32,
  motion: f32,
}
@group(0) @binding(0) var<uniform> scene: Scene;

@vertex fn vertex(@builtin(vertex_index) index: u32) -> @builtin(position) vec4f {
  let p = vec2f(f32((index << 1u) & 2u), f32(index & 2u));
  return vec4f(p * 2.0 - 1.0, 0.0, 1.0);
}

fn h11(n: f32) -> f32 { return fract(sin(n * 127.1) * 43758.5453); }
fn h21(p: vec2f) -> f32 {
  let q = fract(p * vec2f(123.34, 456.21));
  let k = q + vec2f(dot(q, q + vec2f(45.32)));
  return fract(k.x * k.y);
}
fn h22(p: vec2f) -> vec2f {
  let n = h21(p);
  return vec2f(n, h21(p + vec2f(n + 17.7)));
}
fn h31(p: vec3f) -> f32 {
  let q = fract(p * 0.3183099 + vec3f(0.1)) * 17.0;
  return fract(q.x * q.y * q.z * (q.x + q.y + q.z));
}
fn n3(p: vec3f) -> f32 {
  let i = floor(p);
  let k = fract(p);
  let f = k * k * (vec3f(3.0) - 2.0 * k);
  let a = mix(h31(i), h31(i + vec3f(1, 0, 0)), f.x);
  let b = mix(h31(i + vec3f(0, 1, 0)), h31(i + vec3f(1, 1, 0)), f.x);
  let c = mix(h31(i + vec3f(0, 0, 1)), h31(i + vec3f(1, 0, 1)), f.x);
  let d = mix(h31(i + vec3f(0, 1, 1)), h31(i + vec3f(1, 1, 1)), f.x);
  return mix(mix(a, b, f.y), mix(c, d, f.y), f.z);
}
fn fbm(input: vec3f) -> f32 {
  var p = input;
  var amplitude = 0.5;
  var sum = 0.0;
  let octaves = select(5, 4, scene.quality < 0.7);
  for (var i = 0; i < octaves; i++) {
    sum += amplitude * n3(p);
    p = p * 2.03 + vec3f(1.7, 9.2, 3.1);
    amplitude *= 0.5;
  }
  return sum;
}
fn nebula(uv: vec2f, z: f32, t: f32, heat: f32) -> vec3f {
  let p = vec3f(uv * z, t * 0.03);
  let q = vec2f(fbm(p), fbm(p + vec3f(5.2, 1.3, 2.8)));
  let f = fbm(p + 3.0 * vec3f(q, 0));
  let density = smoothstep(0.36, 0.88, f);
  let cold = mix(vec3f(0.04, 0.07, 0.38), vec3f(0, 0.55, 0.75), q.x);
  let warm = mix(vec3f(0.8, 0.1, 0.45), vec3f(1, 0.5, 0.15), q.y);
  var color = mix(cold, warm, smoothstep(0.35, 0.75, q.y + heat * 0.35));
  color *= density * density * 1.8 + 0.025 * f;
  color += pow(max(f - 0.62, 0.0), 2.0) * vec3f(1, 0.85, 0.65) * 9.0 * density;
  color *= 1.0 - 0.5 * smoothstep(0.5, 0.75, q.x) * (1.0 - density);
  return color * (1.0 + heat * 0.7);
}
fn starTemp(k: f32) -> vec3f {
  return mix(mix(vec3f(1, 0.55, 0.3), vec3f(1, 0.95, 0.85), smoothstep(0.0, 0.5, k)),
    vec3f(0.6, 0.75, 1), smoothstep(0.5, 1.0, k));
}
fn stars(uv: vec2f, scale: f32, t: f32, seed: f32) -> vec3f {
  let g = uv * scale;
  let id = floor(g);
  let f = fract(g) - vec2f(0.5);
  var acc = vec3f(0);
  for (var y = -1; y <= 1; y++) {
    for (var x = -1; x <= 1; x++) {
      let offset = vec2f(f32(x), f32(y));
      let cid = id + offset;
      let r = h22(cid + vec2f(seed));
      let present = step(0.8, h21(cid * 1.37 + vec2f(seed)));
      var p = offset + (r - vec2f(0.5)) * 0.7 - f;
      if (scene.warp > 0.0) {
        let radial = normalize(uv - scene.impact + vec2f(0.00001));
        p -= radial * dot(radial, p) * scene.warp * 0.85;
      }
      let d2 = dot(p, p);
      let mag = pow(h21(cid + vec2f(seed * 3.1)), 3.0);
      let twinkle = 0.75 + 0.25 * sin(t * (1.0 + r.x * 3.0) + r.y * 40.0);
      let bright = (0.35 + mag * 1.8) * twinkle;
      let glow = exp(-d2 * 130.0) + 0.12 * exp(-d2 * 14.0);
      let spike = (exp(-abs(p.x) * 14.0) * exp(-p.y * p.y * 1500.0)
        + exp(-abs(p.y) * 14.0) * exp(-p.x * p.x * 1500.0)) * step(0.45, mag) * 0.6;
      acc += present * bright * (glow + spike) * starTemp(h21(cid + vec2f(7.7)));
    }
  }
  return acc;
}
fn shoot(uv: vec2f, t: f32) -> vec3f {
  let period = 6.5;
  let id = floor(t / period);
  let phase = fract(t / period) * period;
  let duration = 0.9;
  if (phase > duration) { return vec3f(0); }
  let start = (vec2f(h11(id + 1.0), h11(id + 2.0)) - vec2f(0.5)) * vec2f(1.2, 0.7);
  var direction = normalize(vec2f(1, -0.5 - 0.4 * h11(id + 4.0)));
  if (h11(id + 5.0) > 0.5) { direction.x = -direction.x; }
  let k = phase / duration;
  let head = start + direction * k * 0.9;
  let tail = head - direction * 0.3 * sin(k * 3.1416);
  let pa = uv - tail;
  let ba = head - tail;
  let hh = clamp(dot(pa, ba) / max(dot(ba, ba), 0.00001), 0.0, 1.0);
  let d = length(pa - ba * hh);
  return vec3f(0.9, 0.95, 1) * exp(-d * d * 9000.0) * sin(k * 3.1416) * (0.2 + hh * 1.4);
}

@fragment fn fragment(@builtin(position) position: vec4f) -> @location(0) vec4f {
  let t = scene.time;
  let point = vec2f(position.x, scene.resolution.y - position.y);
  var uv = (point - 0.5 * scene.resolution) / scene.resolution.y;
  var heat = 0.0;
  var ring = 0.0;
  if (scene.impactTime > 0.0) {
    let dv = uv - scene.impact;
    let d = length(dv);
    let age = t - scene.impactTime;
    let front = (d - age * 0.7) * 16.0;
    ring = exp(-front * front) * exp(-age * 1.2);
    uv += normalize(dv + vec2f(0.00001)) * ring * 0.06;
    heat = exp(-age * 0.7) * exp(-d * 1.5);
  }
  let m = scene.mouse;
  var color = vec3f(0.005, 0.006, 0.015);
  color += nebula(uv + m * 0.03, 1.6, t, heat);
  color += nebula(uv + m * 0.08 + vec2f(7, 3), 3.2, t * 1.3 + 20.0, heat) * 0.3;
  var highlights = stars(uv + m * 0.02, 7.0, t, 1.0) * 0.8;
  highlights += stars(uv + m * 0.05 + vec2f(3.1, 1.7), 13.0, t, 2.0) * 0.9;
  if (scene.quality >= 0.7) { highlights += stars(uv + m * 0.1 + vec2f(8.3, 4.2), 22.0, t, 3.0) * 0.6; }
  if (scene.motion > 0.0) { highlights += shoot(uv, t); }
  color += highlights + ring * vec3f(1, 0.6, 0.3) * 0.3;
  color *= max(0.0, 1.0 - 0.4 * dot(uv, uv));
  let tone = vec3f(1) - exp(-max(color, vec3f(0)) * 1.2);
  if (scene.hdr > 0.0) {
    return vec4f(min(vec3f(4), tone + 1.6 * max(vec3f(0), highlights - vec3f(1))), 1);
  }
  return vec4f(pow(tone, vec3f(1.0 / 2.2)), 1);
}
