#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform DefaultConfig
{
    vec4 FillColor;
    vec4 OutlineColor;
    float customWidth;
    int outline;
    int useTexture;
    float texAlpha;
    int outlineOnly;
    float stripesScale;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 getTransColor(float pos) {
    float p = mod(pos, 1.0);
    if (p < 0.2) return vec3(0.36, 0.81, 0.98);
    if (p < 0.4) return vec3(0.96, 0.66, 0.72);
    if (p < 0.6) return vec3(1.00, 1.00, 1.00);
    if (p < 0.8) return vec3(0.96, 0.66, 0.72);
    return vec3(0.36, 0.81, 0.98);
}

void main()
{
    vec4 center = texture(Sampler0, texCoord);
    vec2 texelSize = 1.0 / textureSize(Sampler0, 0);
    float maxAlpha = 0.0;
    int radius = int(customWidth);

    if (outline == 1) {
        for (int x = -radius; x <= radius; x++) {
            for (int y = -radius; y <= radius; y++) {
                if (x == 0 && y == 0) continue;
                maxAlpha = max(maxAlpha, texture(Sampler0, texCoord + vec2(x, y) * texelSize).a);
            }
        }
    }

    float pos = texCoord.y * stripesScale;
    vec3 flagColor = getTransColor(pos);

    if (center.a < 0.1 && maxAlpha > 0.1) {
        fragColor = vec4(flagColor, OutlineColor.a);
    }
    else if (center.a >= 0.1) {
        vec3 baseFillRgb = (outlineOnly == 1) ? FillColor.rgb : flagColor;

        if (useTexture == 1) {
            vec4 texturePart = vec4(center.rgb, center.a * texAlpha);
            vec4 fillPart = vec4(baseFillRgb, center.a * FillColor.a);
            fragColor = vec4(mix(texturePart.rgb, fillPart.rgb, FillColor.a), max(texturePart.a, fillPart.a));
        } else {
            fragColor = vec4(baseFillRgb, center.a * FillColor.a);
        }
    }
    else discard;
}