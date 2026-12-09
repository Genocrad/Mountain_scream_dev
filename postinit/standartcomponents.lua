
local ENV = env
GLOBAL.setfenv(1, GLOBAL)

-- Let's just pray they do not change this. Or im kinda fucked, lol.

local old_MakeCharacterPhysics = MakeCharacterPhysics

function MakeCharacterPhysics(inst, mass, rad, ...)
  if TheWorld:HasTag("mountain_scream_dungeons") then
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
    phys:SetCapsule(rad, 1)
    phys:SetCollisionMask(
      COLLISION.WORLD,
      COLLISION.OBSTACLES,
      COLLISION.SMALLOBSTACLES,
      COLLISION.CHARACTERS,
      COLLISION.GIANTS
    )
    if TheWorld.ismastersim then
      phys:SetCollisionMask(
      COLLISION.WORLD,
      COLLISION.OBSTACLES,
      COLLISION.SMALLOBSTACLES,
      COLLISION.CHARACTERS,
      COLLISION.GIANTS,
      COLLISION.MS_CLOUDS
      )  
      if inst and inst:HasTag("player") then
        phys:SetCollisionMask(
      COLLISION.WORLD,
      COLLISION.OBSTACLES,
      COLLISION.SMALLOBSTACLES,
      COLLISION.CHARACTERS,
      COLLISION.GIANTS
      )  
      end
    end
    return phys
  else
    return old_MakeCharacterPhysics(inst, mass, rad, ...)
  end
end

local old_ChangeToCharacterPhysics = ChangeToCharacterPhysics

function ChangeToCharacterPhysics(inst, mass, rad, ...)
  if TheWorld:HasTag("mountain_scream_dungeons") then
    local phys = inst.Physics
    if mass then
        phys:SetMass(mass)
        phys:SetFriction(0)
        phys:SetDamping(5)
    end
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
    if TheWorld.ismastersim then
      phys:SetCollisionMask(
        COLLISION.WORLD,
        COLLISION.OBSTACLES,
        COLLISION.SMALLOBSTACLES,
        COLLISION.CHARACTERS,
        COLLISION.GIANTS,
        COLLISION.MS_CLOUDS
      )
    else
      phys:SetCollisionMask(
        COLLISION.WORLD,
        COLLISION.OBSTACLES,
        COLLISION.SMALLOBSTACLES,
        COLLISION.CHARACTERS,
        COLLISION.GIANTS
      )
    end
    if rad then
        phys:SetCapsule(rad, 1)
    end
    return phys
  else
    old_ChangeToCharacterPhysics(inst, mass, rad, ...)
  end
end

local old_MakeGiantCharacterPhysics = MakeGiantCharacterPhysics

function MakeGiantCharacterPhysics(inst, mass, rad, ...)
  if TheWorld:HasTag("mountain_scream_dungeons") then
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.GIANTS)
	
    if TheWorld.ismastersim then
      phys:SetCollisionMask(
        COLLISION.WORLD,
        COLLISION.OBSTACLES,
        COLLISION.CHARACTERS,
        COLLISION.GIANTS,
        COLLISION.MS_CLOUDS
      )
    else
      phys:SetCollisionMask(
        COLLISION.WORLD,
        COLLISION.OBSTACLES,
        COLLISION.CHARACTERS,
        COLLISION.GIANTS
      )
    end
    if rad then
        phys:SetCapsule(rad, 1)
    end
    return phys
  else
    old_MakeGiantCharacterPhysics(inst, mass, rad, ...)
  end
end

local old_MakeGhostPhysics = MakeGhostPhysics

function MakeGhostPhysics(inst, mass, rad, ...)
  if TheWorld:HasTag("mountain_scream_dungeons") then
    local phys = inst.entity:AddPhysics()
    phys:SetMass(mass)
    phys:SetFriction(0)
    phys:SetDamping(5)
    phys:SetCollisionGroup(COLLISION.CHARACTERS)
    if TheWorld.ismastersim then
    phys:SetCollisionMask(
      TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
      --COLLISION.OBSTACLES,
      COLLISION.CHARACTERS,
      COLLISION.GIANTS,
      COLLISION.MS_CLOUDS
    )
    else
      phys:SetCollisionMask(
      TheWorld:CanFlyingCrossBarriers() and COLLISION.GROUND or COLLISION.WORLD,
      --COLLISION.OBSTACLES,
      COLLISION.CHARACTERS,
      COLLISION.GIANTS
    )
    end
    phys:SetCapsule(rad, 1)
    return phys
  else
    old_MakeGhostPhysics(inst, mass, rad, ...)
  end
