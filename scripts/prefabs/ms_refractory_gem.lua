local assets =
{
    Asset("ANIM", "anim/ms_refractory_gem.zip"),
}

local function OnUpdateLight(inst)
  if TheWorld.components.ms_colorregistry and inst.entity:IsAwake() then
    TheWorld.components.ms_colorregistry:Get(inst)
  end
end

local LIGHT_COLOUR = {237/255, 237/255, 209/255}

local light_params =
{
    day =
    {
        radius = 2,
        colour = { 255 / 255, 230 / 255, 158 / 255 },
    },

    dusk =
    {
        radius = 1,
        colour = { 150 / 255, 150 / 255, 150 / 255 },
    },

    night =
    {
        radius = 0,
        colour = { 0, 0, 0 },
    },

    fullmoon =
    {
        radius = 1,
        colour = { 84 / 255, 122 / 255, 156 / 255},
    },
}

local function OnPhase(inst, phase)
  phase = string.gsub(phase, "cave", "")
  if phase == "night" and inst.moon == "full" then
    inst.settings = light_params["fullmoon"]
  end
  if not TheWorld:HasTag("cave") or inst._is_in_ms then
    inst.settings = light_params[phase]
  end
  inst.phase = phase
end

local function OnMoonPhaseChanged2(inst, data)
  if inst.phase == "night" and  (data.moonphase == "full") then
    inst.moon = data.moonphase
    OnPhase(inst, TheWorld:HasTag("cave") and TheWorld.state.cavephase or TheWorld.state.phase)
  end
end

local function OtherTestFn(inst, pt)
    local ix, iy, iz = pt:Get()
    for i, v in ipairs(TheSim:FindEntities(ix, 0, iz, 3, {"ms_refractory_gem"}, {"INLIMBO", "FX"})) do
      return false
    end
    return true
end

local function fn()
  
    local inst = CreateEntity()

    inst.entity:AddTransform()
    inst.entity:AddAnimState()
    inst.entity:AddSoundEmitter()
    inst.entity:AddMiniMapEntity()
    inst.entity:AddLight()
    inst.entity:AddNetwork()

    inst:AddTag("ms_refractory_gem")

    MakeObstaclePhysics(inst, 0.25)
    
    inst:SetDeploySmartRadius(0.2)

    inst.Light:SetFalloff(0.7)
    inst.Light:SetIntensity(0.8)
    inst.Light:SetRadius(0.01)
    inst.Light:SetColour(unpack(LIGHT_COLOUR))
    inst.Light:Enable(true)
    inst.Light:EnableClientModulation(true)

    inst.AnimState:SetBank("ms_refractory_gem")
    inst.AnimState:SetBuild("ms_refractory_gem")
    inst.AnimState:PlayAnimation("idle")

    inst:AddComponent("updatelooper")
    

    inst:WatchWorldState("phase", OnPhase)
    inst:WatchWorldState("cavephase", OnPhase)
    inst:ListenForEvent("moonphasechanged2", OnMoonPhaseChanged2)
    
    inst:DoTaskInTime(0, function(inst) 
      
      inst._is_in_ms = IsInstInMSOverWorld(inst)
      OnPhase(inst, TheWorld:HasTag("cave") and TheWorld.state.cavephase or TheWorld.state.phase) 
    end)
    
    
    
    inst.entity:SetPristine()
    
    if not TheWorld.ismastersim then
      inst.components.updatelooper:AddOnUpdateFn(OnUpdateLight)
      return inst
    end

    inst:DoPeriodicTask(4+0.066*math.random(1,15), OnUpdateLight)
    
    return inst
end

return Prefab("ms_refractory_gem", fn, assets),
MakePlacer("ms_refractory_gem_kit_placer", "ms_refractory_gem", "ms_refractory_gem", "idle", nil, nil, nil, nil, 180, nil),--, function(inst) inst.components.placer.override_testfn = TestFn end),
MakeDeployableKitItem("ms_refractory_gem_kit", "ms_refractory_gem",  "ms_refractory_gem", "ms_refractory_gem", "idle", assets, nil, nil, nil, {deploymode = DEPLOYMODE.CUSTOM, custom_candeploy_fn = OtherTestFn}, 10, function(inst) print(inst.components.deployable.mode, inst._custom_candeploy_fn) end)
