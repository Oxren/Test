local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")

local WALK_SPEED = 16
local SPRINT_SPEED = 26
local MAX_STAMINA = 100
local DRAIN_RATE = 25
local REGEN_RATE = 15
local MIN_TO_SPRINT = 5

local stamina = MAX_STAMINA
local sprinting = false

local gui = player:WaitForChild("PlayerGui"):WaitForChild("StaminaGui")
local barFill = gui.StaminaBarBG.StaminaBarFill

local function updateBar()
	local pct = stamina / MAX_STAMINA
	TweenService:Create(barFill, TweenInfo.new(0.15, Enum.EasingStyle.Quad), {
		Size = UDim2.new(pct, -4, 1, -4)
	}):Play()
	if pct > 0.5 then
		barFill.BackgroundColor3 = Color3.fromRGB(60, 220, 130)
	elseif pct > 0.2 then
		barFill.BackgroundColor3 = Color3.fromRGB(240, 200, 60)
	else
		barFill.BackgroundColor3 = Color3.fromRGB(230, 70, 70)
	end
end

local function stopSprint()
	if sprinting then
		sprinting = false
		humanoid.WalkSpeed = WALK_SPEED
	end
end

UserInputService.InputBegan:Connect(function(input, gpe)
	if gpe then return end
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		if stamina > MIN_TO_SPRINT then
			sprinting = true
			humanoid.WalkSpeed = SPRINT_SPEED
		end
	end
end)

UserInputService.InputEnded:Connect(function(input, gpe)
	if input.KeyCode == Enum.KeyCode.LeftShift or input.KeyCode == Enum.KeyCode.RightShift then
		stopSprint()
	end
end)

RunService.RenderStepped:Connect(function(dt)
	local isMoving = humanoid.MoveDirection.Magnitude > 0
	if sprinting and isMoving then
		stamina = math.max(0, stamina - DRAIN_RATE * dt)
		if stamina <= 0 then
			stopSprint()
		end
	else
		stamina = math.min(MAX_STAMINA, stamina + REGEN_RATE * dt)
	end
	updateBar()
end)

player.CharacterAdded:Connect(function(newChar)
	character = newChar
	humanoid = character:WaitForChild("Humanoid")
	stamina = MAX_STAMINA
	sprinting = false
end)
