-- Only making this one so i can use componentaction.
local ScreamerSewingKit = Class(function(self, inst)
  self.inst = inst
  inst:AddTag("screamersewingkit")
end,
nil
)

function ScreamerSewingKit:Repair(target)
  if not TUNING.SCREAMER_SEWINGKIT.USE_TO_REPAIR[target.prefab] then
    return
  end
  if target.components.finiteuses then
    target.components.finiteuses:SetPercent(1)
  elseif target.components.armor then
    target.components.armor:SetPercent(1)
  end
  self.inst.components.finiteuses:Use(TUNING.SCREAMER_SEWINGKIT.USE_TO_REPAIR[target.prefab])
  return true
end

return ScreamerSewingKit