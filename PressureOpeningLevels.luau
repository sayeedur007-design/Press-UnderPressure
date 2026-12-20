-- Server-only choices live for one run. Each retry gets a new attempt counter.
local Opening = {}
local tenPressGoal = 10
local shapes = {"Square", "Circle", "Triangle", "Star"}
local corners = {Square=4, Circle=0, Triangle=3, Star=10}
local function generateExpression(config, random)
	local a,b,c
	if config.mathLargeOperands then
		repeat
			a = random:NextInteger(5,9)
			b = random:NextInteger(2,7)
			c = random:NextInteger(1,4)
		until a+b+c <= 9+config.mathMaxAnswer
	else
		a = random:NextInteger(1,config.mathOperandMax)
		b = random:NextInteger(1,config.mathOperandMax)
		c = random:NextInteger(1,config.mathOperandMax)
	end
	local sum = a+b+c
	local answer = random:NextInteger(math.max(1,sum-9),math.min(config.mathMaxAnswer,sum-1))
	local d = sum-answer
	return {text=string.format("%d + %d + %d - %d",a,b,c,d), answer=answer}
end

function Opening.newRun(random)
	local function planeStart()
		if random:NextInteger(0, 1) == 1 then
			return random:NextNumber(2.5, 4.5)
		end
		return nil
	end
	return {
		swapCommands = random:NextInteger(0, 1) == 1,
		number = random:NextInteger(10, 99),
		expressions = {},
		planeInstruction = random:NextInteger(1, 2),
		planeStarts = {[7]=planeStart(), [9]=planeStart()},
		pressedAtSeven = false,
		shapes = {[8]=shapes[random:NextInteger(1, 3)], [17]=shapes[random:NextInteger(1,#shapes)]},
		identity = random:NextInteger(1, 2),
		balloons = random:NextInteger(1, 6),
	}
end

function Opening.prepare(tasks, run, level, random)
	local config = tasks[level]
	if run.swapCommands and (level == 2 or level == 3) then
		config = tasks[5 - level]
	end
	local puzzle = {prompt=config.prompt, rule=config.rule, seconds=config.seconds}
	if level == 4 then
		local previous = tasks[if run.swapCommands then 2 else 3]
		puzzle.rule = previous.rule
		if previous.rule == "wait" then puzzle.seconds = previous.seconds end
	elseif level == 5 then
		puzzle.prompt = string.format(config.prompt, run.number)
	elseif config.mathMaxAnswer then
		local expression = run.expressions[level]
		if not expression then
			expression = generateExpression(config,random)
			run.expressions[level] = expression
		end
		puzzle.expression = expression
		puzzle.prompt = string.format(config.prompt,expression.text)
		puzzle.answer = expression.answer
	elseif level == 7 or level == 9 then
		if level == 7 then
			puzzle.prompt = config.prompts[run.planeInstruction]
			run.pressedAtSeven = false
		end
		local from = run.planeStarts[level]
		puzzle.requiresPress = from ~= nil and run.planeInstruction == 1
		if from then
			puzzle.planeStart = from
			puzzle.presentation = {flights={{
				kind="Airplane", from=from, untilTime=from+3.8, direction=1, count=1,
			}}}
		end
	elseif level == 8 or level == 17 then
		local shape = run.shapes[level]
		puzzle.answer = corners[shape]
		puzzle.presentation = {shape=shape}
	elseif level == 10 then
		puzzle.prompt = config.prompts[run.identity]
		local response = config.responses[puzzle.prompt]
		puzzle.rule = if response.taps == 1 then "press" else "wait"
		puzzle.failureReason = response.missedPressReason or response.forbiddenPressReason
	elseif level == 13 then
		puzzle.balloonCount = run.balloons
		puzzle.requiresPress = puzzle.balloonCount % 2 == 0
		puzzle.presentation = {flights={{
			kind="Balloon", from=0, untilTime=config.seconds, count=run.balloons, formation=true,
		}}}
	elseif level == 14 then
		puzzle.answer = math.floor(run.number / 10) + run.number % 10
	elseif level == 15 then
		puzzle.answer = run.balloons
	end
	return puzzle
end

local function pressCount(count)
	return string.format("%d %s",count,if count == 1 then "time" else "times")
end

local function earlyOrForbiddenPlanePress(attempt, elapsed)
	local puzzle = attempt.opening
	if not puzzle.planeStart then
		if attempt.taskNumber == 7 and puzzle.prompt == "ALWAYS PRESS WHEN YOU SEE AN AIRPLANE" then
			return "You pressed when no airplane appeared. You needed to wait."
		end
		return "You pressed when there was no airplane in the sky. You needed to wait."
	end

	if elapsed < puzzle.planeStart then
		if puzzle.requiresPress then
			if attempt.taskNumber == 9 then
				return "You pressed too early. Level 7 told you to wait until the airplane appeared."
			end
			return "You pressed before the airplane appeared, but you needed to wait."
		end
		if attempt.taskNumber == 9 then
			return "You pressed before the airplane appeared. Level 7’s rule required you to wait the whole time."
		end
		return "You pressed before the airplane appeared, but this round required you to wait the whole time."
	end

	if attempt.taskNumber == 9 then
		return "You pressed after the airplane appeared, but Level 7 told you to wait when you saw one."
	end
	return "You pressed after the airplane appeared, but the instruction told you to wait."
end

local function countFailure(attempt)
	local level = attempt.taskNumber
	local puzzle = attempt.opening
	local count = pressCount(attempt.tapCount)
	if puzzle.expression then
		return string.format("%s = %d. You pressed %s.",puzzle.expression.text,puzzle.answer,count)
	elseif level == 8 or level == 17 then
		return string.format("You pressed %s, but the %s needed exactly %d presses, one for each corner.",
			count,string.lower(puzzle.presentation.shape),puzzle.answer)
	elseif level == 14 then
		return string.format("You pressed %s, but the remembered digits added up to exactly %d presses.",
			count,puzzle.answer)
	end
	return string.format("You pressed %s, but %d %s appeared on Level 13.",
		count,puzzle.answer,if puzzle.answer == 1 then "balloon" else "balloons")
end

-- A press is counted on arrival, strictly before the server deadline.
function Opening.press(run, attempt, elapsed)
	local puzzle = attempt.opening
	local rule = puzzle.rule
	if rule == "ignore" then return end
	attempt.tapCount += 1
	if attempt.taskNumber == 7 then run.pressedAtSeven = true end

	if rule == "press" then
		return "pass"
	elseif rule == "wait" then
		if attempt.taskNumber == 4 then
			return "fail", "You pressed the button, but Level 3’s command required you to wait."

		end
		return "fail", puzzle.failureReason or "You pressed the button, but this level required you to wait."
	elseif rule == "airplane" then
		if not puzzle.requiresPress or (puzzle.planeStart and elapsed < puzzle.planeStart) then
			return "fail", earlyOrForbiddenPlanePress(attempt,elapsed)
		end
	elseif rule == "balloons" then
		if not puzzle.requiresPress then
			return "fail", string.format("You pressed, but %d %s appeared on Level 13. The count was odd, so you needed to wait.",
				puzzle.balloonCount,if puzzle.balloonCount == 1 then "balloon" else "balloons")
		end
	elseif rule == "tenPresses" then
		local remaining = tenPressGoal - attempt.tapCount
		if remaining == 0 then return "pass" end
		local prompt = if remaining == 1 then "1 PRESS REMAINING" else remaining .. " PRESSES REMAINING"
		return "prompt", prompt
	end
end

function Opening.finish(attempt)
	local puzzle = attempt.opening
	local rule = puzzle.rule
	if rule == "exact" then
		if attempt.tapCount == puzzle.answer then return "pass" end
		return "fail", countFailure(attempt)
	elseif rule == "airplane" then
		if (attempt.tapCount > 0) == puzzle.requiresPress then return "pass" end
		return "fail", if attempt.taskNumber == 9
			then "The airplane appeared, but you didn’t press before time ran out as Level 7 instructed."
			else "The airplane appeared, but you didn’t press before time ran out."
	elseif rule == "balloons" then
		if (attempt.tapCount > 0) == puzzle.requiresPress then return "pass" end
		return "fail", string.format("You didn’t press before time ran out, but %d balloons appeared on Level 13. The count was even, so you needed to press.",puzzle.balloonCount)
	elseif rule == "wait" or rule == "ignore" then
		return "pass"
	elseif rule == "tenPresses" then
		return "fail", string.format("You pressed %s, but you needed at least %d.",pressCount(attempt.tapCount),tenPressGoal)
	elseif attempt.taskNumber == 4 then
		return "fail", "You didn’t press before time ran out, but Level 3’s command required a press."
	elseif attempt.taskNumber == 12 then
		return "fail", "You didn’t press before time ran out to confirm that you remembered the number from Level 5."
	end
	return "fail", puzzle.failureReason or "You didn’t press the button before time ran out."
end

return Opening