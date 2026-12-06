#ifndef SPHEROMATIC_BLACK_HOLE_PHOTON_RING
#define SPHEROMATIC_BLACK_HOLE_PHOTON_RING

#include "spheromatic:universe/black_hole/horizon"

const float RING_RADIUS = HORIZON_SURFACE * 0.85;
const float RING_INNER_SOFT = HORIZON_SURFACE * 0.025; // softer on the inside than the outside
const float RING_OUTER_SOFT = HORIZON_SURFACE * 0.008;
const float RING_INTENSITY = 0.9;

vec3 photonRingGlow(float metric, vec3 closestPoint, vec3 inner, vec3 middle,
                    float gameTime, float accSpeed) {
    float soft = metric <= RING_RADIUS ? RING_INNER_SOFT : RING_OUTER_SOFT;
    float ringEdgeFraction = clamp(abs(metric - RING_RADIUS) / soft, 0.0, 1.0);
    float line = 1.0 - smoothstep(0.0, 1.0, ringEdgeFraction);

    if (line <= 0.0) return vec3(0.0);

    float planeCloseness = 1.0 - smoothstep(0.0, HORIZON_SURFACE * 0.6, abs(closestPoint.y));
    vec3 ringColor = mix(middle, inner, planeCloseness);

    float azimuth = atan(closestPoint.z, closestPoint.x);
    float travel = gameTime / 20. * accSpeed * 0.8;
    // brightness wobbles 3 times around the ring and travels with the game time
    float wave = 0.75 + 0.25 * cos(azimuth * 3.0 - travel);

    return ringColor * line * wave * RING_INTENSITY;
}

#endif