-- DogServer (Script)
-- Adopting, the dog following you, care stats, tricks, fetch, walking coins and the shop.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("DogConfig"))
local DogData = require(script.Parent:WaitForChild("DogData"))
local DogBuilder = require(script.Parent:WaitForChild("DogBuilder"))

---------------------------------------------------------------------------
-- Remotes (how the client UI talks to the server)
---------------------------------------------------------------------------

local remotes = Instance.new("Folder")
remotes.Name = "DogRemotes"
local function makeRemote(className, name)
	local r = Instance.new(className)
	r.Name = name
	r.Parent = remotes
	return r
end
local AdoptFn = makeRemote("RemoteFunction", "Adopt")
local BuyFn = makeRemote("RemoteFunction", "Buy")
local ActionEvent = makeRemote("RemoteEvent", "Action")
local NotifyEvent = makeRemote("RemoteEvent", "Notify")
remotes.Parent = ReplicatedStorage

local dogsFolder = Instance.new("Folder")
dogsFolder.Name = "Dogs"
dogsFolder.Parent = workspace

local active = {} -- [Player] = state for their spawned dog
local lastNameSubmit = {} -- [Player] = os.clock() of last name submission
local lastAction = {} -- [Player] = os.clock() of last action (spam guard)

local spawnDog -- defined below

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function notify(player, text)
	NotifyEvent:FireClient(player, text)
end

local function clamp(v)
	return math.clamp(v, 0, 100)
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function getHRP(player)
	local char = player.Character
	return char and char:FindFirstChild("HumanoidRootPart")
end

local function dogLabel(state)
	return (state.displayName and state.displayName ~= "") and state.displayName or "Your dog"
end

-- Text players write that others can see must go through Roblox's filter.
-- Returns the filtered name, or nil if the filter couldn't be reached.
local function filterName(raw, player)
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(raw, player.UserId):GetNonChatStringForBroadcastAsync()
	end)
	if ok then
		return result
	end
	warn("[DogServer] Name filter failed: " .. tostring(result))
	return nil
end

local function moodOf(dog)
	if dog.Hunger < 20 or dog.Thirst < 20 or dog.Happiness < 20 then
		return "😢"
	elseif dog.Happiness >= 70 then
		return "😊"
	end
	return "🙂"
end

-- Pushes the dog's stats to attributes (for the UI) and updates its name tag and speed.
local function updateStats(state)
	local profile = DogData.get(state.player)
	local dog = profile and profile.Dog
	if not dog or not state.model.Parent then
		return
	end
	local m = state.model
	m:SetAttribute("Hunger", math.floor(dog.Hunger + 0.5))
	m:SetAttribute("Thirst", math.floor(dog.Thirst + 0.5))
	m:SetAttribute("Happiness", math.floor(dog.Happiness + 0.5))
	local mood = moodOf(dog)
	m:SetAttribute("Mood", mood)
	state.humanoid.WalkSpeed = (mood == "😢") and 11 or 18

	local text = ((state.displayName or "") .. " " .. mood):match("^%s*(.-)%s*$")
	local head = m:FindFirstChild("Head")
	local label = head and head:FindFirstChild("NameTag") and head.NameTag:FindFirstChild("Text")
	if label and label.Text ~= text then
		label.Text = text
	end
end

-- A little emoji that floats up from the dog's head.
local function bubble(state, text)
	local head = state.model:FindFirstChild("Head")
	if not head then
		return
	end
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(2, 2)
	gui.StudsOffset = Vector3.new(0, 2.6 * state.scale, 0)
	gui.AlwaysOnTop = true
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	gui.Parent = head
	TweenService:Create(gui, TweenInfo.new(1.2), { StudsOffset = gui.StudsOffset + Vector3.new(0, 1.5, 0) }):Play()
	Debris:AddItem(gui, 1.2)
end

---------------------------------------------------------------------------
-- Poses (animating the block dog by moving its welds)
---------------------------------------------------------------------------

