#version 330
#extension GL_ARB_separate_shader_objects : require

// ClickGUI EnabledBox: Phobos Lite's lines pattern on a GUI quad. Vertex colour = Color1 + box
// alpha, UV = (time, scale), Sampler0 texel 0/1 = Color2/Color3. Vertex shader: position_tex_color.

#include <minecraft:globals.glsl>

#include <minecraft:dynamictransforms.glsl>

uniform sampler2D Sampler0;

layout(location = 0) in vec2 texCoord0;
layout(location = 1) in vec4 vertexColor;
layout(location = 0) out vec4 fragColor;

vec4 color1;
vec4 color2;
vec4 color3;
float time;
float scale;

#define resolution ScreenSize
#define oct 5
#define first color1
#define second color2.rgb
#define third color3.rgb
#define ffirst color1
#define fsecond color2.rgb
#define fthird color3.rgb

float random (in vec2 _st) {
    return fract(sin(dot(_st.xy, vec2(12.9898,78.233)))*43758.5453123);
}

float noise (in vec2 _st) {
    vec2 i = floor(_st);
    vec2 f = fract(_st);
    float a = random(i);
    float b = random(i + vec2(1.0, 0.0));
    float c = random(i + vec2(0.0, 1.0));
    float d = random(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a)* u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

float fbm( in vec2 _st) {
    float v = 0.0;
    float a = 0.5;
    vec2 shift = vec2(100.0);
    mat2 rot = mat2(cos(0.5), sin(0.5),
    -sin(0.5), cos(0.50));
    for (int i = 0; i < oct; ++i) {
        v += a * noise(_st);
        _st = rot * _st * 2.0 + shift;
        a *= 0.5;
    }
    return v;
}


vec3 getColor(vec4 centerCol) {
    vec2 st = gl_FragCoord.xy / resolution.xy*2.;
    vec3 color = vec3(0.0);
    vec2 q = vec2(0.);
    q.x = fbm(st);
    q.y = fbm( st + vec2(1.0));
    vec2 r = vec2(0.);
    r.x = fbm( st + 1.0*q + vec2(1.7,9.2)+ 0.15*time );
    r.y = fbm( st + 1.0*q + vec2(8.3,2.8)+ 0.126*time);
    float f = fbm(st+r);
    color = vec3(first[0],first[1],first[2]);
    color = mix(color, vec3(second[0],second[1],second[2]), clamp(length(q),0.0,1.0));
    color = mix(color, vec3(third[0],third[1],third[2]), clamp(length(r.x),0.0,1.0));
    vec4 opt = vec4((f*f*f+.6*f*f+.5*f)*color,first[3]);
    return vec3(opt[0], opt[1], opt[2]);
}

vec3 getFillColor(vec4 centerCol) {
    vec2 st = gl_FragCoord.xy / resolution.xy*3.;
    vec3 color = vec3(0.0);
    vec2 q = vec2(0.);
    q.x = fbm(st);
    q.y = fbm( st + vec2(1.0));
    vec2 r = vec2(0.);
    r.x = fbm( st + 1.0*q + vec2(1.7,9.2)+ 0.15*time );
    r.y = fbm( st + 1.0*q + vec2(8.3,2.8)+ 0.126*time);
    float f = fbm(st+r);
    color = vec3(0.); clamp((f*f)*4.0,0.0,1.0);
    color = mix(color, vec3(fsecond[0],fsecond[1],fsecond[2]), clamp(length(q),0.0,1.0));
    color = mix(color, vec3(fthird[0],fthird[1],fthird[2]), clamp(length(r.x),0.0,1.0));
    vec4 opt = vec4((f*f*f+.6*f*f+.5*f)*color,ffirst[3]);
    return vec3(opt[0], opt[1], opt[2]);
}

vec3 pattern() {
    return getColor(vec4(0.0));
}

void main() {
    time = texCoord0.x;
    scale = texCoord0.y;
    color1 = vec4(vertexColor.rgb, 1.0);
    color2 = texelFetch(Sampler0, ivec2(0, 0), 0);
    color3 = texelFetch(Sampler0, ivec2(1, 0), 0);
    fragColor = vec4(pattern(), vertexColor.a) * ColorModulator;
}
