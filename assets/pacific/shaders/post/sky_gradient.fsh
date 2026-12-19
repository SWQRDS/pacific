#version 330
#extension GL_ARB_separate_shader_objects : require
layout(std140) uniform SkyConfig {
    vec4 Color1;
    vec4 Color2;
    vec4 Neb1;
    vec4 Neb2;
    float Time;
    float Speed;
    float Scale;
    float Tilt;
    int CameraSync;
    float Yaw;
    float Pitch;
    float StarDensity;
    float CloudDensity;
    float NebulaSpeed;
    float Pad1;
    float Pad2;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    vec2 uv = gl_FragCoord.xy / 1000.0;
    if (CameraSync == 1) {
        uv.x += Yaw / 360.0;
        uv.y -= Pitch / 180.0;
    }
    float tiltedY = uv.y * cos(Tilt) - uv.x * sin(Tilt);
    float factor = fract(tiltedY * Scale + Time * Speed);
    float smoothFactor = abs(factor * 2.0 - 1.0);
    fragColor = vec4(mix(Color1.rgb, Color2.rgb, smoothFactor), 1.0);
}