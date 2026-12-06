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
  flyby: vec4f,
  sector: vec4f,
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

// Integrate a true depth slice only inside the cloud. Lower tiers use the base nebula.
fn cloudVolume(uv: vec2f, tint: vec3f) -> vec3f {
  let r2 = dot(uv, uv);
  if (r2 >= 1.0 || scene.quality < 0.84) { return vec3f(0); }
  let depth = sqrt(1.0 - r2);
  let count = select(14, 32, scene.quality >= 0.99);
  let stride = 2.0 * depth / f32(count);
  var throughput = 1.0;
  var light = vec3f(0);
  for (var i = 0; i < count; i++) {
    let z = -depth + (f32(i) + 0.5) * stride;
    let p = vec3f(uv * 3.4, z * 3.4 + scene.sector.y * 27.0);
    let density = smoothstep(0.46, 0.8, n3(p) * 0.66 + n3(p * 2.1 + vec3f(scene.time * 0.02)) * 0.34);
    let alpha = 1.0 - exp(-density * stride * 2.2);
    light += tint * alpha * throughput * (0.52 + 0.48 * abs(z));
    throughput *= 1.0 - alpha;
    if (throughput < 0.04) { break; }
  }
  return light;
}

fn starBody(uv: vec2f, tint: vec3f) -> vec3f {
  let r = length(uv);
  let core = 1.0 - smoothstep(0.34, 0.48, r);
  let corona = exp(-r * 4.0) * 0.62;
  let rays = exp(-r * 1.65) * pow(abs(cos(atan2(uv.y, uv.x) * 3.0)), 16.0) * 0.19;
  return tint * (corona + rays) + mix(tint, vec3f(1), 0.66) * core * 2.3;
}

fn world(uv: vec2f, kind: u32, tint: vec3f) -> vec4f {
  let r2 = dot(uv, uv);
  if (r2 > 1.045) { return vec4f(0); }
  let z = sqrt(max(0.0, 1.0 - r2));
  let normal = vec3f(uv, z);
  let n = fbm(normal * vec3f(3.8, 6.2, 3.8) + vec3f(scene.sector.y * 11.0));
  let day = smoothstep(-0.2, 0.75, dot(normal, normalize(vec3f(-0.8, 0.42, 0.63))));
  var surface = mix(tint * 0.34, tint * 1.05, smoothstep(0.22, 0.72, n));
  if (kind == 6u) {
    surface = mix(vec3f(0.026, 0.16, 0.39), vec3f(0.22, 0.45, 0.29), smoothstep(0.43, 0.52, n));
    surface = mix(surface, vec3f(0.82, 0.91, 1.0), smoothstep(0.54, 0.78, n3(normal * 9.0 + vec3f(scene.time * 0.018))));
  }
  if (kind == 7u) {
    let bands = 0.5 + 0.5 * sin(uv.y * 39.0 + n * 8.0);
    surface = mix(tint * 0.48, tint + vec3f(0.22, 0.15, 0.12), bands);
  }
  let rim = pow(max(0.0, 1.0 - z), 3.0) * day * select(0.13, 0.46, kind == 6u);
  let cover = 1.0 - smoothstep(0.965, 1.04, r2);
  return vec4f(surface * (0.055 + day * 0.9) + tint * rim, cover);
}

fn orbitalRing(p: vec2f, tint: vec3f, inner: f32, outer: f32) -> vec3f {
  let axis = vec2f(cos(scene.sector.z), sin(scene.sector.z));
  let q = vec2f(dot(p, axis), dot(p, vec2f(-axis.y, axis.x)));
  let radius = length(q * vec2f(1.0, 3.5));
  let annulus = smoothstep(inner - 0.05, inner, radius) * (1.0 - smoothstep(outer - 0.1, outer, radius));
  let structure = 0.66 + 0.28 * sin(radius * 42.0) + 0.06 * sin(radius * 115.0);
  return tint * annulus * structure * (0.86 + q.x * 0.24);
}

