#ifndef SPHEROMATIC_BLACK_HOLE_INTERSECT
#define SPHEROMATIC_BLACK_HOLE_INTERSECT

struct Ray { vec3 origin; vec3 direction; };

vec3 rayAt(Ray ray, float rayDistance) { return rayDistance * ray.direction + ray.origin; }

// ray against the y = 0 plane, hit only counts inside the radius, -1 for a miss
float diskIntersect(Ray ray, float radius) {
    if (ray.direction.y == 0.0) return -1.0;

    float rayDistance = -ray.origin.y / ray.direction.y;
    if (rayDistance < 0.0) return -1.0;

    vec2 hit = ray.origin.xz + rayDistance * ray.direction.xz;
    return dot(hit, hit) <= radius * radius ? rayDistance : -1.0;
}

#endif