local function poseTarget(state, entry, poseName)
	local s = state.scale
	if poseName == "Sit" then
		return CFrame.new(0, -0.35 * s, 0.25 * s) * CFrame.Angles(math.rad(30), 0, 0) * entry.base
	elseif poseName == "LieDown" then
		return CFrame.new(0, -0.8 * s, 0) * entry.base
	elseif poseName == "Tilt" and entry.group == "Head" then
		local pivot = state.headPivot
		return pivot * CFrame.Angles(0, 0, math.rad(25)) * pivot:Inverse() * entry.base
	end
	return entry.base
end

local function setPose(state, poseName, duration)
	for _, entry in ipairs(state.welds) do
		local goal = { C0 = poseTarget(state, entry, poseName) }
		TweenService:Create(entry.weld, TweenInfo.new(duration or 0.25, Enum.EasingStyle.Quad), goal):Play()
	end
end

local function faceOwner(state)
	local hrp = getHRP(state.player)
	if hrp then
		local pos = state.root.Position
		state.root.CFrame = CFrame.lookAt(pos, Vector3.new(hrp.Position.X, pos.Y, hrp.Position.Z))
	end
end

local function playTrick(state, trickId)
	if trickId == "Sit" or trickId == "LieDown" then
		setPose(state, trickId, 0.3)
		task.wait(1.8)
		setPose(state, "Normal", 0.3)
		task.wait(0.3)
	elseif trickId == "Spin" then
		state.humanoid.AutoRotate = false
		for _ = 1, 24 do
			state.root.CFrame *= CFrame.Angles(0, math.rad(15), 0)
			task.wait(0.03)
		end
		state.humanoid.AutoRotate = true
		task.wait(0.2)
	elseif trickId == "Jump" then
		state.humanoid.Jump = true
		task.wait(1.2)
	end
end

---------------------------------------------------------------------------
-- Care
---------------------------------------------------------------------------

local function feed(state, profile)
	local dog = profile.Dog
	if profile.Food <= 0 then
		notify(state.player, "You're out of dog food! Buy more in the Shop.")
		return
	end
	if dog.Hunger >= 98 then
		notify(state.player, dogLabel(state) .. " isn't hungry right now.")
		return
	end
	profile.Food -= 1
	dog.Hunger = clamp(dog.Hunger + 35)
	dog.Happiness = clamp(dog.Happiness + 3)
	bubble(state, "🍖")
	notify(state.player, "Yum! " .. dogLabel(state) .. " loved that.")
end

local function giveWater(state, profile)
	local dog = profile.Dog
	if dog.Thirst >= 98 then
		notify(state.player, dogLabel(state) .. " isn't thirsty right now.")
		return
	end
	dog.Thirst = clamp(dog.Thirst + 40)
	bubble(state, "💧")
end

local function giveTreat(state, profile)
	local dog = profile.Dog
	if profile.Treats <= 0 then
		notify(state.player, "No treats left! Buy some in the Shop.")
		return
	end
	profile.Treats -= 1
	dog.Happiness = clamp(dog.Happiness + 20)
	dog.Hunger = clamp(dog.Hunger + 5)
	state.focused = true
	bubble(state, "🦴")
	notify(state.player, dogLabel(state) .. " is super focused. The next trick will work!")
end

local function pet(state)
	local now = os.clock()
	if state.lastPet and now - state.lastPet < 1.5 then
		return
	end
	state.lastPet = now
	local profile = DogData.get(state.player)
	if not profile or not profile.Dog then
		return
	end
	profile.Dog.Happiness = clamp(profile.Dog.Happiness + 6)
	bubble(state, "❤️")
	updateStats(state)
end

---------------------------------------------------------------------------
-- Tricks
---------------------------------------------------------------------------

local function findTrick(trickId)
	for _, trick in ipairs(Config.Tricks) do
		if trick.id == trickId then
			return trick
		end
	end
	return nil
end

