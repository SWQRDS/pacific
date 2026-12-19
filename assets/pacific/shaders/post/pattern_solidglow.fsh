#version 330
#extension GL_ARB_separate_shader_objects : require

// Zio's solid shader, step 2 (MIT): a flat fill, and an outline that is crisp right at the edge and
// fades out over Width pixels as a glow. It finds the true (round) distance to the entity from step 1's
// sideways distances, looking up and down Width rows, so wide outlines stay cheap.

uniform sampler2D InSampler;
uniform sampler2D DistSampler;

layout(std140) uniform PatternConfig {
    int shapeMode;      // 0 fill, 1 outline, 2 both
    float fillAlpha;
    float outlineAlpha;
    int quality;        // outline width in pixels
    int glow;
    float time;
    float scale;
    float glowWeight;   // Zio's Weight: how far the glow reaches before it fades
    vec4 color1;        // fill
    vec4 color2;        // outline
    vec4 color3;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

void main() {
    vec4 center = texture(InSampler, texCoord);

    if (center.a != 0.0) {
        if (shapeMode == 1) discard;
        fragColor = vec4(color1.rgb, fillAlpha);
        return;
    }
    if (shapeMode == 0 || quality == 0) discard;

    float dist = float(quality * quality) + 1.0;
    ivec2 coord = ivec2(gl_FragCoord.xy);
    int last = textureSize(DistSampler, 0).y - 1;
    for (int y = -quality; y <= quality; y++) {
        int x = int(texelFetch(DistSampler, ivec2(coord.x, clamp(coord.y + y, 0, last)), 0).r * 255.0 + 0.5);
        if (x <= quality) dist = min(float(x * x + y * y) - 1.0, dist);
    }

    float minDist = float(quality * quality);
    if (dist > minDist) discard;
    float alpha = min((1.0 - dist / minDist) * glowWeight, 1.0);
    if (dist <= 1.5) alpha = 0.8;
    fragColor = vec4(color2.rgb, alpha * outlineAlpha);
}
