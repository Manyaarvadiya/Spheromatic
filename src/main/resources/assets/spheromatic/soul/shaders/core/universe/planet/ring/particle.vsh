#version 330 core
#define STAGE_VERTEX
#include "cosmos:universe/planet/shadow"
#include "cosmos:universe/planet/ring/particle/varying"
#include "cosmos:universe/planet/ring/lod"
#define SHADOW_PROVOKING_VERTEX_ONLY 1

in vec3 Position;
in vec2 UV;

uniform sampler2D Ring;
uniform sampler2D Albedo;
uniform mat4 ModelMat;
uniform mat4 ViewMat;
uniform mat4 ProjMat;
uniform mat4 LocalViewMat;
uniform mat4 PlanetInvModelMat;

uniform vec3 RingPresets[96];

uniform vec3 LightPosition;
uniform vec3 LightPositionView;
uniform vec3 LightColor;
uniform float AmbientStrength;
uniform vec3 CameraLocal;
// x camera angle around the ring (0..1 lap), y drift angle in radians, z presence
uniform vec3 OrbitState;
// inner buckets spin faster
uniform float ShearPhases[32];

// per tier: radial cells, tangent cells, radial window, tangent window
uniform vec4 TierGrid[RING_TIERS];
// per tier: reach, first instance, edge scale, tiles radially (1 or 0)
uniform vec4 TierInfo[RING_TIERS];
uniform float InstanceBase;

uniform float InScale;
uniform float OutScale;
uniform float RingHeight;
uniform float CubeSize;

// xyz outside clip space so the quad gets dropped
const vec4 CULLED=vec4(2.0, 2.0, 2.0, 1.0);
const uint PRESET_COUNT = 32u;
const float TWO_PI = 6.28318530718;
// same as the disc fragment shader and particle.fsh
const float SHADOW_DARKEN_POWER = 1.6;

const float LIGHT_PX_MIN = 0.014;
const float LIGHT_PX_FULL = 0.060;
// under this (and over 0) its a textured billboard, no cube trace. tiny gap between the flat squares and the cubes, keep equal to particle.fsh
const float TEXTURED_DETAIL_MAX = 0.05;
// flat quad fills all of it, a cube only about 0.65, so flat ones get shrunk (0.8 squared) to look the same size
const float FLAT_QUAD_SHRINK = 0.8;

// how far a particle wanders, in edges of its tier
// const float TIER_DRIFT[RING_TIERS] = float[RING_TIERS](5.0, 3.0, 1.0, 0.0, 0.0);
// const float TIER_DRIFT[RING_TIERS] = float[RING_TIERS](5.0, 3.0, 1.0, 5.0, 0.0, 3.0, 0.0, 1.0, 0.0, 0.0);
// ten dense classes, the dust wanders the most and the chunks hold still
// const float TIER_DRIFT[RING_TIERS] = float[RING_TIERS](5.0, 4.5, 3.5, 2.5, 1.5, 1.0, 0.0, 0.0, 0.0, 0.0);
// const float TIER_DRIFT[RING_TIERS] = float[RING_TIERS](3.0, 2.0, 1.0);
// the wobble was +-3 edges, so dust crossed through each other. now a slow small sway
// 4 tiers, the size 16 dust sways the most
const float TIER_DRIFT[RING_TIERS] = float[RING_TIERS](0.6, 0.5, 0.4, 0.3, 0.2);

// integer hash, looks like lowbias32
uint hash32(uint bits) {
    bits ^= bits >> 16;
    bits *= 0x7feb352du;
    bits ^= bits >> 15;
    bits *= 0x846ca68bu;
    bits ^= bits >> 16;
    return bits;
}


// golden ratio add, then hash
uint nxt(inout uint rngState) {
    rngState += 0x9e3779b9u;
    return hash32(rngState);
}

float rnd(inout uint rngState) {
    return float(nxt(rngState) >> 8) * (1.0 / 16777216.0);
}

vec2 circlePos(float turns, float radius) {
    float angle = fract(turns) * TWO_PI;
    return vec2(sin(angle), cos(angle)) * radius;
}

