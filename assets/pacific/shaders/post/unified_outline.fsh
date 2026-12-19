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
    int mode;

    float texAlpha;
    int useTexture;
    float stripesScale;
    int outlineOnly;

    float animSpeed;
    float rotationDeg;
    int glow;
    float glowRadius;

    int glowSampleStep;
    float glowIntensityScale;
    int innerGlow;
    int bloom;

    float bloomStrength;
    float bloomSoftness;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

const float PI = 3.14159265358979323846;
const float TWO_PI = 6.28318530717958647692;

vec2 rotateUV(vec2 uv, float deg) {
    float a = radians(deg);
    float s = sin(a);
    float c = cos(a);
    uv -= 0.5;
    uv = mat2(c, -s, s, c) * uv;
    uv += 0.5;
    return uv;
}

vec3 hslToRgb(float h, float s, float l) {
    float c = (1.0 - abs(2.0 * l - 1.0)) * s;
    float x = c * (1.0 - abs(mod(h * 6.0, 2.0) - 1.0));
    float m = l - c * 0.5;
    vec3 rgb;

    if (h < 1.0 / 6.0) rgb = vec3(c, x, 0.0);
    else if (h < 2.0 / 6.0) rgb = vec3(x, c, 0.0);
    else if (h < 3.0 / 6.0) rgb = vec3(0.0, c, x);
    else if (h < 4.0 / 6.0) rgb = vec3(0.0, x, c);
    else if (h < 5.0 / 6.0) rgb = vec3(x, 0.0, c);
    else rgb = vec3(c, 0.0, x);

    return rgb + vec3(m);
}

float easeOut(float x) {
    return 1.0 - pow(1.0 - clamp(x, 0.0, 1.0), 2.0);
}

float getDistanceMask(vec2 offset, float radius) {
    return 1.0 - smoothstep(radius - 1.0, radius + 0.5, length(offset));
}

vec4 selectBestOpaqueColor(inout vec4 bestOpaqueColor, vec4 texel) {
    if (texel.a > 0.0) {
        bestOpaqueColor = texel;
    }
    return texel;
}

float computeNeighborhood(inout vec4 bestOpaqueColor, vec2 texelSize, int radius, int stepSize) {
    float sum = 0.0;
    float weight = 0.0;

    for (int x = -radius; x <= radius; x += stepSize) {
        for (int y = -radius; y <= radius; y += stepSize) {
            if (x == 0 && y == 0) continue;

            vec2 o = vec2(x, y);
            if (length(o) > float(radius) + 0.35) continue;

            float w = getDistanceMask(o, float(radius));
            vec4 texel = texture(Sampler0, texCoord + o * texelSize);
            sum += sign(selectBestOpaqueColor(bestOpaqueColor, texel).a) * w;
            weight += w;
        }
    }

    if (weight <= 0.0) return 0.0;
    return clamp(sum / weight, 0.0, 1.0);
}

float computeGlowIntensity(inout vec4 bestOpaqueColor, vec2 texelSize) {
    int thickness = int(max(glowRadius, 0.0));
    if (thickness <= 0) return 0.0;

    int stepSize = max(glowSampleStep, 1);
    float raw = computeNeighborhood(bestOpaqueColor, texelSize, thickness, stepSize);
    float shaped = pow(raw, max(0.35, bloomSoftness));

    float finalGlow = shaped * glowIntensityScale;
    if (bloom == 1) {
        finalGlow *= (1.0 + bloomStrength * 0.65);
    }

    return clamp(finalGlow, 0.0, 1.0);
}

float getLinearPattern(vec2 uv) {
    vec2 ruv = rotateUV(uv, rotationDeg);
    return ruv.y;
}

float getRainbowFactor(vec2 uv) {
    float line = getLinearPattern(uv);
    return fract(line * stripesScale + time * animSpeed * 0.18);
}

float getGradientFactor(vec2 uv) {
    float line = getLinearPattern(uv);
    float t = fract(line * stripesScale + time * animSpeed * 0.2);
    return 0.5 + 0.5 * sin(t * TWO_PI);
}

vec3 getTransColor(vec2 uv) {
    vec2 ruv = rotateUV(uv, rotationDeg);
    float wave = ruv.y * stripesScale + sin(ruv.x * 6.0 + time * animSpeed * 1.5) * 0.07;
    float p = fract(wave);

    vec3 blue = vec3(0.36, 0.81, 0.98);
    vec3 pink = vec3(0.96, 0.66, 0.72);
    vec3 white = vec3(1.0, 1.0, 1.0);

    if (p < 0.20) return mix(blue, pink, smoothstep(0.00, 0.20, p));
    if (p < 0.40) return mix(pink, white, smoothstep(0.20, 0.40, p));
    if (p < 0.60) return white;
    if (p < 0.80) return mix(white, pink, smoothstep(0.60, 0.80, p));
    return mix(pink, blue, smoothstep(0.80, 1.00, p));
}

