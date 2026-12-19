#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform ShaderConfig
{
    vec4 BaseColor;
    vec4 Gradient1;
    vec4 Gradient2;
    vec4 AccentColor;

    float customWidth;
    float time;
    float fillAlpha;
    float outlineAlpha;
    float texAlpha;
    float glowRadius;
    float glowIntensity;
    float glowSoftness;
    float bloomStrength;
    float bloomThreshold;
    float speed;
    float scale;
    float rotateDeg;
    float rotateSpeed;
    float pulse;
    float wave;
    float gradientMix;
    float bloomRadiusMul;
    float edgeGlowStrength;
    float edgeBloomStrength;
    float outlineSoftness;
    float colorBoost;
    float saturationBoost;
    float rainbowSaturation;
    float rainbowLightness;
    float gradientContrast;
    float trannySoftness;

    int mode;
    int useTexture;
    int outline;
    int fill;
    int outlineOnly;
    int glow;
    int innerGlow;
    int bloom;
    int glowStep;
    int animateRotate;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

const int MODE_NORMAL = 0;
const int MODE_RAINBOW = 1;
const int MODE_GRADIENT = 2;
const int MODE_TRANNY = 3;
const int MODE_AURORA = 4;
const int MODE_STAR_NEST = 5;
const int MODE_CHROMA_WARP = 6;
const int MODE_VOLUMETRIC_NEBULA = 7;
const int MODE_VHS_GLITCH = 8;
const int MODE_PLASMA_WAVES = 9;
const int MODE_RGB_CLOUDS = 10;

float saturate(float x) {
    return clamp(x, 0.0, 1.0);
}

vec2 getTexelSize() {
    return 1.0 / vec2(textureSize(Sampler0, 0));
}

vec2 getResolution() {
    return vec2(textureSize(Sampler0, 0));
}

mat2 rot2(float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, s, -s, c);
}

float getFinalRotation() {
    return rotateDeg + (animateRotate == 1 ? time * rotateSpeed : 0.0);
}

vec2 rotateUV(vec2 uv, float deg) {
    float a = radians(deg);
    float s = sin(a);
    float c = cos(a);
    uv -= 0.5;
    uv = mat2(c, -s, s, c) * uv;
    uv += 0.5;
    return uv;
}

vec3 applySaturation(vec3 color, float sat) {
    float luma = dot(color, vec3(0.299, 0.587, 0.114));
    return mix(vec3(luma), color, sat);
}

