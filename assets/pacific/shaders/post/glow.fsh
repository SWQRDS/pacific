#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(std140) uniform SamplerInfo {
    vec2 OutSize;
    vec2 InSize;
};

layout(std140) uniform GlowConfig {
    int shapeMode;
    int glowStrength;
    float glowMultiplier;
    int glowQuality;
    float fillOpacity;
    vec4 gradientColor1;
    vec4 gradientColor;
    int gradientEnabled;
    float gradientSpeed;
    float gradientScale;
    float gradientTime;
    int outlineCustom;
    vec4 outlineColor1;
    vec4 outlineColor2;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 applyGradient(vec3 baseColor) {
    if (gradientEnabled == 0) return baseColor;

    float diagonal = (texCoord.x + texCoord.y) * max(gradientScale, 0.01);
    float wave = 0.5 + 0.5 * sin((diagonal - gradientTime * gradientSpeed * 0.35) * 6.2831853);
    return mix(gradientColor1.rgb, gradientColor.rgb, smoothstep(0.0, 1.0, wave));
}


float outlineWave() {
    float diagonal = (texCoord.x + texCoord.y) * max(gradientScale, 0.01);
    return smoothstep(0.0, 1.0, 0.5 + 0.5 * sin((diagonal - gradientTime * gradientSpeed * 0.35) * 6.2831853));
}

vec3 applyOutline(vec3 baseColor) {
    if (outlineCustom == 0) return applyGradient(baseColor);
    if (gradientEnabled == 0) return outlineColor1.rgb;
    return mix(outlineColor1.rgb, outlineColor2.rgb, outlineWave());
}

void main() {
    vec2 pixel = 1.0 / InSize;
    vec4 center = texture(InSampler, texCoord);
    vec3 weightedColor = vec3(0.0);
    float alphaWeight = 0.0;
    float kernelWeight = 0.0;

    int radius = clamp(glowStrength, 1, 20);
    int stepSize = clamp(glowQuality, 1, 10);

    for (int x = -20; x <= 20; ++x) {
        for (int y = -20; y <= 20; ++y) {
            if (abs(x) > radius || abs(y) > radius) continue;
            if ((abs(x) % stepSize) != 0 || (abs(y) % stepSize) != 0) continue;

            float distanceWeight = 1.0 - length(vec2(x, y)) / (float(radius) * 1.41421356 + 1.0);
            distanceWeight = max(distanceWeight, 0.0);
            vec4 sampleColor = texture(InSampler, texCoord + vec2(x, y) * pixel);
            weightedColor += sampleColor.rgb * sampleColor.a * distanceWeight;
            alphaWeight += sampleColor.a * distanceWeight;
            kernelWeight += distanceWeight;
        }
    }

    vec3 glowColor = alphaWeight > 0.0 ? weightedColor / alphaWeight : center.rgb;
    float glowAlpha = clamp((alphaWeight / max(kernelWeight, 0.0001)) * glowMultiplier * 3.0, 0.0, 1.0);

    if (center.a > 0.0) {
        if (shapeMode == 1) discard;
        fragColor = vec4(applyGradient(center.rgb), center.a * fillOpacity);
        return;
    }

    if (shapeMode != 0 && glowAlpha > 0.002) {
        fragColor = vec4(applyOutline(glowColor), glowAlpha);
        return;
    }

    discard;
}
