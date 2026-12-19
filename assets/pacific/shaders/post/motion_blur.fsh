#version 330 core
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;
uniform sampler2D DepthSampler;

layout(std140) uniform BlurConfig {
    mat4 mvInverse;
    mat4 projInverse;
    mat4 prevModelView;
    mat4 prevProjection;
    vec4 cameraPos_Blend;
    vec4 prevCameraPos_invSamp;
    vec4 res_samples;
    vec4 config;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

vec3 reproject(vec3 screen_pos) {
    vec3 ndc = screen_pos * 2.0 - 1.0;
    vec4 view_pos4 = projInverse * vec4(ndc, 1.0);
    vec3 view_pos = view_pos4.xyz / view_pos4.w;

    vec3 world_pos = (mvInverse * vec4(view_pos, 1.0)).xyz + (cameraPos_Blend.xyz - prevCameraPos_invSamp.xyz);
    vec4 prev_proj = prevProjection * (prevModelView * vec4(world_pos, 1.0));

    return (prev_proj.xyz / prev_proj.w) * 0.5 + 0.5;
}

vec2 clampLength(vec2 velocity) {
    float lenSq = dot(velocity, velocity);
    return (lenSq > 0.16) ? velocity * (0.4 * inversesqrt(lenSq)) : velocity;
}

float noise(vec2 pos) {
    return fract(52.9829189 * fract(0.06711056 * pos.x + 0.00583715 * pos.y));
}

void main() {
    ivec2 texel = ivec2(gl_FragCoord.xy);
    float depth = texelFetch(DepthSampler, texel, 0).x;

    vec2 velocity = texCoord - reproject(vec3(texCoord, depth)).xy;
    velocity = clampLength(velocity);

    vec2 totalOffset = cameraPos_Blend.w * velocity;
    vec2 baseStep = totalOffset * prevCameraPos_invSamp.w;

    vec3 color_sum = vec3(0.0);
    vec2 seed = texCoord * res_samples.xy;

    bool centerBlur = config.x != 0.0;
    int samples = int(res_samples.z);
    float halfSamples = res_samples.w;

    for (int i = 0; i < samples; ++i) {
        float fi = float(i);
        float jitter = noise(seed + vec2(fi, fi * 1.4));
        float offset_centered = fi - halfSamples;
        float sample_index = centerBlur ? offset_centered : fi;
        float sample_offset = sample_index + jitter;

        vec2 pos = texCoord + sample_offset * baseStep;
        vec3 col = texture(Sampler0, pos).rgb;
        color_sum += col * col;
    }

    fragColor = vec4(sqrt(color_sum * prevCameraPos_invSamp.w), 1.0);
}