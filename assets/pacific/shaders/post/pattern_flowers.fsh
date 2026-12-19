#version 330
#extension GL_ARB_separate_shader_objects : require

// Ported from Phobos Lite's flowers post shader. The pattern code below is theirs; the uniforms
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


#define NUM_LAYERS 4.0

float random2d(vec2 coord) {
    return fract(sin(dot(coord.xy, vec2(12.9898, 78.233))) * 43758.5453);
}

float flower(vec2 uv, float size, float a) {
    float c = 0.0;
    vec2 polar = vec2(atan(uv.x, uv.y), length(uv) - size);
    uv = vec2(polar.x / 6.2831 + time * 0.2, polar.y);
    float x = uv.x * a;
    float m = min(fract(x), 1.0 - fract(x));
    c += smoothstep(0.0, 0.1, m * 0.5 + 0.2 - uv.y);
    return c;
}

vec3 Flowerlayout(vec2 uv) {
    vec3 col = vec3(0.0);
    vec2 gv = fract(uv) - 0.5;
    vec2 id = floor(uv);

    for (int y = -1; y <= 1; y++) {
        for (int x = -1; x <= 1; x++) {
            vec2 offs = vec2(x, y);
            float n = random2d(id + offs);
            float size = fract(n * 325.2984);
            float a = clamp(0.1, 8.0, time);
            float star = flower(gv - offs - (vec2(n, fract(n * 10.0)) - 0.5), smoothstep(0.2, 0.1, size) * 0.8, a);
            vec3 color = sin(vec3(0.6, 0.8, 0.2) * fract(n * 6132.6) * 16.2831) * 0.5 + 0.5;
            star *= sin(time * 3.0 + n * 6.2831) + 1.0;
            col += star * size * color;
        }
    }

    return col;
}

vec3 getColor(vec4 centralCol) {
    vec2 uv = (gl_FragCoord.xy * 2.0 - resolution.xy) / resolution.y;
    vec3 col = vec3(0.0);

    for (float i = 0.0; i < 1.0; i += 1.0 / NUM_LAYERS) {
        float t = time * 0.02;
        float depth = fract(i + t);
        float fade = depth * smoothstep(1.0, 0.9, depth);
        float scale = mix(20.0, 0.5, depth);
        col += Flowerlayout(uv * scale + i * 664.4) * fade;
    }

    return col;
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
