package net.cosmos.spheromatic.core.universe;

import net.cosmos.spheromatic.SpheromaticMod;
import net.distant.cosmos.api.universe.render.lod.CosmosLOD;
import net.distant.cosmos.api.universe.render.lod.CosmosLODHook;
import net.minecraft.resources.ResourceLocation;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

public final class SpheromaticLOD implements CosmosLODHook {

    public static final String NAMESPACE = SpheromaticMod.MODID;

    public static final SpheromaticLOD INSTANCE = new SpheromaticLOD();

    private static final String SPHERE = "shape/sphere";
    private static final String SPHERE_UV = "shape/sphere_uv";
    private static final int MAX_LOD = 5;

    // cache so the lod shard names arent rebuilt evry call, index is the lod tier
    private final Map<ResourceLocation, ResourceLocation[]> cache = new ConcurrentHashMap<>();

    private SpheromaticLOD(){}


    public static void register() {
        CosmosLOD.register(INSTANCE);
    }

    @Override
    // null = this hook dosent handle it (other namespace, other shape or lod too low)
    public ResourceLocation shardForLod(ResourceLocation baseShard, int lod) {
        if (!NAMESPACE.equals(baseShard.getNamespace())) return null;


        String path = baseShard.getPath();
        int firstLodTier;
        String shapeName;
        // plain sphere starts using lod shapes at lod 3, sphere_uv already at lod 2
        if (SPHERE.equals(path)) {
            firstLodTier = 3;
            shapeName = "sphere";
        } else if (SPHERE_UV.equals(path)) {
            firstLodTier = 2;
            shapeName = "sphere_uv";
        }else{
            return null;
        }

        // anything above MAX_LOD just uses the MAX_LOD shape
        int tier = Math.min(lod, MAX_LOD);
        if(tier < firstLodTier) return null;
        ResourceLocation[] tierShards=cache.computeIfAbsent(baseShard, baseShardKey -> new ResourceLocation[MAX_LOD + 1]);
        ResourceLocation lodShard = tierShards[tier];
        if(lodShard == null) {
            lodShard = new ResourceLocation(NAMESPACE, "shape/lod/" + shapeName + "_" + tier);
            tierShards[tier] = lodShard;
        }
        return lodShard;
    }
}