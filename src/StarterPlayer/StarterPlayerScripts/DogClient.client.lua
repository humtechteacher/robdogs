-- DogClient (LocalScript in StarterPlayerScripts)
-- Builds the on-screen UI: your dog's stat bars, the action buttons,
-- the tricks menu, the shop and the adopt dialog.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("DogConfig"))
local remotes = ReplicatedStorage:WaitForChild("DogRemotes")
local AdoptFn = remotes:WaitForChild("Adopt")
local BuyFn = remotes:WaitForChild("Buy")
local ActionEvent = remotes:WaitForChild("Action")
local NotifyEvent = remotes:WaitForChild("Notify")

local CREAM = Color3.fromRGB(255, 249, 238)
local BROWN = Color3.fromRGB(92, 64, 51)
local FONT = Enum.Font.FredokaOne

---------------------------------------------------------------------------
-- UI helpers
---------------------------------------------------------------------------

local function new(className, props, parent)
	local inst = Instance.new(className)
	for key, value in pairs(props) do
		inst[key] = value
	end
	inst.Parent = parent
	return inst
end

local function round(inst, radius)
	new("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, inst)
end

local function outline(inst)
	new("UIStroke", { Color = BROWN, Thickness = 2, Transparency = 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
end

local function label(parent, props)
	local defaults = { BackgroundTransparency = 1, Font = FONT, TextColor3 = BROWN, TextSize = 18, TextXAlignment = Enum.TextXAlignment.Left }
	for key, value in pairs(props) do
		defaults[key] = value
	end
	return new("TextLabel", defaults, parent)
end

local function button(parent, text, color, size)
	local b = new("TextButton", {
		Size = size or UDim2.fromOffset(100, 56),
		BackgroundColor3 = color,
		Text = text,
		Font = FONT,
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0.7,
	}, parent)
	new("UITextSizeConstraint", { MaxTextSize = 20 }, b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4) }, b)
	round(b, 12)
	outline(b)
	return b
end

local gui = new("ScreenGui", { Name = "DogGui", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))

---------------------------------------------------------------------------
-- Notifications
---------------------------------------------------------------------------

local toastLabel = new("TextLabel", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 12),
	Size = UDim2.fromOffset(0, 40),
	AutomaticSize = Enum.AutomaticSize.X,
	BackgroundColor3 = BROWN,
	BackgroundTransparency = 0.1,
	Font = FONT,
	TextSize = 20,
	TextColor3 = Color3.new(1, 1, 1),
	Text = "",
	Visible = false,
	ZIndex = 10,
}, gui)
new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }, toastLabel)
round(toastLabel, 12)

local toastCount = 0
local function toast(text)
	if not text or text == "" then
		return
	end
	toastCount += 1
	local myCount = toastCount
	toastLabel.Text = text
	toastLabel.Visible = true
	task.delay(2.8, function()
		if toastCount == myCount then
			toastLabel.Visible = false
		end
	end)
end
NotifyEvent.OnClientEvent:Connect(toast)

---------------------------------------------------------------------------
-- Dog card (name + stat bars)
---------------------------------------------------------------------------

local card = new("Frame", { Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(260, 140), BackgroundColor3 = CREAM, Visible = false }, gui)
round(card, 14)
outline(card)
new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 8) }, card)
local cardTitle = label(card, { Size = UDim2.new(1, 0, 0, 28), TextSize = 22, TextTruncate = Enum.TextTruncate.AtEnd })

local bars = {}
local function makeBar(stat, text, color, y)
	label(card, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(84, 22), TextSize = 16, Text = text })
	local back = new("Frame", { Position = UDim2.new(0, 88, 0, y + 3), Size = UDim2.new(1, -88, 0, 16), BackgroundColor3 = Color3.fromRGB(232, 222, 208) }, card)
	round(back, 8)
	local fill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color }, back)
	round(fill, 8)
	bars[stat] = fill
end
makeBar("Hunger", "🍖 Hunger", Color3.fromRGB(255, 150, 60), 38)
makeBar("Thirst", "💧 Thirst", Color3.fromRGB(80, 160, 255), 68)
makeBar("Happiness", "❤️ Happy", Color3.fromRGB(255, 105, 150), 98)

local hint = label(gui, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -20),
	Size = UDim2.fromOffset(440, 46),
	BackgroundTransparency = 0,
	BackgroundColor3 = CREAM,
	TextSize = 20,
	TextXAlignment = Enum.TextXAlignment.Center,
	Text = "🐶 Visit the kennel to adopt a puppy!",
})
round(hint, 12)
outline(hint)

