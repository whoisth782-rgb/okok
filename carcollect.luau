local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local toolTemplate = ServerStorage:WaitForChild("CarToolTemplate")
local plots = Workspace:WaitForChild("Plots")
local activeCars = Workspace:WaitForChild("ActiveCars")
local whiteLine = Workspace:WaitForChild("Whiteline")
local carryEvent = ReplicatedStorage:WaitForChild("CarryCarState")
local baseFullEvent = ReplicatedStorage:WaitForChild("BaseFullEvent")

local storedCars = Workspace:FindFirstChild("StoredCars")
if not storedCars then
	storedCars = Instance.new("Folder")
	storedCars.Name = "StoredCars"
	storedCars.Parent = Workspace
end

local carriedCars = {}
local claimedCars = {}
local cooldowns = {}
local placedCars = {}
local busyHolds = {}
local prompts = {}

local holdTime = 1.25
local grabTime = 1
local grabRange = 10
local toolScale = 0.45
local holdScale = 0.525
local carryScale = 0.525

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

local function setanchored(model, value)
	for _, part in ipairs(baseparts(model)) do
		part.Anchored = value
	end
end

local function prepareparts(model)
	for _, part in ipairs(baseparts(model)) do
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true
		part.AssemblyLinearVelocity = Vector3.zero
		part.AssemblyAngularVelocity = Vector3.zero
	end
end

local function clearwelds(model, weldName)
	for _, item in ipairs(model:GetDescendants()) do
		if item:IsA("WeldConstraint") and item.Name == weldName then
			item:Destroy()
		end
	end
end

local function plotof(player)
	for _, plot in ipairs(plots:GetChildren()) do
		if plot:IsA("Model") and plot:GetAttribute("OwnerId") == player.UserId then
			return plot
		end
	end
end

