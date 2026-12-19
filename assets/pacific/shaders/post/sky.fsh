#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform DefaultConfig
{
    vec4 FillColor;
    vec4 OutlineColor;
    float customWidth;
    int outline;
    int useTexture;
    float texAlpha;
    int glow;
    float glowRadius;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main()
{
    if (glow == 1) {
        vec3 gradient = mix(FillColor.rgb, OutlineColor.rgb, texCoord.y);
        fragColor = vec4(gradient, FillColor.a);
    }
    else {
        fragColor = vec4(FillColor.rgb, FillColor.a);
    }
}
