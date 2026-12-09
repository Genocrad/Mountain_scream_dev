
local function fn()
    local inst = CreateEntity()

    inst.entity:AddTransform()
    
    inst:DoTaskInTime(0,function(inst)
      if math.random() > 0.5 then
        local x,y,z = inst.Transform:GetWorldPosition()    
        local prefab =  SpawnPrefab(weighted_random_choice(TUNING.MS_HAT_SPAWNER.LOOTS))
        prefab.Transform:SetPosition(x+math.random()*4 - 2,y,z+math.random()*4 - 2)
      end
      inst:Remove()
    end)
  
    return inst
end


return Prefab("ms_hat_spawner", fn)
