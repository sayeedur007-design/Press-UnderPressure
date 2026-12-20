local Players = game:GetService("Players")

local changed = Instance.new("BindableEvent")
local Scores = {Changed=changed.Event}
local records = {}
local order = 0

local function joined(player)
	if records[player] then return end
	order += 1
	records[player] = {username=player.Name, score=0, order=order}
	changed:Fire()
end

Players.PlayerAdded:Connect(joined)
Players.PlayerRemoving:Connect(function(player)
	records[player] = nil
	changed:Fire()
end)
for _, player in Players:GetPlayers() do
	joined(player)
end

function Scores.recordPass(player, level, campaignComplete)
	local entry = records[player]
	if not entry or level <= entry.score then return false end
	order += 1
	entry.score = level
	entry.order = order
	if campaignComplete then entry.finishOrder = order end
	changed:Fire()
	return campaignComplete == true
end

function Scores.getTop(limit)
	local ranked = {}
	for _, entry in records do table.insert(ranked, entry) end
	table.sort(ranked, function(a, b)
		if a.finishOrder ~= b.finishOrder then
			return (a.finishOrder or math.huge) < (b.finishOrder or math.huge)
		end
		if a.score ~= b.score then return a.score > b.score end
		return a.order < b.order
	end)
	while #ranked > limit do table.remove(ranked) end
	return ranked
end

return Scores