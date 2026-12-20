-- GitBlox Studio Plugin v0.1.0
-- Script-first, bidirectional GitHub sync for Roblox Studio.
-- A remembered token is stored only in local Studio plugin settings (unencrypted), never in project files.

local VERSION = "0.1.0"
local API_ROOT = "https://api.github.com"
local AUTO_SYNC_SECONDS = 30
local MAX_BASELINE_BYTES = 250000

local HttpService = game:GetService("HttpService")
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")

local SERVICE_NAMES = {
	"Workspace",
	"ServerScriptService",
	"ServerStorage",
	"ReplicatedStorage",
	"ReplicatedFirst",
	"StarterGui",
	"StarterPack",
	"StarterPlayer",
	"Lighting",
	"SoundService",
	"TextChatService",
	"Teams",
	"Chat",
}

local COLORS = {
	background = Color3.fromRGB(15, 17, 24),
	card = Color3.fromRGB(23, 26, 36),
	cardRaised = Color3.fromRGB(29, 33, 45),
	line = Color3.fromRGB(44, 49, 64),
	text = Color3.fromRGB(238, 240, 248),
	muted = Color3.fromRGB(151, 159, 179),
	purple = Color3.fromRGB(129, 100, 255),
	purpleDark = Color3.fromRGB(92, 70, 205),
	green = Color3.fromRGB(73, 210, 163),
	amber = Color3.fromRGB(255, 190, 92),
	red = Color3.fromRGB(255, 112, 126),
}

local function make(className, parent, properties)
	local object = Instance.new(className)
	for property, value in pairs(properties or {}) do
		object[property] = value
	end
	if parent then
		object.Parent = parent
	end
	return object
end

local function addCorner(parent, radius)
	make("UICorner", parent, { CornerRadius = UDim.new(0, radius or 10) })
end

local function addStroke(parent, color, transparency)
	make("UIStroke", parent, {
		Color = color or COLORS.line,
		Transparency = transparency or 0,
		Thickness = 1,
	})
end

local toolbar = plugin:CreateToolbar("GitBlox")
local toolbarButton = toolbar:CreateButton(
	"Open GitBlox",
	"Open GitBlox · sync Roblox scripts with GitHub",
	"rbxassetid://0"
)
toolbarButton.ClickableWhenViewportHidden = true

local widgetInfo = DockWidgetPluginGuiInfo.new(
	Enum.InitialDockState.Right,
	false,
	true,
	390,
	650,
	330,
	480
)
local widget = plugin:CreateDockWidgetPluginGui("GitBlox_v010", widgetInfo)
widget.Title = "GitBlox · " .. VERSION
widget.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local scroll = make("ScrollingFrame", widget, {
	Name = "Scroll",
	BackgroundColor3 = COLORS.background,
	BorderSizePixel = 0,
	Size = UDim2.fromScale(1, 1),
	CanvasSize = UDim2.new(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	ScrollBarThickness = 5,
	ScrollBarImageColor3 = Color3.fromRGB(93, 101, 124),
	ScrollingDirection = Enum.ScrollingDirection.Y,
})
local content = make("Frame", scroll, {
	Name = "Content",
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -10, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
})
make("UIPadding", content, {
	PaddingTop = UDim.new(0, 16),
	PaddingBottom = UDim.new(0, 18),
	PaddingLeft = UDim.new(0, 16),
	PaddingRight = UDim.new(0, 16),
})
make("UIListLayout", content, {
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 12),
})

local function label(parent, text, size, color, font, extra)
	local properties = {
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or COLORS.text,
		Font = font or Enum.Font.Gotham,
		TextSize = size or 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = true,
	}
	for key, value in pairs(extra or {}) do
		properties[key] = value
	end
	return make("TextLabel", parent, properties)
end

local function button(parent, text, primary, height)
	local control = make("TextButton", parent, {
		AutoButtonColor = false,
		BackgroundColor3 = primary and COLORS.purple or COLORS.cardRaised,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, height or 38),
		Text = text,
		TextColor3 = COLORS.text,
		Font = Enum.Font.GothamSemibold,
		TextSize = 12,
		TextWrapped = true,
	})
	addCorner(control, 9)
	control.MouseEnter:Connect(function()
		if primary then
			control.BackgroundColor3 = COLORS.purpleDark
		else
			control.BackgroundColor3 = Color3.fromRGB(37, 42, 57)
		end
	end)
	control.MouseLeave:Connect(function()
		control.BackgroundColor3 = primary and COLORS.purple or COLORS.cardRaised
	end)
	return control
end

local function section(parent, titleText, descriptionText)
	local frame = make("Frame", parent, {
		BackgroundColor3 = COLORS.card,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
	})
	addCorner(frame, 12)
	addStroke(frame, COLORS.line, 0.2)
	make("UIPadding", frame, {
		PaddingTop = UDim.new(0, 14),
		PaddingBottom = UDim.new(0, 14),
		PaddingLeft = UDim.new(0, 14),
		PaddingRight = UDim.new(0, 14),
	})
	make("UIListLayout", frame, {
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 9),
	})
	label(frame, titleText, 13, COLORS.text, Enum.Font.GothamBold, {
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 1,
	})
	if descriptionText and descriptionText ~= "" then
		label(frame, descriptionText, 11, COLORS.muted, Enum.Font.Gotham, {
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = 2,
		})
	end
	return frame
end

local function textField(parent, titleText, placeholder, order)
	local wrap = make("Frame", parent, {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 59),
		LayoutOrder = order or 1,
	})
	label(wrap, titleText, 10, COLORS.muted, Enum.Font.GothamMedium, {
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 15),
	})
	local box = make("TextBox", wrap, {
		BackgroundColor3 = Color3.fromRGB(17, 20, 29),
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		Position = UDim2.new(0, 0, 0, 20),
		Size = UDim2.new(1, 0, 0, 35),
		Text = "",
		PlaceholderText = placeholder,
		PlaceholderColor3 = Color3.fromRGB(103, 111, 130),
		TextColor3 = COLORS.text,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
	})
	addCorner(box, 8)
	addStroke(box, COLORS.line, 0.2)
	make("UIPadding", box, {
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	})
	return box
end

-- Header
local header = make("Frame", content, {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 54),
	LayoutOrder = 1,
})
local mark = make("Frame", header, {
	BackgroundColor3 = COLORS.purple,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 0, 5),
	Size = UDim2.new(0, 42, 0, 42),
})
addCorner(mark, 12)
make("UIGradient", mark, {
	Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(152, 119, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(84, 195, 219)),
	}),
	Rotation = 35,
})
label(mark, "GB", 16, Color3.new(1, 1, 1), Enum.Font.GothamBlack, {
	Size = UDim2.fromScale(1, 1),
	TextXAlignment = Enum.TextXAlignment.Center,
})
label(header, "GITBLOX", 17, COLORS.text, Enum.Font.GothamBlack, {
	Position = UDim2.new(0, 54, 0, 4),
	Size = UDim2.new(1, -58, 0, 24),
	TextXAlignment = Enum.TextXAlignment.Left,
})
label(header, "Roblox Studio  ↔  GitHub", 11, COLORS.muted, Enum.Font.Gotham, {
	Position = UDim2.new(0, 55, 0, 28),
	Size = UDim2.new(1, -60, 0, 18),
})

