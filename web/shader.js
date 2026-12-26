// 由 ios/Tools/port_shader.py 从 LumpShader.metal 生成，不要手改。
export const fragmentSource = `#version 300 es
precision highp float;
precision highp int;
uniform vec4 u_wall;
uniform vec4 u_floorColor;
uniform vec4 u_clay;
uniform vec4 u_clayDeep;
uniform vec4 u_blanketColor;
uniform vec4 u_ink;
uniform vec4 u_dent0;
uniform vec4 u_dent1;
uniform vec4 u_dent2;
uniform vec2 u_resolution;
uniform vec2 u_anchor;
uniform vec2 u_gaze;
uniform float u_span;
uniform float u_time;
uniform float u_flatten;
uniform float u_restless;
uniform float u_blanket;
uniform float u_eyeOpen;
uniform float u_eyeTilt;
uniform float u_eyeCurve;
uniform float u_slump;
uniform float u_lean;
uniform float u_squash;
uniform float u_breath;
uniform float u_cutout;
uniform float u_dim;
uniform float u_lift;

float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

float ellipsoid(vec3 p, vec3 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float valueNoise(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n = i.x + i.y * 57.0 + i.z * 113.0;
    vec4 a = fract(sin(vec4(n, n + 1.0, n + 57.0, n + 58.0)) * 43758.5453);
    vec4 b = fract(sin(vec4(n + 113.0, n + 114.0, n + 170.0, n + 171.0)) * 43758.5453);
    vec4 c = mix(a, b, f.z);
    vec2 d = mix(c.xz, c.yw, f.x);
    return mix(d.x, d.y, f.y);
}

struct Form {
    float height;
    float width;
};

Form formOf() {
    Form form;
    form.height = mix(1.30, 0.62, u_flatten) * (1.0 + u_squash + 0.13 * u_breath);
    form.width = mix(1.16, 1.62, u_flatten) * (1.0 - 0.45 * u_squash + 0.06 * u_breath);
    return form;
}
float disc(vec3 p, vec2 radius, float thickness) {
    vec2 q = vec2(length(p.xz / vec2(1.0, radius.y / radius.x)) - (radius.x - thickness), abs(p.y));
    return length(max(q, 0.0)) + min(max(q.x, q.y - thickness), 0.0) - thickness;
}
float bodyDistance(vec3 p, Form form) {
    float h = form.height;
    float w = form.width;
    p.x -= (u_lean * 0.34 + u_slump * 0.10) * max(p.y, 0.0);
    float d = ellipsoid(p - vec3(0.0, h * 0.40, 0.0), vec3(w * 0.92, h * 0.62, w * 0.78));
    float leftR = 0.36 * h + 0.05;
    float rightR = 0.29 * h + 0.05;
    d = smin(d, ellipsoid(p - vec3(-0.72 * w, leftR * 0.82, 0.14), vec3(leftR * 1.45, leftR, 0.52)), 0.52);
    d = smin(d, ellipsoid(p - vec3((0.80 + 0.16 * u_slump) * w, rightR * 0.80, 0.12), vec3(rightR * 1.7, rightR, 0.46)), 0.50);
    float rimT = 0.13 + 0.05 * h;
    d = smin(d, disc(p - vec3(0.04 + 0.10 * u_slump, rimT * 0.80, 0.06), vec2(1.16 * w, 0.92 * w), rimT), 0.36);
    d += 0.030 * sin(2.3 * p.x + 1.1) * sin(3.1 * p.y + 0.7) * sin(2.6 * p.z + 0.3);
    d += 0.012 * sin(5.7 * p.x - 0.6) * sin(4.9 * p.z + 1.9);

    if (u_restless > 0.001) {
        float t = u_time;
        vec3 q = p * 3.7;
        float a = sin(q.x + t * 2.1 + sin(q.y * 1.3 - t)) * sin(q.y * 1.15 - t * 1.7) * sin(q.z + t * 1.3);
        float b = sin(q.x * 2.1 - t * 3.1) * sin(q.y * 2.3 + t * 2.7) * sin(q.z * 1.9 - t * 2.2);
        d -= u_restless * (0.120 * a + 0.034 * b) * smoothstep(0.0, 0.4, p.y);
    }
    return d;
}

float dented(float d, vec3 p, vec4 dent) {
    if (dent.w <= 0.0) { return d; }
    return smax(d, dent.w - length(p - dent.xyz), 0.16);
}
float eyeDistance(vec3 p, Form form) {
    float level = form.height * mix(0.60, 0.54, u_flatten);
    vec2 q = p.xy - vec2((u_lean * 0.34 + u_slump * 0.10) * level, level);
    q -= u_gaze * vec2(0.10, 0.06);
    q.x = abs(q.x) - mix(0.26, 0.32, u_flatten);

    float s = sin(u_eyeTilt);
    float c = cos(u_eyeTilt);
    vec2 e = vec2(c * q.x + s * q.y, c * q.y - s * q.x);
    e.y -= u_eyeCurve * (1.0 - u_eyeOpen) * (e.x * e.x * 3.6 - 0.02);
    vec2 stretch = mix(vec2(0.095, 0.0), vec2(0.0, 0.030), u_eyeOpen);
    e -= clamp(e, -stretch, stretch);
    return length(e) - mix(0.024, 0.056, u_eyeOpen);
}
vec2 sceneDistance(vec3 p, Form form) {
    p.y -= u_lift;
    float body = bodyDistance(p, form);
    float d = body;

    d = dented(d, p, u_dent0);
    d = dented(d, p, u_dent1);
    d = dented(d, p, u_dent2);

    if (p.z > 0.0 && d < 0.30) {
        float eye = eyeDistance(p, form);
        d += 0.045 * (1.0 - smoothstep(-0.02, 0.030, eye));
    }

    vec2 result = vec2(d, 0.0);

    if (u_blanket > 0.002) {
        vec3 q = p;
        q.y -= (1.0 - u_blanket) * 3.4;
        float hug = u_blanket > 0.995 ? d : bodyDistance(q, form);
        float around = atan(q.x, q.z + 0.2);
        float drop = 1.0 - smoothstep(0.0, form.height * 0.95, q.y);
        float seamX = sin(around * 4.6 + 0.4 + 0.25 * sin(q.y * 2.0));
        float seamY = sin(q.y * 4.4 + 0.9 + 0.22 * sin(around * 3.0));
        float puff = sqrt(clamp(abs(seamX * seamY), 0.0, 1.0));
        puff = mix(0.55, puff, smoothstep(0.10, 0.60, length(vec2(q.x, q.z + 0.2))));
        float folds = puff * 0.085 + sin(around * 8.0 + sin(q.y * 2.4) * 1.6) * 0.050 * drop * drop;
        float shell = abs(hug - 0.070 - 0.09 * exp(-max(q.y, 0.0) * 4.0) - folds) - 0.040;
        vec3 slit = q - vec3(0.03, form.height * 0.58, form.width * 0.95);
        slit.y += 0.10 * slit.x * slit.x;
        float opening = ellipsoid(slit, vec3(0.60, form.height * 0.225, 1.0));
        shell = smax(shell, -opening, 0.16);
        shell = max(shell, -(q.y + 0.02));
        shell *= 0.66;
        if (shell < result.x) { result = vec2(shell, 1.0); }
    }
    return result;
}

vec3 normalAt(vec3 p, float eps, Form form) {
    const vec2 k = vec2(1.0, -1.0);
    return normalize(
        k.xyy * sceneDistance(p + k.xyy * eps, form).x +
        k.yyx * sceneDistance(p + k.yyx * eps, form).x +
        k.yxy * sceneDistance(p + k.yxy * eps, form).x +
        k.xxx * sceneDistance(p + k.xxx * eps, form).x
    );
}
float softShadow(vec3 origin, vec3 light, float jitter, Form form) {
    float result = 1.0;
    float t = 0.05 + 0.09 * jitter;
    for (int i = 0; i < 14; i++) {
        float d = sceneDistance(origin + light * t, form).x;
        result = min(result, 0.5 + 0.5 * d / (0.22 * t));
        if (result < 0.0 || t > 4.5) { break; }
        t += clamp(d, 0.07, 0.40) * (0.82 + 0.18 * jitter);
    }
    result = max(result, 0.0);
    return result * result * (3.0 - 2.0 * result);
}

float occlusion(vec3 p, vec3 n, Form form) {
    float sum = 0.0;
    float weight = 1.0;
    for (int i = 1; i <= 4; i++) {
        float reach = 0.085 * float(i);
        float d = min(sceneDistance(p + n * reach, form).x, p.y + n.y * reach);
        sum += (reach - d) * weight;
        weight *= 0.72;
    }
    return clamp(1.0 - 1.5 * sum, 0.0, 1.0);
}

vec3 shade(vec3 p, vec3 view, float material, Form form) {
    const vec3 light = normalize(vec3(-0.78, 0.92, 0.52));
    vec3 n = normalAt(p, 0.004, form);
    vec3 grainAt = p * (material > 0.5 ? 46.0 : 30.0);
    float g = valueNoise(grainAt) - 0.5;
    n = normalize(n + g * (material > 0.5 ? 0.16 : 0.07));

    vec3 base = u_clay.rgb;
    vec3 deep = u_clayDeep.rgb;
    if (material > 0.5) {
        base = u_blanketColor.rgb;
        deep = u_blanketColor.rgb * 0.45;
    }

    float wrap = clamp((dot(n, light) + 0.42) / 1.42, 0.0, 1.0);
    float shadow = softShadow(p + n * 0.03, light, 0.5, form);
    float ao = occlusion(p, n, form);
    float key = wrap * mix(0.30, 1.0, shadow);
    float thin = clamp(sceneDistance(p + light * 0.32, form).x / 0.32 + 0.35, 0.0, 1.0);
    vec3 pigment = mix(deep, base, clamp(key * 0.85 + 0.30 * thin, 0.0, 1.0));

    float sky = 0.5 + 0.5 * n.y;
    vec3 bounce = mix(u_floorColor.rgb, u_wall.rgb, sky);
    vec3 color = pigment * (0.20 + 0.72 * key);
    color += pigment * bounce * 0.38 * ao;
    color *= mix(0.36, 1.0, ao);

    vec3 halfway = normalize(light - view);
    float gloss = material > 0.5 ? 0.0 : pow(max(dot(n, halfway), 0.0), 22.0) * 0.07 * shadow;
    float rim = pow(clamp(1.0 + dot(n, view), 0.0, 1.0), 3.0);
    color += gloss + rim * bounce * 0.22 * ao;

    if (material < 0.5 && p.z > 0.0) {
        float eye = eyeDistance(p - vec3(0.0, u_lift, 0.0), form);
        float mask = 1.0 - smoothstep(-0.012, 0.014, eye);
        color = mix(color, deep * 0.09, mask * 0.94);
    }
    return color;
}

out vec4 fragColor;

vec4 lump() {
    vec2 pixel = vec2(gl_FragCoord.x, u_resolution.y - gl_FragCoord.y);
    float unit = u_span / u_resolution.x;
    vec2 plane = vec2(pixel.x - u_anchor.x * u_resolution.x, u_anchor.y * u_resolution.y - pixel.y) * unit;
    const float distance_ = 11.0;
    const float pitch = 0.20;
    vec3 forward = vec3(0.0, -sin(pitch), -cos(pitch));
    vec3 up = vec3(0.0, cos(pitch), -sin(pitch));
    vec3 eyeAt = -forward * distance_;
    vec3 ray = normalize(forward * distance_ + vec3(1.0, 0.0, 0.0) * plane.x + up * plane.y);

    float vertical = pixel.y / u_resolution.y;
    float horizon = smoothstep(u_anchor.y - 0.30, u_anchor.y + 0.04, vertical);
    vec3 backdrop = mix(u_wall.rgb, u_floorColor.rgb, horizon);

    Form form = formOf();
    float reachRadius = max(form.width * 1.65, form.height * 1.5) + 0.45 + u_blanket * 0.15;
    vec3 center = vec3(0.0, form.height * 0.35 + u_lift, 0.0);

    vec3 color = backdrop;
    float alpha = 0.0;
    vec3 toCenter = eyeAt - center;
    float b = dot(toCenter, ray);
    float c = dot(toCenter, toCenter) - reachRadius * reachRadius;
    float disc = b * b - c;
    bool falling = u_blanket > 0.002 && u_blanket < 0.995;

    float coverage = 0.0;
    vec3 surface = vec3(0.0);
    if (disc > 0.0 || falling) {
        float root = sqrt(max(disc, 0.0));
        float t = falling ? distance_ - 4.0 : max(-b - root, 0.0);
        float far = falling ? distance_ + 4.0 : -b + root;
        float pixelCone = unit * 0.9 / distance_;
        float nearest = 1e4;
        float nearestT = t;
        float material = 0.0;
        bool hit = false;
        for (int i = 0; i < 72; i++) {
            vec2 d = sceneDistance(eyeAt + ray * t, form);
            float ratio = d.x / (t * pixelCone);
            if (ratio < nearest) {
                nearest = ratio;
                nearestT = t;
                material = d.y;
            }
            if (d.x < 0.0012) { hit = true; nearestT = t; material = d.y; break; }
            t += d.x * 0.86;
            if (t > far) { break; }
        }
        vec3 p = eyeAt + ray * nearestT;
        if (p.y > -0.01 && (hit || nearest < 1.0)) {
            coverage = hit ? 1.0 : 1.0 - smoothstep(0.0, 1.0, nearest);
            surface = shade(p, ray, material, form);
        }
    }
    float shade_ = 0.0;
    if (coverage < 1.0 && ray.y < -0.001) {
        float t = -eyeAt.y / ray.y;
        vec3 p = eyeAt + ray * t;
        if (length(p.xz) < 4.6) {
            const vec3 light = normalize(vec3(-0.78, 0.92, 0.52));
            float shadow = 1.0 - softShadow(p + vec3(0.0, 0.01, 0.0), light, hash(pixel), form);
            float contact = 1.0 - smoothstep(-0.05, 0.95, sceneDistance(p + vec3(0.0, 0.03, 0.0), form).x);
            float fade = 1.0 - smoothstep(3.0, 4.6, length(p.xz));
            shade_ = clamp(0.58 * shadow + 0.40 * contact, 0.0, 0.88) * fade;
        }
    }

    vec3 shadowTint = u_clayDeep.rgb * 0.22;
    if (u_cutout > 0.5) {
        vec2 edge = min(pixel / u_resolution, 1.0 - pixel / u_resolution);
        shade_ *= smoothstep(0.0, 0.10, edge.x) * smoothstep(0.0, 0.10, edge.y);
        alpha = mix(shade_, 1.0, coverage);
        color = mix(shadowTint * shade_, surface, coverage);
        return vec4(color, alpha);
    }

    color = mix(backdrop, shadowTint, shade_);
    color = mix(color, surface, coverage);
    color *= u_dim;
    float noise = hash(pixel + fract(u_time) * 17.0) - 0.5;
    color += noise * 0.0045 * (0.4 + color);
    return vec4(color, 1.0);
}


vec3 encode(vec3 c) {
    c = clamp(c, 0.0, 1.0);
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

void main() {
    vec4 c = lump();
    fragColor = vec4(encode(c.rgb), 1.0);
}
`;
