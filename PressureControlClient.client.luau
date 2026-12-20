local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
local gui = script.Parent
local remote = ReplicatedStorage:WaitForChild("PressureTaskRemote")
local Config = require(ReplicatedStorage:WaitForChild("PressureTaskConfig"))
local arena = Workspace:WaitForChild("PressureArcadeArena")
local stationFolder = arena:WaitForChild("Stations")
local interactionDistance = arena:GetAttribute("InteractionDistance")
local ArcadeEffects = require(gui:WaitForChild("ArcadeEffects"))
local flyby = require(gui:WaitForChild("SkyFlyby")).new()
local music = require(gui:WaitForChild("PressureBackgroundMusic")).new(player)

local clickAudio = Instance.new("Folder")
clickAudio.Name = "PressureButtonClickAudio"

local buttonClick = Instance.new("AudioPlayer")
buttonClick.Name = "ButtonClick"
buttonClick.Asset = "rbxassetid://73335072616581"
-- Use the first click, skipping the quiet lead-in and the second transient.
buttonClick.PlaybackRegion = NumberRange.new(0.125,0.245)
buttonClick.AutoLoad = true
buttonClick.Volume = 0.16
buttonClick.Parent = clickAudio

local clickOutput = Instance.new("AudioDeviceOutput")
clickOutput.Player = player
clickOutput.Parent = clickAudio

local clickWire = Instance.new("Wire")
clickWire.SourceInstance = buttonClick
clickWire.TargetInstance = clickOutput
clickWire.Parent = clickAudio
clickAudio.Parent = game:GetService("SoundService")
local COLORS = {
	white = Color3.fromRGB(255, 254, 244),
	ink = Color3.fromRGB(25, 48, 65),
	muted = Color3.fromRGB(64, 88, 102),
	face = Color3.fromHex("08753F"),
	ringOn = Color3.fromHex("B7F34A"),
	ringOff = Color3.fromHex("174A33"),
	amber = Color3.fromHex("FFD45A"),
	mint = Color3.fromRGB(210, 247, 226),
	aqua = Color3.fromRGB(153, 231, 238),
	pink = Color3.fromRGB(255, 212, 225),
	red = Color3.fromRGB(163, 39, 56),
	fail = Color3.fromRGB(255, 175, 181),
	blue = Color3.fromRGB(24, 90, 178),
}

local function round(container, fraction)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(fraction, 0)
	corner.Parent = container
end

local function label(parent, name, text, position, size, maxSize, color)
	local node = Instance.new("TextLabel")
	node.Name = name
	node.Position = position
	node.Size = size
	node.BackgroundTransparency = 1
	node.Text = text
	node.TextColor3 = color or COLORS.ink
	node.Font = Enum.Font.GothamBold
	node.TextWrapped = true
	node.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = maxSize
	limit.Parent = node
	node.Parent = parent
	return node
end

-- The cap carries the graphics. The original part still receives input at rest.
local playerGui = player:WaitForChild("PlayerGui")
local surface = Instance.new("SurfaceGui")
surface.Name = "PlayableButtonFace"
surface.Enabled = false
surface.Face = Enum.NormalId.Right
surface.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
surface.CanvasSize = Vector2.new(640, 640)
surface.LightInfluence = 0
surface.Active = false
surface.ResetOnSpawn = false
surface.Parent = playerGui

local face = Instance.new("Frame")
face.Name = "PlazaButton"
face.Size = UDim2.fromScale(1, 1)
face.BackgroundColor3 = COLORS.face
face.BorderSizePixel = 0
face.Parent = surface
round(face, 1)

local stations = {}
local currentStation
local part
local room
local segments
local litSegments

local function refreshPreview(station)
	station.preview.Enabled = station ~= currentStation
	station.preview:WaitForChild("Face").TaskText.Text = if station.model:GetAttribute("OwnerUserId") ~= nil
		then "STATION IN USE" else Config.tasks[1].prompt
end

