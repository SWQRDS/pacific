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

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main() {
    vec2 uv = texCoord;
    if (CameraSync == 1) {
        uv.x += Yaw / 360.0;
        uv.y -= Pitch / 180.0;
    }
    float tiltedY = uv.y * cos(Tilt) - uv.x * sin(Tilt);
    float hue = fract(tiltedY * Scale + (Time * Speed * 0.2));
    vec3 rainbow = hsv2rgb(vec3(hue, 0.8, 1.0));
    vec3 gradient = mix(Color1.rgb, rainbow, texCoord.y);
    fragColor = vec4(gradient, Color1.a);
}