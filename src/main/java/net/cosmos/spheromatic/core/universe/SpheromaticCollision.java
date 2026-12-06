package net.cosmos.spheromatic.core.universe;

import net.cosmos.spheromatic.SpheromaticMod;
import net.distant.cosmos.api.universe.collision.CosmosCollision;
import net.distant.cosmos.api.universe.collision.CosmosCollisionHook;
import net.distant.cosmos.core.client.render.universe.debug.BoundRenderer;
import net.minecraft.world.phys.Vec3;
import net.soul.shade.api.shard.Color;
import org.joml.Matrix4f;
import org.joml.Vector3f;

public final class SpheromaticCollision implements CosmosCollisionHook {

    public static final String NAMESPACE = SpheromaticMod.MODID;

    public static final SpheromaticCollision INSTANCE = new SpheromaticCollision();

    private static volatile boolean sphereEntry = true;
    private static volatile boolean discRing = true;
    private static volatile boolean ringShardSwitch = true;

    // scratch vectors reused by inRingZone, the singleton isnt thread safe becuase of them
    private final Vector3f ringPlaneNormal = new Vector3f();
    private final Vector3f ringAxisX = new Vector3f();
    private final Vector3f ringAxisZ = new Vector3f();

    private SpheromaticCollision(){}

    public static void register() {
        CosmosCollision.register(INSTANCE);
    }

    public static boolean isSphereEntry() {
        return sphereEntry;
    }

    public static void setSphereEntry(boolean enabled) {
        sphereEntry = enabled;
    }

    public static boolean isDiscRing() {
        return discRing;
    }

    public static void setDiscRing(boolean enabled) {
        discRing = enabled;
    }

    public static boolean isRingShardSwitch() {
        return ringShardSwitch;
    }

    public static void setRingShardSwitch(boolean enabled) {
        ringShardSwitch = enabled;
    }

    @Override
    public boolean handlesEntry() {
        return sphereEntry;
    }

    @Override
    public boolean cubical() {
        return false;
    }

    @Override
    public boolean insidePlanet(Vector3f point, Vector3f center, float radius) {
        if (radius <= 0f) {
            return false;
        }
        // plain sphere test instead of the cube box from PlanetEntry
        return point.distanceSquared(center) <= radius * radius;
    }

    @Override
    public boolean drawEntryBounds(Vector3f position,
                                   float size,
                                   Color color,
                                   Matrix4f viewMat,
                                   Matrix4f projMat) {
        if (!sphereEntry) return false;
        BoundRenderer.drawSphere(new Vec3(position.x, position.y, position.z), size, color, viewMat, projMat);
        return true;
    }

    @Override
    public boolean handlesRingZone() {
        return discRing;
    }

    @Override
    public boolean inRingZone(Vector3f delta,
                              Matrix4f modelMat,
                              float innerRad,
                              float outerRad,
                              float sphereRad,
                              float ringHt) {
        // ring is a flat disc: first how far from its plane, then how far from the center inside the plane, both padded by sphereRadius
        ringPlaneNormal.set(0f, 1f, 0f);
        modelMat.transformDirection(ringPlaneNormal).normalize();

        float halfRingHeight= ringHt / 2f;
        float distanceFromPlane = delta.dot(ringPlaneNormal);
        if (Math.abs(distanceFromPlane) > sphereRad + halfRingHeight) return false;

        ringAxisX.set(1f, 0f, 0f);
        modelMat.transformDirection(ringAxisX).normalize();
        ringAxisZ.set(0f, 0f, 1f);
        modelMat.transformDirection(ringAxisZ).normalize();
        float localAlongX = delta.dot(ringAxisX);
        float localAlongZ = delta.dot(ringAxisZ);
        // System.out.println("lz: " + lz);
        float distanceFromRingCenter = (float) Math.sqrt(localAlongX * localAlongX + localAlongZ*localAlongZ);

        if (distanceFromRingCenter > outerRad + sphereRad) {
            return false;
        }
        if(distanceFromRingCenter < innerRad - sphereRad) return false;

        return true;
    }


    @Override
    public String ringShapeNamespace(String renderNamespace){
        // only swaps the ring shape namespace for our own render namespace
        if(ringShardSwitch && NAMESPACE.equals(renderNamespace)) return NAMESPACE;
        return null;
    }
}