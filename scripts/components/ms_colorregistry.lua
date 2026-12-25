-- Ofc lightwatcher has no color.
local MS_ColorRegistry = Class(function(self, inst)
  self.inst = inst
  self.points = {}
end,
nil
)

function MS_ColorRegistry:CreatePoint(target)
  self.points[target] = {}
end

function MS_ColorRegistry:Get(inst)
  local x,y,z = inst.Transform:GetWorldPosition()
  local color = {0,0,0}
  local temp_color = {0,0,0}
  local l_range = 0
  local temp_inten = 0
  local total_nmb = 0
  for source, _ in pairs(self.points) do
    if source:IsValid() and source.entity:IsAwake() and source ~= inst and source.Light:IsEnabled() then
      local x1,y1,z1 = source.Transform:GetWorldPosition()
      if (math.abs(x-x1) + math.abs(z-z1)) < 24 then
        total_nmb = total_nmb +1
        
        local dist = math.sqrt((x-x1)*(x-x1) + (z-z1)*(z-z1))
        local calc_range = source.Light:GetCalculatedRadius()*0.8
        local range = source.Light:GetRadius()
        temp_color[1], temp_color[2], temp_color[3] = source.Light:GetColour()
        if dist < calc_range then
          if (calc_range > 2.5*inst.Light:GetRadius()) then
            l_range = math.max(l_range, math.min((calc_range-dist)/(calc_range-range)-0.2, range))
            if source:HasTag("ms_refractory_gem") then
              color[1] = math.max(color[1], temp_color[1]/1.5)
              color[2] = math.max(color[2], temp_color[2]/1.5)
              color[3] = math.max(color[3], temp_color[3]/1.5)
            else
              color[1] = math.max(color[1], temp_color[1])
              color[2] = math.max(color[2], temp_color[2])
              color[3] = math.max(color[3], temp_color[3])
            end
          end
        end
      end
    end
  end
  
  l_range = l_range/0.7
  
  -- inherit ambient light, if possible
  if inst.settings then
    l_range = math.max(l_range, inst.settings.radius)
    color[1] = math.max(color[1], inst.settings.colour[1])
    color[2] = math.max(color[1], inst.settings.colour[2])
    color[3] = math.max(color[1], inst.settings.colour[3])
  end
  if color[1]+color[2]+color[3]>0.1 then
    inst.Light:SetColour( color[1], color[2], color[3])
    inst.Light:SetRadius(math.max(l_range, 0))
  else
    inst.Light:SetColour(0,0,0)
    inst.Light:SetRadius(0.0001)
  end
  if not TheNet:IsDedicated() then
    inst.AnimState:SetSymbolMultColour("light",color[1],color[2],color[3],l_range)
  end
  inst.Light:SetIntensity(math.clamp(l_range/4, 0.3, 0.7))
  
end

return MS_ColorRegistry
