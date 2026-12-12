-- DogServer (Script)
-- The first-person core: every player gets their own room with a fixed camera.
-- The dog lives in the room, wanders on its own, and reacts to the buttons
-- (Call, Feed, Water, Treat, Ball, Tricks) and to being petted with a drag.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("DogConfig"))
local DogBuilder = require(ReplicatedStorage:WaitForChild("DogBuilder"))
local DogData = require(script.Parent:WaitForChild("DogData"))
local RoomBuilder = require(script.Parent:WaitForChild("RoomBuilder"))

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

local roomsFolder = Instance.new("Folder")
roomsFolder.Name = "Rooms"
roomsFolder.Parent = workspace

local active = {} -- [Player] = state for their dog
local rooms = {} -- [Player] = { model, info, slot }
local usedSlots = {}
local lastNameSubmit = {}
local lastAction = {}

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

local function dogLabel(state)
	return (state.displayName and state.displayName ~= "") and state.displayName or "Your puppy"
end

-- Text players write that others can see must go through Roblox's filter.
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
	state.humanoid.WalkSpeed = (mood == "😢") and 8 or 14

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
	elseif poseName == "Eat" and entry.group == "Head" then
		local pivot = state.headPivot
		return pivot * CFrame.new(0, -0.35 * s, -0.1 * s) * CFrame.Angles(math.rad(-40), 0, 0) * pivot:Inverse() * entry.base
	end
	return entry.base
end

local function setPose(state, poseName, duration)
	state.pose = poseName
	for _, entry in ipairs(state.welds) do
		local goal = { C0 = poseTarget(state, entry, poseName) }
		TweenService:Create(entry.weld, TweenInfo.new(duration or 0.25, Enum.EasingStyle.Quad), goal):Play()
	end
end

local function standUp(state)
	if state.pose ~= "Normal" then
		setPose(state, "Normal", 0.2)
		task.wait(0.2)
	end
end

local function wag(state)
	local tail = state.tail
	if not tail or state.wagging then
		return
	end
	state.wagging = true
	task.spawn(function()
		local rest = poseTarget(state, tail, state.pose)
		for i = 1, 6 do
			local angle = (i % 2 == 0) and 35 or -35
			TweenService:Create(tail.weld, TweenInfo.new(0.1), { C0 = rest * CFrame.Angles(0, math.rad(angle), 0) }):Play()
			task.wait(0.1)
		end
		TweenService:Create(tail.weld, TweenInfo.new(0.1), { C0 = poseTarget(state, tail, state.pose) }):Play()
		state.wagging = false
	end)
end

local function faceToward(state, point)
	local pos = state.root.Position
	if flat(point - pos).Magnitude > 0.1 then
		state.root.CFrame = CFrame.lookAt(pos, Vector3.new(point.X, pos.Y, point.Z))
	end
end

local function faceCamera(state)
	faceToward(state, state.room.camera.Position)
end

-- Walks to a spot and waits until the dog gets there (or gives up).
local function walkTo(state, target, timeout)
	local goal = Vector3.new(target.X, state.root.Position.Y, target.Z)
	local started = os.clock()
	while os.clock() - started < (timeout or 6) and state.model.Parent do
		state.humanoid:MoveTo(goal)
		if flat(goal - state.root.Position).Magnitude < 1.5 then
			break
		end
		task.wait(0.1)
	end
	if state.model.Parent then
		state.humanoid:MoveTo(state.root.Position)
	end
end

local function randomSpot(room)
	return Vector3.new(
		room.minX + math.random() * (room.maxX - room.minX),
		room.origin.Y,
		room.minZ + math.random() * (room.maxZ - room.minZ)
	)
end

-- Starts an action: stops idling, stands the dog up. Returns false if busy.
local function begin(state)
	if state.busy then
		return false
	end
	state.busy = true
	state.humanoid:MoveTo(state.root.Position)
	standUp(state)
	return true
end

local function finish(state)
	state.busy = false
	state.nextIdle = os.clock() + 3 + math.random() * 3
	updateStats(state)
end

---------------------------------------------------------------------------
-- Petting (drag across the dog)
---------------------------------------------------------------------------

local function onPet(state, player)
	if player ~= state.player then
		return
	end
	local now = os.clock()
	if state.lastPet and now - state.lastPet < 0.35 then
		return
	end
	state.lastPet = now
	state.petUntil = now + 1.5
	local profile = DogData.get(player)
	if not profile or not profile.Dog then
		return
	end
	if not state.busy then
		state.humanoid:MoveTo(state.root.Position)
		if state.pose == "LieDown" then
			setPose(state, "Normal", 0.2)
		end
		faceCamera(state)
	end
	profile.Dog.Happiness = clamp(profile.Dog.Happiness + 2)
	if not state.lastHeart or now - state.lastHeart > 1 then
		state.lastHeart = now
		bubble(state, "❤️")
		wag(state)
	end
	updateStats(state)
end

---------------------------------------------------------------------------
-- Buttons: Call, Feed, Water, Treat
---------------------------------------------------------------------------

