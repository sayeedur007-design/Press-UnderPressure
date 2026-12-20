local TweenService = game:GetService("TweenService")

local ArcadeEffects = {}

local PRESS_TRAVEL = 0.32
local DIP_SECONDS = 0.075
local MIN_DIP_SECONDS = 0.10
local dip = TweenInfo.new(DIP_SECONDS,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)
local rebound = TweenInfo.new(0.14,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)

function ArcadeEffects.new(arena)
	local cap = arena:WaitForChild("PressureButtonCap")
	local lip = arena:WaitForChild("PlatformNeonLip")
	local plinth = arena:WaitForChild("ButtonPlinthTrim")
	local light = plinth:WaitForChild("ClearLight")
	local idleGlow = lip:WaitForChild("IdleStageGlow")
	local base = cap.CFrame
	local depressed = base*CFrame.new(-PRESS_TRAVEL,0,0)
	local original = cap.Color
	local lipColor = lip.Color
	local capTween
	local pressedAt
	local version = 0
	local clearVersion = 0
	local effects = {}

	local function moveCap(info, goal)
		if capTween then capTween:Cancel() end
		capTween = TweenService:Create(cap,info,goal)
		capTween:Play()
		return capTween
	end

	function effects.setIdle(idle)
		idleGlow.Enabled = idle
	end

	function effects.press()
		version += 1
		pressedAt = os.clock()
		moveCap(dip,{CFrame=depressed})
	end

	function effects.release()
		if not pressedAt then return end
		local remaining = MIN_DIP_SECONDS-(os.clock()-pressedAt)
		pressedAt = nil
		version += 1
		local token = version
		if remaining > 0 then
			task.delay(remaining,function()
				if version == token then moveCap(rebound,{CFrame=base}) end
			end)
		else
			moveCap(rebound,{CFrame=base})
		end
	end

	function effects.cleared()
		clearVersion += 1
		local token = clearVersion
		lip.Color = Color3.fromRGB(255,194,42)
		lip.Material = Enum.Material.Neon
		light.Brightness = 2
		local pulse = TweenInfo.new(0.42,Enum.EasingStyle.Quad,Enum.EasingDirection.Out)
		TweenService:Create(lip,pulse,{Color=lipColor}):Play()
		TweenService:Create(light,pulse,{Brightness=0}):Play()
		task.delay(0.42,function()
			if clearVersion==token then lip.Material=Enum.Material.SmoothPlastic end
		end)
	end

	function effects.fail()
		effects.resetMotion()
		local token = version
		cap.Color = Color3.fromRGB(226,54,72)
		task.spawn(function()
			for _, offset in ipairs({-0.23,0.17,-0.09,0}) do
				if version~=token then return end
				moveCap(TweenInfo.new(0.045),{CFrame=base+Vector3.new(offset,0,0)}).Completed:Wait()
			end
		end)
	end

	function effects.resetMotion()
		version += 1
		pressedAt = nil
		if capTween then capTween:Cancel() end
		cap.CFrame = base
	end

	function effects.reset()
		effects.resetMotion()
		cap.Color = original
	end

	return effects
end

return ArcadeEffects