---------------------------------------------------------------------------
-- Action bar
---------------------------------------------------------------------------

local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(6 * 100 + 5 * 8, 56), BackgroundTransparency = 1, Visible = false }, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)

local feedBtn = button(bar, "Feed", Color3.fromRGB(240, 140, 60))
local waterBtn = button(bar, "💧 Water", Color3.fromRGB(70, 150, 240))
local treatBtn = button(bar, "Treat", Color3.fromRGB(200, 120, 200))
local fetchBtn = button(bar, "🎾 Fetch", Color3.fromRGB(120, 190, 70))
local tricksBtn = button(bar, "⭐ Tricks", Color3.fromRGB(150, 110, 230))
local shopBtn = button(bar, "🛒 Shop", Color3.fromRGB(80, 180, 150))
for i, b in ipairs({ feedBtn, waterBtn, treatBtn, fetchBtn, tricksBtn, shopBtn }) do
	b.LayoutOrder = i
end

---------------------------------------------------------------------------
-- Tricks menu
---------------------------------------------------------------------------

local trickPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -84),
	Size = UDim2.fromOffset(#Config.Tricks * 120 + (#Config.Tricks - 1) * 8 + 16, 64),
	BackgroundColor3 = CREAM,
	Visible = false,
}, gui)
round(trickPanel, 14)
outline(trickPanel)
new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingTop = UDim.new(0, 8) }, trickPanel)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, trickPanel)

local trickButtons = {}
for i, trick in ipairs(Config.Tricks) do
	local b = button(trickPanel, trick.name, Color3.fromRGB(150, 110, 230), UDim2.fromOffset(120, 48))
	b.LayoutOrder = i
	b.MouseButton1Click:Connect(function()
		ActionEvent:FireServer("Trick", trick.id)
	end)
	trickButtons[trick.id] = b
end

---------------------------------------------------------------------------
-- Shop
---------------------------------------------------------------------------

local shop = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(360, 80 + #Config.Shop * 64),
	BackgroundColor3 = CREAM,
	Visible = false,
	ZIndex = 5,
}, gui)
round(shop, 16)
outline(shop)
label(shop, { Position = UDim2.fromOffset(16, 8), Size = UDim2.new(1, -70, 0, 34), TextSize = 26, Text = "🛒 Pet Shop" })
local coinsLabel = label(shop, { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(1, -32, 0, 24), TextSize = 18, Text = "" })
local closeShop = button(shop, "X", Color3.fromRGB(220, 90, 90), UDim2.fromOffset(36, 36))
closeShop.Position = UDim2.new(1, -46, 0, 10)
closeShop.MouseButton1Click:Connect(function()
	shop.Visible = false
end)

for i, item in ipairs(Config.Shop) do
	local row = new("Frame", { Position = UDim2.fromOffset(12, 72 + (i - 1) * 64), Size = UDim2.new(1, -24, 0, 56), BackgroundColor3 = Color3.fromRGB(250, 236, 216) }, shop)
	round(row, 10)
	label(row, { Position = UDim2.fromOffset(10, 4), Size = UDim2.new(1, -124, 0, 26), TextSize = 20, Text = item.name })
	label(row, { Position = UDim2.fromOffset(10, 28), Size = UDim2.new(1, -124, 0, 22), TextSize = 14, Font = Enum.Font.Gotham, Text = item.desc, TextTruncate = Enum.TextTruncate.AtEnd })
	local buy = button(row, "🪙 " .. item.price, Color3.fromRGB(90, 190, 110), UDim2.fromOffset(100, 40))
	buy.Position = UDim2.new(1, -108, 0, 8)
	buy.MouseButton1Click:Connect(function()
		local _, message = BuyFn:InvokeServer(item.id)
		toast(message)
	end)
end

---------------------------------------------------------------------------
-- Adopt dialog
---------------------------------------------------------------------------

