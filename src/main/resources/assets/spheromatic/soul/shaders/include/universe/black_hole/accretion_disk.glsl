#ifndef SPHEROMATIC_BLACK_HOLE_ACCRETION_DISK
#define SPHEROMATIC_BLACK_HOLE_ACCRETION_DISK

#include "cosmos:common/constants"
#include "cosmos:common/time"
#include "spheromatic:universe/black_hole/intersect"
#include "spheromatic:universe/black_hole/horizon"
#ifdef COLOR_TEMPERATURE
#include "cosmos:color/temperature"
#endif

struct Accretion {
    vec3 Inner;
    vec3 Middle;
    vec3 Outer;
    vec3 Bloom;
    vec3 Params;
    float BloomStrength;
};

uniform Accretion Disc;

#ifdef COLOR_TEMPERATURE
uniform float Temperature;
#endif

const float DISK_INNER_EDGE = 0.12; // where the bands start, as a part of the disc radius

void resolveDiskColors(out vec3 inner, out vec3 middle, out vec3 outer, out vec3 bloomColor) {
    #ifdef COLOR_TEMPERATURE
    float normalizedTemperature = tempNormalized(Temperature);
    float blackBodyCoord = 1.0 - normalizedTemperature;
    float bias = tempBias(Temperature)*2.0;

    middle = sampleBlackBody(blackBodyCoord);
    inner = middle*5.0;
    middle *= middle * 1.2;

    outer = sampleBlackBody(blackBodyCoord - bias);
    outer *= outer * outer * outer * outer * outer * outer; // ends up ^7, drops off fast

    float brightnessBias = mix(0.45, 0.8, normalizedTemperature * 5.0);

    inner = sqrt(inner);
    middle = sqrt(middle);
    outer = sqrt(outer) * brightnessBias;
    bloomColor = outer;
    #else
    inner = sqrt(Disc.Inner);
    middle = sqrt(Disc.Middle);
    outer = sqrt(Disc.Outer);
    bloomColor = Disc.Bloom;
    #endif
}

// not a real hash, just enough for the noise below
float hash(float value) { return fract(value * value * 3.2); }

float valueNoise(vec2 noisePosition) {
    vec2 cell = floor(noisePosition);
    vec2 smoothWeight = noisePosition - cell;
    smoothWeight *= smoothWeight*(3. - 2. * smoothWeight);

    float hashBase = cell.x + cell.y * 37.4;

    return mix(
        mix(hash(hashBase), hash(hashBase + 1.), smoothWeight.x),
        mix(hash(hashBase + 37.4), hash(hashBase + 38.4), smoothWeight.x),
        smoothWeight.y
    ) * 2. - 1.; // -1 to 1
}

vec3 computeDiskColor(vec2 diskPos, vec3 inner, vec3 middle, vec3 outer){
    // halves the position and snaps it to steps of 0.02, thats the blocky look
    diskPos = round(diskPos * 50.) / 100.;
    float diskRadius=length(diskPos);

    float accSize = Disc.Params.x;
    float accSpeed = Disc.Params.y;
    float accTwist = Disc.Params.z;

    float radialPos = (diskRadius - DISK_INNER_EDGE) / (1. - DISK_INNER_EDGE) / accSize;

    float spinAngle = mod(SS_GameTime / 20. * accSpeed * 0.8 - diskRadius * accTwist, PI);
    float cosAngle = cos(spinAngle);
    // sin from cos, the angle is kept in 0 to pi so it cant be negative
    float sinAngle = sqrt(1. - cosAngle * cosAngle);

    radialPos += valueNoise(diskPos * mat2(cosAngle, sinAngle, -sinAngle, cosAngle) * 15.) * 0.35 + 0.2;
    radialPos = max(radialPos, 0.);

    if (radialPos > 1.) return vec3(0.);

    // round() is a hard switch between inner and outer at 0.5, the middle colour gets mixed in on top
    vec3 bandColor = mix(inner, outer, round(radialPos));
    return mix(bandColor, middle, 1. - abs(radialPos * 2. - 1.));
}

bool applyDiskPass(Ray ray, float diskRadius, float lensStrength, vec3 horizonCrossing,
                   vec3 cameraPos, vec3 inner, vec3 middle, vec3 outer,
out vec4 color, vec4 bloom){

    // with strong lensing (5+) only counts when the horizon crossing is on the other side of the plane than the camera
    float hitDist = diskIntersect(ray, diskRadius);
    vec3 hitPos = rayAt(ray, hitDist);

    if (hitDist >= 0. && hitDist <= length(cameraPos)
    && (lensStrength < 5. || horizonCrossing.y*cameraPos.y <= 0.)
    && length(hitPos) > HORIZON_SURFACE) {

        vec3 diskColor = computeDiskColor(hitPos.xz, inner, middle, outer);
        if (length(diskColor) > 0.) {
            color = vec4(diskColor, 1) + bloom * 0.3;
            return true;
        }
    }
    return false;
}

#endif