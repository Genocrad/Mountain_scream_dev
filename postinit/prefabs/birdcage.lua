local MOUNTAIN_BIRDS = {
	ms_kea = true,
	ms_laughcrest = true,
	ms_rockdove = true,
}

local function ClearMountainOverrides(inst)
	for name in pairs(MOUNTAIN_BIRDS) do
		inst.AnimState:ClearOverrideBuild(name)
		inst.AnimState:ClearOverrideBuild(name .. "_build")
	end
end

local function ApplyMountainBuild(inst)
	ClearMountainOverrides(inst)

	if inst.CAGE_STATE == "_skeleton" or inst.CAGE_STATE == "_empty" then
		return
	end

	if inst.bird_type ~= nil and MOUNTAIN_BIRDS[inst.bird_type] then
		-- The cage normally adds <bird_type>_build. These builds have no suffix.
		inst.AnimState:ClearOverrideBuild(inst.bird_type .. "_build")
		inst.AnimState:AddOverrideBuild(inst.bird_type)
	end
end

local function HookOccupiable(inst)
	local occupiable = inst.components.occupiable
	if occupiable == nil or occupiable._ms_bird_hooked then
		return
	end
	occupiable._ms_bird_hooked = true

	local old_onoccupied = occupiable.onoccupied
	occupiable.onoccupied = function(cage, occupier, ...)
		if old_onoccupied ~= nil then
			old_onoccupied(cage, occupier, ...)
		end
		ApplyMountainBuild(cage)
	end

	local old_onemptied = occupiable.onemptied
	occupiable.onemptied = function(cage, ...)
		if old_onemptied ~= nil then
			old_onemptied(cage, ...)
		end
		ClearMountainOverrides(cage)
	end

	local old_onperish = occupiable.onperishfn
	occupiable.onperishfn = function(cage, bird, ...)
		if old_onperish ~= nil then
			old_onperish(cage, bird, ...)
		end
		-- Starvation restores <bird_type>_build after the cage is emptied.
		ApplyMountainBuild(cage)
	end
end

local function HookShelfItem(item)
	if item == nil or item._ms_cage_rot_hooked or item.OnRotFn == nil then
		return
	end
	item._ms_cage_rot_hooked = true
	local old_rot = item.OnRotFn
	item.OnRotFn = function(cage, ...)
		old_rot(cage, ...)
		-- Rotting turns the cage into the crow skeleton.
		if cage:IsValid() then
			ClearMountainOverrides(cage)
		end
	end
end

AddPrefabPostInit("birdcage", function(inst)
	if not TheWorld.ismastersim then
		return
	end

	HookOccupiable(inst)

	local shelf = inst.components.shelf
	if shelf ~= nil then
		local old_onshelf = shelf.onshelfitemfn
		shelf.onshelfitemfn = function(cage, item, ...)
			if old_onshelf ~= nil then
				old_onshelf(cage, item, ...)
			end
			HookShelfItem(item)
			ApplyMountainBuild(cage)
		end

		local old_ontake = shelf.ontakeitemfn
		shelf.ontakeitemfn = function(cage, taker, item, ...)
			if old_ontake ~= nil then
				old_ontake(cage, taker, item, ...)
			end
			-- Taking the shelf item can recreate occupiable with the original callbacks.
			HookOccupiable(cage)
			ApplyMountainBuild(cage)
		end
	end

	local old_onload = inst.OnLoad
	inst.OnLoad = function(cage, data, ...)
		if old_onload ~= nil then
			old_onload(cage, data, ...)
		end
		ApplyMountainBuild(cage)
	end

	local old_postpass = inst.OnLoadPostPass
	inst.OnLoadPostPass = function(cage, ents, data, ...)
		if old_postpass ~= nil then
			old_postpass(cage, ents, data, ...)
		end
		if cage.components.inventory ~= nil then
			HookShelfItem(cage.components.inventory:GetItemInSlot(1))
		end
		HookOccupiable(cage)
		ApplyMountainBuild(cage)
	end

	inst:DoTaskInTime(0, function()
		HookOccupiable(inst)
		ApplyMountainBuild(inst)
	end)
end)
