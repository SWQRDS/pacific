#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform BoxConfig {
    vec4 color1;
    vec4 color2;
    vec4 lineColor;
    vec4 accentColor;

    float time;
    float speed;
    float scale;
    float lineWidth;
    float glowRadius;
    float glowIntensity;
    float glowSoftness;
    float bloomStrength;
    float bloomThreshold;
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
    float auroraMix;

    int mode;
    int hasOutline;
    int glow;
    int bloom;
    int animateRotate;
    int glowStep;
};

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

const int MODE_NORMAL = 0;
const int MODE_RAINBOW = 1;
const int MODE_GRADIENT = 2;
const int MODE_GRADIENTROLLING = 3;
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

vec2 getResolution() {
    return vec2(textureSize(Sampler0, 0));
}

mat2 rot2(float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, s, -s, c);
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

float finalRotation() {
    return rotateDeg + (animateRotate == 1 ? time * rotateSpeed : 0.0);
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

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

vec3 getAuroraColor(vec2 uv) {
    vec2 ruv = rotateUV(uv, finalRotation());

    float t = time * speed * 0.5;
    float n1 = sin((ruv.x * 5.0 + t) + sin(ruv.y * 7.0 - t));
    float n2 = cos((ruv.y * 6.5 - t * 1.2) + sin(ruv.x * 4.5 + t));
    float mask = saturate((n1 + n2) * 0.35 + 0.5);

    vec3 aurora = mix(color1.rgb, color2.rgb, mask);
    aurora = mix(aurora, accentColor.rgb, auroraMix * mask);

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
    float a1 = radians(finalRotation()) + sin(time * 0.13) * 0.25;
    float a2 = radians(finalRotation() * 0.65 + wave * 30.0) + cos(time * 0.17) * 0.15;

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

    vec3 palette = mix(color1.rgb, color2.rgb, band);
    palette = mix(palette, accentColor.rgb, saturate(raw.b * 24.0));

    vec3 col = mix(color1.rgb * 0.15, palette, energy);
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

    float scan = sin(anim + uv.y * 200.0 + radians(finalRotation()));
    float shiftR = scan * dist * 0.07 * max(scale, 0.1);
    float shiftB = scan * dist * 0.05 * max(scale, 0.1);

    vec3 tint = mix(color1.rgb, accentColor.rgb, saturate(dist * 1.6 + sin(anim + uv.y * 8.0) * 0.15));

    float r = tint.r + shiftR * 1.4;
    float g = mix(color1.g, color2.g, warped.y);
    float b = tint.b + shiftB * 1.4;

    vec3 col = vec3(r, g, b);
    col = mix(col, color2.rgb, saturate(dist * 0.65));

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

    float mx = radians(finalRotation()) + time * max(speed, 0.05) * 0.01;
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

    vec3 cold = mix(color1.rgb, lineColor.rgb, 0.35);
    vec3 hot = mix(color2.rgb, accentColor.rgb, 0.55);

    float energy = saturate(density * 40.0 * max(scale, 0.1));
    vec3 col = mix(cold * 0.15, hot, energy);
    col += accentColor.rgb * density * 20.0;
    col += color2.rgb * pow(energy, 2.0) * 1.2;

    return boostColor(sqrt(clamp(col, 0.0, 1.0)));
}

vec3 getVhsGlitchColor(vec2 uv) {
    vec2 resolution = getResolution();
    float anim = time * max(speed, 0.05);

    float band = step(fract(uv.y * 50.0 + anim), 0.5);
    float lineNoise = hash12(vec2(floor(uv.y * resolution.y * 0.25), floor(anim * 30.0)));

    vec2 warped = uv;
    warped.x += (band - 0.5) * 0.005 * max(scale, 0.2);
    warped.x += (lineNoise - 0.5) * 0.009 * smoothstep(0.2, 1.0, abs(sin(anim * 0.7 + uv.y * 30.0)));
    warped = clamp(warped, vec2(0.0), vec2(1.0));

    float dist = length(uv - 0.5);
    float chroma = (0.004 + dist * 0.018) * max(scale, 0.2);

    vec3 tr = mix(color1.rgb, lineColor.rgb, warped.y + chroma);
    vec3 tg = mix(color1.rgb, color2.rgb, warped.y);
    vec3 tb = mix(color2.rgb, accentColor.rgb, warped.y - chroma);

    vec3 sampled = vec3(tr.r, tg.g, tb.b) * 1.4;

    float scanline = 0.85 + 0.15 * sin(uv.y * resolution.y * 1.7);
    float grain = hash12(uv * resolution + anim * 20.0);
    float vig = smoothstep(1.2, 0.15, length(uv - 0.5));

    vec3 col = sampled * scanline * (0.88 + grain * 0.18) * (0.65 + vig * 0.55);
    col = pow(max(col * 1.35, vec3(0.0)), vec3(1.15));

    return boostColor(col);
}

vec3 getPlasmaWavesColor(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = 2.0 * uv - 1.0;
    p.x *= resolution.x / max(resolution.y, 1.0);

    p *= rot2(radians(finalRotation()));

    float anim = time * max(speed, 0.05);

    for (float i = 1.0; i < 10.0; i += 1.0) {
        p.x += 0.6 / i * cos(i * 2.5 * p.y + anim);
        p.y += 0.6 / i * cos(i * 1.5 * p.x + anim);
    }

    float v = 0.1 / max(abs(sin(anim - p.y - p.x)), 0.035);
    v = saturate(v);

    vec3 col = mix(color1.rgb, color2.rgb, saturate(p.x * 0.5 + 0.5));
    col = mix(col, accentColor.rgb, v);
    col += accentColor.rgb * v * 1.5;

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

    vec3 lightColor1 = mix(color1.rgb, vec3(1.0, 0.3, 0.3), 0.65);
    vec3 lightColor2 = mix(lineColor.rgb, vec3(0.3, 1.0, 0.3), 0.65);
    vec3 lightColor3 = mix(color2.rgb, vec3(0.3, 0.3, 1.0), 0.65);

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

    col += accentColor.rgb * c * 0.35;

    return boostColor(col);
}

vec3 getModeColor(vec2 uv) {
    if (mode == MODE_NORMAL) {
        return boostColor(color1.rgb);
    } else if (mode == MODE_RAINBOW) {
        vec2 ruv = rotateUV(uv, finalRotation());
        float hue = fract((ruv.x + ruv.y) * (scale * 0.5) + (time * speed * 0.2));
        return boostColor(hsv2rgb(vec3(hue, rainbowSaturation, rainbowLightness)));
    } else if (mode == MODE_GRADIENT) {
        float y = pow(uv.y, max(gradientContrast, 0.001));
        return boostColor(mix(color1.rgb, color2.rgb, y * gradientMix));
    } else if (mode == MODE_GRADIENTROLLING) {
        vec2 ruv = rotateUV(uv, finalRotation());
        float w = sin((ruv.x + ruv.y) * (scale * 5.0) + (time * speed * 3.0) + ruv.x * wave) * 0.5 + 0.5;
        w = pow(w, max(gradientContrast, 0.001));
        return boostColor(mix(color1.rgb, color2.rgb, w));
    } else if (mode == MODE_AURORA) {
        return getAuroraColor(uv);
    } else if (mode == MODE_STAR_NEST) {
        return getStarNestColor(uv);
    } else if (mode == MODE_CHROMA_WARP) {
        return getChromaWarpColor(uv);
    } else if (mode == MODE_VOLUMETRIC_NEBULA) {
        return getVolumetricNebulaColor(uv);
    } else if (mode == MODE_VHS_GLITCH) {
        return getVhsGlitchColor(uv);
    } else if (mode == MODE_PLASMA_WAVES) {
        return getPlasmaWavesColor(uv);
    } else if (mode == MODE_RGB_CLOUDS) {
        return getRgbCloudsColor(uv);
    }

    return boostColor(color1.rgb);
}

float sampledAlpha(vec2 uv) {
    return texture(Sampler0, uv).a;
}

float radialSample(vec2 uv, vec2 pixelSize, float radiusPx, int stepSize, float softnessPow) {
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
            float a = texture(Sampler0, uv + d * pixelSize).a;

            accum += a * w;
            weightSum += w;
        }
    }

    if (weightSum <= 0.0) return 0.0;
    return saturate(accum / weightSum);
}

