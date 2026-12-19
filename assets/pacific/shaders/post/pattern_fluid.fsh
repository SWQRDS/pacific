#version 330
#extension GL_ARB_separate_shader_objects : require

// Ported from Phobos Lite's fluid post shader. The pattern code below is theirs; the uniforms
// and the fill / outline / glow main are shared by every Shaders pattern mode.

uniform sampler2D InSampler;

layout(std140) uniform SamplerInfo {
    vec2 OutSize;
    vec2 InSize;
};

layout(std140) uniform PatternConfig {
    int shapeMode;      // 0 fill, 1 outline, 2 both
    float fillAlpha;
    float outlineAlpha;
    int quality;        // outline width / glow radius in pixels
    int glow;           // 1 = soft glow instead of a solid outline
    float time;
    float scale;
    float unused;
    vec4 color1;
    vec4 color2;
    vec4 color3;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

#define resolution OutSize
#define oneTexel (1.0 / InSize)


vec3 hash33(vec3 p) {
    float n = sin(dot(p, vec3(7, 157, 113)));
    return fract(vec3(2097152, 262144, 32768)*n)*2. - 1.;
}

float tetraNoise(in vec3 p) {
    vec3 i = floor(p + dot(p, vec3(0.333333)));
    p -= i - dot(i, vec3(0.166666));
    vec3 st = step(p.yzx, p);
    vec3 i1 = st, i2 = max(st, 1.0-st.zxy);
    i1 = min(i1, 1.0-i1.zxy);
    vec3 p1 = p - i1 + 0.166666, p2 = p - i2 + 0.333333, p3 = p - 0.5;
    vec4 v = max(0.5 - vec4(dot(p,p), dot(p1,p1), dot(p2,p2), dot(p3,p3)), 0.0);
    vec4 d = vec4(dot(p, hash33(i)), dot(p1, hash33(i + i1)), dot(p2, hash33(i + i2)), dot(p3, hash33(i + 1.)));
    return clamp(dot(d, v*v*v*8.)*1.732 + .5, 0., 1.); // Not sure if clamping is necessary. Might be overkill.
}

float sTri(vec2 p, float radius) {
    radius /= 2.;
    vec2 a = normalize(vec2(1.6,1.));
    return max(
        dot(p, vec2(0,-1)) - radius,
        max(
            dot(p, a) - radius,
            dot(p, a * vec2(-1,1)) - radius
        )
    );
}

vec2 smoothRepeatStart(float x, float size) {
    return vec2(
        mod(x - size / 2., size),
        mod(x, size)
    );
}

float smoothRepeatEnd(float a, float b, float x, float size) {
    return mix(a, b,
               smoothstep(
                   0., 1.,
                   sin((x / size) * 3.14159265359 * 2. - 3.14159265359 * .5) * .5 + .5
               )
    );
}

vec3 createColor() {
    vec2 uv = (-resolution.xy + 2. * texCoord.xy) / resolution.y;
    uv /= 0.0005;
    uv *= 1.8;
    float repeatSize = 4.;
    float x = uv.x - mod(time, repeatSize / 2.);
    float y = uv.y;
    vec2 ab = vec2(1., 1.);
    float noise = 0.;
    float noiseA = 0.;
    float noiseB = 0.;
    ab = smoothRepeatStart(x, repeatSize);
    noiseA = tetraNoise(16. + vec3(vec2(ab.x, uv.y) * 1.2, 0)) * .5;
    noiseB = tetraNoise(16. + vec3(vec2(ab.y, uv.y) * 1.2, 0)) * .5;
    noise = smoothRepeatEnd(noiseA, noiseB, x, repeatSize);
    ab = smoothRepeatStart(y, repeatSize / 2.);
    noiseA = tetraNoise(vec3(vec2(uv.x, ab.x) * .5, 0)) * 2.;
    noiseB = tetraNoise(vec3(vec2(uv.x, ab.y) * .5, 0)) * 2.;
    noise *= smoothRepeatEnd(noiseA, noiseB, y, repeatSize / 2.);
    ab = smoothRepeatStart(x, repeatSize);
    noiseA = tetraNoise(9. + vec3(vec2(ab.x, uv.y) * .05, 0)) * 5.;
    noiseB = tetraNoise(9. + vec3(vec2(ab.y, uv.y) * .05, 0)) * 5.;
    noise *= smoothRepeatEnd(noiseA, noiseB, x, repeatSize);
    noise *= .75;
    noise = mix(noise, dot(uv, vec2(-.66, 1.) * .4), .6);
    float spacing = 1. / 20.;
    float lines = mod(noise, spacing) / spacing;
    lines = min(lines * 2., 1.) - max(lines * 2. - 1., 0.);
    lines /= fwidth(noise / spacing);
    float d = sTri(uv + vec2(0, .1), .3);
    lines = 1. - lines;
    return vec3(lines);
}

vec3 pattern() {
    return createColor();
}

void main() {
    vec4 center = texture(InSampler, texCoord);

    if (center.a > 0.0) {
        if (shapeMode == 1) discard;
        fragColor = vec4(pattern(), fillAlpha);
        return;
    }
    if (shapeMode == 0) discard;

    // Phobos outline: solid within Width pixels of the silhouette, or an exponential glow.
    float glowAlpha = 0.0;
    for (int x = -quality; x <= quality; x++) {
        for (int y = -quality; y <= quality; y++) {
            vec2 offset = vec2(x, y);
            if (texture(InSampler, texCoord + offset * oneTexel).a == 0.0) continue;
            if (glow == 0) {
                fragColor = vec4(pattern(), outlineAlpha);
                return;
            }
            glowAlpha += exp(-length(offset) * 0.2) * 0.01 * outlineAlpha;
        }
    }
    if (glowAlpha <= 0.0) discard;
    fragColor = vec4(pattern(), min(glowAlpha, 1.0));
}