vec3 boostColor(vec3 color) {
    color *= colorBoost;
    color = applySaturation(color, saturationBoost);
    return min(color, vec3(4.0));
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

float hash3d(vec3 uv) {
    float f = uv.x + uv.y * 37.0 + uv.z * 521.0;
    return fract(cos(f * 3.333) * 100003.9);
}

float mixP(float f0, float f1, float a) {
    return mix(f0, f1, a * a * (3.0 - 2.0 * a));
}

float noise3(vec3 uv) {
    vec3 fr = fract(uv);
    vec3 fl = floor(uv);

    float h000 = hash3d(fl);
    float h100 = hash3d(fl + vec3(1.0, 0.0, 0.0));
    float h010 = hash3d(fl + vec3(0.0, 1.0, 0.0));
    float h110 = hash3d(fl + vec3(1.0, 1.0, 0.0));
    float h001 = hash3d(fl + vec3(0.0, 0.0, 1.0));
    float h101 = hash3d(fl + vec3(1.0, 0.0, 1.0));
    float h011 = hash3d(fl + vec3(0.0, 1.0, 1.0));
    float h111 = hash3d(fl + vec3(1.0, 1.0, 1.0));

    return mixP(
    mixP(mixP(h000, h100, fr.x), mixP(h010, h110, fr.x), fr.y),
    mixP(mixP(h001, h101, fr.x), mixP(h011, h111, fr.x), fr.y),
    fr.z
    );
}

vec3 hslToRgb(float h, float s, float l) {
    float c = (1.0 - abs(2.0 * l - 1.0)) * s;
    float x = c * (1.0 - abs(mod(h * 6.0, 2.0) - 1.0));
    float m = l - c * 0.5;
    vec3 rgb;

    if (h < 1.0 / 6.0) rgb = vec3(c, x, 0.0);
    else if (h < 2.0 / 6.0) rgb = vec3(x, c, 0.0);
    else if (h < 3.0 / 6.0) rgb = vec3(0.0, c, x);
    else if (h < 4.0 / 6.0) rgb = vec3(0.0, x, c);
    else if (h < 5.0 / 6.0) rgb = vec3(x, 0.0, c);
    else rgb = vec3(c, 0.0, x);

    return rgb + vec3(m);
}

vec3 getTrannyColor(float t) {
    float p = fract(t);
    if (p < 0.2) return vec3(0.36, 0.81, 0.98);
    if (p < 0.4) return vec3(0.96, 0.66, 0.72);
    if (p < 0.6) return vec3(1.00, 1.00, 1.00);
    if (p < 0.8) return vec3(0.96, 0.66, 0.72);
    return vec3(0.36, 0.81, 0.98);
}

float pulseFactor() {
    if (pulse <= 0.0) return 1.0;
    return 1.0 + sin(time * speed * 2.0) * pulse * 0.15;
}

float getGradientFactor(vec2 uv) {
    vec2 ruv = rotateUV(uv, getFinalRotation());
    float band = (ruv.y * scale) + (ruv.x * wave);
    band += time * speed;
    band = fract(band);
    band = abs(band * 2.0 - 1.0);
    band = pow(band, max(gradientContrast, 0.001));
    return band;
}

vec3 getRainbowColor(vec2 uv) {
    vec2 ruv = rotateUV(uv, getFinalRotation());
    float hue = fract((ruv.x + ruv.y) * scale + time * speed);
    vec3 rgb = hslToRgb(hue, rainbowSaturation, rainbowLightness);
    return boostColor(rgb);
}

vec3 getGradientColor(vec2 uv) {
    float f = getGradientFactor(uv);
    vec3 grad = mix(Gradient1.rgb, Gradient2.rgb, f);
    grad = mix(BaseColor.rgb, grad, gradientMix);
    return boostColor(grad);
}

vec3 getTrannyFlow(vec2 uv) {
    vec2 ruv = rotateUV(uv, getFinalRotation());
    float band = ruv.y * scale + ruv.x * wave + time * speed;
    vec3 col = getTrannyColor(fract(band));
    col = mix(col, AccentColor.rgb, saturate(trannySoftness * 0.2));
    return boostColor(col);
}

vec3 getAuroraColor(vec2 uv) {
    vec2 ruv = rotateUV(uv, getFinalRotation());
    float t = time * speed * 0.5;
    float n1 = sin((ruv.x * 5.0 + t) + sin(ruv.y * 7.0 - t));
    float n2 = cos((ruv.y * 6.5 - t * 1.2) + sin(ruv.x * 4.5 + t));
    float mask = saturate((n1 + n2) * 0.35 + 0.5);
    vec3 aurora = mix(Gradient1.rgb, Gradient2.rgb, mask);
    aurora = mix(aurora, AccentColor.rgb, saturate(mask * 0.45));
    return boostColor(aurora);
}

vec3 getStarNestColor(vec2 uv) {
    const int iterations = 17;
    const int volsteps = 20;
    const float formuparam = 0.53;
    const float stepsize = 0.1;
    const float tile = 0.85;
    const float brightness = 0.0015;
    const float darkmatter = 0.300;
    const float distfading = 0.730;

    vec2 resolution = getResolution();

    vec2 p = uv - 0.5;
    p.y *= resolution.y / max(resolution.x, 1.0);

    float zoomFactor = 0.800 / max(scale, 0.05);
    vec3 dir = vec3(p * zoomFactor, 1.0);

    float t = time * max(speed, 0.0) * 0.010 + 0.25;
    float a1 = radians(getFinalRotation()) + sin(time * 0.13) * 0.25;
    float a2 = radians(getFinalRotation() * 0.65 + wave * 30.0) + cos(time * 0.17) * 0.15;

    mat2 rot1 = rot2(a1);
    mat2 rotB = rot2(a2);

    dir.xz *= rot1;
    dir.xy *= rotB;

    vec3 from = vec3(1.0, 0.5, 0.5);
    from += vec3(t * 2.0, t, -2.0);
    from.xz *= rot1;
    from.xy *= rotB;

    float s = 0.1;
    float fade = 1.0;
    vec3 v = vec3(0.0);

    for (int r = 0; r < volsteps; r++) {
        vec3 q = from + s * dir * 0.5;
        q = abs(vec3(tile) - mod(q, vec3(tile * 2.0)));

        float pa = 0.0;
        float a = 0.0;

        for (int i = 0; i < iterations; i++) {
            float denom = max(dot(q, q), 0.0001);
            q = abs(q) / denom - formuparam;
            float lenQ = length(q);
            a += abs(lenQ - pa);
            pa = lenQ;
        }

        float dm = max(0.0, darkmatter - a * a * 0.001);
        a *= a * a;

        if (r > 6) fade *= 1.0 - dm;

        v += fade;
        v += vec3(s, s * s, s * s * s * s) * a * brightness * fade;
        fade *= distfading;
        s += stepsize;
    }

    v = mix(vec3(length(v)), v, saturate(0.85 * saturationBoost));

    vec3 raw = v * 0.01 * (0.9 + colorBoost * 0.4);
    float energy = saturate(length(raw) * 14.0);
    float band = saturate(raw.g * 8.0 + raw.b * 14.0);

    vec3 palette = mix(Gradient1.rgb, Gradient2.rgb, band);
    palette = mix(palette, AccentColor.rgb, saturate(raw.b * 24.0));

    vec3 col = mix(BaseColor.rgb * 0.15, palette, energy);
    col += raw * 10.0;

    return boostColor(col);
}

vec3 getChromaWarpColor(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 centered = uv - 0.5;
    float dist = length(centered);
    float anim = time * max(speed, 0.01);

    vec2 warped = uv;

    float tangentPart = tan(anim * max(uv.y, 0.001) * 10.0 + wave);
    tangentPart = clamp(tangentPart, -8.0, 8.0);

    warped.x += sin(anim + uv.y * resolution.y) * tangentPart * sin(uv.y + anim) * 0.007 * max(scale, 0.1);
    warped = clamp(warped, vec2(0.0), vec2(1.0));

    float scan = sin(anim + uv.y * 200.0 + radians(getFinalRotation()));
    float shiftR = scan * dist * 0.07 * max(scale, 0.1);
    float shiftB = scan * dist * 0.05 * max(scale, 0.1);

    vec2 uvR = clamp(warped + vec2(shiftR, 0.0), vec2(0.0), vec2(1.0));
    vec2 uvB = clamp(warped + vec2(shiftB, 0.0), vec2(0.0), vec2(1.0));

    float rr = texture(Sampler0, uvR).r;
    float gg = texture(Sampler0, warped).g;
    float bb = texture(Sampler0, uvB).b;

    vec3 col = vec3(rr, gg, bb) * 1.4;
    vec3 tint = mix(BaseColor.rgb, AccentColor.rgb, saturate(dist * 1.6 + sin(anim + uv.y * 8.0) * 0.15));

    if (dot(col, col) < 0.00001) {
        col = tint;
    } else {
        col = mix(tint, col, 0.75);
    }

    col = mix(col, Gradient2.rgb, saturate(dist * 0.65));
    return boostColor(col);
}

float nebulaDensity(vec3 p) {
    float finalN = noise3(p * 0.06125);
    float other = noise3(p * 0.06125 + vec3(1234.567));
    other -= 0.5;
    finalN -= 0.5;

    float d = abs(finalN * finalN * other);
    d = max(d, 0.0001);

    finalN = 0.1 / d;
    finalN += 0.5;
    return finalN * 0.0001;
}

vec3 getVolumetricNebulaColor(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = uv * 2.0 - 1.0;
    p.x *= resolution.x / max(resolution.y, 1.0);

    vec3 camUp = vec3(0.0, 1.0, 0.0);
    vec3 camLookat = vec3(0.0);

    float mx = radians(getFinalRotation()) + time * max(speed, 0.05) * 0.01;
    float my = sin(time * max(speed, 0.05) * 0.03) * 0.2 + 0.2 + wave * 0.08;

    vec3 camPos = vec3(cos(my) * cos(mx), sin(my), cos(my) * sin(mx)) * 200.2;

    vec3 camVec = normalize(camLookat - camPos);
    vec3 sideNorm = normalize(cross(camUp, camVec));
    vec3 upNorm = cross(camVec, sideNorm);

    vec3 worldFacing = camPos + camVec;
    vec3 worldPix = worldFacing + p.x * sideNorm + p.y * upNorm;
    vec3 relVec = normalize(worldPix - camPos);

    float t = 0.0;
    float inc = 0.02;
    float maxDepth = 70.0;
    float density = 0.0;

    for (int i = 0; i < 37; i++) {
        if (t > maxDepth) break;

        vec3 pos = camPos + relVec * t;
        float temp = nebulaDensity(pos);

        inc = 1.9 + temp * 0.05;
        density += temp * inc;
        t += inc;
    }

    vec3 cold = mix(BaseColor.rgb, Gradient1.rgb, 0.45);
    vec3 hot = mix(Gradient2.rgb, AccentColor.rgb, 0.55);

    float energy = saturate(density * 40.0 * max(scale, 0.1));
    vec3 col = mix(cold * 0.15, hot, energy);
    col += AccentColor.rgb * density * 20.0;
    col += Gradient2.rgb * pow(energy, 2.0) * 1.2;

    return boostColor(sqrt(clamp(col, 0.0, 1.0)));
}

vec3 getVhsGlitchColor(vec2 uv) {
    vec2 resolution = getResolution();
    float anim = time * max(speed, 0.05);

    vec2 warped = uv;
    float band = step(fract(uv.y * 50.0 + anim), 0.5);
    float lineNoise = hash12(vec2(floor(uv.y * resolution.y * 0.25), floor(anim * 30.0)));

    warped.x += (band - 0.5) * 0.005 * max(scale, 0.2);
    warped.x += (lineNoise - 0.5) * 0.009 * smoothstep(0.2, 1.0, abs(sin(anim * 0.7 + uv.y * 30.0)));
    warped = clamp(warped, vec2(0.0), vec2(1.0));

    float dist = length(uv - 0.5);
    float chroma = (0.004 + dist * 0.018) * max(scale, 0.2);

    vec4 tr = texture(Sampler0, clamp(warped + vec2(chroma, 0.0), vec2(0.0), vec2(1.0)));
    vec4 tg = texture(Sampler0, warped);
    vec4 tb = texture(Sampler0, clamp(warped - vec2(chroma * 0.75, 0.0), vec2(0.0), vec2(1.0)));

    vec3 sampled = vec3(tr.r, tg.g, tb.b) * 1.4;

    vec3 tint = mix(BaseColor.rgb, AccentColor.rgb, saturate(dist * 1.6 + sin(anim + uv.y * 8.0) * 0.15));
    if (dot(sampled, sampled) < 0.00001) sampled = tint;
    else sampled = mix(tint, sampled, 0.8);

    float scanline = 0.85 + 0.15 * sin(uv.y * resolution.y * 1.7);
    float grain = hash12(uv * resolution + anim * 20.0);
    float vig = smoothstep(1.2, 0.15, length(uv - 0.5));

    vec3 col = sampled * scanline * (0.88 + grain * 0.18) * (0.65 + vig * 0.55);
    col = pow(max(col * 1.35, vec3(0.0)), vec3(1.15));

    return boostColor(col);
}

vec3 getPlasmaWavesColor(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = (2.0 * uv - 1.0);
    p.x *= resolution.x / max(resolution.y, 1.0);

    p = rotateUV(p * 0.5 + 0.5, getFinalRotation()) * 2.0 - 1.0;

    float anim = time * max(speed, 0.05);

    for (float i = 1.0; i < 10.0; i += 1.0) {
        p.x += 0.6 / i * cos(i * 2.5 * p.y + anim);
        p.y += 0.6 / i * cos(i * 1.5 * p.x + anim);
    }

    float v = 0.1 / max(abs(sin(anim - p.y - p.x)), 0.035);
    v = saturate(v);

    vec3 col = mix(BaseColor.rgb, Gradient1.rgb, saturate(p.x * 0.5 + 0.5));
    col = mix(col, Gradient2.rgb, saturate(p.y * 0.5 + 0.5));
    col = mix(col, AccentColor.rgb, v);

    col += AccentColor.rgb * v * 1.5;
    return boostColor(col);
}

vec3 mod289v3(vec3 x) {
    return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec4 mod289v4(vec4 x) {
    return x - floor(x * (1.0 / 289.0)) * 289.0;
}

vec4 permute4(vec4 x) {
    return mod289v4(((x * 34.0) + 1.0) * x);
}

vec4 taylorInvSqrt4(vec4 r) {
    return 1.79284291400159 - 0.85373472095314 * r;
}

float snoise3(vec3 v) {
    const vec2 C = vec2(1.0 / 6.0, 1.0 / 3.0);
    const vec4 D = vec4(0.0, 0.5, 1.0, 2.0);

    vec3 i = floor(v + dot(v, C.yyy));
    vec3 x0 = v - i + dot(i, C.xxx);

    vec3 g = step(x0.yzx, x0.xyz);
    vec3 l = 1.0 - g;
    vec3 i1 = min(g.xyz, l.zxy);
    vec3 i2 = max(g.xyz, l.zxy);

    vec3 x1 = x0 - i1 + C.xxx;
    vec3 x2 = x0 - i2 + C.yyy;
    vec3 x3 = x0 - D.yyy;

    i = mod289v3(i);

    vec4 p = permute4(
    permute4(
    permute4(i.z + vec4(0.0, i1.z, i2.z, 1.0))
    + i.y + vec4(0.0, i1.y, i2.y, 1.0)
    )
    + i.x + vec4(0.0, i1.x, i2.x, 1.0)
    );

    float n_ = 0.142857142857;
    vec3 ns = n_ * D.wyz - D.xzx;

    vec4 j = p - 49.0 * floor(p * ns.z * ns.z);

    vec4 x_ = floor(j * ns.z);
    vec4 y_ = floor(j - 7.0 * x_);

    vec4 x = x_ * ns.x + ns.yyyy;
    vec4 y = y_ * ns.x + ns.yyyy;
    vec4 h = 1.0 - abs(x) - abs(y);

    vec4 b0 = vec4(x.xy, y.xy);
    vec4 b1 = vec4(x.zw, y.zw);

    vec4 s0 = floor(b0) * 2.0 + 1.0;
    vec4 s1 = floor(b1) * 2.0 + 1.0;
    vec4 sh = -step(h, vec4(0.0));

    vec4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
    vec4 a1 = b1.xzyw + s1.xzyw * sh.zzww;

    vec3 p0 = vec3(a0.xy, h.x);
    vec3 p1 = vec3(a0.zw, h.y);
    vec3 p2 = vec3(a1.xy, h.z);
    vec3 p3 = vec3(a1.zw, h.w);

    vec4 norm = taylorInvSqrt4(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));

    p0 *= norm.x;
    p1 *= norm.y;
    p2 *= norm.z;
    p3 *= norm.w;

    vec4 m = max(0.6 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
    m = m * m;

    return 42.0 * dot(
    m * m,
    vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3))
    );
}

