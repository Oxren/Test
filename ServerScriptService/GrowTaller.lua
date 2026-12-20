local Players = game:GetService("Players")

local GROWTH_PER_SECOND = 0.05
local connectedPlayers = {}
local growingCharacters = {}

local function growCharacter(character)
	if growingCharacters[character] then
		return
	end
	growingCharacters[character] = true

	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		growingCharacters[character] = nil
		return
	end

	-- R15 characters have a BodyHeightScale; standard R6 characters do not.
	if humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		warn("GrowTaller requires an R15 character: " .. character.Name)
		growingCharacters[character] = nil
		return
	end
	local height = humanoid:WaitForChild("BodyHeightScale", 10)
	if not height or not height:IsA("NumberValue") then
		warn("GrowTaller requires an R15 character with BodyHeightScale: " .. character.Name)
		growingCharacters[character] = nil
		return
	end

	while character.Parent and humanoid.Parent == character and humanoid.Health > 0 do
		task.wait(1)
		if not character.Parent or humanoid.Parent ~= character or height.Parent ~= humanoid or humanoid.Health <= 0 then
			break
		end
		height.Value = height.Value + GROWTH_PER_SECOND
	end

	growingCharacters[character] = nil
end

local function setupPlayer(player)
	if connectedPlayers[player] then
		return
	end
	connectedPlayers[player] = true

	player.CharacterAdded:Connect(growCharacter)
	if player.Character then
		task.spawn(growCharacter, player.Character)
	end
end

Players.PlayerAdded:Connect(setupPlayer)
Players.PlayerRemoving:Connect(function(player)
	connectedPlayers[player] = nil
end)

for _, player in ipairs(Players:GetPlayers()) do
	setupPlayer(player)
end
