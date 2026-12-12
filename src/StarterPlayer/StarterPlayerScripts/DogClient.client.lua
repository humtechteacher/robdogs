-- DogClient (LocalScript in StarterPlayerScripts)
-- First-person core: a fixed camera looking into your puppy's room, the
-- "Choose your puppy" screen, stat bars, the button bar, tricks and the shop.
-- Petting needs no code here: the dog has a DragDetector the server listens to.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local Config = require(ReplicatedStorage:WaitForChild("DogConfig"))
local DogBuilder = require(ReplicatedStorage:WaitForChild("DogBuilder"))
local remotes = ReplicatedStorage:WaitForChild("DogRemotes")
local AdoptFn = remotes:WaitForChild("Adopt")
local BuyFn = remotes:WaitForChild("Buy")
local ActionEvent = remotes:WaitForChild("Action")
local NotifyEvent = remotes:WaitForChild("Notify")

local CREAM = Color3.fromRGB(255, 249, 238)
local BROWN = Color3.fromRGB(92, 64, 51)
local ORANGE = Color3.fromRGB(255, 165, 79)
local FONT = Enum.Font.FredokaOne

---------------------------------------------------------------------------
-- Camera: fixed, looking into the room. Your own body is hidden.
---------------------------------------------------------------------------

local camera = workspace.CurrentCamera

local function applyCamera()
	local cf = player:GetAttribute("RoomCamera")
	if typeof(cf) ~= "CFrame" then
		return
	end
	camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = cf
	camera.FieldOfView = 60
end

local function hide(part)
	if part:IsA("BasePart") then
		part.LocalTransparencyModifier = 1
	end
end

local function hideCharacter(character)
	for _, d in ipairs(character:GetDescendants()) do
		hide(d)
	end
	character.DescendantAdded:Connect(hide)
end

player:GetAttributeChangedSignal("RoomCamera"):Connect(applyCamera)
player.CharacterAdded:Connect(function(character)
	hideCharacter(character)
	task.wait(0.2)
	applyCamera()
end)
if player.Character then
	hideCharacter(player.Character)
end
applyCamera()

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

local function outline(inst, color, thickness)
	return new("UIStroke", { Color = color or BROWN, Thickness = thickness or 2, Transparency = color and 0 or 0.6, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, inst)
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
		Size = size or UDim2.fromOffset(96, 56),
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
	ZIndex = 30,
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

local coinCard = new("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 12), Size = UDim2.fromOffset(150, 44), BackgroundColor3 = CREAM, Visible = false }, gui)
round(coinCard, 14)
outline(coinCard)
local coinLabel = label(coinCard, { Size = UDim2.fromScale(1, 1), TextSize = 22, TextXAlignment = Enum.TextXAlignment.Center, Text = "" })

---------------------------------------------------------------------------
-- Button bar
---------------------------------------------------------------------------

local bar = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(7 * 96 + 6 * 8, 56), BackgroundTransparency = 1, Visible = false }, gui)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, bar)

local callBtn = button(bar, "📣 Call", Color3.fromRGB(240, 110, 110))
local feedBtn = button(bar, "Feed", Color3.fromRGB(240, 140, 60))
local waterBtn = button(bar, "💧 Water", Color3.fromRGB(70, 150, 240))
local treatBtn = button(bar, "Treat", Color3.fromRGB(200, 120, 200))
local ballBtn = button(bar, "🎾 Ball", Color3.fromRGB(120, 190, 70))
local tricksBtn = button(bar, "⭐ Tricks", Color3.fromRGB(150, 110, 230))
local shopBtn = button(bar, "🛒 Shop", Color3.fromRGB(80, 180, 150))
for i, b in ipairs({ callBtn, feedBtn, waterBtn, treatBtn, ballBtn, tricksBtn, shopBtn }) do
	b.LayoutOrder = i
end

local petHint = label(gui, {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -80),
	Size = UDim2.fromOffset(360, 26),
	TextSize = 16,
	TextXAlignment = Enum.TextXAlignment.Center,
	TextColor3 = Color3.new(1, 1, 1),
	TextStrokeTransparency = 0.4,
	Text = "Click and drag across your puppy to pet it",
	Visible = false,
})

---------------------------------------------------------------------------
-- Tricks menu
---------------------------------------------------------------------------

local trickPanel = new("Frame", {
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -84),
	Size = UDim2.fromOffset(#Config.Tricks * 120 + (#Config.Tricks - 1) * 8 + 16, 64),
	BackgroundColor3 = CREAM,
	Visible = false,
	ZIndex = 5,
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
	local buy = button(row, item.price .. " coins", Color3.fromRGB(90, 190, 110), UDim2.fromOffset(100, 40))
	buy.Position = UDim2.new(1, -108, 0, 8)
	buy.MouseButton1Click:Connect(function()
		local _, message = BuyFn:InvokeServer(item.id)
		toast(message)
	end)
end

---------------------------------------------------------------------------
-- "Choose your puppy" screen
---------------------------------------------------------------------------

local adopt = new("Frame", { Position = UDim2.fromOffset(0, -60), Size = UDim2.new(1, 0, 1, 60), BackgroundColor3 = CREAM, Visible = false, ZIndex = 20 }, gui)
label(adopt, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 0), Size = UDim2.fromOffset(600, 50), TextSize = 40, TextXAlignment = Enum.TextXAlignment.Center, Text = "Choose your puppy", ZIndex = 21 })

