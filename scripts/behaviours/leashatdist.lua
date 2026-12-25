-- Circle around/keep certain distance from target.
-- Leash and avoid works differently, it just makes so it tries to keep distance, instead of actually being at certain distance all the time.
LeashAtDist = Class(BehaviourNode, function(self, inst, findavoidanceobjectfn, avoid_dist, max_dist, abandon_dist, running)
    BehaviourNode._ctor(self, "LeashAtDist")
    self.inst = inst
    self.running = running or false
    self.findavoidanceobjectfn = findavoidanceobjectfn
    self.avoid_dist = avoid_dist -- Minimal distance from the target
    self.maxdist = max_dist -- Maximal distance from the target
    self.abandon_dist = abandon_dist --Do not follow after this distance
end)

function LeashAtDist:Visit()

      
    if self.status == READY then
      if self.findavoidanceobjectfn ~= nil then
        self.avoidtarget = self.findavoidanceobjectfn(self.inst)
      end
      if (not (self:IsInside() or self:IsOutside()) or self:IsTargetTooFar()) then
        
        self.status = FAILED
      else
        self.inst.components.locomotor:Stop()
        self.status = RUNNING
      end
    elseif self.status == RUNNING then
        
        if  (self:IsInside() or self:IsOutside()) and not self:IsTargetTooFar() then
          if self.avoidtarget ~= nil and self.avoidtarget:IsValid() then
            local pt = Point(self.inst.Transform:GetWorldPosition())
            local ap = Point(self.avoidtarget.Transform:GetWorldPosition())
            
            
            local offset = (ap - pt)
            local mult = math.sqrt(distsq(ap, pt))/((math.sqrt(self:GetMinDistSq()) + math.sqrt(self:GetMaxDistSq()))/2) - 1 
            
          local tp = Point( pt.x + offset.x * mult,
                          pt.y + offset.y * mult,
                          pt.z + offset.z * mult)
            
          
          local run = FunctionOrValue(self.running, self.inst)
          self.inst.components.locomotor:GoToPoint(tp, nil, run)
          else 
          
            self.status = FAILED
          end
        else
            self.status = SUCCESS
        end
    end
end

function LeashAtDist:DBString()
    return string.format("%s, avoiding %s, %2.2f", tostring(math.sqrt(self:GetDistFromHomeSq())), tostring(self.avoidtarget), self.avoid_dist or 0)
end

function LeashAtDist:GetDistFromHomeSq()
  if self.avoidtarget ~= nil and self.avoidtarget:IsValid() then
    return self.inst:GetDistanceSqToInst(self.avoidtarget)
  end
  print("target nil?", self.avoidtarget)
  return self.avoid_dist * self.avoid_dist -- No target? We are fine then. 
end

function LeashAtDist:IsInside()
    return self:GetDistFromHomeSq() < self:GetMinDistSq()
end

function LeashAtDist:IsOutside()
    return self:GetDistFromHomeSq() > self:GetMaxDistSq()
end

function LeashAtDist:IsTargetTooFar()
    return self:GetDistFromHomeSq() > self:GetAbandonDistSq()
end

function LeashAtDist:GetAbandonDistSq()
    local dist = FunctionOrValue(self.abandon_dist, self.inst)
    return dist * dist
end

function LeashAtDist:GetMaxDistSq()
    local dist = FunctionOrValue(self.maxdist, self.inst)
    return dist * dist
end

function LeashAtDist:GetMinDistSq()
    local dist = FunctionOrValue(self.avoid_dist, self.inst)
    return dist * dist
end