float normNoise(float n) {
    return 0.5 * (n + 1.0);
}

float cloudsField(vec2 uv) {
    float t = time * max(speed, 0.05);

    uv += vec2(t * 0.05, t * 0.01);

    vec2 off1 = vec2(50.0, 33.0);
    vec2 off2 = vec2(0.0, 0.0);
    vec2 off3 = vec2(-300.0, 50.0);
    vec2 off4 = vec2(-100.0, 200.0);
    vec2 off5 = vec2(400.0, -200.0);
    vec2 off6 = vec2(100.0, -1000.0);

    float s = max(scale, 0.1);

    return normNoise(
    snoise3(vec3((uv + off1) * 3.0 * s, t * 0.5)) * 0.8 +
    snoise3(vec3((uv + off2) * 6.0 * s, t * 0.4)) * 0.4 +
    snoise3(vec3((uv + off3) * 12.0 * s, t * 0.1)) * 0.2 +
    snoise3(vec3((uv + off4) * 24.0 * s, t * 0.7)) * 0.1 +
    snoise3(vec3((uv + off5) * 48.0 * s, t * 0.2)) * 0.05 +
    snoise3(vec3((uv + off6) * 96.0 * s, t * 0.3)) * 0.025
    );
}

vec3 getRgbCloudsColor(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = uv;
    p.y *= resolution.y / max(resolution.x, 1.0);

    float t = time * max(speed, 0.05);

    vec2 center = vec2(0.5, 0.5 * resolution.y / max(resolution.x, 1.0));

    vec2 light1 = vec2(
    sin(t * 1.2 + 50.0) * 1.0 + cos(t * 0.4 + 10.0) * 0.6,
    sin(t * 1.2 + 100.0) * 0.8 + cos(t * 0.2 + 20.0) * -0.2
    ) * 0.2 + center;

    vec2 light2 = vec2(
    sin(t + 3.0) * -2.0,
    cos(t + 7.0) * 1.0
    ) * 0.2 + center;

    vec2 light3 = vec2(
    sin(t + 3.0) * 2.0,
    cos(t + 14.0) * -1.0
    ) * 0.2 + center;

    vec3 lightColor1 = mix(BaseColor.rgb, vec3(1.0, 0.3, 0.3), 0.65);
    vec3 lightColor2 = mix(Gradient1.rgb, vec3(0.3, 1.0, 0.3), 0.65);
    vec3 lightColor3 = mix(Gradient2.rgb, vec3(0.3, 0.3, 1.0), 0.65);

    float c = cloudsField(p);

    float d1 = max(distance(p, light1), 0.01);
    float d2 = max(distance(p, light2), 0.01);
    float d3 = max(distance(p, light3), 0.01);

    float cloud1 = 0.7 * (1.0 - 2.5 * d1);
    float cloud2 = 0.7 * (1.0 - 2.5 * d2);
    float cloud3 = 0.7 * (1.0 - 2.5 * d3);

    float l1 = 1.0 / (100.0 * d1);
    float l2 = 1.0 / (100.0 * d2);
    float l3 = 1.0 / (100.0 * d3);

    vec3 col =
    vec3(cloud1 * c) * lightColor1 + l1 * lightColor1 +
    vec3(cloud2 * c) * lightColor2 + l2 * lightColor2 +
    vec3(cloud3 * c) * lightColor3 + l3 * lightColor3;

    col += AccentColor.rgb * c * 0.35;

    return boostColor(col);
}