-- Connection status
local statusCard = make("Frame", content, {
	BackgroundColor3 = COLORS.card,
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0, 72),
	LayoutOrder = 2,
})
addCorner(statusCard, 12)
addStroke(statusCard, COLORS.line, 0.2)
local statusDot = make("Frame", statusCard, {
	BackgroundColor3 = COLORS.muted,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 14, 0.5, -5),
	Size = UDim2.new(0, 10, 0, 10),
})
addCorner(statusDot, 10)
local statusTitle = label(statusCard, "Not connected", 12, COLORS.text, Enum.Font.GothamBold, {
	Position = UDim2.new(0, 34, 0, 12),
	Size = UDim2.new(1, -48, 0, 19),
})
local statusDetail = label(statusCard, "Paste a GitHub token and connect a repository.", 10, COLORS.muted, Enum.Font.Gotham, {
	Position = UDim2.new(0, 34, 0, 34),
	Size = UDim2.new(1, -48, 0, 30),
})

-- Repository form
local repoSection = section(content, "GitHub connection", "Use a fine-grained token with access to one repository. Remember-token storage is on by default and stays local to this Studio plugin.")
repoSection.LayoutOrder = 3
local ownerBox = textField(repoSection, "OWNER OR ORGANIZATION", "e.g. my-studio", 3)
local repoBox = textField(repoSection, "REPOSITORY", "e.g. my-roblox-game", 4)
local branchBox = textField(repoSection, "BRANCH", "main", 5)
local tokenBox = textField(repoSection, "PERSONAL ACCESS TOKEN", "github_pat_…", 6)
local rememberTokenButton = button(repoSection, "Remember token on this computer · OFF", false, 35)
rememberTokenButton.LayoutOrder = 7
local connectButton = button(repoSection, "Connect & verify", true, 38)
connectButton.LayoutOrder = 8
local disconnectButton = button(repoSection, "Disconnect & forget token", false, 34)
disconnectButton.LayoutOrder = 9
disconnectButton.Visible = false
label(repoSection, "Remembered tokens are stored locally in Studio settings without encryption. Turn this option off to clear the saved token; never commit it to the game repo.", 10, COLORS.muted, Enum.Font.Gotham, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 10,
})

-- Sync controls
local syncSection = section(content, "Sync", "Safe sync merges one-sided edits and pauses on a file changed on both sides.")
syncSection.LayoutOrder = 4
local syncButton = button(syncSection, "Sync now", true, 42)
syncButton.LayoutOrder = 3
label(syncSection, "Studio scripts ↔ GitHub files · checks every 30 seconds when auto-sync is on.", 10, COLORS.muted, Enum.Font.Gotham, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 4,
})
local autoButton = button(syncSection, "Auto-sync  ·  OFF", false, 35)
autoButton.LayoutOrder = 5
local autoHint = label(syncSection, "Auto-sync runs while this panel is open. GitHub changes are polled; they are not instant.", 10, COLORS.muted, Enum.Font.Gotham, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 6,
})

local conflictCard = make("Frame", syncSection, {
	BackgroundColor3 = Color3.fromRGB(48, 39, 27),
	BorderSizePixel = 0,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 7,
	Visible = false,
})
addCorner(conflictCard, 9)
addStroke(conflictCard, Color3.fromRGB(118, 89, 47), 0.25)
make("UIPadding", conflictCard, {
	PaddingTop = UDim.new(0, 10),
	PaddingBottom = UDim.new(0, 10),
	PaddingLeft = UDim.new(0, 10),
	PaddingRight = UDim.new(0, 10),
})
make("UIListLayout", conflictCard, {
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 7),
})
local conflictTitle = label(conflictCard, "Conflicts need a choice", 11, COLORS.amber, Enum.Font.GothamBold, {
	Size = UDim2.new(1, 0, 0, 17),
	LayoutOrder = 1,
})
local conflictPathsLabel = label(conflictCard, "", 9, Color3.fromRGB(224, 211, 186), Enum.Font.Code, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 2,
	TextYAlignment = Enum.TextYAlignment.Top,
})
local conflictButtons = make("Frame", conflictCard, {
	BackgroundTransparency = 1,
	Size = UDim2.new(1, 0, 0, 34),
	LayoutOrder = 3,
})
make("UIListLayout", conflictButtons, {
	FillDirection = Enum.FillDirection.Horizontal,
	SortOrder = Enum.SortOrder.LayoutOrder,
	Padding = UDim.new(0, 7),
})
local studioWinsButton = button(conflictButtons, "Use Studio", false, 34)
studioWinsButton.Size = UDim2.new(0.5, -4, 0, 34)
studioWinsButton.LayoutOrder = 1
local githubWinsButton = button(conflictButtons, "Use GitHub", false, 34)
githubWinsButton.Size = UDim2.new(0.5, -4, 0, 34)
githubWinsButton.LayoutOrder = 2

-- Activity
local activitySection = section(content, "Latest activity", "")
activitySection.LayoutOrder = 5
local activityText = label(activitySection, "No syncs yet. Connect a repository, then choose Sync now.", 10, COLORS.muted, Enum.Font.Gotham, {
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	LayoutOrder = 2,
	TextYAlignment = Enum.TextYAlignment.Top,
})
label(content, "v" .. VERSION .. "  ·  Lua scripts only  ·  Review GitHub code before Play or Publish", 9, COLORS.muted, Enum.Font.Gotham, {
	Size = UDim2.new(1, 0, 0, 24),
	LayoutOrder = 6,
	TextXAlignment = Enum.TextXAlignment.Center,
})

local function setStatus(title, detail, state)
	statusTitle.Text = title
	statusDetail.Text = detail or ""
	if state == "connected" then
		statusDot.BackgroundColor3 = COLORS.green
	elseif state == "busy" then
		statusDot.BackgroundColor3 = COLORS.purple
	elseif state == "warning" then
		statusDot.BackgroundColor3 = COLORS.amber
	elseif state == "error" then
		statusDot.BackgroundColor3 = COLORS.red
	else
		statusDot.BackgroundColor3 = COLORS.muted
	end
end

local function logActivity(text)
	local clock = os.date("%H:%M:%S")
	activityText.Text = clock .. "  ·  " .. text
end

local function trim(value)
	return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function getSetting(key, fallback)
	local ok, value = pcall(function()
		return plugin:GetSetting(key)
	end)
	if ok and type(value) == "string" then
		return value
	end
	return fallback
end

local function setSetting(key, value)
	pcall(function()
		plugin:SetSetting(key, value)
	end)
end

