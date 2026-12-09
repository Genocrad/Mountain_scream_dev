local AddPrefabPostInit = AddPrefabPostInit

GLOBAL.setfenv(1, GLOBAL)

local old_VisualGround = Map.IsVisualGroundAtPoint

function Map:IsVisualGroundAtPoint(x,y,z)
  if TheWorld.net.components.dungeonmapoverwatch and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) ~= nil and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) > TUNING.MS_CAVES_START then
    return true
  else
    return old_VisualGround(self, x,y,z)
  end
end

AddPrefabPostInit("cave", function(inst)
  local __index = getmetatable(inst.Map).__index
  
  local old_IsAboveGroundAtPoint = TheWorld.Map.IsAboveGroundAtPoint

  local function IsAboveGroundAtPoint(self, x,y,z, allow_water)
    if x > 1500 then -- Tau: Checking the level causes placers to lag. WHY?????????. Anyway, this will do for now.
      return true
    else
      return old_IsAboveGroundAtPoint(self, x,y,z, allow_water)
    end
  end
  __index.IsAboveGroundAtPoint = IsAboveGroundAtPoint
  
end)


