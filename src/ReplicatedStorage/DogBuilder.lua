-- DogBuilder (ModuleScript in ReplicatedStorage)
-- Builds a block dog out of parts. Every part is welded to an invisible
-- HumanoidRootPart with a Weld, so tricks can animate the dog by tweening
-- each weld's C0.
--
-- DogBuilder.build(breed, { display = true }) -> an anchored statue (kennel)
-- DogBuilder.build(breed, { collar = true })  -> a walking dog with a Humanoid

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("DogConfig"))

local BLACK = Color3.fromRGB(25, 20, 20)
local COLLAR_RED = Color3.fromRGB(210, 40, 50)

local DogBuilder = {}

function DogBuilder.build(breedName, options)
	options = options or {}
	local b = Config.Breeds[breedName]
	assert(b, "Unknown breed: " .. tostring(breedName))
	local s = b.scale

	local model = Instance.new("Model")
	model.Name = breedName

	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(1.6, 1.2, 2.4) * s
	root.Transparency = 1
	root.CanCollide = not options.display
	root.Anchored = options.display == true
	root.Parent = model
	model.PrimaryPart = root

	local welds = {}

	-- size/pos are for a scale-1 dog; group is "Body", "Head", "Leg" or "Tail"
	local function add(name, size, pos, color, group, rotation)
		local p = Instance.new("Part")
		p.Name = name
		p.Size = size * s
		p.Color = color
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CanCollide = false
		p.Massless = true
		local c0 = CFrame.new(pos * s) * (rotation or CFrame.identity)
		p.CFrame = root.CFrame * c0
		local weld = Instance.new("Weld")
		weld.Part0 = root
		weld.Part1 = p
		weld.C0 = c0
		weld.Parent = p
		p.Parent = model
		table.insert(welds, { weld = weld, base = c0, group = group })
		return p
	end

	add("Body", Vector3.new(1.6, 1.2, 2.4), Vector3.new(0, 0, 0), b.body, "Body")
	add("Belly", Vector3.new(1.4, 0.3, 2.0), Vector3.new(0, -0.5, 0), b.accent, "Body")
	add("Head", Vector3.new(1.2, 1.1, 1.1), Vector3.new(0, 0.75, -1.5), b.body, "Head")
	add("Snout", Vector3.new(0.7, 0.5, 0.6), Vector3.new(0, 0.55, -2.25), b.accent, "Head")
	add("Nose", Vector3.new(0.3, 0.22, 0.12), Vector3.new(0, 0.72, -2.58), BLACK, "Head")
	add("EyeL", Vector3.new(0.18, 0.2, 0.08), Vector3.new(-0.3, 1.0, -2.06), BLACK, "Head")
	add("EyeR", Vector3.new(0.18, 0.2, 0.08), Vector3.new(0.3, 1.0, -2.06), BLACK, "Head")

	if b.earStyle == "pointy" then
		add("EarL", Vector3.new(0.35, 0.5, 0.2), Vector3.new(-0.35, 1.5, -1.4), b.ears, "Head")
		add("EarR", Vector3.new(0.35, 0.5, 0.2), Vector3.new(0.35, 1.5, -1.4), b.ears, "Head")
	else
		add("EarL", Vector3.new(0.22, 0.75, 0.5), Vector3.new(-0.7, 0.7, -1.4), b.ears, "Head")
		add("EarR", Vector3.new(0.22, 0.75, 0.5), Vector3.new(0.7, 0.7, -1.4), b.ears, "Head")
	end

	for _, x in ipairs({ -0.5, 0.5 }) do
		for _, z in ipairs({ -0.8, 0.8 }) do
			add("Leg", Vector3.new(0.4, 0.9, 0.4), Vector3.new(x, -1.0, z), b.body, "Leg")
		end
	end

	add("Tail", Vector3.new(0.25, 0.25, 0.9), Vector3.new(0, 0.6, 1.55), b.body, "Tail", CFrame.Angles(math.rad(-35), 0, 0))

	if b.spots then
		local spots = { Vector3.new(0.35, 0.61, -0.5), Vector3.new(-0.4, 0.61, 0.4), Vector3.new(0.2, 0.61, 0.9), Vector3.new(-0.2, 0.61, -0.9) }
		for _, pos in ipairs(spots) do
			add("Spot", Vector3.new(0.4, 0.05, 0.4), pos, BLACK, "Body")
		end
	end

	if options.collar then
		DogBuilder.addCollar(model, welds, s)
	end

	if not options.display then
		local tagPart = model:FindFirstChild("Head")
		local tag = Instance.new("BillboardGui")
		tag.Name = "NameTag"
		tag.Size = UDim2.fromScale(6, 1)
		tag.StudsOffset = Vector3.new(0, 1.6 * s, 0)
		tag.MaxDistance = 60
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.FredokaOne
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0.3
		label.Text = ""
		label.Parent = tag
		tag.Parent = tagPart

		local humanoid = Instance.new("Humanoid")
		humanoid.RigType = Enum.HumanoidRigType.R15 -- R15 so HipHeight is used for a custom body
		humanoid.HipHeight = 0.85 * s -- gap between the root's bottom and the ground (leg length)
		humanoid.WalkSpeed = 18
		humanoid.UseJumpPower = true
		humanoid.JumpPower = 35
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.BreakJointsOnDeath = false
		humanoid.RequiresNeck = false
		humanoid.Parent = model
	end

	return model, welds, { scale = s, headPivot = CFrame.new(Vector3.new(0, 0.75, -1.5) * s) }
end

function DogBuilder.addCollar(model, welds, s)
	if model:FindFirstChild("Collar") then
		return
	end
	local root = model.PrimaryPart
	local p = Instance.new("Part")
	p.Name = "Collar"
	p.Size = Vector3.new(1.3, 0.35, 0.45) * s
	p.Color = COLLAR_RED
	p.CanCollide = false
	p.Massless = true
	local c0 = CFrame.new(Vector3.new(0, 0.45, -1.05) * s)
	p.CFrame = root.CFrame * c0
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = p
	weld.C0 = c0
	weld.Parent = p
	p.Parent = model
	table.insert(welds, { weld = weld, base = c0, group = "Body" })
end

return DogBuilder