vec3 getModeColor(vec2 uv) {
    if (mode == MODE_NORMAL) return boostColor(BaseColor.rgb);
    if (mode == MODE_RAINBOW) return getRainbowColor(uv);
    if (mode == MODE_GRADIENT) return getGradientColor(uv);
    if (mode == MODE_TRANNY) return getTrannyFlow(uv);
    if (mode == MODE_AURORA) return getAuroraColor(uv);
    if (mode == MODE_STAR_NEST) return getStarNestColor(uv);
    if (mode == MODE_CHROMA_WARP) return getChromaWarpColor(uv);
    if (mode == MODE_VOLUMETRIC_NEBULA) return getVolumetricNebulaColor(uv);
    if (mode == MODE_VHS_GLITCH) return getVhsGlitchColor(uv);
    if (mode == MODE_PLASMA_WAVES) return getPlasmaWavesColor(uv);
    if (mode == MODE_RGB_CLOUDS) return getRgbCloudsColor(uv);
    return boostColor(BaseColor.rgb);
}

float sampledAlpha(vec2 uv) {
    return texture(Sampler0, uv).a;
}

float radialSample(vec2 uv, vec2 texelSize, float radiusPx, int stepSize, float softnessPow) {
    int r = int(max(radiusPx, 0.0));
    if (r <= 0) return 0.0;

    float accum = 0.0;
    float weightSum = 0.0;

    for (int x = -r; x <= r; x += stepSize) {
        for (int y = -r; y <= r; y += stepSize) {
            if (x == 0 && y == 0) continue;

            vec2 d = vec2(x, y);
            float dist = length(d);
            if (dist > radiusPx) continue;

            float norm = 1.0 - dist / max(radiusPx, 0.0001);
            float w = pow(max(norm, 0.0), softnessPow);
            float a = texture(Sampler0, uv + d * texelSize).a;

            accum += a * w;
            weightSum += w;
        }
    }

    if (weightSum <= 0.0) return 0.0;
    return saturate(accum / weightSum);
}