fn flyby(uv: vec2f, sky: vec3f) -> vec4f {
  let kind = u32(scene.sector.x);
  if (kind == 0u) { return vec4f(sky, 0.0); }
  let p = (uv - scene.flyby.xy) / max(0.002, scene.flyby.z);
  let radius = length(p);
  let t = scene.time;
  let tint = starTemp(scene.sector.y);
  let fade = scene.flyby.w;
  var color = sky;
  var emissive = 0.0;
  switch(kind) {
    case 1u: {
      color += stars(uv * 1.6, 15.0, t, 12.0) * 0.22;
    }
    case 2u: {
      let vapor = nebula(p * 0.69 + vec2f(scene.sector.y * 3.0), 2.5, t, 0.0);
      color += vapor * exp(-dot(p, p) * 0.48) * 1.25;
      color += cloudVolume(p * 0.63, mix(tint, vec3f(0.74, 0.19, 0.58), 0.53));
    }
    case 3u: {
      if (radius < 2.4) { color += stars(p, 11.0, t, 16.0) * exp(-radius * radius * 0.66) * tint * 0.47; }
    }
    case 4u: {
      if (radius < 4.0) {
        let angle = 0.3 + t * 0.04;
        let offset = vec2f(cos(angle), sin(angle)) * 0.79;
        color += starBody((p + offset) * 1.15, vec3f(1, 0.55, 0.21));
        color += starBody((p - offset) * 1.52, vec3f(0.5, 0.69, 1));
        emissive = max(0.0, max(color.r, color.b) - 1.0) * 0.52;
      }
    }
    case 5u, 6u, 7u: {
      if (kind == 7u && radius < 2.4) { color += orbitalRing(p, vec3f(0.75, 0.54, 0.30), 1.21, 2.22); }
      let body = world(p, kind, tint);
      color = mix(color, body.rgb, body.a);
      if (kind == 7u && p.y < 0.03 && radius < 2.4) {
        color += orbitalRing(p, vec3f(0.62, 0.45, 0.26), 1.22, 2.20) * (1.0 - smoothstep(-0.10, 0.03, p.y));
      }
    }
    case 8u: {
      if (radius < 2.7) {
        let photon = exp(-pow(abs(radius - 0.62) * 32.0, 2.0));
        let disk = orbitalRing(p, vec3f(1, 0.36, 0.11), 0.67, 2.37);
        color = mix(color, vec3f(0.001, 0.001, 0.003), 1.0 - smoothstep(0.48, 0.65, radius));
        color += disk * (0.85 + p.x * 0.33) + vec3f(1, 0.59, 0.29) * photon * 1.65;
        emissive = photon * 0.82;
      }
    }
    case 9u: {
      if (radius < 3.0) {
        let angle = (scene.time * 1.35) * scene.motion + scene.sector.z;
        let beam = vec2f(cos(angle), sin(angle));
        let axis = dot(p, beam);
        let width = abs(dot(p, vec2f(-beam.y, beam.x)));
        let jet = exp(-width * 16.0 - abs(axis) * 1.45);
        color += starBody(p * 3.4, vec3f(0.50, 0.73, 1)) + vec3f(0.28, 0.56, 1.0) * jet;
        emissive = jet * 0.35;
      }
    }
    case 10u: {
      if (radius < 2.2) {
        let knots = fbm(vec3f(p * 3.8, scene.sector.y * 3.0));
        let shell = exp(-abs(radius - 0.89 - knots * 0.31) * 8.5) * knots;
        color += mix(vec3f(0.24, 0.26, 1), vec3f(1, 0.27, 0.38), knots) * shell * 1.5;
        color += cloudVolume(p * 0.72, vec3f(0.63, 0.24, 0.51)) * 0.68;
      }
    }
    case 11u: {
      let ellipse = vec2f(p.x + p.y * 0.43, p.y * 1.8);
      let r = length(ellipse);
      if (r < 2.7) {
        let theta = atan2(ellipse.y, ellipse.x);
        let arms = pow(max(0.0, sin(theta * 2.0 - log(max(0.05, r)) * 4.5)), 2.8);
        let core = exp(-r * 5.2);
        color += vec3f(0.45, 0.57, 1.0) * arms * exp(-r * 1.65) + vec3f(1, 0.72, 0.42) * core * 0.83;
      }
    }
    case 12u: {
      let direction = normalize(vec2f(-1.0, -0.21 + scene.sector.z * 0.2));
      let axis = dot(p, direction);
      let cross = abs(dot(p, vec2f(-direction.y, direction.x)));
      let tail = exp(-max(0.0, axis) * 1.95 - cross * 9.0 / (1.0 + max(0.0, axis)))
        * smoothstep(-0.10, 0.40, axis);
      color += vec3f(0.45, 0.74, 1) * tail + starBody(p * 4.8, vec3f(0.46, 0.84, 1)) * 0.65;
    }
    default: {}
  }
  return vec4f(mix(sky, color, fade), emissive * fade);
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
  if (u32(scene.sector.x) == 8u && scene.quality >= 0.84) {
    let delta = uv - scene.flyby.xy;
    let r = length(delta) / max(0.001, scene.flyby.z);
    let bend = 0.18 / (r * r + 0.38) * scene.flyby.w;
    uv += delta * bend;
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
  let view = flyby(uv, color);
  let tone = vec3f(1) - exp(-max(view.rgb, vec3f(0)) * 1.2);
  if (scene.hdr > 0.0) {
    return vec4f(min(vec3f(4), tone + 1.6 * max(vec3f(0), highlights - vec3f(1)) + vec3f(view.a)), 1);
  }
  return vec4f(pow(tone, vec3f(1.0 / 2.2)), 1);
}
