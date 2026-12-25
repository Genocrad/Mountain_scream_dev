local assets =
{
    Asset("ANIM", "anim/ms_crystal_shocker.zip"),
    Asset("ANIM", "anim/ms_crystal_spike.zip"),
}

local prefabs =
{
    "fishmeat_small",
    "lightbulb",
    "slurtle_shellpieces",
    "lightcrabcorpse",
}

local brain = require("brains/ms_crystal_shockerbrain")

local INCLUDE_TAGS = { "_combat" }

local EXCLUDE_TAGS = { "groundspike", "flying", "shadow", "ghost", "playerghost", "FX", "NOCLICK", "DECOR", "INLIMBO", "ms_crystal_shocker"}

local function DoDamage(inst, OnIgnite)
    local x, y, z = inst.Transform:GetWorldPosition()
    local ents = TheSim:FindEntities(x, 0, z, 1, INCLUDE_TAGS, EXCLUDE_TAGS)
    for i, v in ipairs(ents) do
        if v:IsValid() then
            if v.components.combat ~= nil
            and v.components.health ~= nil
            and not v.components.health:IsDead() then
                if v.components.locomotor == nil then
                    v.components.health:Kill()
                elseif inst.components.combat:IsValidTarget(v) then
                    inst.components.combat:DoAttack(v)
                end
            end
        end
    end
end

local function crystalfn()
  local inst = CreateEntity()

  inst.entity:AddTransform()
  inst.entity:AddAnimState()
  inst.entity:AddSoundEmitter()
  inst.entity:AddPhysics()
  inst.entity:AddNetwork()

  inst.AnimState:SetBank("deerclops_icespike")
  inst.AnimState:SetBuild("ms_crystal_spike")
  inst.AnimState:PlayAnimation("spike1")
  inst:AddTag("notarget")
  inst:AddTag("hostile")
  inst:AddTag("groundspike")

  inst:AddTag("object")
  inst:AddTag("stone")
  
  inst.entity:SetPristine()

  if not TheWorld.ismastersim then
    return inst
  end
  
  inst:AddComponent("combat")
  inst.components.combat:SetDefaultDamage(TUNING.MS_CRYSTAL_SHOCKER.DAMAGE)
  inst:DoTaskInTime(0.1, DoDamage)
  inst.persists = false

  return inst
end


local TARGET_MUST_TAGS = { "_combat", "character" }
local TARGET_CANT_TAGS = { "INLIMBO" }

local function IsValidTarget(guy, inst)
    return (not guy:HasTag("monster") or guy:HasTag("player")) and inst.components.combat:CanTarget(guy)
end

local function RetargetFn(inst)
  return FindEntity(inst, 16, IsValidTarget, TARGET_MUST_TAGS, TARGET_CANT_TAGS) --TO DO: REPLACE LATER
end

local function OnNewTarget(inst)
  inst:PushEvent("timerdone", {name = "start_charge"})   
end

local function KeepTargetFn(inst, target)
  
  if inst.components.timer and not inst.components.timer:TimerExists("start_charge") then
    inst.components.timer:StartTimer("start_charge", TUNING.MS_CRYSTAL_SHOCKER.SHOCKER_START_TIMER + math.random() * 7)
  end
  return target.components.health ~= nil and not target.components.health:IsDead()
end

local function ShouldWake(inst)
    return true
end

local function spawn_fx(inst, data)
    if not data then
        return
    end

    local spike = SpawnPrefab("sinkhole_spawn_fx_1")
    spike.Transform:SetPosition(data.x + (data.x1 - data.x) * data.count / data.max, 0, data.z + (data.z1 - data.z) * data.count / data.max)
end


