local SoundService = game:GetService("SoundService")

local Config = require(script.Parent:WaitForChild("PressureMusicConfig"))

local BackgroundMusic = {}

local function createTrack(graph, name, assetId)
	if type(assetId) ~= "string" then return nil end
	local digits = assetId:match("^[1-9]%d*$") or assetId:match("^rbxassetid://([1-9]%d*)$")
	if not digits then return nil end

	local audio = Instance.new("AudioPlayer")
	audio.Name = name
	audio.Asset = "rbxassetid://" .. digits
	audio.AutoLoad = true
	audio.Looping = true
	audio.Volume = math.clamp(Config.Volume, 0, 1)
	audio.Parent = graph
	return audio
end

function BackgroundMusic.new(player)
	local graph = Instance.new("Folder")
	graph.Name = "PressureBackgroundMusic"
	local startScreen = createTrack(graph, "StartScreen", Config.StartScreenAssetId)
	local timedRun = createTrack(graph, "TimedRun", Config.TimedRunAssetId)
	local wire
	if startScreen or timedRun then
		local output = Instance.new("AudioDeviceOutput")
		output.Player = player
		output.Parent = graph

		wire = Instance.new("Wire")
		wire.TargetInstance = output
		wire.Parent = graph
		graph.Parent = SoundService
	end

	local activeTrack
	local function stop()
		if not activeTrack then return end
		wire.SourceInstance = nil
		activeTrack:Stop()
		activeTrack = nil
	end

	local function play(track, restart)
		if track == activeTrack and not restart then return end
		stop()
		if not track then return end
		if restart then
			track.TimePosition = 0
		end
		activeTrack = track
		wire.SourceInstance = track
		track:Play()
	end

	return {
		showStartScreen = function()
			play(startScreen, false)
		end,
		startRun = function()
			play(timedRun, true)
		end,
		resumeRun = function()
			play(timedRun, false)
		end,
		stop = stop,
		destroy = function()
			stop()
			graph:Destroy()
		end,
	}
end

return BackgroundMusic
