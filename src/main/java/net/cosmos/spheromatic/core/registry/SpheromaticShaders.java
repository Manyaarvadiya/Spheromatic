package net.cosmos.spheromatic.core.registry;

import net.cosmos.spheromatic.SpheromaticMod;
import net.distant.cosmos.api.universe.registry.shader.CosmosShader;
import net.distant.cosmos.api.universe.registry.shader.CosmosShaderManager;
import net.distant.cosmos.api.universe.registry.shader.CosmosShaderRegistry;

public class SpheromaticShaders {

    public static void registerBlackHole(){
        register(CosmosShader.BLACK_HOLE_PRESET);
        register(CosmosShader.BLACK_HOLE_TEMPERATURE);
        register(CosmosShader.BLACK_HOLE_WARP);
    }

    // the lod3 / lod5 variants get regsitered next to the normal one (star does the same)
    public static void registerAtmosphere() {
        register(CosmosShader.PLANET_ATMOSPHERE);
        register(CosmosShader.PLANET_ATMOSPHERE_LOD3);
        register(CosmosShader.PLANET_ATMOSPHERE_LOD5);
    }

    public static void registerStar(){
        register(CosmosShader.STAR_PRESET);
        register(CosmosShader.STAR_TEMPERATURE);

        register(CosmosShader.STAR_PRESET_LOD3);
        register(CosmosShader.STAR_PRESET_LOD5);
        register(CosmosShader.STAR_TEMPERATURE_LOD3);
        register(CosmosShader.STAR_TEMPERATURE_LOD5);
    }

    public static void registerRing(){
        register(CosmosShader.RING_FLAT);
        register(CosmosShader.RING_PARTICLE);
    }

    // loads our copy of the shader first, then points the cosmos key at it
    private static void register(CosmosShader cosmosShader){
        CosmosShaderRegistry.loadSingle(SpheromaticMod.MODID, cosmosShader.path());
        CosmosShaderManager.register(cosmosShader.key(), SpheromaticMod.MODID, cosmosShader.path());
    }
}