void main() {
    uint ringInstanceId = uint(gl_InstanceID) + uint(InstanceBase);
    int tier = 0;
    for (int tierIndex = 1; tierIndex < RING_TIERS; tierIndex++) {
        if (float(ringInstanceId) >= TierInfo[tierIndex].y) tier = tierIndex;
    }
    vec4 tierGrid = TierGrid[tier];
    vec4 tierInfo = TierInfo[tier];
    float tierReach = tierInfo.x;
    float edgeScale = tierInfo.z;
    float tilesRadially = tierInfo.w;
    bool bigOnly = TIER_BIG[tier];
    uint groupLocalId = ringInstanceId - uint(tierInfo.y);
    uint radialCells = max(uint(tierGrid.x), 1u);
    float tangentCells = max(tierGrid.y, 1.0);
    float radialWindow = tierGrid.z;
    float tangentWindow = tierGrid.w;
    // a tier with weight 0 is planned as 2 instances, they would be two lone dots for nothing
    if (tierGrid.x * tierGrid.y < 2.5) {
        gl_Position = CULLED;
        return;
    }

    uint rngState = hash32(ringInstanceId ^ 0x68e31da4u);
    float jitterRadial = rnd(rngState);
    float jitterTangent = rnd(rngState);
    float jitterY = rnd(rngState);
    float jitterDist = rnd(rngState);
    float jitterY2 = rnd(rngState);
    float jitterHalo = rnd(rngState);
    float jitterHaloY = rnd(rngState);
    uint driftSeed = nxt(rngState);
    float innerHalfSize = InScale * 0.5;
    float outerHalfSize = OutScale * 0.5;
    // camera radius on the round disc
    // float camRadius = max(abs(CameraLocal.x), abs(CameraLocal.z));
    float camRadius = length(CameraLocal.xz);

    float radiusBase = (float(groupLocalId % radialCells) + 0.28 + 0.44 * jitterRadial) * (radialWindow / float(radialCells));
    float copyShift = tilesRadially > 0.5 ? floor((camRadius - innerHalfSize - radiusBase) / radialWindow + 0.5) : 0.0;
    float ringRadius = innerHalfSize + radiusBase + copyShift * radialWindow;
    if (ringRadius < innerHalfSize || ringRadius > outerHalfSize || abs(ringRadius - camRadius) * RING_HORIZONTAL_STRETCH > tierReach) {
        gl_Position=CULLED;
        return;
    }

    float ringRadiusFraction = (ringRadius - innerHalfSize) / max(outerHalfSize - innerHalfSize, 1e-6);
    int shearBucket = int(clamp(ringRadiusFraction, 0.0, 0.9999) * float(SHEAR_BUCKETS));
    float bucketPhase = ShearPhases[shearBucket];
    float camTurns = camRadius > 1e-5 ? atan(CameraLocal.x, CameraLocal.z) / TWO_PI : 0.0;
    float orbitOffset = fract(bucketPhase - camTurns);

    // perimeter of the round ring
    float perimeter = TWO_PI * ringRadius;
    float segmentCount = max(1.0, floor(perimeter / tangentWindow + 0.5));
    float windowHalf = 0.5 * perimeter / segmentCount;
    float tangentFrac = (float(groupLocalId / radialCells) + 0.28+0.44 * jitterTangent) / tangentCells;
    float orbitPhase=tangentFrac / segmentCount + orbitOffset;
    float nearestSeg = floor(orbitPhase * segmentCount + 0.5);
    float arcDistance = abs(orbitPhase - nearestSeg / segmentCount) * perimeter;

    vec2 ringPos = circlePos((tangentFrac - nearestSeg) / segmentCount + bucketPhase, ringRadius);
    // two randoms added, more dust in the middle of the slab and less near the top and bottom
    float slabY = ((jitterY + jitterY2) - 1.0) * RingHeight * 0.5;
    // a bit of the dust isnt in the slab at all, it floats in a soft bell above and below (inverse cdf) so theres no hard top
    // float haloY = (2.0 * HALO_REACH * RingHeight / (0.5 * TWO_PI)) * asin(clamp(2.0 * jitterHaloY - 1.0, -1.0, 1.0));
    // float cubeY = jitterHalo < HALO_WEIGHT ? haloY : coreY;
    // only the halo dust pays for the asin
    float particleY = slabY;
    bool isHaloDust = jitterHalo < HALO_WEIGHT;
    if (isHaloDust) {
        particleY = (2.0 * HALO_REACH * RingHeight / (0.5 * TWO_PI)) * asin(clamp(2.0 * jitterHaloY - 1.0, -1.0, 1.0));
    }

    float tierEdge = CubeSize * edgeScale * 0.05;
    float thinRand = float(hash32(ringInstanceId * 747796405u + 2891336453u) >> 8) * (1.0 / 16777216.0);
    vec2 restOffsetXZ = ringPos - CameraLocal.xz;
    if (ringStretchedDist(restOffsetXZ, particleY - CameraLocal.y) * 0.97 > tierReach + 1.8 * TIER_DRIFT[tier] * tierEdge) {
        gl_Position = CULLED;
        return;
    }

    // cheap cull on the spot itself before the drift sins, most instances are outside the view anyway so this saves a ton
    // the far thinning (PX_FLOOR) gets the same treatment, distance is taken a bit short on purpose so it never drops more than the real test further down
    {
        float earlyDist = max(ringStretchedDist(restOffsetXZ, particleY - CameraLocal.y) * 0.9 - 1.8 * TIER_DRIFT[tier] * tierEdge, 1e-3);
        float earlyEdgeNdc = CubeSize * edgeScale * PARTICLE_SHAPE_EDGE * ProjMat[1][1] / earlyDist;
        if (ringKeepScale(ringKeepProbability(earlyEdgeNdc), thinRand) <= 0.01) {
            gl_Position = CULLED;
            return;
        }
    }
    {
        float earlyMargin = max(CubeSize * 0.05, tierEdge) + 1.8 * TIER_DRIFT[tier] * tierEdge;
        vec4 earlyView = ViewMat * vec4(mat3(ModelMat) * vec3(restOffsetXZ.x, particleY - CameraLocal.y, restOffsetXZ.y), 1.0);
        vec4 earlyClip = ProjMat * earlyView;
        if (earlyView.z > earlyMargin
        || abs(earlyClip.x) > earlyClip.w + earlyMargin * ProjMat[0][0]
        || abs(earlyClip.y) > earlyClip.w + earlyMargin * ProjMat[1][1]) {
            gl_Position = CULLED;
            return;
        }
    }

    // both static fades (arc window and ring edge) are 0 here, the fadeAmount check lower down would cull these anyway
    if (arcDistance >= windowHalf || min(ringRadius - innerHalfSize, outerHalfSize - ringRadius) <= 0.0) {
        gl_Position = CULLED;
        return;
    }
    vec4 ringTex = textureLod(Ring, vec2(clamp(ringRadiusFraction, 0.0, 1.0), 0.5), 0.0);
    // two alpha gates mixed, the strict one wins when the ring texture is mostly solid
    float patternRand = float(hash32(ringInstanceId * 2654435761u + 0x85ebca6bu) >> 8) * (1.0 / 16777216.0);
    float ringStrictness = ringParticleStrictness(ringMeanAlphaFromMip(Ring));
    float ringGate = ringParticleGateThinned(ringTex.a, ringStrictness, patternRand);
    if (ringGate <= 0.01) {
        gl_Position = CULLED;
        return;
    }

    // slow wander around the spot, same angle times whole numbers so it loops clean
    // vec3 driftMultiplier = vec3(1.0 + float(driftSeed % 3u), 1.0 + float((driftSeed >> 4) % 3u), 1.0 + float((driftSeed >> 8) % 3u));
    vec3 driftMultiplier = vec3(1.0);
    vec3 driftOffset = vec3(float((driftSeed >> 12) & 255u), float((driftSeed >> 20) & 255u), float((driftSeed >> 2) & 255u)) * (TWO_PI / 256.0);
    vec3 drift = TIER_DRIFT[tier] * tierEdge * sin(driftMultiplier * OrbitState.y + driftOffset);

    vec2 driftedOffsetXZ = ringPos + drift.xz - CameraLocal.xz;
    float cameraHeightOffset = particleY + drift.y - CameraLocal.y;

    float stretchedDist = ringStretchedDist(driftedOffsetXZ, cameraHeightOffset) * (0.97 + 0.06 * jitterDist);

    float fadeAmount = tierWindowFade(stretchedDist, tierReach, bigOnly);

    fadeAmount *= 1.0 - smoothstep(0.85, 1.0, arcDistance / windowHalf);
    fadeAmount *= smoothstep(0.0, max(CubeSize * 0.1, 1e-4), min(ringRadius - innerHalfSize, outerHalfSize - ringRadius));

    if (fadeAmount <= 0.0) {
        gl_Position = CULLED;
        return;
    }

    vec3 localCenter=vec3(driftedOffsetXZ.x, cameraHeightOffset, driftedOffsetXZ.y);
    vec3 cameraRelativeCenter = mat3(ModelMat)*localCenter;
    vec4 viewCenter = ViewMat * vec4(cameraRelativeCenter, 1.0);
    vec4 clipCenter=ProjMat * viewCenter;

    float cullMargin = CubeSize * 0.05;
    if (viewCenter.z > cullMargin
    || abs(clipCenter.x) > clipCenter.w + cullMargin * ProjMat[0][0]
    || abs(clipCenter.y) > clipCenter.w + cullMargin * ProjMat[1][1]) {
        gl_Position = CULLED;
        return;
    }

    uint presetIndex;
    if (!bigOnly) {
        presetIndex = nxt(rngState) % PRESET_COUNT;
    } else {
        uint farSlot =nxt(rngState) % 18u;
        presetIndex = (farSlot / 3u)*5u + 2u + (farSlot % 3u);
    }
    vec3 cubeEdgeA = RingPresets[3u * presetIndex];
    vec3 cubeEdgeB = RingPresets[3u * presetIndex + 1u];
    vec3 cubeEdgeC = RingPresets[3u * presetIndex + 2u];
    float shadeJitter = 0.85 + 0.3 * rnd(rngState);
    float jitterPop=rnd(rngState);

    // faint parts of a thin ring get smaller dust and more of it (ringLooseSize in lod.glsl), cover stays about the same
    float densitySize = ringLooseSize(ringTex.a, ringStrictness);
    // float edgeFull = CubeSize * edgeScale * length(basisA);
    float edgeFull = CubeSize * edgeScale * length(cubeEdgeA) * densitySize;
    float rhoFull = 0.8660254 * edgeFull;
    float centerDist = length(viewCenter.xyz);
    float viewDepth = max(-viewCenter.z, 1e-3);
    float particleScale = fadeAmount;
    particleScale *= clamp((OrbitState.z - 0.7*jitterPop) / 0.3, 0.0, 1.0);
    // halo dust is smaller (HALO_SIZE_SCALE in lod.glsl)
    if (isHaloDust) particleScale *= HALO_SIZE_SCALE;
    // thin instead of shrink below PX_FLOOR, see lod.glsl
    // float edgeNdc = edgeFull * ProjMat[1][1] / depth;
    // real distance and not depth, otherwise turning the camera changes the thinning
    float edgeNdc = edgeFull * ProjMat[1][1] / max(centerDist, 1e-3);
    particleScale *= ringKeepScale(ringKeepProbability(edgeNdc), thinRand);
    float floorUp = max(1.0, PX_FLOOR / max(edgeNdc, 1e-6));
    particleScale *= smoothstep(6.9 * rhoFull, 17.3 * rhoFull, centerDist);
    if (particleScale <= 0.01) {
        gl_Position = CULLED;
        return;
    }

    // ringTex and the gate are computed higher up now
    particleScale *= ringGate;
    if (particleScale <= 0.01){
        gl_Position = CULLED;
        return;
    }
    // smoothstep written out
    particleScale = particleScale * particleScale * (3.0 - 2.0 * particleScale);
    mat3 cubeMat = mat3(LocalViewMat) * mat3(cubeEdgeA, cubeEdgeB, cubeEdgeC) * (CubeSize * edgeScale * particleScale * floorUp * densitySize);
    mat3 invCube = transpose(cubeMat) / dot(cubeMat[0], cubeMat[0]);

    vec3 viewCenterPosition = viewCenter.xyz;
    float shrunkRadius = rhoFull * particleScale * floorUp;

    float nearPlaneDist = min(abs(ProjMat[3][2] / (ProjMat[2][2]-1.0)), 0.5);
    if (centerDist - shrunkRadius <= max(nearPlaneDist, 0.05 * shrunkRadius)) {
        gl_Position = CULLED;
        return;
    }

    vec3 toCenter = viewCenterPosition / centerDist;
    vec3 quadUpHint = abs(toCenter.y) < 0.999 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
    vec3 quadRight=normalize(cross(quadUpHint, toCenter));
    vec3 quadUp = cross(toCenter, quadRight);
    float nearDist= centerDist - shrunkRadius;

    float quadHalfX = 0.5 * (abs(dot(cubeMat[0], quadRight)) + abs(dot(cubeMat[1], quadRight))+abs(dot(cubeMat[2], quadRight)));
    float quadHalfY = 0.5 * (abs(dot(cubeMat[0], quadUp)) + abs(dot(cubeMat[1], quadUp)) + abs(dot(cubeMat[2], quadUp)));
    float quadHalf = max(quadHalfX, quadHalfY) * 1.04;
    if (smoothstep(LIGHT_PX_MIN, LIGHT_PX_FULL, edgeNdc) <= 0.0) quadHalf *= FLAT_QUAD_SHRINK;
    vec3 quadPos = toCenter * nearDist + (quadRight * Position.x + quadUp * Position.y) * quadHalf;

    float tintLum = dot(ringTex.rgb, vec3(0.299, 0.587, 0.114));
    vec3 tintHue = tintLum > 1e-4 ? ringTex.rgb / tintLum : vec3(1.0);
    float lowAlpha = 1.0 - smoothstep(0.02, 0.15, ringTex.a);
    float tintTarget = max(tintLum, 0.25 * lowAlpha);

    io.fragpos=quadPos;
    io.corner = Position.xy;
    io.center = viewCenterPosition;
    io.invX = invCube[0];
    io.invY = invCube[1];
    io.invZ = invCube[2];
    io.tint = tintHue * tintTarget * shadeJitter;
    io.uvScale = quadHalf*(centerDist / nearDist) / length(cubeMat[0]);
    io.detail = smoothstep(LIGHT_PX_MIN, LIGHT_PX_FULL, edgeNdc);
    io.faceTile = float(hash32(ringInstanceId ^ 0x2f6b1c93u) % 6u);

    float shadow = 1.0;
    #if SHADOW_PROVOKING_VERTEX_ONLY
    if (gl_VertexID >= 2)
    #endif
    {
        shadow = calculatePlanetShadowSoft(cameraRelativeCenter, LightPosition, PlanetInvModelMat, CubeSize * 0.03);
    }
    io.shadow = pow(shadow, SHADOW_DARKEN_POWER);
    // flat ones get their colour here, one texture read per instance, doing it in particle.fsh would be per pixel
    io.flatColor = vec3(0.0);
    io.flatLightDir = vec2(0.0);
    if (io.detail <= 0.0) {
        vec4 meanAlbedo = textureLod(Albedo, vec2(1.0 / 6.0, 0.25), 3.0);
        if (meanAlbedo.a < 0.3) {
            gl_Position = CULLED;
            return;
        }
        io.flatColor = LightColor * (AmbientStrength + 1.0) * io.shadow * meanAlbedo.rgb * io.tint;
    }
    if (io.detail < TEXTURED_DETAIL_MAX) {
        vec3 lightDirView = normalize(LightPositionView - viewCenterPosition);
        io.flatLightDir = vec2(dot(lightDirView, quadRight), dot(lightDirView, quadUp));
    }

    gl_Position = ProjMat * vec4(quadPos, 1.0);
}