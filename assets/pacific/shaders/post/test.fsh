#version 330
#extension GL_ARB_separate_shader_objects : require

#define TWO_PI 6.28318530718

uniform sampler2D Sampler0;

layout(std140) uniform DefaultConfig
{
    vec4 FillColor;
    vec4 OutlineColor;
    float customWidth;
    int outline;
    int useTexture;
    float texAlpha;
    int glow;
    float glowRadius;

    int glowSampleStep;
    float glowIntensityScale;
    int innerGlow;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec4 selectBestOpaqueColor(inout vec4 bestOpaqueColor, vec4 texel) {
    if (texel.a > 0.0) {
        bestOpaqueColor = texel;
    }
    return texel;
}

float computeGlowIntensity(inout vec4 bestOpaqueColor, vec2 texelSize) {
    int thickness = int(max(glowRadius, 0.0));
    if (thickness <= 0) return 0.0;

    int stepSize = max(glowSampleStep, 1);
    int radius = stepSize * thickness;

    vec2 neighborOffsets[8] = vec2[](
    vec2(radius, 0),
    vec2(-radius, 0),
    vec2(0, radius),
    vec2(0, -radius),
    vec2(radius, -radius),
    vec2(-radius, radius),
    vec2(radius, radius),
    vec2(-radius, -radius)
    );

    float accumulatedGlow = 0.0;

    for (int i = 0; i < 8; i++) {
        vec4 texel = texture(Sampler0, texCoord + texelSize * neighborOffsets[i]);
        accumulatedGlow += sign(selectBestOpaqueColor(bestOpaqueColor, texel).a);
    }

    float glowContributionWeight = float((thickness * thickness) + thickness) * 4.0;

    for (int x = -radius; x <= radius; x += stepSize) {
        for (int y = -radius; y <= radius; y += stepSize) {
            if (x == 0 && y == 0) continue;

            if ((abs(x) == radius && abs(y) == radius) ||
            (abs(x) == radius && y == 0) ||
            (abs(y) == radius && x == 0)) {
                continue;
            }

            vec4 texel = texture(Sampler0, texCoord + texelSize * vec2(x, y));
            accumulatedGlow += sign(selectBestOpaqueColor(bestOpaqueColor, texel).a);
        }
    }

    float scaledGlowIntensity = clamp(accumulatedGlow / glowContributionWeight, 0.0, 1.0);
    return glowIntensityScale * scaledGlowIntensity;
}

vec4 applyFill(vec4 center) {
    if (useTexture == 1) {
        float finalAlpha = center.a * texAlpha;
        vec3 mixed = mix(center.rgb, FillColor.rgb, FillColor.a);
        return vec4(mixed, finalAlpha);
    } else {
        return vec4(FillColor.rgb, center.a * FillColor.a);
    }
}

vec4 applyInnerGlow(vec4 center, vec2 texelSize) {
    vec4 bestOpaqueColor = center;
    float glowIntensity = computeGlowIntensity(bestOpaqueColor, texelSize);
    float glowBlendFactor = clamp(glowIntensityScale - glowIntensity, 0.0, 1.0);

    vec4 fill = applyFill(center);
    vec4 opaqueBase = vec4(bestOpaqueColor.rgb, fill.a);

    return mix(fill, opaqueBase, glowBlendFactor);
}

vec4 applyOuterOutline(vec4 color, vec2 texelSize) {
    if (outline != 1 || customWidth <= 0.0) return color;

    int r = int(customWidth);

    for (int x = -r; x <= r; x++) {
        for (int y = -r; y <= r; y++) {
            if (x == 0 && y == 0) continue;

            vec4 sampledTexel = texture(Sampler0, texCoord + vec2(x, y) * texelSize);
            if (sampledTexel.a > 0.0) {
                if (length(vec2(x, y)) <= customWidth) {
                    return OutlineColor;
                }
            }
        }
    }

    return color;
}

vec4 applyOuterGlow(vec4 color, vec2 texelSize) {
    if (glow != 1 || glowRadius <= 0.0 || color.a != 0.0) {
        return color;
    }

    vec4 bestOpaqueColor = vec4(0.0);
    float glowIntensity = computeGlowIntensity(bestOpaqueColor, texelSize);

    if (glowIntensity > 0.0) {
        return vec4(OutlineColor.rgb, OutlineColor.a * glowIntensity);
    }

    return color;
}

void main() {
    vec4 center = texture(Sampler0, texCoord);
    vec2 texelSize = 1.0 / vec2(textureSize(Sampler0, 0));

    vec4 color = center;

    if (center.a > 0.0) {
        color = (innerGlow == 1 && glow == 1 && glowRadius > 0.0)
        ? applyInnerGlow(center, texelSize)
        : applyFill(center);

        fragColor = color;
        return;
    }

    color = applyOuterOutline(color, texelSize);
    color = applyOuterGlow(color, texelSize);

    if (color.a <= 0.0) {
        discard;
    }

    fragColor = color;
}