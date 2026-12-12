-- RoomBuilder (ModuleScript)
-- Builds one cozy room per player, far from everyone else's. The camera is
-- fixed inside the room looking at the dog, and the player never walks.

local RoomBuilder = {}

local SPACING = 80 -- studs between neighbouring rooms
local BASE = Vector3.new(0, 0.5, 300) -- where room 0 sits; floor top is at this height

local WALL = Color3.fromRGB(244, 226, 205)
local TRIM = Color3.fromRGB(196, 150, 110)

local function part(parent, name, size, pos, color, props)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.CFrame = CFrame.new(pos)
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for key, value in pairs(props or {}) do
		p[key] = value
	end
	p.Parent = parent
	return p
end

-- Returns the room Model and a table of the spots the game needs.
function RoomBuilder.build(slot)
	local o = BASE + Vector3.new(slot * SPACING, 0, 0)
	local room = Instance.new("Model")
	room.Name = "Room_" .. slot

	part(room, "Floor", Vector3.new(32, 1, 28), o + Vector3.new(0, -0.5, 0), Color3.fromRGB(196, 146, 98), { Material = Enum.Material.WoodPlanks })
	part(room, "Rug", Vector3.new(14, 0.1, 10), o + Vector3.new(0, 0.05, -1), Color3.fromRGB(120, 170, 200), { Material = Enum.Material.Fabric })
	part(room, "BackWall", Vector3.new(32, 14, 1), o + Vector3.new(0, 7, -14.5), WALL)
	part(room, "FrontWall", Vector3.new(32, 14, 1), o + Vector3.new(0, 7, 14.5), WALL)
	part(room, "LeftWall", Vector3.new(1, 14, 30), o + Vector3.new(-16.5, 7, 0), WALL)
	part(room, "RightWall", Vector3.new(1, 14, 30), o + Vector3.new(16.5, 7, 0), WALL)
	part(room, "Ceiling", Vector3.new(34, 1, 30), o + Vector3.new(0, 14.5, 0), Color3.fromRGB(250, 245, 235))

	-- window
	part(room, "WindowFrame", Vector3.new(9, 6, 0.3), o + Vector3.new(6, 7.5, -13.9), TRIM)
	part(room, "WindowGlass", Vector3.new(8, 5, 0.3), o + Vector3.new(6, 7.5, -13.75), Color3.fromRGB(170, 215, 255), { Material = Enum.Material.Neon, Transparency = 0.2 })

	-- picture on the left wall
	part(room, "PictureFrame", Vector3.new(0.2, 3.4, 4.4), o + Vector3.new(-15.9, 8, -3), TRIM)
	part(room, "Picture", Vector3.new(0.2, 2.8, 3.8), o + Vector3.new(-15.8, 8, -3), Color3.fromRGB(250, 200, 120))

	-- dog bed
	part(room, "Bed", Vector3.new(6, 0.8, 4.5), o + Vector3.new(-10, 0.4, -9), Color3.fromRGB(200, 90, 90), { Material = Enum.Material.Fabric })
	part(room, "Cushion", Vector3.new(5, 0.4, 3.5), o + Vector3.new(-10, 0.9, -9), Color3.fromRGB(250, 240, 225), { Material = Enum.Material.Fabric })

	-- bowls
	part(room, "FoodBowl", Vector3.new(2, 0.6, 2), o + Vector3.new(9, 0.3, -7), Color3.fromRGB(200, 200, 210), { Material = Enum.Material.Metal })
	part(room, "Food", Vector3.new(1.6, 0.1, 1.6), o + Vector3.new(9, 0.62, -7), Color3.fromRGB(150, 90, 50))
	part(room, "WaterBowl", Vector3.new(2, 0.6, 2), o + Vector3.new(12, 0.3, -7), Color3.fromRGB(200, 200, 210), { Material = Enum.Material.Metal })
	part(room, "Water", Vector3.new(1.6, 0.1, 1.6), o + Vector3.new(12, 0.62, -7), Color3.fromRGB(80, 160, 255), { Transparency = 0.2 })

	-- plant
	part(room, "Pot", Vector3.new(2, 2, 2), o + Vector3.new(-13.5, 1, -11.5), Color3.fromRGB(200, 110, 70))
	part(room, "Leaves", Vector3.new(4, 4, 4), o + Vector3.new(-13.5, 3.8, -11.5), Color3.fromRGB(80, 160, 80), { Shape = Enum.PartType.Ball, Material = Enum.Material.Grass })

	-- ceiling light
	local lamp = part(room, "Lamp", Vector3.new(4, 0.3, 4), o + Vector3.new(0, 13.85, 0), Color3.fromRGB(255, 244, 214), { Material = Enum.Material.Neon })
	local light = Instance.new("PointLight")
	light.Range = 45
	light.Brightness = 1.6
	light.Color = Color3.fromRGB(255, 236, 200)
	light.Shadows = true
	light.Parent = lamp

	local info = {
		origin = o,
		camera = CFrame.lookAt(o + Vector3.new(0, 5, 9.5), o + Vector3.new(0, 1, -1.5)),
		front = o + Vector3.new(0, 0, 0.5), -- where the dog comes to look at you
		foodSpot = o + Vector3.new(9, 0, -4.8),
		foodBowl = o + Vector3.new(9, 0, -7),
		waterSpot = o + Vector3.new(12, 0, -4.8),
		waterBowl = o + Vector3.new(12, 0, -7),
		ballStart = o + Vector3.new(0, 4.5, 8),
		hidden = o + Vector3.new(0, 4, 13.6), -- the player's body waits here, behind the camera
		minX = o.X - 12,
		maxX = o.X + 12,
		minZ = o.Z - 11,
		maxZ = o.Z + 1,
	}
	return room, info
end

return RoomBuilder