vec3 getAuroraColor(vec2 uv) {
    vec2 ruv = rotateUV(uv, rotationDeg);
    float a = sin(ruv.y * 8.0 + time * animSpeed * 1.1);
    float b = sin((ruv.x + ruv.y) * 6.0 - time * animSpeed * 0.9);
    float c = sin(length(ruv - 0.5) * 14.0 - time * animSpeed * 1.35);

    float t1 = 0.5 + 0.5 * a;
    float t2 = 0.5 + 0.5 * b;
    float t3 = 0.5 + 0.5 * c;

    vec3 base = mix(FillColor1.rgb, FillColor2.rgb, t1);
    vec3 extra = mix(vec3(0.12, 0.95, 0.75), vec3(0.40, 0.25, 1.0), t2);
    return mix(base, extra, t3 * 0.45);
}

vec3 getModeFillColor(vec2 uv) {
    if (mode == 0) {
        return FillColor1.rgb;
    }
    if (mode == 1) {
        float hue = getRainbowFactor(uv);
        return hslToRgb(hue, 1.0, 0.5);
    }
    if (mode == 2) {
        return getTransColor(uv);
    }
    if (mode == 3) {
        return mix(FillColor1.rgb, FillColor2.rgb, getGradientFactor(uv));
    }
    return getAuroraColor(uv);
}

vec3 getModeOutlineColor(vec2 uv) {
    if (mode == 0) {
        return OutlineColor1.rgb;
    }
    if (mode == 1) {
        float hue = getRainbowFactor(uv);
        return hslToRgb(hue, 1.0, 0.56);
    }
    if (mode == 2) {
        return getTransColor(uv);
    }
    if (mode == 3) {
        return mix(OutlineColor1.rgb, OutlineColor2.rgb, getGradientFactor(uv));
    }
    return mix(OutlineColor1.rgb, getAuroraColor(uv), 0.55);
}

vec4 applyFill(vec4 center) {
    vec3 dynamicFill = getModeFillColor(texCoord);
    vec3 baseFill = (outlineOnly == 1) ? FillColor1.rgb : dynamicFill;

    if (useTexture == 1) {
        vec3 mixed = mix(center.rgb, baseFill, FillColor1.a);
        return vec4(mixed, center.a * texAlpha);
    }

    return vec4(baseFill, center.a * FillColor1.a);
}

vec4 applyInnerGlow(vec4 center, vec2 texelSize) {
    vec4 bestOpaqueColor = center;
    float glowFactor = computeGlowIntensity(bestOpaqueColor, texelSize);

    vec4 fill = applyFill(center);
    vec3 highlight = mix(bestOpaqueColor.rgb, getModeFillColor(texCoord), 0.45);
    float blend = clamp(glowFactor * 0.75, 0.0, 1.0);

    return vec4(mix(fill.rgb, highlight, blend), fill.a);
}

vec4 applyOutline(vec2 texelSize) {
    if (outline != 1 || customWidth <= 0.0) return vec4(0.0);

    int radius = int(customWidth);

    for (int x = -radius; x <= radius; x++) {
        for (int y = -radius; y <= radius; y++) {
            if (x == 0 && y == 0) continue;

            vec2 off = vec2(x, y);
            if (length(off) > customWidth + 0.35) continue;

            vec4 sampled = texture(Sampler0, texCoord + off * texelSize);
            if (sampled.a > 0.0) {
                return vec4(getModeOutlineColor(texCoord), OutlineColor1.a);
            }
        }
    }

    return vec4(0.0);
}

vec4 applyOuterGlow(vec2 texelSize) {
    if (glow != 1 || glowRadius <= 0.0) return vec4(0.0);

    vec4 bestOpaqueColor = vec4(0.0);
    float g = computeGlowIntensity(bestOpaqueColor, texelSize);
    if (g <= 0.0) return vec4(0.0);

    vec3 base = getModeOutlineColor(texCoord);
    float alpha = OutlineColor1.a * easeOut(g);

    if (bloom == 1) {
        vec3 bloomMix = mix(base, vec3(1.0), clamp(bloomStrength * 0.18, 0.0, 0.35));
        alpha *= 1.0 + bloomStrength * 0.25;
        return vec4(bloomMix, min(alpha, 1.0));
    }

    return vec4(base, alpha);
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

    vec4 outlineCol = applyOutline(texelSize);
    if (outlineCol.a > 0.0) {
        fragColor = outlineCol;
        return;
    }

    vec4 glowCol = applyOuterGlow(texelSize);
    if (glowCol.a > 0.0) {
        fragColor = glowCol;
        return;
    }

    discard;
}