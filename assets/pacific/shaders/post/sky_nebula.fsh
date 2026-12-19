#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform SkyConfig {
    vec4 color1;
    vec4 color2;
    vec4 noiseColor1;
    vec4 noiseColor2;

    float time;
    float speed;
    float scale;
    float tilt;

    int cameraSync;
    float cameraYaw;
    float cameraPitch;
    float starDensity;

    float cloudDensity;
    float nebulaSpeed;
    float resolutionX;
    float resolutionY;

    int mode;
    int padding0;
    int padding1;
    int padding2;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

const int SKY_NORMAL = 0;
const int SKY_GRADIENT_RAINBOW = 1;
const int SKY_PULSE = 2;
const int SKY_GRADIENT = 3;
const int SKY_TRANS_SKY = 4;
const int SKY_MATRIX = 5;
const int SKY_SUNSET = 6;
const int SKY_AURORA = 7;
const int SKY_NEBULA = 8;
const int SKY_STAR_NEST = 9;
const int SKY_CHROMA_WARP = 10;
const int SKY_VOLUMETRIC_NEBULA = 11;
const int SKY_VHS_GLITCH = 12;
const int SKY_PLASMA_WAVES = 13;
const int SKY_RGB_CLOUDS = 14;

float saturate(float x) {
    return clamp(x, 0.0, 1.0);
}

vec2 getResolution() {
    return vec2(max(resolutionX, 1.0), max(resolutionY, 1.0));
}

mat2 rot2(float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, s, -s, c);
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