for _, model in stationFolder:GetChildren() do
	local hitbox = model:WaitForChild("GiantPressureButton")
	local inputSurface = Instance.new("SurfaceGui")
	inputSurface.Name = "PlayableButtonInput_" .. model.Name
	inputSurface.Adornee = hitbox
	inputSurface.Face = surface.Face
	inputSurface.SizingMode = surface.SizingMode
	inputSurface.CanvasSize = surface.CanvasSize
	inputSurface.Active = true
	inputSurface.ResetOnSpawn = false
	inputSurface.Parent = playerGui

	local buttonInput = Instance.new("TextButton")
	buttonInput.Name = "ButtonHitbox"
	buttonInput.Size = UDim2.fromScale(1, 1)
	buttonInput.BackgroundTransparency = 1
	buttonInput.Text = ""
	buttonInput.AutoButtonColor = false
	buttonInput.Active = true
	buttonInput.Parent = inputSurface

	local ring = model:WaitForChild("ButtonTimerRing")
	local ringSegments = {}
	for index = 1, 40 do
		ringSegments[index] = ring:WaitForChild(string.format("Segment%02d", index))
	end

	local station = {
		model=model, hitbox=hitbox, input=buttonInput, ring=ringSegments,
		cap=model:WaitForChild("PressureButtonCap"), preview=hitbox:WaitForChild("ButtonDisplay"),
		effects=ArcadeEffects.new(model),
	}
	stations[model.Name] = station
	model:GetAttributeChangedSignal("OwnerUserId"):Connect(function() refreshPreview(station) end)
	refreshPreview(station)
end

local function selectStation(station)
	local previous = currentStation
	currentStation = station
	part = station and station.hitbox
	room = station and station.effects
	segments = station and station.ring
	litSegments = nil
	surface.Adornee = station and station.cap
	surface.Enabled = station ~= nil
	if previous then refreshPreview(previous) end
	if station then refreshPreview(station) end
end

local finish = Instance.new("UIGradient")
finish.Rotation = 90
finish.Color = ColorSequence.new(Color3.new(1,1,1), Color3.fromHex("CEE4D6"))
finish.Parent = face

local idleTitle = label(face,"StartGame",Config.tasks[1].prompt,UDim2.fromScale(0.11,0.19),UDim2.fromScale(0.78,0.43),74,Color3.new(1,1,1))
idleTitle.Font = Enum.Font.GothamBlack
local prompt = label(face,"TaskText","",UDim2.fromScale(0.13,0.22),UDim2.fromScale(0.74,0.37),79,Color3.new(1,1,1))
prompt.Font = Enum.Font.GothamBlack
local cornerHeadline = label(face,"CornerHeadline","",UDim2.fromScale(0.08,0.20),UDim2.fromScale(0.84,0.31),58,Color3.new(1,1,1))
cornerHeadline.Font = Enum.Font.GothamBlack
cornerHeadline.TextScaled = false
cornerHeadline.TextWrapped = false
cornerHeadline.TextSize = 58
cornerHeadline.Visible = false
local cornerSubtitle = label(face,"CornerSubtitle","",UDim2.fromScale(0.07,0.52),UDim2.fromScale(0.86,0.103),38,Color3.new(1,1,1))
cornerSubtitle.Font = Enum.Font.GothamBold
cornerSubtitle.Visible = false
local puzzleInstruction = label(face,"PuzzleInstruction","",UDim2.fromScale(0.06,0.24),UDim2.fromScale(0.88,0.15),36,Color3.new(1,1,1))
puzzleInstruction.Font = Enum.Font.GothamBlack
puzzleInstruction.Visible = false
local puzzleValue = label(face,"PuzzleValue","",UDim2.fromScale(0.08,0.40),UDim2.fromScale(0.84,0.22),96,Color3.new(1,1,1))
puzzleValue.Font = Enum.Font.GothamBlack
puzzleValue.TextScaled = false
puzzleValue.TextWrapped = false
puzzleValue.Visible = false
local target = label(face,"Target","",UDim2.fromScale(0.19,0.317),UDim2.fromScale(0.62,0.069),41,COLORS.white)
local cue = label(face,"Cue","",UDim2.fromScale(0.14,0.391),UDim2.fromScale(0.72,0.145),79,COLORS.white)
round(cue,0.19)
local hint = label(face,"InputHint","",UDim2.fromScale(0.15,0.547),UDim2.fromScale(0.70,0.084),36,COLORS.white)
local lock = Instance.new("Frame")
lock.Name = "LockIcon"
lock.Position = UDim2.fromScale(0.265,0.390)
lock.Size = UDim2.fromScale(0.115,0.14)
lock.BackgroundTransparency = 1
lock.Visible = false
lock.Parent = face
local shackle = Instance.new("Frame")
shackle.Size = UDim2.fromScale(0.58,0.60)
shackle.BackgroundTransparency = 1
shackle.Parent = lock
round(shackle,0.3)
local outline = Instance.new("UIStroke")
outline.Color = COLORS.white
outline.Thickness = 8
outline.Parent = shackle
local lockBody = Instance.new("Frame")
lockBody.Position = UDim2.fromScale(0,0.41)
lockBody.Size = UDim2.fromScale(1,0.58)
lockBody.BackgroundColor3 = COLORS.white
lockBody.BorderSizePixel = 0
lockBody.Parent = lock
round(lockBody,0.18)
local card = Instance.new("Frame")
card.Name = "Controls"
card.Size = UDim2.fromScale(1,1)
card.BackgroundTransparency = 1
card.Parent = gui

