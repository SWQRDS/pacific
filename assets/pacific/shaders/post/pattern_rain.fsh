#version 330
#extension GL_ARB_separate_shader_objects : require

// Rain (ours). Fill: the world behind the entity (a copy of the frame, SceneSampler) seen through it.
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
// Rain on glass: drops running down (each leaving a trail of small beads) and still droplets that come
// and go. rainDrops returns xy = the drop's surface normal (-1..1 across it), z = coverage. uv is in
// units of the surface height, y up.
float dropHash(float n) {
    return fract(sin(n * 12.9898) * 43758.5453);
}

vec3 slidingDrops(vec2 uv, float t, float seed) {
    vec2 grid = vec2(14.0, 2.0);
    vec2 g = uv * grid;
    float column = floor(g.x);
    g.y += dropHash(column + seed) * 9.0;
    vec2 id = floor(g);
    vec2 st = fract(g) - 0.5;
    float n = dropHash(id.x * 3.17 + id.y * 17.31 + seed);
    // Runs the cell top to bottom (y is up: +0.5 to -0.5), stalling a little at the top first.
    float phase = fract(t * (0.45 + n * 0.5) + n);
    float y = 0.5 - smoothstep(0.0, 1.0, phase) * 1.0;
    float x = (n - 0.5) * 0.45 + sin(phase * 18.0 + n * 6.0) * 0.02;
    float aspect = grid.y / grid.x;
    vec2 d = vec2((st.x - x) / aspect, st.y - y);
    float r = 0.075 + n * 0.035;
    // Slightly taller than wide, heavier at the bottom.
    vec2 dd = d / vec2(r, r * (d.y < 0.0 ? 1.0 : 1.25));
    float len = length(dd);
    float m = 1.0 - smoothstep(0.85, 1.0, len);
    vec3 drop = vec3(dd, m);

    // The trail: small beads strung along the path above the drop, thinning out further up.
    float beads = 12.0;
    float cell = floor(st.y * beads);
    float by = (fract(st.y * beads) - 0.5) / beads;
    float bn = dropHash(cell * 7.7 + id.x * 1.3 + id.y * 9.1 + seed);
    float above = step(y + r, st.y) * smoothstep(0.55, y + r, st.y);
    float br = 0.022 * bn * above;
    vec2 bd = vec2((st.x - x - (bn - 0.5) * 0.04) / aspect, by);
    float blen = br > 0.0 ? length(bd) / br : 2.0;
    float bm = (1.0 - smoothstep(0.8, 1.0, blen)) * step(0.35, bn) * above;
    vec3 bead = vec3(bd / max(br, 1e-4), bm);
    return m >= bm ? drop : bead;
}

vec3 stillDrops(vec2 uv, float t) {
    vec2 g = uv * 16.0;
    vec2 id = floor(g);
    vec2 st = fract(g) - 0.5;
    float n = dropHash(id.x * 7.13 + id.y * 113.7);
    vec2 p = (vec2(dropHash(n * 31.0), dropHash(n * 57.0)) - 0.5) * 0.6;
    float life = fract(t * 0.15 + n);
    float fade = smoothstep(0.0, 0.08, life) * smoothstep(1.0, 0.7, life) * step(0.45, n);
    float r = (0.1 + n * 0.14) * fade;
    vec2 d = (st - p) / max(r, 1e-4);
    float m = r > 0.0 ? 1.0 - smoothstep(0.8, 1.0, length(d)) : 0.0;
    return vec3(d, m);
}

vec3 rainDrops(vec2 uv, float t) {
    vec3 a = slidingDrops(uv, t, 1.0);
    vec3 b = slidingDrops(uv * 1.4 + vec2(0.31, 0.17), t * 1.1, 5.0);
    vec3 c = stillDrops(uv, t);
    vec3 best = a.z >= b.z ? a : b;
    return best.z >= c.z ? best : c;
}

/**
 * How a drop looks: the scene through it (flipped, like a lens), darker toward the rim, a bright
 * highlight near the top and a soft dark edge. {@code seen} is the scene sampled through the drop.
 */
vec3 shadeDrop(vec3 drop, vec3 seen, vec3 behind) {
    float len = length(drop.xy);
    vec3 col = seen * (1.05 - 0.55 * smoothstep(0.35, 1.0, len));
    float rim = smoothstep(0.7, 0.98, len);
    col = mix(col, vec3(0.02), rim * 0.75);
    float spec = 1.0 - smoothstep(0.0, 0.32, length(drop.xy - vec2(-0.3, 0.45)));
    col += vec3(spec * 0.9);
    float glint = 1.0 - smoothstep(0.0, 0.2, length(drop.xy - vec2(0.25, -0.55)));
    col += vec3(glint * 0.25);
    return mix(behind, col, drop.z);
}

/** Rain: wet glass. Drops run down the entity and act as lenses showing the scene behind, flipped. */
vec3 fill() {
    vec3 e = edge();
    vec3 base = mix(frosted(texCoord, 1.0), color2.rgb, 0.2) * 0.8;
    base += e.z * e.z * 0.2;
    vec2 uv = gl_FragCoord.xy / OutSize.y / max(scale, 0.1) * 3.0;
    vec3 drop = rainDrops(uv, time);
    if (drop.z <= 0.001) return base;
    vec3 seen = mix(texture(SceneSampler, texCoord - drop.xy * 16.0 * oneTexel).rgb, color1.rgb, 0.1);
    return clamp(shadeDrop(drop, seen, base), 0.0, 1.0);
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
