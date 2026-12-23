local Common = require("ms_birds_common")

local BIRD_TAGS = { "ms_mountain_bird" }
local BLOCKER_TAGS = { "birdblocker" }
local BAIT_CANT_TAGS = { "INLIMBO", "outofreach", "NOCLICK", "FX" }

local MAX_BIRDS = TUNING.BIRD_SPAWN_MAX or 4
local MAX_FROSTCRESTS = 2

return Class(function(self, inst)
	assert(TheWorld.ismastersim, "ms_birdspawner should only exist on the server")

	self.inst = inst
	self.players = {}
	self.tasks = {}
	self.updating = false
	self.tracked = {}

	local function IsSpawnTime()
		return not Common.IsCaveNight() and not TheWorld.state.islunarhailing
	end

	local function ScheduleSpawn(player, initial)
		if self.tasks[player] ~= nil then
			return
		end
		local delay
		if initial then
			delay = math.random() * ((TUNING.BIRD_SPAWN_DELAY and TUNING.BIRD_SPAWN_DELAY.max or 15) - (TUNING.BIRD_SPAWN_DELAY and TUNING.BIRD_SPAWN_DELAY.min or 5))
		else
			local min_delay = TUNING.BIRD_SPAWN_DELAY and TUNING.BIRD_SPAWN_DELAY.min or 5
			local max_delay = TUNING.BIRD_SPAWN_DELAY and TUNING.BIRD_SPAWN_DELAY.max or 15
			delay = min_delay + math.random() * (max_delay - min_delay)
		end
		if TheWorld.state.israining then
			delay = delay * (TUNING.BIRD_RAIN_FACTOR or 1)
		end
		self.tasks[player] = player:DoTaskInTime(delay, function()
			self.tasks[player] = nil
			self:TrySpawnForPlayer(player)
			if self.updating and player:IsValid() then
				ScheduleSpawn(player, false)
			end
		end)
	end

	local function CancelSpawn(player)
		if self.tasks[player] ~= nil then
			self.tasks[player]:Cancel()
			self.tasks[player] = nil
		end
	end

	function self:ToggleUpdate()
		if IsSpawnTime() then
			if not self.updating then
				self.updating = true
				for _, player in ipairs(self.players) do
					ScheduleSpawn(player, true)
				end
			end
		elseif self.updating then
			self.updating = false
			for _, player in ipairs(self.players) do
				CancelSpawn(player)
			end
		end
	end

	local function ValidPoint(x, z)
		if not TheWorld.Map:IsPassableAtPoint(x, 0, z) then
			return false
		end
		if #TheSim:FindEntities(x, 0, z, 4, BLOCKER_TAGS) > 0 then
			return false
		end
		if TheWorld.GroundCreep ~= nil and TheWorld.GroundCreep:OnCreep(x, 0, z) then
			return false
		end
		return Common.GetBirdsForPoint(x, z) ~= nil
	end

	function self:GetSpawnPoint(player)
		local pt = player:GetPosition()
		for _ = 1, 12 do
			local angle = math.random() * TWOPI
			local radius = 6 + math.random() * 6
			local x = pt.x + math.cos(angle) * radius
			local z = pt.z - math.sin(angle) * radius
			if ValidPoint(x, z) and Common.GetLevel(x, z) == Common.GetLevel(pt.x, pt.z) then
				return Vector3(x, 0, z), Common.GetBirdsForPoint(x, z)
			end
		end
		return nil, nil
	end

	local function FindLandingFood(prefab, point)
		local foods = Common.FOODS[prefab]
		if foods == nil then
			return nil
		end
		local probe = { prefab = prefab }
		local ents = TheSim:FindEntities(point.x, 0, point.z, 15, nil, BAIT_CANT_TAGS)
		for _, item in ipairs(ents) do
			-- As in vanilla, only bait attracts a landing bird. Bait lying in a
			-- bird trap counts too, so the bird lands on the trap.
			if foods[item.prefab] and item.components.bait ~= nil and Common.IsFoodFor(probe, item) then
				local x, y, z = item.Transform:GetWorldPosition()
				if not Common.IsDangerNearby(x, y, z) and ValidPoint(x, z) then
					return item
				end
			end
		end
		return nil
	end

	function self:SpawnBirdAt(point, choices)
		if choices == nil or #choices == 0 then
			return nil
		end
		local prefab = choices[math.random(#choices)]

		local x, y, z = point:Get()
		local nearby = TheSim:FindEntities(x, y, z, 64, BIRD_TAGS)
		if prefab == "ms_frostcrest" then
			local count = 0
			for _, bird in ipairs(nearby) do
				if bird.prefab == "ms_frostcrest" then
					count = count + 1
				end
			end
			if count >= MAX_FROSTCRESTS then
				return nil
			end
		elseif #nearby >= MAX_BIRDS then
			return nil
		end

		local bird = SpawnPrefab(prefab)
		if bird == nil then
			return nil
		end

		if math.random() < 0.5 then
			bird.Transform:SetRotation(180)
		end

		local food = FindLandingFood(prefab, point)
		if food ~= nil then
			x, y, z = food.Transform:GetWorldPosition()
			if bird.components.eater ~= nil and bird.components.eater:CanEat(food) then
				bird:PushBufferedAction(BufferedAction(bird, food, ACTIONS.EAT))
			end
		end

		bird.Physics:Teleport(x, prefab == "ms_frostcrest" and 30 or 15, z)
		if prefab == "ms_frostcrest" and bird.sg ~= nil then
			bird.sg:GoToState("glide")
		end
		return bird
	end

	function self:TrySpawnForPlayer(player)
		if not player:IsValid() or not IsSpawnTime() then
			return
		end
		local point, choices = self:GetSpawnPoint(player)
		if point ~= nil then
			self:SpawnBirdAt(point, choices)
		end
	end

	-- Used by bird traps that catch a bird while off screen.
	function self:SpawnBird(point)
		local choices = Common.GetBirdsForPoint(point.x, point.z)
		if choices == nil then
			return nil
		end
		local small = {}
		for _, prefab in ipairs(choices) do
			if Common.SMALL_BIRDS[prefab] then
				table.insert(small, prefab)
			end
		end
		return self:SpawnBirdAt(point, small)
	end

	-- Used by a bird trap that catches a bird while off screen. Only the bird
	-- that the bait is meant for can be caught, and only where it lives.
	function self:SpawnBirdForBait(point, bait_prefab)
		local prefab = Common.GetBirdForBait(bait_prefab)
		if prefab == nil then
			return nil
		end
		local choices = Common.GetBirdsForPoint(point.x, point.z)
		if choices == nil then
			return nil
		end
		for _, allowed in ipairs(choices) do
			if allowed == prefab then
				return self:SpawnBirdAt(point, { prefab })
			end
		end
		return nil
	end

	function self:SpawnCorpse(point)
		local choices = Common.GetBirdsForPoint(point.x, point.z)
		if choices == nil then
			return nil
		end
		local prefab = choices[math.random(#choices)]
		local corpse_name = prefab == "ms_frostcrest" and "buzzardcorpse" or "birdcorpse"
		local corpse = SpawnPrefab(corpse_name)
		if corpse == nil then
			return nil
		end
		corpse.AnimState:SetBank(prefab)
		corpse.AnimState:SetBuild(Common.GetBirdBuild(prefab))
		if corpse.sg ~= nil then
			corpse.sg.mem.nolunarmutate = true
			corpse.sg:GoToState("corpse_fall")
		end
		corpse.lunar_mutation_chance = 0
		corpse.gestalt_possession_chance = 0
		corpse.Physics:Teleport(point.x, 15, point.z)
		return corpse
	end

	local function AutoRemoveTarget(target)
		if self.tracked[target] ~= nil and target:IsValid() and target:IsAsleep()
			and not target:IsInLimbo() then
			target:Remove()
		end
	end

	local function OnTargetSleep(target)
		target:DoTaskInTime(0, AutoRemoveTarget)
	end

	function self:StartTracking(target)
		if self.tracked[target] == nil then
			self.tracked[target] = target.persists == true
			target.persists = false
			target:ListenForEvent("entitysleep", OnTargetSleep)
		end
	end

	function self:StopTracking(target)
		local restore = self.tracked[target]
		if restore ~= nil then
			target.persists = restore
			self.tracked[target] = nil
			target:RemoveEventCallback("entitysleep", OnTargetSleep)
		end
	end

	local function OnPlayerJoined(_, player)
		for _, existing in ipairs(self.players) do
			if existing == player then
				return
			end
		end
		table.insert(self.players, player)
		if self.updating then
			ScheduleSpawn(player, true)
		end
	end

	local function OnPlayerLeft(_, player)
		for i, existing in ipairs(self.players) do
			if existing == player then
				CancelSpawn(player)
				table.remove(self.players, i)
				return
			end
		end
	end

	for _, player in ipairs(AllPlayers) do
		table.insert(self.players, player)
	end

	inst:WatchWorldState("iscavenight", function()
		self:ToggleUpdate()
	end)
	inst:WatchWorldState("islunarhailing", function()
		self:ToggleUpdate()
	end)
	inst:ListenForEvent("ms_playerjoined", OnPlayerJoined, TheWorld)
	inst:ListenForEvent("ms_playerleft", OnPlayerLeft, TheWorld)

	function self:OnPostInit()
		self:ToggleUpdate()
	end
end)