float computeSoftGlow(vec2 uv, vec2 texelSize, float radiusPx, int stepSize) {
    float base = radialSample(uv, texelSize, radiusPx, stepSize, glowSoftness);
    return saturate(base * glowIntensity);
}

float computeBloomField(vec2 uv, vec2 texelSize, float baseRadiusPx, int stepSize) {
    float radius = max(baseRadiusPx * bloomRadiusMul, 1.0);

    float r1 = max(radius * 1.20, 1.0);
    float r2 = max(radius * 1.90, 1.0);
    float r3 = max(radius * 2.80, 1.0);

    float s1 = radialSample(uv, texelSize, r1, stepSize, max(glowSoftness * 0.80, 0.5));
    float s2 = radialSample(uv, texelSize, r2, stepSize + 1, max(glowSoftness * 1.00, 0.5));
    float s3 = radialSample(uv, texelSize, r3, stepSize + 2, max(glowSoftness * 1.30, 0.5));

    float bloomField = s1 * 0.55 + s2 * 0.30 + s3 * 0.15;
    bloomField = smoothstep(bloomThreshold, 1.0, bloomField);
    return saturate(bloomField);
}

float computeEdgeMask(vec2 uv, vec2 texelSize) {
    float c = sampledAlpha(uv);

    float x = texelSize.x;
    float y = texelSize.y;

    float s1 = sampledAlpha(uv + vec2( x, 0.0));
    float s2 = sampledAlpha(uv + vec2(-x, 0.0));
    float s3 = sampledAlpha(uv + vec2(0.0,  y));
    float s4 = sampledAlpha(uv + vec2(0.0, -y));
    float s5 = sampledAlpha(uv + vec2( x,  y));
    float s6 = sampledAlpha(uv + vec2( x, -y));
    float s7 = sampledAlpha(uv + vec2(-x,  y));
    float s8 = sampledAlpha(uv + vec2(-x, -y));

    float avg = (s1 + s2 + s3 + s4 + s5 + s6 + s7 + s8) / 8.0;
    float edge = abs(c - avg) + max(0.0, avg - c);
    return saturate(pow(edge * 3.2, max(outlineSoftness, 0.05)));
}

