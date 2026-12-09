
local BoneStructureRespawner = Class(function(self, inst)
	self.inst = inst
	self.structures = {}
end)

function BoneStructureRespawner:AddStructureToRespawn(prefab)
  local x,y,z = prefab.Transform:GetWorldPosition()
  local rot = prefab.Transform:GetRotation()
  table.insert(self.structures, {x= x, z = z, rot = rot, prefab = prefab.prefab})
end

function BoneStructureRespawner:Respawn()
  for k, v in pairs(self.structures) do
    local found 
    for i, j in ipairs(TheSim:FindEntities(v.x, 0, v.z, 1)) do
      if j.prefab == v.prefab then
        found = true
      end
    end
    if not found then
      local prefab = SpawnPrefab(v.prefab)
      prefab.Transform:SetPosition(v.x, 0, v.z)
      prefab.Transform:SetRotation(v.rot)
    end
  end
  TheWorld:PushEvent("bonerespawn")
end

function BoneStructureRespawner:OnSave()
	return {
		structures  = self.structures,
	}
end

function BoneStructureRespawner:OnLoad(data)
	if data ~= nil then
		self.structures = data.structures 
	end
end

return BoneStructureRespawner
