#version 330 core
#define STAGE_VERTEX
#include "cosmos:universe/planet/ring/flat/varying"

in vec3 Position;

uniform mat4 ModelMat;
uniform mat3 NormalMat;
uniform mat4 ViewMat;
uniform mat4 ProjMat;

uniform float OutScale;
uniform float InRatio;

void main(){
    // the mesh is a thin poligon band, outer vertices stay where the shard puts them, inner ones go to the real inner radius
    float shardRadius = length(Position.xz);
    vec2 direction = Position.xz / max(shardRadius, 1e-6);
    float uvRadius = shardRadius > 0.4 ? shardRadius : InRatio*0.5;
    vec2 uvPosition = direction * uvRadius;


    vec4 modelPos = ModelMat * vec4(uvPosition.x * OutScale, 0.0, uvPosition.y * OutScale, 1.0);

    io.uv = uvPosition;
    io.normal = normalize(NormalMat * vec3(0.0, 1.0, 0.0));
    io.fragpos = modelPos.xyz;

    vec4 viewPos = ViewMat * modelPos;
    io.depth = max(-viewPos.z, 1e-3);

    gl_Position = ProjMat * viewPos;
}