local function practiceTrick(state, profile, trickId)
	local trick = findTrick(trickId)
	if not trick or state.busy then
		return
	end
	local dog = profile.Dog
	if dog.Hunger < 15 or dog.Thirst < 15 then
		notify(state.player, dogLabel(state) .. " is too hungry or thirsty to focus. Take care of it first!")
		return
	end

	state.busy = true
	state.humanoid:MoveTo(state.root.Position)
	faceOwner(state)
	task.wait(0.4)

	local progress = dog.Tricks[trickId] or 0
	local learned = progress >= Config.PracticeToLearn
	local chance = 0.35 + progress * 0.1 + (dog.Happiness / 100) * 0.2
	local success = learned or state.focused or math.random() < chance
	state.focused = false

	if success then
		playTrick(state, trickId)
		dog.Happiness = clamp(dog.Happiness + 3)
		if learned then
			local now = os.clock()
			if not state.lastTrickCoin or now - state.lastTrickCoin > 8 then
				state.lastTrickCoin = now
				DogData.addCoins(state.player, 1)
			end
			bubble(state, "⭐")
		else
			progress += 1
			dog.Tricks[trickId] = progress
			if progress >= Config.PracticeToLearn then
				DogData.addCoins(state.player, 10)
				bubble(state, "🎉")
				notify(state.player, dogLabel(state) .. " learned " .. trick.name .. "! +10 coins")
			else
				bubble(state, "⭐")
				notify(state.player, ("Good dog! %s practice %d/%d"):format(trick.name, progress, Config.PracticeToLearn))
			end
		end
	else
		setPose(state, "Tilt", 0.2)
		bubble(state, "❓")
		notify(state.player, dogLabel(state) .. " looks confused. Keep practicing!")
		task.wait(1.2)
		setPose(state, "Normal", 0.2)
	end

	DogData.sync(state.player)
	updateStats(state)
	state.busy = false
end

---------------------------------------------------------------------------
-- Fetch
---------------------------------------------------------------------------

local function throwBall(state, profile, direction)
	if state.busy or typeof(direction) ~= "Vector3" or direction.Magnitude < 0.1 then
		return
	end
	local char = state.player.Character
	local head = char and char:FindFirstChild("Head")
	if not head then
		return
	end
	if flat(direction).Magnitude < 0.1 then
		direction = head.CFrame.LookVector
	end
	direction = direction.Unit
	state.busy = true

	local ball = Instance.new("Part")
	ball.Name = "Ball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(1, 1, 1)
	ball.Color = Color3.fromRGB(190, 230, 60)
	ball.Material = Enum.Material.SmoothPlastic
	ball.CFrame = CFrame.new(head.Position + direction * 2)
	ball.Parent = workspace
	ball:SetNetworkOwner(nil)
	ball.AssemblyLinearVelocity = flat(direction).Unit * 50 + Vector3.new(0, 25, 0)
	task.wait(0.5)

	-- chase the ball
	local caught = false
	local started = os.clock()
	while os.clock() - started < 10 and ball.Parent and state.model.Parent do
		state.humanoid:MoveTo(ball.Position)
		if (ball.Position - state.root.Position).Magnitude < 2.5 * state.scale + 1 then
			caught = true
			break
		end
		task.wait(0.1)
	end

	if caught and state.model.Parent then
		local dogHead = state.model:FindFirstChild("Head")
		ball.CanCollide = false
		ball.Massless = true
		ball.CFrame = dogHead.CFrame * CFrame.new(0, -0.3 * state.scale, -0.9 * state.scale)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = dogHead
		weld.Part1 = ball
		weld.Parent = ball

		-- bring it back
		started = os.clock()
		while os.clock() - started < 15 and state.model.Parent do
			local hrp = getHRP(state.player)
			if not hrp then
				break
			end
			state.humanoid:MoveTo(hrp.Position)
			if flat(hrp.Position - state.root.Position).Magnitude < 6 then
				break
			end
			task.wait(0.1)
		end

		profile.Dog.Happiness = clamp(profile.Dog.Happiness + 10)
		DogData.addCoins(state.player, 3)
		bubble(state, "🎾")
		notify(state.player, "Good catch! +3 coins")
	else
		notify(state.player, dogLabel(state) .. " lost the ball.")
	end

	ball:Destroy()
	updateStats(state)
	state.busy = false
end

