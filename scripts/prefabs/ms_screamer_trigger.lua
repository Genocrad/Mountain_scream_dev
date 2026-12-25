local function OnUpdate(inst, dt)
  for k, v in pairs(AllPlayers) do
    if inst:GetDistanceSqToInst(v) < 400 and not inst.components.timer:TimerExists("start_pursuit") then
      inst.components.timer:StartTimer("start_pursuit", 400)
    end
  end
end

local function OnTimerDone(inst)
  TheWorld.components.mountainscreamerspawner.screamer_awoken = true
end

local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()

    inst:AddComponent("updatelooper")
    inst.components.updatelooper:AddOnUpdateFn(OnUpdate)
    
    inst:AddComponent("timer")
    
    inst:ListenForEvent("timerdone", OnTimerDone)
    
    return inst
end


return Prefab("ms_screamer_trigger", fn)
