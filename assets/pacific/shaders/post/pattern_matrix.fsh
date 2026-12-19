#version 330
#extension GL_ARB_separate_shader_objects : require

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

#define oneTexel (1.0 / InSize)

float hash(vec2 cell) {
    return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

vec3 pattern() {
    vec2 grid = texCoord * InSize / (13.0 / max(scale, 0.1));
    float column = floor(grid.x);
    float clock = grid.y + time * mix(6.0, 15.0, hash(vec2(column, 1.0)));
    vec2 cell = vec2(column, floor(clock));
    float trail = 1.0 - fract(clock * 0.075 + hash(vec2(column, 2.0)));
    vec2 pixel = floor(fract(vec2(grid.x, clock)) * vec2(5.0, 7.0));
    float dots = step(0.34, hash(cell * 11.0 + pixel));
    float margins = step(fract(grid.x), 0.82) * step(fract(clock), 0.86);
    float ink = dots * margins * pow(trail, 2.0);
    return mix(color2.rgb * 0.10, mix(color2.rgb, color1.rgb, trail * trail), ink);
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
