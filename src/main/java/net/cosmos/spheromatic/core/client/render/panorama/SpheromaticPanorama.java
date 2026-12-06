package net.cosmos.spheromatic.core.client.render.panorama;

import net.cosmos.spheromatic.SpheromaticMod;
import net.distant.cosmos.CosmosCompat;
import net.distant.cosmos.api.universe.data.StarScape;
import net.distant.cosmos.api.universe.data.object.Atmosphere;
import net.distant.cosmos.api.universe.data.object.Planet;
import net.distant.cosmos.api.universe.data.object.Ring;
import net.distant.cosmos.api.universe.data.object.Star;
import net.distant.cosmos.api.universe.data.sky.Skybox;
import net.distant.cosmos.api.universe.render.panorama.Panorama;
import net.distant.cosmos.api.universe.render.panorama.PanoramaEngine;
import net.distant.cosmos.api.universe.render.panorama.PanoramaMusic;
import net.distant.cosmos.core.client.render.ship.ThrustRenderer;
import net.minecraft.world.phys.Vec3;
import net.minecraftforge.api.distmarker.Dist;
import net.minecraftforge.eventbus.api.SubscribeEvent;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.event.lifecycle.FMLClientSetupEvent;
import org.joml.Vector2f;
import org.joml.Vector3f;

@Mod.EventBusSubscriber(modid = SpheromaticMod.MODID, bus = Mod.EventBusSubscriber.Bus.MOD, value = {Dist.CLIENT})
public class SpheromaticPanorama {

    // this is a slightly different way to do the panorama , id say this is the proper way,
    // ill make this system proper and add json support later
    public static final String MOD_ID = CosmosCompat.SPHEROMATIC_ID;

    private static final Vector3f STAR_WORLD_POS = new Vector3f(0f,0f, 0f);
    // private static final Vector3f PLANET_WORLD_POS = new Vector3f(300000f, 0f, 0f);
    private static final Vector3f PLANET_WORLD_POS=new Vector3f(350000f, 0f, 0f);

    private static final Vector3f SIN_WORLD_POS = new Vector3f(290000f, 600f-12100f, -111000f);
    private static final Vector3f SIN_ROTATION = new Vector3f(18f, 1f, 3f);
    private static final float SIN_SCALE = 600f;

    private static final Vector3f CAM_SCENE_1 = new Vector3f(352900f, 3300f, -4700f);
    private static final Vector3f CAM_SCENE_2 = new Vector3f(355000f, -750f, -7700f);
    private static final Vector3f CAM_SCENE_3 = new Vector3f(290550f, -11350f, -110590f);

    // yaw, pitch in degrees, added on top of the look at the star direction
    private static final float[] AIM_OFFSET_1 = { -13.8899f, 4.1172f };
    private static final float[] AIM_OFFSET_2 = { 6.0000f, 4.1775f };
    private static final float[] AIM_OFFSET_3 = { -9.9997f, 12.2476f };

    // all the RING_ arrays line up, one entry per ring (8)
    private static final Vector2f[] RING_SCALES = new Vector2f[]{
            new Vector2f(12800f, 25000f),
            new Vector2f(26000f, 50000f),
            new Vector2f(50250f, 72000f),
            new Vector2f(76000f, 90000f),
            new Vector2f(101000f, 111000f),
            new Vector2f(112000f, 212000f),
            new Vector2f(220000f, 275000f),
            new Vector2f(280000f, 360000f),
    };
    private static final int[] RING_PARTICLE_COUNTS = new int[]{
            55000, 55000, 55000, 60000, 60000, 60000, 65000, 65000
    };
    private static final float[] RING_PARTICLE_SIZES = new float[]{
            95.5f, 109.5f, 106.5f, 117.5f, 119.5f, 120f, 123f, 125f
    };
    private static final float[] RING_PARTICLE_HEIGHTS = new float[]{
            80f, 63f, 70f, 60f, 60f, 60f, 60f, 60f
    };
    private static final float[] RING_PARTICLE_LODS = new float[]{
            4000f, 4000f, 4000f, 4500f, 4500f, 4500f, 5000f, 5000f
    };

    // [ship][scene], one position and one rotation per scene
    private static final Vec3[][] SHIP_POS = {
            {
                    new Vec3(-11.000, -6.800, -6.000),
                    new Vec3(-41.000, 56.636, 4.305),
                    new Vec3(117.462, -5.604, 127.436),
            },
            {
                    new Vec3(-10.891, -43.000, -63.768),
                    new Vec3(-11.385, 4.144, -15.962),
                    new Vec3(120.000, -72.000, 710.000),
            },
            {
                    new Vec3(0.048, 9.628, -144.616),
                    new Vec3(-7.590, 26.810, -100.000),
                    new Vec3(-7.158, 2.945, 20.363),
            },
    };