local function spawn_tri_fx(inst, data)
    if not data then
        return
    end
    local x,z,x1,z1,x2,z2 = data.x, data.z, data.x1, data.z1, data.x2, data.z2  
    local distx1, distz1, distx2, distz2 = (x1 - x), (z1 - z), (x2 - x), (z2 - z)
    local dist1, dist2 = math.sqrt(distx1 * distx1 + distz1 * distz1), math.sqrt(distx2 * distx2 + distz2 * distz2)
    --if dist1 < dist2 then
      for i = 0, dist1 do
        for j = 0, dist2 * (dist1 - i) / dist1 do
          local spike = SpawnPrefab("ms_crystal_damage")
          spike.Transform:SetPosition(x + (distx1 * i / dist1 ) + (distx2 * j / dist2), 0, z + (distz1 * i / dist1) + (distz2 * j / dist2))
        end
      end
    --end
    
end

local function scheduletasks(inst, x, x1, x2, z, z1, z2, ally1, ally2)    
  local dist1, dist2 = math.sqrt((x1-x)*(x1-x) + (z1-z)*(z1-z)), math.sqrt((x2-x)*(x2-x) + (z2-z)*(z2-z))
    
  for i = 0, dist1 do
    inst:DoTaskInTime(0.4 + 0.1 * i, spawn_fx, {x = x, z= z, x1 = x1, z1 = z1, count = i, max = dist1})
  end
  for i = 0, dist2 do
    inst:DoTaskInTime(0.4 + 0.1 * i, spawn_fx, {x = x, z= z, x1 = x2, z1 = z2, count = i, max = dist2})
  end
    
  local time_until_damage = math.max(dist1, dist2) * 0.1 + 0.5
  inst:DoTaskInTime(time_until_damage, spawn_tri_fx, {x = x, z= z, x1 = x1, z1 = z1, x2 = x2, z2 = z2})
  inst:DoTaskInTime(time_until_damage+0.2, function(inst) 
    inst.sg:GoToState("idle") 
    if ally1 then ally1.sg:GoToState("idle") end
    if ally2 then ally2.sg:GoToState("idle") end
  end)
end

local type_to_points = {
  ["tri"] = {{13,-20}, {13,-9}, {0,0}, {-13,-9}, {-13,-20}, {13,-20}},
  ["round"] = {{-13,-20}, {-13,-8}, {-7,0}, {7,0}, {13,-8}, {13,-20}, {-13,-20}},
  ["rect"] = { {-13,-20}, {-13,0}, {13,0}, {13,-20}, {-13,-20}},
}

local function CheckValidPoint(x,z)
  if TileGroupManager:IsLandTile(TheWorld.Map:GetTileAtPoint(x,0,z)) then
    for k,v in pairs(MS_FOCALPOINT_FLOORS) do
      local x1, _, z1 = v.Transform:GetWorldPosition()
      if math.abs(x1-x) < 20 and math.abs(z1-z) < 20 then
        -- now check if we are inside.
        local floor_type = string.gsub(v.prefab, "cave_floor_7x5_", "")
        for j=1, #type_to_points[floor_type]-1 do
          if math2d.LineIntersectsLine(type_to_points[floor_type][j][1], type_to_points[floor_type][j][2], type_to_points[floor_type][j+1][1], type_to_points[floor_type][j+1][2],
            x, z, 0, -10.75) then
              return false
          end
        end
        -- No collision, assume that it is true then
        return true
      end
    end
    -- No floor found, return 
    return true
  end
  return false
end

