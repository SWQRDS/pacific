#version 330
#extension GL_ARB_separate_shader_objects : require

// Zio's solid shader, step 1 (MIT): for every pixel, how far sideways (up to Width) the nearest
// pixel of a highlighted entity is, written as red = distance / 255 (255 = none in reach).

uniform sampler2D InSampler;

layout(std140) uniform PatternConfig {
    int shapeMode;
    float fillAlpha;
    float outlineAlpha;
    int quality;
    int glow;
    float time;
    float scale;
    float glowWeight;
    vec4 color1;
    vec4 color2;
    vec4 color3;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    ivec2 coord = ivec2(gl_FragCoord.xy);
    int last = textureSize(InSampler, 0).x - 1;
    int nearest = 255;
    for (int x = 0; x <= quality; x++) {
        if (texelFetch(InSampler, ivec2(clamp(coord.x - x, 0, last), coord.y), 0).a != 0.0
                || texelFetch(InSampler, ivec2(clamp(coord.x + x, 0, last), coord.y), 0).a != 0.0) {
            nearest = x;
            break;
        }
    }
    fragColor = vec4(float(nearest) / 255.0, 0.0, 0.0, 1.0);
}
