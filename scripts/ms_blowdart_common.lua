local Common = {}

Common.POISON = "ms_dart_poison"
Common.WEAKNESS = "ms_dart_weakness"
Common.POISON_DURATION = 40
Common.POISON_DAMAGE = 3
Common.WEAKNESS_DURATION = 60
Common.WEAKNESS_MULTIPLIER = 0.6

function Common.GetDamageMultiplier(attacker)
	if attacker ~= nil and attacker:IsValid() then
		if attacker:HasTag(Common.WEAKNESS) then
			return Common.WEAKNESS_MULTIPLIER
		end
	end
	return 1
end

return Common
