local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local barrier = workspace:WaitForChild("ArenaEliminationBarrier")
local halfSize = barrier.Size / 2
local lastPositionByRoot = setmetatable({}, { __mode = "k" })

RunService.Heartbeat:Connect(function()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local root = humanoid and humanoid.RootPart
		if not root or humanoid.Health <= 0 then
			continue
		end

		local position = barrier.CFrame:PointToObjectSpace(root.Position)
		local previous = lastPositionByRoot[root]
		lastPositionByRoot[root] = position

		local contact = position
		if previous and previous.Y > halfSize.Y and position.Y <= halfSize.Y then
			-- Test where the root crossed the top surface even if it skipped the whole zone.
			local fraction = (previous.Y - halfSize.Y) / (previous.Y - position.Y)
			local crossing = previous:Lerp(position, fraction)
			contact = Vector3.new(crossing.X, halfSize.Y, crossing.Z)
		end

		if math.abs(contact.X) <= halfSize.X
			and math.abs(contact.Y) <= halfSize.Y
			and math.abs(contact.Z) <= halfSize.Z
		then
			humanoid.Health = 0
		end
	end
end)
