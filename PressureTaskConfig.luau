-- Task rules, duration bands, and revive configuration for this place.
-- Live monetization stays off until real product IDs and the receipt flow are verified.
local humanResponse = {taps=1, missedPressReason="You needed to press because you are a Human."}
local robotResponse = {taps=0, forbiddenPressReason="You pressed, but the correct action was to wait because you are not a Robot"}
local robotPrompt = "PRESS IF YOU ARE A ROBOT"
local openingHumanPrompt = "PRESS IF YOU ARE A HUMAN"
local cornerPrompt = "PRESS ONCE FOR EVERY CORNER\nLOOK TO YOUR RIGHT"
local mathPrompt = "SOLVE %s. PRESS THAT MANY TIMES."

local Config = {
	taskCount = 50,
	durationRules = {
		{ first = 21, last = 40, seconds = 15 },
		{ first = 41, last = 50, seconds = 10 },
	},
	revives = {
		maxPerRun = 3,
		studioSimulationsEnabled = true,
		liveMonetizationEnabled = false,
		tierPrices = { [2] = 79, [3] = 179 },
		-- Product IDs intentionally remain unset. Do not enable live grants until these
		-- are configured, verified, and routed through MarketplaceService.ProcessReceipt.
		rewardedAdProductId = nil,
		developerProduct79Id = nil,
		developerProduct179Id = nil,
	},
	tasks = {
		[1] = {prompt="PRESS THE BUTTON IF YOU WANT TO START", rule="start"},
		[2] = {prompt="PRESS THE BUTTON", seconds=10, rule="press"},
		[3] = {prompt="DO NOT PRESS THE BUTTON", seconds=3, rule="wait"},
		[4] = {prompt="FOLLOW THE PREVIOUS COMMAND", seconds=10, rule="repeatCommand"},
		[5] = {prompt="REMEMBER THIS NUMBER: %d", seconds=5, rule="ignore"},
		[6] = {prompt=mathPrompt, seconds=20, rule="exact", mathMaxAnswer=5, mathOperandMax=4},
		[7] = {seconds=10, rule="airplane", prompts={
			"ALWAYS PRESS WHEN YOU SEE AN AIRPLANE",
			"DO NOT PRESS WHEN YOU SEE AN AIRPLANE",
		}},
		[8] = {prompt=cornerPrompt, seconds=7, rule="exact"},
		[9] = {prompt="DO NOT PRESS", seconds=10, rule="airplane"},
		[10] = {
			seconds=5, rule="identity", prompts={robotPrompt, openingHumanPrompt},
			responses={[robotPrompt]=robotResponse, [openingHumanPrompt]=humanResponse},
		},
		[11] = {prompt="PRESS IF THERE IS AN EVEN NUMBER OF BALLOONS. OTHERWISE, DO NOT PRESS.", seconds=5, rule="ignore"},
		[12] = {prompt="DO YOU REMEMBER THE NUMBER FROM LEVEL 5? PRESS IF YES.", seconds=7, rule="press"},
		[13] = {prompt="LOOK UP AT THE SKY", seconds=10, rule="balloons"},
		[14] = {prompt="ADD THE DIGITS OF THE NUMBER FROM LEVEL 5 AND PRESS THAT MANY TIMES", seconds=20, rule="exact"},
		[15] = {prompt="PRESS ONCE FOR EACH BALLOON YOU SAW IN THE SKY ON LEVEL 13", seconds=10, rule="exact"},
		[16] = {prompt="10 PRESSES REMAINING", seconds=10, rule="tenPresses"},
		[17] = {prompt=cornerPrompt, seconds=7, rule="exact"},
		[18] = {prompt="THE NEXT STATEMENT IS A LIE", seconds=5, rule="ignore"},
		[19] = {prompt="THE NEXT STATEMENT IS WRONG", seconds=5, rule="ignore"},
		[20] = {prompt="DO PRESS", seconds=10, rule="press"},
		[21] = {prompt="PRESS AND HOLD", seconds=10, rule="holdTwo", holdFor=0.5},
		[22] = {prompt="PRESS IF YOU LIKE THE GAME", seconds=5, rule="pressPhases", phases={{taps=1, optional=true}}},
		[23] = {prompt="QUICK! DO NOT PRESS!", seconds=3, rule="pressPhases", phases={{taps=0}}},
		[24] = {seconds=7, rule="inequality"},
		[25] = {
			prompt="PRESS AND HOLD UNTIL YOU SEE AN AIRPLANE", seconds=10, rule="releaseOnAirplane",
			balloon={kind="Balloon", from=0.9, untilTime=2.7, direction=1, count=1},
			airplane={kind="Airplane", from=4.2, untilTime=9.5, direction=1, count=1},
		},
		[26] = {seconds=5, rule="inequality", countAtDeadline=true},
		[27] = {
			prompt="REMEMBER THIS SHAPE AND ITS COLOR", seconds=5, rule="pressPhases",
			previewShape=true, phases={{ignoreInput=true}},
		},
		[28] = {
			prompt="ADD THE DIGITS OF YOUR CURRENT LEVEL. PRESS THAT MANY TIMES.", seconds=10,
			rule="pressPhases", countAtDeadline=true, phases={{taps=10, countClue="levelDigits"}},
		},
		[29] = {prompt="PRESS IF YOU LIKE ROBLOX", seconds=7, rule="pressPhases", phases={{taps=1, optional=true}}},
		[30] = {prompt="WAS THE SHAPE FROM LEVEL 27 %s? PRESS IF YES.", seconds=10, rule="pressPhases", memoryQuestion="shape"},
		[31] = {prompt="WAS THE COLOUR OF THE SHAPE FROM LEVEL 27 %s? PRESS IF YES.", seconds=10, rule="pressPhases", memoryQuestion="color"},
		[32] = {
			prompt="IS IT MORNING IN THE GAME? PRESS IF YES.", seconds=5,
			rule="pressPhases", clockTime=10.5, phases={{taps=1, missedPressReason="You didn’t press before time ran out, but the game was set to morning."}},
		},
		[33] = {seconds=15, rule="pressPhases", runPuzzle="backwards", countAtDeadline=true},
		[34] = {
			prompt="PRESS ONCE FOR EACH WORD IN THIS SENTENCE", seconds=10,
			rule="pressPhases", countAtDeadline=true, phases={{taps=8, countClue="words"}},
		},
		[35] = {prompt=cornerPrompt, seconds=7, rule="pressPhases", shape="Circle", phases={{taps=0, forbiddenPressReason="You pressed, but the circle had zero corners and required zero presses."}}},
		[36] = {prompt="PRESS IF YOU CAN COUNT TO INFINITY", seconds=10, rule="pressPhases", phases={{taps=0, forbiddenPressReason="You pressed, but counting to infinity can’t be finished, so you needed to wait."}}},
		[37] = {prompt="PLEASE DO NOT PRESS", seconds=3, rule="pressPhases", phases={{taps=0}}},
		[38] = {seconds=10, rule="pressPhases", runPuzzle="missingNumber", countAtDeadline=true},
		[39] = {prompt="PRESS IF YOU ARE HUMAN", seconds=5, rule="pressPhases", phases={humanResponse}},
		[40] = {prompt="PRESS IF THE SUN RISES IN THE WEST", seconds=10, rule="pressPhases", phases={{taps=0, forbiddenPressReason="You pressed, but the sun rises in the east, so you needed to wait."}}},
		[41] = {seconds=10, rule="inequality"},
		[42] = {prompt=mathPrompt, seconds=5, rule="exact", mathMaxAnswer=5, mathLargeOperands=true},
		[43] = {seconds=15, rule="pressPhases", runPuzzle="backwards", differentFrom=33, countAtDeadline=true},
		[44] = {prompt="KINDLY! DO NOT PRESS", seconds=3, rule="pressPhases", phases={{taps=0, forbiddenPressReason="You pressed the button, but you needed to wait."}}},
		[45] = {seconds=5, rule="pressPhases", runPuzzle="trueEquation"},
		[46] = {
			prompt="ADD THE DIGITS OF YOUR CURRENT LEVEL. PRESS THAT MANY TIMES.", seconds=10,
			rule="pressPhases", countAtDeadline=true, phases={{taps=10, countClue="levelDigits"}},
		},
		[47] = {seconds=10, rule="pressPhases", runPuzzle="buttonConflict"},
		[48] = {seconds=10, rule="pressPhases", runPuzzle="spelling"},
		[49] = {seconds=10, rule="pressPhases", runPuzzle="missingNumber", countAtDeadline=true},
		[50] = {
			seconds=10, rule="pressPhases", runPuzzle="lyingCounter", countAtDeadline=true,
			completionText="GAME COMPLETED SUCCESSFULLY!",
		},
	},
}
-- Only the contiguous configured campaign can be started or scored.
local playableTaskCount = 0
while playableTaskCount < Config.taskCount and Config.tasks[playableTaskCount + 1] do
	playableTaskCount += 1
end
Config.playableTaskCount = playableTaskCount

return Config
