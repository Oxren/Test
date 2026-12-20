-- Builds a drivable car at runtime, so no separate model or asset is required.
local Workspace = game:GetService("Workspace")

for _, item in ipairs(Workspace:GetChildren()) do
	if item:IsA("Model") and item:GetAttribute("GitBloxCar") then
		return
	end
end

local WHEEL_RADIUS = 1.3
local MAX_SPEED = 48 -- studs per second, before friction and load
local STEER_ANGLE = 28

-- Place the car beside a SpawnLocation, on the ground when possible.
local spawnLocation = Workspace:FindFirstChildWhichIsA("SpawnLocation", true)
local startPoint = spawnLocation and (spawnLocation.Position + Vector3.new(20, 0, 0)) or Vector3.new(0, 0, 0)
local hit = Workspace:Raycast(startPoint + Vector3.new(0, 100, 0), Vector3.new(0, -300, 0))
local groundY = hit and hit.Position.Y or startPoint.Y
local origin = CFrame.new(startPoint.X, groundY + 3.2, startPoint.Z)

local car = Instance.new("Model")
car.Name = "DriveableCar"
car:SetAttribute("GitBloxCar", true)

local parts = {}
local function part(name, size, relativeCFrame, color, canCollide)
	local item = Instance.new("Part")
	item.Name = name
	item.Size = size
	item.CFrame = origin * relativeCFrame
	item.Color = color
	item.Material = Enum.Material.SmoothPlastic
	item.Anchored = true
	item.CanCollide = canCollide
	item.TopSurface = Enum.SurfaceType.Smooth
	item.BottomSurface = Enum.SurfaceType.Smooth
	item.Parent = car
	table.insert(parts, item)
	return item
end

local function weldToBody(body, item)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = item
	weld.Parent = item
end

local function attachment(parent, worldCFrame)
	local result = Instance.new("Attachment")
	result.CFrame = parent.CFrame:ToObjectSpace(worldCFrame)
	result.Parent = parent
	return result
end

local function hinge(name, first, second, worldCFrame)
	local joint = Instance.new("HingeConstraint")
	joint.Name = name
	joint.Attachment0 = attachment(first, worldCFrame)
	joint.Attachment1 = attachment(second, worldCFrame)
	joint.Parent = car
	return joint
end

local paint = Color3.fromRGB(36, 112, 204)
local dark = Color3.fromRGB(35, 38, 43)
local body = part("Chassis", Vector3.new(6, 1, 11), CFrame.new(), paint, true)
car.PrimaryPart = body

-- Decorative parts and the driver's seat are welded into one chassis assembly.
local hood = part("Hood", Vector3.new(5.7, 0.6, 3), CFrame.new(0, 0.8, -3.8), paint, false)
hood.Massless = true
weldToBody(body, hood)

local rear = part("RearDeck", Vector3.new(5.7, 0.6, 2.5), CFrame.new(0, 0.8, 4.1), paint, false)
rear.Massless = true
weldToBody(body, rear)

local windshield = part("Windshield", Vector3.new(5.4, 1.8, 0.25), CFrame.new(0, 1.6, -1.9), Color3.fromRGB(155, 210, 230), false)
windshield.Transparency = 0.4
windshield.Massless = true
weldToBody(body, windshield)

local seat = Instance.new("VehicleSeat")
seat.Name = "DriverSeat"
seat.Size = Vector3.new(2, 1, 2)
seat.CFrame = origin * CFrame.new(-1.25, 1, 0.3)
seat.Color = dark
seat.Anchored = true
seat.CanCollide = true
seat.Massless = true
seat.MaxSpeed = MAX_SPEED
seat.Parent = car
table.insert(parts, seat)
weldToBody(body, seat)

local motors = {}
local steering = {}
for _, x in ipairs({ -3.75, 3.75 }) do
	for _, z in ipairs({ -3.7, 3.7 }) do
		local wheelFrame = origin * CFrame.new(x, -0.8, z)
		local wheel = part("Wheel", Vector3.new(1.2, WHEEL_RADIUS * 2, WHEEL_RADIUS * 2), CFrame.new(x, -0.8, z), dark, true)
		wheel.Shape = Enum.PartType.Cylinder
		wheel.Material = Enum.Material.Rubber
		wheel.CustomPhysicalProperties = PhysicalProperties.new(1, 1.5, 0, 1, 1)

		if z < 0 then
			-- The small knuckle turns around a vertical hinge; the wheel rolls on it.
			local knuckle = part("SteeringKnuckle", Vector3.new(0.3, 0.3, 0.3), CFrame.new(x, -0.8, z), dark, false)
			knuckle.Transparency = 1
			knuckle.Massless = true
			local turn = hinge("Steering", body, knuckle, wheelFrame * CFrame.Angles(0, 0, math.rad(90)))
			turn.ActuatorType = Enum.ActuatorType.Servo
			turn.AngularSpeed = 4
			turn.ServoMaxTorque = 50000
			turn.LimitsEnabled = true
			turn.LowerAngle = -STEER_ANGLE
			turn.UpperAngle = STEER_ANGLE
			table.insert(steering, turn)
			hinge("FrontAxle", knuckle, wheel, wheelFrame)
		else
			local drive = hinge("DriveAxle", body, wheel, wheelFrame)
			drive.ActuatorType = Enum.ActuatorType.Motor
			drive.MotorMaxTorque = 30000
			drive.MotorMaxAcceleration = 30
			table.insert(motors, drive)
		end
	end
end

local function updateControls()
	-- Wheels use a shared +X axle; negative rotation drives the car forward (-Z).
	local throttle = seat.Occupant and seat.ThrottleFloat or 0
	local steer = seat.Occupant and seat.SteerFloat or 0
	for _, motor in ipairs(motors) do
		motor.AngularVelocity = -throttle * MAX_SPEED / WHEEL_RADIUS
	end
	for _, turn in ipairs(steering) do
		turn.TargetAngle = -steer * STEER_ANGLE
	end
end

seat:GetPropertyChangedSignal("ThrottleFloat"):Connect(updateControls)
seat:GetPropertyChangedSignal("SteerFloat"):Connect(updateControls)
seat:GetPropertyChangedSignal("Occupant"):Connect(updateControls)
updateControls()

-- Parent and release only after every part and constraint has been assembled.
car.Parent = Workspace
for _, item in ipairs(parts) do
	item.Anchored = false
end
