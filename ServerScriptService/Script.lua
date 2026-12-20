local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local coinsStore = DataStoreService:GetDataStore("PlayerCoins_v1")
local AUTOSAVE_INTERVAL = 120
local MAX_ATTEMPTS = 3
local RETRY_DELAY = 2

-- Keep track of saves so an autosave, player leave and shutdown cannot
-- write the same player's values out of order on this server.
local sessions = {}

local function savePlayer(player)
	local session = sessions[player]
	if not session or not session.loaded then
		return
	end

	session.savePending = true
	if session.saving then
		return
	end

	session.saving = true
	while session.savePending do
		session.savePending = false
		local coins = session.coins.Value
		local success, lastError

		for attempt = 1, MAX_ATTEMPTS do
			success, lastError = pcall(function()
				coinsStore:SetAsync(tostring(player.UserId), coins)
			end)
			if success then
				break
			end
			if attempt < MAX_ATTEMPTS then
				task.wait(RETRY_DELAY)
			end
		end

		if not success then
			warn("Could not save coins for " .. player.Name .. ": " .. tostring(lastError))
		end
	end
	session.saving = false

	if player.Parent ~= Players then
		sessions[player] = nil
	end
end

local function loadPlayer(player)
	if sessions[player] then
		return
	end

	local session = { loaded = false, saving = false, savePending = false }
	sessions[player] = session

	local success, savedCoins
	for attempt = 1, MAX_ATTEMPTS do
		success, savedCoins = pcall(function()
			return coinsStore:GetAsync(tostring(player.UserId))
		end)
		if success then
			break
		end
		if attempt < MAX_ATTEMPTS then
			task.wait(RETRY_DELAY)
		end
	end

	if player.Parent ~= Players then
		sessions[player] = nil
		return
	end

	-- Never replace existing data with a default after an unsuccessful load.
	if not success then
		warn("Could not load coins for " .. player.Name .. ": " .. tostring(savedCoins))
		sessions[player] = nil
		player:Kick("Your coins could not be loaded. Please rejoin and try again.")
		return
	end

	if savedCoins ~= nil and (type(savedCoins) ~= "number" or savedCoins ~= savedCoins
		or savedCoins < 0 or savedCoins == math.huge or savedCoins % 1 ~= 0) then
		warn("Invalid saved coins for " .. player.Name)
		sessions[player] = nil
		player:Kick("Your coins data could not be read. Please contact the game owner.")
		return
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local coins = Instance.new("IntValue")
	coins.Name = "Coins"
	coins.Value = savedCoins or 0
	coins.Parent = leaderstats

	session.coins = coins
	session.loaded = true
end

Players.PlayerAdded:Connect(loadPlayer)
Players.PlayerRemoving:Connect(function(player)
	savePlayer(player)
end)

-- Also handle players already present if the script starts after they join.
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(loadPlayer, player)
end

task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for _, player in ipairs(Players:GetPlayers()) do
			task.spawn(savePlayer, player)
		end
	end
end)

game:BindToClose(function()
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(savePlayer, player)
	end

	-- Roblox gives shutdown callbacks a limited time; allow pending saves to finish.
	local deadline = os.clock() + 25
	repeat
		task.wait(0.1)
		local saving = false
		for _, session in pairs(sessions) do
			if session.saving or session.savePending then
				saving = true
				break
			end
		end
		if not saving then
			break
		end
	until os.clock() >= deadline
end)
