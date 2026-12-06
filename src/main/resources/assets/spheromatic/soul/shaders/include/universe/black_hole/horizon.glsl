#ifndef SPHEROMATIC_BLACK_HOLE_HORIZON
#define SPHEROMATIC_BLACK_HOLE_HORIZON

const float HORIZON_SURFACE = 0.365487995263; // horizon radius in local units

// returns the closest distance to the center, crossing is where the ray enters the horizon sphere (or the closest point if it misses)
float marchToHorizon(vec3 rayOrigin, vec3 rayDir, float horizonRadius, out vec3 horizonCrossing, out vec3 closestPoint) {
    float distanceToClosest = max(-dot(rayOrigin, rayDir), 1e-10);

    closestPoint = rayOrigin + distanceToClosest * rayDir;
    float metric = length(closestPoint);

    if (metric >= horizonRadius) {
        horizonCrossing = closestPoint;
        return metric;
    }

    if (dot(rayOrigin, rayOrigin) <= horizonRadius * horizonRadius) {
        horizonCrossing = rayOrigin;
        return metric;
    }

    float halfChord = sqrt(max(horizonRadius * horizonRadius - metric * metric, 0.0));
    horizonCrossing = closestPoint - halfChord * rayDir;
    return metric;
}

void resolveLensing(float metric, vec3 viewDir, vec3 cameraPos,
out vec3 bentDir, out float lensStrength) {
    // 0 from metric 2 on, nothing bends out there
    float warpedInv = max(1. - metric / 2., 0.) / metric;
    lensStrength = warpedInv * warpedInv;

    vec3 bhDir = normalize(-cameraPos);
    float bend = lensStrength / (1. + lensStrength);
    bentDir = mix(viewDir, bhDir, bend);
}

#endif