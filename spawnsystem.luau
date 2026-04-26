local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local storage = ServerStorage:WaitForChild("Cars")

local lifetime = 90
local amount = 3
local radius = 100
local spreadAttempts = 200
local spacing = 20
local margin = 1

local order = {
	"Common",
	"UnCommon",
	"Rare",
	"Epic",
	"Legendary",
	"Mythic",
	"Divine",
	"Secret",
	"OG",
	"Celestial",
	"???",
}

local colors = {
	Common = Color3.fromRGB(88, 249, 42),
	UnCommon = Color3.fromRGB(245, 205, 48),
	Rare = Color3.fromRGB(0, 255, 255),
	Epic = Color3.fromRGB(255, 102, 204),
	Legendary = Color3.fromRGB(239, 184, 56),
	Mythic = Color3.fromRGB(255, 0, 191),
	Divine = Color3.fromRGB(255, 152, 220),
	Secret = Color3.fromRGB(27, 42, 53),
	OG = Color3.fromRGB(91, 93, 105),
	Celestial = Color3.fromRGB(123, 47, 123),
	["???"] = Color3.fromRGB(0, 0, 255),
}

local rank = {}
for index, name in ipairs(order) do
	rank[name] = index
end

local function normalize(name)
	return string.lower(tostring(name or "")):gsub("%s+", "")
end

local canonical = {}
for _, name in ipairs(order) do
	canonical[normalize(name)] = name
end

local function canonicalname(name)
	return canonical[normalize(name)]
end

local active = Workspace:FindFirstChild("ActiveCars")
if not active then
	active = Instance.new("Folder")
	active.Name = "ActiveCars"
	active.Parent = Workspace
end

local state = {}

local foldersByName = {}

