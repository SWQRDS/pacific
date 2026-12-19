#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D InSampler;

layout(std140) uniform SamplerInfo {
    vec2 OutSize;
    vec2 InSize;
};

layout(std140) uniform SolidConfig {
    int shapeMode;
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
    int outlineWidth;   // outline size in screen pixels (Zio's LineWidth: fixed, doesn't grow with distance)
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
    vec4 nearest = vec4(0.0);
    float edge = 0.0;

    int w = clamp(outlineWidth, 1, 10);
    float r2 = float(w * w) + 0.5;
    for (int x = -w; x <= w; ++x) {
        for (int y = -w; y <= w; ++y) {
            if (x == 0 && y == 0) continue;
            if (w > 1 && float(x * x + y * y) > r2) continue;
            vec4 sampleColor = texture(InSampler, texCoord + vec2(x, y) * pixel);
            if (sampleColor.a > nearest.a) nearest = sampleColor;
            edge = max(edge, sampleColor.a);
        }
    }

    if (center.a > 0.0 && shapeMode != 1) {
        fragColor = vec4(applyGradient(center.rgb), center.a * fillOpacity);
        return;
    }

    if (center.a == 0.0 && shapeMode != 0 && edge > 0.0) {
        fragColor = vec4(applyOutline(nearest.rgb), edge);
        return;
    }

    discard;
}