local adopt = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(340, 190),
	BackgroundColor3 = CREAM,
	Visible = false,
	ZIndex = 5,
}, gui)
round(adopt, 16)
outline(adopt)
local adoptTitle = label(adopt, { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(1, -32, 0, 36), TextSize = 26, Text = "Adopt" })
local nameBox = new("TextBox", {
	Position = UDim2.fromOffset(16, 56),
	Size = UDim2.new(1, -32, 0, 40),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Font = FONT,
	TextSize = 20,
	TextColor3 = BROWN,
	PlaceholderText = "Name your puppy",
	Text = "",
	ClearTextOnFocus = false,
}, adopt)
round(nameBox, 10)
outline(nameBox)
local adoptError = label(adopt, { Position = UDim2.fromOffset(16, 100), Size = UDim2.new(1, -32, 0, 22), TextSize = 14, Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(200, 60, 60), TextWrapped = true })
local adoptBtn = button(adopt, "Adopt!", Color3.fromRGB(90, 190, 110), UDim2.fromOffset(140, 44))
adoptBtn.Position = UDim2.fromOffset(16, 130)
local cancelBtn = button(adopt, "Cancel", Color3.fromRGB(170, 160, 150), UDim2.fromOffset(140, 44))
cancelBtn.Position = UDim2.new(1, -156, 0, 130)

local adoptingBreed = nil
local function openAdopt(breed)
	if player:GetAttribute("HasDog") then
		toast("You already have a dog!")
		return
	end
	adoptingBreed = breed
	adoptTitle.Text = "Adopt a " .. breed
	adoptError.Text = ""
	nameBox.Text = ""
	adopt.Visible = true
	nameBox:CaptureFocus()
end

adoptBtn.MouseButton1Click:Connect(function()
	if not adoptingBreed then
		return
	end
	adoptBtn.Text = "..."
	local ok, message = AdoptFn:InvokeServer(adoptingBreed, nameBox.Text)
	adoptBtn.Text = "Adopt!"
	if ok then
		adopt.Visible = false
		adoptingBreed = nil
		toast(message)
	else
		adoptError.Text = message or "Something went wrong."
	end
end)

cancelBtn.MouseButton1Click:Connect(function()
	adopt.Visible = false
	adoptingBreed = nil
end)

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local breed = prompt:GetAttribute("AdoptBreed")
	if breed then
		openAdopt(breed)
	end
end)

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

feedBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Feed")
end)
waterBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Water")
end)
treatBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Treat")
end)
fetchBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Throw", workspace.CurrentCamera.CFrame.LookVector)
end)
tricksBtn.MouseButton1Click:Connect(function()
	trickPanel.Visible = not trickPanel.Visible
	shop.Visible = false
end)
shopBtn.MouseButton1Click:Connect(function()
	shop.Visible = not shop.Visible
	trickPanel.Visible = false
end)

---------------------------------------------------------------------------
-- Keep the UI up to date
---------------------------------------------------------------------------

local function myDog()
	local folder = workspace:FindFirstChild("Dogs")
	return folder and folder:FindFirstChild("Dog_" .. player.UserId)
end

while true do
	local dog = myDog()
	local hasDog = dog ~= nil
	card.Visible = hasDog
	bar.Visible = hasDog
	hint.Visible = not hasDog and not adopt.Visible
	if not hasDog then
		trickPanel.Visible = false
	end

	if dog then
		local name = dog:GetAttribute("DogName") or ""
		local breed = dog:GetAttribute("Breed") or "Dog"
		local title = name ~= "" and (name .. " the " .. breed) or breed
		cardTitle.Text = title .. "  " .. (dog:GetAttribute("Mood") or "")
		for stat, fill in pairs(bars) do
			local value = dog:GetAttribute(stat) or 0
			fill.Size = UDim2.fromScale(math.clamp(value / 100, 0, 1), 1)
		end
		-- only the owner can pet their dog
		local prompt = dog:FindFirstChild("PetPrompt", true)
		if prompt and not prompt.Enabled then
			prompt.Enabled = true
		end
	end

	feedBtn.Text = "🍖 Feed (" .. (player:GetAttribute("Food") or 0) .. ")"
	treatBtn.Text = "🦴 Treat (" .. (player:GetAttribute("Treats") or 0) .. ")"
	for _, trick in ipairs(Config.Tricks) do
		local progress = player:GetAttribute("Trick_" .. trick.id) or 0
		if progress >= Config.PracticeToLearn then
			trickButtons[trick.id].Text = trick.name .. " ✓"
		else
			trickButtons[trick.id].Text = trick.name .. " " .. progress .. "/" .. Config.PracticeToLearn
		end
	end
	local leaderstats = player:FindFirstChild("leaderstats")
	local coins = leaderstats and leaderstats:FindFirstChild("Coins")
	coinsLabel.Text = "🪙 You have " .. (coins and coins.Value or 0) .. " coins"

	task.wait(0.2)
end