local cardRow = new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 70), Size = UDim2.fromOffset(4 * 170 + 3 * 16, 220), BackgroundTransparency = 1, ZIndex = 21 }, adopt)
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder }, cardRow)

local selectedBreed = Config.BreedOrder[1]
local breedCards = {}
local previews = {}

for i, breed in ipairs(Config.BreedOrder) do
	local c = new("TextButton", { Size = UDim2.fromOffset(170, 220), BackgroundColor3 = Color3.new(1, 1, 1), Text = "", AutoButtonColor = true, LayoutOrder = i, ZIndex = 22 }, cardRow)
	round(c, 16)
	local stroke = outline(c)
	local vf = new("ViewportFrame", { Position = UDim2.fromOffset(10, 10), Size = UDim2.fromOffset(150, 160), BackgroundColor3 = Color3.fromRGB(250, 238, 220), Ambient = Color3.fromRGB(200, 200, 200), LightColor = Color3.new(1, 1, 1), ZIndex = 23 }, c)
	round(vf, 12)
	local model, _, info = DogBuilder.build(breed, { display = true })
	model:PivotTo(CFrame.new())
	model.Parent = vf
	local cam = Instance.new("Camera")
	cam.FieldOfView = 40
	cam.CFrame = CFrame.lookAt(Vector3.new(3.2, 2.2, -5.2) * info.scale, Vector3.new(0, 0.2, -0.5) * info.scale)
	cam.Parent = vf
	vf.CurrentCamera = cam
	table.insert(previews, model)
	label(c, { Position = UDim2.fromOffset(0, 176), Size = UDim2.new(1, 0, 0, 34), TextSize = 24, TextXAlignment = Enum.TextXAlignment.Center, Text = breed, ZIndex = 23 })
	breedCards[breed] = stroke
	c.MouseButton1Click:Connect(function()
		selectedBreed = breed
	end)
end

local nameBox = new("TextBox", {
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0.08, 310),
	Size = UDim2.fromOffset(340, 46),
	BackgroundColor3 = Color3.new(1, 1, 1),
	Font = FONT,
	TextSize = 22,
	TextColor3 = BROWN,
	PlaceholderText = "Name your puppy",
	Text = "",
	ClearTextOnFocus = false,
	ZIndex = 22,
}, adopt)
round(nameBox, 12)
outline(nameBox)
local adoptError = label(adopt, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0.08, 362), Size = UDim2.fromOffset(500, 22), TextSize = 16, Font = Enum.Font.Gotham, TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Color3.fromRGB(200, 60, 60), Text = "", ZIndex = 22 })
local adoptBtn = button(adopt, "Adopt!", Color3.fromRGB(90, 190, 110), UDim2.fromOffset(200, 54))
adoptBtn.AnchorPoint = Vector2.new(0.5, 0)
adoptBtn.Position = UDim2.new(0.5, 0, 0.08, 392)
adoptBtn.ZIndex = 22

adoptBtn.MouseButton1Click:Connect(function()
	adoptBtn.Text = "..."
	local ok, message = AdoptFn:InvokeServer(selectedBreed, nameBox.Text)
	adoptBtn.Text = "Adopt!"
	if ok then
		toast(message)
	else
		adoptError.Text = message or "Something went wrong."
	end
end)

-- spin the previews while the screen is open
RunService.RenderStepped:Connect(function()
	if adopt.Visible then
		local angle = os.clock() * 0.8
		for _, model in ipairs(previews) do
			model:PivotTo(CFrame.Angles(0, angle, 0))
		end
		for breed, stroke in pairs(breedCards) do
			local chosen = breed == selectedBreed
			stroke.Color = chosen and ORANGE or BROWN
			stroke.Thickness = chosen and 5 or 2
			stroke.Transparency = chosen and 0 or 0.6
		end
	end
end)

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

callBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Call")
end)
feedBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Feed")
end)
waterBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Water")
end)
treatBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Treat")
end)
ballBtn.MouseButton1Click:Connect(function()
	ActionEvent:FireServer("Ball")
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
	if workspace.CurrentCamera.CameraType ~= Enum.CameraType.Scriptable then
		applyCamera()
	end

	local loaded = player:FindFirstChild("leaderstats") ~= nil
	local dog = myDog()
	local hasDog = dog ~= nil
	adopt.Visible = loaded and not hasDog and not player:GetAttribute("HasDog")
	card.Visible = hasDog
	bar.Visible = hasDog
	coinCard.Visible = hasDog
	petHint.Visible = hasDog and not trickPanel.Visible
	if not hasDog then
		trickPanel.Visible = false
	end

	if dog then
		local name = dog:GetAttribute("DogName") or ""
		local breed = dog:GetAttribute("Breed") or "Puppy"
		local title = name ~= "" and (name .. " the " .. breed) or breed
		cardTitle.Text = title .. "  " .. (dog:GetAttribute("Mood") or "")
		for stat, fill in pairs(bars) do
			local value = dog:GetAttribute(stat) or 0
			fill.Size = UDim2.fromScale(math.clamp(value / 100, 0, 1), 1)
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
	local coinCount = coins and coins.Value or 0
	coinLabel.Text = "Coins: " .. coinCount
	coinsLabel.Text = "You have " .. coinCount .. " coins"

	task.wait(0.2)
end
