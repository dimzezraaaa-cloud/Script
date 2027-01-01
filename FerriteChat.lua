-- Ferrite AI Chat: satu script, tanpa ModuleScript.
-- Butuh executor dengan loadstring, game:HttpGetAsync, request/http_request.
-- Penyimpanan memakai writefile/readfile (folder workspace/FerriteAI/data.json).

local CONFIG = {
	DefaultProxyUrl = "https://roblox-ai-proxy.idawatikalianda.workers.dev",
	IconsUrl = "https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua",
	ToggleKey = Enum.KeyCode.RightShift,
	Folder = "FerriteAI",
	File = "data.json",
	DefaultMaxHistory = 20,
	MaxChats = 50,
	MaxStoredMessages = 200,
	RenderLimit = 60,
	Suggestions = {
		"Jelaskan cara kerja RemoteEvent",
		"Buatkan fungsi Luau untuk cooldown",
		"Apa beda task.wait dan wait?",
	},
}

local CODE_RULE = "Semua kode wajib ditulis di dalam blok kode berpagar tiga backtick "
	.. "dengan nama bahasanya, dan penjelasan ditulis di luar blok kode."

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Theme = {
	Bg = Color3.fromRGB(17, 18, 19),
	Surface = Color3.fromRGB(25, 26, 28),
	Raised = Color3.fromRGB(35, 36, 40),
	Border = Color3.fromRGB(48, 49, 54),
	Text = Color3.fromRGB(232, 229, 223),
	Muted = Color3.fromRGB(150, 148, 142),
	Accent = Color3.fromRGB(226, 108, 62),
	AccentHover = Color3.fromRGB(240, 126, 80),
	OnAccent = Color3.fromRGB(26, 15, 9),
	Danger = Color3.fromRGB(226, 104, 92),
	CodeBg = Color3.fromRGB(12, 12, 13),
	CodeText = Color3.fromRGB(214, 210, 200),
	InlineCode = Color3.fromRGB(242, 172, 124),
}

local Font = {
	Body = Enum.Font.Gotham,
	Medium = Enum.Font.GothamMedium,
	Bold = Enum.Font.GothamBold,
	Mono = Enum.Font.RobotoMono,
}

local IS_TOUCH = UserInputService.TouchEnabled
local TARGET = IS_TOUCH and 44 or 34
local HEADER_HEIGHT = 56
local INPUT_HEIGHT = 76

---------------------------------------------------------------------
-- Fungsi murni
---------------------------------------------------------------------

local function trim(text)
	return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function pick(value, expectedType, fallback)
	if type(value) == expectedType then
		return value
	end
	return fallback
end

