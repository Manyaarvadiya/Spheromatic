#ifndef SPHEROMATIC_BLACK_HOLE_BACKGROUND
#define SPHEROMATIC_BLACK_HOLE_BACKGROUND

#include "cosmos:common/constants"

uniform sampler2D Diffuse;
uniform float Fov;
uniform float AspectRatio;
uniform mat4 ModelViewMat;

vec4 sampleBackground(vec3 dir) {
    vec3 projected = mat3(ModelViewMat) * dir;

    float fovSlope = tan(Fov / 360. * PI); // half the fov in radians
    float invZ = 1. / (projected.z * fovSlope);

    vec2 uv = vec2(
    projected.x * invZ / AspectRatio,
    projected.y * invZ
    );

    float edgeDist = max(abs(uv.x), abs(uv.y));
    // past the screen edge the uv gets shrunk back inside by edge^3
    if (edgeDist > 1.) uv /= edgeDist * edgeDist * edgeDist;

    uv = uv * 0.5 + 0.5;

    return texture(Diffuse, 1.0 - uv); // flipped on both axes
}

#endif