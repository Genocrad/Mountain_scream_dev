local MS_ArmorEater = Class(function(self, inst)
  self.inst = inst
  inst:AddTag("ms_armoreater")
end,
nil
)

function MS_ArmorEater:TestTooConsume(donor)
  -- Let's assume that nobody wants to sacrifice those items, they are really pricey
  if donor.components.forgerepairable then
    return false, "RIFT_ARMOR"
  elseif donor.components.shadowdominance then
    return false, "TOO_PRECIOUS"
  elseif not donor.components.armor then -- We should not be here, but lets be safe
    return false, "NOT_ARMOR"
  else
    local condition, absorb = donor.components.armor.condition, donor.components.armor.absorb_percent
    if not condition or not absorb then
      return false, "NOT_ARMOR"
    end
    self:Consume(donor)
    return true
  end
end


function MS_ArmorEater:Consume(donor)
  local condition, absorb = donor.components.armor.condition, donor.components.armor.absorb_percent
  local eater_condition, eater_absorb = self.inst.components.armor.condition, self.inst.components.armor.absorb_percent
  local to_add = (condition/2) * (absorb/eater_absorb)
  self.inst.components.armor:SetCondition(eater_condition+to_add)
  if self.onrepaired then
    self.onrepaired(self.inst)
  end
  donor:Remove()
end

return MS_ArmorEater
