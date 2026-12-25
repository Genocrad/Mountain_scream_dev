local AddPrefabPostInit = AddPrefabPostInit

local ENV = env
GLOBAL.setfenv(1, GLOBAL)


AddPrefabPostInit("world", function(inst)
  inst:AddComponent("ms_colorregistry")
  if not TheWorld.ismastersim then
    
    return inst
  end
  
  inst:AddComponent("bonefurniturewatcher")

end)