float computeOuterEdgeMask(vec2 uv, vec2 texelSize) {
    float center = sampledAlpha(uv);
    if (center > 0.001) return 0.0;

    float x = texelSize.x;
    float y = texelSize.y;

    float maxA = 0.0;
    maxA = max(maxA, sampledAlpha(uv + vec2( x, 0.0)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-x, 0.0)));
    maxA = max(maxA, sampledAlpha(uv + vec2(0.0,  y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(0.0, -y)));
    maxA = max(maxA, sampledAlpha(uv + vec2( x,  y)));
    maxA = max(maxA, sampledAlpha(uv + vec2( x, -y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-x,  y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-x, -y)));

    return saturate(pow(maxA, max(outlineSoftness, 0.05)));
}

vec4 applyFill(vec4 center, vec2 uv) {
    if (fill == 0) return vec4(0.0);

    vec3 modeColor = getModeColor(uv);
    float alphaMul = pulseFactor();

    if (mode == MODE_CHROMA_WARP || mode == MODE_VHS_GLITCH) {
        vec3 rgb = useTexture == 1 ? mix(center.rgb, modeColor, 0.85) : modeColor;
        float a = center.a * (useTexture == 1 ? texAlpha : fillAlpha) * alphaMul;
        return vec4(rgb, a);
    }

    if (useTexture == 1) {
        vec3 rgb = mix(center.rgb, modeColor, saturate(fillAlpha));
        return vec4(rgb, center.a * texAlpha * alphaMul);
    }

    if (outlineOnly == 1) {
        return vec4(boostColor(BaseColor.rgb), center.a * fillAlpha * alphaMul);
    }

    return vec4(modeColor, center.a * fillAlpha * alphaMul);
}

