#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform NameTagConfig {
    vec4 fillColor1;
    vec4 fillColor2;
    vec4 outlineColor1;
    vec4 outlineColor2;
    float time;
    float speed;
    float scale;
    float lineWidth;
    float rotation;
    int fillMode;
    int outlineMode;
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

vec2 rotateUV(vec2 uv, float ang) {
    float s = sin(ang);
    float c = cos(ang);

    uv -= 0.5;
    uv = mat2(c, -s, s, c) * uv;
    uv += 0.5;

    return uv;
}

vec4 resolveModeColor(int mode, vec4 colorA, vec4 colorB, vec2 uv, float rot) {
    vec2 ruv = rotateUV(uv, rot);

    if (mode == 1) {
        float hue = fract((ruv.x + ruv.y) * max(scale, 0.001) + (time * speed * 0.20));
        return vec4(hsv2rgb(vec3(hue, 0.75, 1.0)), colorA.a);
    } else if (mode == 2) {
        return mix(colorA, colorB, clamp(ruv.y, 0.0, 1.0));
    } else if (mode == 3) {
        float wave = sin((ruv.x + ruv.y) * (max(scale, 0.001) * 6.0) + (time * speed * 2.5)) * 0.5 + 0.5;
        return mix(colorA, colorB, wave);
    }

    return colorA;
}

void main() {
    vec4 mask = texture(Sampler0, texCoord);
    if (mask.a < 0.1) discard;

    vec4 fillCol = resolveModeColor(fillMode, fillColor1, fillColor2, texCoord, rotation);

    if (hasOutline == 1) {
        vec2 pixelSize = 1.0 / vec2(textureSize(Sampler0, 0));
        vec2 edgeStep = pixelSize * max(lineWidth, 1.0);

        float left  = texture(Sampler0, texCoord + vec2(-edgeStep.x, 0.0)).a;
        float right = texture(Sampler0, texCoord + vec2( edgeStep.x, 0.0)).a;
        float up    = texture(Sampler0, texCoord + vec2(0.0,  edgeStep.y)).a;
        float down  = texture(Sampler0, texCoord + vec2(0.0, -edgeStep.y)).a;

        if (left < 0.1 || right < 0.1 || up < 0.1 || down < 0.1) {
            fragColor = resolveModeColor(outlineMode, outlineColor1, outlineColor2, texCoord, rotation);
            return;
        }
    }

    fragColor = fillCol;
}