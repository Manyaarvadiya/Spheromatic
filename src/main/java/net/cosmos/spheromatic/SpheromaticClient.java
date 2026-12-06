package net.cosmos.spheromatic;

import net.cosmos.spheromatic.core.registry.SpheromaticShaders;
import net.cosmos.spheromatic.core.universe.SpheromaticLOD;
import net.minecraftforge.api.distmarker.Dist;
import net.minecraftforge.eventbus.api.SubscribeEvent;
import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.fml.event.lifecycle.FMLClientSetupEvent;

@Mod.EventBusSubscriber(bus = Mod.EventBusSubscriber.Bus.MOD, value = Dist.CLIENT)
public class SpheromaticClient {

    @SubscribeEvent
    public static void onClientSetup(FMLClientSetupEvent event) {
        SpheromaticShaders.registerRing();
        SpheromaticShaders.registerAtmosphere();
        SpheromaticShaders.registerStar();
        SpheromaticShaders.registerBlackHole();

        SpheromaticLOD.register();
        SpheromaticMod.LOGGER.info("[SpheromaticMod] LOD Hook Registered");
    }
}