float computeGlowField(vec2 uv, vec2 pixelSize, float radiusPx, int stepSize) {
    return saturate(radialSample(uv, pixelSize, radiusPx, stepSize, glowSoftness) * glowIntensity);
}

float computeBloomField(vec2 uv, vec2 pixelSize, float baseRadiusPx, int stepSize) {
    float radius = max(baseRadiusPx * bloomRadiusMul, 1.0);

    float s1 = radialSample(uv, pixelSize, radius * 1.20, stepSize, max(glowSoftness * 0.8, 0.5));
    float s2 = radialSample(uv, pixelSize, radius * 1.90, stepSize + 1, max(glowSoftness * 1.0, 0.5));
    float s3 = radialSample(uv, pixelSize, radius * 2.80, stepSize + 2, max(glowSoftness * 1.3, 0.5));

    float v = s1 * 0.55 + s2 * 0.30 + s3 * 0.15;
    v = smoothstep(bloomThreshold, 1.0, v);

    return saturate(v);
}

float computeOuterEdgeMask(vec2 uv, vec2 pixelSize) {
    float center = sampledAlpha(uv);
    if (center > 0.001) return 0.0;

    float maxA = 0.0;
    maxA = max(maxA, sampledAlpha(uv + vec2( pixelSize.x, 0.0)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-pixelSize.x, 0.0)));
    maxA = max(maxA, sampledAlpha(uv + vec2(0.0,  pixelSize.y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(0.0, -pixelSize.y)));
    maxA = max(maxA, sampledAlpha(uv + vec2( pixelSize.x,  pixelSize.y)));
    maxA = max(maxA, sampledAlpha(uv + vec2( pixelSize.x, -pixelSize.y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-pixelSize.x,  pixelSize.y)));
    maxA = max(maxA, sampledAlpha(uv + vec2(-pixelSize.x, -pixelSize.y)));

    return saturate(pow(maxA, max(outlineSoftness, 0.05)));
}