local function StartConnecting(inst)
  local x, y, z = inst.Transform:GetWorldPosition()
  -- We collect our allies
  local ents = TheSim:FindEntities(x, y, z, 30, {"ms_crystal_shocker"})
  -- Check which ones are close to the player
  local filtered_ents = {}
  for k, v in pairs(AllPlayers) do -- TO DO: REPLACE THIS WITH COMBAT TARGET
    if v:IsValid() then
      local disttoplayer = inst:GetDistanceSqToInst(v)
      for _, allies in ipairs(ents) do
        if allies ~= inst and allies:IsValid() and not allies:IsInLimbo() then
          local distallytoplayer = allies:GetDistanceSqToInst(v)
          local disttoself = inst:GetDistanceSqToInst(allies)
          if disttoplayer < disttoself and distallytoplayer < disttoself then -- If the player is farther from us then our ally , then it is outside of a triangle. If ally to player distance is more then distance to us, then our ally is on the wrong side.
            table.insert(filtered_ents, allies)
          end
        end
      end
    end
  end
  
  local x1, z1, x2, z2, _, ally1, ally2
  
  if #filtered_ents > 1 then -- Somewhat randomised triangle between 3 enemies
    local element_nmr = math.random(#filtered_ents)
    ally1 = filtered_ents[element_nmr]
    table.remove(filtered_ents, element_nmr)
    ally2 = filtered_ents[math.random(#filtered_ents)]
  
    ally1.sg:GoToState("shock_charge")
    ally2.sg:GoToState("shock_charge")
    
    
    x1, _, z1 = ally1.Transform:GetWorldPosition()
    x2, _, z2 = ally2.Transform:GetWorldPosition()
    
    local x_middle, z_middle = (x1 + x + x2)/3, (z1 + z + z2)/3
    
    x = x - (x_middle-x)/3 + math.random(-1,1)
    x1 = x1 - (x_middle-x1)/3 + math.random(-1,1)
    x2 = x2 - (x_middle-x2)/3 + math.random(-1,1)
    z = z - (z_middle-z)/3+ math.random(-1,1)
    z1 = z1 - (z_middle-z1)/3+ math.random(-1,1)
    z2 = z2 - (z_middle-z2)/3+ math.random(-1,1)
    
    if not CheckValidPoint(x,z) then  x, y, z = inst.Transform:GetWorldPosition() end 
    if not CheckValidPoint(x1,z1) then  x1, _, z1 = ally1.Transform:GetWorldPosition() end 
    if not CheckValidPoint(x2,z2) then  x2, _, z2 = ally2.Transform:GetWorldPosition() end
    
    scheduletasks(inst, x, x1, x2, z, z1, z2, ally1, ally2)
    
  elseif  #filtered_ents > 0 then -- a zone between two.
    ally1 = filtered_ents[1] 
    
    ally1.sg:GoToState("shock_charge")
     
    x1, _, z1 = ally1.Transform:GetWorldPosition()
    
    local xr, zr = math.random(0,2), math.random(-2,2) --making it somewhat symmetric
    local dir = (x1-x)/(z1-z)
    
    x2 = x - xr
    x = x  + xr
    z2 = z + zr 
    z = z + zr
    
    if not CheckValidPoint(x,z) then  x, y, z = inst.Transform:GetWorldPosition() end 
    if not CheckValidPoint(x1,z1) then  x1, _, z1 = ally1.Transform:GetWorldPosition() end 
    if not CheckValidPoint(x2,z2) then  x2, _, z2 = ally1.Transform:GetWorldPosition() end

    scheduletasks(inst, x, x1, x2, z, z1, z2, ally1, ally2)
  
  else
    local r_angle = math.random(0,119)
    x1 = x + math.random(1,4) * math.sin((r_angle+120)/360*6.28)
    x2 = x + math.random(1,4) * math.sin((r_angle+240)/360*6.28)
    x = x + math.random(1,4) * math.sin(r_angle/360*6.28)
    z1 = z + math.random(1,4) * math.cos((r_angle+120)/360*6.28)
    z2 = z + math.random(1,4) * math.cos((r_angle+240)/360*6.28)
    z = z + math.random(1,4) * math.cos((r_angle)/360*6.28)
    
    if not inst.components.combat.target or (inst.components.combat.target and inst:GetDistanceSqToInst(inst.components.combat.target)>25) then
      inst.sg:GoToState("idle") 
    else
      if not CheckValidPoint(x,z) then  x, y, z = inst.Transform:GetWorldPosition() end 
      if not CheckValidPoint(x1,z1) then  x1, _, z2 = inst.Transform:GetWorldPosition() end 
      if not CheckValidPoint(x2,z2) then  x2, _, z2 = inst.Transform:GetWorldPosition() end
      scheduletasks(inst, x, x1, x2, z, z1, z2, ally1, ally2)
    end
  end
end

local function OnHitFn(inst, attacker)
  -- Luigi: There is no function to add time to the timer? How?
  if inst.components.timer and inst.components.timer:TimerExists("start_charge") then
    print(inst.components.timer.timers["start_charge"].timeleft)
    inst.components.timer:SetTimeLeft("start_charge",inst.components.timer.timers["start_charge"].timeleft-6)
  end
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddLight()
    inst.entity:AddDynamicShadow()
    inst.entity:AddNetwork()

    local phys = MakeCharacterPhysics(inst, 20, 0.5)
    phys:SetCapsule(0.25, 0.5)

    inst.DynamicShadow:SetSize(0.8, 0.5)

    inst.Transform:SetSixFaced()

    inst.AnimState:SetBank("ms_crystal_shocker")
    inst.AnimState:SetBuild("ms_crystal_shocker")
    inst.AnimState:PlayAnimation("dive_appear") 
    inst.AnimState:PushAnimation("idle")
    inst.AnimState:SetLightOverride(0.25)

    inst.Light:SetRadius(1)
    inst.Light:SetIntensity(.75)
    inst.Light:SetFalloff(0.5)
    inst.Light:SetColour(125/255, 125/255, 125/255)
    inst.Light:Enable(true)

    inst:AddTag("animal")
    inst:AddTag("lightbattery")
    inst:AddTag("ms_crystal_shocker")
    inst:AddTag("allytoavoid")
    
    MakeFeedableSmallLivestockPristine(inst)

    inst.entity:SetPristine()

    if not TheWorld.ismastersim then
        return inst
    end

    inst:AddComponent("locomotor") -- locomotor must be constructed before the stategraph
    inst.components.locomotor.walkspeed = TUNING.MS_CRYSTAL_SHOCKER.WALK_SPEED
    inst.components.locomotor.runspeed = TUNING.MS_CRYSTAL_SHOCKER.RUN_SPEED
    inst:SetStateGraph("SGms_crystal_shocker")

    inst:SetBrain(brain)

    inst:AddComponent("eater")
	inst.components.eater:SetDiet({ FOODGROUP.OMNI }, { FOODGROUP.OMNI })

    inst:AddComponent("inventoryitem")
    inst.components.inventoryitem.nobounce = true
    inst.components.inventoryitem.canbepickedup = false
    inst.components.inventoryitem.canbepickedupalive = true
    inst.components.inventoryitem:SetSinks(true)

    inst:AddComponent("health")
    inst.components.health:SetMaxHealth(TUNING.MS_CRYSTAL_SHOCKER.HEALTH)
    inst.components.health.murdersound = "monkeyisland/lightcrab/hit"
    inst.incineratesound = "monkeyisland/lightcrab/death"

    inst:AddComponent("lootdropper")
    inst.components.lootdropper.numrandomloot = 1
    inst.components.lootdropper:AddRandomLoot("fishmeat_small", .25)
    inst.components.lootdropper:AddRandomLoot("lightbulb", .25)			-- since we do not have a "small lightbulb", a low chance will have to suffice
    inst.components.lootdropper:AddRandomLoot("slurtle_shellpieces", .5)

    inst:AddComponent("timer")
    
    inst:AddComponent("combat")
    inst.components.combat.hiteffectsymbol = "body"
    inst.components.combat:SetRetargetFunction(1, RetargetFn)
    inst.components.combat:SetKeepTargetFunction(KeepTargetFn)
    inst.components.combat:SetRange(24) -- TO DO: REPLACE LATER
    inst.components.combat.onhitfn = OnHitFn
    MakeSmallBurnableCharacter(inst, "body")
    MakeTinyFreezableCharacter(inst, "body")

    inst:AddComponent("inspectable")
    inst:AddComponent("sleeper")
	inst.components.sleeper:SetSleepTest(nil)
    inst.components.sleeper:SetWakeTest(ShouldWake)

    MakeHauntablePanic(inst)

    inst:ListenForEvent("newcombattarget", OnNewTarget)
    inst.StartConnecting = StartConnecting

    return inst
end

return Prefab("ms_crystal_shocker", fn, assets, prefabs), Prefab("ms_crystal_damage", crystalfn, assets, prefabs)
