local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local remote = ReplicatedStorage:WaitForChild("PressureTaskRemote")
local Config = require(ReplicatedStorage:WaitForChild("PressureTaskConfig"))
local Scores = require(script.Parent:WaitForChild("HighestTaskScores"))
local Rules = require(script.Parent:WaitForChild("PressureTaskRules"))
local SkyPlan = require(script.Parent:WaitForChild("PressureSkyPlan"))
local Opening = require(script.Parent:WaitForChild("PressureOpeningLevels"))
local random = Random.new()

local arena = Workspace:WaitForChild("PressureArcadeArena")
local stationFolder = arena:WaitForChild("Stations")
local spawnFolder = arena:WaitForChild("Central Hub"):WaitForChild("Spawns")
local interactionDistance = arena:GetAttribute("InteractionDistance")
local stationOwners = {}
local spawnOwners = {}

local function withinReach(player, station)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return root and humanoid and humanoid.Health > 0
		and (root.Position-station.GiantPressureButton.Position).Magnitude <= interactionDistance
end

local SUCCESS_PULSE_SECONDS = 0.45
local sessions = {}
local nextAttemptId = 0
local studioSimulationsEnabled = RunService:IsStudio() and Config.revives.studioSimulationsEnabled

-- Live rewards are intentionally not wired or granted. Before enabling any live tier,
-- configure and verify every product ID, the rewarded-ad product, and a server-side
-- MarketplaceService.ProcessReceipt router. Prompt closure or a client event never grants.
local liveMonetizationEnabled = false

local function newSession()
	return {
		nextTask = 1,
		hasStarted = false,
		advanceAt = nil,
		active = nil,
		gameOver = false,
		runComplete = false,
		revivesUsed = 0,
		openingRun = nil,
		puzzles = {},
		runPuzzles = {},
		inequalities = {},
		skyPuzzles = {},
	}
end

local function durationForTask(taskNumber)
	local seconds = Config.tasks[taskNumber].seconds
	if seconds then return seconds end
	for _, band in ipairs(Config.durationRules) do
		if taskNumber >= band.first and taskNumber <= band.last then
			return band.seconds
		end
	end
	return nil
end

local function resolve(player, session, attempt, passed, reason)
	if attempt.resolved then return end
	attempt.resolved = true
	if passed then
		session.active = nil
		session.nextTask = attempt.taskNumber + 1
		local complete = attempt.taskNumber == Config.playableTaskCount
		local campaignComplete = complete and Config.playableTaskCount == Config.taskCount
		local firstCompletion = Scores.recordPass(player, attempt.taskNumber, campaignComplete)
		if complete then
			session.runComplete = true
		else
			session.advanceAt = Workspace:GetServerTimeNow() + SUCCESS_PULSE_SECONDS
		end
		remote:FireClient(player, "Passed", attempt.id, attempt.taskNumber, complete, campaignComplete)
		if firstCompletion then remote:FireAllClients("CompletionNotice", player.Name) end
	else
		session.gameOver = true
		remote:FireClient(player, "GameOver", attempt.id, attempt.taskNumber, reason, session.revivesUsed)
		session.active = nil
	end
end

local function pass(player, session, attempt)
	resolve(player, session, attempt, true, "")
end

local function fail(player, session, attempt, reason)
	resolve(player, session, attempt, false, reason)
end

local function updateNewRule(player, session, attempt, elapsed, action)
	local state = attempt.ruleState
	local outcome, reason
	if action then
		outcome, reason = Rules.input(state, action, elapsed)
	else
		outcome, reason = Rules.advance(state, elapsed)
	end
	if outcome == "pass" then
		pass(player, session, attempt)
	elseif outcome == "fail" then
		fail(player, session, attempt, reason)
	elseif state.fakeCount ~= nil then
		if state.fakeCount ~= attempt.lastFakeCount then
			attempt.lastFakeCount = state.fakeCount
			remote:FireClient(player,"FakeCounter",attempt.id,state.fakeCount)
		end
	elseif not attempt.skyPresentation then
		local key, cue, hint, target, icon = Rules.view(state)
		if key ~= attempt.lastCue then
			attempt.lastCue = key
			remote:FireClient(player, "TaskCue", attempt.id, cue, hint, target, icon)
		end
	end
end