local function baseparts(model)
	local list = {}

	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("BasePart") then
			list[#list + 1] = item
		end
	end

	return list
end

local function rootpart(model)
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	model.PrimaryPart = part
	return part
end

local function anchormodel(model, value)
	for _, part in ipairs(baseparts(model)) do
		part.Anchored = value
	end
end

local function modelchoices(folder)
	local list = {}

	for _, item in ipairs(folder:GetChildren()) do
		if item:IsA("Model") then
			list[#list + 1] = item
		end
	end

	return list
end

local function choosemodel(folder)
	local list = modelchoices(folder)
	if #list == 0 then
		return
	end

	return list[math.random(#list)]
end

local function chance(home, other)
	local homeName = canonicalname(home)
	local otherName = canonicalname(other)
	if not homeName or not otherName then
		return 0
	end

	local difference = rank[otherName] - rank[homeName]

	if difference == 0 then
		return 100
	end

	if difference == -1 then
		return 35
	end

	if difference == -2 then
		return 15
	end

	if difference == -3 then
		return 6
	end

	if difference <= -4 then
		return 2
	end

	if difference == 1 then
		return 10
	end

	if difference == 2 then
		return 3
	end

	if difference == 3 then
		return 1
	end

	return 0
end

local function chooserarity(home)
	local total = 0
	local options = {}

	for _, name in ipairs(order) do
		local folder = foldersByName[name]
		if folder and folder:IsA("Folder") then
			local weight = chance(home, name)
			local models = modelchoices(folder)

			if weight > 0 and #models > 0 then
				total += weight
				options[#options + 1] = {
					name = name,
					folder = folder,
					total = total,
				}
			end
		end
	end

	if total == 0 then
		return
	end

	local pick = math.random(total)

	for _, option in ipairs(options) do
		if pick <= option.total then
			return option.name, option.folder
		end
	end
end

local function createbillboard(model, rarityName)
	local root = rootpart(model)
	if not root then
		return
	end

	local board = Instance.new("BillboardGui")
	board.Name = "Billboard"
	board.AlwaysOnTop = true
	board.LightInfluence = 0
	board.MaxDistance = radius
	board.Size = UDim2.fromOffset(260, 120)
	board.StudsOffset = Vector3.new(0, 6, 0)
	board.Enabled = false
	board.Parent = root

	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = board

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Vertical
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = frame

	local rarity = Instance.new("TextLabel")
	rarity.BackgroundTransparency = 1
	rarity.Size = UDim2.new(1, 0, 0, 30)
	rarity.Font = Enum.Font.GothamBold
	rarity.TextScaled = true
	rarity.TextStrokeTransparency = 0.2
	rarity.TextColor3 = colors[rarityName] or Color3.new(1, 1, 1)
	rarity.Text = rarityName
	rarity.LayoutOrder = 1
	rarity.Parent = frame

	local name = Instance.new("TextLabel")
	name.BackgroundTransparency = 1
	name.Size = UDim2.new(1, 0, 0, 35)
	name.Font = Enum.Font.GothamBold
	name.TextScaled = true
	name.TextStrokeTransparency = 0.2
	name.TextColor3 = Color3.new(1, 1, 1)
	name.Text = model.Name
	name.LayoutOrder = 2
	name.Parent = frame

	local timer = Instance.new("TextLabel")
	timer.BackgroundTransparency = 1
	timer.Size = UDim2.new(1, 0, 0, 30)
	timer.Font = Enum.Font.GothamBold
	timer.TextScaled = true
	timer.TextStrokeTransparency = 0.2
	timer.TextColor3 = Color3.fromRGB(255, 0, 0)
	timer.Text = "Despawning in " .. lifetime .. " seconds"
	timer.LayoutOrder = 3
	timer.Parent = frame

	return timer
end

local function canplace(position, cars)
	for _, entry in ipairs(cars) do
		local delta = Vector3.new(position.X, 0, position.Z) - Vector3.new(entry.position.X, 0, entry.position.Z)
		if delta.Magnitude < spacing then
			return false
		end
	end

	return true
end

local function placespawn(model, spawnPoint, cars)
	local halfX = math.max(0, (spawnPoint.Size.X / 2) - margin)
	local halfZ = math.max(0, (spawnPoint.Size.Z / 2) - margin)

	local topY = spawnPoint.Position.Y + (spawnPoint.Size.Y / 2)

	for _ = 1, spreadAttempts do
		local offsetX = halfX > 0 and (math.random() * (halfX * 2) - halfX) or 0
		local offsetZ = halfZ > 0 and (math.random() * (halfZ * 2) - halfZ) or 0
		local point = spawnPoint.CFrame:PointToWorldSpace(Vector3.new(offsetX, spawnPoint.Size.Y / 2, offsetZ))
		local position = Vector3.new(point.X, topY, point.Z)

		if canplace(position, cars) then
			model:PivotTo(CFrame.new(position) * CFrame.Angles(0, math.rad(math.random(0, 359)), 0))

			local box, boxSize = model:GetBoundingBox()
			local bottom = box.Position.Y - (boxSize.Y / 2)
			local rise = topY - bottom

			if rise ~= 0 then
				model:PivotTo(model:GetPivot() + Vector3.new(0, rise, 0))
			end

			return position
		end
	end
end

local function removecar(spawnPoint, model)
	local info = state[spawnPoint]
	if not info then
		return
	end

	for index = #info.cars, 1, -1 do
		if info.cars[index].model == model then
			table.remove(info.cars, index)
			break
		end
	end
end

local function spawncar(spawnPoint)
	local info = state[spawnPoint]
	if not info then
		return
	end

	local rarityName, folder = chooserarity(info.name)
	if not rarityName or not folder then
		return
	end

	local source = choosemodel(folder)
	if not source then
		return
	end

	local model = source:Clone()
	if not rootpart(model) then
		model:Destroy()
		return
	end

	anchormodel(model, true)
	model.Parent = active
	model:SetAttribute("Area", spawnPoint:GetAttribute("Area") or 1)
	model:SetAttribute("BaseScale", model:GetScale())
	model:SetAttribute("Rarity", rarityName)

	local position = placespawn(model, spawnPoint, info.cars)
	if not position then
		model:Destroy()
		return
	end

	info.cars[#info.cars + 1] = {
		model = model,
		position = position,
	}

	local timer = createbillboard(model, rarityName)

	task.spawn(function()
		local remaining = lifetime

		while remaining > 0 and model.Parent == active do
			if timer and timer.Parent then
				timer.Text = "Despawning in " .. remaining .. " seconds"
			end

			task.wait(1)
			remaining -= 1
		end

		removecar(spawnPoint, model)

		if model.Parent == active then
			model:Destroy()
		end

		if spawnPoint.Parent and state[spawnPoint] then
			task.defer(spawncar, spawnPoint)
		end
	end)
end

local function fillspawn(spawnPoint)
	local info = state[spawnPoint]
	if not info then
		return
	end

	while #info.cars < amount do
		local count = #info.cars
		spawncar(spawnPoint)
		task.wait()

		if #info.cars == count then
			break
		end
	end
end

local function setupspawn(folder, spawnPoint)
	local name = canonicalname(folder.Name)
	if not name then
		return
	end

	state[spawnPoint] = {
		name = name,
		cars = {},
	}

	fillspawn(spawnPoint)
end

for _, folder in ipairs(storage:GetChildren()) do
	if folder:IsA("Folder") then
		local name = canonicalname(folder.Name)
		if name then
			foldersByName[name] = folder
		end
	end
end

for _, folder in ipairs(storage:GetChildren()) do
	if folder:IsA("Folder") then
		for _, item in ipairs(folder:GetChildren()) do
			if item:IsA("BasePart") and item.Name == "SpawnPoint" then
				setupspawn(folder, item)
			end
		end
	end
end
