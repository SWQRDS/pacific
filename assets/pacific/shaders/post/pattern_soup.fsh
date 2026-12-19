#version 330
#extension GL_ARB_separate_shader_objects : require

// Ported from Phobos Lite's soup post shader. The pattern code below is theirs; the uniforms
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
#define color color1

#define OCTAVES 6



float random(vec2 p) {
    return fract(sin(dot(p.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

float noise(vec2 p) {
    vec2 s = floor(p);

    float a = random(s);
    float b = random(s + vec2(1.0, 0.0));
    float c = random(s + vec2(0.0, 1.0));
    float d = random(s + vec2(1.0, 1.0));

    vec2 f = smoothstep(0.0, 1.0, fract(p));

    float ab = mix(a, b, f.x);
    float cd = mix(c, d, f.x);

    float o = mix(ab, cd, f.y);

    return o;

}

float fractal(vec2 p) {
    float o = 0.0;
    float strength = 0.5;
    vec2 position = p;

    for (int i = 0; i < OCTAVES; i++) {

        o += noise(position) * strength;
        position *= 2.0;
        strength *= 0.5;

    }

    o /= 1.0 - 0.5 * pow(0.5, float(OCTAVES - 1));

    return o;

}

mat2 rotate(float r) {
    return mat2(
        cos(r), -sin(r),
        sin(r), cos(r)
    );
}

vec3 getColor() {
    vec2 uv = texCoord / resolution.xy * 2.0 - 1.0;
    uv.x *= resolution.x / resolution.y;
    uv /= 0.02;
    uv += vec2(4.0);

    float n = fractal((uv + time / 200.0) * 1.0);
    float r = n * 3.1415 * 2.0;

    uv += vec2(0.0, 1.0) * rotate(r);

    float n_0 = fractal((uv + time / 100.0) * 8.0);
    float r_0 = n_0 * 3.1415 * 2.0;

    float n_1 = fractal((uv + vec2(0.0, 0.1) * rotate(r_0) - time / 200.0) * 8.0);
    float r_1 = n_1 * 3.1415 * 2.0;

    uv += vec2(0.0, 0.1) * rotate(r_1);

    float m1 = sin(uv.y * 60.0/* + time / 1.0*/) / 2.0 + 0.5;
    float m2 = sin(uv.y * 5.0/* + time / 2.0*/) / 2.0 + 0.5;
    float m3 = sin(uv.y * 10.0/* + time / 5.0*/) / 2.0 + 0.5;

    return vec3(color.r * m1, color.g * m2, color.b * m3);
}

vec3 pattern() {
    return getColor();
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
