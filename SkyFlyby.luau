local Workspace = game:GetService("Workspace")

local SkyFlyby = {}

local WHITE = Color3.fromRGB(255, 247, 218)
local NAVY = Color3.fromRGB(29, 49, 75)
local AQUA = Color3.fromRGB(90, 239, 255)
local LAMP = Color3.fromRGB(255, 232, 132)
local PAINT = {
	Color3.fromRGB(245, 98, 58),
	Color3.fromRGB(68, 184, 219),
	Color3.fromRGB(247, 125, 198),
	Color3.fromRGB(249, 190, 60),
}

local function part(model, name, size, position, color, options)
	local block = Instance.new("Part")
	block.Name = name
	block.Size = size
	block.CFrame = CFrame.new(position)
	block.Color = color
	block.Material = if options and options.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	block.Shape = if options and options.ball then Enum.PartType.Ball else Enum.PartType.Block
	block.Anchored = true
	block.CanCollide = false
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = false
	block.Parent = model
	return block
end

local function airplane(index)
	local model = Instance.new("Model")
	model.Name = string.format("Airplane%02d", index)
	model.WorldPivot = CFrame.identity
	local paint = PAINT[index]
	part(model,"Fuselage",Vector3.new(1.03,0.96,4.25),Vector3.new(0,0,-0.14),WHITE)
	part(model,"Stripe",Vector3.new(1.05,0.28,4.29),Vector3.new(0,-0.12,-0.14),paint)
	part(model,"Nose",Vector3.new(0.77,0.74,0.68),Vector3.new(0,0,-2.5),paint)
	part(model,"Spinner",Vector3.new(0.36,0.36,0.38),Vector3.new(0,0,-2.99),LAMP)
	local propeller = part(model,"Propeller",Vector3.new(0.16,1.43,0.1),Vector3.new(0,0,-2.83),NAVY)
	propeller.CFrame *= CFrame.Angles(0,0,math.rad(38))
	part(model,"Windscreen",Vector3.new(0.79,0.40,1.04),Vector3.new(0,0.65,-0.87),NAVY)
	part(model,"Window",Vector3.new(0.8,0.16,0.37),Vector3.new(0,0.68,-1.18),AQUA)
	part(model,"Wings",Vector3.new(5.36,0.24,1.24),Vector3.new(0,-0.10,0.22),paint)
	part(model,"WingStripe",Vector3.new(4.57,0.034,0.20),Vector3.new(0,0.04,0.05),WHITE)
	for _,sign in {-1,1} do
		part(model,"WingTip",Vector3.new(0.46,0.30,1.15),Vector3.new(sign*2.58,-0.08,0.22),WHITE)
		part(model,"WingLight",Vector3.new(0.25,0.20,0.25),Vector3.new(sign*2.75,0,0.22),if sign==1 then AQUA else LAMP,{neon=true})
	end
	part(model,"TailPlane",Vector3.new(2.36,0.19,0.61),Vector3.new(0,0.14,1.73),paint)
	part(model,"TailFin",Vector3.new(0.23,1.18,0.75),Vector3.new(0,0.82,1.74),paint)
	part(model,"TailLight",Vector3.new(0.19,0.17,0.24),Vector3.new(0,1.41,1.94),LAMP,{neon=true})
	return model
end

local function balloon(index)
	local model = Instance.new("Model")
	model.Name = "Balloon"
	model.WorldPivot = CFrame.identity
	part(model,"Canopy",Vector3.new(2.45,2.55,2.38),Vector3.new(0,0.37,0),PAINT[(index+1)%#PAINT+1],{ball=true})
	part(model,"CanopyStripe",Vector3.new(2.51,0.85,2.44),Vector3.new(0,0.61,0),LAMP,{ball=true})
	part(model,"Basket",Vector3.new(0.88,0.55,0.75),Vector3.new(0,-1.71,0),Color3.fromRGB(149,91,53))
	for _, x in {-0.31,0.31} do
		for _, z in {-0.23,0.23} do
			part(model,"BasketRope",Vector3.new(0.044,0.79,0.044),Vector3.new(x,-1.10,z),NAVY)
		end
	end
	return model
end

-- Consistent spacing keeps every plane separately countable, even in portrait.
local formation = {
	[1] = {{0,0}},
	[2] = {{-0.11,0.054},{0.11,-0.054}},
	[3] = {{-0.13,0.015},{0,-0.067},{0.13,0.055}},
	[4] = {{-0.11,-0.074},{0.11,-0.074},{-0.11,0.073},{0.11,0.073}},
}

function SkyFlyby.new()
	local handler = {}
	local active
	local root
	local objects = {}

	function handler.clear()
		active = nil
		if root then root:Destroy() end
		root = nil
		table.clear(objects)
	end

	function handler.render(schedule, elapsed)
		local camera = Workspace.CurrentCamera
		local size = if camera then camera.ViewportSize else Vector2.zero
		local window
		if schedule and size.X > 0 and size.Y > 0 then
			for _, candidate in ipairs(schedule.flights) do
				if elapsed >= candidate.from and elapsed < candidate.untilTime then
					window = candidate
					break
				end
			end
		end
		if active ~= window then
			handler.clear()
			active = window
			if active then
				root = Instance.new("Folder")
				root.Name = "LocalSkyFlyby"
				for index = 1, active.count do
					objects[index] = if active.kind=="Balloon" then balloon(index) else airplane(index)
				end
			end
		end
		if not active then return end

		local ratio = size.X / size.Y
		local scale = math.min(1, ratio * 0.79)
		local progress = math.clamp((elapsed-active.from)/(active.untilTime-active.from),0,1)
		local span = if active.count > 1 then 0.41 else 0.70
		local centerX = 0.5 + (progress-0.5)*span*(active.direction or 0)
		for index, model in ipairs(objects) do
			local offset = if active.formation then {0,0} else formation[active.count][index]
			if math.abs(model:GetScale() - scale) > 0.005 then
				model:ScaleTo(scale)
			end
			local x = centerX + offset[1]
			local drift = if active.kind=="Balloon" then 0.07 - progress*0.13 else math.sin(progress*math.pi) * -0.020
			local y = 0.215 + offset[2] + drift
			if active.formation then
				-- Leave room at the left for the level label. Keep all baskets in view.
				x = 0.57 + (index - (active.count + 1)/2) * 0.123
				y = 0.21 + math.sin(elapsed * 1.2 + index) * 0.023
			end
			local ray = camera:ViewportPointToRay(size.X*x, size.Y*y)
			local position = ray.Origin + ray.Direction * 23
			if active.kind == "Airplane" then
				local heading = camera.CFrame.RightVector * active.direction + camera.CFrame.LookVector * 0.20
				model:PivotTo(CFrame.lookAt(position,position+heading,camera.CFrame.UpVector)*CFrame.Angles(0,0,math.rad(16)*active.direction))
			else
				model:PivotTo(CFrame.new(position))
			end
			if model.Parent ~= root then model.Parent = root end
		end
		if not root.Parent then root.Parent = Workspace end
	end

	return handler
end

return SkyFlyby