vec4 applyInnerGlow(vec4 center, vec2 uv, vec2 texelSize) {
    vec4 fillCol = applyFill(center, uv);
    float g = computeSoftGlow(uv, texelSize, glowRadius, max(glowStep, 1));
    float edge = computeEdgeMask(uv, texelSize);
    vec3 modeColor = getModeColor(uv);

    float innerMix = saturate(g * 0.35 + edge * edgeGlowStrength * 0.65);
    vec3 rgb = mix(fillCol.rgb, modeColor, innerMix);

    if (bloom == 1) {
        float bloomField = computeBloomField(uv, texelSize, glowRadius, max(glowStep, 1));
        rgb += modeColor * bloomField * bloomStrength * 0.18;
        rgb += modeColor * edge * edgeBloomStrength * 0.16;
    }

    return vec4(min(rgb, vec3(4.0)), fillCol.a);
}

vec4 applyOutline(vec2 uv, vec2 texelSize) {
    if (outline == 0 || customWidth <= 0.0) return vec4(0.0);

    int r = int(ceil(customWidth));

    for (int x = -r; x <= r; x++) {
        for (int y = -r; y <= r; y++) {
            if (x == 0 && y == 0) continue;

            vec2 d = vec2(x, y);
            if (length(d) > customWidth) continue;

            vec4 s = texture(Sampler0, uv + d * texelSize);
            if (s.a > 0.0) {
                float edge = computeOuterEdgeMask(uv, texelSize);
                float a = outlineAlpha * pulseFactor();
                a *= (0.85 + edge * edgeGlowStrength * 0.45);
                return vec4(getModeColor(uv), saturate(a));
            }
        }
    }

    return vec4(0.0);
}