---------------------------------------------------------------------------
-- Spawning the dog
---------------------------------------------------------------------------

local function despawnDog(player)
	local state = active[player]
	if state then
		active[player] = nil
		state.model:Destroy()
	end
end

spawnDog = function(player)
	local profile = DogData.get(player)
	if not profile or not profile.Dog then
		return nil
	end
	despawnDog(player)

	local model, welds, info = DogBuilder.build(profile.Dog.Breed, { collar = profile.Collar })
	model.Name = "Dog_" .. player.UserId
	model:SetAttribute("OwnerId", player.UserId)
	model:SetAttribute("Breed", profile.Dog.Breed)

	local state = {
		player = player,
		model = model,
		root = model.HumanoidRootPart,
		humanoid = model.Humanoid,
		welds = welds,
		scale = info.scale,
		headPivot = info.headPivot,
		busy = false,
		walked = 0,
	}

	local hrp = getHRP(player)
	local pos = hrp and hrp.Position + Vector3.new(3, 1, 3) or Vector3.new(0, 5, 20)
	model:PivotTo(CFrame.new(pos))

	-- Petting: the client turns this on only for the dog's owner.
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "PetPrompt"
	prompt.ActionText = "Pet"
	prompt.ObjectText = profile.Dog.Breed
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 8
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = model.Body
	prompt.Triggered:Connect(function(who)
		if who == player then
			pet(state)
		end
	end)

	model.Parent = dogsFolder
	state.root:SetNetworkOwner(nil)
	active[player] = state

	-- Saved names are filtered again every time, as Roblox requires.
	state.displayName = filterName(profile.Dog.Name, player)
	model:SetAttribute("DogName", state.displayName or "")
	updateStats(state)

	state.humanoid.Died:Connect(function()
		task.wait(2)
		if active[player] == state then
			spawnDog(player)
		end
	end)

	return state
end

-- Statues in the kennel you can adopt from
local pedestals = workspace:WaitForChild("World"):WaitForChild("Kennel"):WaitForChild("Pedestals")
for _, pedestal in ipairs(pedestals:GetChildren()) do
	local breed = pedestal:GetAttribute("Breed")
	if breed and Config.Breeds[breed] then
		local model, _, info = DogBuilder.build(breed, { display = true })
		local top = pedestal.Position.Y + pedestal.Size.Y / 2
		local pos = Vector3.new(pedestal.Position.X, top + 1.45 * info.scale, pedestal.Position.Z)
		model:PivotTo(CFrame.lookAt(pos, pos + Vector3.new(0, 0, 1)))
		model.Name = "Display_" .. breed
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Adopt"
		prompt.ObjectText = breed
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt:SetAttribute("AdoptBreed", breed)
		prompt.Parent = model.HumanoidRootPart
		model.Parent = pedestal.Parent.Parent
	end
end

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

AdoptFn.OnServerInvoke = function(player, breed, name)
	local profile = DogData.get(player)
	if not profile then
		return false, "Still loading, try again in a second."
	end
	if profile.Dog then
		return false, "You already have a dog!"
	end
	if typeof(breed) ~= "string" or not Config.Breeds[breed] then
		return false, "That breed doesn't exist."
	end
	if typeof(name) ~= "string" then
		return false, "Give your puppy a name."
	end
	name = name:match("^%s*(.-)%s*$")
	local length = utf8.len(name)
	if not length or length < 1 or length > 20 then
		return false, "Names need 1 to 20 letters."
	end
	local last = lastNameSubmit[player]
	if last and os.clock() - last < 60 then
		return false, ("Please wait %d seconds before trying another name."):format(math.ceil(60 - (os.clock() - last)))
	end
	lastNameSubmit[player] = os.clock()

	profile.Dog = {
		Breed = breed,
		Name = name, -- the raw name is saved; it's filtered every time it's shown
		Hunger = 80,
		Thirst = 80,
		Happiness = 80,
		Tricks = {},
	}
	DogData.sync(player)
	local state = spawnDog(player)
	if state and (not state.displayName or state.displayName == "") then
		return true, "You adopted a " .. breed .. "! (Its name couldn't be checked right now, so it's hidden.)"
	end
	return true, "Welcome home, " .. (state and state.displayName or name) .. "!"