local function toHex(color)
	return string.format(
		"#%02x%02x%02x",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

local function escapeRich(text)
	return (text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function renderInline(line)
	local out = escapeRich(line)
	local inlineHex = toHex(Theme.InlineCode)
	out = out:gsub("`([^`]+)`", function(code)
		return '<font color="' .. inlineHex .. '">' .. code .. "</font>"
	end)
	out = out:gsub("%*%*(.-)%*%*", "<b>%1</b>")
	return out
end

local function renderText(body)
	local lines = {}
	for line in (body .. "\n"):gmatch("(.-)\n") do
		local heading = line:match("^#+%s+(.*)$")
		local bullet = line:match("^%s*[%-%*]%s+(.*)$")
		if heading then
			table.insert(lines, "<b>" .. renderInline(heading) .. "</b>")
		elseif bullet then
			table.insert(lines, "•  " .. renderInline(bullet))
		else
			table.insert(lines, renderInline(line))
		end
	end
	return table.concat(lines, "\n")
end

local function parseBlocks(text)
	local blocks = {}
	local buffer = {}
	local inCode = false
	local language = ""

	local function flush()
		local body = table.concat(buffer, "\n")
		buffer = {}
		if inCode then
			body = body:gsub("%s+$", "")
			if body ~= "" then
				table.insert(blocks, { kind = "code", language = language, body = body })
			end
		else
			body = trim(body)
			if body ~= "" then
				table.insert(blocks, { kind = "text", body = body })
			end
		end
	end

	for line in (text .. "\n"):gmatch("(.-)\n") do
		local fence = line:match("^%s*```(.*)$")
		if fence then
			flush()
			inCode = not inCode
			language = inCode and trim(fence) or ""
		else
			table.insert(buffer, line)
		end
	end
	flush()
	return blocks
end

local function newId()
	return string.format("%x%x", os.time(), math.random(0, 0xfffff))
end

local function chatTitle(messages)
	for _, message in ipairs(messages) do
		if message.role == "user" then
			local flat = trim((message.content:gsub("%s+", " ")))
			if #flat > 34 then
				return flat:sub(1, 33) .. "…"
			end
			return flat ~= "" and flat or "Chat baru"
		end
	end
	return "Chat baru"
end

local function formatAgo(seconds)
	if seconds < 60 then
		return "baru saja"
	elseif seconds < 3600 then
		return math.floor(seconds / 60) .. " mnt lalu"
	elseif seconds < 86400 then
		return math.floor(seconds / 3600) .. " jam lalu"
	end
	return math.floor(seconds / 86400) .. " hari lalu"
end

local function recentMessages(messages, limit)
	local start = math.max(1, #messages - limit + 1)
	local slice = {}
	for index = start, #messages do
		local message = messages[index]
		if #slice > 0 or message.role == "user" then
			table.insert(slice, { role = message.role, content = message.content })
		end
	end
	return slice
end

local function defaultPrompts()
	return {
		{
			id = newId() .. "a",
			name = "Asisten umum",
			text = "Kamu asisten yang menjawab dalam bahasa Indonesia, singkat dan jelas.",
		},
		{
			id = newId() .. "b",
			name = "Ahli Luau",
			text = "Kamu ahli Roblox dan Luau. Jawab dalam bahasa Indonesia, beri contoh kode yang ringkas "
				.. "dan sebutkan API Roblox yang dipakai.",
		},
		{
			id = newId() .. "c",
			name = "Tutor sabar",
			text = "Kamu tutor yang menjelaskan langkah demi langkah dengan bahasa sederhana dan satu contoh singkat.",
		},
	}
end

local function makeChat()
	return { id = newId(), title = "Chat baru", messages = {}, updated = os.time() }
end

local function normalize(raw)
	local data = type(raw) == "table" and raw or {}
	local settings = type(data.settings) == "table" and data.settings or {}
	local db = {
		version = 1,
		settings = {
			proxyUrl = pick(settings.proxyUrl, "string", CONFIG.DefaultProxyUrl),
			proxyToken = pick(settings.proxyToken, "string", ""),
			maxHistory = math.clamp(math.floor(pick(settings.maxHistory, "number", CONFIG.DefaultMaxHistory)), 2, 100),
		},
		prompts = {},
		chats = {},
	}
	if db.settings.proxyUrl == "" then
		db.settings.proxyUrl = CONFIG.DefaultProxyUrl
	end

	for _, entry in ipairs(type(data.prompts) == "table" and data.prompts or {}) do
		if type(entry) == "table" and type(entry.name) == "string" and type(entry.text) == "string" then
			table.insert(db.prompts, { id = pick(entry.id, "string", newId()), name = entry.name, text = entry.text })
		end
	end
	if #db.prompts == 0 then
		db.prompts = defaultPrompts()
	end
	db.activePrompt = db.prompts[1].id
	for _, prompt in ipairs(db.prompts) do
		if prompt.id == data.activePrompt then
			db.activePrompt = prompt.id
		end
	end

	for _, entry in ipairs(type(data.chats) == "table" and data.chats or {}) do
		if type(entry) == "table" and type(entry.messages) == "table" then
			local chat = {
				id = pick(entry.id, "string", newId()),
				title = pick(entry.title, "string", "Chat baru"),
				updated = pick(entry.updated, "number", os.time()),
				messages = {},
			}
			for _, message in ipairs(entry.messages) do
				if
					type(message) == "table"
					and (message.role == "user" or message.role == "assistant")
					and type(message.content) == "string"
				then
					table.insert(chat.messages, { role = message.role, content = message.content })
				end
			end
			table.insert(db.chats, chat)
		end
	end
	if #db.chats == 0 then
		table.insert(db.chats, makeChat())
	end
	db.activeChat = db.chats[1].id
	for _, chat in ipairs(db.chats) do
		if chat.id == data.activeChat then
			db.activeChat = chat.id
		end
	end
	return db
end

---------------------------------------------------------------------
-- Penyimpanan (file JSON di workspace executor)
---------------------------------------------------------------------

local Storage = {}
local hasFiles = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function"
local DATA_PATH = CONFIG.Folder .. "/" .. CONFIG.File
local BACKUP_PATH = DATA_PATH .. ".bak"

function Storage.available()
	return hasFiles
end

function Storage.load()
	if not hasFiles then
		return nil
	end
	for _, path in ipairs({ DATA_PATH, BACKUP_PATH }) do
		local ok, raw = pcall(function()
			if isfile(path) then
				return readfile(path)
			end
			return nil
		end)
		if ok and type(raw) == "string" and raw ~= "" then
			local decodedOk, data = pcall(function()
				return HttpService:JSONDecode(raw)
			end)
			if decodedOk and type(data) == "table" then
				return data
			end
		end
	end
	return nil
end

function Storage.save(data)
	if not hasFiles then
		return false
	end
	local ok = pcall(function()
		if type(isfolder) == "function" and type(makefolder) == "function" and not isfolder(CONFIG.Folder) then
			makefolder(CONFIG.Folder)
		end
		local encoded = HttpService:JSONEncode(data)
		if isfile(DATA_PATH) then
			writefile(BACKUP_PATH, readfile(DATA_PATH))
		end
		writefile(DATA_PATH, encoded)
	end)
	return ok
end

function Storage.wipe()
	if not hasFiles or type(delfile) ~= "function" then
		return
	end
	for _, path in ipairs({ DATA_PATH, BACKUP_PATH }) do
		pcall(function()
			if isfile(path) then
				delfile(path)
			end
		end)
	end
end

local db = normalize(Storage.load())

local function findById(list, id)
	for index, item in ipairs(list) do
		if item.id == id then
			return item, index
		end
	end
	return nil, nil
end

local function activeChat()
	return findById(db.chats, db.activeChat) or db.chats[1]
end

local function activePrompt()
	return findById(db.prompts, db.activePrompt) or db.prompts[1]
end

local saveQueued = false
local function saveSoon()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(0.6, function()
		saveQueued = false
		Storage.save(db)
	end)
end

local function prepareForSave()
	table.sort(db.chats, function(a, b)
		return a.updated > b.updated
	end)
	while #db.chats > CONFIG.MaxChats do
		table.remove(db.chats)
	end
	for _, chat in ipairs(db.chats) do
		while #chat.messages > CONFIG.MaxStoredMessages do
			table.remove(chat.messages, 1)
		end
	end
end

---------------------------------------------------------------------
-- Ikon Lucide
---------------------------------------------------------------------

local Icons
do
	local ok, library = pcall(function()
		return loadstring(game:HttpGetAsync(CONFIG.IconsUrl))()
	end)
	if ok and type(library) == "table" then
		Icons = library
	end
end

local function applyIcon(image, name)
	if not Icons then
		return false
	end
	local ok, result = pcall(function()
		return Icons.Icon("lucide:" .. name)
	end)
	if not ok or result == nil then
		return false
	end

	local imageId, data
	if type(result) == "string" or type(result) == "number" then
		imageId = result
	elseif type(result) == "table" then
		imageId = result[1] or result.imageId or result.Image
		data = result[2] or result.data or result
	end
	if type(data) == "table" and data.Image then
		imageId = data.Image
	end
	if type(imageId) == "number" then
		imageId = "rbxassetid://" .. imageId
	end
	if type(imageId) ~= "string" or imageId == "" then
		return false
	end

	image.Image = imageId
	if type(data) == "table" then
		if data.ImageRectSize then
			image.ImageRectSize = data.ImageRectSize
		end
		if data.ImageRectOffset or data.ImageRectPosition then
			image.ImageRectOffset = data.ImageRectOffset or data.ImageRectPosition
		end
	end
	return true
end

---------------------------------------------------------------------
-- Helper UI
---------------------------------------------------------------------

local connections = {}

local function connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(connections, connection)
	return connection
end

local function create(className, props, children)
	local instance = Instance.new(className)
	local parent = nil
	for key, value in pairs(props or {}) do
		if key == "Parent" then
			parent = value
		else
			instance[key] = value
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = instance
	end
	instance.Parent = parent
	return instance
end

local function tween(instance, duration, goal, style, direction)
	local info = TweenInfo.new(duration, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out)
	local playing = TweenService:Create(instance, info, goal)
	playing:Play()
	return playing
end

local function corner(radius)
	return create("UICorner", { CornerRadius = UDim.new(0, radius) })
end

local function stroke(color, thickness)
	return create("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function padding(top, right, bottom, left)
	return create("UIPadding", {
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		PaddingLeft = UDim.new(0, left),
	})
end

local function isPress(input)
	return input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch
end

local function makePressable(button, baseColor, hoverColor)
	local scale = create("UIScale", { Parent = button })
	button.MouseEnter:Connect(function()
		tween(button, 0.12, { BackgroundColor3 = hoverColor })
	end)
	button.MouseLeave:Connect(function()
		tween(button, 0.12, { BackgroundColor3 = baseColor })
	end)
	button.InputBegan:Connect(function(input)
		if isPress(input) then
			tween(scale, 0.08, { Scale = 0.96 })
		end
	end)
	button.InputEnded:Connect(function(input)
		if isPress(input) then
			tween(scale, 0.16, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end)
end

local function makeIcon(parent, name, size, color, glyph)
	local image = create("ImageLabel", {
		Parent = parent,
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(size, size),
		ImageColor3 = color,
		ScaleType = Enum.ScaleType.Fit,
	})
	if not applyIcon(image, name) then
		create("TextLabel", {
			Parent = image,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Text = glyph or "•",
			Font = Font.Bold,
			TextSize = size,
			TextColor3 = color,
		})
	end
	return image
end

local function makeIconButton(parent, name, glyph, order)
	local button = create("TextButton", {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.fromOffset(TARGET, TARGET),
		BackgroundColor3 = Theme.Surface,
		AutoButtonColor = false,
		Text = "",
	}, { corner(8) })
	local icon = makeIcon(button, name, 18, Theme.Muted, glyph)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	makePressable(button, Theme.Surface, Theme.Raised)

	local function restColor()
		return button:GetAttribute("Active") and Theme.Accent or Theme.Muted
	end
	button.MouseEnter:Connect(function()
		tween(icon, 0.12, { ImageColor3 = Theme.Text })
	end)
	button.MouseLeave:Connect(function()
		tween(icon, 0.12, { ImageColor3 = restColor() })
	end)
	return button, icon, restColor
end

local function label(parent, text, props)
	local all = {
		Parent = parent,
		BackgroundTransparency = 1,
		Text = text,
		Font = Font.Body,
		TextSize = 14,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.new(1, 0, 0, 18),
	}
	for key, value in pairs(props or {}) do
		all[key] = value
	end
	return create("TextLabel", all)
end

local function sectionLabel(parent, text, order)
	return label(parent, text, {
		LayoutOrder = order,
		Font = Font.Mono,
		TextSize = 11,
		TextColor3 = Theme.Accent,
		Size = UDim2.new(1, 0, 0, 16),
	})
end

local function textField(parent, order, options)
	local multi = options.multiline == true
	local frame = create("Frame", {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, options.height or 42),
		BackgroundColor3 = Theme.Raised,
	}, { corner(8) })
	local frameStroke = stroke(Theme.Border, 1)
	frameStroke.Parent = frame
	local box = create("TextBox", {
		Parent = frame,
		Position = multi and UDim2.fromOffset(10, 8) or UDim2.fromOffset(10, 0),
		Size = multi and UDim2.new(1, -20, 1, -16) or UDim2.new(1, -20, 1, 0),
		BackgroundTransparency = 1,
		Text = options.text or "",
		PlaceholderText = options.placeholder or "",
		PlaceholderColor3 = Theme.Muted,
		TextColor3 = Theme.Text,
		Font = options.mono and Font.Mono or Font.Body,
		TextSize = options.mono and 13 or 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = multi and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center,
		TextWrapped = multi,
		MultiLine = multi,
		ClearTextOnFocus = false,
		ClipsDescendants = true,
	})
	box.Focused:Connect(function()
		tween(frameStroke, 0.15, { Color = Theme.Accent })
	end)
	box.FocusLost:Connect(function()
		tween(frameStroke, 0.15, { Color = Theme.Border })
	end)
	return box, frame
end

local function actionButton(parent, order, text, kind)
	local isPrimary = kind == "primary"
	local base = isPrimary and Theme.Accent or (kind == "danger" and Theme.Surface or Theme.Raised)
	local hover = isPrimary and Theme.AccentHover or Theme.Border
	local textColor = isPrimary and Theme.OnAccent or (kind == "danger" and Theme.Danger or Theme.Text)
	local button = create("TextButton", {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.fromOffset(0, TARGET),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = base,
		AutoButtonColor = false,
		Text = text,
		Font = Font.Medium,
		TextSize = 14,
		TextColor3 = textColor,
	}, { corner(8), padding(0, 16, 0, 16) })
	if not isPrimary then
		local outline = stroke(kind == "danger" and Theme.Danger or Theme.Border, 1)
		outline.Parent = button
	end
	makePressable(button, base, hover)
	return button
end

local function buttonRow(parent, order)
	return create("Frame", {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Wraps = true,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
end

local function clearPage(page)
	for _, child in ipairs(page:GetChildren()) do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end
end

local function copyToClipboard(text)
	local setter = setclipboard or toclipboard or set_clipboard or (Clipboard and Clipboard.set)
	if not setter then
		return false
	end
	return (pcall(setter, text))
end

local httpRequest = request or http_request or (syn and syn.request) or (http and http.request)

local function buildSystemPrompt()
	local prompt = trim(activePrompt().text)
	if prompt == "" then
		return CODE_RULE
	end
	return prompt .. "\n\n" .. CODE_RULE
end

local function askProxy(messages)
	if not httpRequest then
		return nil, "Executor ini tidak punya fungsi request."
	end
	local headers = { ["Content-Type"] = "application/json" }
	if db.settings.proxyToken ~= "" then
		headers["x-proxy-token"] = db.settings.proxyToken
	end
	local ok, response = pcall(httpRequest, {
		Url = db.settings.proxyUrl,
		Method = "POST",
		Headers = headers,
		Body = HttpService:JSONEncode({ system = buildSystemPrompt(), messages = messages }),
	})
	if not ok then
		return nil, "Permintaan gagal: " .. tostring(response)
	end
	local decodedOk, data = pcall(function()
		return HttpService:JSONDecode(response.Body or "")
	end)
	if not decodedOk or type(data) ~= "table" then
		return nil, "Balasan server tidak bisa dibaca (HTTP " .. tostring(response.StatusCode) .. ")."
	end
	if data.error then
		return nil, tostring(data.error)
	end
	if type(data.reply) ~= "string" or data.reply == "" then
		return nil, "Model mengirim balasan kosong."
	end
	return data.reply
end

---------------------------------------------------------------------
-- Jendela
---------------------------------------------------------------------

local function resolveParent()
	local okHui, hui = pcall(function()
		return gethui and gethui()
	end)
	if okHui and hui then
		return hui
	end
	local okCore, core = pcall(function()
		return game:GetService("CoreGui")
	end)
	if okCore and core then
		return core
	end
	return Players.LocalPlayer:WaitForChild("PlayerGui")
end

local screenGui = create("ScreenGui", {
	Name = "FerriteChat",
	ResetOnSpawn = false,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 100,
})
pcall(function()
	screenGui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
end)
pcall(function()
	if syn and syn.protect_gui then
		syn.protect_gui(screenGui)
	end
end)

do
	local parent = resolveParent()
	local old = parent:FindFirstChild("FerriteChat")
	if old then
		old:Destroy()
	end
	local ok = pcall(function()
		screenGui.Parent = parent
	end)
	if not ok then
		screenGui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	end
end

local window = create("Frame", {
	Name = "Window",
	Parent = screenGui,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromScale(0.92, 0.8),
	BackgroundColor3 = Theme.Bg,
	ClipsDescendants = true,
}, {
	corner(12),
	stroke(Theme.Border, 1),
	create("UISizeConstraint", { MinSize = Vector2.new(280, 320), MaxSize = Vector2.new(460, 620) }),
})
local windowScale = create("UIScale", { Parent = window })

local header = create("Frame", {
	Name = "Header",
	Parent = window,
	Size = UDim2.new(1, 0, 0, HEADER_HEIGHT),
	BackgroundColor3 = Theme.Surface,
	BorderSizePixel = 0,
})
create("Frame", {
	Parent = header,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Theme.Border,
	BorderSizePixel = 0,
})

local brand = create("Frame", {
	Parent = header,
	BackgroundTransparency = 1,
	Position = UDim2.fromOffset(14, 0),
	Size = UDim2.new(1, -(TARGET * 4 + 40), 1, 0),
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
	}),
})
local brandIcon = makeIcon(brand, "bot", 22, Theme.Accent, "F")
brandIcon.LayoutOrder = 1
local brandText = create("Frame", {
	Parent = brand,
	LayoutOrder = 2,
	BackgroundTransparency = 1,
	Size = UDim2.new(1, -32, 0, 34),
}, {
	create("UIListLayout", { Padding = UDim.new(0, 1), VerticalAlignment = Enum.VerticalAlignment.Center }),
})
label(brandText, "Ferrite AI", {
	LayoutOrder = 1,
	Font = Font.Bold,
	TextSize = 15,
})
local statusLabel = label(brandText, "", {
	LayoutOrder = 2,
	Font = Font.Mono,
	TextSize = 11,
	TextColor3 = Theme.Muted,
	Size = UDim2.new(1, 0, 0, 14),
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local actions = create("Frame", {
	Parent = header,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(TARGET * 4 + 12, TARGET),
	BackgroundTransparency = 1,
}, {
	create("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 4),
	}),
})
local historyButton, historyIcon, historyRest = makeIconButton(actions, "history", "≡", 1)
local settingsButton, settingsIcon, settingsRest = makeIconButton(actions, "settings", "⚙", 2)
local minimizeButton = makeIconButton(actions, "minus", "–", 3)
local closeButton = makeIconButton(actions, "x", "×", 4)

---------------------------------------------------------------------
-- Area chat
---------------------------------------------------------------------

local messageList = create("ScrollingFrame", {
	Name = "Messages",
	Parent = window,
	Position = UDim2.fromOffset(0, HEADER_HEIGHT),
	Size = UDim2.new(1, 0, 1, -(HEADER_HEIGHT + INPUT_HEIGHT)),
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	ScrollBarThickness = 3,
	ScrollBarImageColor3 = Theme.Border,
	AutomaticCanvasSize = Enum.AutomaticSize.Y,
	CanvasSize = UDim2.new(),
	ScrollingDirection = Enum.ScrollingDirection.Y,
}, {
	create("UIListLayout", { Padding = UDim.new(0, 16), SortOrder = Enum.SortOrder.LayoutOrder }),
	padding(16, 14, 16, 14),
})

local function scrollToBottom()
	task.delay(0.06, function()
		if messageList.Parent then
			messageList.CanvasPosition = Vector2.new(0, math.max(0, messageList.AbsoluteCanvasSize.Y))
		end
	end)
end

local inputBar = create("Frame", {
	Name = "InputBar",
	Parent = window,
	AnchorPoint = Vector2.new(0, 1),
	Position = UDim2.fromScale(0, 1),
	Size = UDim2.new(1, 0, 0, INPUT_HEIGHT),
	BackgroundColor3 = Theme.Surface,
	BorderSizePixel = 0,
})
create("Frame", {
	Parent = inputBar,
	Size = UDim2.new(1, 0, 0, 1),
	BackgroundColor3 = Theme.Border,
	BorderSizePixel = 0,
})
local inputBox = create("Frame", {
	Parent = inputBar,
	Position = UDim2.fromOffset(12, 14),
	Size = UDim2.new(1, -24, 1, -28),
	BackgroundColor3 = Theme.Raised,
}, { corner(10) })
local inputStroke = stroke(Theme.Border, 1)
inputStroke.Parent = inputBox

local sendSize = math.max(TARGET, 40)
local input = create("TextBox", {
	Parent = inputBox,
	Position = UDim2.fromOffset(12, 0),
	Size = UDim2.new(1, -(sendSize + 20), 1, 0),
	BackgroundTransparency = 1,
	Text = "",
	PlaceholderText = "Tulis pesan...",
	PlaceholderColor3 = Theme.Muted,
	TextColor3 = Theme.Text,
	Font = Font.Body,
	TextSize = 15,
	TextXAlignment = Enum.TextXAlignment.Left,
	ClearTextOnFocus = false,
	MultiLine = false,
	ClipsDescendants = true,
})
local sendButton = create("TextButton", {
	Parent = inputBox,
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -5, 0.5, 0),
	Size = UDim2.fromOffset(sendSize - 6, sendSize - 6),
	BackgroundColor3 = Theme.Accent,
	AutoButtonColor = false,
	Text = "",
}, { corner(8) })
local sendIcon = makeIcon(sendButton, "arrow-up", 18, Theme.OnAccent, "↑")
sendIcon.AnchorPoint = Vector2.new(0.5, 0.5)
sendIcon.Position = UDim2.fromScale(0.5, 0.5)

input.Focused:Connect(function()
	tween(inputStroke, 0.15, { Color = Theme.Accent })
end)
input.FocusLost:Connect(function()
	tween(inputStroke, 0.15, { Color = Theme.Border })
end)

local launcher = create("TextButton", {
	Name = "Launcher",
	Parent = screenGui,
	AnchorPoint = Vector2.new(0, 0.5),
	Position = UDim2.new(0, 12, 0.5, 0),
	Size = UDim2.fromOffset(52, 52),
	BackgroundColor3 = Theme.Accent,
	AutoButtonColor = false,
	Text = "",
	Visible = false,
}, { corner(26) })
local launcherIcon = makeIcon(launcher, "message-square", 22, Theme.OnAccent, "F")
launcherIcon.AnchorPoint = Vector2.new(0.5, 0.5)
launcherIcon.Position = UDim2.fromScale(0.5, 0.5)
makePressable(launcher, Theme.Accent, Theme.AccentHover)

---------------------------------------------------------------------
-- Komponen pesan
---------------------------------------------------------------------

local messageOrder = 0
local function nextOrder()
	messageOrder += 1
	return messageOrder
end

local function addUserMessage(text)
	local row = create("Frame", {
		Parent = messageList,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	create("TextLabel", {
		Parent = row,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		AutomaticSize = Enum.AutomaticSize.XY,
		Size = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Theme.Raised,
		Text = text,
		TextWrapped = true,
		Font = Font.Body,
		TextSize = 15,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, {
		corner(10),
		padding(9, 12, 9, 12),
		create("UISizeConstraint", { MaxSize = Vector2.new(320, math.huge) }),
	})
	scrollToBottom()
	return row
end

local function addTextSegment(parent, order, body)
	label(parent, renderText(body), {
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		RichText = true,
		TextWrapped = true,
		TextSize = 15,
		LineHeight = 1.25,
		TextYAlignment = Enum.TextYAlignment.Top,
	})
end

local function addCodeBlock(parent, order, language, body)
	local block = create("Frame", {
		Parent = parent,
		LayoutOrder = order,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.CodeBg,
		ClipsDescendants = true,
	}, {
		corner(8),
		stroke(Theme.Border, 1),
		create("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	local top = create("Frame", {
		Parent = block,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 32),
		BackgroundColor3 = Theme.Surface,
		BorderSizePixel = 0,
	})
	label(top, language ~= "" and string.lower(language) or "kode", {
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		Font = Font.Mono,
		TextSize = 11,
		TextColor3 = Theme.Muted,
	})

	local copyButton = create("TextButton", {
		Parent = top,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.Surface,
		AutoButtonColor = false,
		Text = "",
	}, {
		corner(6),
		padding(0, 8, 0, 8),
		create("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
		}),
	})
	local copyIcon = makeIcon(copyButton, "copy", 14, Theme.Muted, "⧉")
	copyIcon.LayoutOrder = 1
	local copyLabel = label(copyButton, "Salin", {
		LayoutOrder = 2,
		Size = UDim2.fromOffset(0, 24),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = Font.Medium,
		TextSize = 12,
		TextColor3 = Theme.Muted,
	})
	makePressable(copyButton, Theme.Surface, Theme.Raised)

	copyButton.Activated:Connect(function()
		local copied = copyToClipboard(body)
		copyLabel.Text = copied and "Disalin" or "Gagal"
		copyLabel.TextColor3 = copied and Theme.Accent or Theme.Danger
		applyIcon(copyIcon, copied and "check" or "x")
		copyIcon.ImageColor3 = copied and Theme.Accent or Theme.Danger
		task.delay(1.6, function()
			if copyButton.Parent then
				copyLabel.Text = "Salin"
				copyLabel.TextColor3 = Theme.Muted
				applyIcon(copyIcon, "copy")
				copyIcon.ImageColor3 = Theme.Muted
			end
		end)
	end)

	create("Frame", {
		Parent = block,
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Border,
		BorderSizePixel = 0,
	})
	create("TextLabel", {
		Parent = block,
		LayoutOrder = 3,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		Text = body,
		TextWrapped = true,
		Font = Font.Mono,
		TextSize = 13,
		LineHeight = 1.2,
		TextColor3 = Theme.CodeText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
	}, { padding(10, 12, 10, 12) })
end

local function addAiTurn()
	local turn = create("Frame", {
		Parent = messageList,
		LayoutOrder = nextOrder(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	create("Frame", {
		Parent = turn,
		Size = UDim2.new(0, 2, 1, 0),
		BackgroundColor3 = Theme.Accent,
		BorderSizePixel = 0,
	}, { corner(1) })
	local content = create("Frame", {
		Parent = turn,
		Position = UDim2.fromOffset(14, 0),
		Size = UDim2.new(1, -14, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
	label(content, "FERRITE", {
		LayoutOrder = 0,
		Size = UDim2.new(1, 0, 0, 14),
		Font = Font.Mono,
		TextSize = 11,
		TextColor3 = Theme.Accent,
	})
	local body = create("Frame", {
		Parent = content,
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	local api = {}
	local thinking = false

	function api.startThinking()
		thinking = true
		local thinkingLabel = label(body, "berpikir", {
			Size = UDim2.new(1, 0, 0, 20),
			Font = Font.Mono,
			TextSize = 13,
			TextColor3 = Theme.Muted,
		})
		task.spawn(function()
			local frame = 0
			while thinking and thinkingLabel.Parent do
				thinkingLabel.Text = "berpikir" .. string.rep(".", frame % 4)
				frame += 1
				task.wait(0.35)
			end
			thinkingLabel:Destroy()
		end)
	end

	function api.stopThinking()
		thinking = false
	end

	function api.setContent(text)
		local order = 0
		for _, block in ipairs(parseBlocks(text)) do
			order += 1
			if block.kind == "code" then
				addCodeBlock(body, order, block.language, block.body)
			else
				addTextSegment(body, order, block.body)
			end
		end
		scrollToBottom()
	end

	function api.setError(message, onRetry)
		label(body, message, {
			LayoutOrder = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextColor3 = Theme.Danger,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
		local retry = actionButton(body, 2, "Coba lagi", "secondary")
		retry.Size = UDim2.fromOffset(0, TARGET - 4)
		retry.Activated:Connect(onRetry)
		scrollToBottom()
	end

	function api.destroy()
		thinking = false
		turn:Destroy()
	end

	return api
end

local emptyState = create("Frame", {
	Name = "EmptyState",
	Parent = window,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.new(0.5, 0, 0.5, -10),
	Size = UDim2.new(1, -40, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	BackgroundTransparency = 1,
}, {
	create("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
})
label(emptyState, "Tanya apa saja.", {
	LayoutOrder = 1,
	Size = UDim2.new(1, 0, 0, 30),
	Font = Font.Bold,
	TextSize = 24,
})
label(emptyState, "Kode tampil di kotak terpisah dengan tombol salin.", {
	LayoutOrder = 2,
	Size = UDim2.new(1, 0, 0, 0),
	AutomaticSize = Enum.AutomaticSize.Y,
	TextWrapped = true,
	TextColor3 = Theme.Muted,
})
create("Frame", {
	Parent = emptyState,
	LayoutOrder = 3,
	Size = UDim2.new(1, 0, 0, 6),
	BackgroundTransparency = 1,
})
local chips = {}
for index, suggestion in ipairs(CONFIG.Suggestions) do
	local chip = create("TextButton", {
		Parent = emptyState,
		LayoutOrder = 3 + index,
		Size = UDim2.new(1, 0, 0, TARGET + 4),
		BackgroundColor3 = Theme.Surface,
		AutoButtonColor = false,
		Text = suggestion,
		Font = Font.Medium,
		TextSize = 14,
		TextColor3 = Theme.Text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, { corner(8), padding(0, 12, 0, 12), stroke(Theme.Border, 1) })
	makePressable(chip, Theme.Surface, Theme.Raised)
	chips[index] = chip
end

---------------------------------------------------------------------
-- Status dan render chat
---------------------------------------------------------------------

local busy = false
local statusToken = 0

local function refreshStatus()
	if busy then
		statusLabel.Text = "menunggu jawaban"
		statusLabel.TextColor3 = Theme.Accent
	else
		statusLabel.Text = Storage.available() and "tersimpan otomatis" or "tanpa penyimpanan"
		statusLabel.TextColor3 = Theme.Muted
	end
end

local function flashStatus(text, color)
	statusToken += 1
	local mine = statusToken
	statusLabel.Text = text
	statusLabel.TextColor3 = color or Theme.Accent
	task.delay(1.8, function()
		if mine == statusToken then
			refreshStatus()
		end
	end)
end

local function renderChat()
	for _, child in ipairs(messageList:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	messageOrder = 0
	local chat = activeChat()
	emptyState.Visible = #chat.messages == 0
	local first = math.max(1, #chat.messages - CONFIG.RenderLimit + 1)
	for index = first, #chat.messages do
		local message = chat.messages[index]
		if message.role == "user" then
			addUserMessage(message.content)
		else
			addAiTurn().setContent(message.content)
		end
	end
	scrollToBottom()
end

---------------------------------------------------------------------
-- Panel riwayat dan pengaturan
---------------------------------------------------------------------

local function makePage(name)
	return create("ScrollingFrame", {
		Name = name,
		Parent = window,
		Position = UDim2.fromOffset(0, HEADER_HEIGHT),
		Size = UDim2.new(1, 0, 1, -HEADER_HEIGHT),
		BackgroundColor3 = Theme.Bg,
		BorderSizePixel = 0,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Border,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		ZIndex = 10,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }),
		padding(16, 14, 24, 14),
	})
end

local historyPage = makePage("HistoryPage")
local settingsPage = makePage("SettingsPage")
local activePanel = nil

local refreshHistory
local refreshSettings

local function setPanel(name)
	if name == activePanel then
		name = nil
	end
	activePanel = name
	historyPage.Visible = name == "history"
	settingsPage.Visible = name == "settings"
	historyButton:SetAttribute("Active", name == "history")
	settingsButton:SetAttribute("Active", name == "settings")
	historyIcon.ImageColor3 = historyRest()
	settingsIcon.ImageColor3 = settingsRest()
	if name == "history" then
		refreshHistory()
	elseif name == "settings" then
		refreshSettings()
	end
end

local function openChat(id)
	if busy then
		flashStatus("tunggu jawaban selesai")
		return
	end
	if db.activeChat ~= id then
		db.activeChat = id
		renderChat()
		saveSoon()
	end
	setPanel(nil)
end

local function newChat()
	if busy then
		flashStatus("tunggu jawaban selesai")
		return
	end
	local current = activeChat()
	if #current.messages == 0 then
		setPanel(nil)
		return
	end
	local chat = makeChat()
	table.insert(db.chats, 1, chat)
	db.activeChat = chat.id
	prepareForSave()
	renderChat()
	saveSoon()
	setPanel(nil)
end

local function deleteChat(id)
	if busy and id == db.activeChat then
		flashStatus("tunggu jawaban selesai")
		return
	end
	local _, index = findById(db.chats, id)
	if not index then
		return
	end
	table.remove(db.chats, index)
	if #db.chats == 0 then
		table.insert(db.chats, makeChat())
	end
	if id == db.activeChat then
		db.activeChat = db.chats[1].id
		renderChat()
	end
	saveSoon()
	refreshHistory()
end

refreshHistory = function()
	clearPage(historyPage)
	label(historyPage, "Riwayat chat", { LayoutOrder = 1, Font = Font.Bold, TextSize = 20, Size = UDim2.new(1, 0, 0, 26) })
	local row = buttonRow(historyPage, 2)
	local newButton = actionButton(row, 1, "+  Chat baru", "primary")
	newButton.Activated:Connect(newChat)

	local sorted = {}
	for _, chat in ipairs(db.chats) do
		table.insert(sorted, chat)
	end
	table.sort(sorted, function(a, b)
		return a.updated > b.updated
	end)

	for index, chat in ipairs(sorted) do
		local isActive = chat.id == db.activeChat
		local item = create("TextButton", {
			Parent = historyPage,
			LayoutOrder = 2 + index,
			Size = UDim2.new(1, 0, 0, TARGET + 20),
			BackgroundColor3 = Theme.Surface,
			AutoButtonColor = false,
			Text = "",
		}, { corner(8), stroke(isActive and Theme.Accent or Theme.Border, 1) })
		makePressable(item, Theme.Surface, Theme.Raised)
		label(item, chat.title, {
			Position = UDim2.fromOffset(12, 9),
			Size = UDim2.new(1, -(TARGET + 28), 0, 20),
			Font = Font.Medium,
			TextSize = 14,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		label(item, string.format("%d pesan · %s", #chat.messages, formatAgo(os.time() - chat.updated)), {
			Position = UDim2.fromOffset(12, 30),
			Size = UDim2.new(1, -(TARGET + 28), 0, 16),
			Font = Font.Mono,
			TextSize = 11,
			TextColor3 = Theme.Muted,
		})
		item.Activated:Connect(function()
			openChat(chat.id)
		end)

		local remove = create("TextButton", {
			Parent = item,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -8, 0.5, 0),
			Size = UDim2.fromOffset(TARGET, TARGET),
			BackgroundColor3 = Theme.Surface,
			AutoButtonColor = false,
			Text = "",
		}, { corner(8) })
		local removeIcon = makeIcon(remove, "trash-2", 16, Theme.Muted, "×")
		removeIcon.AnchorPoint = Vector2.new(0.5, 0.5)
		removeIcon.Position = UDim2.fromScale(0.5, 0.5)
		makePressable(remove, Theme.Surface, Theme.Raised)
		local pending = false
		remove.Activated:Connect(function()
			if not pending then
				pending = true
				removeIcon.ImageColor3 = Theme.Danger
				flashStatus("tekan lagi untuk hapus", Theme.Danger)
				task.delay(2, function()
					pending = false
					if removeIcon.Parent then
						removeIcon.ImageColor3 = Theme.Muted
					end
				end)
			else
				deleteChat(chat.id)
			end
		end)
	end
end

-- Pengaturan
local editingId = nil
local nameField, promptField, proxyField, tokenField, historyField
local presetList

local function loadEditor(id)
	local preset = findById(db.prompts, id) or db.prompts[1]
	editingId = preset.id
	nameField.Text = preset.name
	promptField.Text = preset.text
end

local function refreshPresets()
	clearPage(presetList)
	for index, preset in ipairs(db.prompts) do
		local isActive = preset.id == db.activePrompt
		local isEditing = preset.id == editingId
		local item = create("TextButton", {
			Parent = presetList,
			LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, TARGET + 6),
			BackgroundColor3 = isEditing and Theme.Raised or Theme.Surface,
			AutoButtonColor = false,
			Text = "",
		}, { corner(8), stroke(isActive and Theme.Accent or Theme.Border, 1) })
		makePressable(item, isEditing and Theme.Raised or Theme.Surface, Theme.Raised)
		label(item, preset.name, {
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.new(1, -90, 1, 0),
			Font = Font.Medium,
			TextTruncate = Enum.TextTruncate.AtEnd,
		})
		if isActive then
			label(item, "AKTIF", {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(60, 16),
				Font = Font.Mono,
				TextSize = 11,
				TextColor3 = Theme.Accent,
				TextXAlignment = Enum.TextXAlignment.Right,
			})
		end
		item.Activated:Connect(function()
			db.activePrompt = preset.id
			loadEditor(preset.id)
			refreshPresets()
			saveSoon()
			flashStatus("prompt aktif: " .. preset.name)
		end)
	end
end

local function buildSettings()
	local order = 1
	local function nextItem()
		order += 1
		return order
	end

	label(settingsPage, "Pengaturan", { LayoutOrder = 1, Font = Font.Bold, TextSize = 20, Size = UDim2.new(1, 0, 0, 26) })

	sectionLabel(settingsPage, "SYSTEM PROMPT", nextItem())
	presetList = create("Frame", {
		Parent = settingsPage,
		LayoutOrder = nextItem(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	}, {
		create("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }),
	})

	label(settingsPage, "Nama preset", { LayoutOrder = nextItem(), TextColor3 = Theme.Muted, TextSize = 13 })
	nameField = textField(settingsPage, nextItem(), { placeholder = "Contoh: Ahli Luau" })
	label(settingsPage, "Isi prompt", { LayoutOrder = nextItem(), TextColor3 = Theme.Muted, TextSize = 13 })
	promptField = textField(settingsPage, nextItem(), {
		multiline = true,
		height = 150,
		placeholder = "Tulis peran dan gaya jawaban AI...",
	})

	local promptRow = buttonRow(settingsPage, nextItem())
	local saveButton = actionButton(promptRow, 1, "Simpan", "primary")
	local newButton = actionButton(promptRow, 2, "Preset baru", "secondary")
	local deleteButton = actionButton(promptRow, 3, "Hapus", "danger")
	label(settingsPage, "Aturan blok kode ditambahkan otomatis di belakang prompt supaya kotak kode tetap muncul.", {
		LayoutOrder = nextItem(),
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true,
		TextSize = 12,
		TextColor3 = Theme.Muted,
		TextYAlignment = Enum.TextYAlignment.Top,
	})

	saveButton.Activated:Connect(function()
		local preset = findById(db.prompts, editingId)
		if not preset then
			return
		end
		local name = trim(nameField.Text)
		preset.name = name ~= "" and name or "Tanpa nama"
		preset.text = promptField.Text
		nameField.Text = preset.name
		refreshPresets()
		saveSoon()
		flashStatus("preset tersimpan")
	end)
	newButton.Activated:Connect(function()
		local preset = { id = newId(), name = "Preset baru", text = "" }
		table.insert(db.prompts, preset)
		db.activePrompt = preset.id
		loadEditor(preset.id)
		refreshPresets()
		saveSoon()
		flashStatus("preset baru dibuat")
	end)
	local deletePending = false
	deleteButton.Activated:Connect(function()
		if #db.prompts <= 1 then
			flashStatus("minimal satu preset", Theme.Danger)
			return
		end
		if not deletePending then
			deletePending = true
			deleteButton.Text = "Yakin?"
			task.delay(2, function()
				deletePending = false
				if deleteButton.Parent then
					deleteButton.Text = "Hapus"
				end
			end)
			return
		end
		deletePending = false
		deleteButton.Text = "Hapus"
		local _, index = findById(db.prompts, editingId)
		if index then
			table.remove(db.prompts, index)
		end
		db.activePrompt = db.prompts[1].id
		loadEditor(db.activePrompt)
		refreshPresets()
		saveSoon()
		flashStatus("preset dihapus")
	end)

	sectionLabel(settingsPage, "KONEKSI", nextItem())
	label(settingsPage, "URL proxy", { LayoutOrder = nextItem(), TextColor3 = Theme.Muted, TextSize = 13 })
	proxyField = textField(settingsPage, nextItem(), { mono = true, placeholder = "https://..." })
	label(settingsPage, "Token proxy (kosongkan kalau tidak dipakai)", {
		LayoutOrder = nextItem(),
		TextColor3 = Theme.Muted,
		TextSize = 13,
	})
	tokenField = textField(settingsPage, nextItem(), { mono = true })
	label(settingsPage, "Jumlah pesan yang dikirim sebagai konteks", {
		LayoutOrder = nextItem(),
		TextColor3 = Theme.Muted,
		TextSize = 13,
	})
	historyField = textField(settingsPage, nextItem(), { mono = true })
	local connectionRow = buttonRow(settingsPage, nextItem())
	local saveConnection = actionButton(connectionRow, 1, "Simpan koneksi", "primary")
	saveConnection.Activated:Connect(function()
		local url = trim(proxyField.Text)
		if not url:match("^https?://") then
			flashStatus("URL harus diawali http(s)://", Theme.Danger)
			return
		end
		local count = tonumber(historyField.Text)
		if not count then
			flashStatus("jumlah pesan harus angka", Theme.Danger)
			return
		end
		db.settings.proxyUrl = url
		db.settings.proxyToken = trim(tokenField.Text)
		db.settings.maxHistory = math.clamp(math.floor(count), 2, 100)
		historyField.Text = tostring(db.settings.maxHistory)
		saveSoon()
		flashStatus("koneksi tersimpan")
	end)

	sectionLabel(settingsPage, "DATA", nextItem())
	label(
		settingsPage,
		Storage.available() and ("Disimpan otomatis di workspace/" .. DATA_PATH)
			or "Executor ini tidak punya writefile/readfile, jadi data hilang saat script ditutup.",
		{
			LayoutOrder = nextItem(),
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			TextWrapped = true,
			TextSize = 12,
			TextColor3 = Theme.Muted,
			TextYAlignment = Enum.TextYAlignment.Top,
		}
	)
	local dataRow = buttonRow(settingsPage, nextItem())
	local wipeButton = actionButton(dataRow, 1, "Hapus semua data", "danger")
	local wipePending = false
	wipeButton.Activated:Connect(function()
		if busy then
			flashStatus("tunggu jawaban selesai")
			return
		end
		if not wipePending then
			wipePending = true
			wipeButton.Text = "Tekan lagi untuk hapus"
			task.delay(2.5, function()
				wipePending = false
				if wipeButton.Parent then
					wipeButton.Text = "Hapus semua data"
				end
			end)
			return
		end
		wipePending = false
		wipeButton.Text = "Hapus semua data"
		Storage.wipe()
		db = normalize(nil)
		renderChat()
		refreshSettings()
		flashStatus("semua data dihapus")
	end)
end

refreshSettings = function()
	loadEditor(db.activePrompt)
	refreshPresets()
	proxyField.Text = db.settings.proxyUrl
	tokenField.Text = db.settings.proxyToken
	historyField.Text = tostring(db.settings.maxHistory)
end

buildSettings()

---------------------------------------------------------------------
-- Alur kirim
---------------------------------------------------------------------

local function setBusy(value)
	busy = value
	refreshStatus()
	tween(sendButton, 0.15, { BackgroundColor3 = value and Theme.Border or Theme.Accent })
	sendIcon.ImageColor3 = value and Theme.Muted or Theme.OnAccent
end

local send

send = function(rawText)
	local text = trim(rawText)
	if text == "" or busy then
		return
	end
	setBusy(true)
	emptyState.Visible = false

	local chat = activeChat()
	local userRow = addUserMessage(text)
	table.insert(chat.messages, { role = "user", content = text })
	chat.updated = os.time()
	if #chat.messages == 1 then
		chat.title = chatTitle(chat.messages)
	end
	saveSoon()

	local turn = addAiTurn()
	turn.startThinking()

	task.spawn(function()
		local context = recentMessages(chat.messages, db.settings.maxHistory)
		local reply, errorMessage = askProxy(context)
		turn.stopThinking()
		if reply then
			table.insert(chat.messages, { role = "assistant", content = reply })
			chat.updated = os.time()
			prepareForSave()
			turn.setContent(reply)
			saveSoon()
			setBusy(false)
		else
			table.remove(chat.messages)
			if #chat.messages == 0 then
				chat.title = "Chat baru"
			end
			saveSoon()
			turn.setError(errorMessage, function()
				turn.destroy()
				userRow:Destroy()
				setBusy(false)
				send(text)
			end)
			setBusy(false)
		end
	end)
end

local function submitInput()
	local text = input.Text
	if trim(text) == "" or busy then
		return
	end
	input.Text = ""
	send(text)
end

connect(sendButton.Activated, submitInput)
connect(input.FocusLost, function(enterPressed)
	if enterPressed then
		submitInput()
		if not IS_TOUCH then
			task.defer(function()
				input:CaptureFocus()
			end)
		end
	end
end)
for index, chip in ipairs(chips) do
	connect(chip.Activated, function()
		send(CONFIG.Suggestions[index])
	end)
end

connect(historyButton.Activated, function()
	setPanel("history")
end)
connect(settingsButton.Activated, function()
	setPanel("settings")
end)

---------------------------------------------------------------------
-- Buka, tutup, geser
---------------------------------------------------------------------

local function openWindow()
	launcher.Visible = false
	window.Visible = true
	windowScale.Scale = 0.94
	tween(windowScale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
end

local function minimizeWindow()
	local closing = tween(windowScale, 0.16, { Scale = 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	closing.Completed:Once(function()
		window.Visible = false
		launcher.Visible = true
	end)
end

local function destroyAll()
	prepareForSave()
	Storage.save(db)
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	screenGui:Destroy()
end

connect(minimizeButton.Activated, minimizeWindow)
connect(launcher.Activated, openWindow)
connect(closeButton.Activated, destroyAll)
connect(UserInputService.InputBegan, function(inputObject, processed)
	if processed or inputObject.KeyCode ~= CONFIG.ToggleKey then
		return
	end
	if window.Visible then
		minimizeWindow()
	else
		openWindow()
	end
end)

local dragging = false
local dragStart
local startPosition
connect(header.InputBegan, function(inputObject)
	if isPress(inputObject) then
		dragging = true
		dragStart = inputObject.Position
		startPosition = window.Position
		local changed
		changed = inputObject.Changed:Connect(function()
			if inputObject.UserInputState == Enum.UserInputState.End then
				dragging = false
				changed:Disconnect()
			end
		end)
	end
end)
connect(UserInputService.InputChanged, function(inputObject)
	if not dragging then
		return
	end
	if
		inputObject.UserInputType == Enum.UserInputType.MouseMovement
		or inputObject.UserInputType == Enum.UserInputType.Touch
	then
		local delta = inputObject.Position - dragStart
		window.Position = UDim2.new(
			startPosition.X.Scale,
			startPosition.X.Offset + delta.X,
			startPosition.Y.Scale,
			startPosition.Y.Offset + delta.Y
		)
	end
end)

refreshStatus()
renderChat()
openWindow()
