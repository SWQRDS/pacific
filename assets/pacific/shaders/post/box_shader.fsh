#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform BoxConfig {
    vec4 color1;
    vec4 color2;
    vec4 lineColor;
    float time;
    float speed;
    float scale;
    float lineWidth;
    int mode;
    int hasOutline;
};

uniform sampler2D Sampler0;
layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}

void main() {
    vec4 mask = texture(Sampler0, texCoord);

    if (mask.a < 0.1) discard;

    vec4 fillCol = color1;
    if (mode == 1) {
        float hue = fract((texCoord.x + texCoord.y) * (scale * 0.5) + (time * speed * 0.2));
        fillCol = vec4(hsv2rgb(vec3(hue, 0.7, 1.0)), color1.a);
    }
    else if (mode == 2) {
        fillCol = mix(color1, color2, texCoord.y);
    }
    else if (mode == 3) {
        float wave = sin((texCoord.x + texCoord.y) * (scale * 5.0) + (time * speed * 3.0)) * 0.5 + 0.5;
        fillCol = mix(color1, color2, wave);
    }

    if (hasOutline == 1) {
        vec2 pixelSize = 1.0 / textureSize(Sampler0, 0);
        vec2 edgeStep = pixelSize * lineWidth;

        float left  = texture(Sampler0, texCoord + vec2(-edgeStep.x, 0.0)).a;
        float right = texture(Sampler0, texCoord + vec2(edgeStep.x, 0.0)).a;
        float up    = texture(Sampler0, texCoord + vec2(0.0, edgeStep.y)).a;
        float down  = texture(Sampler0, texCoord + vec2(0.0, -edgeStep.y)).a;

        if (left < 0.1 || right < 0.1 || up < 0.1 || down < 0.1) {
            fragColor = lineColor;
            return;
        }
    }

    fragColor = fillCol;
}