vec4 applyGlow(vec2 uv, vec2 texelSize) {
    if (glow == 0 || glowRadius <= 0.0) return vec4(0.0);

    int stepSize = max(glowStep, 1);

    float glowField = computeSoftGlow(uv, texelSize, glowRadius, stepSize);
    if (glowField <= 0.0) return vec4(0.0);

    float edge = computeOuterEdgeMask(uv, texelSize);
    vec3 modeColor = getModeColor(uv);

    float alpha = outlineAlpha * glowField;
    vec3 rgb = modeColor * (0.65 + glowField * 0.85);

    alpha += outlineAlpha * edge * edgeGlowStrength * 0.20;
    rgb += modeColor * edge * edgeGlowStrength * 0.22;

    if (bloom == 1) {
        float bloomField = computeBloomField(uv, texelSize, glowRadius, stepSize);
        float bloomAmp = bloomField * bloomStrength;
        float edgeBloom = edge * edgeBloomStrength * smoothstep(0.0, 1.0, glowField + bloomField);

        alpha += outlineAlpha * bloomAmp * 0.90;
        rgb += modeColor * bloomAmp * 1.30;

        alpha += outlineAlpha * edgeBloom * 0.55;
        rgb += modeColor * edgeBloom * 0.90;

        float bloomWide = computeBloomField(uv, texelSize, glowRadius * 1.65, stepSize + 1);
        alpha += outlineAlpha * bloomWide * bloomStrength * 0.35;
        rgb += modeColor * bloomWide * bloomStrength * 0.72;
    }

    return vec4(min(rgb, vec3(4.0)), saturate(alpha));
}

void main() {
    vec2 uv = texCoord;
    vec2 texelSize = getTexelSize();
    vec4 center = texture(Sampler0, uv);

    if (center.a > 0.0) {
        vec4 res = (innerGlow == 1 && glow == 1)
        ? applyInnerGlow(center, uv, texelSize)
        : applyFill(center, uv);

        if (res.a <= 0.0) discard;
        fragColor = res;
        return;
    }

    vec4 outlineCol = applyOutline(uv, texelSize);
    vec4 glowCol = applyGlow(uv, texelSize);

    vec4 result = outlineCol;
    result.rgb += glowCol.rgb * glowCol.a;
    result.a = max(outlineCol.a, glowCol.a);

    if (result.a <= 0.001) discard;
    fragColor = result;
}