    private static final Vec3[][] SHIP_ROT = {
            {
                    new Vec3(-1.847, -96.353, -21.200),
                    new Vec3(-1.847, -96.353, -21.200),
                    new Vec3(-1.847, -96.353, -21.200),
            },
            {
                    new Vec3(21.056, 40.000, 28.800),
                    new Vec3(21.056, 40.000, 28.800),
                    new Vec3(21.056, 40.000, 28.800),
            },
            {
                    new Vec3(-10.343, 123.662, -39.000),
                    new Vec3(-10.343, 123.662, -39.000),
                    new Vec3(-10.343, 123.662, -39.000),
            },
    };

    @SubscribeEvent
    public static void onClientSetup(FMLClientSetupEvent event) {
        event.enqueueWork(SpheromaticPanorama::register);
    }

    public static void register(){
        if (!CosmosCompat.isLoaded(MOD_ID)) {
            return;
        }
        PanoramaEngine.register(build());
    }

    public static void unregister(){
        PanoramaEngine.unregister(MOD_ID);
    }

    public static Panorama build() {
        StarScape starScape = new StarScape("B1400 Centauri");
        starScape.dimensionId = "cosmos:b1400_centauri";

        Skybox sky = new Skybox();
        sky.type = Skybox.Type.PRE;
        sky.shape = Skybox.Shape.CLASSIC;
        sky.seed = 5L;
        sky.coreColor = new Vector3f(1.0f,0.9176f, 0.9020f);
        sky.middleColor = new Vector3f(0.8353f, 0.6471f, 0.2980f);
        sky.edgeColor = new Vector3f(0.8000f, 0.3216f, 0.0627f);
        sky.distance = 0.435f;
        starScape.skybox = sky;

        Vector3f planetRotation = new Vector3f(-7f, 2f, -2f);


        Vector3f starRel1 = relativeTo(STAR_WORLD_POS, CAM_SCENE_1);
        Vector3f starRel2 = relativeTo(STAR_WORLD_POS, CAM_SCENE_2);
        Vector3f starRel3 = relativeTo(STAR_WORLD_POS, CAM_SCENE_3);

        Vector3f sinRel1 = relativeTo(SIN_WORLD_POS, CAM_SCENE_1);
        Vector3f sinRel2 = relativeTo(SIN_WORLD_POS, CAM_SCENE_2);
        Vector3f sinRel3 = relativeTo(SIN_WORLD_POS, CAM_SCENE_3);

        float[] aim1 = Panorama.Scene.lookAtYawPitch(starRel1, AIM_OFFSET_1[0], AIM_OFFSET_1[1]);
        float[] aim2 = Panorama.Scene.lookAtYawPitch(starRel2, AIM_OFFSET_2[0], AIM_OFFSET_2[1]);
        float[] aim3 = Panorama.Scene.lookAtYawPitch(starRel3, AIM_OFFSET_3[0], AIM_OFFSET_3[1]);

        // unwrapYawDeg keeps yaw2 and yaw3 close to the one before, so the blend doesnt spin the long way round
        float yaw1 = (float) Math.toDegrees(aim1[0]);
        float yaw2 = Panorama.Scene.unwrapYawDeg(yaw1, (float) Math.toDegrees(aim2[0]));
        float yaw3 = Panorama.Scene.unwrapYawDeg(yaw2, (float) Math.toDegrees(aim3[0]));
        float pitch1 = (float) Math.toDegrees(aim1[1]);
        float pitch2 = (float) Math.toDegrees(aim2[1]);
        float pitch3 = (float) Math.toDegrees(aim3[1]);
        // System.out.println("pitch3: " + pitch3);

        // todo: the 3 scenes are the same shit except for the camera, could be a loop
        Panorama.Scene scene1 = new Panorama.Scene(
                yaw1, pitch1,
                starRel1, new Vector3f(19f, -35f, 5f), 15500f, 4400f, 1.4f,
                relativeTo(PLANET_WORLD_POS, CAM_SCENE_1), planetRotation, 6200f,
                RING_SCALES, RING_PARTICLE_COUNTS
        ).withMoon(sinRel1, SIN_ROTATION, SIN_SCALE);

        Panorama.Scene scene2 = new Panorama.Scene(
                yaw2, pitch2,
                starRel2, new Vector3f(19f, -35f, 5f), 15500f, 4400f, 1.4f,
                relativeTo(PLANET_WORLD_POS, CAM_SCENE_2), planetRotation, 6200f,
                RING_SCALES, RING_PARTICLE_COUNTS
        ).withMoon(sinRel2, SIN_ROTATION, SIN_SCALE);


        Panorama.Scene scene3 = new Panorama.Scene(
                yaw3, pitch3,
                starRel3, new Vector3f(19f, -35f, 5f), 15500f, 4400f, 1.4f,
                relativeTo(PLANET_WORLD_POS, CAM_SCENE_3), planetRotation, 6200f,
                RING_SCALES, RING_PARTICLE_COUNTS
        ).withMoon(sinRel3, SIN_ROTATION, SIN_SCALE);


        Star star = new Star();
        star.path = "j1407";
        star.temperature(scene1.starTemperatureK);
        star.luminosity = scene1.starLuminosity;
        star.model.position.set(scene1.starPosition);
        star.model.rotation.set(scene1.starRotation);
        star.model.scale = scene1.starScale;
        starScape.put(star);

        Planet planet = new Planet();
        planet.path = "j1407b";
        planet.model.position.set(scene1.planetPosition);
        planet.model.rotation.set(scene1.planetRotation);
        planet.model.scale = scene1.planetScale;
        planet.model.setShard("cosmos", "spheromatic:shape/sphere_uv");
        planet.textures.albedo = "cosmos:textures/universe/system/b1400_centauri/j1407b/albedo.png";
        planet.textures.flow = "cosmos:textures/universe/system/b1400_centauri/j1407b/flow.png";
        planet.textures.emitDay = true;
        planet.textures.emitNight = false;
        planet.textures.emitStrength = 0.34f;

        planet.atmosphere = new Atmosphere();
        planet.atmosphere.falloff = 8.73f;
        planet.atmosphere.scatter = 15.6f;
        planet.atmosphere.wavelength = new Vector3f(456f, 500f, 620f);

        for(int i = 0; i < RING_SCALES.length; i++){
            Ring ringLayer = new Ring();
            ringLayer.name = "Ring " + (i + 1);
            ringLayer.rotation.set(scene1.planetRotation);
            ringLayer.scale.set(RING_SCALES[i]);
            ringLayer.texture = "cosmos:textures/universe/system/b1400_centauri/j1407b/ring" + (i + 1) + ".png";
            ringLayer.particleCount = RING_PARTICLE_COUNTS[i];
            ringLayer.particleSize = RING_PARTICLE_SIZES[i];
            ringLayer.particleHeight = RING_PARTICLE_HEIGHTS[i];
            ringLayer.particleLod = RING_PARTICLE_LODS[i];
            ringLayer.particleTexture = "cosmos:textures/universe/system/b1400_centauri/j1407b/particle.png";
            planet.addRing(ringLayer);
        }
        starScape.put(planet);

        Planet sinMoon = new Planet();
        sinMoon.path = "sin";
        sinMoon.planetType = Planet.Type.NORMAL;
        sinMoon.model.position.set(scene1.moonPosition);
        sinMoon.model.rotation.set(SIN_ROTATION);
        sinMoon.model.scale = SIN_SCALE;
        sinMoon.model.setShard("cosmos", "spheromatic:shape/sphere");
        sinMoon.textures.albedo = "cosmos:textures/universe/system/b1400_centauri/sin/albedo.png";
        sinMoon.textures.normal = "cosmos:textures/universe/system/b1400_centauri/sin/normal.png";
        sinMoon.textures.emitDay = true;
        sinMoon.textures.emitNight = false;
        sinMoon.textures.emitStrength = 0.6f;

        sinMoon.atmosphere = new Atmosphere();
        sinMoon.atmosphere.falloff = 8.61f;
        sinMoon.atmosphere.scatter = 23.5f;
        sinMoon.atmosphere.wavelength = new Vector3f(636f, 796f, 832f);

        starScape.put(sinMoon);

        Panorama centauriPanorama=new Panorama(MOD_ID, "B1400 Centauri", starScape)
                .star(star)
                .planet(planet)
                .moon(sinMoon)
                .thrust(ThrustRenderer.ThrustType.FRONTIER)
                .music(new PanoramaMusic("spheromatic:panorama.spheromatic").volume(0.8f).fade(4f, 3f, 1f));
        centauriPanorama.addScene(scene1).addScene(scene2).addScene(scene3);

        for (int i=0; i < SHIP_POS.length; i++) {
            centauriPanorama.addShip(Panorama.Ship.perScene(SHIP_POS[i].clone(), SHIP_ROT[i].clone()));
        }
        return centauriPanorama;
    }

    // scenes are camera relative, so the camera sits at 0 0 0 and its world pos gets subtracted
    private static Vector3f relativeTo(Vector3f worldPos, Vector3f camWorldPos) {
        return new Vector3f(worldPos).sub(camWorldPos);
    }
}