local function startTask(player, session, isRevive)
	if session.active or session.runComplete then return end
	if session.gameOver and not isRevive then return end

	local taskNumber = session.nextTask
	if taskNumber > Config.playableTaskCount then return end
	local taskConfig = Config.tasks[taskNumber]
	local opening
	if taskNumber <= 20 or taskConfig.mathMaxAnswer then
		opening = Opening.prepare(Config.tasks, session.openingRun, taskNumber, random)
	end
	local duration = if opening then opening.seconds else durationForTask(taskNumber)
	if not duration then return end

	nextAttemptId += 1
	local startedAt = Workspace:GetServerTimeNow()
	local attempt = {
		id = nextAttemptId,
		taskNumber = taskNumber,
		rule = taskConfig.rule,
		startedAt = startedAt,
		deadline = startedAt + duration,
		duration = duration,
		tapCount = 0,
		resolved = false,
	}
	local prompt = taskConfig.prompt
	if opening then
		attempt.opening = opening
		attempt.skyPresentation = opening.presentation
		prompt = opening.prompt
	elseif taskConfig.rule == "inequality" then
		local inequality = session.inequalities[taskNumber]
		if not inequality then
			inequality = Rules.prepareInequality(random)
			session.inequalities[taskNumber] = inequality
		end
		prompt = inequality.prompt
		attempt.ruleState = Rules.new(taskConfig, duration, nil, inequality)
	elseif taskConfig.runPuzzle then
		local puzzle = session.runPuzzles[taskNumber]
		if not puzzle then
			local previous = taskConfig.differentFrom and session.runPuzzles[taskConfig.differentFrom]
			puzzle = Rules.prepareRunPuzzle(taskConfig,previous,random)
			session.runPuzzles[taskNumber] = puzzle
		end
		prompt = puzzle.prompt
		attempt.skyPresentation = puzzle.presentation
		attempt.ruleState = Rules.new(taskConfig,duration,puzzle.phases)
		if puzzle.counterSeed then
			attempt.ruleState.fakeCount = 0
			attempt.ruleState.counterRandom = Random.new(puzzle.counterSeed)
		end
	elseif taskConfig.rule == "sky" then
		local plan = session.skyPuzzles[taskNumber]
		if not plan then
			plan = SkyPlan.prepare(taskConfig.sky, duration, random)
			session.skyPuzzles[taskNumber] = plan
		end
		attempt.skyPresentation = plan.presentation
		attempt.ruleState = Rules.new(taskConfig, duration, plan.phases)
	elseif taskConfig.rule == "releaseOnAirplane" then
		local flights = {taskConfig.airplane}
		if taskConfig.balloon then table.insert(flights,1,taskConfig.balloon) end
		attempt.skyPresentation = {flights=flights}
		attempt.ruleState = Rules.new(taskConfig, duration)
	else
		local phases = session.puzzles[taskNumber]
		if taskConfig.previewShape then
			session.shapeMemory = session.shapeMemory or Rules.newShapeMemory(random)
			attempt.skyPresentation = {shape=session.shapeMemory.shape, shapeColor=session.shapeMemory.color}
		elseif taskConfig.shape then
			attempt.skyPresentation = {shape=taskConfig.shape}
		end
		if taskConfig.memoryQuestion then
			prompt, phases = Rules.prepareMemoryQuestion(taskConfig, session.shapeMemory, random)
		elseif not phases then
			phases = Rules.prepare(taskConfig, duration, random)
			session.puzzles[taskNumber] = phases
		end
		attempt.ruleState = Rules.new(taskConfig, duration, phases)
	end
	session.active = attempt
	session.advanceAt = nil
	session.hasStarted = true
	session.gameOver = false
	remote:FireClient(
		player,
		"Started",
		attempt.id,
		taskNumber,
		attempt.deadline,
		duration,
		prompt,
		if attempt.opening then "opening" else taskConfig.rule,
		session.revivesUsed,
		isRevive == true,
		attempt.skyPresentation,
		session.station.Name
	)
	if attempt.ruleState then updateNewRule(player, session, attempt, 0) end
end

local function updateOpening(player, session, attempt, now)
	local result, detail
	if now >= attempt.deadline then
		result, detail = Opening.finish(attempt)
	else
		result, detail = Opening.press(session.openingRun, attempt, now - attempt.startedAt)
	end
	if result == "prompt" then
		remote:FireClient(player, "Prompt", attempt.id, detail)
	elseif result then
		resolve(player, session, attempt, result == "pass", detail)
	end
end

