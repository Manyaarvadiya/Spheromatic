#version 330 core
#include "cosmos:common/targets"
#include "cosmos:universe/planet/shadow"
#include "cosmos:universe/planet/ring/flat/varying"
#include "cosmos:universe/planet/ring/lod"

uniform sampler2D Ring;
uniform float AmbientStrength;
uniform float SpecularStrength;
uniform float Shininess;
uniform float ShadowIntensity;

uniform mat4 PlanetInvModelMat;

uniform vec3 CameraPosition;
uniform vec3 CameraLocal;
uniform vec3 LightPosition;
uniform vec3 LightColor;

uniform float InRatio;
uniform float RingWidthRatio;
uniform float OutScale;

uniform float RingTierReach[RING_TIERS];
uniform float RingTierTau[RING_TIERS];
uniform float RingTierEdge[RING_TIERS];
uniform float RingProjScale;
uniform float RingHeight;
uniform float RingPresence;
uniform float RingCameraHeight;
uniform float RingOuterReach;
uniform float RingTauMax;
uniform float RingTauSum;

uniform bool NeedsOcclusion;

const float SHADOW_DARKEN_POWER = 1.6;
const float SPECULAR_BLOOM_STRENGTH = 0.2;

const int RING_MAX_TAPS = 4;

const float NEAR_START = 0.35;
const float CONS_K = 0.4;
// const float CONS_K = 0.5;
const float CONS_IN0 = 0.2;
const float CONS_IN1 = 4.0;
const float TAU_REF = 0.2;
const float HAZE_BASE = 0.0;
const float HAZE_GRAZING = 0.0;
const float NEAR_END = 1.0;
const float CLEAR_SLABS = 0.4;
const float CLEAR_REACH_SHARE = 0.065;
const float SIN_ASSUMED = 0.45;
const float TARGET_GAMMA = 0.03;
const float TIER_TAU_MIN_SHARE = 0.04;
const float CORE_NODE_Y = 0.16;
const float NODE_SPLIT_SLABS = 3.0;

vec4 getRingColor(vec2 uvPosition) {
    float distanceFromCenter = length(uvPosition);
    float ringWidth = max(RingWidthRatio * 0.5, 1e-6);
    float ringPos = (distanceFromCenter - InRatio * 0.5) / ringWidth;

    float ringFootprint = max(fwidth(ringPos), 1e-6);
    float footLo = max(ringPos - 0.5 * ringFootprint, 0.0);
    float footHi = min(ringPos + 0.5 * ringFootprint, 1.0);
    if (footHi <= footLo) return vec4(0.0);

    // 1 = ring fills the pixel, less on the pixels that straddle an edge
    float edgeCoverage = (footHi - footLo) / ringFootprint;
    float texelFootprint = (footHi - footLo) * float(textureSize(Ring, 0).x);

    // a few taps when one pixel covers a lot of texels, RING_MAX_TAPS caps it
    int tapCount = int(clamp(ceil(texelFootprint), 1.0, float(RING_MAX_TAPS)));
    float mipLevel = log2(max(texelFootprint / float(tapCount), 1.0));

    vec4 tapSoup = vec4(0.0);
    for (int i = 0; i < tapCount; i++) {
        float samplePos = mix(footLo, footHi, (float(i) + 0.5) / float(tapCount));
        vec4 ringSample = textureLod(Ring, vec2(samplePos, 0.5), mipLevel);
        // weighted by alpha, clear texels shouldnt tint it
        tapSoup.rgb += ringSample.rgb * ringSample.a;
        tapSoup.a += ringSample.a;
    }
    float avgAlpha = (tapSoup.a / float(tapCount)) * edgeCoverage;
    return vec4(tapSoup.rgb / max(tapSoup.a, 1e-5), avgAlpha);
}