end

BuyFn.OnServerInvoke = function(player, itemId)
	local profile = DogData.get(player)
	if not profile then
		return false, "Still loading."
	end
	local item
	for _, entry in ipairs(Config.Shop) do
		if entry.id == itemId then
			item = entry
		end
	end
	if not item then
		return false, "That item doesn't exist."
	end
	if item.once and profile[item.id] then
		return false, "You already own the " .. item.name .. "."
	end
	if not DogData.spend(player, item.price) then
		return false, "Not enough coins. Walk, play fetch or do tricks to earn more!"
	end

	if item.id == "Food" then
		profile.Food += 1
	elseif item.id == "Treat" then
		profile.Treats += 1
	elseif item.id == "Collar" then
		profile.Collar = true
		local state = active[player]
		if state then
			DogBuilder.addCollar(state.model, state.welds, state.scale)
		end
	end
	DogData.sync(player)
	return true, "Bought " .. item.name .. "!"
end

ActionEvent.OnServerEvent:Connect(function(player, action, arg)
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.3 then
		return
	end
	lastAction[player] = now

	local state = active[player]
	local profile = DogData.get(player)
	if not state or not profile or not profile.Dog then
		return
	end

	if action == "Feed" then
		feed(state, profile)
	elseif action == "Water" then
		giveWater(state, profile)
	elseif action == "Treat" then
		giveTreat(state, profile)
	elseif action == "Trick" then
		task.spawn(practiceTrick, state, profile, arg)
		return
	elseif action == "Throw" then
		task.spawn(throwBall, state, profile, arg)
		return
	else
		return
	end
	DogData.sync(player)
	updateStats(state)
end)

---------------------------------------------------------------------------
-- Main loop: stats drop over time, the dog follows you, walking earns coins
---------------------------------------------------------------------------

task.spawn(function()
	while true do
		local dt = task.wait(0.25)
		for player, state in pairs(active) do
			local profile = DogData.get(player)
			if profile and profile.Dog and state.model.Parent then
				local dog = profile.Dog
				dog.Hunger = clamp(dog.Hunger - Config.Decay.Hunger * dt)
				dog.Thirst = clamp(dog.Thirst - Config.Decay.Thirst * dt)
				dog.Happiness = clamp(dog.Happiness - Config.Decay.Happiness * dt)

				local hrp = getHRP(player)
				if hrp then
					local offset = flat(hrp.Position - state.root.Position)
					local dist = offset.Magnitude
					if not state.busy then
						if dist > 80 then
							state.model:PivotTo(CFrame.new(hrp.Position + Vector3.new(3, 1, 3)))
						elseif dist > 7 then
							state.humanoid:MoveTo(hrp.Position - offset.Unit * 4)
						end
					end

					-- walking together earns coins
					if state.lastOwnerPos then
						local moved = flat(hrp.Position - state.lastOwnerPos).Magnitude
						if moved < 10 and dist < 20 then
							state.walked += moved
						end
					end
					state.lastOwnerPos = hrp.Position
					if state.walked >= Config.WalkDistancePerCoin then
						state.walked -= Config.WalkDistancePerCoin
						dog.Happiness = clamp(dog.Happiness + 1)
						DogData.addCoins(player, 1)
					end
				end
				updateStats(state)
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Players joining and leaving
---------------------------------------------------------------------------

local function onCharacter(player, character)
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if not hrp then
		return
	end
	task.wait(0.5)
	local state = active[player]
	if state and state.model.Parent then
		state.model:PivotTo(CFrame.new(hrp.Position + Vector3.new(3, 1, 3)))
	else
		spawnDog(player)
	end
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	DogData.load(player)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	despawnDog(player)
	DogData.release(player)
	lastAction[player] = nil
	lastNameSubmit[player] = nil
end)

task.spawn(function()
	while true do
		task.wait(120)
		DogData.saveAll()
	end
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		DogData.save(player)
	end
end)
