import { fragmentSource } from "./shader.js";

// 与 App 的 LumpPose / LumpSimulation / Palette 是同一套数值，改一边记得改另一边。

const POSES = {
  tired: { flatten: 0.86, restless: 0, blanket: 0, eyeOpen: 0, eyeTilt: -0.1, eyeCurve: 1, slump: 0.55 },
  numb: { flatten: 0.34, restless: 0, blanket: 0, eyeOpen: 0.95, eyeTilt: 0, eyeCurve: 0, slump: 0 },
  hide: { flatten: 0.4, restless: 0, blanket: 1, eyeOpen: 0.85, eyeTilt: -0.12, eyeCurve: 0, slump: 0.1 },
  annoyed: { flatten: 0.22, restless: 1, blanket: 0, eyeOpen: 0.1, eyeTilt: 0.44, eyeCurve: 0, slump: 0.05 },
};

// 墙、地、泥、泥的暗部、被子
const COLORS = {
  tired: [[0xa9b4db, 0x9aa6d3, 0xdce1f5, 0x6a78b4, 0x7f8cc2], [0x141934, 0x1b2144, 0x7f8cc4, 0x3a458a, 0x3b4680]],
  numb: [[0xc6cbc4, 0xb4bbb2, 0xe6e9e2, 0x7f8b80, 0x9aa59a], [0x181b19, 0x212523, 0x8e978f, 0x4a544c, 0x48514a]],
  hide: [[0xa3bba9, 0x94af9b, 0xe4e6cf, 0x5c7a63, 0x4c7560], [0x0f1914, 0x15231b, 0xa3af95, 0x3f5a48, 0x35584a]],
  annoyed: [[0xe2b955, 0xd6aa44, 0xf7e1a2, 0xb87a1c, 0xa87420], [0x231909, 0x2e210c, 0xc2943f, 0x7a4f12, 0x6b4a17]],
};
const COLOR_NAMES = ["wall", "floorColor", "clay", "clayDeep", "blanketColor"];

const linear = (hex) =>
  [16, 8, 0].map((shift) => {
    const c = ((hex >> shift) & 255) / 255;
    return c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4;
  });
const roomColors = (mood, dark) => COLORS[mood][dark ? 1 : 0].flatMap(linear);

const clamp = (x, lo, hi) => Math.min(hi, Math.max(lo, x));
const random = (lo, hi) => lo + Math.random() * (hi - lo);
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const normalize = (a) => {
  const l = Math.hypot(...a) || 1;
  return a.map((x) => x / l);
};

class Spring {
  value = 0;
  velocity = 0;
  step(target, stiffness, damping, dt) {
    const count = Math.max(1, Math.ceil(dt / 0.008));
    const slice = dt / count;
    for (let i = 0; i < count; i++) {
      this.velocity += ((target - this.value) * stiffness - this.velocity * damping) * slice;
      this.value += this.velocity * slice;
    }
  }
}

const FINGER = 0.36;
const RESTING = -0.14;

export class Lump {
  constructor(mood, dark) {
    this.mood = mood;
    this.dark = dark;
    this.pose = { ...POSES[mood] };
    this.colors = roomColors(mood, dark);
    this.layout = { x: 0.5, y: 0.8, span: 4.4 };
    this.shown = null;
    this.guidedBreath = null;
    this.look = null;
    this.reduceMotion = false;
    this.time = 0;
    this.lift = 0;
    this.fall = 0;
    this.squash = new Spring();
    this.breath = new Spring();
    this.gazeX = new Spring();
    this.gazeY = new Spring();
    this.dents = [];
    this.wander = [0, 0];
    this.nextWander = 1.5;
    this.nextBlink = 2.5;
    this.blinkStart = -1;
    this.startledUntil = -1;
  }

  drop() {
    this.lift = 5.2;
    this.fall = 0;
  }

  press(hit) {
    if (this.dents.length >= 3) this.dents.shift();
    this.dents.push({ ...hit, depth: RESTING, pressed: true });
    this.startledUntil = this.time + 0.55;
    if (!this.reduceMotion) this.squash.velocity -= 1.1;
  }