local function call(state, profile)
	if not begin(state) then
		return
	end
	bubble(state, "❗")
	walkTo(state, state.room.front, 6)
	faceCamera(state)
	setPose(state, "Sit", 0.25)
	wag(state)
	profile.Dog.Happiness = clamp(profile.Dog.Happiness + 1)
	finish(state)
end

local function eatAt(state, spot, bowl)
	walkTo(state, spot, 8)
	faceToward(state, bowl)
	setPose(state, "Eat", 0.25)
	task.wait(1.6)
	setPose(state, "Normal", 0.25)
	task.wait(0.25)
end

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
	if not begin(state) then
		return
	end
	profile.Food -= 1
	DogData.sync(state.player)
	eatAt(state, state.room.foodSpot, state.room.foodBowl)
	dog.Hunger = clamp(dog.Hunger + 35)
	dog.Happiness = clamp(dog.Happiness + 3)
	bubble(state, "🍖")
	notify(state.player, "Yum! " .. dogLabel(state) .. " loved that.")
	finish(state)
end

local function giveWater(state, profile)
	local dog = profile.Dog
	if dog.Thirst >= 98 then
		notify(state.player, dogLabel(state) .. " isn't thirsty right now.")
		return
	end
	if not begin(state) then
		return
	end
	eatAt(state, state.room.waterSpot, state.room.waterBowl)
	dog.Thirst = clamp(dog.Thirst + 40)
	bubble(state, "💧")
	finish(state)
end

local function giveTreat(state, profile)
	local dog = profile.Dog
	if profile.Treats <= 0 then
		notify(state.player, "No treats left! Buy some in the Shop.")
		return
	end
	if not begin(state) then
		return
	end
	profile.Treats -= 1
	DogData.sync(state.player)
	walkTo(state, state.room.front, 6)
	faceCamera(state)
	dog.Happiness = clamp(dog.Happiness + 20)
	dog.Hunger = clamp(dog.Hunger + 5)
	state.focused = true
	bubble(state, "🦴")
	wag(state)
	notify(state.player, dogLabel(state) .. " is super focused. The next trick will work!")
	finish(state)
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
		faceCamera(state)
		task.wait(0.2)
	elseif trickId == "Jump" then
		state.humanoid.Jump = true
		task.wait(1.2)
	end
end

local function practiceTrick(state, profile, trickId)
	local trick = findTrick(trickId)
	if not trick then
		return
	end
	local dog = profile.Dog
	if dog.Hunger < 15 or dog.Thirst < 15 then
		notify(state.player, dogLabel(state) .. " is too hungry or thirsty to focus. Take care of it first!")
		return
	end
	if not begin(state) then
		return
	end
	if flat(state.room.front - state.root.Position).Magnitude > 2.5 then
		walkTo(state, state.room.front, 6)
	end
	faceCamera(state)
	task.wait(0.4)

	local progress = dog.Tricks[trickId] or 0
	local learned = progress >= Config.PracticeToLearn
	local chance = 0.35 + progress * 0.1 + (dog.Happiness / 100) * 0.2
	local success = learned or state.focused or math.random() < chance
	state.focused = false

	if success then
		playTrick(state, trickId)
		dog.Happiness = clamp(dog.Happiness + 3)
		wag(state)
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
	finish(state)
end

---------------------------------------------------------------------------
-- Ball
---------------------------------------------------------------------------

local function throwBall(state, profile)
	if not begin(state) then
		return
	end
	local room = state.room
	local start = room.ballStart
	local target = randomSpot(room)
	target = Vector3.new(target.X, room.origin.Y + 0.5, math.min(target.Z, room.origin.Z - 2))
	local flight = 1.0
	local velocity = (target - start) / flight + Vector3.new(0, 0.5 * workspace.Gravity * flight, 0)

	local ball = Instance.new("Part")
	ball.Name = "Ball"
	ball.Shape = Enum.PartType.Ball
	ball.Size = Vector3.new(1, 1, 1)
	ball.Color = Color3.fromRGB(190, 230, 60)
	ball.Material = Enum.Material.SmoothPlastic
	ball.CFrame = CFrame.new(start)
	ball.Parent = room.model
	ball:SetNetworkOwner(nil)
	ball.AssemblyLinearVelocity = velocity
	bubble(state, "👀")
	task.wait(0.6)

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
		local head = state.model:FindFirstChild("Head")
		ball.CanCollide = false
		ball.Massless = true
		ball.CFrame = head.CFrame * CFrame.new(0, -0.3 * state.scale, -0.9 * state.scale)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = head
		weld.Part1 = ball
		weld.Parent = ball
		walkTo(state, room.front, 10)
		faceCamera(state)
		wag(state)
		profile.Dog.Happiness = clamp(profile.Dog.Happiness + 10)
		DogData.addCoins(state.player, 3)
		bubble(state, "🎾")
		notify(state.player, "Good catch! +3 coins")
		task.wait(0.4)
	else
		notify(state.player, dogLabel(state) .. " lost the ball.")
	end

	ball:Destroy()
	finish(state)
