#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform GlintUniform {
    float uTime;
    float uScale;
    float uSpeed;
    float uRotation;
    float uAlpha;
    vec4 uColor1;
    vec4 uColor2;
    int uMode;
};

layout(location = 2) in vec2 texCoord0;
layout(location = 0) out vec4 fragColor;

vec2 rotate(vec2 p, float a) {
    float s = sin(a);
    float c = cos(a);
    return mat2(c, -s, s, c) * p;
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

void main() {
    vec2 uv = texCoord0 - 0.5;
    uv = rotate(uv, radians(uRotation));
    uv = uv * uScale + 0.5;

    vec4 tex = texture(Sampler0, uv);

    float mask = dot(tex.rgb, vec3(0.3333333)) * tex.a;
    float t = uTime * uSpeed;

    vec3 tint;
    if (uMode == 0) {
        tint = uColor1.rgb;
    } else if (uMode == 1) {
        float hue = fract(mask * 0.35 + t * 0.3);
        tint = hslToRgb(hue, 1.0, 0.5);
    } else if (uMode == 2) {
        float g = 0.5 + 0.5 * sin((uv.x + uv.y) * 8.0 + t);
        tint = mix(uColor1.rgb, uColor2.rgb, g);
    } else {
        float a = 0.5 + 0.5 * sin(uv.y * 10.0 + t);
        float b = 0.5 + 0.5 * sin((uv.x + uv.y) * 6.0 - t * 0.7);
        vec3 aurora = mix(uColor1.rgb, vec3(0.15, 1.0, 0.85), a);
        tint = mix(aurora, uColor2.rgb, b * 0.35);
    }

    vec3 finalColor = tint * tex.rgb;
    float finalAlpha = mask * uAlpha;

    fragColor = vec4(finalColor, finalAlpha);
}