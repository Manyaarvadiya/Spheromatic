#ifndef SPHEROMATIC_BLACK_HOLE_VIEW_WARP
#define SPHEROMATIC_BLACK_HOLE_VIEW_WARP

#include "cosmos:common/time"
#include "cosmos:common/local_ray"
#include "spheromatic:universe/black_hole/background"
#include "spheromatic:universe/black_hole/horizon"
#include "spheromatic:universe/black_hole/photon_ring"

layout(location = 0) out vec4 fragColor;

void renderBlackHole() {
    // todo: view_disc does Params.x * 1.5 + 1.0, this only matches it when Params.x is 0.8
    float volumeSize = 1.2+1.0;

    vec3 viewDir = normalize(local.fragmentPosition - local.cameraOrigin);
    vec3 cameraPos = local.cameraOrigin * volumeSize * 2.;

    if (length(cameraPos) <= HORIZON_SURFACE) {
        fragColor = vec4(0, 0, 0, 1);
        return;
    }

    vec3 horizonCrossing;
    vec3 closestPoint;
    vec3 bentDir;
    float lensStrength;

    float metric = marchToHorizon(cameraPos, viewDir, HORIZON_SURFACE, horizonCrossing, closestPoint);

    resolveLensing(metric, viewDir, cameraPos, bentDir, lensStrength);


    fragColor = vec4(sampleBackground(bentDir).xyz, 1.);

    if (lensStrength > 5.) {
        // no disc colours in this pass, white ring at speed 1
        vec3 ringGlow = photonRingGlow(metric, closestPoint, vec3(1.0), vec3(1.0), SS_GameTime, 1.0);
        fragColor = vec4(ringGlow, 1);
    }
}

#endif