float pulseFactor() {
    if (pulse <= 0.0) return 1.0;
    return 1.0 + sin(time * speed * 2.0) * pulse * 0.15;
}

vec4 getFill(vec2 uv) {
    return vec4(getModeColor(uv), color1.a * pulseFactor());
}

void main() {
    vec4 mask = texture(Sampler0, texCoord);
    vec2 pixelSize = 1.0 / vec2(textureSize(Sampler0, 0));

    if (mask.a < 0.001) {
        float edge = computeOuterEdgeMask(texCoord, pixelSize);
        float g = glow == 1 ? computeGlowField(texCoord, pixelSize, glowRadius, max(glowStep, 1)) : 0.0;
        float b = bloom == 1 ? computeBloomField(texCoord, pixelSize, glowRadius, max(glowStep, 1)) : 0.0;

        float alpha = 0.0;
        vec3 rgb = getModeColor(texCoord) * 0.8;

        if (hasOutline == 1) {
            alpha += lineColor.a * edge * edgeGlowStrength * 0.35;
            rgb += lineColor.rgb * edge * edgeGlowStrength * 0.25;
        }

        if (glow == 1) {
            alpha += lineColor.a * g * 0.9;
            rgb += getModeColor(texCoord) * g * 1.1;
        }

        if (bloom == 1) {
            alpha += lineColor.a * b * bloomStrength * 0.9;
            rgb += getModeColor(texCoord) * b * bloomStrength * 1.25;

            float wide = computeBloomField(texCoord, pixelSize, glowRadius * 1.6, max(glowStep + 1, 1));
            alpha += lineColor.a * wide * bloomStrength * 0.3;
            rgb += getModeColor(texCoord) * wide * bloomStrength * 0.6;
        }

        alpha = saturate(alpha);
        if (alpha <= 0.001) discard;

        fragColor = vec4(min(rgb, vec3(4.0)), alpha);
        return;
    }

    vec4 fillCol = getFill(texCoord);

    if (hasOutline == 1) {
        vec2 edgeStep = pixelSize * lineWidth;

        float left  = texture(Sampler0, texCoord + vec2(-edgeStep.x, 0.0)).a;
        float right = texture(Sampler0, texCoord + vec2( edgeStep.x, 0.0)).a;
        float up    = texture(Sampler0, texCoord + vec2(0.0,  edgeStep.y)).a;
        float down  = texture(Sampler0, texCoord + vec2(0.0, -edgeStep.y)).a;

        if (left < 0.1 || right < 0.1 || up < 0.1 || down < 0.1) {
            vec3 outlineRgb = mix(lineColor.rgb, getModeColor(texCoord), 0.35);

            if (bloom == 1) {
                float edgeBoost = computeBloomField(texCoord, pixelSize, glowRadius, max(glowStep, 1));
                outlineRgb += getModeColor(texCoord) * edgeBoost * edgeBloomStrength * 0.35;
            }

            fragColor = vec4(min(outlineRgb, vec3(4.0)), lineColor.a * pulseFactor());
            return;
        }
    }

    fragColor = fillCol;
}