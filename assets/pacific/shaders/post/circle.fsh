#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140) uniform CircleConfig {
    vec4 Color1;
    vec4 Color2;
    float Time;
    float Speed;
    float LineWidth;
    float Padding0;
    int Gradient;
    int Padding1;
};

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 0.6666667, 0.3333333, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main() {
    vec4 mask = texture(Sampler0, texCoord0);
    if (mask.a <= 0.001) {
        discard;
    }

    vec4 color = Color1;

    if (Gradient == 1) {
        vec2 uv = texCoord0 * 2.0 - 1.0;
        float angle = atan(uv.y, uv.x);
        float hue = fract(angle / 6.2831853 + Time * 0.15 * Speed);
        vec3 rgb = hsv2rgb(vec3(hue, 0.7, 1.0));
        color = vec4(rgb, Color1.a);
    }

    fragColor = vec4(color.rgb, color.a * mask.a);
}