float discVisibility(float horizontalDist, float cameraHeight, float viewDepth, float texAlpha) {
    float outerReach = RingOuterReach;
    if (outerReach <= 0.0 || RingPresence <= 0.0) return 1.0;

    float thickness = max(RingHeight, 1.0);
    float nearestGap = max(abs(cameraHeight) - 0.5 * thickness, 0.0);
    float nearestDist = sqrt(horizontalDist * horizontalDist + nearestGap * nearestGap) + 1e-3;
    float fadeEnd = outerReach * NEAR_END;
    if (nearestDist >= fadeEnd) return 1.0;

    float presenceFraction = ringPresenceFraction(RingPresence);
    float solidAlpha = clamp(texAlpha, 1e-4, 0.999);

    float tauHere = 0.0;
    for (int tierIndex = 0; tierIndex < RING_TIERS; tierIndex++) {
        float tierReach = RingTierReach[tierIndex];
        if (nearestDist < tierReach) tauHere += RingTierTau[tierIndex] * (1.0 - smoothstep(INNER_TIER_FADE_START * tierReach, max(tierReach, 1e-3), nearestDist));
    }
    float dustHere = ringParticleGateExpected(texAlpha, ringParticleStrictness(ringMeanAlphaFromMip(Ring)));
    float particleCover = 1.0 - exp(-tauHere * dustHere / SIN_ASSUMED);

    float clearDist = min(max(CLEAR_SLABS * thickness, CLEAR_REACH_SHARE * outerReach), fadeEnd * 0.5);
    float dustPresence = smoothstep(DUST_ALPHA_LO, DUST_ALPHA_HI, texAlpha);
    float sheetRamp = mix(1.0, smoothstep(log(clearDist), log(fadeEnd), log(nearestDist)), dustPresence);
    float targetCover = max(solidAlpha * pow(sheetRamp, TARGET_GAMMA), particleCover);
    float sheetPart = particleCover < targetCover ? log((1.0 - targetCover) / (1.0 - particleCover)) / log(1.0 - solidAlpha) : 0.0;
    float remaining = mix(1.0, clamp(sheetPart, 0.0, 1.0), presenceFraction);
    remaining = max(remaining, HAZE_BASE * presenceFraction);

    return (1.0 - pow(1.0 - solidAlpha, remaining)) / solidAlpha;
}


vec3 shadeRing(vec3 baseColor, vec3 surfaceNormal, vec3 fragPos, vec3 lightPos, vec3 viewPos, out vec3 specularLight) {
    vec3 lightDir = normalize(lightPos-fragPos);
    vec3 viewDir = normalize(viewPos - fragPos);
    vec3 halfDir=normalize(lightDir + viewDir);

    vec3 ambient = LightColor * AmbientStrength;
    float specDot=max(dot(surfaceNormal, halfDir), 0.0);
    specularLight = LightColor * SpecularStrength * pow(specDot, Shininess);

    return (ambient + LightColor + specularLight) * baseColor;
}

void main() {
    vec4 ringColor = getRingColor(io.uv);
    if (ringColor.a < 0.035) discard;
    vec2 cameraOffsetBlocks = (io.uv - CameraLocal.xz) * OutScale;
    float sheetVisibility = discVisibility(length(cameraOffsetBlocks), RingCameraHeight, io.depth, ringColor.a);
    if(sheetVisibility < 0.04) discard;
    ringColor.a *= sheetVisibility;
    if (ringColor.a < 0.035) discard;

    if(NeedsOcclusion){
        if (isOccludedByPlanet(io.fragpos,CameraPosition, PlanetInvModelMat)) { discard; }
    }

    vec3 fragSpan = fwidth(io.fragpos);
    // biggest fwidth axis, goes to the soft shadow as the pixle size
    float pixelWorld = max(max(fragSpan.x, fragSpan.y), fragSpan.z);

    fragBloom = vec4(0.0, 0.0, 0.0, ringColor.a);

    vec3 specularLight;
    vec3 litColor = shadeRing(ringColor.rgb, io.normal, io.fragpos, LightPosition, CameraPosition, specularLight);
    float shadowFactor = calculatePlanetShadowSoft(io.fragpos, LightPosition, PlanetInvModelMat, pixelWorld, ShadowIntensity);
    float shadowPow = pow(shadowFactor, SHADOW_DARKEN_POWER);
    fragColor = vec4(litColor * shadowPow, ringColor.a);
    fragBloom.rgb += specularLight * SPECULAR_BLOOM_STRENGTH * shadowPow;
}
