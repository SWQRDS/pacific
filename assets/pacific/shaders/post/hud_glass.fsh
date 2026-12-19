#version 330
#extension GL_ARB_separate_shader_objects : require

uniform sampler2D Sampler0;

layout(std140) uniform HudGlassConfig {
    vec4 rect;      // x1, y1 (bottom), x2, y2 (top), framebuffer pixels
    vec4 shape;     // mode (0 glass, 1 rain, 2 solid, 3 multiply, 4 / 5 blur across / down), time, blur radius, highlight
    vec4 tint;      // rgb + strength
    vec4 icon;      // x1, y1, x2, y2 of the keyboard icon (z <= x: none)
    vec4 iconColor; // key plate
    vec4 keyColor;  // keys
    vec4 corners;   // radius: top left, top right, bottom left, bottom right
    vec4 clip;      // x1, y1, x2, y2 scissor in framebuffer pixels (z <= x: none)
};

layout(location = 0) out vec4 fragColor;

float box(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

vec3 blurred(vec2 frag) {
    vec2 texel = 1.0 / vec2(textureSize(Sampler0, 0));
    float spacing = max(shape.z, 0.0) / 6.0;
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int x = -6; x <= 6; x++) {
        for (int y = -6; y <= 6; y++) {
            float w = exp(-float(x * x + y * y) / 22.0);
            sum += texture(Sampler0, (frag + vec2(x, y) * spacing) * texel).rgb * w;
            total += w;
        }
    }
    return sum / total;
}

// One axis of the same Gaussian (exp(-(x*x + y*y) / 22) splits into across times down).
vec3 blurredAxis(vec2 frag, vec2 axis) {
    vec2 texel = 1.0 / vec2(textureSize(Sampler0, 0));
    float spacing = max(shape.z, 0.0) / 6.0;
    vec3 sum = vec3(0.0);
    float total = 0.0;
    for (int i = -6; i <= 6; i++) {
        float w = exp(-float(i * i) / 22.0);
        sum += texture(Sampler0, (frag + axis * (float(i) * spacing)) * texel).rgb * w;
        total += w;
    }
    return sum / total;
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

/** Keyboard: rounded plate, two rows of five keys and a space bar, on a 13 x 7 grid. */
vec4 keyboard(vec2 frag) {
    if (icon.z <= icon.x) return vec4(0.0);
    float u = (icon.z - icon.x) / 13.0;
    vec2 p = vec2(frag.x - icon.x, icon.w - frag.y) / u; // grid units from the top left
    float aa = 1.0 / u;

    float plate = box(p - vec2(6.5, 3.5), vec2(6.5, 3.5), 1.4);
    float keys = 1e3;
    float i = clamp(floor((p.x - 1.5) / 2.0), 0.0, 4.0);
    keys = min(keys, box(p - vec2(2.5 + 2.0 * i, 1.5), vec2(0.5), 0.2));
    keys = min(keys, box(p - vec2(2.5 + 2.0 * i, 3.5), vec2(0.5), 0.2));
    keys = min(keys, box(p - vec2(6.5, 5.5), vec2(2.5, 0.5), 0.3));

    float plateMask = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, plate);
    float keyMask = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, keys);
    vec3 rgb = mix(iconColor.rgb, keyColor.rgb, keyMask);
    return vec4(rgb, plateMask * iconColor.a);
}

void main() {
    vec2 frag = gl_FragCoord.xy;
    if (shape.x > 3.5) {
        // Backdrop blur passes (4 across, 5 down): the pass is scissored to the area, write it all.
        fragColor = vec4(blurredAxis(frag, shape.x > 4.5 ? vec2(0.0, 1.0) : vec2(1.0, 0.0)), 1.0);
        return;
    }
    if (clip.z > clip.x && (frag.x < clip.x || frag.x > clip.z || frag.y < clip.y || frag.y > clip.w)) discard;
    vec2 center = (rect.xy + rect.zw) * 0.5;
    vec2 halfSize = (rect.zw - rect.xy) * 0.5;
    vec2 local = frag - center;
    float r = local.y > 0.0 ? (local.x < 0.0 ? corners.x : corners.y) : (local.x < 0.0 ? corners.z : corners.w);
    r = min(r, min(halfSize.x, halfSize.y));
    float dist = box(local, halfSize, r);
    if (dist > 1.0) discard;
    float mask = 1.0 - smoothstep(-1.0, 0.0, dist);
    if (shape.x > 2.5) {
        // Multiply (Airflow's blur): the blurred scene times the tint colour; tint alpha fades it.
        fragColor = vec4(blurred(frag) * tint.rgb, mask * tint.a);
        return;
    }
    if (shape.x > 1.5) {
        // Solid: a plain rounded fill in the tint colour (per-corner radii, anti-aliased).
        fragColor = vec4(tint.rgb, mask * tint.a);
        return;
    }

    vec3 glass = mix(blurred(frag), tint.rgb, tint.a);
    if (shape.x > 0.5) {
        // Rain: drops on the frosted pane act as little lenses showing the sharp scene, flipped.
        vec2 texel = 1.0 / vec2(textureSize(Sampler0, 0));
        // Fixed to the screen at a fixed density, so rows and big panels share the same drops.
        vec3 drop = rainDrops(frag / 260.0, shape.y);
        if (drop.z > 0.001) {
            vec3 seen = texture(Sampler0, (frag - drop.xy * 14.0) * texel).rgb;
            glass = shadeDrop(drop, seen, glass);
        }
    }
    // Frosted sheen: a little brighter toward the top edge.
    float v = (frag.y - rect.y) / max(rect.w - rect.y, 1.0);
    glass += vec3(shape.w) * v * v;

    vec4 ic = keyboard(frag);
    glass = mix(glass, ic.rgb, ic.a);

    fragColor = vec4(glass, mask);
}