  release() {
    for (const dent of this.dents) dent.pressed = false;
    if (!this.reduceMotion) this.squash.velocity += 0.9;
  }

  gulp() {
    this.startledUntil = this.time + 0.7;
    this.squash.velocity -= this.reduceMotion ? 0.6 : 2.4;
  }

  glanceUp() {
    this.wander = [this.layout.x > 0.55 ? -0.9 : -0.15, 1];
    this.nextWander = this.time + 1.8;
  }

  step(raw) {
    const dt = clamp(raw, 0, 0.1);
    this.time += dt;
    const ease = (rate) => 1 - Math.exp(-dt * rate);

    const target = POSES[this.mood];
    for (const key in target) this.pose[key] += (target[key] - this.pose[key]) * ease(5.5);
    const colors = roomColors(this.mood, this.dark);
    this.colors = this.colors.map((c, i) => c + (colors[i] - c) * ease(4.5));
    this.shown ??= { ...this.layout };
    for (const key in this.layout) this.shown[key] += (this.layout[key] - this.shown[key]) * ease(4.2);

    if (this.lift > 0 || this.fall !== 0) {
      this.fall -= 15 * dt;
      this.lift += this.fall * dt;
      if (this.lift <= 0) {
        // 烂泥不弹跳，摔下来就是一摊
        this.squash.velocity += this.fall * 0.42;
        this.lift = this.fall = 0;
        this.startledUntil = this.time + 0.5;
      }
    }

    this.squash.step(this.dents.some((d) => d.pressed) ? -0.09 : 0, 170, 8.5, dt);
    this.squash.value = clamp(this.squash.value, -0.42, 0.34);
    if (this.guidedBreath !== null) {
      this.breath.step(this.guidedBreath * 1.25, 60, 15, dt);
    } else {
      this.breath.step(this.reduceMotion ? 0 : 0.17 * Math.sin((this.time * 2 * Math.PI) / 5.2), 30, 11, dt);
    }

    for (const dent of this.dents) {
      // 按下去很快，回弹很慢：泥会记住手指一会儿
      dent.depth += ((dent.pressed ? 0.24 : RESTING) - dent.depth) * ease(dent.pressed ? 16 : 0.95);
    }
    this.dents = this.dents.filter((d) => d.pressed || d.depth >= RESTING + 0.02);

    if (this.time > this.nextBlink) {
      this.blinkStart = this.time;
      this.nextBlink = this.time + (this.mood === "numb" ? random(5, 10) : random(2.6, 6.5));
    }
    if (this.time > this.nextWander) {
      const reach = this.mood === "numb" ? 0.1 : 0.7;
      this.wander = [random(-reach, reach), random(-reach, reach) * 0.6];
      this.nextWander = this.time + random(1.8, 4.8);
    }
    const look = this.look ?? (this.reduceMotion ? [0, 0] : this.wander);
    this.gazeX.step(look[0], 90, 17, dt);
    this.gazeY.step(look[1], 90, 17, dt);
  }

  uniforms() {
    const pose = { ...this.pose };
    if (this.time < this.startledUntil) {
      // 睁着的会眯起来，睡着的会掀开一点眼皮
      pose.eyeOpen = pose.eyeCurve > 0.5 ? 0.55 : 0.06;
    } else {
      const elapsed = this.time - this.blinkStart;
      if (this.blinkStart >= 0 && elapsed < 0.22 && !this.reduceMotion) pose.eyeOpen *= Math.abs(elapsed / 0.11 - 1);
    }
    if (this.reduceMotion) pose.restless *= 0.7;
    const values = {
      ...pose,
      anchor: [this.shown.x, this.shown.y],
      span: this.shown.span,
      gaze: [this.gazeX.value, this.gazeY.value],
      time: this.reduceMotion ? 0.7 : this.time % 1000,
      squash: this.squash.value,
      breath: this.breath.value,
      lift: this.lift,
      lean: 0,
      dim: 1,
      cutout: 0,
    };
    COLOR_NAMES.forEach((name, i) => (values[name] = [...this.colors.slice(i * 3, i * 3 + 3), 1]));
    for (let i = 0; i < 3; i++) {
      const dent = this.dents[i];
      values[`dent${i}`] = dent
        ? [...dent.point.map((p, k) => p + dent.normal[k] * (FINGER - dent.depth)), FINGER]
        : [0, 0, 0, 0];
    }
    return values;
  }