local levelLabel = label(card,"LevelLabel","",UDim2.fromOffset(14,9),UDim2.fromOffset(134,39),22,COLORS.ink)
levelLabel.BackgroundTransparency = 0.07
levelLabel.BackgroundColor3 = COLORS.white
levelLabel.Font = Enum.Font.GothamBlack
levelLabel.Visible = false
round(levelLabel,0.23)

local topPrompt = label(card,"TopPrompt","",UDim2.new(0.5,0,0,10),UDim2.new(0.64,0,0,46),26,COLORS.white)
topPrompt.AnchorPoint = Vector2.new(0.5,0)
topPrompt.Font = Enum.Font.GothamBlack
topPrompt.BackgroundColor3 = COLORS.ink
topPrompt.BackgroundTransparency = 0.07
topPrompt.Visible = false
round(topPrompt,0.25)

local inputStatus = label(card,"ConflictInputStatus","",UDim2.new(0.5,0,0,59),UDim2.fromOffset(146,24),14,COLORS.ink)
inputStatus.AnchorPoint = Vector2.new(0.5,0)
inputStatus.BackgroundColor3 = COLORS.white
inputStatus.BackgroundTransparency = 0.12
inputStatus.Visible = false
round(inputStatus,0.25)

local counterPanel = Instance.new("Frame")
counterPanel.Name = "PuzzleFakeCounter"
counterPanel.AnchorPoint = Vector2.new(0.5,0.5)
counterPanel.BackgroundColor3 = COLORS.ink
counterPanel.BackgroundTransparency = 0.06
counterPanel.Visible = false
counterPanel.Parent = card
round(counterPanel,0.16)
local counterHeading = label(counterPanel,"CounterHeading","COUNTER",UDim2.fromScale(0.06,0.07),UDim2.fromScale(0.88,0.23),36,COLORS.amber)
counterHeading.Font = Enum.Font.GothamBlack
local counterLabel = label(counterPanel,"CounterValue","0",UDim2.fromScale(0.06,0.31),UDim2.fromScale(0.88,0.62),112,COLORS.white)
counterLabel.Font = Enum.Font.GothamBlack

local finishNotice = label(card,"CompletionNotice","",UDim2.new(0.5,0,0,96),UDim2.new(0.80,0,0,42),20,COLORS.ink)
finishNotice.AnchorPoint = Vector2.new(0.5,0)
finishNotice.BackgroundColor3 = COLORS.amber
finishNotice.BackgroundTransparency = 0.05
finishNotice.Visible = false
round(finishNotice,0.22)
local notices = {}
local function showNextNotice()
	if not finishNotice.Parent then return end
	local message = table.remove(notices,1)
	finishNotice.Visible = message ~= nil
	if not message then return end
	finishNotice.Text = message
	task.delay(4.5,showNextNotice)
