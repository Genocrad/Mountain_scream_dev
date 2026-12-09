
local LIGHT_RADIUS = 3
local LIGHT_COLOUR = Vector3(210 / 255, 150 / 255, 100 / 255)

local function Light_OnUpdateFlicker(inst, starttime)
    local time = starttime ~= nil and (GetTime() - starttime) * 15 or 0
    local flicker = (math.sin(time) + math.sin(time + 2) + math.sin(time + 0.7777)) * .5 -- range = [-1 , 1]
    flicker = (1 + flicker) * .5 -- range = 0:1
    inst.Light:SetRadius(LIGHT_RADIUS + .1 * flicker)
    flicker = flicker * 2 / 255
    inst.Light:SetColour(LIGHT_COLOUR.x + flicker, LIGHT_COLOUR.y + flicker, LIGHT_COLOUR.z + flicker)
end

--------------------------------------------------------------------------

local assets =
{
    Asset("ANIM", "anim/bone_torch.zip"),
}

local function OnWorked(inst, worker, workleft, numworks)
    if inst.state == "" then -- Tau: Unfire... Lmao tiktok rephrasing got to dst...
        inst.AnimState:PlayAnimation("hit_unfire")
        inst.AnimState:PushAnimation("idle")
    else
        inst.AnimState:PlayAnimation("hit_fire")
        inst.AnimState:PushAnimation("fire", true)
    end
end

local function OnWorkFinished(inst, worker)
    if inst.components.container ~= nil then
        inst.components.container:DropEverything()
    end

    inst.components.lootdropper:DropLoot()

    local fx = SpawnPrefab("collapse_big")
    fx.Transform:SetPosition(inst.Transform:GetWorldPosition())
    fx:SetMaterial("wood")

    inst:Remove()
end

local function OnOpenFn(inst)
  if inst.state == "" then
    inst.AnimState:PlayAnimation("open_unfire")
    inst.AnimState:PushAnimation("opend_unfire", true)
  else
    inst.AnimState:PlayAnimation("open_fire")
    inst.AnimState:PushAnimation("opend_fire", true)  
  end
end

local function OnCloseFn(inst)
  if inst.state == "" then
    inst.AnimState:PlayAnimation("close_unfire")
    inst.AnimState:PushAnimation("idle", true)
  else
    inst.AnimState:PlayAnimation("close_fire")
    inst.AnimState:PushAnimation("fire", true)  
  end
end

local function OnItemGet(inst, data)
  if data.item then
    if inst.state == "" then
      if data.item.components.stackable then
        local fuel = data.item.components.stackable:Get()
        fuel:Remove()
        inst.components.timer:StartTimer("fuel", TUNING.MS_BONE_STRUCTURES.BURN_TIME_TORCH )
      end
      inst.state = "fire"
      inst.Light:Enable(true)
    end
    inst.AnimState:PlayAnimation("firepre_add_fuel")
    inst.AnimState:PushAnimation("fire_add_fuel")  
    inst.AnimState:PushAnimation("opend_fire", true)  
  end
end

local function OnFuelOut(inst, data)
  if data.name == "fuel" then
    local item = inst.components.container:GetItemInSlot(1)
    if item then
      if item.components.stackable then
        local fuel = item.components.stackable:Get()
        fuel:Remove()
        inst.components.timer:StartTimer("fuel", TUNING.MS_BONE_STRUCTURES.BURN_TIME_TORCH)
      end
    else
      inst.state = ""
      inst.Light:Enable(false)
      inst.AnimState:PushAnimation("idle", true)  
    end
  end
end

local function OnBuilt(inst)
    inst.AnimState:PlayAnimation("place")
    inst.AnimState:PushAnimation("idle")

    inst.SoundEmitter:PlaySound("dontstarve/common/together/town_portal/craft")
end

local function LightPermFire(inst)
  inst.perm_fire = true
  inst.state = "fire"
  inst.AnimState:PushAnimation("fire", true)
  inst.components.container.canbeopened = false
  inst.Light:Enable(true)
end

local function OnSave(inst, savedata)
    if inst.state then
        savedata.state = inst.state
    end
    if inst.perm_fire then
      savedata.perm_fire = true
    end
end

local function OnLoad(inst, savedata)
    if savedata ~= nil then
        if savedata.state then
            inst.state = savedata.state
            if inst.state == "fire" then
              inst.AnimState:PushAnimation("fire", true)
              inst.Light:Enable(true)
            end
        end
      if savedata.perm_fire then
        inst:LightPermFire()
      end
    end
end

local function fn()
  local inst = CreateEntity()

  inst.entity:AddTransform()
  inst.entity:AddAnimState()
  inst.entity:AddSoundEmitter()
  inst.entity:AddMiniMapEntity()
  inst.entity:AddLight()
  inst.entity:AddNetwork()

  inst.MiniMapEntity:SetIcon("ms_bone_torch.tex")

  MakeObstaclePhysics(inst, .25)
  inst.Physics:CollidesWith(COLLISION.OBSTACLES) -- for ocean to block boats

  inst.AnimState:SetBank("bone_torch")
  inst.AnimState:SetBuild("bone_torch")
  inst.AnimState:PlayAnimation("idle")

  inst.Light:SetIntensity(.85)
  inst.Light:SetFalloff(.7)
  inst.Light:EnableClientModulation(true)
  inst.Light:Enable(false)

  inst:DoPeriodicTask(0.1, Light_OnUpdateFlicker, nil, GetTime())
  Light_OnUpdateFlicker(inst)

  inst:AddTag("structure")

  inst:SetDeploySmartRadius(DEPLOYSPACING_RADIUS[DEPLOYSPACING.DEFAULT] / 2) 
 

  MakeSnowCoveredPristine(inst)

  inst.entity:SetPristine()

  if not TheWorld.ismastersim then
      return inst
  end
  
  inst.state = ""
  
  inst:AddComponent("inspectable")

  inst:AddComponent("workable")
  inst.components.workable:SetWorkAction(ACTIONS.HAMMER)
  inst.components.workable:SetWorkLeft(3)
  inst.components.workable:SetOnWorkCallback(OnWorked)
  inst.components.workable:SetOnFinishCallback(OnWorkFinished)

  inst:AddComponent("lootdropper")

  inst:AddComponent("timer")
  inst:AddComponent("container")
  inst.components.container:WidgetSetup("ms_bone_torch")
  inst.components.container.onopenfn = OnOpenFn
  inst.components.container.onclosefn = OnCloseFn  
  inst:ListenForEvent("onbuilt", OnBuilt)
  inst:ListenForEvent("itemget", OnItemGet)

  inst:ListenForEvent("timerdone", OnFuelOut)
  
  inst.LightPermFire = LightPermFire
  inst.OnSave = OnSave
  inst.OnLoad = OnLoad

  AddSelfToFurnitureWatcher(inst)
  
  return inst
end

return Prefab("ms_bone_torch", fn, assets), MakePlacer("ms_bone_torch_placer", "bone_torch", "bone_torch", "idle")
