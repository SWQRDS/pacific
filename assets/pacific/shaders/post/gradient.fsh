#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform DefaultConfig
{
    vec4 FillColor1;
    vec4 FillColor2;
    vec4 OutlineColor1;
    vec4 OutlineColor2;
    float customWidth;
    int outline;
    float time;
    int useTexture;
    float texAlpha;
    int outlineOnly;
    float stripesScale;
    float rainbowSpeed;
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

float getGradientFactor() {
    float factor = fract((gl_FragCoord.y / 100.0) * stripesScale + time * rainbowSpeed);
    return abs(factor * 2.0 - 1.0);
}

vec3 getFillGradient() {
    return mix(FillColor1.rgb, FillColor2.rgb, getGradientFactor());
}

vec3 getOutlineGradient() {
    return mix(OutlineColor1.rgb, OutlineColor2.rgb, getGradientFactor());
}

vec4 applyFill(vec4 center) {
    vec3 finalFillColor = getFillGradient();
    vec3 baseFillRgb = (outlineOnly == 1) ? FillColor1.rgb : finalFillColor;

    if (useTexture == 1) {
        float alphaMask = center.a * texAlpha;
        vec3 mixed = mix(center.rgb, baseFillRgb, FillColor1.a);
        return vec4(mixed, alphaMask);
    } else {
        return vec4(baseFillRgb, center.a * FillColor1.a);
    }
}

vec4 applyInnerGlow(vec4 center, vec2 texelSize) {
    vec4 bestOpaqueColor = center;
    float glowIntensity = computeGlowIntensity(bestOpaqueColor, texelSize);
    float glowBlendFactor = clamp(glowIntensityScale - glowIntensity, 0.0, 1.0);

    vec4 fill = applyFill(center);
    vec4 opaqueBase = vec4(mix(bestOpaqueColor.rgb, getFillGradient(), 0.35), fill.a);

    return mix(fill, opaqueBase, glowBlendFactor);
}

vec4 applyOutline(vec2 texelSize) {
    if (outline != 1 || customWidth <= 0.0) return vec4(0.0);

    int radius = int(customWidth);

    for (int x = -radius; x <= radius; x++) {
        for (int y = -radius; y <= radius; y++) {
            if (x == 0 && y == 0) continue;

            vec4 sampledTexel = texture(Sampler0, texCoord + vec2(x, y) * texelSize);
            if (sampledTexel.a > 0.0 && length(vec2(x, y)) <= customWidth) {
                return vec4(getOutlineGradient(), OutlineColor1.a);
            }
        }
    }

    return vec4(0.0);
}

vec4 applyOuterGlow(vec2 texelSize) {
    if (glow != 1 || glowRadius <= 0.0) return vec4(0.0);

    vec4 bestOpaqueColor = vec4(0.0);
    float glowIntensity = computeGlowIntensity(bestOpaqueColor, texelSize);

    if (glowIntensity > 0.0) {
        float soft = pow(glowIntensity, 1.2);
        return vec4(getOutlineGradient(), OutlineColor1.a * soft);
    }

    return vec4(0.0);
}

void main() {
    vec4 center = texture(Sampler0, texCoord);
    vec2 texelSize = 1.0 / vec2(textureSize(Sampler0, 0));

    if (center.a > 0.0) {
        fragColor = (innerGlow == 1 && glow == 1 && glowRadius > 0.0)
        ? applyInnerGlow(center, texelSize)
        : applyFill(center);
        return;
    }

    vec4 outlineColor = applyOutline(texelSize);
    if (outlineColor.a > 0.0) {
        fragColor = outlineColor;
        return;
    }

    vec4 glowColor = applyOuterGlow(texelSize);
    if (glowColor.a > 0.0) {
        fragColor = glowColor;
        return;
    }

    discard;
}