#version 330 core
#include "cosmos:common/targets"
#include "cosmos:common/local_ray"
#ifdef COLOR_TEMPERATURE
#include "cosmos:color/temperature"
#endif

#ifdef COLOR_PRESET
uniform vec3 Rim;
uniform vec3 Core;
uniform vec3 Bloom;
#endif


#ifdef COLOR_TEMPERATURE
uniform float Temperature;
#endif

uniform float Intensity;
uniform float Thickness;

const float STAR_SQUEEZE = 0.06;
const float STAR_SCALE = 11.5;
// the core sphere is a bit bigger than half width, the negative corner radius gets subtracted
const float STAR_HALF_WIDTH = (1.0-STAR_SCALE*STAR_SQUEEZE) / 2.0;
const float STAR_CORNER_RADIUS = -0.03;

// inside the core sphere this is a flat constant, outside its the distance to the sphere surface
float starDist(vec3 rayOrigin, vec3 rayDirection) {
    float radius = STAR_HALF_WIDTH - STAR_CORNER_RADIUS;

    float tCenter = -dot(rayOrigin, rayDirection);
    float discr = tCenter * tCenter - dot(rayOrigin, rayOrigin)+radius * radius;

    if(discr >= 0.0 && tCenter + sqrt(discr) >= 0.0) return -STAR_CORNER_RADIUS;

    float sqrtDiscriminant = sqrt(max(discr, 0.0));
    float tSurface = max(tCenter + sqrtDiscriminant, 0.0);
    return length(rayOrigin + tSurface*rayDirection) - radius - STAR_CORNER_RADIUS;
}

void resolveColors(out vec3 RimColor, out vec3 CoreColor, out vec3 haloColor)
{
    #ifdef COLOR_PRESET
    RimColor = Rim;
    CoreColor = Core;
    haloColor = Bloom;
    #else
    float blackBodyCoord = 1.0 - tempNormalized(Temperature);
    float bias=tempBias(Temperature);
    RimColor = sampleBlackBody(blackBodyCoord);
    CoreColor = vec3(1.0, 1.0, 0.9);
    haloColor = sampleBlackBody(blackBodyCoord - bias * 0.2);
    #endif

    // sqrt on all 3, brings the dark colours up
    RimColor = sqrt(RimColor);
    CoreColor = sqrt(CoreColor);
    haloColor = sqrt(haloColor);
}

vec4 computeSurfaceBrightness(float surfaceDist, vec3 RimColor, vec3 CoreColor)
{
    float brightness = 1.0 - surfaceDist * 6.5;
    brightness /= Thickness;
    brightness -= 7.0; // minus 7 befor the max and square so only the pixels close to the surface stay above 0
    brightness = max(brightness, 0.0);
    brightness *= brightness;
    brightness -= 0.5;


    vec4 color = vec4(brightness);
    color.xyz -= 1.0 - RimColor * Intensity;
    color = clamp(color, vec4(0), vec4(1.1));
    color.xyz *= mix(CoreColor, RimColor * 1.5, clamp(0.75 - brightness * Thickness, 0.0, 1.0));
    color.xyz *= sqrt(color.xyz); // x^1.5

    return color;
}

vec4 applyBloom(vec4 color, float surfaceDist, vec3 haloColor)
{
    float BloomReach = 1.0-surfaceDist * 6.5;
    BloomReach /= Thickness;
    BloomReach -= 9.5;
    BloomReach *= -1.0;

    color = max(color, 0.0);
    color.xyz = max(color.xyz, haloColor * clamp(BloomReach, 0.0, 1.0) / (pow(max(BloomReach, 0.0) + 1.0, 1.3) * 0.12) * (1.0 - surfaceDist * 2.0));
    // todo: the base goes negative past surfaceDist 0.4545 and pow of a negative is undefined in glsl
    color.w = pow(1.0 - surfaceDist*2.2, 0.0);
    color *= sqrt(color);

    return color;
}

void main()
{
    vec3 rayDir = normalize(local.fragmentPosition-local.cameraOrigin);
    vec3 rayOrigin = local.cameraOrigin;

    float surfaceDist = clamp(starDist(rayOrigin, rayDir), 0.0, 0.5);

    vec3 RimColor, CoreColor, haloColor;
    resolveColors(RimColor, CoreColor, haloColor);

    vec4 finalColor = computeSurfaceBrightness(surfaceDist, RimColor, CoreColor);
    finalColor = applyBloom(finalColor, surfaceDist, haloColor);

    fragColor = finalColor;
    fragBloom = finalColor / 7.65;
}
