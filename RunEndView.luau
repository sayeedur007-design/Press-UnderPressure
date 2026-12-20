local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

return function(root)
	local panel = root.Panel
	local dial = panel.ProgressDial
	local card = panel.Explanation
	local area = card.ReasonArea
	local reason = area.Reason
	local restart = panel.RestartRun
	local fit = panel.Fit
	local portraitPositions = {
		[panel.Marquee] = {UDim2.new(0.5, 0, 0, -8), UDim2.fromOffset(302, 52)},
		[panel.FailedLevel] = {UDim2.new(0.5, 0, 0, 55), UDim2.fromOffset(330, 34)},
		[dial] = {UDim2.fromOffset(100, 99), UDim2.fromOffset(208, 208)},
		[card] = {UDim2.fromOffset(19, 281), UDim2.fromOffset(342, 167)},
		[panel.Challenge] = {UDim2.fromOffset(12, 455), UDim2.fromOffset(356, 37)},
		[restart] = {UDim2.new(0.5, 0, 1, -43), UDim2.fromOffset(318, 54)},
	}
	local widePositions = {}
	for object in portraitPositions do
		widePositions[object] = {object.Position, object.Size}
	end
	local dialScale = Instance.new("UIScale", dial)
	local pop = Instance.new("NumberValue")
	pop.Value = 1
	local progress = Instance.new("NumberValue")
	local baseScale = 1
	local popTween, dialTween, buttonTween
	local function fitPanel()
		fit.Scale = baseScale * pop.Value
	end
	pop.Changed:Connect(fitPanel)

	local ticks = {}
	for i = 1, 50 do
		ticks[i] = dial.Segments:WaitForChild(string.format("Tick%02d", i))
	end
	local lit = Color3.fromHex("37E2D1")
	local dark = ticks[1].BackgroundColor3
	local lastStep = 0
	progress.Changed:Connect(function(value)
		local step = math.clamp(math.round(value), 0, #ticks)
		for i = math.min(lastStep, step) + 1, math.max(lastStep, step) do
			ticks[i].BackgroundColor3 = if i <= step then lit else dark
		end
		lastStep = step
	end)

	local function layout()
		local bounds = root.AbsoluteSize
		if bounds.X <= 0 or bounds.Y <= 0 then return end
		local narrow = bounds.X < bounds.Y
		local size = if narrow then Vector2.new(380, 562) else Vector2.new(760, 456)
		panel.Size = UDim2.fromOffset(size.X, size.Y)
		dialScale.Scale = if narrow then 0.86 else 1
		for object, pair in (if narrow then portraitPositions else widePositions) do
			object.Position, object.Size = pair[1], pair[2]
		end
		for _, trim in {panel.Divider, panel.LeftRule, panel.RightRule, panel.LeftLight, panel.RightLight} do
			trim.Visible = not narrow
		end
		baseScale = math.clamp(math.min((bounds.X - 20) / size.X, (bounds.Y - 26) / (size.Y + 12)), 0.05, 1.25)
		fitPanel()
		local width = card.Size.X.Offset - 40
		local height = card.Size.Y.Offset - 69
		local fontSize = if narrow then 23 else 30
		local function measure()
			return TextService:GetTextSize(reason.Text, fontSize, reason.Font, Vector2.new(width, 10000)).Y + 8
		end
		local needed = measure()
		while needed > height and fontSize > 20 do
			fontSize -= 1
			needed = measure()
		end
		reason.TextScaled = false
		reason.TextSize = fontSize
		reason.Position = UDim2.fromOffset(2, 0)
		reason.Size = UDim2.fromOffset(width, math.max(height, needed))
		area.CanvasSize = UDim2.fromOffset(0, math.max(height, needed))
	end
	root:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)

	local function buttonScale(value)
		if buttonTween then buttonTween:Cancel() end
		buttonTween = TweenService:Create(restart.PressScale, TweenInfo.new(0.08), {Scale = value})
		buttonTween:Play()
	end
	restart.MouseButton1Down:Connect(function() buttonScale(0.95) end)
	restart.MouseButton1Up:Connect(function() buttonScale(1) end)
	restart.MouseLeave:Connect(function() buttonScale(1) end)
	local view = {restart = restart}
	function view.clear()
		root.Visible = false
		if popTween then popTween:Cancel() end
		if dialTween then dialTween:Cancel() end
		if buttonTween then buttonTween:Cancel() end
		progress.Value = 0
		pop.Value = 1
		restart.PressScale.Scale = 1
		panel.FailedLevel.Text = ""
		dial.Value.Text = ""
		reason.Text = ""
		area.CanvasPosition = Vector2.zero
	end
	function view.show(level, message)
		view.clear()
		panel.FailedLevel.Text = string.format("LEVEL %02d FAILED", level)
		dial.Value.Text = string.format("%02d / 50", level)
		reason.Text = message
		root.Visible = true
		pop.Value = 0.94
		layout()
		popTween = TweenService:Create(pop, TweenInfo.new(0.16, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Value = 1})
		dialTween = TweenService:Create(progress, TweenInfo.new(0.44, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Value = level})
		popTween:Play()
		dialTween:Play()
	end
	return view
end