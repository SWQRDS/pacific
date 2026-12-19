#ifndef MINECRAFT_FOG_GLSL
#define MINECRAFT_FOG_GLSL

// Vanilla's fog, plus Pacific's Ambience fog gradient: when the fog colour's alpha is a hair above 1, the bits
// past 1 carry a second (end) colour, 6 bits a channel, and the fog fades from FogColor.rgb (start) to that
// colour as it thickens. Alpha stays under 1.04, so anything reading it directly is unaffected.

layout(std140) uniform Fog {
    vec4 FogColor;
    float FogEnvironmentalStart;
    float FogEnvironmentalEnd;
    float FogRenderDistanceStart;
    float FogRenderDistanceEnd;
    float FogSkyEnd;
    float FogCloudsEnd;
};

float linear_fog_value(float vertexDistance, float fogStart, float fogEnd) {
    if (vertexDistance <= fogStart) {
        return 0.0;
    } else if (vertexDistance >= fogEnd) {
        return 1.0;
    }

    return (vertexDistance - fogStart) / (fogEnd - fogStart);
}

float total_fog_value(float sphericalVertexDistance, float cylindricalVertexDistance, float environmentalStart, float environmantalEnd, float renderDistanceStart, float renderDistanceEnd) {
    return max(linear_fog_value(sphericalVertexDistance, environmentalStart, environmantalEnd), linear_fog_value(cylindricalVertexDistance, renderDistanceStart, renderDistanceEnd));
}

vec4 apply_fog(vec4 inColor, float sphericalVertexDistance, float cylindricalVertexDistance, float environmentalStart, float environmantalEnd, float renderDistanceStart, float renderDistanceEnd, vec4 fogColor) {
    float fogValue = total_fog_value(sphericalVertexDistance, cylindricalVertexDistance, environmentalStart, environmantalEnd, renderDistanceStart, renderDistanceEnd);
    if (fogColor.a > 1.0) {
        float code = floor((fogColor.a - 1.0) * 8388608.0 + 0.5) - 1.0;
        float r = floor(code / 4096.0);
        float g = floor((code - r * 4096.0) / 64.0);
        float b = code - r * 4096.0 - g * 64.0;
        vec3 endColor = vec3(r, g, b) / 63.0;
        vec3 gradient = mix(fogColor.rgb, endColor, fogValue);
        return vec4(mix(inColor.rgb, gradient, fogValue), inColor.a);
    }
    return vec4(mix(inColor.rgb, fogColor.rgb, fogValue * fogColor.a), inColor.a);
}

float fog_spherical_distance(vec3 pos) {
    return length(pos);
}

float fog_cylindrical_distance(vec3 pos) {
    float distXZ = length(pos.xz);
    float distY = abs(pos.y);
    return max(distXZ, distY);
}

#endif
