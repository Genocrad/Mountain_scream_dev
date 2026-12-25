
local ENV = env
GLOBAL.setfenv(1, GLOBAL)

local inst_index = {}

local add_light = Entity.AddLight

function Entity:AddLight(...)
  local guid = self:GetGUID()
  local inst = Ents[guid]

  if TheWorld.components.ms_colorregistry then
    TheWorld.components.ms_colorregistry:CreatePoint(inst)
  end
  local light = add_light(self, ...) 
  inst_index[light] = inst
  return light
end
