-- DogData (ModuleScript)
-- Each player's coins, items and dog, saved with DataStores.
-- Saving turns itself off (with a warning) if the place isn't published
-- or Studio Access to API Services is off, so the game still runs.

local DataStoreService = game:GetService("DataStoreService")
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("DogConfig"))

local STORE_NAME = "DogGameSave_v1"

local storeOk, store = pcall(DataStoreService.GetDataStore, DataStoreService, STORE_NAME)
if not storeOk then
	warn("[DogData] Saving is off: " .. tostring(store)
		.. " (publish the place and enable Studio Access to API Services to turn it on)")
	store = nil
end

local profiles = {} -- [Player] = profile table
local DogData = {}

local function keyFor(player)
	return "User_" .. player.UserId
end

local function defaults()
	return {
		Coins = Config.StartingCoins,
		Food = Config.StartingFood,
		Treats = Config.StartingTreats,
		Collar = false,
		Dog = nil, -- { Breed, Name, Hunger, Thirst, Happiness, Tricks = { [trickId] = progress } }
	}
end

function DogData.load(player)
	local ok, data = false, nil
	if store then
		for _ = 1, 3 do
			ok, data = pcall(store.GetAsync, store, keyFor(player))
			if ok then
				break
			end
			task.wait(1)
		end
		if not ok then
			warn("[DogData] Couldn't load " .. player.Name .. "'s save: " .. tostring(data)
				.. " (this session won't save, so the old save isn't overwritten)")
		end
	end

	if not player.Parent then
		return nil
	end

	local profile = defaults()
	if ok and type(data) == "table" then
		for key, value in pairs(data) do
			profile[key] = value
		end
	end
	if profile.Dog and not profile.Dog.Tricks then
		profile.Dog.Tricks = {}
	end
	profile._canSave = ok

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = profile.Coins
	coins.Parent = leaderstats
	leaderstats.Parent = player

	profiles[player] = profile
	DogData.sync(player)
	return profile
end

function DogData.get(player)
	return profiles[player]
end

-- Copies the profile into leaderstats and player attributes so the UI can show it.
function DogData.sync(player)
	local p = profiles[player]
	if not p then
		return
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	if leaderstats and leaderstats:FindFirstChild("Coins") then
		leaderstats.Coins.Value = p.Coins
	end
	player:SetAttribute("Food", p.Food)
	player:SetAttribute("Treats", p.Treats)
	player:SetAttribute("Collar", p.Collar)
	player:SetAttribute("HasDog", p.Dog ~= nil)
	for _, trick in ipairs(Config.Tricks) do
		player:SetAttribute("Trick_" .. trick.id, p.Dog and p.Dog.Tricks[trick.id] or 0)
	end
end

function DogData.addCoins(player, amount)
	local p = profiles[player]
	if p then
		p.Coins += amount
		DogData.sync(player)
	end
end

function DogData.spend(player, amount)
	local p = profiles[player]
	if not p or p.Coins < amount then
		return false
	end
	p.Coins -= amount
	DogData.sync(player)
	return true
end

function DogData.save(player)
	local p = profiles[player]
	if not p or not p._canSave or not store then
		return
	end
	local data = {
		Coins = p.Coins,
		Food = p.Food,
		Treats = p.Treats,
		Collar = p.Collar,
		Dog = p.Dog,
	}
	local ok, err = pcall(store.SetAsync, store, keyFor(player), data, { player.UserId })
	if not ok then
		warn("[DogData] Save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

function DogData.release(player)
	DogData.save(player)
	profiles[player] = nil
end

function DogData.saveAll()
	for player in pairs(profiles) do
		task.spawn(DogData.save, player)
	end
end

return DogData
