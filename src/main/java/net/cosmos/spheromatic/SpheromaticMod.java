package net.cosmos.spheromatic;

import net.cosmos.spheromatic.core.universe.SpheromaticCollision;
import org.apache.logging.log4j.Logger;
import org.apache.logging.log4j.LogManager;

import net.minecraftforge.fml.common.Mod;
import net.minecraftforge.common.MinecraftForge;

@Mod("spheromatic")
public class SpheromaticMod {
	public static final Logger LOGGER = LogManager.getLogger(SpheromaticMod.class);

	public static final String MODID = "spheromatic";


	public SpheromaticMod(){
		MinecraftForge.EVENT_BUS.register(this);
		SpheromaticCollision.register();
	}
}