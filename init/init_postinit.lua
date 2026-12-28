modimport("postinit/standartcomponents")
modimport("postinit/containers")
modimport("postinit/wx78_moduledefs")

modimport("postinit/sim")
modimport("postinit/lightwatcher")
modimport("postinit/ms_light")
modimport("postinit/prefabs/player_common")
modimport("postinit/prefabs/wortox")
modimport("postinit/prefabs/wolfgang")
modimport("postinit/prefabs/caves")
modimport("postinit/prefabs/forest")
modimport("postinit/prefabs/butterfly")
modimport("postinit/prefabs/ms_birdcorpses")
modimport("postinit/prefabs/ms_birdtrap")
modimport("postinit/prefabs/ms_birdcage")
modimport("postinit/components/birdspawner")
modimport("postinit/stategraphs/ms_birds")
modimport("postinit/prefabs/goldnugget")
modimport("postinit/prefabs/tree_rocks")
modimport("postinit/prefabs/caverain")
modimport("postinit/prefabs/player_classified")
modimport("postinit/prefabs/spawnlight_multiplayer")
modimport("postinit/prefabs/wortox_soul_fns")
modimport("postinit/prefabs/boneshard")
modimport("postinit/prefabs/world")

modimport("postinit/stategraphs/wilson")
modimport("postinit/stategraphs/wilson_client")


modimport("postinit/components/builder")
modimport("postinit/components/camera")
modimport("postinit/components/drownable")
modimport("postinit/components/stewer")
modimport("postinit/components/temperature")
modimport("postinit/components/playervision")
modimport("postinit/components/colourcube")
modimport("postinit/components/teleporter")
modimport("postinit/components/savedrotation")
modimport("postinit/components/ambientsound")
modimport("postinit/components/ambientlighting")
modimport("postinit/components/hounded")
modimport("postinit/components/stackable")
modimport("postinit/components/moisture")
modimport("postinit/components/sleepingbaguser")
modimport("postinit/components/workable")
modimport("postinit/components/explosive")
modimport("postinit/components/quaker")
modimport("postinit/components/ms_blowdarts")

modimport("postinit/widgets/mapwidget")
modimport("postinit/widgets/uiclock")

-- 全局控制：魔像/魔柱存在时锁定全部 mountain_golem_platform
local function EnsurePlatformCtrl(inst)
	if not TheWorld.ismastersim then
		return
	end
	if inst.components.mountain_golem_platformctrl == nil then
		inst:AddComponent("mountain_golem_platformctrl")
	end
end
AddPrefabPostInit("forest", EnsurePlatformCtrl)
AddPrefabPostInit("cave", EnsurePlatformCtrl)
AddSimPostInit(function()
	if TheWorld ~= nil then
		EnsurePlatformCtrl(TheWorld)
	end
end)
