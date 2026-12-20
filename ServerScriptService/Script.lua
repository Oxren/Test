local Players = game:GetService("Players")

-- CoinsDataStore sets this attribute only after a successful data load.
-- Wait to create the stat so gameplay cannot change it before loading finishes.
local connections = {}
local initialized = {}

local function setupPlayer(player)
	if initialized[player] or player.Parent ~= Players then
		return
	end
	initialized[player] = true

	local function createLeaderstats()
		local loadedCoins = player:GetAttribute("LoadedCoins")
		if loadedCoins == nil or player.Parent ~= Players then
			return
		end

		connections[player]:Disconnect()
		connections[player] = nil

		local leaderstats = Instance.new("Folder")
		leaderstats.Name = "leaderstats"

		local coins = Instance.new("IntValue")
		coins.Name = "Coins"
		coins.Value = loadedCoins
		coins.Parent = leaderstats
		leaderstats.Parent = player
	end

	connections[player] = player:GetAttributeChangedSignal("LoadedCoins"):Connect(createLeaderstats)
	-- Check after connecting so this also handles data that already loaded.
	createLeaderstats()
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	initialized[player] = nil
	if connections[player] then
		connections[player]:Disconnect()
		connections[player] = nil
	end
end)

for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(setupPlayer, player)
end