  /** 画面上的一点（0…1）有没有落在泥上。镜头与着色器一致，形体用一个椭球近似。 */
  hit(x, y, aspect) {
    const at = this.shown ?? this.layout;
    const px = (x - at.x) * at.span;
    const py = (at.y - y) * at.span * aspect;
    const s = Math.sin(0.2);
    const c = Math.cos(0.2);
    const eye = [0, 11 * s, 11 * c];
    const ray = normalize([px, -11 * s + c * py, -11 * c - s * py]);
    const height = 1.3 + (0.62 - 1.3) * this.pose.flatten;
    const width = 1.16 + (1.62 - 1.16) * this.pose.flatten;
    const cover = 0.12 * this.pose.blanket;
    const radii = [width * 1.18 + cover, height * 0.64 + cover, width * 0.86 + cover];
    const center = [0.03, height * 0.4 + this.lift, 0];
    const o = eye.map((e, i) => (e - center[i]) / radii[i]);
    const d = ray.map((r, i) => r / radii[i]);
    const a = dot(d, d);
    const b = dot(o, d);
    const disc = b * b - a * (dot(o, o) - 1);
    if (disc < 0) return null;
    const t = (-b - Math.sqrt(disc)) / a;
    const point = eye.map((e, i) => e + ray[i] * t);
    if (point[1] < -0.05) return null;
    return { point, normal: normalize(point.map((p, i) => (p - center[i]) / radii[i] ** 2)) };
  }

  gazeToward(x, y, aspect) {
    const at = this.shown ?? this.layout;
    return [clamp((x - at.x) * at.span * 0.6, -1.2, 1.2), clamp((at.y - 0.06 - y) * aspect * at.span * 0.6, -1.2, 1.2)];
  }
}

/** 没有 WebGL2 时返回 null，页面会退回静态图。 */
export function createRenderer(canvas) {
  const gl = canvas.getContext("webgl2", { alpha: false, antialias: false, depth: false, powerPreference: "low-power" });
  if (!gl) return null;

  const compile = (type, source) => {
    const shader = gl.createShader(type);
    gl.shaderSource(shader, source);
    gl.compileShader(shader);
    return shader;
  };
  const program = gl.createProgram();
  gl.attachShader(program, compile(gl.VERTEX_SHADER, `#version 300 es
void main() {
  vec2 corner = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2);
  gl_Position = vec4(corner * 2.0 - 1.0, 0.0, 1.0);
}`));
  const fragment = compile(gl.FRAGMENT_SHADER, fragmentSource);
  gl.attachShader(program, fragment);
  gl.linkProgram(program);
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
    console.error("lump shader:", gl.getShaderInfoLog(fragment) || gl.getProgramInfoLog(program));
    return null;
  }
  gl.useProgram(program);
  gl.bindVertexArray(gl.createVertexArray());

  const locations = {};
  const count = gl.getProgramParameter(program, gl.ACTIVE_UNIFORMS);
  for (let i = 0; i < count; i++) {
    const { name } = gl.getActiveUniform(program, i);
    locations[name.slice(2)] = gl.getUniformLocation(program, name);
  }

  return (values) => {
    gl.viewport(0, 0, canvas.width, canvas.height);
    gl.uniform2f(locations.resolution, canvas.width, canvas.height);
    for (const [name, value] of Object.entries(values)) {
      const location = locations[name];
      if (!location) continue;
      if (typeof value === "number") gl.uniform1f(location, value);
      else gl[`uniform${value.length}fv`](location, value);
    }
    gl.drawArrays(gl.TRIANGLES, 0, 3);
  };
}
