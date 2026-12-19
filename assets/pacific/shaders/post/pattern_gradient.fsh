#version 330
#extension GL_ARB_separate_shader_objects : require

// Ported from Phobos Lite's gradient post shader. The pattern code below is theirs; the uniforms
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
#define oct 5
#define factor 2.0
#define moreGradient (scale * 2.0)
#define alpha2 fillAlpha

float random(vec2 pos) {
    return fract(sin(dot(pos.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

float noise(vec2 pos) {
    vec2 i = floor(pos);
    vec2 f = fract(pos);
    float a = random(i + vec2(0.0, 0.0));
    float b = random(i + vec2(1.0, 0.0));
    float c = random(i + vec2(0.0, 1.0));
    float d = random(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

float fbm(vec2 pos) {
    float v = 0.0;
    float a = 0.5;
    mat2 rot = mat2(cos(0.1), sin(0.5), -sin(0.5), cos(0.5));
    for (int i=0; i < oct; i++) {
        v += a * noise(pos);
        a *= 0.5;
    }
    return v;
}

vec3 getColor(vec4 centerCol) {
    float minrz = min(resolution.x, resolution.y);
    vec2 p = (((vec2(2.0, 2.0) * gl_FragCoord.xy) - resolution.xy) * vec2((moreGradient / min(resolution.x, resolution.y)), (moreGradient / min(resolution.x, resolution.y))));

    float t = 0.0;

    float time2 = 3.0 * time / 2.0;

    vec2 q = vec2(0.0);
    q.x = fbm(p + 0.00);
    q.y = fbm(p + vec2(1.0));

    vec4 temp = vec4(vec3(noise(p + vec2(1.0)), noise(p + factor * q + vec2(1.7, 9.2) + 0.15 * time2), noise(p + factor * q + vec2(8.3, 2.8) + 0.126 * time2)), alpha2);
    return vec3(temp[0], temp[1], temp[2]);
}

vec3 pattern() {
    return getColor(vec4(0.0));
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