ownerBox.Text = getSetting("GitBlox_Owner", "")
repoBox.Text = getSetting("GitBlox_Repo", "")
branchBox.Text = getSetting("GitBlox_Branch", "main")
local rememberTokenEnabled = getSetting("GitBlox_RememberToken", "true") == "true"
local savedTokenOnStartup = rememberTokenEnabled and getSetting("GitBlox_Token", "") or ""
if not rememberTokenEnabled then
	setSetting("GitBlox_Token", "")
end

local accessToken = nil
local connected = false
local busy = false
local autoSyncEnabled = false
local shuttingDown = false
local activeTarget = nil
local activeConfig = nil
local baseline = {}
local remoteHeadSha = nil
local remoteBaseTreeSha = nil
local remoteFilesCache = nil
local lastConflicts = {}

local function refreshRememberTokenButton()
	rememberTokenButton.Text = rememberTokenEnabled
		and "Remember token on this computer · ON"
		or "Remember token on this computer · OFF"
end

local function forgetSavedToken()
	rememberTokenEnabled = false
	setSetting("GitBlox_RememberToken", "false")
	setSetting("GitBlox_Token", "")
	refreshRememberTokenButton()
end

local function saveTokenPreference(token)
	if rememberTokenEnabled and type(token) == "string" and token ~= "" then
		setSetting("GitBlox_Token", token)
		setSetting("GitBlox_RememberToken", "true")
	else
		setSetting("GitBlox_Token", "")
		setSetting("GitBlox_RememberToken", "false")
	end
end

refreshRememberTokenButton()

local function saveConfig()
	setSetting("GitBlox_Owner", trim(ownerBox.Text))
	setSetting("GitBlox_Repo", trim(repoBox.Text))
	setSetting("GitBlox_Branch", trim(branchBox.Text))
end

local function configTarget(owner, repo, branch)
	return string.lower(owner) .. "/" .. string.lower(repo) .. "@" .. branch
end

local function getCurrentTarget()
	return configTarget(trim(ownerBox.Text), trim(repoBox.Text), trim(branchBox.Text))
end

local function validSlug(value)
	return #value > 0 and #value <= 100 and value:match("^[%w_.-]+$") ~= nil and not value:find("%.%.")
end

local function validBranch(value)
	if #value == 0 or #value > 200 or value:match("^[%w_./-]+$") == nil then
		return false
	end
	if value:sub(1, 1) == "/" or value:sub(-1) == "/" or value:find("//", 1, true) or value:find("..", 1, true) then
		return false
	end
	return true
end

local function branchRefPath(owner, repo, branch)
	return "/repos/" .. HttpService:UrlEncode(owner) .. "/" .. HttpService:UrlEncode(repo)
		.. "/git/ref/heads/" .. HttpService:UrlEncode(branch)
end

local function repoApiPath(owner, repo)
	return "/repos/" .. HttpService:UrlEncode(owner) .. "/" .. HttpService:UrlEncode(repo)
end

local function describeHttpFailure(status, bodyData, rawBody)
	local apiMessage = ""
	if type(bodyData) == "table" and type(bodyData.message) == "string" then
		apiMessage = bodyData.message
	end
	if apiMessage == "" then
		apiMessage = trim(string.sub(tostring(rawBody or ""), 1, 220))
	end
	if status == 401 then
		return "GitHub rejected the token. Paste a valid token with repository access."
	elseif status == 403 then
		return "GitHub denied access or rate-limited this request. Check token permissions and try again. " .. apiMessage
	elseif status == 404 then
		return "GitHub could not find that repository, branch, or Git object. Check the names and token access. " .. apiMessage
	elseif status == 422 then
		return "GitHub could not apply the change (the branch may be protected or the request may be invalid). " .. apiMessage
	end
	return "GitHub request failed (HTTP " .. tostring(status) .. "). " .. apiMessage
end

local function sendRequest(method, path, payload)
	if not accessToken then
		return false, nil, 0, "Connect to GitHub first."
	end
	-- Roblox's HttpService supplies its own User-Agent; custom User-Agent headers are rejected.
	local request = {
		Url = API_ROOT .. path,
		Method = method,
		Headers = {
			["Accept"] = "application/vnd.github+json",
			["Authorization"] = "Bearer " .. accessToken,
			["X-GitHub-Api-Version"] = "2022-11-28",
		},
	}
	if payload ~= nil then
		request.Headers["Content-Type"] = "application/json"
		if type(payload) == "string" then
			request.Body = payload
		else
			request.Body = HttpService:JSONEncode(payload)
		end
	end

	local ok, response = pcall(function()
		return HttpService:RequestAsync(request)
	end)
	if not ok then
		return false, nil, 0,
			"Studio could not reach GitHub. Check Studio's HTTP request permissions and try again. " .. tostring(response)
	end

	local status = tonumber(response.StatusCode) or 0
	local decoded = nil
	if type(response.Body) == "string" and response.Body ~= "" then
		local decodeOk, value = pcall(function()
			return HttpService:JSONDecode(response.Body)
		end)
		if decodeOk then
			decoded = value
		end
	end
	if not response.Success then
		return false, decoded, status, describeHttpFailure(status, decoded, response.Body)
	end
	return true, decoded, status, nil
end

local function requestApi(method, path, payload)
	local ok, data, status, message = sendRequest(method, path, payload)
	if not ok then
		error(message or ("GitHub request failed (HTTP " .. tostring(status) .. ")."), 0)
	end
	return data
end

local function loadBaseline(target)
	baseline = {}
	local encoded = getSetting("GitBlox_Baseline", "")
	if encoded == "" then
		return
	end
	local ok, saved = pcall(function()
		return HttpService:JSONDecode(encoded)
	end)
	if not ok or type(saved) ~= "table" or saved.target ~= target or type(saved.hashes) ~= "table" then
		return
	end
	for path, hash in pairs(saved.hashes) do
		if type(path) == "string" and type(hash) == "string" then
			baseline[path] = hash
		end
	end
end

local function saveBaseline(target, hashes)
	local encoded = HttpService:JSONEncode({ target = target, hashes = hashes })
	if #encoded > MAX_BASELINE_BYTES then
		return false, "The sync baseline is too large to save in plugin settings."
	end
	local ok = pcall(function()
		plugin:SetSetting("GitBlox_Baseline", encoded)
	end)
	if not ok then
		return false, "Studio could not save the sync baseline; the next session may ask you to resolve conflicts again."
	end
	return true, nil
end

-- SHA-256 is used only to detect file changes. The token is never hashed or persisted.
local SHA256_K = {
	0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
	0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
	0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
	0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
	0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
	0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
	0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
	0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}

