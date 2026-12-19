#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform GuiConfig {
    vec4 BaseColor;
    vec4 GradientColor;
    float Time;
    float Speed;
    float Scale;
    float Alpha;
    vec4 uRect;
    int Mode;
    float Radius;
    float OutlineWidth;
    vec4 OutlineColor;
};

layout(location = 0) out vec4 fragColor;

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

float roundedRectSDF(vec2 p, vec2 b, float r) {
    vec2 d = abs(p) - b + r;
    return min(max(d.x, d.y), 0.0) + length(max(d, 0.0)) - r;
}

void main() {
    vec2 rectSize = (uRect.zw - uRect.xy);
    vec2 center = (uRect.xy + uRect.zw) * 0.5;
    vec2 p = gl_FragCoord.xy - center;

    float distance = roundedRectSDF(p, rectSize * 0.5, Radius);

    if (distance > 0.0) {
        discard;
    }

    vec3 finalRGB;
    if (Mode == 0) {
        finalRGB = BaseColor.rgb;
    } else if (Mode == 1) {
        float hue = fract((gl_FragCoord.x + gl_FragCoord.y) * Scale + (Time * Speed));
        finalRGB = hsv2rgb(vec3(hue, 0.7, 1.0));
    } else if (Mode == 2 || Mode == 3) {
        float wave = sin((gl_FragCoord.x + gl_FragCoord.y) * Scale + (Time * Speed)) * 0.5 + 0.5;
        finalRGB = mix(BaseColor.rgb, GradientColor.rgb, wave);
    }

    vec4 color = vec4(finalRGB, Alpha);

    if (OutlineWidth > 0.0) {
        float outlineFactor = smoothstep(-OutlineWidth, 0.0, distance);
        color = mix(color, OutlineColor, outlineFactor);
    }

    fragColor = color;
}