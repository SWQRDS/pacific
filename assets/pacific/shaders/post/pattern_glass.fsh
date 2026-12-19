#version 330
#extension GL_ARB_separate_shader_objects : require

// Glass (ours). Fill: the world behind the entity (a copy of the frame, SceneSampler) seen through it.
// The outline / glow part is shared with the other Shaders pattern modes.

uniform sampler2D InSampler;
uniform sampler2D SceneSampler;

layout(std140) uniform SamplerInfo {
    vec2 OutSize;
    vec2 InSize;
};

layout(std140) uniform PatternConfig {
    int shapeMode;      // 0 fill, 1 outline, 2 both
    float fillAlpha;
    float outlineAlpha;
    int quality;        // outline width / glow radius in pixels
    int glow;           // 1 = soft glow instead of a solid outline
    float time;
    float scale;
    float unused;
    vec4 color1;
    vec4 color2;
    vec4 color3;
};

layout(location = 0) in vec2 texCoord;
layout(location = 0) out vec4 fragColor;

#define oneTexel (1.0 / InSize)

/** How close this pixel is to the silhouette's edge (0 deep inside, 1 at it) and the direction out. */
vec3 edge() {
    vec2 dir = vec2(0.0);
    float empty = 0.0;
    float total = 0.0;
    for (int i = 0; i < 12; i++) {
        float a = 6.2831853 * float(i) / 12.0;
        vec2 d = vec2(cos(a), sin(a));
        for (int r = 1; r <= 3; r++) {
            float w = 1.0 / float(r);
            float e = texture(InSampler, texCoord + d * float(r) * 3.0 * oneTexel).a > 0.0 ? 0.0 : 1.0;
            empty += e * w;
            dir += d * e * w;
            total += w;
        }
    }
    return vec3(dir, clamp(empty / total * 2.0, 0.0, 1.0));
}

vec3 frosted(vec2 uv, float radius) {
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int x = -2; x <= 2; x++) {
        for (int y = -2; y <= 2; y++) {
            float w = exp(-float(x * x + y * y) / 4.0);
            sum += texture(SceneSampler, uv + vec2(x, y) * radius * oneTexel).rgb * w;
            total += w;
        }
    }
    return sum / total;
}

vec3 pattern() {
    return color1.rgb * 0.6 + 0.4;
}

/** Glass: the scene bent toward the edges like a thick pane, frosted, tinted, with a bright rim and sheen. */
vec3 fill() {
    vec3 e = edge();
    float rim = e.z;
    vec2 bend = -e.xy * rim * rim * 10.0 * scale * oneTexel;
    vec3 scene = frosted(texCoord + bend, 1.5);
    vec3 glass = mix(scene, color1.rgb, 0.15 + rim * 0.2);
    // Light catching the edge, and a slow diagonal sheen.
    glass += rim * rim * 0.35 * mix(vec3(1.0), color1.rgb, 0.3);
    vec2 p = gl_FragCoord.xy / OutSize.y;
    float band = pow(max(0.0, sin((p.x + p.y) * 4.0 - time * 0.6)), 30.0);
    glass += band * 0.25;
    return clamp(glass, 0.0, 1.0);
}

void main() {
    vec4 center = texture(InSampler, texCoord);

    if (center.a > 0.0) {
        if (shapeMode == 1) discard;
        fragColor = vec4(fill(), fillAlpha);
        return;
    }
    if (shapeMode == 0) discard;

    float glowAlpha = 0.0;
    for (int x = -quality; x <= quality; x++) {
        for (int y = -quality; y <= quality; y++) {
            vec2 offset = vec2(x, y);
            if (texture(InSampler, texCoord + offset * oneTexel).a == 0.0) continue;
            if (glow == 0) {
                fragColor = vec4(pattern(), outlineAlpha);
                return;
            }
            glowAlpha += exp(-length(offset) * 0.2) * 0.01 * outlineAlpha;
        }
    }
    if (glowAlpha <= 0.0) discard;
    fragColor = vec4(pattern(), min(glowAlpha, 1.0));
}
