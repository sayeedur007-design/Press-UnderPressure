local Rules = {}

local memoryShapes = {"Square", "Circle", "Triangle", "Star"}
local memoryColors = {"RED", "BLUE", "PURPLE"}

function Rules.newShapeMemory(random)
	return {
		shape=memoryShapes[random:NextInteger(1,#memoryShapes)],
		color=memoryColors[random:NextInteger(1,#memoryColors)],
		questions={},
	}
end

function Rules.prepareMemoryQuestion(config, memory, random)
	local kind = config.memoryQuestion
	local answer = memory[kind]
	local asked = memory.questions[kind]
	if not asked then
		asked = answer
		if random:NextInteger(1,2) == 2 then
			local alternatives = table.clone(if kind == "shape" then memoryShapes else memoryColors)
			table.remove(alternatives, table.find(alternatives, answer))
			asked = alternatives[random:NextInteger(1,#alternatives)]
		end
		memory.questions[kind] = asked
	end
	local noun = if kind == "shape" then "A " .. string.upper(asked) else asked
	return string.format(config.prompt,noun), {{
		taps=if asked == answer then 1 else 0,
		memoryQuestion={kind=kind, answer=answer, asked=asked},
	}}
end

local function countPhase(cue, taps)
	return {cue=cue, taps=taps}
end

local function memoryPhase(cue, finish, hint)
	return {last=finish, cue=cue, hint=hint or "MEMORIZE · NO INPUT"}
end

local function shuffle(values, random)
	for index = #values, 2, -1 do
		local other = random:NextInteger(1, index)
		values[index], values[other] = values[other], values[index]
	end
	return values
end

local function campaignPuzzle(kind, taskConfig, random, first)
	if kind == "selectiveSum" then
		local bare = random:NextInteger(1,3)
		local total = 0
		local phases = {}
		for index=1,3 do
			local value = if index==1 then first else random:NextInteger(taskConfig.min,taskConfig.max)
			local starred = index~=bare
			if starred then total+=value end
			local clue = if starred then "★  "..value else tostring(value)
			table.insert(phases,memoryPhase(clue,index,string.format("CARD %d/3 · ADD STARS",index)))
		end
		table.insert(phases,countPhase("",total))
		return phases
	elseif kind == "risingNumbers" then
		local numbers = shuffle({1,2,3,4,5,6,7,8,9},random)
		local rises, falls = 0, 0
		for index=2,4 do
			if numbers[index]>numbers[index-1] then rises+=1 else falls+=1 end
		end
		if rises==0 or falls==0 then numbers[2],numbers[3]=numbers[3],numbers[2] end
		local phases = {}
		for index=1,4 do
			local phase = countPhase(tostring(numbers[index]),if index>1 and numbers[index]>numbers[index-1] then 1 else 0)
			phase.last = index*2
			if index==1 then phase.hint="STARTING NUMBER · DO NOT TAP" end
			table.insert(phases,phase)
		end
		return phases
	elseif kind == "reverseCounts" then
		local second = random:NextInteger(taskConfig.min,taskConfig.max-1)
		if second>=first then second+=1 end
		return {
			memoryPhase(string.format("%d  →  %d",first,second),2,"MEMORIZE · ENTER SECOND FIRST"),
			{last=5,cue="WINDOW 1",taps=second}, {last=8,cue="WINDOW 2",taps=first},
		}
	elseif kind == "countChanges" then
		local boundaries = shuffle({2,3,4,5,6},random)
		local switches = {}
		for index=1,first do switches[boundaries[index]]=true end
		local icon = if random:NextInteger(1,2)==1 then "▲" else "●"
		local phases = {}
		for index=1,6 do
			if switches[index] then icon=if icon=="▲" then "●" else "▲" end
			table.insert(phases,memoryPhase(icon,index*0.7,string.format("CARD %d/6 · COUNT CHANGES",index)))
		end
		table.insert(phases,countPhase("",first))
		return phases
	elseif kind == "gapCode" then
		local slots = {"●","●","●"}
		slots[first] = "○"
		return {memoryPhase("1     2     3\n"..table.concat(slots,"    "),2,"REMEMBER THE DARK SLOT"),countPhase("",first)}
	elseif kind == "memorySwap" then
		local icons = shuffle({"▲","●","■"},random)
		local firstIcon, secondIcon = icons[1], icons[2]
		local cards = shuffle({firstIcon,firstIcon,secondIcon,secondIcon},random)
		local phases = {memoryPhase(firstIcon.."  →  "..secondIcon,2,"MEMORIZE THE SECOND ICON")}
		for index, icon in ipairs(cards) do
			table.insert(phases,{last=2+index*1.5,cue=icon,taps=if icon==secondIcon then 1 else 0,hint=string.format("CARD %d/4 · INPUT OPEN",index)})
		end
		return phases
	elseif kind == "missingSlots" then
		local slots = {}
		for index=1,5 do slots[index]=if index<=first then "○" else "●" end
		return {memoryPhase(table.concat(shuffle(slots,random),"  "),2,"COUNT THE EMPTY SLOTS"),countPhase("",first)}
	elseif kind == "reverseIcons" then
		local icons = if random:NextInteger(1,2)==1 then {"☾","★","★"} else {"★","★","☾"}
		local phases = {memoryPhase(table.concat(icons,"  "),2,"MEMORIZE · REPLAY IN REVERSE")}
		for index=1,3 do
			table.insert(phases,{last=2+index*2,cue="WINDOW "..index,taps=if icons[4-index]=="★" then 1 else 0})
		end
		return phases
	elseif kind == "override" then
		return {
			memoryPhase(tostring(first),2,"MEMORIZE"),
			{last=6,cue="INPUT OPEN",taps=first},
			{last=8,cue="HANDS OFF",taps=0,hint="DO NOT TAP"},
			{last=10,cue="TAP ONCE",taps=1,passOnTap=true},
		}
	end
	error("Unknown puzzle " .. tostring(kind))
end

local function makePuzzle(taskConfig, random)
	local kind = taskConfig.puzzle
	local first = if taskConfig.min then random:NextInteger(taskConfig.min,taskConfig.max) else nil
	if kind == "dots" then
		return {countPhase(string.rep("●  ",first),first)}
	elseif kind == "triangles" then
		local icons = {}
		for _=1,first do table.insert(icons,"▲") end
		for _=1,3 do table.insert(icons,"●") end
		for index=#icons,2,-1 do
			local swap = random:NextInteger(1,index)
			icons[index],icons[swap] = icons[swap],icons[index]
		end
		local clue = table.concat(icons," ",1,4) .. "\n" .. table.concat(icons," ",5)
		return {countPhase(clue,first)}
	elseif kind == "number" then
		return {memoryPhase(tostring(first),taskConfig.reveal),countPhase("",first)}
	elseif kind == "missing" then
		return {countPhase(string.format("%d · %d · ? · %d",first,first+1,first+3),first+2)}
	elseif kind == "middle" then
		local second = random:NextInteger(taskConfig.min,taskConfig.max)
		local third = random:NextInteger(taskConfig.min,taskConfig.max)
		return {memoryPhase(string.format("%d   %d   %d",first,second,third),taskConfig.reveal),countPhase("",second)}
	elseif kind == "sum" then
		local second = random:NextInteger(taskConfig.min,taskConfig.max)
		return {
			memoryPhase(tostring(first),taskConfig.reveal,"FLASH 1 OF 2 · NO INPUT"),
			memoryPhase(tostring(second),2*taskConfig.reveal,"FLASH 2 OF 2 · NO INPUT"),
			countPhase("",first+second),
		}
	end
	return campaignPuzzle(kind,taskConfig,random,first)
end

function Rules.prepare(taskConfig, duration, random)
	if taskConfig.puzzle then
		return makePuzzle(taskConfig,random)
	end
	if taskConfig.finalWindow then
		return {{last=duration-taskConfig.finalWindow,cue="WAIT"},countPhase("OPEN",taskConfig.taps)}
	end
	return taskConfig.phases
end

function Rules.prepareInequality(random)
	local fewer = random:NextInteger(0,1) == 0
	local threshold = random:NextInteger(2,9)
	return {
		fewer=fewer,
		threshold=threshold,
		prompt=string.format("PRESS %s THAN %d TIMES",if fewer then "FEWER" else "MORE",threshold),
	}
end

function Rules.new(taskConfig, duration, phases, inequality)
	return {
		config=taskConfig,
		duration=duration,
		phases=phases,
		inequality=inequality,
		index=1,
		count=0,
		step=1,
	}
end

local function advanceBrake(state, elapsed)
	local config = state.config
	if elapsed >= config.tapEnd and state.step == 1 then
		if state.count ~= 2 or state.downAt then return "fail","Finish exactly two taps in the first four seconds." end
		state.step = 2
	end
	if elapsed >= config.holdStart and state.step == 2 then state.step = 3 end
	if state.step == 3 and state.downAt and elapsed >= state.downAt + config.holdFor
		and state.downAt + config.holdFor <= config.holdEnd then
		return "pass"
	end
	if elapsed >= config.holdEnd then return "fail","The HOLD window closed." end
end

local function presses(count)
	return string.format("%d %s",count,if count == 1 then "time" else "times")
end

local function inequalityFailure(state)
	local puzzle = state.inequality
	return string.format("You pressed %s. You needed %s than %d.",
		presses(state.count),if puzzle.fewer then "fewer" else "more",puzzle.threshold)
end

local backwardsLines = {
	{text="SSERP TON OD", decoded="DO NOT PRESS", taps=0},
	{text="ECNO SSERP", decoded="PRESS ONCE", taps=1},
	{text="ECIWT SSERP", decoded="PRESS TWICE", taps=2},
}
local spellings = {
	{correct="BUTTON", incorrect="BUTON"},
	{correct="AIRPLANE", incorrect="AIRPALNE"},
	{correct="BALLOON", incorrect="BALOON"},
	{correct="TRIANGLE", incorrect="TRIANLGE"},
	{correct="DIAMOND", incorrect="DIAMNOD"},
	{correct="MORNING", incorrect="MONRING"},
	{correct="RAINBOW", incorrect="RAINOBW"},
	{correct="COMPUTER", incorrect="COMPTUER"},
}

function Rules.prepareRunPuzzle(config, previous, random)
	local kind = config.runPuzzle
	if kind == "backwards" then
		local previousIndex = previous and previous.backwardsIndex
		local index = random:NextInteger(1,#backwardsLines-(if previousIndex then 1 else 0))
		if previousIndex and index >= previousIndex then index += 1 end
		local line = backwardsLines[index]
		return {
			backwardsIndex=index, prompt="READ BACKWARDS:\n" .. line.text,
			phases={{taps=line.taps, deadlineReason=function(count)
				return string.format("The message said %s, but you pressed %s.",line.decoded,count)
			end}},
		}
	elseif kind == "missingNumber" then
		local missing = random:NextInteger(2,8)
		local sequence = {}
		for value = 1,9 do
			if value ~= missing then table.insert(sequence,tostring(value)) end
		end
		return {
			prompt="FIND THE MISSING NUMBER AND PRESS THAT MANY TIMES:\n" .. table.concat(sequence," "),
			presentation={showNumberSequence=true},
			phases={{taps=missing, deadlineReason=function(count)
				return string.format("You pressed %s, but the missing number was %d.",count,missing)
			end}},
		}
	elseif kind == "trueEquation" then
		local add = random:NextInteger(0,1) == 1
		local a = random:NextInteger(if add then 2 else 3,9)
		local b = random:NextInteger(2,if add then 9 else a-1)
		local actual = if add then a+b else a-b
		local isTrue = random:NextInteger(0,1) == 1
		local displayed = if isTrue then actual else actual+(if random:NextInteger(0,1) == 1 then 1 else -1)
		local expression = string.format("%d %s %d",a,if add then "+" else "-",b)
		return {
			prompt=string.format("PRESS IF THIS IS TRUE: %s = %d",expression,displayed),
			phases={{
				taps=if isTrue then 1 else 0,
				forbiddenPressReason=string.format("You pressed, but %s equals %d, not %d.",expression,actual,displayed),
				missedPressReason=string.format("You didn’t press before time ran out, but %s really does equal %d.",expression,actual),
			}},
		}
	elseif kind == "buttonConflict" then
		local obey = random:NextInteger(0,1) == 1
		local saysPress = random:NextInteger(0,1) == 1
		local instruction = if obey then "OBEY THE BUTTON!" else "IGNORE THE BUTTON!"
		local prompt = if saysPress then "PRESS NOW" else "DO NOT PRESS"
		local inputAt = 0.65
		return {
			prompt=prompt, presentation={topPrompt=instruction,inputAt=inputAt},
			phases={
				{last=inputAt,ignoreInput=true},
				{
					taps=if obey == saysPress then 1 else 0,
					missedPressReason=string.format('You didn’t press, but "%s" with "%s" meant you needed to press.',instruction,prompt),
					forbiddenPressReason=string.format('You pressed, but "%s" with "%s" meant you needed to wait.',instruction,prompt),
				},
			},
		}
	elseif kind == "spelling" then
		local word = spellings[random:NextInteger(1,#spellings)]
		local isCorrect = random:NextInteger(0,1) == 1
		local displayed = if isCorrect then word.correct else word.incorrect
		return {
			prompt="PRESS ONLY IF THIS WORD IS SPELLED CORRECTLY\n" .. displayed,
			presentation={showSpelling=true},
			phases={{
				taps=if isCorrect then 1 else 0,
				missedPressReason=string.format("You didn’t press, but %s was spelled correctly.",displayed),
				forbiddenPressReason=string.format("You pressed, but %s was misspelled. The correct spelling is %s.",displayed,word.correct),
			}},
		}
	elseif kind == "lyingCounter" then
		local target = random:NextInteger(6,10)
		return {
			prompt=string.format("PRESS EXACTLY %d TIMES — DO NOT TRUST THE COUNTER",target),
			presentation={showCounter=true}, counterSeed=random:NextInteger(1,2147483647),
			phases={{taps=target, deadlineReason=function(count)
				return string.format("You actually pressed %s, but you needed exactly %d (the on-screen counter was fake).",count,target)
			end}},
		}
	end
	error("Unknown run puzzle " .. tostring(kind))
end

local fakeCounterChanges = {2,3,0,-1}

local function shapeArticle(shape)
	return "a " .. string.lower(shape)
end

local function memoryFailure(question, pressed)
	if question.kind == "shape" then
		local actual = shapeArticle(question.answer)
		if pressed then
			return string.format("You pressed when asked about %s, but Level 27 showed %s, so you needed to wait.",
				shapeArticle(question.asked),actual)
		end
		return string.format("You didn’t press before time ran out, but Level 27 showed %s, so the answer was yes.",actual)
	end

	local actual = string.lower(question.answer)
	if pressed then
		return string.format("You pressed when asked about %s, but the fill colour of the Level 27 shape was %s, so you needed to wait.",
			string.lower(question.asked),actual)
	end
	return string.format("You didn’t press before time ran out, but the fill colour of the Level 27 shape was %s, so the answer was yes.",actual)
end

local function phaseDeadlineFailure(state, phase)
	if state.config.rule ~= "pressPhases" then
		return phase.missingReason or string.format("Needed %d taps in that window. You made %d.",phase.taps,state.count)
	elseif phase.memoryQuestion then
		return memoryFailure(phase.memoryQuestion,false)
	elseif phase.deadlineReason then
		return phase.deadlineReason(presses(state.count))
	elseif state.config.countAtDeadline then
		if phase.countClue == "words" then
			return string.format("You pressed %s, but the sentence has %d words and requires one press per word.",
				presses(state.count),phase.taps)
		elseif phase.countClue == "levelDigits" then
			return string.format("You pressed %s, but the level’s digits add up to exactly %d presses.",
				presses(state.count),phase.taps)
		end
		return string.format("You pressed %s, but this level required exactly %d.",presses(state.count),phase.taps)
	elseif phase.taps == 1 then
		return phase.missedPressReason or "You didn’t press the button before time ran out."
	end
	return string.format("You pressed %s, but you needed at least %d.",presses(state.count),phase.taps)
end

local function holdDeadlineFailure(state)
	local activeHold = if state.downAt then state.duration-state.downAt else 0
	local longestHold = math.max(state.longestHold or 0,activeHold)
	local required = state.config.holdFor
	if longestHold <= 0 then
		return string.format("You didn’t hold the button before time ran out, but you needed a continuous %g-second hold.",required)
	elseif longestHold < 0.01 then
		return string.format("You held for less than 0.01 seconds, but you needed %g continuous seconds.",required)
	end
	return string.format("Your longest hold was %.2f seconds, but you needed %g continuous seconds.",
		math.floor(longestHold*100)/100,required)
end

function Rules.advance(state, elapsed)
	local config = state.config
	if config.rule == "inequality" then
		if elapsed >= state.duration then
			local puzzle = state.inequality
			if (puzzle.fewer and state.count < puzzle.threshold) or (not puzzle.fewer and state.count > puzzle.threshold) then
				return "pass"
			end
			return "fail", inequalityFailure(state)
		end
	elseif config.rule == "brakeCheck" then
		return advanceBrake(state,elapsed)
	elseif config.rule == "holdTwo" then
		local finish = state.downAt and state.downAt + config.holdFor
		if finish and finish <= state.duration and elapsed >= finish then return "pass" end
		if elapsed >= state.duration then return "fail", holdDeadlineFailure(state) end
	elseif config.rule == "releaseOnAirplane" then
		if elapsed >= state.duration then
			if state.downAt then
				return "fail", "The airplane appeared, but you didn’t release the button in time."
			elseif state.holdCanceled then
				return "fail", "Your hold was interrupted, and you didn’t complete a release for the airplane before time ran out."
			end
			return "fail", "You never started a hold before the airplane appeared, but the release required one."
		end
	elseif state.phases then
		local phase = state.phases[state.index]
		while phase and elapsed >= (phase.last or state.duration) do
			if phase.taps and not phase.optional and state.count ~= phase.taps then
				return "fail", phaseDeadlineFailure(state,phase)
			end
			state.index += 1
			state.count = 0
			phase = state.phases[state.index]
		end
		if not phase then return "pass" end
	elseif elapsed >= state.duration then
		return "fail", "Time ran out before the press sequence was complete."
	elseif config.rule == "slowPair" then
		if state.firstTap and elapsed-state.firstTap>config.maxGap then
			return "fail","The second tap came too late."
		end
	elseif state.downAt ~= nil then
		local held = elapsed - state.downAt
		if config.rule == "releaseWindow" then
			if held >= config.holdFor+config.releaseFor then
				return "fail", "You missed the RELEASE window."
			end
			if held >= config.holdFor then
				state.step=2
			elseif config.decoyAt and held >= config.decoyAt then
				state.decoy=true
			end
		elseif config.rule == "tapThenHold" and state.step == 2 then
			if held >= config.holdFor then return "pass" end
		elseif held > config.maxHold then
			return "fail", "That press lasted longer than 0.6 seconds."
		end
	end
end

function Rules.input(state, action, elapsed)
	local config = state.config
	if action == "Cancel" and (config.rule == "holdTwo" or config.rule == "releaseOnAirplane") then
		if state.downAt then
			if config.rule == "holdTwo" then
				state.longestHold = math.max(state.longestHold or 0,elapsed-state.downAt)
			else
				state.holdCanceled = true
			end
		end
		state.downAt = nil
		return Rules.advance(state,elapsed)
	end
	local result, reason = Rules.advance(state,elapsed)
	if result then return result,reason end
	if config.rule == "inequality" then
		if action ~= "Tap" then return end
		state.count += 1
		if config.countAtDeadline then return end
		local puzzle = state.inequality
		if puzzle.fewer and state.count >= puzzle.threshold then
			return "fail", inequalityFailure(state)
		elseif not puzzle.fewer and state.count > puzzle.threshold then
			return "pass"
		end
	elseif config.rule == "brakeCheck" then
		if action=="Down" and not state.downAt then
			if state.step==2 then return "fail","Touched the button during the wait." end
			if state.step==1 and state.count>=2 then return "fail","The first window only allows two taps." end
			state.downAt=elapsed
		elseif action=="Up" and state.downAt then
			state.downAt=nil
			if state.step==3 then return "fail","Released before holding for two seconds." end
			state.count+=1
		end
	elseif config.rule == "slowPair" then
		if action~="Tap" then return end
		if not state.firstTap then
			state.firstTap=elapsed
		elseif elapsed-state.firstTap<config.minGap then
			return "fail","The second tap came too soon."
		else
			return "pass"
		end
	elseif state.phases then
		if action ~= "Tap" then return end
		local phase = state.phases[state.index]
		if phase.ignoreInput then return end
		if phase.taps == nil then return "fail",phase.blockReason or "Tapped before input opened." end
		if phase.taps == 0 and not config.countAtDeadline then
			if phase.memoryQuestion then return "fail", memoryFailure(phase.memoryQuestion,true) end
			if config.rule == "pressPhases" then
				return "fail", phase.forbiddenPressReason or "You pressed the button, but this level required you to wait."
			end
			return "fail","This card needed no taps."
		end
		if state.count >= phase.taps and not config.countAtDeadline then
			if config.rule == "pressPhases" and config.checkFinalTapWindow then
				return "fail", string.format("You pressed %s, but this level allowed at most %d.",
					presses(state.count+1),phase.taps)
			end
			return "fail","Too many taps in this window."
		end
		state.count += 1
		if state.counterRandom then
			local change = fakeCounterChanges[state.counterRandom:NextInteger(1,#fakeCounterChanges)]
			state.fakeCount = math.max(0,state.fakeCount+change)
		end
		-- Later phases (including zero-tap phases) must still be played.
		local lastRequiredInput = state.index == #state.phases and not config.checkFinalTapWindow and not config.countAtDeadline
		if state.count == phase.taps and (phase.passOnTap or lastRequiredInput) then
			return "pass"
		end
	elseif action == "Down" and state.downAt == nil then
		if config.rule == "releaseOnAirplane" and elapsed >= config.airplane.from then
			return "fail", "You started holding too late. You needed to start before the airplane appeared."
		end
		state.downAt = elapsed
	elseif action == "Up" and state.downAt ~= nil then
		local held = elapsed-state.downAt
		state.downAt = nil
		if config.rule == "holdTwo" then
			state.longestHold = math.max(state.longestHold or 0,held)
			return
		elseif config.rule == "releaseOnAirplane" then
			if elapsed >= config.airplane.from then return "pass" end
			local balloon = config.balloon
			if balloon and elapsed >= balloon.from and elapsed < balloon.untilTime then
				return "fail", "You let go while the balloon was on screen. Keep holding until the airplane appears."
			end
			return "fail", "You released before the airplane appeared. You needed to keep holding until it appeared."
		elseif config.rule == "releaseWindow" then
			if state.step == 2 then return "pass" end
			return "fail","Released before RELEASE appeared."
		elseif config.rule == "tapThenHold" then
			if state.step == 2 then return "fail","Released the second press too early." end
			state.step = 2
		else
			state.count += 1
			if state.count == config.releases then return "pass" end
		end
	end
end

function Rules.view(state)
	local config = state.config
	if config.rule == "pressPhases" or config.rule == "inequality" or config.rule == "holdTwo" or config.rule == "releaseOnAirplane" then return end
	if state.phases then
		local phase = state.phases[state.index]
		if not phase then return end
		local hint = phase.hint or (if phase.taps ~= nil then "INPUT OPEN" else "WAIT")
		if config.cards then hint = string.format("CARD %d/%d · %s",state.index,#state.phases,hint) end
		return state.index,phase.cue or "",hint,config.target or "",phase.icon
	end

	if config.rule == "brakeCheck" then
		if state.step==1 then return "tap"..state.count,"TAP TWICE","FIRST WINDOW · INPUT OPEN" end
		if state.step==2 then return "wait","WAIT","HANDS OFF UNTIL HOLD" end
		if state.downAt then return "holding","KEEP HOLDING","HOLD FOR 2 SECONDS" end
		return "hold","HOLD","PRESS AND HOLD"
	elseif config.rule == "slowPair" then
		if state.firstTap then return "second","SECOND TAP","WAIT 1.5–2.5 SECONDS" end
		return "first","FIRST TAP","INPUT OPEN"
	elseif config.rule == "releaseWindow" then
		if state.step == 2 then return "release","RELEASE","RELEASE NOW" end
		if state.decoy then return "decoy","NOW","KEEP HOLDING · WAIT FOR RELEASE" end
		if state.downAt then return "holding","KEEP HOLDING","WAIT FOR RELEASE" end
		return "hold",if config.decoyAt then "START" else "HOLD","PRESS AND HOLD"
	elseif config.rule == "tapThenHold" then
		if state.step == 2 then
			if state.downAt then return "holding","KEEP HOLDING","HOLD FOR 2 SECONDS" end
			return "hold","HOLD","SECOND PRESS · HOLD 2 SECONDS"
		end
		return "tap","TAP FIRST","RELEASE WITHIN 0.6 SECONDS"
	end
	local remaining = config.releases-state.count
	return remaining,tostring(remaining) .. (if remaining==1 then " TAP LEFT" else " TAPS LEFT"),"RELEASE EACH WITHIN 0.6 SECONDS"
end

return Rules