end
local function notifyCompletion(username)
	table.insert(notices,username .. " completed all 50 levels!")
	if not finishNotice.Visible then showNextNotice() end
end

local runEnd = require(gui:WaitForChild("RunEndView"))(gui:WaitForChild("RunEnd"))

-- Frame the starting view once; the regular Roblox camera takes over immediately.
local function frameSpawn(character)
	task.spawn(function()
		local root = character:WaitForChild("HumanoidRootPart",10)
		if not root then return end
		local humanoid = character:WaitForChild("Humanoid",10)
		if not humanoid then return end
		RunService:BindToRenderStep("PressurePlazaSpawn",Enum.RenderPriority.Camera.Value+1,function()
			local camera = Workspace.CurrentCamera
			if not camera or camera.CameraSubject ~= humanoid then return end
			RunService:UnbindFromRenderStep("PressurePlazaSpawn")
			local originalMinZoom = player.CameraMinZoomDistance
			local startingZoom = math.clamp(128,originalMinZoom,player.CameraMaxZoomDistance)
			if startingZoom > originalMinZoom then
				player.CameraMinZoomDistance = startingZoom
				task.delay(0.18,function()
					if player.CameraMinZoomDistance == startingZoom then
						player.CameraMinZoomDistance = originalMinZoom
					end
				end)
			end
			local focus = root.Position
			local direction = Vector3.new(0.06,0.79,0.61).Unit
			camera.CFrame = CFrame.lookAt(focus+direction*startingZoom,focus)
			camera.Focus = CFrame.new(focus)
		end)
	end)
end
player.CharacterAdded:Connect(frameSpawn)
if player.Character then frameSpawn(player.Character) end

local state = "Ready"
local attemptId
local activeRule
local deadline
local duration
local skySchedule
local puzzlePresentation
local pendingStation
local gestureStation
local pressingInput
local holdAttempt
local gestureInput
local gestureAction
local gestureAttempt
local lockoutVersion = 0
local joltTween
local function drawRing(fraction)
	if not segments then return end
	local count = math.ceil(math.clamp(fraction,0,1)*#segments)
	if count == litSegments then return end
	litSegments = count
	for index, segment in ipairs(segments) do
		local lit = index <= count
		segment.Color = if lit then COLORS.ringOn else COLORS.ringOff
		segment.Material = if lit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function setIdle(idle)
	if room then room.setIdle(idle) end
	idleTitle.Visible = idle
	prompt.Visible = not idle
	levelLabel.Visible = true
	if idle then
		music.showStartScreen()
		levelLabel.Text = "LEVEL 01"
		drawRing(0)
	end
end
setIdle(true)

local function invalidateGesture()
	pressingInput = nil
	holdAttempt = nil
	gestureInput = nil
	gestureAction = nil
	gestureAttempt = nil
	gestureStation = nil
end

local function startOrRestart(station)
	if state == "Complete" or state == "GameOver" then
		remote:FireServer("Restart")
	elseif state == "Ready" and station then
		pendingStation = station
		state = "Starting"
		remote:FireServer("Start",station.model.Name)
	end
end

local function usesPressDuration(rule)
	return rule == "holdTwo" or rule == "shortPresses" or rule == "releaseWindow"
		or rule == "tapThenHold" or rule == "brakeCheck" or rule == "releaseOnAirplane"
end

local function pointer(input)
	return input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1
end

local function onPressDown(station, input)
	if not pointer(input) or pressingInput then return end
	if state == "Ready" then
		if station.model:GetAttribute("OwnerUserId") ~= nil then return end
	elseif (state ~= "Running" and state ~= "Complete") or station ~= currentStation then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position-station.hitbox.Position).Magnitude > interactionDistance then return end

	pressingInput = input
	gestureInput = input
	gestureStation = station
	gestureAttempt = attemptId
	gestureAction = if state ~= "Running" then "Start"
		elseif activeRule == "sky" or activeRule == "opening" or activeRule == "pressPhases" or activeRule == "inequality" then "Press"
		elseif usesPressDuration(activeRule) then "Hold"
		else "Tap"
	station.effects.press()
	if gestureAction == "Hold" then
		holdAttempt = attemptId
		remote:FireServer("Down",attemptId,station.model.Name)
	elseif gestureAction == "Press" then
		remote:FireServer("Tap",attemptId,station.model.Name)
	end

	if buttonClick.IsPlaying then buttonClick:Stop() end
	buttonClick.TimePosition = buttonClick.PlaybackRegion.Min
	buttonClick:Play()
