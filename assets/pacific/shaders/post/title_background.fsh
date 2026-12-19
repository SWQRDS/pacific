#version 330
#extension GL_ARB_separate_shader_objects : require


layout(std140) uniform TitleBackgroundConfig {
    float Time;
    float Padding0;
    vec2 Resolution;
    vec4 Padding1;
};

layout(location = 0) out vec4 fragColor;

float iTime;
vec2 iResolution;

vec3 rotateY(vec3 v, float t) {
    float cost = cos(t);
    float sint = sin(t);
    return vec3(v.x * cost + v.z * sint, v.y, -v.x * sint + v.z * cost);
}

float smin(float a, float b, float k) {
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 345.45));
    p += dot(p, p + 34.345);
    return fract(p.x * p.y);
}

float noise3(vec3 p) {
    vec3 i = floor(p);
    vec3 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);

    float n000 = hash21(i.xy + i.z * 19.19);
    float n100 = hash21(i.xy + vec2(1.0, 0.0) + i.z * 19.19);
    float n010 = hash21(i.xy + vec2(0.0, 1.0) + i.z * 19.19);
    float n110 = hash21(i.xy + vec2(1.0, 1.0) + i.z * 19.19);

    float n001 = hash21(i.xy + (i.z + 1.0) * 19.19);
    float n101 = hash21(i.xy + vec2(1.0, 0.0) + (i.z + 1.0) * 19.19);
    float n011 = hash21(i.xy + vec2(0.0, 1.0) + (i.z + 1.0) * 19.19);
    float n111 = hash21(i.xy + vec2(1.0, 1.0) + (i.z + 1.0) * 19.19);

    float nx00 = mix(n000, n100, f.x);
    float nx10 = mix(n010, n110, f.x);
    float nx01 = mix(n001, n101, f.x);
    float nx11 = mix(n011, n111, f.x);

    float nxy0 = mix(nx00, nx10, f.y);
    float nxy1 = mix(nx01, nx11, f.y);

    return mix(nxy0, nxy1, f.z);
}

float noise(vec3 p) {
    vec3 np = normalize(p + 0.0001);
    float a = noise3(vec3(np.xy * 3.0, iTime * 0.08));
    float b = noise3(vec3(np.yz * 3.0 + 10.0, iTime * 0.08 + 4.0));

    a = mix(a, 0.5, abs(np.x));
    b = mix(b, 0.5, abs(np.z));

    float n = a + b - 0.4;
    n = mix(n, 0.5, abs(np.y) / 2.0);

    return n;
}

float map(vec3 p) {
    float d = (-1.0 * length(p) + 3.0) + 1.5 * noise(p);
    d = min(d, (length(p) - 1.5) + 1.5 * noise(p));

    float m = 1.5;
    float s = 0.03;

    d = smin(d, max(abs(p.x) - s, abs(p.y + p.z * 0.2) - 0.07), m);
    d = smin(d, max(abs(p.z) - s, abs(p.x + p.y / 2.0) - 0.07), m);
    d = smin(d, max(abs(p.z - p.y * 0.4) - s, abs(p.x - p.y * 0.2) - 0.07), m);
    d = smin(d, max(abs(p.z * 0.2 - p.y) - s, abs(p.x + p.z) - 0.07), m);
    d = smin(d, max(abs(p.z * -0.2 + p.y) - s, abs(-p.x + p.z) - 0.07), m);

    return d;
}

void main() {
    iTime = Time;
    iResolution = Resolution;

    vec2 fragCoord = gl_FragCoord.xy;
    vec2 uv = fragCoord * 2.0 / iResolution.xy - 1.0;
    uv.x *= iResolution.x / iResolution.y;

    vec3 ray = normalize(vec3(uv.x, uv.y, 1.0));
    vec3 color = vec3(0.0);

    const int rayCount = 48;
    float t = 0.0;

    for (int r = 1; r <= rayCount; r++) {
        vec3 p = vec3(0.0, 0.0, -3.0) + ray * t;

        p = rotateY(p, iTime / 3.0);

        float mask = max(0.0, (1.0 - length(p / 3.0)));
        p = rotateY(p, mask * sin(iTime / 2.0) * 1.2);
        p.y += sin(iTime + p.x) * mask * 0.5;
        p *= 1.1 + (sin(iTime / 2.0) * mask * 0.3);

        float d = map(p);

        if (d < 0.01 || r == rayCount) {
            float iter = float(r) / float(rayCount);
            float ao = (1.0 - iter);
            ao *= ao;
            ao = 1.0 - ao;

            float mask2 = max(0.0, (1.0 - length(p / 2.0)));
            mask2 *= abs(sin(iTime * -1.5 + length(p) + p.x) - 0.2);

            color += 2.0 * vec3(0.1, 1.0, 0.8) * max(0.0, (noise(p) * 4.0 - 2.6)) * mask2;
            color += vec3(0.1, 0.5, 0.6) * ao * 6.0;
            color += vec3(0.27, 0.2, 0.4) * (t / 8.0);

            color *= 2.0;
            color -= 0.15;
            break;
        }

        t += d * 0.5;
    }

    vec2 vuv = fragCoord.xy / iResolution.xy;
    vuv *= 1.0 - vuv.yx;
    float vig = vuv.x * vuv.y * 20.0;
    vig = pow(vig, 0.25);
    color *= vig;

    color.y *= 0.8;
    color.x *= 1.5;

    fragColor = vec4(color, 1.0);
}