local function handleStudioRevive(player, session, tier, choice)
	if not studioSimulationsEnabled or not session.gameOver then return end
	if typeof(tier) ~= "number" or tier ~= session.revivesUsed + 1 or tier > Config.revives.maxPerRun then return end

	if tier == 1 then
		if choice == "unavailable" then
			remote:FireClient(player, "ReviveStatus", tier, "Ad unavailable. Revive tier 1 is still available.")
			return
		elseif choice == "skip" then
			remote:FireClient(player, "ReviveStatus", tier, "Ad skipped. Revive tier 1 is still available.")
			return
		elseif choice ~= "complete" then
			return
		end
	else
		if choice == "cancel" then
			remote:FireClient(player, "ReviveStatus", tier, "Purchase canceled. Revive tier " .. tier .. " is still available.")
			return
		elseif choice ~= "complete" then
			return
		end
	end

	session.revivesUsed += 1
	local taskNumber = session.nextTask
	session.gameOver = false
	remote:FireClient(player, "ReviveAccepted", session.revivesUsed, taskNumber)
	-- startTask recreates all per-attempt progress and a fresh full deadline.
	-- Puzzle cues belong to the run; each attempt starts with fresh input counters.
	startTask(player, session, true)
end

local function releaseStation(player, session)
	local station = session.station
	session.station = nil
	session.active = nil
	session.advanceAt = nil
	if station and stationOwners[station] == player then
		stationOwners[station] = nil
		station:SetAttribute("OwnerUserId", nil)
	end
end

local function handleRestart(player, session)
	if not session.gameOver and not session.runComplete then return end
	releaseStation(player, session)
	sessions[player] = newSession()
	remote:FireClient(player, "Ready", 1, Config.tasks[1].prompt, 0)
end

local function addPlayer(player)
	if sessions[player] then return end
	sessions[player] = newSession()
	for index = 1, 4 do
		local spawn = spawnFolder:FindFirstChild(string.format("Spawn%02d", index))
		if spawn and not spawnOwners[spawn] then
			spawnOwners[spawn] = player
			player.RespawnLocation = spawn
			break
		end
	end
end

Players.PlayerAdded:Connect(addPlayer)
Players.PlayerRemoving:Connect(function(player)
	local session = sessions[player]
	if session then releaseStation(player, session) end
	sessions[player] = nil
	for spawn, owner in spawnOwners do
		if owner == player then spawnOwners[spawn] = nil end
	end
end)
for _, player in Players:GetPlayers() do
	addPlayer(player)
end

remote.OnServerEvent:Connect(function(player, action, attemptId, extra)
	local session = sessions[player]
	if not session then return end
	if action == "Start" then
		local station = if typeof(attemptId) == "string" then stationFolder:FindFirstChild(attemptId) else nil
		if not station or session.station or session.hasStarted or stationOwners[station] or not withinReach(player, station) then
			remote:FireClient(player, "ClaimRejected", attemptId)
			return
		end
		-- No yields between checking and assigning the claim.
		stationOwners[station] = player
		session.station = station
		station:SetAttribute("OwnerUserId", player.UserId)
		session.openingRun = Opening.newRun(random)
		session.nextTask = 2
		startTask(player, session, false)
		Scores.recordPass(player, 1)
		return
	elseif action == "Restart" then
		handleRestart(player, session)
		return
	elseif action == "StudioAdResult" or action == "StudioPurchaseResult" then
		handleStudioRevive(player, session, attemptId, extra)
		return
	end

	local station = session.station
	if not station or stationOwners[station] ~= player or extra ~= station.Name then return end
	local attempt = session.active
	if not attempt or attempt.resolved or attempt.id ~= attemptId then return end
	if (action == "Tap" or action == "Down") and not withinReach(player, station) then return end
	local now = Workspace:GetServerTimeNow()
	if attempt.opening then
		if action == "Tap" then updateOpening(player, session, attempt, now) end
	elseif action == "Tap" or action == "Down" or action == "Up" or action == "Cancel" then
		updateNewRule(player, session, attempt, math.min(now, attempt.deadline) - attempt.startedAt, action)
	end
end)

-- The same clock drives every attempt, including the later campaign.
RunService.Heartbeat:Connect(function()
	local now = Workspace:GetServerTimeNow()
	for player, session in pairs(sessions) do
		local attempt = session.active
		if session.advanceAt and now >= session.advanceAt then
			startTask(player, session, false)
		elseif attempt and not attempt.resolved then
			if attempt.opening then
				if now >= attempt.deadline then updateOpening(player, session, attempt, now) end
			else
				updateNewRule(player, session, attempt, now - attempt.startedAt)
			end
		end
	end
end)

-- Monetization remains disabled. This script never assigns MarketplaceService.ProcessReceipt
-- or calls any purchase/ad prompt while product IDs are unset and unverified.