end

local function cancelGesture()
	if not pressingInput then return end
	local station = gestureStation
	if holdAttempt and (activeRule == "holdTwo" or activeRule == "releaseOnAirplane") then
		remote:FireServer("Cancel",holdAttempt,station.model.Name)
	end
	invalidateGesture()
	station.effects.resetMotion()
end

UserInputService.WindowFocusReleased:Connect(cancelGesture)
UserInputService.InputEnded:Connect(function(input)
	if input ~= pressingInput then return end
	if input.UserInputState == Enum.UserInputState.Cancel then
		cancelGesture()
		return
	end
	pressingInput = nil
	gestureStation.effects.release()
	if holdAttempt then
		remote:FireServer("Up",holdAttempt,gestureStation.model.Name)
		holdAttempt = nil
	end
end)

for _, station in stations do
	station.input.InputBegan:Connect(function(input) onPressDown(station,input) end)
	station.input.Activated:Connect(function(input)
		if input ~= gestureInput or station ~= gestureStation then return end
		gestureInput = nil
		if gestureAction == "Start" and (state == "Ready" or state == "Complete") then
			startOrRestart(station)
		elseif gestureAction == "Tap" and state == "Running" and gestureAttempt == attemptId then
			remote:FireServer("Tap",attemptId,station.model.Name)
		end
	end)
end

runEnd.restart.Activated:Connect(function() startOrRestart() end)

local function portraitViewport()
	local camera = Workspace.CurrentCamera
	return camera and camera.ViewportSize.Y > camera.ViewportSize.X
end

local function setCue(text, action, targetText, color, icon)
	cue.Text = text or ""
	cue.BackgroundColor3 = color or COLORS.face
	cue.BackgroundTransparency = if color then 0 else 1
	target.Text = targetText or ""
	hint.Text = if action == cue.Text then "" else action or ""
	lock.Visible = icon == "locked" or icon == "unlocked"
	local clueVisible = cue.Text~="" or hint.Text~="" or target.Text~="" or lock.Visible
	prompt.Position = if clueVisible then UDim2.fromScale(0.13,0.11) else UDim2.fromScale(0.13,if portraitViewport() then 0.17 else 0.22)
	prompt.Size = if clueVisible then UDim2.fromScale(0.74,0.212) else UDim2.fromScale(0.74,0.37)
	cue.Position = if lock.Visible then UDim2.fromScale(0.42,0.391) else UDim2.fromScale(0.14,0.391)
	cue.Size = if lock.Visible then UDim2.fromScale(0.38,0.145) else UDim2.fromScale(0.72,0.145)
	shackle.Position = if icon=="unlocked" then UDim2.fromScale(0.01,0.01) else UDim2.fromScale(0.21,0.05)
	shackle.Rotation = if icon=="unlocked" then -27 else 0
end

local shapeColors = {
	RED=Color3.fromHex("F0445A"),
	BLUE=Color3.fromHex("2269DA"),
	PURPLE=Color3.fromHex("943DDA"),
}

local cornerColors = {
	Circle=shapeColors.RED,
	Square=shapeColors.BLUE,
	Triangle=shapeColors.PURPLE,
	Star=Color3.fromHex("C27808"),
}

local shapeBorder = Color3.fromHex("FFEA45")
local shapeBorderWidth = 0.023

local function polygonPoints(name)
	local points = {}
	local count = if name == "Star" then 10 else 3
	for index = 0, count-1 do
		local angle = index*math.pi*2/count
		local radius = if name == "Star" and index%2 == 1 then 0.236 else 0.5
		points[index+1] = Vector2.new(0.5,0.5) + Vector2.new(math.sin(angle),-math.cos(angle))*radius
	end
	return points
end

