#ifndef SPHEROMATIC_BLACK_HOLE_VIEW_DISC
#define SPHEROMATIC_BLACK_HOLE_VIEW_DISC

#include "cosmos:common/time"
#include "cosmos:common/targets"
#include "cosmos:common/local_ray"
#include "spheromatic:universe/black_hole/intersect"
#include "spheromatic:universe/black_hole/background"
#include "spheromatic:universe/black_hole/horizon"
#include "spheromatic:universe/black_hole/photon_ring"
#include "spheromatic:universe/black_hole/accretion_disk"

void renderBlackHole() {
    fragBloom = vec4(0.0);


    vec3 inner, middle, outer, bloomColor;
    resolveDiskColors(inner, middle, outer, bloomColor);

    // disc radius, grows with the size param
    float volumeSize=Disc.Params.x * 1.5 + 1.0;

    vec3 viewDir = normalize(local.fragmentPosition - local.cameraOrigin);
    vec3 cameraPos = local.cameraOrigin * volumeSize * 2.;


    if (length(cameraPos) <= HORIZON_SURFACE){
        fragColor = vec4(0, 0, 0, 1);
        fragBloom = vec4(0);
        return;
    }

    vec3 horizonCrossing;
    vec3 closestPoint;
    vec3 bentDir;
    float lensStrength;

    float metric = marchToHorizon(cameraPos, viewDir, HORIZON_SURFACE, horizonCrossing, closestPoint);

    resolveLensing(metric, viewDir, cameraPos, bentDir, lensStrength);

    float falloff = max(1. - metric, 0.);
    vec4 bloom = vec4(bloomColor * 1.12 * falloff * falloff * Disc.BloomStrength, 0.);

    fragColor = vec4(sampleBackground(bentDir).xyz, 1.) + bloom;

    vec4 diskResult;
    bool hitDisk = applyDiskPass(Ray(cameraPos, viewDir), volumeSize, lensStrength,
                                 horizonCrossing, cameraPos,
                                 inner, middle, outer,
                                 diskResult, bloom);

    if (hitDisk){
        fragColor = diskResult;
        fragBloom = diskResult / 2.3;
    } else if(lensStrength > 5.) { // bent that much it only sees the photon ring
        vec3 ringGlow = photonRingGlow(metric, closestPoint, inner, middle, SS_GameTime, Disc.Params.y);
        fragColor = vec4(ringGlow, 1);
        fragBloom = vec4(ringGlow, 1) / 1.25;
    } else{
        // second try for the back of the disc, restarts length(cameraPos) further along and bends toward the hole
        vec3 undersideOrigin = rayAt(Ray(cameraPos, viewDir), length(cameraPos));
        vec3 undersideDir = mix(viewDir, normalize(-undersideOrigin), lensStrength / 5.);

        Ray undersideRay = Ray(undersideOrigin, undersideDir);
        float undersideHit = diskIntersect(undersideRay, volumeSize);

        if (undersideHit > 0.) {
            vec3 undersideColor = computeDiskColor(
                rayAt(undersideRay, undersideHit).xz,
                inner, middle, outer
            );
            if(length(undersideColor) > 0.) {
                fragColor = vec4(undersideColor, 1) + bloom * 0.3;
                fragBloom = vec4(undersideColor, 1) / 2.35;
            }
        }
    }
}

#endif