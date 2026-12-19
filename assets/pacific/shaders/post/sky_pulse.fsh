#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform SkyConfig
{
    vec4 Color1;
    vec4 Color2;
    float Time;
    float Speed;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main()
{
    float pulse = (sin(Time * Speed) + 1.0) * 0.5;
    vec3 mixedColor = mix(Color1.rgb, Color2.rgb, pulse);
    fragColor = vec4(mixedColor, mix(Color1.a, Color2.a, pulse));
}