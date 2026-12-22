local AddPrefabPostInit = AddPrefabPostInit

local ENV = env
GLOBAL.setfenv(1, GLOBAL)

local function onterraformingfinished(inst)
  local spawner = inst.components.dungeonwallspawner
  if spawner.generated or spawner.generating then
    return
  end
  spawner.generating = true
  inst.components.dungeonwallspawner:SpawnMainEntrance()
  local x, y = TheWorld.net.components.dungeonmapoverwatch:GetPointForLevel(11)
  inst.components.dungeonwallspawner:SpawnCaveLayout(x,y-120, 20, 4, 11)
  local x, y = TheWorld.net.components.dungeonmapoverwatch:GetPointForLevel(12)
  inst.components.dungeonwallspawner:SpawnCaveLayout(x,y-120, 30, 6, 12)
  -- SpawnWallsAroundPoint(level, wall, size, normal_tile, technical_tile)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(2, "", 65, WORLD_TILES.MS_MOUNTAIN_LOW_2, WORLD_TILES.MS_MOUNTAIN_LOW_2_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(3, "", 45, WORLD_TILES.MS_MOUNTAIN_LOW_2, WORLD_TILES.MS_MOUNTAIN_LOW_2_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(4, "", 35, WORLD_TILES.MS_MOUNTAIN_LOW_2, WORLD_TILES.MS_MOUNTAIN_LOW_2_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(5, "_high", 35, WORLD_TILES.MS_MOUNTAIN_HIGH, WORLD_TILES.MS_MOUNTAIN_HIGH_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(6, "_high", 35, WORLD_TILES.MS_MOUNTAIN_HIGH, WORLD_TILES.MS_MOUNTAIN_HIGH_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(7, "_snow", 25, WORLD_TILES.MS_PERMAFROST, WORLD_TILES.MS_PERMAFROST_TECHNICAL)
  inst.components.dungeonwallspawner:SpawnArenaTeleporter()
  inst.components.dungeonwallspawner:SpawnWallsAroundPoint(8, "_snow", 25, WORLD_TILES.MS_PERMAFROST, WORLD_TILES.MS_PERMAFROST_TECHNICAL)

  inst.components.dungeonwallspawner:SpawnClouds()
  -- Now terraforming ended, sync client/host
  TheWorld.net.components.dungeonmapoverwatch._level_limits_xp:set(TheWorld.net.components.dungeonmapoverwatch.level_limits_xp)
  TheWorld.net.components.dungeonmapoverwatch._level_limits_xn:set(TheWorld.net.components.dungeonmapoverwatch.level_limits_xn)
  TheWorld.net.components.dungeonmapoverwatch._level_limits_yn:set(TheWorld.net.components.dungeonmapoverwatch.level_limits_yn)
  TheWorld.net.components.dungeonmapoverwatch._level_limits_yp:set(TheWorld.net.components.dungeonmapoverwatch.level_limits_yp)
  -- After walls: decorate configured floors (level 1–2 green foothills for now).
  if inst.components.dungeoncontentspawner ~= nil then
    inst.components.dungeoncontentspawner:SpawnConfiguredLevels()
  end

  spawner.generated = true
  spawner.generating = nil
  inst:RemoveEventCallback("terraforming_finished", inst.onterraformingfinished)
end

AddPrefabPostInit("cave", function(inst)
    
  inst:AddTag("mountain_scream_dungeons")
  require("mountainlighting").Initialize(inst)
  
    inst.Map:AddTileCollisionSet(
        COLLISION.MS_CLOUDS,
        TileGroups.MS_CLOUDS, false,
        TileGroups.MS_CLOUDS, true,
        0, 64
    )
    -- inst.Map:AddTileCollisionSet(
    --     COLLISION.WORLD,
    --     TileGroups.MS_TECHNICAL, true,
    --     TileGroups.MS_TECHNICAL, false,
    --     0.15, 64
    -- )
    -- inst.Map:AddTileCollisionSet(
    --     COLLISION.SMALLOBSTACLES,
    --     TileGroups.MS_TECHNICAL, true,
    --     TileGroups.MS_TECHNICAL, false,
    --     0.4, 64
    -- )
 if not TheNet:IsDedicated() then
    inst:AddComponent("ms_dynamicmusic")
    inst.entity:AddWaveComponent()
    inst.WaveComponent:SetWaveParams(13.5, 2.5, -3)    			-- wave texture u repeat, forward distance between waves
    inst.WaveComponent:SetWaveSize(80, 3.5)							-- wave mesh width and height
    inst.WaveComponent:SetWaveMotion(.3, .5, .35) 
    inst.WaveComponent:SetWaveTexture(resolvefilepath("images/wave_null.tex"))
    inst.WaveComponent:SetWaveEffect("shaders/waves.ksh")
  end
  inst.wavemanager_on = false
  inst:ListenForEvent("wavemanager_off", function(inst)
    if not TheNet:IsDedicated() then
      inst.WaveComponent:SetWaveTexture(resolvefilepath("images/wave_null.tex"))
      inst.Map:SetUndergroundFadeHeight(5)
      inst.wavemanager_on = false
    end
  end)
  inst:ListenForEvent("wavemanager_on", function(inst)
    if not TheNet:IsDedicated() then
      inst.WaveComponent:SetWaveTexture(resolvefilepath("images/wave_clouds.tex"))
      inst.Map:SetUndergroundFadeHeight(0)
      inst.wavemanager_on = true
    end
  end)
  if not TheWorld.ismastersim then
    return inst
  end
  inst:AddComponent("bonestructurerespawner")
  inst:AddComponent("dungeonwallspawner")
  inst:AddComponent("dungeoncontentspawner")
  inst:AddComponent("mountainbutterflyspawner")
  inst:AddComponent("ms_birdspawner")
  inst:AddComponent("avalanchecontroller")
  inst:AddComponent("mountainscreamerspawner")
  inst:AddComponent("bonefurniturewatcher")
  
  inst.onterraformingfinished = onterraformingfinished
  inst:ListenForEvent("terraforming_finished", inst.onterraformingfinished)


end)

AddPrefabPostInit("cave_network", function(inst)
  inst:AddComponent("dungeonmapoverwatch")    
end)


