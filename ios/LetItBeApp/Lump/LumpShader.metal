#include <metal_stdlib>
using namespace metal;

// 一坨烂泥：有符号距离场 + 光线步进。
// 世界坐标里 y = 0 是地面，泥躺在原点，镜头略微俯视，像给产品拍棚拍。

struct LumpUniforms {
    float4 wall;
    float4 floorColor;
    float4 clay;
    float4 clayDeep;
    float4 blanketColor;
    float4 ink;
    float4 dent0;
    float4 dent1;
    float4 dent2;
    float2 resolution;
    float2 anchor;
    float2 gaze;
    float span;
    float time;
    float flatten;
    float restless;
    float blanket;
    float eyeOpen;
    float eyeTilt;
    float eyeCurve;
    float slump;
    float lean;
    float squash;
    float breath;
    float cutout;
    float dim;
    float lift;
};

struct VertexOut {
    float4 position [[position]];
};

vertex VertexOut lumpVertex(uint id [[vertex_id]]) {
    float2 corner = float2((id << 1) & 2, id & 2);
    VertexOut out;
    out.position = float4(corner * 2.0 - 1.0, 0.0, 1.0);
    return out;
}

// MARK: - 距离场工具

static float smin(float a, float b, float k) {
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

static float smax(float a, float b, float k) {
    return -smin(-a, -b, k);
}

static float ellipsoid(float3 p, float3 r) {
    float k0 = length(p / r);
    float k1 = length(p / (r * r));
    return k0 * (k0 - 1.0) / max(k1, 1e-4);
}

static float hash(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

static float valueNoise(float3 p) {
    float3 i = floor(p);
    float3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    float n = i.x + i.y * 57.0 + i.z * 113.0;
    float4 a = fract(sin(float4(n, n + 1.0, n + 57.0, n + 58.0)) * 43758.5453);
    float4 b = fract(sin(float4(n + 113.0, n + 114.0, n + 170.0, n + 171.0)) * 43758.5453);
    float4 c = mix(a, b, f.z);
    float2 d = mix(c.xz, c.yw, f.x);
    return mix(d.x, d.y, f.y);
}

// MARK: - 形体

struct Form {
    float height;
    float width;
};

static Form formOf(constant LumpUniforms &u) {
    Form form;
    form.height = mix(1.30, 0.62, u.flatten) * (1.0 + u.squash + 0.13 * u.breath);
    form.width = mix(1.16, 1.62, u.flatten) * (1.0 - 0.45 * u.squash + 0.06 * u.breath);
    return form;
}

/// 圆边的扁饼，两头是圆的，不会像椭球那样收成尖
static float disc(float3 p, float2 radius, float thickness) {
    float2 q = float2(length(p.xz / float2(1.0, radius.y / radius.x)) - (radius.x - thickness), abs(p.y));
    return length(max(q, 0.0)) + min(max(q.x, q.y - thickness), 0.0) - thickness;
}

/// 泥的主体，不含眼睛与手指印。
static float bodyDistance(float3 p, Form form, constant LumpUniforms &u) {
    float h = form.height;
    float w = form.width;

    // 重心偏移：手机往哪边歪，上半截就往哪边塌
    p.x -= (u.lean * 0.34 + u.slump * 0.10) * max(p.y, 0.0);

    // 最宽的地方离地一点，软而重的东西才会这样坐着
    float d = ellipsoid(p - float3(0.0, h * 0.40, 0.0), float3(w * 0.92, h * 0.62, w * 0.78));

    // 两侧摊开的赘肉，左右不对称才像手捏的
    float leftR = 0.36 * h + 0.05;
    float rightR = 0.29 * h + 0.05;
    d = smin(d, ellipsoid(p - float3(-0.72 * w, leftR * 0.82, 0.14), float3(leftR * 1.45, leftR, 0.52)), 0.52);
    d = smin(d, ellipsoid(p - float3((0.80 + 0.16 * u.slump) * w, rightR * 0.80, 0.12), float3(rightR * 1.7, rightR, 0.46)), 0.50);
    // 贴地的一圈
    float rimT = 0.13 + 0.05 * h;
    d = smin(d, disc(p - float3(0.04 + 0.10 * u.slump, rimT * 0.80, 0.06), float2(1.16 * w, 0.92 * w), rimT), 0.36);

    // 手工感的低频起伏
    d += 0.030 * sin(2.3 * p.x + 1.1) * sin(3.1 * p.y + 0.7) * sin(2.6 * p.z + 0.3);
    d += 0.012 * sin(5.7 * p.x - 0.6) * sin(4.9 * p.z + 1.9);

    if (u.restless > 0.001) {
        float t = u.time;
        float3 q = p * 3.7;
        float a = sin(q.x + t * 2.1 + sin(q.y * 1.3 - t)) * sin(q.y * 1.15 - t * 1.7) * sin(q.z + t * 1.3);
        float b = sin(q.x * 2.1 - t * 3.1) * sin(q.y * 2.3 + t * 2.7) * sin(q.z * 1.9 - t * 2.2);
        d -= u.restless * (0.120 * a + 0.034 * b) * smoothstep(0.0, 0.4, p.y);
    }
    return d;
}

static float dented(float d, float3 p, float4 dent) {
    if (dent.w <= 0.0) { return d; }
    return smax(d, dent.w - length(p - dent.xyz), 0.16);
}

/// 正面看过去的眼睛轮廓，返回到最近一只眼睛的二维距离。像用指甲在泥上按出来的。
static float eyeDistance(float3 p, Form form, constant LumpUniforms &u) {
    float level = form.height * mix(0.60, 0.54, u.flatten);
    float2 q = p.xy - float2((u.lean * 0.34 + u.slump * 0.10) * level, level);
    q -= u.gaze * float2(0.10, 0.06);
    q.x = abs(q.x) - mix(0.26, 0.32, u.flatten);

    float s = sin(u.eyeTilt);
    float c = cos(u.eyeTilt);
    float2 e = float2(c * q.x + s * q.y, c * q.y - s * q.x);
    e.y -= u.eyeCurve * (1.0 - u.eyeOpen) * (e.x * e.x * 3.6 - 0.02);

    // 闭着是一道弧，睁开是一粒竖着的豆
    float2 stretch = mix(float2(0.095, 0.0), float2(0.0, 0.030), u.eyeOpen);
    e -= clamp(e, -stretch, stretch);
    return length(e) - mix(0.024, 0.056, u.eyeOpen);
}

/// x: 距离，y: 材质（0 泥，1 被子）
static float2 sceneDistance(float3 p, Form form, constant LumpUniforms &u) {
    p.y -= u.lift;
    float body = bodyDistance(p, form, u);
    float d = body;

    d = dented(d, p, u.dent0);
    d = dented(d, p, u.dent1);
    d = dented(d, p, u.dent2);

    if (p.z > 0.0 && d < 0.30) {
        float eye = eyeDistance(p, form, u);
        d += 0.045 * (1.0 - smoothstep(-0.02, 0.030, eye));
    }

    float2 result = float2(d, 0.0);

    if (u.blanket > 0.002) {
        // 被子从画面上方落下来，落到位时正好裹住
        float3 q = p;
        q.y -= (1.0 - u.blanket) * 3.4;
        float hug = u.blanket > 0.995 ? d : bodyDistance(q, form, u);
        float around = atan2(q.x, q.z + 0.2);
        float drop = 1.0 - smoothstep(0.0, form.height * 0.95, q.y);
        // 绗缝的被面：一格一格鼓起来，下摆再加几道垂褶
        float seamX = sin(around * 4.6 + 0.4 + 0.25 * sin(q.y * 2.0));
        float seamY = sin(q.y * 4.4 + 0.9 + 0.22 * sin(around * 3.0));
        float puff = sqrt(clamp(abs(seamX * seamY), 0.0, 1.0));
        // 缝线在头顶会挤成一点，光线步进会从那里漏过去，所以往顶上渐渐收平
        puff = mix(0.55, puff, smoothstep(0.10, 0.60, length(float2(q.x, q.z + 0.2))));
        float folds = puff * 0.085 + sin(around * 8.0 + sin(q.y * 2.4) * 1.6) * 0.050 * drop * drop;
        float shell = abs(hug - 0.070 - 0.09 * exp(-max(q.y, 0.0) * 4.0) - folds) - 0.040;
        // 正面留一道缝，露出眼睛；下沿压在下巴底下，是裹着的，不是戴着的
        float3 slit = q - float3(0.03, form.height * 0.58, form.width * 0.95);
        slit.y += 0.10 * slit.x * slit.x;
        float opening = ellipsoid(slit, float3(0.60, form.height * 0.225, 1.0));
        shell = smax(shell, -opening, 0.16);
        shell = max(shell, -(q.y + 0.02));
        shell *= 0.66;
        if (shell < result.x) { result = float2(shell, 1.0); }
    }
    return result;
}

// MARK: - 光照

static float3 normalAt(float3 p, float eps, Form form, constant LumpUniforms &u) {
    const float2 k = float2(1.0, -1.0);
    return normalize(
        k.xyy * sceneDistance(p + k.xyy * eps, form, u).x +
        k.yyx * sceneDistance(p + k.yyx * eps, form, u).x +
        k.yxy * sceneDistance(p + k.yxy * eps, form, u).x +
        k.xxx * sceneDistance(p + k.xxx * eps, form, u).x
    );
}

/// jitter 让每个像素的步子错开一点，不然步进的层次会在地上印出一圈圈细纹
static float softShadow(float3 origin, float3 light, float jitter, Form form, constant LumpUniforms &u) {
    float result = 1.0;
    float t = 0.05 + 0.09 * jitter;
    for (int i = 0; i < 14; i++) {
        float d = sceneDistance(origin + light * t, form, u).x;
        result = min(result, 0.5 + 0.5 * d / (0.22 * t));
        if (result < 0.0 || t > 4.5) { break; }
        t += clamp(d, 0.07, 0.40) * (0.82 + 0.18 * jitter);
    }
    result = max(result, 0.0);
    return result * result * (3.0 - 2.0 * result);
}

static float occlusion(float3 p, float3 n, Form form, constant LumpUniforms &u) {
    float sum = 0.0;
    float weight = 1.0;
    for (int i = 1; i <= 4; i++) {
        float reach = 0.085 * float(i);
        float d = min(sceneDistance(p + n * reach, form, u).x, p.y + n.y * reach);
        sum += (reach - d) * weight;
        weight *= 0.72;
    }
    return clamp(1.0 - 1.5 * sum, 0.0, 1.0);
}

static float3 shade(float3 p, float3 view, float material, Form form, constant LumpUniforms &u) {
    const float3 light = normalize(float3(-0.78, 0.92, 0.52));
    float3 n = normalAt(p, 0.004, form, u);

    // 指纹一样细的颗粒，只动法线，不动轮廓
    float3 grainAt = p * (material > 0.5 ? 46.0 : 30.0);
    float g = valueNoise(grainAt) - 0.5;
    n = normalize(n + g * (material > 0.5 ? 0.16 : 0.07));

    float3 base = u.clay.rgb;
    float3 deep = u.clayDeep.rgb;
    if (material > 0.5) {
        base = u.blanketColor.rgb;
        deep = u.blanketColor.rgb * 0.45;
    }

    float wrap = clamp((dot(n, light) + 0.42) / 1.42, 0.0, 1.0);
    float shadow = softShadow(p + n * 0.03, light, 0.5, form, u);
    float ao = occlusion(p, n, form, u);
    float key = wrap * mix(0.30, 1.0, shadow);

    // 光钻进泥里再出来：薄的地方更亮、更浓
    float thin = clamp(sceneDistance(p + light * 0.32, form, u).x / 0.32 + 0.35, 0.0, 1.0);
    float3 pigment = mix(deep, base, clamp(key * 0.85 + 0.30 * thin, 0.0, 1.0));

    float sky = 0.5 + 0.5 * n.y;
    float3 bounce = mix(u.floorColor.rgb, u.wall.rgb, sky);
    float3 color = pigment * (0.20 + 0.72 * key);
    color += pigment * bounce * 0.38 * ao;
    color *= mix(0.36, 1.0, ao);

    float3 halfway = normalize(light - view);
    float gloss = material > 0.5 ? 0.0 : pow(max(dot(n, halfway), 0.0), 22.0) * 0.07 * shadow;
    float rim = pow(clamp(1.0 + dot(n, view), 0.0, 1.0), 3.0);
    color += gloss + rim * bounce * 0.22 * ao;

    if (material < 0.5 && p.z > 0.0) {
        float eye = eyeDistance(p - float3(0.0, u.lift, 0.0), form, u);
        float mask = 1.0 - smoothstep(-0.012, 0.014, eye);
        color = mix(color, deep * 0.09, mask * 0.94);
    }
    return color;
}

// MARK: - 成像

fragment float4 lumpFragment(VertexOut in [[stage_in]], constant LumpUniforms &u [[buffer(0)]]) {
    float2 pixel = in.position.xy;
    float unit = u.span / u.resolution.x;
    float2 plane = float2(pixel.x - u.anchor.x * u.resolution.x, u.anchor.y * u.resolution.y - pixel.y) * unit;

    // 长焦、微俯视
    const float distance_ = 11.0;
    const float pitch = 0.20;
    float3 forward = float3(0.0, -sin(pitch), -cos(pitch));
    float3 up = float3(0.0, cos(pitch), -sin(pitch));
    float3 eyeAt = -forward * distance_;
    float3 ray = normalize(forward * distance_ + float3(1.0, 0.0, 0.0) * plane.x + up * plane.y);

    float vertical = pixel.y / u.resolution.y;
    float horizon = smoothstep(u.anchor.y - 0.30, u.anchor.y + 0.04, vertical);
    float3 backdrop = mix(u.wall.rgb, u.floorColor.rgb, horizon);

    Form form = formOf(u);
    float reachRadius = max(form.width * 1.65, form.height * 1.5) + 0.45 + u.blanket * 0.15;
    float3 center = float3(0.0, form.height * 0.35 + u.lift, 0.0);

    float3 color = backdrop;
    float alpha = 0.0;

    // 包围球之外的像素不用步进
    float3 toCenter = eyeAt - center;
    float b = dot(toCenter, ray);
    float c = dot(toCenter, toCenter) - reachRadius * reachRadius;
    float disc = b * b - c;
    bool falling = u.blanket > 0.002 && u.blanket < 0.995;

    float coverage = 0.0;
    float3 surface = float3(0.0);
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
            float2 d = sceneDistance(eyeAt + ray * t, form, u);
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
        float3 p = eyeAt + ray * nearestT;
        if (p.y > -0.01 && (hit || nearest < 1.0)) {
            coverage = hit ? 1.0 : 1.0 - smoothstep(0.0, 1.0, nearest);
            surface = shade(p, ray, material, form, u);
        }
    }

    // 地面上的影子
    float shade_ = 0.0;
    if (coverage < 1.0 && ray.y < -0.001) {
        float t = -eyeAt.y / ray.y;
        float3 p = eyeAt + ray * t;
        if (length(p.xz) < 4.6) {
            const float3 light = normalize(float3(-0.78, 0.92, 0.52));
            float shadow = 1.0 - softShadow(p + float3(0.0, 0.01, 0.0), light, hash(pixel), form, u);
            float contact = 1.0 - smoothstep(-0.05, 0.95, sceneDistance(p + float3(0.0, 0.03, 0.0), form, u).x);
            float fade = 1.0 - smoothstep(3.0, 4.6, length(p.xz));
            shade_ = clamp(0.58 * shadow + 0.40 * contact, 0.0, 0.88) * fade;
        }
    }

    float3 shadowTint = u.clayDeep.rgb * 0.22;
    if (u.cutout > 0.5) {
        // 抠图的影子到边上要淡干净，不然小组件里会露出图片的直边
        float2 edge = min(pixel / u.resolution, 1.0 - pixel / u.resolution);
        shade_ *= smoothstep(0.0, 0.10, edge.x) * smoothstep(0.0, 0.10, edge.y);
        alpha = mix(shade_, 1.0, coverage);
        color = mix(shadowTint * shade_, surface, coverage);
        return float4(color, alpha);
    }

    color = mix(backdrop, shadowTint, shade_);
    color = mix(color, surface, coverage);
    color *= u.dim;

    // 抖动：大面积渐变不出色带
    float noise = hash(pixel + fract(u.time) * 17.0) - 0.5;
    color += noise * 0.0045 * (0.4 + color);
    return float4(color, 1.0);
}