end

local old_IsTeleportingPermittedFromPointToPoint = IsTeleportingPermittedFromPointToPoint

local function IsMsTechnicalTile(tile)
  return tile == WORLD_TILES.VOID_TECHNICAL or
         tile == WORLD_TILES.MS_MOUNTAIN_LOW_TECHNICAL or
         tile == WORLD_TILES.MS_MOUNTAIN_LOW_2_TECHNICAL or
         tile == WORLD_TILES.MS_MOUNTAIN_HIGH_TECHNICAL or
         tile == WORLD_TILES.MS_PERMAFROST_TECHNICAL
end

local type_to_points = {
  ["tri"] = {{13,-20}, {13,-9}, {0,0}, {-13,-9}, {-13,-20}, {13,-20}},
  ["round"] = {{-13,-20}, {-13,-8}, {-7,0}, {7,0}, {13,-8}, {13,-20}, {-13,-20}},
  ["rect"] = { {-13,-20}, {-13,0}, {13,0}, {13,-20}, {-13,-20}},
}

function IsTeleportingPermittedFromPointToPoint(fx, fy, fz, tx, ty, tz, ...)
  local map = TheWorld.Map

  if IsMsTechnicalTile(TheWorld.Map:GetTileAtPoint(tx, ty, tz)) then
    return false
  end
  if TheWorld.Map:GetTileAtPoint(tx, ty, tz) == WORLD_TILES.MS_CAVE_FLOOR then
    local floor = TheSim:FindEntities(tx, ty, tz, 20, {"ms_focalpoint_floor"})
    floor = floor[1]
    if floor then
      local floor_type = string.gsub(tostring(floor.prefab), "cave_floor_7x5_", "")
      local floor_x, _, floor_z = floor.Transform:GetWorldPosition()
      for j=1, #type_to_points[floor_type]-1 do
        if math2d.LineIntersectsLine(type_to_points[floor_type][j][1], type_to_points[floor_type][j][2], type_to_points[floor_type][j+1][1], type_to_points[floor_type][j+1][2],
         tx-floor_x, tz-floor_z , 0, -10.75) then
          return false
        end
      end
    end
  end
  return old_IsTeleportingPermittedFromPointToPoint(fx, fy, fz, tx, ty, tz, ...)
end

function IsInstInMSOverWorld(inst)  
  if inst.components.dungeonplayertracker then
    return inst.components.dungeonplayertracker:IsInMsOverWorld()
  else
    local x,y,z = inst.Transform:GetWorldPosition()
    if TheWorld.net.components.dungeonmapoverwatch and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) ~= nil and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) <=  TUNING.MS_CAVES_START then
      return true
    end
  end
  return false
end

function IsInstInMSCaves(inst)  
  if inst.components.dungeonplayertracker then
    return inst.components.dungeonplayertracker:IsInMsCave()
  else
    local x,y,z = inst.Transform:GetWorldPosition()
    if TheWorld.net.components.dungeonmapoverwatch and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) ~= nil and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) > TUNING.MS_CAVES_START then
      return true
    end
    return false
  end
end

function IsInstInMSLevel(inst)  
  if inst.components.dungeonplayertracker then
    return inst.components.dungeonplayertracker:IsInMsLevel()
  else
    local x,y,z = inst.Transform:GetWorldPosition()
    if TheWorld.net.components.dungeonmapoverwatch and TheWorld.net.components.dungeonmapoverwatch:GetNearestLevel(x,y,z) ~= nil then
      return true
    end
    return false
  end
end

local function OnRemove(inst)
  if TheWorld.components.bonefurniturewatcher then 
    TheWorld.components.bonefurniturewatcher:RemovePoint(inst)
  end
end
-- Tau: TO DO maybe add tuning values to each furniture type?
function AddSelfToFurnitureWatcher(inst)
  inst:DoTaskInTime(0, function(inst)
    if TheWorld.components.bonefurniturewatcher then 
      TheWorld.components.bonefurniturewatcher:AddPoint(inst, TUNING.DAPPERNESS_MED_LARGE)
    end
    if not inst.OnRemove then
      inst.OnRemove = function(inst) 
        if TheWorld.components.bonefurniturewatcher then 
          TheWorld.components.bonefurniturewatcher:RemovePoint(inst)
        end
      end
    else 
      local old_remove = inst.OnRemove
      inst.OnRemove = function(inst) 
        if TheWorld.components.bonefurniturewatcher then 
          TheWorld.components.bonefurniturewatcher:RemovePoint(inst)
        end
        old_remove(inst)
      end
    end
  end)
end