local function holds(plot)
	local list = {}

	for _, item in ipairs(plot:GetChildren()) do
		if item:IsA("BasePart") and string.match(item.Name, "^Hold%d+$") then
			list[#list + 1] = item
		end
	end

	table.sort(list, function(a, b)
		return tonumber(a.Name:match("%d+")) < tonumber(b.Name:match("%d+"))
	end)

	return list
end

local function holdindex(hold)
	return tonumber(hold.Name:match("%d+")) or 0
end

local function holdyaw(hold)
	local index = holdindex(hold)

	if index >= 1 and index <= 4 then
		return math.rad(-270)
	end

	if index >= 5 and index <= 8 then
		return math.rad(270)
	end

	return 0
end

local function holdcf(model, hold)
	local top = hold.Position.Y + (hold.Size.Y / 2)
	local cf = CFrame.new(hold.Position.X, top, hold.Position.Z) * CFrame.Angles(0, holdyaw(hold), 0)
	model:PivotTo(cf)

	local box, size = model:GetBoundingBox()
	local bottom = box.Position.Y - (size.Y / 2)
	local rise = top - bottom

	if rise ~= 0 then
		cf += Vector3.new(0, rise, 0)
	end

	return cf
end

local function holdercf(base)
	if base.Name == "UpperTorso" or base.Name == "Torso" then
		return base.CFrame * CFrame.new(0, 1.7, -1.35)
	end

	return base.CFrame * CFrame.new(0, 1.7 -1.35)
end

local function holderpart(character)
	local base = character:FindFirstChild("UpperTorso")
		or character:FindFirstChild("Torso")
		or character:FindFirstChild("HumanoidRootPart")

	if not base then
		return
	end

	local existing = character:FindFirstChild("CarCarryHolder")
	if existing then
		existing:Destroy()
	end

	local holder = Instance.new("Part")
	holder.Name = "CarCarryHolder"
	holder.Size = Vector3.new(1, 1, 1)
	holder.Transparency = 1
	holder.CanCollide = false
	holder.CanTouch = false
	holder.CanQuery = false
	holder.Massless = true
	holder.Anchored = false
	holder.CFrame = holdercf(base)
	holder.Parent = character

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = holder
	weld.Parent = holder

	return holder
end

local function setowner(player, model)
	for _, part in ipairs(baseparts(model)) do
		part:SetNetworkOwner(player)
	end
end

local function weldcar(player, model, holder)
	model:PivotTo(holder.CFrame)

	local box, size = model:GetBoundingBox()
	local bottom = box.Position.Y - (size.Y / 2)
	local top = holder.Position.Y + (holder.Size.Y / 2)
	local rise = top - bottom

	if rise ~= 0 then
		model:PivotTo(model:GetPivot() + Vector3.new(0, rise, 0))
	end

	setanchored(model, false)
	prepareparts(model)

	for _, part in ipairs(baseparts(model)) do
		local weld = Instance.new("WeldConstraint")
		weld.Name = "CarryWeld"
		weld.Part0 = holder
		weld.Part1 = part
		weld.Parent = part
	end

	setowner(player, model)
end

local function ownedtool(player)
	local character = player.Character
	if character then
		for _, item in ipairs(character:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("OwnerId") == player.UserId then
				return item
			end
		end
	end

	local backpack = player:FindFirstChildOfClass("Backpack")
	if backpack then
		for _, item in ipairs(backpack:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("OwnerId") == player.UserId then
				return item
			end
		end
	end
end

local function handtool(player)
	local character = player.Character
	if character then
		for _, item in ipairs(character:GetChildren()) do
			if item:IsA("Tool") and item:GetAttribute("OwnerId") == player.UserId then
				return item
			end
		end
	end
end

local function createbackpacktool(player, model)
	local tool = toolTemplate:Clone()
	tool.Name = model.Name
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	tool:SetAttribute("OwnerId", player.UserId)
	tool:SetAttribute("CarName", model.Name)
	tool:SetAttribute("CarRarity", model:GetAttribute("Rarity"))

	local handle = tool:WaitForChild("Handle")
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanTouch = false
	handle.CanQuery = false
	handle.Massless = true
	handle.Transparency = 1

	local baseScale = model:GetAttribute("BaseScale") or model:GetScale()
	model:SetAttribute("BaseScale", baseScale)
	model:ScaleTo(baseScale * toolScale)
	model.Name = "DisplayModel"
	model.Parent = tool
	model:PivotTo(handle.CFrame)

	for _, part in ipairs(baseparts(model)) do
		part.Anchored = false
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Massless = true

		local weld = Instance.new("WeldConstraint")
		weld.Name = "ToolWeld"
		weld.Part0 = handle
		weld.Part1 = part
		weld.Parent = part
	end

	return tool
end

local function updateprompts(player)
	local plot = plotof(player)
	if not plot then
		return
	end

	local tool = ownedtool(player)

	for _, hold in ipairs(holds(plot)) do
		local prompt = prompts[hold]
		if not prompt then
			prompt = Instance.new("ProximityPrompt")
			prompt.Name = "PlaceCarPrompt"
			prompt.ActionText = "Place Car"
			prompt.ObjectText = hold.Name
			prompt.HoldDuration = holdTime
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Enabled = false
			prompt.Parent = hold

			prompt.Triggered:Connect(function(playerHit)
				if playerHit ~= player or busyHolds[hold] or placedCars[hold] then
					return
				end

				local currentPlot = plotof(playerHit)
				if not currentPlot or not hold:IsDescendantOf(currentPlot) then
					return
				end

				local currentTool = ownedtool(playerHit)
				local view = currentTool and currentTool:FindFirstChild("DisplayModel")
				if not currentTool or not view then
					return
				end

				busyHolds[hold] = true

				local carName = currentTool:GetAttribute("CarName") or currentTool.Name
				local carRarity = view:GetAttribute("Rarity") or currentTool:GetAttribute("CarRarity") or ""
				local car = view:Clone()
				car.Name = carName
				car.Parent = storedCars

				currentTool:Destroy()
				updateprompts(playerHit)

				clearwelds(car, "ToolWeld")
				clearwelds(car, "CarryWeld")
				setanchored(car, true)
				prepareparts(car)

				local start = CFrame.new(hold.Position + Vector3.new(0, 6, 0))
				local finish = holdcf(car, hold)
				car:PivotTo(start)

				for step = 1, 18 do
					local alpha = step / 18
					car:PivotTo(start:Lerp(finish, alpha))
					car:ScaleTo(toolScale + ((holdScale - toolScale) * alpha))
					task.wait(0.02)
				end

				car:PivotTo(finish)
				car:ScaleTo(holdScale)
				placedCars[hold] = car
				hold:SetAttribute("CarRarity", carRarity)
				hold:SetAttribute("StoredCarName", carName)
				busyHolds[hold] = nil
			end)

			prompts[hold] = prompt
		end

		prompt.Enabled = tool ~= nil and not busyHolds[hold] and placedCars[hold] == nil
	end
end

local function clearcollectprompt(model)
	local root = rootpart(model)
	local prompt = root and root:FindFirstChild("CollectPrompt")
	if prompt then
		prompt:Destroy()
	end
end

local function clearbillboard(model)
	local root = rootpart(model)
	local board = root and root:FindFirstChild("Billboard")
	if board then
		board:Destroy()
	end
end

local function collectcar(player, model)
	if claimedCars[model] then
		return
	end

	if carriedCars[player] then
		baseFullEvent:FireClient(player, "You can not carry more than one car at once")
		return
	end

	if handtool(player) then
		return
	end

	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local modelRoot = rootpart(model)

	if not root or not modelRoot or (root.Position - modelRoot.Position).Magnitude > grabRange then
		return
	end

	claimedCars[model] = true
	clearcollectprompt(model)
	clearbillboard(model)

	local baseScale = model:GetAttribute("BaseScale") or model:GetScale()
	model:SetAttribute("BaseScale", baseScale)
	model:ScaleTo(baseScale * carryScale)

	local holder = holderpart(character)
	if not holder then
		claimedCars[model] = nil
		return
	end

	model.Parent = Workspace
	weldcar(player, model, holder)
	carriedCars[player] = model
	carryEvent:FireClient(player, true)
	claimedCars[model] = nil
end

local function addcollectprompt(model)
	local root = rootpart(model)
	if not root or root:FindFirstChild("CollectPrompt") then
		return
	end

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "CollectPrompt"
	prompt.ActionText = "Collect"
	prompt.ObjectText = model.Name
	prompt.HoldDuration = grabTime
	prompt.MaxActivationDistance = grabRange
	prompt.RequiresLineOfSight = false
	prompt.Parent = root

	prompt.Triggered:Connect(function(player)
		collectcar(player, model)
	end)
end

local function insidewhite(position)
	local localPosition = whiteLine.CFrame:PointToObjectSpace(position)
	local half = whiteLine.Size / 2

	return math.abs(localPosition.X) <= half.X
		and math.abs(localPosition.Y) <= half.Y + 4
		and math.abs(localPosition.Z) <= half.Z
end

local function modelinsidewhite(model)
	for _, part in ipairs(baseparts(model)) do
		if insidewhite(part.Position) then
			return true
		end
	end

	return false
end

local function playerinsidewhite(player)
	local character = player.Character
	if not character then
		return false
	end

	for _, item in ipairs(character:GetDescendants()) do
		if item:IsA("BasePart") and insidewhite(item.Position) then
			return true
		end
	end

	return false
end

local function bagcar(player, model)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not backpack or not model or not model.Parent then
		return
	end

	local copy = model:Clone()
	copy.Name = model.Name
	clearwelds(copy, "CarryWeld")
	clearwelds(copy, "ToolWeld")
	setanchored(copy, false)
	prepareparts(copy)

	local tool = createbackpacktool(player, copy)
	tool.Parent = backpack

	local character = player.Character
	local holder = character and character:FindFirstChild("CarCarryHolder")
	if holder then
		holder:Destroy()
	end

	carriedCars[player] = nil
	carryEvent:FireClient(player, false)
	model:Destroy()
	updateprompts(player)
end

for _, model in ipairs(activeCars:GetChildren()) do
	addcollectprompt(model)
end

activeCars.ChildAdded:Connect(function(model)
	task.defer(addcollectprompt, model)
end)

RunService.Heartbeat:Connect(function()
	for player, model in pairs(carriedCars) do
		if model and model.Parent then
			local now = os.clock()

			if now - (cooldowns[player] or 0) >= 0.6 and (playerinsidewhite(player) or modelinsidewhite(model)) then
				cooldowns[player] = now
				bagcar(player, model)
			end
		end
	end
end)

Players.PlayerAdded:Connect(function(player)
	player.CharacterAdded:Connect(function()
		task.wait(0.2)
		updateprompts(player)
	end)

	task.defer(updateprompts, player)
end)

Players.PlayerRemoving:Connect(function(player)
	local carried = carriedCars[player]
	if carried then
		carried:Destroy()
	end

	local plot = plotof(player)
	if plot then
		for _, hold in ipairs(holds(plot)) do
			local placed = placedCars[hold]
			if placed then
				placed:Destroy()
			end

			placedCars[hold] = nil
			busyHolds[hold] = nil
			hold:SetAttribute("CarRarity", nil)
			hold:SetAttribute("StoredCarName", nil)

			local prompt = prompts[hold]
			if prompt then
				prompt:Destroy()
				prompts[hold] = nil
			end
		end
	end

	carriedCars[player] = nil
	cooldowns[player] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.defer(updateprompts, player)
end
