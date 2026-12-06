#version 330 core

#include "cosmos:common/targets"
#include "cosmos:common/local_ray"

uniform float Radius;
uniform float Thickness;
uniform vec3 WaveLength;
uniform float Falloff;
uniform float Scatter;

const float LOG2E = 1.442695;
const float ROOT_3 = 1.732050;
const float OUTER_SQ = 0.25; // outer shell radius is 0.5 in local space, this is that squared
const float STRIDE_SCALE = 0.19998;
const float THIRD = 1.0 / 3.0;
const float TERM_OFFSET = 0.45;

#ifndef LOD_LEVEL
#define LOD_LEVEL 1
#endif

#if LOD_LEVEL >= 5
#define ATM_STEPS 2
#elif LOD_LEVEL >= 3
#define ATM_STEPS 3
#else
#define ATM_STEPS 5
#endif

// the lod variants take fewer steps, each one counts for ATM_GROUP of the 5 full ones
const float ATM_GROUP = 5.0 / float(ATM_STEPS);
const float ATM_FIRST = 0.5 + 0.5 * ATM_GROUP;
const float ATM_EXT = 0.5+0.5 / ATM_GROUP;

// exponential falloff from the inner radius, times a linear fade that hits 0 at the outer shell
float density(float sampleRadius, float inner, float invRange, float falloffRate){
    float depthIntoShell = sampleRadius - inner;
    return exp2(-depthIntoShell*falloffRate) * (1.0 - depthIntoShell * invRange);
}

void main() {
    fragBloom = vec4(0.0);

    vec3 rayOrigin = local.cameraOrigin;
    vec3 rayDirection = normalize(local.fragmentPosition - rayOrigin);

    float originDotRay = dot(rayOrigin, rayDirection);
    vec3 closestPoint = rayOrigin - rayDirection * originDotRay;
    float closestDistSq = dot(closestPoint, closestPoint);

    float detOuter = OUTER_SQ-closestDistSq;
    if (detOuter < 0.0) discard;

    float sqrtOuter = sqrt(detOuter);
    float tFar = sqrtOuter - originDotRay;
    if(tFar < 0.0) discard;
    float tNear = max(-originDotRay - sqrtOuter, 0.0); // camera inside the shell starts at 0

    float inner = Radius / (Radius + Thickness) * 0.5;
    float invRange = 1.0 / (0.5 - inner);
    float falloffRate = Falloff * ROOT_3 * invRange*LOG2E;

    // (400 / wavelength)^4 is the rayleigh part
    vec3 wavelengthRatio = 400.0 / WaveLength;
    vec3 wavelengthRatioSq = wavelengthRatio * wavelengthRatio;
    vec3 coeffs=wavelengthRatioSq * wavelengthRatioSq * Scatter;
    vec3 coeffsLog=coeffs * LOG2E;

    float tEnd = tFar;
    float detInner = inner*inner - closestDistSq;
    if(detInner >= 0.0) {
        float sqrtInner = sqrt(detInner);
        float tInner = -originDotRay - sqrtInner;
        if (tInner >= 0.0 && sqrtInner - originDotRay >= 0.0) tEnd = min(tFar, tInner);
    }

    float span = tEnd - tNear;
    if (span <= 0.0) discard;
    float stride = span * STRIDE_SCALE; // about span / 5

    vec3 sunDir = normalize(local.sunDirection);
    vec3 samplePosition = rayOrigin + rayDirection*tNear;
    vec3 fullRayStep = rayDirection*stride;

    float sunHeight = dot(sunDir, samplePosition);
    float sunStep = dot(sunDir, fullRayStep);
    // start and end of the ray are both on the night side
    if (max(sunHeight, sunHeight + sunStep * 5.0) * 3.0 + TERM_OFFSET <= 0.0) discard;

    vec3 groupStep = fullRayStep * ATM_GROUP;
    float sunGroupStep = sunStep * ATM_GROUP;
    float weight = stride * ATM_GROUP;

    samplePosition += fullRayStep * ATM_FIRST;
    sunHeight += sunStep * ATM_FIRST;

    vec3 radiance = vec3(0.0);
    float extinction = 0.0;

    for(int i = 0; i < ATM_STEPS; i++) {
        float radiusSq = dot(samplePosition, samplePosition);
        float sampleRadius=sqrt(radiusSq);

        float densityHere = density(sampleRadius, inner, invRange, falloffRate);
        float densityWeighted = densityHere * weight;

        // distance to the shell along the sun dir, split in 3 for the 3 density samples below
        float sunLegThird = (sqrt(max(sunHeight * sunHeight - (radiusSq - OUTER_SQ), 0.0)) - sunHeight) * THIRD;
        float sunHeightTwice = sunHeight + sunHeight;
        float sunLegTwoThirds = sunLegThird + sunLegThird;
        float radiusAtFirstThird = sqrt(max(radiusSq + sunLegThird * (sunHeightTwice + sunLegThird), 0.0));
        float radiusAtSecondThird=sqrt(max(radiusSq + sunLegTwoThirds * (sunHeightTwice + sunLegTwoThirds), 0.0));
        float sunDepth = (densityHere + density(radiusAtFirstThird, inner, invRange, falloffRate) + density(radiusAtSecondThird, inner, invRange, falloffRate))*sunLegThird;

        float sunriseFraction = clamp(sunHeight * 3.0 + TERM_OFFSET, 0.0, 1.0);
        float mask = sunriseFraction * sunriseFraction * (3.0 - 2.0 * sunriseFraction); // smoothstep written out
        radiance += densityWeighted * mask * exp2(-(extinction + densityWeighted*ATM_EXT + sunDepth) * coeffsLog);
        extinction += densityWeighted;
        samplePosition += groupStep;
        sunHeight += sunGroupStep;
    }

    radiance *= coeffs*1.6;

    float peakRadiance = max(radiance.x, max(radiance.y, radiance.z));
    if(peakRadiance <= 0.0) discard;


    // colour is normalised, the brightness goes into alpha
    fragColor = vec4(radiance / peakRadiance, 1.0 - exp2(-peakRadiance * LOG2E));
}