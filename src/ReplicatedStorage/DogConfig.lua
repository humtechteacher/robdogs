-- DogConfig (ModuleScript in ReplicatedStorage)
-- All the numbers and lists for the game live here, so you can tweak
-- breeds, tricks, prices and how fast stats drop without touching other code.

local DogConfig = {}

-- Colors and shape for each breed. scale makes the whole dog bigger.
DogConfig.Breeds = {
	Beagle = { body = Color3.fromRGB(190, 130, 70), accent = Color3.fromRGB(250, 245, 235), ears = Color3.fromRGB(105, 65, 35), earStyle = "floppy", scale = 1 },
	Shiba = { body = Color3.fromRGB(225, 140, 60), accent = Color3.fromRGB(252, 242, 228), ears = Color3.fromRGB(225, 140, 60), earStyle = "pointy", scale = 1 },
	Dalmatian = { body = Color3.fromRGB(248, 248, 248), accent = Color3.fromRGB(235, 235, 235), ears = Color3.fromRGB(35, 35, 35), earStyle = "floppy", scale = 1.15, spots = true },
	Golden = { body = Color3.fromRGB(225, 178, 98), accent = Color3.fromRGB(240, 208, 145), ears = Color3.fromRGB(200, 148, 78), earStyle = "floppy", scale = 1.25 },
}
DogConfig.BreedOrder = { "Beagle", "Shiba", "Dalmatian", "Golden" }

DogConfig.Tricks = {
	{ id = "Sit", name = "Sit" },
	{ id = "LieDown", name = "Lie Down" },
	{ id = "Spin", name = "Spin" },
	{ id = "Jump", name = "Jump" },
}
DogConfig.PracticeToLearn = 5 -- successful practices needed to learn a trick for good

DogConfig.Shop = {
	{ id = "Food", name = "Dog Food", price = 10, desc = "One meal (+35 hunger)" },
	{ id = "Treat", name = "Treat", price = 20, desc = "+20 happiness, next trick always works" },
	{ id = "Collar", name = "Red Collar", price = 75, desc = "Your dog looks extra sharp", once = true },
}

-- How many points each stat loses per second (stats go from 0 to 100)
DogConfig.Decay = { Hunger = 1 / 12, Thirst = 1 / 9, Happiness = 1 / 15 }

DogConfig.StartingCoins = 25
DogConfig.StartingFood = 5
DogConfig.StartingTreats = 1
DogConfig.WalkDistancePerCoin = 40 -- studs you walk with your dog to earn 1 coin

return DogConfig