end

---------------------------------------------------------------------------
-- Rooms and the player's body
---------------------------------------------------------------------------

local function assignRoom(player)
	local slot = 0
	while usedSlots[slot] do
		slot += 1
	end
	usedSlots[slot] = true
	local model, info = RoomBuilder.build(slot)
	info.model = model
	model.Parent = roomsFolder
	rooms[player] = { model = model, info = info, slot = slot }
	player:SetAttribute("RoomCamera", info.camera)
	return rooms[player]
end

local function releaseRoom(player)
	local room = rooms[player]
	if room then
		rooms[player] = nil
		usedSlots[room.slot] = nil
		room.model:Destroy()
	end
end

-- The player doesn't walk: their body waits, frozen, behind the camera.
local function placeCharacter(player, character)
	local room = rooms[player]
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if not room or not hrp then
		return
	end
	task.wait()
	character:PivotTo(CFrame.new(room.info.hidden))
	hrp.Anchored = true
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
	local room = rooms[player]
	if not profile or not profile.Dog or not room then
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
		room = room.info,
		pose = "Normal",
		busy = false,
		petUntil = 0,
		nextIdle = os.clock() + 2,
	}
	for _, entry in ipairs(welds) do
		if entry.group == "Tail" then
			state.tail = entry
		end
	end

	local spot = room.info.front + Vector3.new(0, 1.5 * info.scale, 0)
	model:PivotTo(CFrame.lookAt(spot, Vector3.new(room.info.camera.Position.X, spot.Y, room.info.camera.Position.Z)))

	-- Petting: click and drag across the dog. Custom response = the dog isn't moved by the drag.
	local drag = Instance.new("DragDetector")
	drag.Name = "PetDetector"
	drag.ResponseStyle = Enum.DragDetectorResponseStyle.Custom
	drag.MaxActivationDistance = 40
	drag.Parent = model
	drag.DragStart:Connect(function(who)
		onPet(state, who)
	end)
	drag.DragContinue:Connect(function(who)
		onPet(state, who)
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

---------------------------------------------------------------------------
-- Remotes
---------------------------------------------------------------------------

AdoptFn.OnServerInvoke = function(player, breed, name)
	local profile = DogData.get(player)
	if not profile then
		return false, "Still loading, try again in a second."
	end
	if profile.Dog then
		return false, "You already have a puppy!"
	end
	if typeof(breed) ~= "string" or not Config.Breeds[breed] then
		return false, "Pick a puppy first."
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
		return false, "Not enough coins. Play ball or do tricks to earn more!"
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

local ACTIONS = {
	Call = call,
	Feed = feed,
	Water = giveWater,
	Treat = giveTreat,
	Ball = throwBall,
	Trick = practiceTrick,
}

ActionEvent.OnServerEvent:Connect(function(player, action, arg)
	local now = os.clock()
	if lastAction[player] and now - lastAction[player] < 0.3 then
		return
	end
	lastAction[player] = now

	local state = active[player]
	local profile = DogData.get(player)
	local handler = ACTIONS[action]
	if not state or not profile or not profile.Dog or not handler then
		return
	end
	if state.busy then
		notify(player, dogLabel(state) .. " is busy right now.")
		return
	end
	task.spawn(handler, state, profile, arg)
end)

---------------------------------------------------------------------------
-- Main loop: stats drop over time and the dog does its own thing
---------------------------------------------------------------------------

local function idle(state, dog)
	local now = os.clock()
	if state.busy or now < state.petUntil or now < state.nextIdle then
		return
	end
	state.nextIdle = now + 4 + math.random() * 4
	local roll = math.random()
	local sad = moodOf(dog) == "😢"

	if sad and roll < 0.5 then
		setPose(state, "LieDown", 0.4)
	elseif roll < 0.55 then
		if state.pose ~= "Normal" then
			setPose(state, "Normal", 0.2)
		end
		state.humanoid:MoveTo(randomSpot(state.room))
	elseif roll < 0.75 then
		state.humanoid:MoveTo(state.root.Position)
		setPose(state, "Sit", 0.3)
	elseif roll < 0.9 then
		if state.pose ~= "Normal" then
			setPose(state, "Normal", 0.2)
		end
		state.humanoid:MoveTo(state.room.front + Vector3.new(math.random(-3, 3), 0, 0))
	else
		state.humanoid:MoveTo(state.root.Position)
		setPose(state, "LieDown", 0.4)
	end
end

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
				idle(state, dog)
				updateStats(state)
			end
		end
	end
end)

---------------------------------------------------------------------------
-- Players joining and leaving
---------------------------------------------------------------------------

local function onPlayerAdded(player)
	assignRoom(player)
	player.CharacterAdded:Connect(function(character)
		placeCharacter(player, character)
	end)
	if player.Character then
		task.spawn(placeCharacter, player, player.Character)
	end
	DogData.load(player)
	spawnDog(player)
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, player)
end

Players.PlayerRemoving:Connect(function(player)
	despawnDog(player)
	DogData.release(player)
	releaseRoom(player)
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
