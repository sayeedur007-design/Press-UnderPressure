local Scores = require(script.Parent:WaitForChild("HighestTaskScores"))
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("PressureTaskConfig"))
local stations = workspace:WaitForChild("PressureArcadeArena"):WaitForChild("Stations")
local boards = {}

for _, station in stations:GetChildren() do
	local face = station.HighestTaskLeaderboard.LeaderboardFace
	local content = face.LeaderboardDisplay.BoardContent
	local rows = {}
	for rank = 1, 10 do
		rows[rank] = content:WaitForChild(string.format("RankRow%02d", rank))
	end
	table.insert(boards, {rows=rows, status=content.Status})
end

local function redraw()
	local ranked = Scores.getTop(4)
	for _, board in boards do
		board.status.Text = if #ranked == 0 then "Waiting for players" else ""
		for rank, row in board.rows do
			local entry = ranked[rank]
			row.Rank.Text = if entry then tostring(rank) else ""
			row.Username.Text = if entry then entry.username else ""
			row.Score.Text = if entry then string.format("TASK %02d", entry.score) else ""
			row.Complete.Visible = entry ~= nil and entry.score == Config.taskCount
		end
	end
end

Scores.Changed:Connect(redraw)
redraw()