float skyNoise3(vec3 uv) {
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

vec3 boost(vec3 c) {
    return min(c, vec3(4.0));
}

float cameraYawRad() {
    return cameraSync == 1 ? radians(cameraYaw) : 0.0;
}

float cameraPitchRad() {
    return cameraSync == 1 ? radians(cameraPitch) : 0.0;
}

vec2 applyCameraSync(vec2 uv) {
    if (cameraSync == 1) {
        uv.x += cameraYaw / 360.0;
        uv.y -= cameraPitch / 180.0;
    }

    return uv;
}
vec3 getSoftNebula(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = uv - 0.5;
    p.x *= resolution.x / resolution.y;

    float t = time * nebulaSpeed * speed * 0.08;

    p *= rot2(tilt + cameraYawRad() * 0.05);

    float n = 0.0;
    float amp = 0.55;
    float freq = 2.0 * max(scale, 0.1);

    for (int i = 0; i < 5; i++) {
        n += skyNoise3(vec3(p * freq, t + float(i) * 13.37)) * amp;
        freq *= 2.0;
        amp *= 0.52;
    }

    float stars = step(1.0 - starDensity * 0.012, hash12(uv * resolution * 0.25 + floor(time)));
    stars *= smoothstep(0.15, 0.9, hash12(uv * resolution + 77.7));

    float glow = smoothstep(0.15, 1.2, n * cloudDensity * 0.4);
    float center = smoothstep(0.95, 0.1, length(p));

    vec3 col = mix(color1.rgb * 0.08, color2.rgb, glow);
    col = mix(col, noiseColor1.rgb, n * 0.35);
    col += noiseColor2.rgb * center * 0.18;
    col += vec3(stars) * (0.45 + starDensity * 0.15);

    return boost(col);
}

vec3 getStarNest(vec2 uv) {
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
    float a1 = cameraYawRad() * 1.0 + tilt + sin(time * 0.13) * 0.25;
    float a2 = cameraPitchRad() * 0.75 + tilt * 0.65 + cos(time * 0.17) * 0.15;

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

    v = mix(vec3(length(v)), v, 0.85);

    vec3 raw = v * 0.01 * (0.9 + cloudDensity * 0.12);
    float energy = saturate(length(raw) * 14.0);
    float band = saturate(raw.g * 8.0 + raw.b * 14.0);

    vec3 palette = mix(color1.rgb, color2.rgb, band);
    palette = mix(palette, noiseColor2.rgb, saturate(raw.b * 24.0));

    vec3 col = mix(color1.rgb * 0.05, palette, energy);
    col += raw * 10.0;

    return boost(col);
}

float nebulaDensity(vec3 p) {
    float finalN = skyNoise3(p * 0.06125);
    float other = skyNoise3(p * 0.06125 + vec3(1234.567));

    other -= 0.5;
    finalN -= 0.5;

    float d = abs(finalN * finalN * other);
    d = max(d, 0.0001);

    finalN = 0.1 / d;
    finalN += 0.5;

    return finalN * 0.0001;
}

vec3 getVolumetricNebula(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = uv * 2.0 - 1.0;
    p.x *= resolution.x / max(resolution.y, 1.0);

    vec3 camUp = vec3(0.0, 1.0, 0.0);
    vec3 camLookat = vec3(0.0);

    float mx = cameraYawRad() + time * max(speed, 0.05) * 0.01;
    float my = cameraPitchRad() * 0.04 + sin(time * max(speed, 0.05) * 0.03) * 0.2 + 0.2;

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

    float e = saturate(density * 45.0 * max(cloudDensity, 0.1));
    vec3 col = mix(color1.rgb * 0.04, color2.rgb, e);
    col += noiseColor2.rgb * density * 20.0;
    col += vec3(0.01, 0.1, 1.0) * density * 4.0;

    return sqrt(clamp(col, 0.0, 1.0));
}

vec3 getChromaWarpBase(vec2 uv) {
    vec2 localUv = fract(uv);
    vec2 p = localUv - 0.5;
    float d = length(p);
    float t = time * max(speed, 0.05);

    float rings = sin(d * 45.0 * max(scale, 0.1) - t * 4.0);
    float bands = sin((uv.y + uv.x) * 18.0 + t * 2.0);

    vec3 col = mix(color1.rgb, color2.rgb, rings * 0.5 + 0.5);
    col = mix(col, noiseColor2.rgb, bands * 0.5 + 0.5);
    col *= 0.35 + smoothstep(0.8, 0.0, d);

    return col;
}

vec3 getChromaWarp(vec2 uv) {
    vec2 resolution = getResolution();
    float t = time * max(speed, 0.05);

    vec2 warped = uv;
    float tangentPart = tan(t * max(uv.y, 0.001) * 10.0 + tilt);
    tangentPart = clamp(tangentPart, -8.0, 8.0);

    warped.x += sin(t + uv.y * resolution.y) * tangentPart * sin(uv.y + t) * 0.007 * max(scale, 0.1);

    float dist = length(fract(uv) - 0.5);
    float scan = sin(t + uv.y * 200.0 + cameraYawRad());

    float shiftR = scan * dist * 0.07 * max(scale, 0.1);
    float shiftB = scan * dist * 0.05 * max(scale, 0.1);

    vec3 r = getChromaWarpBase(warped + vec2(shiftR, 0.0));
    vec3 g = getChromaWarpBase(warped);
    vec3 b = getChromaWarpBase(warped + vec2(shiftB, 0.0));

    vec3 col = vec3(r.r, g.g, b.b) * 1.4;
    col = mix(col, noiseColor2.rgb, saturate(dist * 0.45));

    return boost(col);
}

vec3 getVhsGlitch(vec2 uv) {
    vec2 resolution = getResolution();
    float t = time * max(speed, 0.05);

    float b = step(fract(uv.y * 50.0 + t), 0.5);
    float lineNoise = hash12(vec2(floor(uv.y * resolution.y * 0.25), floor(t * 30.0)));

    vec2 warped = uv;
    warped.x += (b - 0.5) * 0.005 * max(scale, 0.2);
    warped.x += (lineNoise - 0.5) * 0.012;

    float dist = length(uv - 0.5);
    float chroma = 0.006 + dist * 0.02;

    vec3 r = getSoftNebula(clamp(warped + vec2(chroma, 0.0), vec2(0.0), vec2(1.0)));
    vec3 g = getSoftNebula(clamp(warped, vec2(0.0), vec2(1.0)));
    vec3 bl = getSoftNebula(clamp(warped - vec2(chroma, 0.0), vec2(0.0), vec2(1.0)));

    vec3 col = vec3(r.r, g.g, bl.b);

    float scanline = 0.85 + 0.15 * sin(uv.y * resolution.y * 1.7);
    float grain = hash12(uv * resolution + t * 20.0);
    float vig = smoothstep(1.2, 0.15, length(uv - 0.5));

    col *= scanline * (0.88 + grain * 0.18) * (0.65 + vig * 0.55);
    col = pow(max(col * 1.55, vec3(0.0)), vec3(1.15));

    return boost(col);
}

vec3 getPlasmaWaves(vec2 uv) {
    vec2 resolution = getResolution();
    vec2 p = 2.0 * uv - 1.0;
    p.x *= resolution.x / max(resolution.y, 1.0);

    p *= rot2(tilt + cameraYawRad() * 0.02);

    float t = time * max(speed, 0.05);

    for (float i = 1.0; i < 10.0; i += 1.0) {
        p.x += 0.6 / i * cos(i * 2.5 * p.y + t);
        p.y += 0.6 / i * cos(i * 1.5 * p.x + t);
    }

    float v = 0.1 / max(abs(sin(t - p.y - p.x)), 0.035);
    v = saturate(v);

    vec3 col = mix(color1.rgb, color2.rgb, saturate(p.x * 0.5 + 0.5));
    col = mix(col, noiseColor2.rgb, v);
    col += noiseColor1.rgb * v * 0.75;

    return boost(col);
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

vec3 getRgbClouds(vec2 uv) {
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
    vec3 lightColor2 = mix(noiseColor1.rgb, vec3(0.3, 1.0, 0.3), 0.65);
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

    col += noiseColor2.rgb * c * 0.35;

    return boost(col);
}

// ---- Simple modes (folded in from the small sky_* shaders so Ambience needs one pipeline).

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float tiltedY(vec2 uv) {
    return uv.y * cos(tilt) - uv.x * sin(tilt);
}

vec3 getGradientRainbow(vec2 uv) {
    float hue = fract(tiltedY(uv) * scale + time * speed * 0.2);
    return mix(color1.rgb, hsv2rgb(vec3(hue, 0.8, 1.0)), texCoord.y);
}

vec3 getPulse() {
    return mix(color1.rgb, color2.rgb, (sin(time * speed) + 1.0) * 0.5);
}

vec3 getGradient(vec2 uv) {
    float factor = fract(tiltedY(uv) * scale + time * speed * 0.1);
    return mix(color1.rgb, color2.rgb, abs(factor * 2.0 - 1.0));
}

vec3 getTrans(vec2 uv) {
    float y = fract(uv.y);
    vec3 b = vec3(0.35, 0.81, 0.98);
    vec3 p = vec3(0.96, 0.66, 0.72);
    if (y > 0.2 && y <= 0.4) return p;
    if (y > 0.4 && y <= 0.6) return vec3(1.0);
    if (y > 0.6 && y <= 0.8) return p;
    return b;
}

float rand2(vec2 co) {
    return fract(sin(dot(co, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 getMatrix(vec2 uv) {
    vec2 res = getResolution();
    vec2 grid = uv * vec2(res.x / res.y, 1.0) * max(scale, 0.1) * 40.0;
    float column = floor(grid.x);
    grid.y += time * speed * (2.0 + 6.0 * rand2(vec2(column, 1.0)));
    vec2 cell = floor(grid);
    float glyph = step(0.55, rand2(cell + floor(time * 8.0 * rand2(vec2(column, 3.0)))));
    float trail = fract(-grid.y * 0.05 + rand2(vec2(column, 7.0)));
    trail = pow(trail, 3.0);
    vec3 tint = color1.rgb * 0.2 + vec3(0.1, 1.0, 0.35) * 0.8;
    return tint * glyph * trail + tint * 0.02;
}

vec3 getSunset(vec2 uv) {
    float y = clamp(uv.y, 0.0, 1.0);
    vec3 bottom = mix(vec3(1.0, 0.45, 0.05), color1.rgb, 0.25);
    vec3 middle = vec3(0.95, 0.2, 0.35);
    vec3 top = mix(vec3(0.1, 0.0, 0.3), color2.rgb, 0.25);
    vec3 col = y < 0.45 ? mix(bottom, middle, y / 0.45) : mix(middle, top, (y - 0.45) / 0.55);
    float sun = smoothstep(0.09, 0.07, distance(uv * vec2(getResolution().x / getResolution().y, 1.0),
            vec2(0.5 * getResolution().x / getResolution().y, 0.28)));
    return col + vec3(1.0, 0.8, 0.4) * sun;
}

vec3 getAurora(vec2 uv) {
    vec3 col = mix(vec3(0.0, 0.02, 0.06), color1.rgb * 0.15, uv.y);
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float w = sin(uv.x * max(scale, 0.1) * (4.0 + fi * 2.0) + time * speed * (0.6 + fi * 0.3) + fi * 1.7) * 0.08;
        float band = smoothstep(0.08, 0.0, abs(uv.y - (0.55 + fi * 0.08) - w));
        vec3 tint = mix(vec3(0.0, 1.0, 0.5), color2.rgb, fi / 2.0);
        col += tint * band * (0.6 - fi * 0.15);
    }
    float stars = step(1.0 - starDensity * 0.01, hash12(floor(uv * getResolution() * 0.5)));
    return col + vec3(stars) * 0.6;
}

void main() {
    vec2 baseUv = texCoord;
    vec2 syncUv = applyCameraSync(texCoord);

    vec3 col;

    if (mode == SKY_NORMAL) {
        col = color1.rgb;
    } else if (mode == SKY_GRADIENT_RAINBOW) {
        col = getGradientRainbow(syncUv);
    } else if (mode == SKY_PULSE) {
        col = getPulse();
    } else if (mode == SKY_GRADIENT) {
        col = getGradient(syncUv);
    } else if (mode == SKY_TRANS_SKY) {
        col = getTrans(syncUv);
    } else if (mode == SKY_MATRIX) {
        col = getMatrix(syncUv);
    } else if (mode == SKY_SUNSET) {
        col = getSunset(syncUv);
    } else if (mode == SKY_AURORA) {
        col = getAurora(syncUv);
    } else if (mode == SKY_STAR_NEST) {
        col = getStarNest(baseUv);
    } else if (mode == SKY_CHROMA_WARP) {
        col = getChromaWarp(baseUv);
    } else if (mode == SKY_VOLUMETRIC_NEBULA) {
        col = getVolumetricNebula(baseUv);
    } else if (mode == SKY_VHS_GLITCH) {
        col = getVhsGlitch(baseUv);
    } else if (mode == SKY_PLASMA_WAVES) {
        col = getPlasmaWaves(syncUv);
    } else if (mode == SKY_RGB_CLOUDS) {
        col = getRgbClouds(syncUv);
    } else {
        col = getSoftNebula(syncUv);
    }

    fragColor = vec4(col, 1.0);
}