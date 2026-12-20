local SkyPlan = {}

-- Each object's onscreen lifetime is also a server input boundary. The client
-- gets only the flight schedule and the time to display the answer prompt.
function SkyPlan.prepare(config, duration, random)
	local start = random:NextNumber(config.delayMin, config.delayMax)
	local phases = {}
	local flights = {}
	local answerAt, answerPrompt

	local function waitUntil(finish, reason)
		table.insert(phases, {last=finish, blockReason=reason})
	end

	local function flight(kind, direction, count, from, untilTime)
		table.insert(flights, {kind=kind, direction=direction, count=count, from=from, untilTime=untilTime})
	end

	local function validFlight(from, direction)
		local finish = from + config.flight
		flight("Airplane", direction, 1, from, finish)
		table.insert(phases, {
			last=finish, taps=1, passOnTap=true,
			missingReason="The airplane flew past before you pressed.",
		})
	end

	local mode = config.mode
	waitUntil(start, "You pressed before the sky event.")
	if mode == "count" then
		local count = random:NextInteger(config.countMin, config.countMax)
		answerAt = start + config.flight
		local extra = config.extra or 0
		answerPrompt = if extra > 0 then "TAP YOUR ANSWER" else "TAP ONCE PER PLANE"
		flight("Airplane", config.direction or 1, count, start, answerAt)
		waitUntil(answerAt, "Wait until the flyby ends to tap your answer.")
		table.insert(phases, {taps=count+extra})
	elseif mode == "single" then
		validFlight(start, config.direction or 1)
	else
		local finish = start + config.decoyFlight
		local isBalloon = mode == "balloon"
		flight(if isBalloon then "Balloon" else "Airplane", 1, 1, start, finish)
		local nextFlyby = finish + config.gap
		if isBalloon then
			waitUntil(finish, "The balloon was a decoy. Wait for the airplane.")
		elseif mode == "left" then
			waitUntil(finish, "That plane was flying right. Wait for a leftward plane.")
		else
			waitUntil(finish, "That was the first airplane. Wait for the second.")
		end
		waitUntil(nextFlyby, "You pressed between flybys.")
		validFlight(nextFlyby, if mode == "left" then -1 else 1)
	end

	assert(flights[#flights].untilTime < duration, "The sky event must fit its level deadline")
	return {
		phases=phases,
		presentation={flights=flights, answerAt=answerAt, answerPrompt=answerPrompt},
	}
end

return SkyPlan