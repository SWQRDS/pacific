#version 330
#extension GL_ARB_separate_shader_objects : require
uniform sampler2D InSampler;
layout(std140) uniform SamplerInfo { vec2 OutSize; vec2 InSize; };
layout(std140) uniform BloomConfig {
    int shapeMode; int glowStrength; float glowMultiplier; int glowQuality;
    float fillOpacity; vec4 gradientColor1; vec4 gradientColor;
    int gradientEnabled; float gradientSpeed; float gradientScale; float gradientTime;
    int outlineCustom;
    vec4 outlineColor1;
    vec4 outlineColor2;
};
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 gradient() {
    if (gradientEnabled == 0) return gradientColor1.rgb;
    float wave = 0.5 + 0.5 * sin(((texCoord.x + texCoord.y) * max(gradientScale, 0.01)
        - gradientTime * gradientSpeed * 0.35) * 6.2831853);
    return mix(gradientColor1.rgb, gradientColor.rgb, smoothstep(0.0, 1.0, wave));
}


float outlineWave() {
    float diagonal = (texCoord.x + texCoord.y) * max(gradientScale, 0.01);
    return smoothstep(0.0, 1.0, 0.5 + 0.5 * sin((diagonal - gradientTime * gradientSpeed * 0.35) * 6.2831853));
}

vec3 outlineGradient() {
    if (outlineCustom == 0) return gradient();
    if (gradientEnabled == 0) return outlineColor1.rgb;
    return mix(outlineColor1.rgb, outlineColor2.rgb, outlineWave());
}

void main() {
    vec2 pixel = 1.0 / InSize;
    vec4 center = texture(InSampler, texCoord);
    int radius = clamp(glowStrength, 1, 20);
    int stepSize = clamp(glowQuality, 1, 10);
    float blur = 0.0;
    float weights = 0.0;
    for (int x = -20; x <= 20; ++x) for (int y = -20; y <= 20; ++y) {
        if (abs(x) > radius || abs(y) > radius) continue;
        if ((abs(x) % stepSize) != 0 || (abs(y) % stepSize) != 0) continue;
        float d = length(vec2(x,y)) / max(float(radius), 1.0);
        float w = exp(-d*d*2.8);
        blur += texture(InSampler, texCoord + vec2(x,y) * pixel).a * w;
        weights += w;
    }
    float halo = clamp(blur / max(weights, 0.0001) * glowMultiplier * 4.0, 0.0, 1.0);
    if (center.a > 0.0 && shapeMode != 1) {
        fragColor = vec4(gradient(), center.a * fillOpacity);
        return;
    }
    if (shapeMode != 0 && halo > 0.002) {
        float soft = smoothstep(0.0, 1.0, halo);
        fragColor = vec4(outlineGradient(), soft * gradientColor1.a);
        return;
    }
    discard;
}
