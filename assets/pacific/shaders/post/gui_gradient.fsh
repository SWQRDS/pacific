#version 330
#extension GL_ARB_separate_shader_objects : require

layout(std140) uniform GuiConfig {
    vec2 resolution;
    vec4 bounds;
    float time;
    vec4 color1;
    vec4 color2;
    float speed;
    float scale;
};

layout(location = 0) out vec4 fragColor;

void main() {
    if (gl_FragCoord.x < bounds.x || gl_FragCoord.y < bounds.y || gl_FragCoord.x > bounds.z || gl_FragCoord.y > bounds.w) {
        discard;
    }

    vec2 uv = (gl_FragCoord.xy - bounds.xy) / (bounds.zw - bounds.xy);

    float mixValue = fract(uv.x * scale + time * speed);

    vec4 mixedColor = mix(color1, color2, mixValue);

    fragColor = mixedColor;
}