local function insetPolygon(points, inset)
	local result = {}
	for index, point in ipairs(points) do
		local before = (point-points[(index-2)%#points+1]).Unit
		local after = (points[index%#points+1]-point).Unit
		local firstNormal = Vector2.new(-before.Y,before.X)
		local secondNormal = Vector2.new(-after.Y,after.X)
		-- Intersect the two inset edges so the border follows each tip and notch.
		result[index] = point + (firstNormal+secondNormal)*(inset/(1+firstNormal:Dot(secondNormal)))
	end
	return result
end

local function shapeFrame(parent, name, color, x, y, width, height)
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.BorderSizePixel = 0
	frame.BackgroundColor3 = color
	frame.Position = UDim2.fromScale(x,y)
	frame.Size = UDim2.fromScale(width,height)
	frame.Parent = parent
	return frame
end

local function fillPolygon(panel, name, points, color, zIndex)
	local layer = shapeFrame(panel,name,color,0,0,1,1)
	layer.BackgroundTransparency = 1
	layer.ZIndex = zIndex
	local rows = 128
	for row = 0, rows-1 do
		local y = (row+0.5)/rows
		local crossings = {}
		for index, first in ipairs(points) do
			local second = points[index%#points+1]
			if (first.Y > y) ~= (second.Y > y) then
				local fraction = (y-first.Y)/(second.Y-first.Y)
				table.insert(crossings,first.X+(second.X-first.X)*fraction)
			end
		end
		table.sort(crossings)
		for index = 1, #crossings, 2 do
			local strip = shapeFrame(layer,"Strip",color,crossings[index],row/rows,crossings[index+1]-crossings[index],1/rows)
			strip.ZIndex = zIndex
		end
	end
end

local function showShape(name, colorName)
	local panel = Instance.new("Frame")
	panel.Name = "CornerShape"
	panel.BackgroundTransparency = 1
	if colorName then
		panel.AnchorPoint = Vector2.new(0.5,0.5)
		panel.Position = UDim2.fromScale(0.80,0.31)
		panel.Size = UDim2.fromScale(0.24,0.24)
		Instance.new("UIAspectRatioConstraint",panel).AspectRatio = 1
	else
		panel.AnchorPoint = Vector2.new(0,0.5)
		panel.Visible = false
	end

	local fillColor = if colorName then shapeColors[colorName] else cornerColors[name]
	local inset = shapeBorderWidth
	if name == "Circle" or name == "Square" then
		local outline = shapeFrame(panel,"YellowOutline",shapeBorder,0,0,1,1)
		local fill = shapeFrame(panel,"ShapeFill",fillColor,inset,inset,1-2*inset,1-2*inset)
		fill.ZIndex = 2
		if name == "Circle" then
			round(outline,0.5)
			round(fill,0.5)
		end
	else
		local points = polygonPoints(name)
		fillPolygon(panel,"YellowOutline",points,shapeBorder,1)
		fillPolygon(panel,"ShapeFill",insetPolygon(points,inset),fillColor,2)
	end
	panel.Parent = card
	return panel
end

local cornerShape
local placeCornerAtButton = false
local previousClockTime

local function positionCornerShape()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local worldPoint = part.Position + camera.CFrame.RightVector*7.5 + Vector3.new(0,1.4,0)
	local point, onScreen = camera:WorldToScreenPoint(worldPoint)
	local x = point.X-card.AbsolutePosition.X
	local y = point.Y-card.AbsolutePosition.Y
	local size = math.min(150,math.min(card.AbsoluteSize.X,card.AbsoluteSize.Y)*0.23,card.AbsoluteSize.X-x-8)
	cornerShape.Visible = onScreen and size >= 20
	if cornerShape.Visible then
		cornerShape.Position = UDim2.fromOffset(x,math.clamp(y,size/2,card.AbsoluteSize.Y-size/2))
		cornerShape.Size = UDim2.fromOffset(size,size)
	end
end

local function positionCounter()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	-- The button's local -Z points right when approached from the hub.
	local worldPoint = part.Position + part.CFrame.LookVector*9.4 + Vector3.yAxis*1.25
	local screenPoint = camera:WorldToScreenPoint(worldPoint)
	local _, buttonOnScreen = camera:WorldToScreenPoint(part.Position)
	counterPanel.Visible = buttonOnScreen and screenPoint.Z > 0
	if not counterPanel.Visible then return end

	local bounds = card.AbsoluteSize
	local height = math.clamp(bounds.Y*0.16,54,122)
	local width = math.min(height*1.48,bounds.X*0.29)
	local marginX = width/2+8
	local marginY = height/2+8
	local x = math.clamp(screenPoint.X-card.AbsolutePosition.X,marginX,math.max(marginX,bounds.X-marginX))
	local y = math.clamp(screenPoint.Y-card.AbsolutePosition.Y,marginY,math.max(marginY,bounds.Y-marginY))
	counterPanel.Position = UDim2.fromOffset(x,y)
	counterPanel.Size = UDim2.fromOffset(width,height)
end

local function renderPuzzleVisuals(elapsed)
	if not puzzlePresentation then return end
	if puzzlePresentation.showCounter then positionCounter() end
	if puzzlePresentation.inputAt then
		inputStatus.Text = if elapsed >= puzzlePresentation.inputAt then "INPUT OPEN" else "GET READY"
	end

end

local function clearVisuals()
	if previousClockTime ~= nil then
		Lighting.ClockTime = previousClockTime
		previousClockTime = nil
	end
	if cornerShape then
		cornerShape:Destroy()
		cornerShape = nil
	end
	placeCornerAtButton = false
	cornerHeadline.Visible = false
	cornerSubtitle.Visible = false
	puzzleInstruction.Visible = false
	puzzleValue.Visible = false
	topPrompt.Visible = false
	inputStatus.Visible = false
	counterPanel.Visible = false
	counterLabel.Text = "0"
	puzzlePresentation = nil
	prompt.Text = ""
	skySchedule = nil
	flyby.clear()
end

local function resetStyle()
	clearVisuals()
	lockoutVersion += 1
	if joltTween then joltTween:Cancel() end
	card.Position = UDim2.fromScale(0,0)
	face.BackgroundColor3 = COLORS.face
	runEnd.clear()
	invalidateGesture()
	if room then room.reset() end
end

local function showFailure(reason, number)
	if state ~= "Running" then return end
	state = "GameOver"
	music.stop()
	deadline = nil
	clearVisuals()
	invalidateGesture()
	drawRing(0)
	room.fail()
	face.BackgroundColor3 = COLORS.red
	setCue("PRESSURE LOCKOUT", "")

	runEnd.show(number, reason)

	lockoutVersion += 1
	local version = lockoutVersion
	task.spawn(function()
		for _, x in ipairs({-9,7,-4,0}) do
			if version ~= lockoutVersion then return end
			joltTween = TweenService:Create(card,TweenInfo.new(0.045),{Position=UDim2.fromOffset(x,0)})
			joltTween:Play()
			joltTween.Completed:Wait()
		end
		if version ~= lockoutVersion then return end
		face.BackgroundColor3 = Color3.fromRGB(113,32,45)
	end)
end

remote.OnClientEvent:Connect(function(message,id,number,serverDeadline,serverDuration,taskPrompt,rule,reviveCount,isRevive,presentation,stationName)
	if message == "CompletionNotice" then
		notifyCompletion(id)
	elseif message == "ClaimRejected" then
		if pendingStation and pendingStation.model.Name == id then
			pendingStation.effects.resetMotion()
			pendingStation = nil
			invalidateGesture()
			state = "Ready"
		end
	elseif message == "Ready" then
		resetStyle()
		drawRing(0)
		if room then room.setIdle(true) end
		selectStation(nil)
		pendingStation = nil
		state = "Ready"
		deadline = nil
		attemptId = nil
		setCue("", "")
		setIdle(true)
	elseif message == "Started" then
		local station = stations[stationName]
		if not station then return end
		local firstClaim = currentStation == nil
		if station ~= currentStation then selectStation(station) end
		pendingStation = nil
		if firstClaim then
			music.startRun()
		elseif isRevive then
			music.resumeRun()
		end
		resetStyle()
		state = "Running"
		attemptId = id
		deadline = serverDeadline
		duration = serverDuration
		activeRule = rule
		local clockTime = Config.tasks[number].clockTime
		if clockTime then
			previousClockTime = Lighting.ClockTime
			Lighting.ClockTime = clockTime
		end
		if presentation and presentation.shape then
			placeCornerAtButton = presentation.shapeColor == nil
			cornerShape = showShape(presentation.shape, presentation.shapeColor)
		elseif presentation and presentation.flights then
			skySchedule = presentation
		end
		puzzlePresentation = presentation
		if presentation and presentation.topPrompt then
			topPrompt.Text = presentation.topPrompt
			topPrompt.Visible = true
			inputStatus.Text = "GET READY"
			inputStatus.Visible = true
		end
		if presentation and presentation.showCounter then
			positionCounter()
		end
		levelLabel.Text = string.format("LEVEL %02d",number)
		prompt.Text = taskPrompt
		setIdle(false)
		setCue("", "")
		if placeCornerAtButton then
			local headline, subtitle = taskPrompt:match("^([^\n]+)\n([^\n]+)$")
			-- Wrap the instruction at a fixed point to keep it large on the tilted cap.
			cornerHeadline.Text = (headline or taskPrompt):gsub(" FOR "," FOR\n",1)
			cornerSubtitle.Text = subtitle or ""
			cornerHeadline.Visible = true
			cornerSubtitle.Visible = true
			prompt.Visible = false
		elseif presentation and (presentation.showSpelling or presentation.showNumberSequence) then
			local instruction,value = taskPrompt:match("^([^\n]+)\n([^\n]+)$")
			local showSequence = presentation.showNumberSequence == true
			puzzleInstruction.Text = instruction
			puzzleInstruction.TextWrapped = showSequence
			puzzleInstruction.TextScaled = showSequence
			puzzleInstruction.TextSize = 23
			puzzleValue.Text = value
			puzzleValue.TextSize = if showSequence then 80 else 96
			puzzleInstruction.Visible = true
			puzzleValue.Visible = true
			prompt.Visible = false
		elseif rule == "opening" then
			prompt.Position = UDim2.fromScale(0.11,if portraitViewport() then 0.14 else 0.19)
			prompt.Size = UDim2.fromScale(0.78,0.43)
		end
		drawRing(1)
	elseif message == "GameOver" and id == attemptId then
		showFailure(serverDeadline, number)
	elseif id == attemptId and state == "Running" then
		if message == "FakeCounter" then
			counterLabel.Text = tostring(number)
		elseif message == "Prompt" then
			prompt.Text = number
		elseif message == "TaskCue" then
			setCue(number,serverDeadline,serverDuration,nil,taskPrompt)
		elseif message == "Passed" then
			deadline = nil
			clearVisuals()
			invalidateGesture()
			drawRing(0)
			room.release()
			room.cleared()
			local complete = serverDeadline
			state = if complete then "Complete" else "Transition"
			if complete then
				music.stop()
				prompt.Text = if serverDuration then (Config.tasks[number].completionText or "GAME COMPLETE") else "BUILD COMPLETE"
			end
			setCue("",if complete then "PRESS TO RESTART" else "")
		end
	end
end)

-- Render after the camera so flight direction stays relative to the player's view.
RunService:BindToRenderStep("PressureSkyAndRing",Enum.RenderPriority.Camera.Value+2,function()
	if state == "Running" and deadline then
		local now = Workspace:GetServerTimeNow()
		local remaining = math.max(0,deadline-now)
		drawRing(remaining/duration)
		if placeCornerAtButton then positionCornerShape() end
		local elapsed = now-(deadline-duration)
		renderPuzzleVisuals(elapsed)
		if skySchedule then
			flyby.render(skySchedule,elapsed)
			if skySchedule.answerAt and elapsed >= skySchedule.answerAt then
				prompt.Text = skySchedule.answerPrompt
			end
		end
	end
end)
script.Destroying:Connect(function()
	clickAudio:Destroy()
	for _, station in stations do station.effects.resetMotion() end
	music.destroy()
	RunService:UnbindFromRenderStep("PressureSkyAndRing")
	clearVisuals()
end)
