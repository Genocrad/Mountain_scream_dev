local BoneFurnitureWatcher = Class(function(self, inst)
  self.inst = inst
  self.points = {}
end,
nil
)

function BoneFurnitureWatcher:RemovePoint(target)
  self.points[target] = nil
end


function BoneFurnitureWatcher:AddPoint(target, amount)
  if target:IsValid() and not target:IsInLimbo() then
    --local x,_,z = target.Transform:GetWorldPosition()
    --table.insert(self.points, {x= x, z=z, amount = amount})
    -- Forgot that boats exist, sign.
      self.points[target] = amount
  end
end

function BoneFurnitureWatcher:GetSanityBuff(player)
  local x,y,z = player.Transform:GetWorldPosition()
  local total = 0
  for source, amount in pairs(self.points) do
    local x1,y1,z1 = source.Transform:GetWorldPosition()
    total = total + amount/math.sqrt((x-x1)*(x-x1) + (z-z1)*(z-z1))
  end
  return total
end

return BoneFurnitureWatcher