local function sha256(message)
	local MOD = 4294967296
	local bitLength = #message * 8
	local high = math.floor(bitLength / MOD)
	local low = bitLength % MOD
	local function wordBytes(value)
		return string.char(
			math.floor(value / 16777216) % 256,
			math.floor(value / 65536) % 256,
			math.floor(value / 256) % 256,
			value % 256
		)
	end

	message = message .. string.char(0x80)
	local paddingLength = (56 - (#message % 64)) % 64
	message = message .. string.rep("\0", paddingLength) .. wordBytes(high) .. wordBytes(low)

	local state = {
		0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
		0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
	}

	for blockStart = 1, #message, 64 do
		local words = {}
		for index = 0, 15 do
			local offset = blockStart + index * 4
			local b1, b2, b3, b4 = string.byte(message, offset, offset + 3)
			words[index + 1] = ((b1 * 256 + b2) * 256 + b3) * 256 + b4
		end
		for index = 17, 64 do
			local x = words[index - 15]
			local small0 = bit32.bxor(bit32.rrotate(x, 7), bit32.rrotate(x, 18), bit32.rshift(x, 3))
			local y = words[index - 2]
			local small1 = bit32.bxor(bit32.rrotate(y, 17), bit32.rrotate(y, 19), bit32.rshift(y, 10))
			words[index] = (words[index - 16] + small0 + words[index - 7] + small1) % MOD
		end

		local a, b, c, d = state[1], state[2], state[3], state[4]
		local e, f, g, h = state[5], state[6], state[7], state[8]
		for index = 1, 64 do
			local big1 = bit32.bxor(bit32.rrotate(e, 6), bit32.rrotate(e, 11), bit32.rrotate(e, 25))
			local choose = bit32.bxor(bit32.band(e, f), bit32.band(bit32.bnot(e), g))
			local temp1 = (h + big1 + choose + SHA256_K[index] + words[index]) % MOD
			local big0 = bit32.bxor(bit32.rrotate(a, 2), bit32.rrotate(a, 13), bit32.rrotate(a, 22))
			local majority = bit32.bxor(bit32.band(a, b), bit32.band(a, c), bit32.band(b, c))
			local temp2 = (big0 + majority) % MOD
			h = g
			g = f
			f = e
			e = (d + temp1) % MOD
			d = c
			c = b
			b = a
			a = (temp1 + temp2) % MOD
		end
		state[1] = (state[1] + a) % MOD
		state[2] = (state[2] + b) % MOD
		state[3] = (state[3] + c) % MOD
		state[4] = (state[4] + d) % MOD
		state[5] = (state[5] + e) % MOD
		state[6] = (state[6] + f) % MOD
		state[7] = (state[7] + g) % MOD
		state[8] = (state[8] + h) % MOD
	end

	local output = {}
	for _, value in ipairs(state) do
		output[#output + 1] = string.format("%08x", value)
	end
	return table.concat(output)
end

local BASE64_VALUES = {}
do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	for index = 1, #alphabet do
		BASE64_VALUES[alphabet:sub(index, index)] = index - 1
	end
end

local function base64Decode(input)
	local clean = input:gsub("%s", ""):gsub("=+$", "")
	local result = {}
	local buffer = 0
	local bits = 0
	for index = 1, #clean do
		local value = BASE64_VALUES[clean:sub(index, index)]
		if value == nil then
			error("GitHub returned invalid base64 content.", 0)
		end
		buffer = buffer * 64 + value
		bits = bits + 6
		if bits >= 8 then
			bits = bits - 8
			local byte = math.floor(buffer / (2 ^ bits)) % 256
			result[#result + 1] = string.char(byte)
			buffer = buffer % (2 ^ bits)
		end
	end
	return table.concat(result)
end

local function normalizeSource(source)
	return source:gsub("\r\n", "\n"):gsub("\r", "\n")
end

local function parseManagedPath(path)
	if type(path) ~= "string" or path == "" or path:sub(1, 1) == "/" or path:sub(-1) == "/" or path:find("//", 1, true) then
		return nil
	end
	local segments = {}
	for segment in path:gmatch("[^/]+") do
		if segment == "." or segment == ".." or segment == "" or segment:find("\\", 1, true) or segment:find("[%c]") then
			return nil
		end
		segments[#segments + 1] = segment
	end
	if #segments < 2 then
		return nil
	end
	local serviceName = segments[1]
	local supported = false
	for _, service in ipairs(SERVICE_NAMES) do
		if service == serviceName then
			supported = true
			break
		end
	end
	if not supported then
		return nil
	end

	local fileName = segments[#segments]
	local className
	local scriptName
	if #fileName > #".module.lua" and fileName:sub(-#".module.lua") == ".module.lua" then
		className = "ModuleScript"
		scriptName = fileName:sub(1, #fileName - #".module.lua")
	elseif #fileName > #".client.lua" and fileName:sub(-#".client.lua") == ".client.lua" then
		className = "LocalScript"
		scriptName = fileName:sub(1, #fileName - #".client.lua")
	elseif #fileName > #".lua" and fileName:sub(-#".lua") == ".lua" then
		className = "Script"
		scriptName = fileName:sub(1, #fileName - #".lua")
	else
		return nil
	end
	if scriptName == "" or scriptName == "." or scriptName == ".." then
		return nil
	end
	if className == "Script" and (scriptName:sub(-#".module") == ".module"
		or scriptName:sub(-#".client") == ".client") then
		return nil
	end

	local directories = {}
	local index = 2
	while index <= #segments - 1 do
		local segment = segments[index]
		if segment:sub(1, 2) == "@@" then
			directories[#directories + 1] = { name = segment:sub(2), className = "Folder" }
			index = index + 1
		elseif segment:sub(1, 1) == "@" then
			local markedClass = segment:sub(2)
			if markedClass:match("^[%a][%w]*$") == nil or markedClass == "Folder"
				or index + 1 > #segments - 1 then
				return nil
			end
			directories[#directories + 1] = { name = segments[index + 1], className = markedClass }
			index = index + 2
		else
			directories[#directories + 1] = { name = segment, className = "Folder" }
			index = index + 1
		end
	end
	return {
		serviceName = serviceName,
		directories = directories,
		className = className,
		scriptName = scriptName,
	}
end

local function safePathSegment(name)
	if type(name) ~= "string" or name == "" or name == "." or name == ".." then
		return false
	end
	if name:find("/", 1, true) or name:find("\\", 1, true) or name:find("[%c]") then
		return false
	end
	return true
end

local function makeLocalPath(rootName, instance, root)
	local parents = {}
	local parent = instance.Parent
	while parent and parent ~= root do
		parents[#parents + 1] = { name = parent.Name, className = parent.ClassName }
		parent = parent.Parent
	end
	if parent ~= root then
		return nil
	end
	for index = #parents, 1, -1 do
		local ancestor = parents[index]
		if not safePathSegment(ancestor.name) then
			return nil
		end
		if ancestor.className ~= "Folder" and ancestor.className:match("^[%a][%w]*$") == nil then
			return nil
		end
	end
	if not safePathSegment(instance.Name) then
		return nil
	end
	if instance:IsA("Script") and (instance.Name:sub(-#".module") == ".module" or instance.Name:sub(-#".client") == ".client") then
		return nil
	end

	local fileName
	if instance:IsA("LocalScript") then
		fileName = instance.Name .. ".client.lua"
	elseif instance:IsA("ModuleScript") then
		fileName = instance.Name .. ".module.lua"
	else
		fileName = instance.Name .. ".lua"
	end
	local parts = { rootName }
	for index = #parents, 1, -1 do
		local ancestor = parents[index]
		if ancestor.className == "Folder" then
			local folderName = ancestor.name
			if folderName:sub(1, 1) == "@" then
				folderName = "@" .. folderName
			end
			parts[#parts + 1] = folderName
		else
			parts[#parts + 1] = "@" .. ancestor.className
			parts[#parts + 1] = ancestor.name
		end
	end
	parts[#parts + 1] = fileName
	return table.concat(parts, "/")
end

local function buildLocalSnapshot()
	local scripts = {}
	local unsupported = {}
	for _, serviceName in ipairs(SERVICE_NAMES) do
		local ok, root = pcall(function()
			return game:GetService(serviceName)
		end)
		if ok and root then
			for _, instance in ipairs(root:GetDescendants()) do
				if instance:IsA("Script") or instance:IsA("LocalScript") or instance:IsA("ModuleScript") then
					local path = makeLocalPath(serviceName, instance, root)
					if not path then
						unsupported[#unsupported + 1] = instance:GetFullName()
					else
						if scripts[path] then
							local first = scripts[path].instance
							local firstDescription = first:GetFullName() .. " (" .. first.ClassName .. ")"
							local secondDescription = instance:GetFullName() .. " (" .. instance.ClassName .. ")"
							error("Two Studio scripts map to the same GitHub file " .. path .. ": "
								.. firstDescription .. " and " .. secondDescription
								.. ". Different classes, such as a same-named Script and Folder, map separately. "
								.. "For a true duplicate, rename one or move it under a different parent.", 0)
						end
						local okSource, source = pcall(function()
							return instance.Source
						end)
						if not okSource or type(source) ~= "string" then
							error("Could not read Source for " .. instance:GetFullName() .. ".", 0)
						end
						source = normalizeSource(source)
						scripts[path] = {
							instance = instance,
							content = source,
							hash = sha256(source),
							className = instance.ClassName,
						}
					end
				end
			end
		end
	end
	if #unsupported > 0 then
		table.sort(unsupported)
		local shown = {}
		for index = 1, math.min(3, #unsupported) do
			shown[#shown + 1] = unsupported[index]
		end
		error("Rename or move " .. tostring(#unsupported) .. " script(s) with unsupported path names before syncing: " .. table.concat(shown, ", "), 0)
	end
	return scripts
end

local function fetchBranchHead()
	local owner = activeConfig.owner
	local repo = activeConfig.repo
	local branch = activeConfig.branch
	local ok, data, status, message = sendRequest("GET", branchRefPath(owner, repo, branch), nil)
	if ok then
		if type(data) ~= "table" or type(data.object) ~= "table" or type(data.object.sha) ~= "string" then
			error("GitHub returned an invalid branch reference.", 0)
		end
		return data.object.sha
	end
	if status == 404 or (status == 409 and activeConfig.allowCreate) then
		-- GitHub returns 409 (rather than 404) when refs are queried in an empty repository.
		return nil
	end
	error(message or "Could not read the selected GitHub branch.", 0)
end

local function fetchRemoteSnapshot()
	local headSha = fetchBranchHead()
	if not headSha then
		if not activeConfig.allowCreate then
			error("The selected branch no longer exists. Reconnect and choose an existing branch.", 0)
		end
		remoteHeadSha = nil
		remoteBaseTreeSha = nil
		remoteFilesCache = {}
		return remoteFilesCache, nil, nil
	end

	if remoteFilesCache and remoteHeadSha == headSha then
		return remoteFilesCache, remoteHeadSha, remoteBaseTreeSha
	end

	setStatus("Reading GitHub", "Loading the selected branch's script tree…", "busy")
	local commit = requestApi("GET", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/commits/" .. headSha)
	if type(commit) ~= "table" or type(commit.tree) ~= "table" or type(commit.tree.sha) ~= "string" then
		error("GitHub returned an invalid commit tree.", 0)
	end
	local tree = requestApi("GET", repoApiPath(activeConfig.owner, activeConfig.repo)
		.. "/git/trees/" .. commit.tree.sha .. "?recursive=1")
	if type(tree) ~= "table" or type(tree.tree) ~= "table" then
		error("GitHub returned an invalid repository tree.", 0)
	end
	if tree.truncated then
		error("This repository tree is too large for GitBlox v0.1.0 to scan safely.", 0)
	end

	local managed = {}
	for _, entry in ipairs(tree.tree) do
		if entry.type == "blob" and type(entry.path) == "string" and parseManagedPath(entry.path) then
			managed[#managed + 1] = entry
		end
	end
	table.sort(managed, function(a, b)
		return a.path < b.path
	end)

	local files = {}
	for index, entry in ipairs(managed) do
		if index == 1 or index % 5 == 0 or index == #managed then
			setStatus("Reading GitHub", string.format("Loading scripts %d / %d…", index, #managed), "busy")
		end
		local blob = requestApi("GET", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/blobs/" .. entry.sha)
		if type(blob) ~= "table" or blob.encoding ~= "base64" or type(blob.content) ~= "string" then
			error("GitHub could not provide text for " .. entry.path .. ".", 0)
		end
		files[entry.path] = normalizeSource(base64Decode(blob.content))
	end

	remoteHeadSha = headSha
	remoteBaseTreeSha = tree.sha
	remoteFilesCache = files
	return files, headSha, tree.sha
end

local function copyFileMap(source)
	local copy = {}
	for path, content in pairs(source or {}) do
		copy[path] = content
	end
	return copy
end

local function putOperation(map, path, exists, content)
	map[path] = { exists = exists, content = content }
end

local function sameState(localExists, localHash, remoteExists, remoteHash)
	if localExists ~= remoteExists then
		return false
	end
	if not localExists then
		return true
	end
	return localHash == remoteHash
end

local function planSync(localScripts, remoteFiles, startingBaseline, conflictPolicy, conflictResolutionPaths)
	local allPaths = {}
	for path in pairs(localScripts) do allPaths[path] = true end
	for path in pairs(remoteFiles) do allPaths[path] = true end
	for path in pairs(startingBaseline) do allPaths[path] = true end
	local paths = {}
	for path in pairs(allPaths) do paths[#paths + 1] = path end
	table.sort(paths)

	local remoteOps = {}
	local localOps = {}
	local conflicts = {}
	local resolved = {}
	local remoteHashes = {}
	for path, content in pairs(remoteFiles) do
		remoteHashes[path] = sha256(content)
	end

	for _, path in ipairs(paths) do
		local localFile = localScripts[path]
		local remoteContent = remoteFiles[path]
		local localExists = localFile ~= nil
		local remoteExists = remoteContent ~= nil
		local localHash = localFile and localFile.hash or nil
		local remoteHash = remoteExists and remoteHashes[path] or nil
		local baseHash = startingBaseline[path]
		local chooseConflict = conflictResolutionPaths and conflictResolutionPaths[path] == true

		if baseHash == nil then
			if localExists and remoteExists then
				if localHash == remoteHash then
					resolved[path] = true
				elseif chooseConflict and conflictPolicy == "studio" then
					putOperation(remoteOps, path, true, localFile.content)
					resolved[path] = true
				elseif chooseConflict and conflictPolicy == "github" then
					putOperation(localOps, path, true, remoteContent)
					resolved[path] = true
				else
					conflicts[#conflicts + 1] = path
				end
			elseif localExists then
				putOperation(remoteOps, path, true, localFile.content)
				resolved[path] = true
			elseif remoteExists then
				putOperation(localOps, path, true, remoteContent)
				resolved[path] = true
			end
		else
			local localMatchesBase = localExists and localHash == baseHash
			local remoteMatchesBase = remoteExists and remoteHash == baseHash
			if localMatchesBase and remoteMatchesBase then
				resolved[path] = true
			elseif not localMatchesBase and remoteMatchesBase then
				putOperation(remoteOps, path, localExists, localExists and localFile.content or nil)
				resolved[path] = true
			elseif localMatchesBase and not remoteMatchesBase then
				putOperation(localOps, path, remoteExists, remoteExists and remoteContent or nil)
				resolved[path] = true
			elseif sameState(localExists, localHash, remoteExists, remoteHash) then
				resolved[path] = true
			elseif chooseConflict and conflictPolicy == "studio" then
				putOperation(remoteOps, path, localExists, localExists and localFile.content or nil)
				resolved[path] = true
			elseif chooseConflict and conflictPolicy == "github" then
				putOperation(localOps, path, remoteExists, remoteExists and remoteContent or nil)
				resolved[path] = true
			else
				conflicts[#conflicts + 1] = path
			end
		end
	end
	return remoteOps, localOps, conflicts, resolved
end

local function sortedOperationPaths(operations)
	local paths = {}
	for path in pairs(operations) do
		paths[#paths + 1] = path
	end
	table.sort(paths)
	return paths
end

local function sortedLocalOperationPaths(operations)
	local paths = sortedOperationPaths(operations)
	table.sort(paths, function(a, b)
		local operationA = operations[a]
		local operationB = operations[b]
		if operationA.exists ~= operationB.exists then
			return operationA.exists
		end
		local _, depthA = a:gsub("/", "")
		local _, depthB = b:gsub("/", "")
		if depthA == depthB then
			return a < b
		end
		if operationA.exists then
			return depthA < depthB
		end
		return depthA > depthB
	end)
	return paths
end

local function countOperations(operations)
	local count = 0
	for _ in pairs(operations) do
		count = count + 1
	end
	return count
end

local function buildTreeBody(baseTreeSha, entries)
	local encodedEntries = {}
	for _, entry in ipairs(entries) do
		local prefix = "{\"path\":" .. HttpService:JSONEncode(entry.path)
			.. ",\"mode\":\"100644\",\"type\":\"blob\",\"sha\":"
		if entry.delete then
			encodedEntries[#encodedEntries + 1] = prefix .. "null}"
		else
			encodedEntries[#encodedEntries + 1] = prefix .. HttpService:JSONEncode(entry.sha) .. "}"
		end
	end
	local baseField = baseTreeSha and ("\"base_tree\":" .. HttpService:JSONEncode(baseTreeSha) .. ",") or ""
	return "{" .. baseField .. "\"tree\":[" .. table.concat(encodedEntries, ",") .. "]}"
end

local function commitRemoteOperations(operations, headSha, baseTreeSha)
	local operationPaths = sortedOperationPaths(operations)
	if #operationPaths == 0 then
		return headSha, baseTreeSha, nil
	end
	if not headSha and not activeConfig.allowCreate then
		error("The GitHub branch is missing. Create it in GitHub, then reconnect.", 0)
	end

	local treeEntries = {}
	for index, path in ipairs(operationPaths) do
		local operation = operations[path]
		if operation.exists then
			setStatus("Publishing to GitHub", string.format("Uploading scripts %d / %d…", index, #operationPaths), "busy")
			local blob = requestApi("POST", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/blobs", {
				content = operation.content,
				encoding = "utf-8",
			})
			if type(blob) ~= "table" or type(blob.sha) ~= "string" then
				error("GitHub did not return a blob for " .. path .. ".", 0)
			end
			treeEntries[#treeEntries + 1] = { path = path, sha = blob.sha }
		else
			treeEntries[#treeEntries + 1] = { path = path, delete = true }
		end
	end

	local treeBody = buildTreeBody(baseTreeSha, treeEntries)
	local tree = requestApi("POST", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/trees", treeBody)
	if type(tree) ~= "table" or type(tree.sha) ~= "string" then
		error("GitHub did not create the sync tree.", 0)
	end
	local parents = {}
	if headSha then
		parents[1] = headSha
	end
	local commit = requestApi("POST", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/commits", {
		message = "Sync Roblox scripts via GitBlox " .. VERSION,
		tree = tree.sha,
		parents = parents,
	})
	if type(commit) ~= "table" or type(commit.sha) ~= "string" then
		error("GitHub did not create a commit.", 0)
	end

	setStatus("Updating branch", "Finishing the GitHub commit…", "busy")
	if headSha then
		requestApi("PATCH", repoApiPath(activeConfig.owner, activeConfig.repo)
			.. "/git/refs/heads/" .. HttpService:UrlEncode(activeConfig.branch), {
				sha = commit.sha,
				force = false,
			})
	else
		requestApi("POST", repoApiPath(activeConfig.owner, activeConfig.repo) .. "/git/refs", {
			ref = "refs/heads/" .. activeConfig.branch,
			sha = commit.sha,
		})
		activeConfig.allowCreate = false
	end
	return commit.sha, tree.sha, #operationPaths
end

local function resolveParent(parsed)
	local parent = game:GetService(parsed.serviceName)
	for _, directory in ipairs(parsed.directories) do
		local child = nil
		for _, candidate in ipairs(parent:GetChildren()) do
			if candidate.Name == directory.name and candidate.ClassName == directory.className then
				child = candidate
				break
			end
		end
		if not child then
			if directory.className ~= "Folder" then
				local message = "Missing parent " .. directory.className .. " '" .. directory.name
					.. "' while importing a script. "
				if directory.className == "Script" or directory.className == "LocalScript"
					or directory.className == "ModuleScript" then
					message = message .. "Create it in Studio or ensure its matching source file is imported first."
				else
					message = message .. "Create this parent in Studio before syncing."
				end
				error(message, 0)
			end
			child = Instance.new("Folder")
			child.Name = directory.name
			child.Parent = parent
		end
		parent = child
	end
	return parent
end

local function applyLocalOperations(operations, localScripts)
	local paths = sortedLocalOperationPaths(operations)
	if #paths == 0 then
		return 0
	end
	pcall(function()
		ChangeHistoryService:SetWaypoint("GitBlox before sync")
	end)

	for _, path in ipairs(paths) do
		local operation = operations[path]
		local existing = localScripts[path]
		if operation.exists then
			local parsed = parseManagedPath(path)
			if not parsed then
				error("Cannot map GitHub file into Studio: " .. path, 0)
			end
			if existing then
				if existing.className ~= parsed.className then
					error("Script type mismatch for " .. path .. ". Move or rename the Studio script before syncing.", 0)
				end
				if existing.content ~= operation.content then
					local ok, message = pcall(function()
						existing.instance.Source = operation.content
					end)
					if not ok then
						error("Could not update " .. path .. ": " .. tostring(message), 0)
					end
				end
			else
				local parent = resolveParent(parsed)
				local script = Instance.new(parsed.className)
				script.Name = parsed.scriptName
				local ok, message = pcall(function()
					script.Source = operation.content
				end)
				if not ok then
					script:Destroy()
					error("Could not set Source for " .. path .. ": " .. tostring(message), 0)
				end
				script.Parent = parent
			end
		else
			if existing and existing.instance.Parent then
				if #existing.instance:GetChildren() > 0 then
					error("Refusing to delete " .. path .. " because the script has child instances.", 0)
				end
				existing.instance:Destroy()
			end
		end
	end

	pcall(function()
		ChangeHistoryService:SetWaypoint("GitBlox sync")
	end)
	return #paths
end

local function setConflictUI(conflicts)
	lastConflicts = conflicts or {}
	if #lastConflicts == 0 then
		conflictCard.Visible = false
		return
	end
	local lines = {}
	local maxShown = math.min(#lastConflicts, 4)
	for index = 1, maxShown do
		lines[#lines + 1] = "• " .. lastConflicts[index]
	end
	if #lastConflicts > maxShown then
		lines[#lines + 1] = "… and " .. tostring(#lastConflicts - maxShown) .. " more"
	end
	conflictTitle.Text = tostring(#lastConflicts) .. " file(s) changed on both sides"
	conflictPathsLabel.Text = table.concat(lines, "\n")
	conflictCard.Visible = true
end

local function invalidateConnection(message)
	connected = false
	accessToken = nil
	activeConfig = nil
	activeTarget = nil
	remoteHeadSha = nil
	remoteBaseTreeSha = nil
	remoteFilesCache = nil
	autoSyncEnabled = false
	autoButton.Text = "Auto-sync  ·  OFF"
	disconnectButton.Visible = false
	connectButton.Text = "Connect & verify"
	setConflictUI({})
	setStatus("Disconnected", message or "Connect again to resume syncing.", "warning")
end

local function runSync(conflictPolicy, pathsToResolve)
	if busy then
		return
	end
	if not connected or not accessToken or not activeConfig then
		setStatus("Not connected", "Connect a GitHub repository first.", "warning")
		return
	end
	if RunService:IsRunning() then
		setStatus("Stop play test", "Stop the current simulation before syncing source files.", "warning")
		return
	end
	if getCurrentTarget() ~= activeTarget then
		invalidateConnection("Repository settings changed. Reconnect before syncing.")
		return
	end

	local conflictResolutionPaths = {}
	for _, path in ipairs(pathsToResolve or {}) do
		conflictResolutionPaths[path] = true
	end

	busy = true
	syncButton.Text = "Syncing…"
	connectButton.Text = "Working…"
	setStatus("Syncing", "Comparing Studio scripts with the GitHub branch…", "busy")

	local success, result = pcall(function()
		local localScripts = buildLocalSnapshot()
		local remoteFiles, headSha, baseTreeSha = fetchRemoteSnapshot()
		local remoteOps, localOps, conflicts, resolved = planSync(localScripts, remoteFiles, baseline, conflictPolicy, conflictResolutionPaths)
		local pushedHead, pushedTree, pushedCount = commitRemoteOperations(remoteOps, headSha, baseTreeSha)

		local finalRemote = copyFileMap(remoteFiles)
		for path, operation in pairs(remoteOps) do
			if operation.exists then
				finalRemote[path] = operation.content
			else
				finalRemote[path] = nil
			end
		end
		if pushedCount then
			remoteHeadSha = pushedHead
			remoteBaseTreeSha = pushedTree
			remoteFilesCache = finalRemote
		else
			remoteHeadSha = headSha
			remoteBaseTreeSha = baseTreeSha
			remoteFilesCache = remoteFiles
		end

		local pulledCount = applyLocalOperations(localOps, localScripts)
		local finalLocal = buildLocalSnapshot()
		local nextBaseline = {}
		for path, hash in pairs(baseline) do
			nextBaseline[path] = hash
		end
		for path in pairs(resolved) do
			local localFile = finalLocal[path]
			local remoteContent = finalRemote[path]
			if localFile and remoteContent ~= nil then
				local remoteHash = sha256(remoteContent)
				if localFile.hash == remoteHash then
					nextBaseline[path] = localFile.hash
				end
			elseif not localFile and remoteContent == nil then
				nextBaseline[path] = nil
			end
		end

		local saved, saveWarning = saveBaseline(activeTarget, nextBaseline)
		baseline = nextBaseline
		return {
			conflicts = conflicts,
			pushed = countOperations(remoteOps),
			pulled = pulledCount,
			resolved = resolved,
			saveWarning = not saved and saveWarning or nil,
			remoteCount = countOperations(remoteOps),
		}
	end)

	busy = false
	syncButton.Text = "Sync now"
	connectButton.Text = connected and "Reconnect" or "Connect & verify"

	if not success then
		local message = tostring(result)
		if message:find("HTTP 401", 1, true) or message:find("rejected the token", 1, true) then
			forgetSavedToken()
			invalidateConnection("GitHub rejected the token. Reconnect with a valid token.")
		else
			setStatus("Sync failed", string.sub(message, 1, 360), "error")
			logActivity("Sync failed · " .. string.sub(message, 1, 180))
		end
		return
	end

	setConflictUI(result.conflicts)
	local summary = string.format("Published %d · pulled %d", result.pushed, result.pulled)
	if #result.conflicts > 0 then
		summary = summary .. " · " .. tostring(#result.conflicts) .. " conflict(s)"
		setStatus("Needs review", summary .. ". Choose which version to keep for the conflicted files.", "warning")
	elseif result.pushed == 0 and result.pulled == 0 then
		setStatus("In sync", "No changes found on either side.", "connected")
	else
		setStatus("In sync", summary .. ".", "connected")
	end
	if result.saveWarning then
		setStatus("Synced · baseline warning", result.saveWarning, "warning")
	end
	logActivity(summary .. (result.saveWarning and " · " .. result.saveWarning or ""))
end

local function connectToGitHub(tokenOverride)
	if busy then
		return
	end
	local owner = trim(ownerBox.Text)
	local repo = trim(repoBox.Text)
	local branch = trim(branchBox.Text)
	local token
	if tokenOverride ~= nil then
		token = trim(tokenOverride)
	else
		token = trim(tokenBox.Text)
		if token == "" and rememberTokenEnabled then
			token = trim(getSetting("GitBlox_Token", ""))
		end
	end
	saveConfig()

	if not validSlug(owner) then
		setStatus("Check owner", "Enter a valid GitHub username or organization name.", "warning")
		return
	end
	if not validSlug(repo) then
		setStatus("Check repository", "Enter the repository name only, without its URL.", "warning")
		return
	end
	if branch ~= "" and not validBranch(branch) then
		setStatus("Check branch", "Use letters, numbers, dots, underscores, hyphens, and slashes in the branch name.", "warning")
		return
	end
	if token == "" then
		setStatus("Token required", "Paste a GitHub personal access token, then connect.", "warning")
		return
	end

	if tokenOverride == nil then
		tokenBox.Text = ""
		if rememberTokenEnabled and token ~= trim(getSetting("GitBlox_Token", "")) then
			setSetting("GitBlox_Token", "")
		end
	end
	busy = true
	connectButton.Text = "Connecting…"
	accessToken = token
	connected = false
	setStatus("Connecting", "Verifying repository access with GitHub…", "busy")

	local success, result = pcall(function()
		local metadata = requestApi("GET", repoApiPath(owner, repo))
		if type(metadata) ~= "table" then
			error("GitHub returned invalid repository information.", 0)
		end
		if branch == "" then
			if type(metadata.default_branch) == "string" and metadata.default_branch ~= "" then
				branch = metadata.default_branch
			else
				branch = "main"
			end
			branchBox.Text = branch
		end
		if not validBranch(branch) then
			error("The selected branch name uses characters GitBlox v0.1.0 does not support.", 0)
		end
		local allowCreate = false
		local refOk, refData, status, refError = sendRequest("GET", branchRefPath(owner, repo, branch), nil)
		if refOk then
			if type(refData) ~= "table" or type(refData.object) ~= "table" or type(refData.object.sha) ~= "string" then
				error("GitHub returned an invalid branch reference.", 0)
			end
			remoteHeadSha = refData.object.sha
		elseif (status == 404 or status == 409) and (metadata.default_branch == nil or metadata.default_branch == "") then
			-- An empty GitHub repository has no refs; its Git ref endpoint can return HTTP 409.
			allowCreate = true
			remoteHeadSha = nil
		elseif status == 404 then
			error("Branch '" .. branch .. "' was not found. Create it in GitHub or choose an existing branch.", 0)
		else
			error(refError or "Could not verify the selected branch.", 0)
		end

		activeConfig = {
			owner = owner,
			repo = repo,
			branch = branch,
			allowCreate = allowCreate,
		}
		activeTarget = configTarget(owner, repo, branch)
		loadBaseline(activeTarget)
		remoteBaseTreeSha = nil
		remoteFilesCache = nil
		connected = true
		saveConfig()
		return { emptyRepo = allowCreate }
	end)

	busy = false
	if not success then
		local message = tostring(result)
		if message:find("HTTP 401", 1, true) or message:find("rejected the token", 1, true) then
			forgetSavedToken()
		end
		accessToken = nil
		activeConfig = nil
		activeTarget = nil
		connected = false
		remoteHeadSha = nil
		remoteBaseTreeSha = nil
		remoteFilesCache = nil
		connectButton.Text = "Connect & verify"
		disconnectButton.Visible = false
		setStatus("Connection failed", string.sub(message, 1, 360), "error")
		logActivity("Connection failed · " .. string.sub(message, 1, 180))
		return
	end

	saveTokenPreference(token)
	refreshRememberTokenButton()
	connectButton.Text = "Reconnect"
	disconnectButton.Visible = true
	local detail = owner .. "/" .. repo .. " · " .. branch
	if result.emptyRepo then
		detail = detail .. " · empty repo; first push creates the branch"
	end
	setStatus("Connected", detail, "connected")
	logActivity("Connected to " .. detail)
end

local function disconnectFromGitHub()
	if busy then
		return
	end
	forgetSavedToken()
	invalidateConnection("Token cleared from memory and local settings. Connect again to resume syncing.")
	logActivity("Disconnected · token forgotten")
end

connectButton.MouseButton1Click:Connect(function()
	connectToGitHub()
end)
disconnectButton.MouseButton1Click:Connect(disconnectFromGitHub)
rememberTokenButton.MouseButton1Click:Connect(function()
	if busy then
		return
	end
	if rememberTokenEnabled then
		forgetSavedToken()
		setStatus("Token won't be remembered", connected and "Still connected for this Studio session." or "Paste a token to connect.", connected and "connected" or "neutral")
		logActivity("Token persistence disabled · saved token cleared")
	else
		rememberTokenEnabled = true
		setSetting("GitBlox_RememberToken", "true")
		if connected and accessToken then
			saveTokenPreference(accessToken)
		end
		refreshRememberTokenButton()
		setStatus("Token will be remembered", "Stored in local Studio settings without encryption.", "warning")
		logActivity("Token persistence enabled for this computer")
	end
end)
syncButton.MouseButton1Click:Connect(function()
	runSync(nil)
end)
studioWinsButton.MouseButton1Click:Connect(function()
	runSync("studio", lastConflicts)
end)
githubWinsButton.MouseButton1Click:Connect(function()
	runSync("github", lastConflicts)
end)
autoButton.MouseButton1Click:Connect(function()
	if not connected then
		setStatus("Connect first", "Auto-sync needs an active GitHub connection.", "warning")
		return
	end
	autoSyncEnabled = not autoSyncEnabled
	autoButton.Text = autoSyncEnabled and "Auto-sync  ·  ON" or "Auto-sync  ·  OFF"
	if autoSyncEnabled then
		setStatus("Auto-sync on", "Safe sync runs every 30 seconds while this panel is open.", "connected")
		logActivity("Auto-sync enabled · 30 second polling interval")
	else
		setStatus("Auto-sync off", "Click Sync now whenever you want to sync.", "connected")
		logActivity("Auto-sync disabled")
	end
end)

for _, box in ipairs({ ownerBox, repoBox, branchBox }) do
	box.FocusLost:Connect(function()
		saveConfig()
		if connected and getCurrentTarget() ~= activeTarget then
			invalidateConnection("Repository settings changed. Reconnect before syncing.")
		end
	end)
end

toolbarButton.Click:Connect(function()
	widget.Enabled = not widget.Enabled
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
	toolbarButton:SetActive(widget.Enabled)
end)

plugin.Unloading:Connect(function()
	shuttingDown = true
	autoSyncEnabled = false
	accessToken = nil
end)

local tokenToRestore = savedTokenOnStartup
savedTokenOnStartup = ""
if tokenToRestore ~= "" then
	task.defer(function()
		if not shuttingDown then
			setStatus("Reconnecting", "Verifying the saved GitHub token…", "busy")
			connectToGitHub(tokenToRestore)
		end
		tokenToRestore = ""
	end)
end

task.spawn(function()
	while not shuttingDown do
		task.wait(AUTO_SYNC_SECONDS)
		if autoSyncEnabled and widget.Enabled and connected and not busy then
			runSync(nil)
		end
	end
end)