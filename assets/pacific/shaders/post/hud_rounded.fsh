#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform HudShaderConfig {
    vec4 fillColor1;
    vec4 fillColor2;
    vec4 lineColor1;
    vec4 lineColor2;
    vec4 rect;

    float time;
    float radius;
    float outlineWidth;
    float glowRadius;

    float fillAlpha;
    float outlineAlpha;
    float glowAlpha;

    float fillGradientScale;
    float fillGradientSpeed;
    float fillRainbowScale;
    float fillRainbowSpeed;

    float lineGradientScale;
    float lineGradientSpeed;
    float lineRainbowScale;
    float lineRainbowSpeed;

    int fillMode;
    int lineMode;
    int outlineEnabled;
    int glowEnabled;
};

layout(location = 0) out vec4 fragColor;

float roundedBoxSDF(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

vec3 rainbow(float t) {
    return 0.5 + 0.5 * cos(6.2831853 * (vec3(0.0, 0.33, 0.67) + t));
}

vec4 sampleFill(vec2 uv) {
    if (fillMode == 0) {
        return fillColor1;
    } else if (fillMode == 1) {
        float grad = (uv.x + uv.y) * 0.5;
        grad *= max(fillGradientScale, 0.0001);
        grad += time * fillGradientSpeed * 0.15;
        grad = 0.5 + 0.5 * sin(grad * 6.2831853);
        return mix(fillColor1, fillColor2, grad);
    } else if (fillMode == 2) {
        vec3 rb = rainbow((uv.x + uv.y) * max(fillRainbowScale, 0.0001) + time * fillRainbowSpeed * 0.15);
        return vec4(rb, 1.0);
    } else if (fillMode == 4) {
        // Orb: fillColor2 is a highlight up and to the left, falling off into fillColor1, like a lit sphere.
        float d = length(uv - vec2(0.36, 0.70)) * 1.45;
        return mix(fillColor2, fillColor1, smoothstep(0.0, 1.0, d));
    } else {
        return mix(fillColor1, fillColor2, smoothstep(0.0, 1.0, uv.x));
    }
}

vec4 sampleLine(vec2 uv) {
    if (lineMode == 0) {
        return lineColor1;
    } else if (lineMode == 1) {
        float grad = (uv.x + uv.y) * 0.5;
        grad *= max(lineGradientScale, 0.0001);
        grad += time * lineGradientSpeed * 0.15;
        grad = 0.5 + 0.5 * sin(grad * 6.2831853);
        return mix(lineColor1, lineColor2, grad);
    } else {
        vec3 rb = rainbow((uv.x + uv.y) * max(lineRainbowScale, 0.0001) + time * lineRainbowSpeed * 0.15);
        return vec4(rb, 1.0);
    }
}

void main() {
    vec2 frag = gl_FragCoord.xy;

    vec2 rectMin = rect.xy;
    vec2 rectMax = rect.zw;
    vec2 center = (rectMin + rectMax) * 0.5;
    vec2 halfSize = (rectMax - rectMin) * 0.5;

    float safeRadius = min(radius, min(halfSize.x, halfSize.y));
    vec2 local = frag - center;
    float dist = roundedBoxSDF(local, halfSize, safeRadius);

    float maxEffect = max(glowRadius, outlineWidth) + 2.0;
    if (dist > maxEffect) {
        discard;
    }

    vec2 uv = vec2(
    (frag.x - rectMin.x) / max(rectMax.x - rectMin.x, 0.0001),
    (frag.y - rectMin.y) / max(rectMax.y - rectMin.y, 0.0001)
    );

    vec4 fillCol = sampleFill(uv);
    vec4 lineCol = sampleLine(uv);

    // Antialias inward so solid rounded panels do not leave a dark fringe
    // outside their requested bounds.
    float fillMask = 1.0 - smoothstep(-1.25, 0.0, dist);

    float outlineMask = 0.0;
    if (outlineEnabled == 1 && outlineWidth > 0.0) {
        float outerMask = 1.0 - smoothstep(0.0, 1.25, dist);
        float innerMask = 1.0 - smoothstep(0.0, 1.25, dist + outlineWidth);
        outlineMask = max(0.0, outerMask - innerMask);
    }

    float glowMask = 0.0;
    if (glowEnabled == 1 && glowRadius > 0.0) {
        float outerDist = max(dist, 0.0);
        glowMask = 1.0 - smoothstep(0.0, glowRadius, outerDist);
        // Orbs: a softer, bloom-like falloff.
        if (fillMode == 4) glowMask *= glowMask;
        glowMask *= (1.0 - fillMask);
    }

    vec3 rgb = vec3(0.0);
    float a = 0.0;

    rgb += fillCol.rgb * fillMask;
    float fillColorAlpha = fillMode == 3 || fillMode == 4
        ? fillCol.a / max(fillColor1.a, 0.0001)
        : 1.0;
    a += fillMask * fillAlpha * fillColorAlpha;

    rgb += lineCol.rgb * outlineMask;
    a += outlineMask * outlineAlpha;

    rgb += lineCol.rgb * glowMask;
    a += glowMask * glowAlpha;

    a = clamp(a, 0.0, 1.0);

    if (a <= 0.001) {
        discard;
    }

    fragColor = vec4(rgb, a);
}
