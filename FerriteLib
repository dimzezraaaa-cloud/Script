--!nocheck
--[[
	Ferrite UI Library (Luau, Roblox)
	Dark, flat (no gradients except the colour-picker scales), no floating popups:
	dropdowns and colour pickers expand inline, so nothing is covered by anything else.

	Elements : Toggle, Button, Slider, Dropdown (single/multi), Textbox, Keybind,
	           ColorPicker, Label, Paragraph, Section, Tab, Notification
	Languages: en, id, th, fil  (auto-detect by player region, switchable in the Language tab)
	Icons    : Library:SetIconProvider(IconsV2)  -- Lucide / Craft / SF Symbols via Footagesus Icons

	Not run in Roblox Studio or an executor when written. See README.md for the first checks.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local LocalizationService = game:GetService("LocalizationService")

local LocalPlayer = Players.LocalPlayer

local Library = {
	Version = "1.0.0",
	Flags = {},
	Language = "en",
	LanguageSetting = "auto",
	Region = nil,
	Translations = {},
	Util = {},
	_windows = {},
	_capturing = false,
}

--------------------------------------------------------------------------------
-- Tokens
--------------------------------------------------------------------------------

local Theme = {
	Window = Color3.fromRGB(15, 16, 18),
	Sidebar = Color3.fromRGB(11, 12, 14),
	Content = Color3.fromRGB(20, 21, 24),
	Element = Color3.fromRGB(29, 30, 34),
	ElementHover = Color3.fromRGB(37, 39, 44),
	ElementPress = Color3.fromRGB(23, 24, 27),
	Stroke = Color3.fromRGB(46, 48, 54),
	Track = Color3.fromRGB(58, 60, 68),
	Knob = Color3.fromRGB(240, 240, 242),
	Text = Color3.fromRGB(235, 236, 239),
	TextMuted = Color3.fromRGB(152, 155, 164),
	TextFaint = Color3.fromRGB(112, 115, 124),
	Accent = Color3.fromRGB(232, 163, 61),
	Green = Color3.fromRGB(52, 199, 89),
	Blue = Color3.fromRGB(10, 132, 255),
	OnAccent = Color3.fromRGB(26, 18, 6),
	Success = Color3.fromRGB(76, 201, 132),
	Warning = Color3.fromRGB(240, 190, 70),
	Danger = Color3.fromRGB(232, 87, 87),
	Info = Color3.fromRGB(90, 160, 240),
}

local FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local Fonts = {
	Regular = Font.new(FAMILY, Enum.FontWeight.Regular),
	Medium = Font.new(FAMILY, Enum.FontWeight.Medium),
	SemiBold = Font.new(FAMILY, Enum.FontWeight.SemiBold),
	Bold = Font.new(FAMILY, Enum.FontWeight.Bold),
	Mono = Font.fromEnum(Enum.Font.RobotoMono),
}

local T = { Title = 14, Body = 13, Caption = 12, Heading = 18 }
local S = { xs = 4, sm = 8, md = 12, lg = 16 }
local R = { sm = 6, md = 8, lg = 12 }

local IS_TOUCH = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local ROW_H = IS_TOUCH and 48 or 44
local TAB_H = IS_TOUCH and 40 or 36
local TOPBAR_H = 48
local SIDEBAR_W = 156
local SIDEBAR_COMPACT_W = 52
local COMPACT_BELOW = 500
local MIN_W, MIN_H = 320, 240

local FAST = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local BASE = TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local POP = TweenInfo.new(0.24, Enum.EasingStyle.Back, Enum.EasingDirection.Out)

local Vertical, Horizontal = Enum.FillDirection.Vertical, Enum.FillDirection.Horizontal
local Left, Right, Center = Enum.HorizontalAlignment.Left, Enum.HorizontalAlignment.Right, Enum.HorizontalAlignment.Center
local Top, Middle, Bottom = Enum.VerticalAlignment.Top, Enum.VerticalAlignment.Center, Enum.VerticalAlignment.Bottom
local AutoY, AutoX = Enum.AutomaticSize.Y, Enum.AutomaticSize.X

--------------------------------------------------------------------------------
-- Pure helpers (no Roblox instances; safe to check in isolation)
--------------------------------------------------------------------------------

local function decimalsOf(step)
	local text = string.format("%.10f", step)
	text = string.gsub(text, "0+$", "")
	local fraction = string.match(text, "%.(%d*)$") or ""
	return #fraction
end

local function snapValue(value, min, max, step)
	step = (step and step > 0) and step or 1
	local snapped = min + math.floor((value - min) / step + 0.5) * step
	snapped = math.clamp(snapped, min, max)
	return tonumber(string.format("%." .. decimalsOf(step) .. "f", snapped))
end

local function formatValue(value, step)
	return string.format("%." .. decimalsOf(step or 1) .. "f", value)
end

local function toHex(color)
	return string.format("#%02X%02X%02X", math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255))
end

local function parseHex(text)
	local hex = string.gsub(tostring(text), "[#%s]", "")
	if #hex == 3 then
		hex = string.gsub(hex, "(%x)", "%1%1")
	end
	if not string.match(hex, "^%x%x%x%x%x%x$") then
		return nil
	end
	return Color3.fromRGB(
		tonumber(string.sub(hex, 1, 2), 16),
		tonumber(string.sub(hex, 3, 4), 16),
		tonumber(string.sub(hex, 5, 6), 16)
	)
end

local function clampWindowPosition(x, y, width, viewportSize)
	return math.clamp(x, 80 - width, viewportSize.X - 80), math.clamp(y, 0, viewportSize.Y - TOPBAR_H)
end

local function firstChar(text)
	local ok, nextPos = pcall(utf8.offset, text, 2)
	if not ok then
		return string.sub(text, 1, 1)
	end
	return string.sub(text, 1, (nextPos or (#text + 1)) - 1)
end

local RegionToLanguage = { ID = "id", TH = "th", PH = "fil" }
local LocaleToLanguage = { id = "id", th = "th", fil = "fil", tl = "fil", en = "en" }

local function pickLanguage(region, localeId)
	local byRegion = region and RegionToLanguage[string.upper(region)]
	if byRegion then
		return byRegion
	end
	local prefix = string.match(string.lower(localeId or ""), "^(%a+)")
	return LocaleToLanguage[prefix] or "en"
end

Library.Util.snapValue = snapValue
Library.Util.toHex = toHex
Library.Util.parseHex = parseHex
Library.Util.clampWindowPosition = clampWindowPosition
Library.Util.pickLanguage = pickLanguage

--------------------------------------------------------------------------------
-- Instance helpers
--------------------------------------------------------------------------------

local function make(class, props)
	props = props or {}
	local inst = Instance.new(class)
	local isText = class == "TextLabel" or class == "TextButton" or class == "TextBox"
	if class == "Frame" or class == "ScrollingFrame" or class == "ImageLabel" or class == "ImageButton" or isText then
		inst.BorderSizePixel = 0
		if props.BackgroundColor3 == nil and props.BackgroundTransparency == nil then
			inst.BackgroundTransparency = 1
		end
	end
	if isText then
		inst.FontFace = Fonts.Regular
		inst.TextSize = T.Body
		inst.TextColor3 = Theme.Text
		inst.TextXAlignment = Enum.TextXAlignment.Left
		inst.RichText = false
	end
	if class == "TextButton" then
		inst.AutoButtonColor = false
		inst.Text = ""
	end
	for key, value in props do
		if key ~= "Parent" then
			inst[key] = value
		end
	end
	if props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(inst, radius)
	return make("UICorner", { CornerRadius = UDim.new(0, radius), Parent = inst })
end

local function stroke(inst, color, thickness)
	return make("UIStroke", {
		Color = color,
		Thickness = thickness or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Parent = inst,
	})
end

local function pad(inst, left, top, right, bottom)
	return make("UIPadding", {
		PaddingLeft = UDim.new(0, left),
		PaddingTop = UDim.new(0, top),
		PaddingRight = UDim.new(0, right),
		PaddingBottom = UDim.new(0, bottom),
		Parent = inst,
	})
end

local function list(inst, direction, gap, horizontal, vertical)
	return make("UIListLayout", {
		FillDirection = direction or Vertical,
		Padding = UDim.new(0, gap or 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = horizontal or Left,
		VerticalAlignment = vertical or Top,
		Parent = inst,
	})
end

local function tween(inst, info, props)
	local playing = TweenService:Create(inst, info, props)
	playing:Play()
	return playing
end

local function apply(inst, props, animate)
	if animate then
		tween(inst, BASE, props)
	else
		for key, value in props do
			inst[key] = value
		end
	end
end

local function fire(callback, ...)
	if type(callback) ~= "function" then
		return
	end
	local ok, err = pcall(callback, ...)
	if not ok then
		warn("[Ferrite] callback error: " .. tostring(err))
	end
end

--------------------------------------------------------------------------------
-- Localization
--------------------------------------------------------------------------------

local Strings = {
	en = {
		select = "Select...", none = "None", search = "Search...", noResults = "No results",
		pressKey = "Press a key...", language = "Language", langAuto = "Auto (by region)",
		detected = "Detected region: {region}", minimize = "Minimize", maximize = "Maximize", close = "Close",
		hiddenHint = "Menu hidden. Press {key} to show it.", langChanged = "Language set to {lang}",
		hex = "Hex", unknown = "unknown",
	},
	id = {
		select = "Pilih...", none = "Tidak ada", search = "Cari...", noResults = "Tidak ada hasil",
		pressKey = "Tekan tombol...", language = "Bahasa", langAuto = "Otomatis (sesuai wilayah)",
		detected = "Wilayah terdeteksi: {region}", minimize = "Kecilkan", maximize = "Besarkan", close = "Tutup",
		hiddenHint = "Menu disembunyikan. Tekan {key} untuk menampilkan.", langChanged = "Bahasa diubah ke {lang}",
		hex = "Hex", unknown = "tidak diketahui",
	},
	th = {
		select = "เลือก...", none = "ไม่มี", search = "ค้นหา...", noResults = "ไม่พบผลลัพธ์",
		pressKey = "กดปุ่ม...", language = "ภาษา", langAuto = "อัตโนมัติ (ตามภูมิภาค)",
		detected = "ภูมิภาคที่ตรวจพบ: {region}", minimize = "ย่อ", maximize = "ขยาย", close = "ปิด",
		hiddenHint = "ซ่อนเมนูแล้ว กด {key} เพื่อแสดง", langChanged = "เปลี่ยนภาษาเป็น {lang}",
		hex = "Hex", unknown = "ไม่ทราบ",
	},
	fil = {
		select = "Pumili...", none = "Wala", search = "Maghanap...", noResults = "Walang resulta",
		pressKey = "Pindutin ang key...", language = "Wika", langAuto = "Awtomatiko (ayon sa rehiyon)",
		detected = "Natukoy na rehiyon: {region}", minimize = "I-minimize", maximize = "I-maximize", close = "Isara",
		hiddenHint = "Nakatago ang menu. Pindutin ang {key} para ipakita.", langChanged = "Naitakda ang wika sa {lang}",
		hex = "Hex", unknown = "hindi alam",
	},
}

local LanguageNames = { en = "English", id = "Bahasa Indonesia", th = "ไทย", fil = "Filipino" }
local LanguageOrder = { "en", "id", "th", "fil" }
Library.LanguageNames = LanguageNames

local function lookupKey(key)
	local lang = Library.Language
	local custom = Library.Translations[lang]
	if custom and custom[key] then
		return custom[key]
	end
	if Strings[lang] and Strings[lang][key] then
		return Strings[lang][key]
	end
	custom = Library.Translations.en
	if custom and custom[key] then
		return custom[key]
	end
	return (Strings.en[key]) or key
end

-- src is a plain string, a "$key" reference, or a table { en = "...", id = "...", th = "...", fil = "..." }
local function resolve(src)
	if type(src) == "table" then
		local picked = src[Library.Language] or src.en
		if picked == nil then
			local _, any = next(src)
			picked = any
		end
		return tostring(picked or "")
	end
	if type(src) == "string" then
		if string.sub(src, 1, 1) == "$" then
			return lookupKey(string.sub(src, 2))
		end
		return src
	end
	return tostring(src or "")
end

local function localize(src, vars)
	local text = resolve(src)
	if vars then
		text = string.gsub(text, "{(%w+)}", function(name)
			local value = vars[name]
			if value == nil then
				return nil
			end
			return tostring(value)
		end)
	end
	return text
end

local Bindings = {}
local LanguageListeners = {}

local function renderBinding(binding)
	binding.inst[binding.prop] = localize(binding.src, binding.vars)
end

local function bindText(inst, prop, src, vars)
	local binding = { inst = inst, prop = prop, src = src, vars = vars }
	Bindings[#Bindings + 1] = binding
	renderBinding(binding)
	return binding
end

local function onLanguage(inst, fn)
	LanguageListeners[#LanguageListeners + 1] = { inst = inst, fn = fn }
end

local function refreshLanguage()
	local aliveBindings = {}
	for _, binding in Bindings do
		if binding.inst.Parent ~= nil then
			renderBinding(binding)
			aliveBindings[#aliveBindings + 1] = binding
		end
	end
	Bindings = aliveBindings
	local aliveListeners = {}
	for _, listener in LanguageListeners do
		if listener.inst.Parent ~= nil then
			fire(listener.fn)
			aliveListeners[#aliveListeners + 1] = listener
		end
	end
	LanguageListeners = aliveListeners
end

local function detectLanguage()
	local result, region
	local finished = false
	task.spawn(function()
		local ok, code = pcall(function()
			return LocalizationService:GetCountryRegionForPlayerAsync(LocalPlayer)
		end)
		if ok and type(code) == "string" then
			region = code
		end
		finished = true
	end)
	local deadline = os.clock() + 2.5
	while not finished and os.clock() < deadline do
		task.wait()
	end
	result = pickLanguage(region, LocalPlayer and LocalPlayer.LocaleId or "")
	return result, region
end

function Library:AddTranslations(tbl)
	for lang, entries in tbl do
		Library.Translations[lang] = Library.Translations[lang] or {}
		for key, text in entries do
			Library.Translations[lang][key] = text
		end
	end
end

local function onAccent(fn)
	Library._accentListeners = Library._accentListeners or {}
	table.insert(Library._accentListeners, fn)
end

--------------------------------------------------------------------------------
-- Icons (IconsV2 / Lucide / Craft / SF Symbols, or any rbxassetid)
--------------------------------------------------------------------------------

local IconProvider = nil

function Library:SetIconProvider(provider)
	IconProvider = provider
end

local function applyIcon(image, name)
	if name == nil or name == "" then
		return false
	end
	if type(name) == "number" then
		image.Image = "rbxassetid://" .. name
		return true
	end
	if type(name) ~= "string" then
		return false
	end
	if string.find(name, "^rbxasset") then
		image.Image = name
		return true
	end
	if IconProvider and type(IconProvider.GetIcon) == "function" then
		local ok, first, second = pcall(IconProvider.GetIcon, name)
		if ok and first then
			if type(first) == "string" then
				image.Image = first
				if type(second) == "table" then
					image.ImageRectSize = second.ImageRectSize or second.ImageRectSize or Vector2.zero
					image.ImageRectOffset = second.ImageRectPosition or second.ImageRectOffset or Vector2.zero
				end
				return true
			elseif type(first) == "table" then
				local asset = first.Image or first.Asset or first.Id or first[1]
				if asset then
					image.Image = tostring(asset)
					image.ImageRectSize = first.ImageRectSize or Vector2.zero
					image.ImageRectOffset = first.ImageRectPosition or first.ImageRectOffset or Vector2.zero
					return true
				end
			end
		end
	end
	return false
end

local function makeIcon(parent, name, size, color)
	local image = make("ImageLabel", {
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		ImageColor3 = color,
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	if not applyIcon(image, name) then
		image:Destroy()
		return nil
	end
	return image
end

-- Window chrome icons are drawn from frames so the library works without any icon provider.
local function glyph(kind, parent, color)
	local holder = make("Frame", {
		Name = "Glyph",
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Parent = parent,
	})
	local fills, strokes = {}, {}
	local function bar(width, height, x, y, rotation)
		local piece = make("Frame", {
			Size = UDim2.fromOffset(width, height),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, x, 0.5, y),
			Rotation = rotation,
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			Parent = holder,
		})
		corner(piece, 1)
		fills[#fills + 1] = piece
	end
	if kind == "close" then
		bar(14, 2, 0, 0, 45)
		bar(14, 2, 0, 0, -45)
	elseif kind == "minimize" then
		bar(12, 2, 0, 4, 0)
	elseif kind == "maximize" then
		local box = make("Frame", {
			Size = UDim2.fromOffset(11, 11),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Parent = holder,
		})
		corner(box, 2)
		strokes[#strokes + 1] = stroke(box, color, 1.5)
	elseif kind == "chevron" then
		bar(7, 2, -2.5, 1, 45)
		bar(7, 2, 2.5, 1, -45)
	elseif kind == "grip" then
		for _, point in { { 3, 3 }, { -1, 3 }, { -5, 3 }, { 3, -1 }, { -1, -1 }, { 3, -5 } } do
			bar(2, 2, point[1], point[2], 0)
		end
	end
	return {
		Holder = holder,
		SetColor = function(newColor)
			for _, piece in fills do
				piece.BackgroundColor3 = newColor
			end
			for _, line in strokes do
				line.Color = newColor
			end
		end,
	}
end

--------------------------------------------------------------------------------
-- Shared element pieces
--------------------------------------------------------------------------------

local function defaultColors()
	return Theme.Element, Theme.ElementHover, Theme.ElementPress
end

local function hoverable(trigger, target, ui, colors)
	colors = colors or defaultColors
	local over = false
	trigger.MouseEnter:Connect(function()
		over = true
		if not ui.disabled then
			local _, hover = colors()
			tween(target, FAST, { BackgroundColor3 = hover })
		end
	end)
	trigger.MouseLeave:Connect(function()
		over = false
		local base = colors()
		tween(target, FAST, { BackgroundColor3 = base })
	end)
	trigger.MouseButton1Down:Connect(function()
		if not ui.disabled then
			local _, _, press = colors()
			tween(target, FAST, { BackgroundColor3 = press })
		end
	end)
	trigger.MouseButton1Up:Connect(function()
		local base, hover = colors()
		tween(target, FAST, { BackgroundColor3 = over and hover or base })
	end)
end

local function textBlock(parent, cfg, reserve)
	local frame = make("Frame", {
		Name = "Text",
		Size = UDim2.new(1, -(reserve or 0), 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = 1,
		Parent = parent,
	})
	list(frame, Vertical, 2)
	local title = make("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		TextWrapped = true,
		FontFace = Fonts.Medium,
		TextSize = T.Title,
		LayoutOrder = 1,
		Parent = frame,
	})
	local desc = make("TextLabel", {
		Name = "Desc",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		TextWrapped = true,
		TextSize = T.Caption,
		TextColor3 = Theme.TextMuted,
		LayoutOrder = 2,
		Visible = cfg.Desc ~= nil and cfg.Desc ~= "",
		Parent = frame,
	})
	local titleSrc = cfg.Title or cfg.Name or ""
	return {
		Frame = frame,
		Title = title,
		Desc = desc,
		TitleBind = bindText(title, "Text", titleSrc, cfg.Vars),
		DescBind = bindText(desc, "Text", cfg.Desc or "", cfg.Vars),
	}
end

local function attachCommon(element, root, tb, ui, onDisabled)
	element.Instance = root
	function element:SetTitle(src)
		tb.TitleBind.src = src
		renderBinding(tb.TitleBind)
	end
	function element:SetDesc(src)
		tb.DescBind.src = src
		tb.Desc.Visible = src ~= nil and src ~= ""
		renderBinding(tb.DescBind)
	end
	function element:SetVisible(visible)
		root.Visible = visible
	end
	function element:SetDisabled(disabled)
		ui.disabled = disabled == true
		tb.Title.TextColor3 = ui.disabled and Theme.TextFaint or Theme.Text
		if onDisabled then
			onDisabled(ui.disabled)
		end
	end
	function element:Destroy()
		root:Destroy()
	end
	return element
end

local function newRow(container, name, class)
	local row = make(class or "Frame", {
		Name = name,
		Size = UDim2.new(1, 0, 0, ROW_H),
		AutomaticSize = AutoY,
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0,
		LayoutOrder = container:_nextOrder(),
		Parent = container._holder,
	})
	corner(row, R.md)
	stroke(row, Theme.Stroke, 1)
	return row
end

local function rowLayout(row)
	pad(row, S.md, 10, S.md, 10)
	list(row, Horizontal, S.md, Left, Middle)
end

local function stackLayout(row)
	pad(row, S.md, 10, S.md, S.md)
	list(row, Vertical, S.sm)
end

local function setFlag(cfg, value)
	if cfg.Flag then
		Library.Flags[cfg.Flag] = value
	end
end

local function toKeyCode(value)
	if typeof(value) == "EnumItem" then
		return value
	end
	if type(value) == "string" then
		local ok, key = pcall(function()
			return Enum.KeyCode[value]
		end)
		if ok then
			return key
		end
	end
	return nil
end

--------------------------------------------------------------------------------
-- Containers: Tab and Section share the same element methods
--------------------------------------------------------------------------------

local Container = {}
Container.__index = Container

function Container:_nextOrder()
	self._order += 1
	return self._order
end

function Container:Label(cfg)
	if type(cfg) ~= "table" or (cfg.Title == nil and cfg.Name == nil and cfg.Desc == nil and cfg.en == nil) then
		cfg = { Title = cfg }
	elseif cfg.en ~= nil then
		cfg = { Title = cfg }
	end
	local ui = { disabled = false }
	local row = make("Frame", {
		Name = "Label",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = self:_nextOrder(),
		Parent = self._holder,
	})
	pad(row, 4, 2, 4, 2)
	local tb = textBlock(row, cfg, 0)
	tb.Title.FontFace = Fonts.Regular
	tb.Title.TextSize = T.Body
	tb.Title.TextColor3 = Theme.TextMuted
	local element = { Type = "Label", Binding = tb.TitleBind }
	function element:Set(src)
		tb.TitleBind.src = src
		renderBinding(tb.TitleBind)
	end
	return attachCommon(element, row, tb, ui)
end

function Container:Paragraph(cfg)
	cfg = cfg or {}
	local ui = { disabled = false }
	local row = newRow(self, "Paragraph", "Frame")
	pad(row, S.md, 10, S.md, 10)
	list(row, Horizontal, 10, Left, Top)
	local reserve = 0
	if cfg.Icon then
		local slot = make("Frame", { Name = "IconSlot", Size = UDim2.fromOffset(18, 18), LayoutOrder = 1, Parent = row })
		if makeIcon(slot, cfg.Icon, 18, Theme.TextMuted) then
			reserve = 28
		else
			slot:Destroy()
		end
	end
	local tb = textBlock(row, cfg, reserve)
	tb.Frame.LayoutOrder = 2
	tb.Desc.TextSize = T.Body
	local element = { Type = "Paragraph" }
	function element:Set(titleSrc, descSrc)
		if titleSrc ~= nil then
			self:SetTitle(titleSrc)
		end
		if descSrc ~= nil then
			self:SetDesc(descSrc)
		end
	end
	return attachCommon(element, row, tb, ui)
end

function Container:Button(cfg)
	cfg = cfg or {}
	local ui = { disabled = false }
	local primary = cfg.Style == "Primary"
	local danger = cfg.Style == "Danger"
	local function colors()
		if primary then
			return Theme.Accent, Color3.fromRGB(244, 182, 92), Color3.fromRGB(200, 138, 40)
		elseif danger then
			return Theme.Danger, Color3.fromRGB(240, 110, 110), Color3.fromRGB(196, 68, 68)
		end
		return Theme.Element, Theme.ElementHover, Theme.ElementPress
	end
	local row = newRow(self, "Button", "TextButton")
	rowLayout(row)
	local reserve = 0
	local iconImage
	if cfg.Icon then
		local slot = make("Frame", { Name = "IconSlot", Size = UDim2.fromOffset(18, 18), LayoutOrder = 2, Parent = row })
		iconImage = makeIcon(slot, cfg.Icon, 18, Theme.TextMuted)
		if iconImage then
			reserve = 18 + S.md
		else
			slot:Destroy()
		end
	end
	local tb = textBlock(row, cfg, reserve)
	local function paint()
		local base = colors()
		row.BackgroundColor3 = base
		if primary or danger then
			tb.Title.TextColor3 = primary and Theme.OnAccent or Theme.Text
			tb.Desc.TextColor3 = primary and Theme.OnAccent or Theme.Text
			if iconImage then
				iconImage.ImageColor3 = primary and Theme.OnAccent or Theme.Text
			end
		end
	end
	paint()
	if primary then
		onAccent(paint)
	end
	hoverable(row, row, ui, colors)
	row.Activated:Connect(function()
		if not ui.disabled then
			fire(cfg.Callback)
		end
	end)
	local element = { Type = "Button" }
	function element:Click()
		if not ui.disabled then
			fire(cfg.Callback)
		end
	end
	return attachCommon(element, row, tb, ui, function(disabled)
		row.BackgroundTransparency = disabled and 0.5 or 0
	end)
end

function Container:Toggle(cfg)
	cfg = cfg or {}
	local ui = { disabled = false }
	local state = cfg.Default == true
	local row = newRow(self, "Toggle", "TextButton")
	rowLayout(row)
	local tb = textBlock(row, cfg, 40 + S.md)
	local track = make("Frame", {
		Name = "Track",
		Size = UDim2.fromOffset(40, 22),
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = 0,
		LayoutOrder = 2,
		Parent = row,
	})
	corner(track, 11)
	local knob = make("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(16, 16),
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		BackgroundColor3 = Theme.Knob,
		BackgroundTransparency = 0,
		Parent = track,
	})
	corner(knob, 8)

	local function render(animate)
		apply(track, { BackgroundColor3 = state and Theme.Green or Theme.Track }, animate)
		apply(knob, { Position = UDim2.new(0, state and 21 or 3, 0.5, 0) }, animate)
	end
	render(false)
	onAccent(function()
		render(false)
	end)
	setFlag(cfg, state)

	local element = { Type = "Toggle" }
	local function set(value, silent)
		value = value == true
		local changed = value ~= state
		state = value
		setFlag(cfg, state)
		render(true)
		if changed and not silent then
			fire(cfg.Callback, state)
		end
	end
	function element:Set(value, silent)
		set(value, silent)
	end
	function element:Get()
		return state
	end
	hoverable(row, row, ui)
	row.Activated:Connect(function()
		if not ui.disabled then
			set(not state)
		end
	end)
	return attachCommon(element, row, tb, ui, function(disabled)
		row.BackgroundTransparency = disabled and 0.5 or 0
	end)
end

function Container:Slider(cfg)
	cfg = cfg or {}
	local window = self._window
	local scroller = self._scroller
	local ui = { disabled = false }
	local min, max = cfg.Min or 0, cfg.Max or 100
	local step = cfg.Step or 1
	local suffix = cfg.Suffix or ""
	local value = snapValue(cfg.Default or min, min, max, step)
	local KNOB_W, KNOB_H, TRACK_H = 38, 24, 6
	local hasTitle = (cfg.Title or cfg.Name) ~= nil

	local row = newRow(self, "Slider", "Frame")
	pad(row, S.md, hasTitle and 10 or 8, S.md, hasTitle and S.md or 8)
	list(row, Vertical, S.sm)

	local tb, box, boxStroke
	if hasTitle then
		local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AutoY, LayoutOrder = 1, Parent = row })
		list(head, Horizontal, S.md, Left, Middle)
		tb = textBlock(head, cfg, 72 + S.md)
		box = make("TextBox", {
			Name = "Value",
			Size = UDim2.fromOffset(72, 28),
			BackgroundColor3 = Theme.ElementPress,
			BackgroundTransparency = 0,
			FontFace = Fonts.Mono,
			TextSize = T.Caption,
			TextXAlignment = Enum.TextXAlignment.Center,
			ClearTextOnFocus = false,
			LayoutOrder = 2,
			Parent = head,
		})
		corner(box, R.sm)
		boxStroke = stroke(box, Theme.Stroke, 1)
	else
		tb = textBlock(row, { Title = "" }, 0)
		tb.Frame.Visible = false
	end

	-- iPhone-style line: [small icon] ---- track with wide pill knob ---- [large icon]
	local line = make("Frame", { Name = "Line", Size = UDim2.new(1, 0, 0, KNOB_H + 6), LayoutOrder = 2, Parent = row })
	list(line, Horizontal, S.md, Left, Middle)
	local reserve = 0
	local function sideIcon(name, size, order)
		if not name then
			return
		end
		local slot = make("Frame", { Name = "SideIcon", Size = UDim2.fromOffset(22, 22), LayoutOrder = order, Parent = line })
		if makeIcon(slot, name, size, Theme.TextMuted) then
			reserve += 22 + S.md
		else
			slot:Destroy()
		end
	end
	sideIcon(cfg.IconMin, 16, 1)
	local hit = make("TextButton", { Name = "Hit", Size = UDim2.new(1, 0, 1, 0), LayoutOrder = 2, Parent = line })
	sideIcon(cfg.IconMax, 22, 3)
	hit.Size = UDim2.new(1, -reserve, 1, 0)

	local rail = make("Frame", {
		Name = "Rail",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 0, 0.5, 0),
		Size = UDim2.new(1, 0, 0, TRACK_H),
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = 0,
		Parent = hit,
	})
	corner(rail, TRACK_H / 2)
	local fill = make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Theme.Blue,
		BackgroundTransparency = 0,
		Parent = rail,
	})
	corner(fill, TRACK_H / 2)
	local knob = make("Frame", {
		Name = "Knob",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(KNOB_W, KNOB_H),
		Position = UDim2.new(0, 0, 0.5, 0),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		ZIndex = 2,
		Parent = rail,
	})
	corner(knob, KNOB_H / 2)
	stroke(knob, Color3.fromRGB(0, 0, 0), 1).Transparency = 0.82
	local knobScale = make("UIScale", { Scale = 1, Parent = knob })

	local function render()
		local alpha = (max > min) and (value - min) / (max - min) or 0
		-- the knob stays inside the track ends; the fill reaches the knob centre
		local shift = (0.5 - alpha) * KNOB_W
		fill.Size = UDim2.new(alpha, shift, 1, 0)
		knob.Position = UDim2.new(alpha, shift, 0.5, 0)
		if box and not box:IsFocused() then
			box.Text = formatValue(value, step) .. suffix
		end
	end
	render()
	onAccent(render)
	setFlag(cfg, value)

	local element = { Type = "Slider" }
	local function set(newValue, silent)
		newValue = snapValue(newValue, min, max, step)
		local changed = newValue ~= value
		value = newValue
		setFlag(cfg, value)
		render()
		if changed and not silent then
			fire(cfg.Callback, value)
		end
	end
	function element:Set(newValue, silent)
		set(newValue, silent)
	end
	function element:Get()
		return value
	end

	if box then
		box.Focused:Connect(function()
			boxStroke.Color = Theme.Accent
			box.Text = formatValue(value, step)
		end)
		box.FocusLost:Connect(function()
			boxStroke.Color = Theme.Stroke
			local typed = tonumber(box.Text)
			if typed then
				set(typed)
			end
			render()
		end)
	end

	local dragging = false
	local function fromX(x)
		local travel = rail.AbsoluteSize.X - KNOB_W
		if travel <= 0 then
			return
		end
		local alpha = math.clamp((x - rail.AbsolutePosition.X - KNOB_W / 2) / travel, 0, 1)
		set(min + (max - min) * alpha)
	end
	hit.InputBegan:Connect(function(input)
		if ui.disabled then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			scroller.ScrollingEnabled = false
			tween(knobScale, FAST, { Scale = 1.08 })
			fromX(input.Position.X)
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			fromX(input.Position.X)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			scroller.ScrollingEnabled = true
			tween(knobScale, FAST, { Scale = 1 })
		end
	end)
	return attachCommon(element, row, tb, ui, function(disabled)
		row.BackgroundTransparency = disabled and 0.5 or 0
	end)
end

function Container:Textbox(cfg)
	cfg = cfg or {}
	local ui = { disabled = false }
	local numeric = cfg.Numeric == true
	local value = cfg.Default ~= nil and tostring(cfg.Default) or ""

	local row = newRow(self, "Textbox", "Frame")
	stackLayout(row)
	local tb = textBlock(row, cfg, 0)
	local input = make("TextBox", {
		Name = "Input",
		Size = UDim2.new(1, 0, 0, 34),
		BackgroundColor3 = Theme.ElementPress,
		BackgroundTransparency = 0,
		ClearTextOnFocus = false,
		Text = value,
		PlaceholderColor3 = Theme.TextFaint,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 2,
		Parent = row,
	})
	corner(input, R.sm)
	local inputStroke = stroke(input, Theme.Stroke, 1)
	pad(input, 10, 0, 10, 0)
	bindText(input, "PlaceholderText", cfg.Placeholder or "", cfg.Vars)
	setFlag(cfg, value)

	local element = { Type = "Textbox" }
	local function current()
		if numeric then
			return tonumber(input.Text)
		end
		return input.Text
	end
	function element:Set(text, silent)
		input.Text = tostring(text or "")
		value = input.Text
		setFlag(cfg, current())
		if not silent then
			fire(cfg.Callback, current(), false)
		end
	end
	function element:Get()
		return current()
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		if numeric then
			local clean = string.gsub(input.Text, "[^%d%.%-]", "")
			if clean ~= input.Text then
				input.Text = clean
				return
			end
		end
		if cfg.Live then
			setFlag(cfg, current())
			fire(cfg.Callback, current(), false)
		end
	end)
	input.Focused:Connect(function()
		inputStroke.Color = Theme.Accent
	end)
	input.FocusLost:Connect(function(enterPressed)
		inputStroke.Color = Theme.Stroke
		if ui.disabled then
			input.Text = value
			return
		end
		value = input.Text
		setFlag(cfg, current())
		if not cfg.Live then
			fire(cfg.Callback, current(), enterPressed)
		end
	end)
	return attachCommon(element, row, tb, ui, function(disabled)
		input.TextEditable = not disabled
		row.BackgroundTransparency = disabled and 0.5 or 0
	end)
end
Container.Input = Container.Textbox

function Container:Keybind(cfg)
	cfg = cfg or {}
	local window = self._window
	local ui = { disabled = false }
	local key = toKeyCode(cfg.Default)
	local listening = false

	local row = newRow(self, "Keybind", "TextButton")
	rowLayout(row)
	local tb = textBlock(row, cfg, 104 + S.md)
	local chip = make("Frame", {
		Name = "Chip",
		Size = UDim2.fromOffset(104, 28),
		BackgroundColor3 = Theme.ElementPress,
		BackgroundTransparency = 0,
		LayoutOrder = 2,
		Parent = row,
	})
	corner(chip, R.sm)
	local chipStroke = stroke(chip, Theme.Stroke, 1)
	local chipLabel = make("TextLabel", {
		Name = "Key",
		Size = UDim2.fromScale(1, 1),
		TextXAlignment = Enum.TextXAlignment.Center,
		FontFace = Fonts.Mono,
		TextSize = T.Caption,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = chip,
	})
	pad(chipLabel, 6, 0, 6, 0)

	local function render()
		if listening then
			chipLabel.Text = localize("$pressKey")
			chipLabel.TextColor3 = Theme.Accent
			chipStroke.Color = Theme.Accent
		else
			chipLabel.Text = key and key.Name or localize("$none")
			chipLabel.TextColor3 = key and Theme.Text or Theme.TextFaint
			chipStroke.Color = Theme.Stroke
		end
	end
	render()
	onLanguage(row, render)
	onAccent(render)
	setFlag(cfg, key)

	local element = { Type = "Keybind" }
	local function setKey(newKey, silent)
		key = newKey
		setFlag(cfg, key)
		render()
		if not silent then
			fire(cfg.Callback, key)
		end
	end
	local function stopListening()
		listening = false
		render()
		task.defer(function()
			Library._capturing = false
		end)
	end
	function element:Set(newKey, silent)
		setKey(toKeyCode(newKey), silent)
	end
	function element:Get()
		return key
	end

	hoverable(row, row, ui)
	row.Activated:Connect(function()
		if ui.disabled or listening then
			return
		end
		listening = true
		Library._capturing = true
		render()
	end)
	window:_connect(UserInputService.InputBegan, function(input, processed)
		if listening then
			if input.UserInputType == Enum.UserInputType.Keyboard then
				if input.KeyCode == Enum.KeyCode.Escape then
					stopListening()
				elseif input.KeyCode == Enum.KeyCode.Backspace then
					setKey(nil)
					stopListening()
				else
					setKey(input.KeyCode)
					stopListening()
				end
			end
			return
		end
		if processed or ui.disabled or key == nil then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == key then
			fire(cfg.Pressed)
		end
	end)
	return attachCommon(element, row, tb, ui, function(disabled)
		row.BackgroundTransparency = disabled and 0.5 or 0
	end)
end

function Container:Dropdown(cfg)
	cfg = cfg or {}
	local multi = cfg.Multi == true
	local ui = { disabled = false }
	local options = cfg.Options or {}
	local MAX_LIST_H = 176

	local frame = make("Frame", {
		Name = "Dropdown",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0,
		LayoutOrder = self:_nextOrder(),
		Parent = self._holder,
	})
	corner(frame, R.md)
	stroke(frame, Theme.Stroke, 1)
	list(frame, Vertical, 0)

	local header = make("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, ROW_H),
		AutomaticSize = AutoY,
		LayoutOrder = 1,
		Parent = frame,
	})
	rowLayout(header)
	local tb = textBlock(header, cfg, 110 + 16 + S.md * 2)
	local valueLabel = make("TextLabel", {
		Name = "Value",
		Size = UDim2.fromOffset(110, 18),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = Theme.TextMuted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 2,
		Parent = header,
	})
	local chevronSlot = make("Frame", { Name = "Chevron", Size = UDim2.fromOffset(16, 16), LayoutOrder = 3, Parent = header })
	local chevron = glyph("chevron", chevronSlot, Theme.TextMuted)

	local divider = make("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0,
		Visible = false,
		LayoutOrder = 2,
		Parent = frame,
	})
	local body = make("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		Visible = false,
		LayoutOrder = 3,
		Parent = frame,
	})
	pad(body, S.sm, S.sm, S.sm, S.sm)
	list(body, Vertical, S.sm)

	local search
	if cfg.Search then
		search = make("TextBox", {
			Name = "Search",
			Size = UDim2.new(1, 0, 0, 32),
			BackgroundColor3 = Theme.ElementPress,
			BackgroundTransparency = 0,
			ClearTextOnFocus = false,
			PlaceholderColor3 = Theme.TextFaint,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 1,
			Parent = body,
		})
		corner(search, R.sm)
		stroke(search, Theme.Stroke, 1)
		pad(search, 10, 0, 10, 0)
		bindText(search, "PlaceholderText", "$search")
	end

	local scroll = make("ScrollingFrame", {
		Name = "Options",
		Size = UDim2.new(1, 0, 0, 0),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = AutoY,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Track,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		LayoutOrder = 2,
		Parent = body,
	})
	list(scroll, Vertical, 2)
	pad(scroll, 0, 0, 8, 0)
	local emptyLabel = make("TextLabel", {
		Name = "Empty",
		Size = UDim2.new(1, 0, 0, 32),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Theme.TextFaint,
		Visible = false,
		LayoutOrder = 1000000,
		Parent = scroll,
	})
	bindText(emptyLabel, "Text", "$noResults")

	local entries = {} -- { value, labelSrc, button, dot, label }
	local selected = nil -- single: value; multi: set
	if multi then
		selected = {}
		for _, v in cfg.Default or {} do
			selected[v] = true
		end
	else
		selected = cfg.Default
	end
	local element = { Type = "Dropdown" }

	local function isSelected(v)
		if multi then
			return selected[v] == true
		end
		return selected == v
	end

	local function labelFor(v)
		for _, entry in entries do
			if entry.value == v then
				return localize(entry.labelSrc)
			end
		end
		return tostring(v)
	end

	local function currentValue()
		if multi then
			local result = {}
			for _, entry in entries do
				if selected[entry.value] then
					result[#result + 1] = entry.value
				end
			end
			return result
		end
		return selected
	end

	local function renderHeader()
		if multi then
			local labels = {}
			for _, entry in entries do
				if selected[entry.value] then
					labels[#labels + 1] = localize(entry.labelSrc)
				end
			end
			valueLabel.Text = #labels == 0 and localize("$none") or table.concat(labels, ", ")
		else
			valueLabel.Text = selected ~= nil and labelFor(selected) or localize("$select")
		end
	end

	local function renderOptions()
		for _, entry in entries do
			local on = isSelected(entry.value)
			entry.dot.Visible = on
			entry.label.TextColor3 = on and Theme.Text or Theme.TextMuted
			entry.dot.BackgroundColor3 = Theme.Accent
			entry.button.BackgroundTransparency = on and 0 or 1
			entry.button.BackgroundColor3 = Theme.ElementHover
		end
	end

	local function applyFilter()
		local query = search and string.lower(search.Text) or ""
		local visibleCount = 0
		for _, entry in entries do
			local match = query == "" or string.find(string.lower(entry.label.Text), query, 1, true) ~= nil
			entry.button.Visible = match
			if match then
				visibleCount += 1
			end
		end
		emptyLabel.Visible = visibleCount == 0
		local height = visibleCount == 0 and 32 or math.min(visibleCount * 36 - 2, MAX_LIST_H)
		scroll.Size = UDim2.new(1, 0, 0, height)
	end

	local function commit(silent)
		setFlag(cfg, currentValue())
		renderHeader()
		renderOptions()
		if not silent then
			fire(cfg.Callback, currentValue())
		end
	end

	local function setOpen(open)
		body.Visible = open
		divider.Visible = open
		tween(chevronSlot, FAST, { Rotation = open and 180 or 0 })
		if open then
			applyFilter()
		end
	end

	local function build()
		for _, entry in entries do
			entry.button:Destroy()
		end
		table.clear(entries)
		for index, option in options do
			local labelSrc, value = option, option
			if type(option) == "table" then
				if option.Value ~= nil then
					value = option.Value
					labelSrc = option.Label or option.Value
				else
					local _, any = next(option)
					value = option.en or any
				end
			end
			local button = make("TextButton", {
				Name = "Option",
				Size = UDim2.new(1, 0, 0, 34),
				BackgroundColor3 = Theme.ElementHover,
				LayoutOrder = index,
				Parent = scroll,
			})
			button.BackgroundTransparency = 1
			corner(button, R.sm)
			local dot = make("Frame", {
				Name = "Dot",
				Size = UDim2.fromOffset(6, 6),
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10, 0.5, 0),
				BackgroundColor3 = Theme.Accent,
				BackgroundTransparency = 0,
				Visible = false,
				Parent = button,
			})
			corner(dot, 3)
			local label = make("TextLabel", {
				Name = "Label",
				Size = UDim2.new(1, -30, 1, 0),
				Position = UDim2.fromOffset(26, 0),
				TextTruncate = Enum.TextTruncate.AtEnd,
				Parent = button,
			})
			bindText(label, "Text", labelSrc)
			local entry = { value = value, labelSrc = labelSrc, button = button, dot = dot, label = label }
			entries[#entries + 1] = entry
			button.MouseEnter:Connect(function()
				if not isSelected(value) then
					button.BackgroundTransparency = 0.5
				end
			end)
			button.MouseLeave:Connect(function()
				if not isSelected(value) then
					button.BackgroundTransparency = 1
				end
			end)
			button.Activated:Connect(function()
				if ui.disabled then
					return
				end
				if multi then
					selected[value] = not selected[value] or nil
					commit(false)
				else
					selected = value
					commit(false)
					if cfg.CloseOnSelect ~= false then
						setOpen(false)
					end
				end
			end)
		end
		renderOptions()
		applyFilter()
	end

	build()
	renderHeader()
	setFlag(cfg, currentValue())
	onLanguage(frame, function()
		renderHeader()
		applyFilter()
	end)
	onAccent(renderOptions)
	if search then
		search:GetPropertyChangedSignal("Text"):Connect(applyFilter)
	end

	function element:Set(value, silent)
		if multi then
			selected = {}
			for _, v in value or {} do
				selected[v] = true
			end
		else
			selected = value
		end
		commit(silent)
	end
	function element:Get()
		return currentValue()
	end
	function element:Refresh(newOptions)
		options = newOptions or {}
		build()
		local valid = {}
		for _, entry in entries do
			valid[entry.value] = true
		end
		if multi then
			for v in selected do
				if not valid[v] then
					selected[v] = nil
				end
			end
		elseif selected ~= nil and not valid[selected] then
			selected = nil
		end
		commit(true)
	end
	function element:Open()
		setOpen(true)
	end
	function element:Close()
		setOpen(false)
	end

	hoverable(header, frame, ui)
	header.Activated:Connect(function()
		if not ui.disabled then
			setOpen(not body.Visible)
		end
	end)
	return attachCommon(element, frame, tb, ui, function(disabled)
		frame.BackgroundTransparency = disabled and 0.5 or 0
		if disabled then
			setOpen(false)
		end
	end)
end

function Container:ColorPicker(cfg)
	cfg = cfg or {}
	local window = self._window
	local scroller = self._scroller
	local ui = { disabled = false }
	local h, s, v = (cfg.Default or Theme.Accent):ToHSV()
	local color = Color3.fromHSV(h, s, v)

	local frame = make("Frame", {
		Name = "ColorPicker",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0,
		LayoutOrder = self:_nextOrder(),
		Parent = self._holder,
	})
	corner(frame, R.md)
	stroke(frame, Theme.Stroke, 1)
	list(frame, Vertical, 0)

	local header = make("TextButton", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, ROW_H),
		AutomaticSize = AutoY,
		LayoutOrder = 1,
		Parent = frame,
	})
	rowLayout(header)
	local tb = textBlock(header, cfg, 32 + 16 + S.md * 2)
	local swatch = make("Frame", {
		Name = "Swatch",
		Size = UDim2.fromOffset(32, 20),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		LayoutOrder = 2,
		Parent = header,
	})
	corner(swatch, 5)
	stroke(swatch, Theme.Stroke, 1)
	local chevronSlot = make("Frame", { Name = "Chevron", Size = UDim2.fromOffset(16, 16), LayoutOrder = 3, Parent = header })
	glyph("chevron", chevronSlot, Theme.TextMuted)

	local divider = make("Frame", {
		Name = "Divider",
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0,
		Visible = false,
		LayoutOrder = 2,
		Parent = frame,
	})
	local body = make("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		Visible = false,
		LayoutOrder = 3,
		Parent = frame,
	})
	pad(body, S.md, S.md, S.md, S.md)
	list(body, Vertical, S.md)

	-- Saturation / value square
	local svBox = make("Frame", {
		Name = "SV",
		Size = UDim2.new(1, 0, 0, 128),
		BackgroundColor3 = Color3.fromHSV(h, 1, 1),
		BackgroundTransparency = 0,
		LayoutOrder = 1,
		Parent = body,
	})
	corner(svBox, R.sm)
	local whiteLayer = make("Frame", {
		Name = "White",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		Parent = svBox,
	})
	corner(whiteLayer, R.sm)
	make("UIGradient", { Transparency = NumberSequence.new(0, 1), Parent = whiteLayer })
	local blackLayer = make("Frame", {
		Name = "Black",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0,
		Parent = svBox,
	})
	corner(blackLayer, R.sm)
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0), Parent = blackLayer })
	local svCursor = make("Frame", {
		Name = "Cursor",
		Size = UDim2.fromOffset(14, 14),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		ZIndex = 3,
		Parent = svBox,
	})
	corner(svCursor, 7)
	stroke(svCursor, Color3.new(1, 1, 1), 2)
	local svHit = make("TextButton", { Name = "Hit", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = svBox })

	-- Hue bar
	local hueBar = make("Frame", {
		Name = "Hue",
		Size = UDim2.new(1, 0, 0, 16),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		LayoutOrder = 2,
		Parent = body,
	})
	corner(hueBar, R.sm)
	make("UIGradient", {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
			ColorSequenceKeypoint.new(1 / 6, Color3.fromHSV(1 / 6, 1, 1)),
			ColorSequenceKeypoint.new(2 / 6, Color3.fromHSV(2 / 6, 1, 1)),
			ColorSequenceKeypoint.new(3 / 6, Color3.fromHSV(3 / 6, 1, 1)),
			ColorSequenceKeypoint.new(4 / 6, Color3.fromHSV(4 / 6, 1, 1)),
			ColorSequenceKeypoint.new(5 / 6, Color3.fromHSV(5 / 6, 1, 1)),
			ColorSequenceKeypoint.new(1, Color3.fromHSV(0, 1, 1)),
		}),
		Parent = hueBar,
	})
	local hueCursor = make("Frame", {
		Name = "Cursor",
		Size = UDim2.fromOffset(6, 22),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
		ZIndex = 3,
		Parent = hueBar,
	})
	corner(hueCursor, 3)
	stroke(hueCursor, Theme.Window, 1)
	local hueHit = make("TextButton", { Name = "Hit", Size = UDim2.fromScale(1, 1), ZIndex = 4, Parent = hueBar })

	-- Hex + RGB readout
	local footer = make("Frame", { Name = "Footer", Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 3, Parent = body })
	list(footer, Horizontal, S.md, Left, Middle)
	local hexBox = make("TextBox", {
		Name = "Hex",
		Size = UDim2.fromOffset(104, 32),
		BackgroundColor3 = Theme.ElementPress,
		BackgroundTransparency = 0,
		FontFace = Fonts.Mono,
		TextSize = T.Caption,
		ClearTextOnFocus = false,
		PlaceholderColor3 = Theme.TextFaint,
		LayoutOrder = 1,
		Parent = footer,
	})
	corner(hexBox, R.sm)
	local hexStroke = stroke(hexBox, Theme.Stroke, 1)
	pad(hexBox, 10, 0, 10, 0)
	bindText(hexBox, "PlaceholderText", "$hex")
	local rgbLabel = make("TextLabel", {
		Name = "Rgb",
		Size = UDim2.new(1, -(104 + S.md), 1, 0),
		FontFace = Fonts.Mono,
		TextSize = T.Caption,
		TextColor3 = Theme.TextMuted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 2,
		Parent = footer,
	})

	local element = { Type = "ColorPicker" }
	local function render()
		color = Color3.fromHSV(h, s, v)
		swatch.BackgroundColor3 = color
		svBox.BackgroundColor3 = Color3.fromHSV(h, 1, 1)
		svCursor.BackgroundColor3 = color
		svCursor.Position = UDim2.fromScale(s, 1 - v)
		hueCursor.Position = UDim2.fromScale(h, 0.5)
		if not hexBox:IsFocused() then
			hexBox.Text = toHex(color)
		end
		rgbLabel.Text = string.format("R %d  G %d  B %d", math.round(color.R * 255), math.round(color.G * 255), math.round(color.B * 255))
	end
	render()
	setFlag(cfg, color)

	local function changed(silent)
		render()
		setFlag(cfg, color)
		if not silent then
			fire(cfg.Callback, color)
		end
	end
	function element:Set(newColor, silent)
		h, s, v = newColor:ToHSV()
		changed(silent)
	end
	function element:Get()
		return color
	end

	local dragMode = nil
	local function drag(x, y)
		if dragMode == "sv" then
			local size = svBox.AbsoluteSize
			if size.X <= 0 or size.Y <= 0 then
				return
			end
			s = math.clamp((x - svBox.AbsolutePosition.X) / size.X, 0, 1)
			v = 1 - math.clamp((y - svBox.AbsolutePosition.Y) / size.Y, 0, 1)
			changed(false)
		elseif dragMode == "hue" then
			local width = hueBar.AbsoluteSize.X
			if width <= 0 then
				return
			end
			h = math.clamp((x - hueBar.AbsolutePosition.X) / width, 0, 1)
			changed(false)
		end
	end
	local function begin(mode)
		return function(input)
			if ui.disabled then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				dragMode = mode
				scroller.ScrollingEnabled = false
				drag(input.Position.X, input.Position.Y)
			end
		end
	end
	svHit.InputBegan:Connect(begin("sv"))
	hueHit.InputBegan:Connect(begin("hue"))
	window:_connect(UserInputService.InputChanged, function(input)
		if dragMode and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			drag(input.Position.X, input.Position.Y)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if dragMode and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragMode = nil
			scroller.ScrollingEnabled = true
		end
	end)

	hexBox.Focused:Connect(function()
		hexStroke.Color = Theme.Accent
	end)
	hexBox.FocusLost:Connect(function()
		hexStroke.Color = Theme.Stroke
		local parsed = parseHex(hexBox.Text)
		if parsed then
			h, s, v = parsed:ToHSV()
			changed(false)
		end
		hexBox.Text = toHex(color)
	end)

	local function setOpen(open)
		body.Visible = open
		divider.Visible = open
		tween(chevronSlot, FAST, { Rotation = open and 180 or 0 })
	end
	hoverable(header, frame, ui)
	header.Activated:Connect(function()
		if not ui.disabled then
			setOpen(not body.Visible)
		end
	end)
	return attachCommon(element, frame, tb, ui, function(disabled)
		frame.BackgroundTransparency = disabled and 0.5 or 0
		if disabled then
			setOpen(false)
		end
	end)
end

function Container:Section(cfg)
	if type(cfg) ~= "table" or cfg.en ~= nil then
		cfg = { Title = cfg }
	end
	local frame = make("Frame", {
		Name = "Section",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = self:_nextOrder(),
		Parent = self._holder,
	})
	pad(frame, 0, 6, 0, 0)
	list(frame, Vertical, 6)
	local header = make("TextButton", { Name = "Header", Size = UDim2.new(1, 0, 0, 28), LayoutOrder = 1, Parent = frame })
	pad(header, 4, 0, 4, 0)
	local collapsible = cfg.Collapsible ~= false
	local title = make("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, collapsible and -24 or 0, 1, 0),
		FontFace = Fonts.Bold,
		TextSize = T.Caption,
		TextColor3 = Theme.TextMuted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Parent = header,
	})
	local titleBind = bindText(title, "Text", cfg.Title or "", cfg.Vars)
	local chevronSlot
	if collapsible then
		chevronSlot = make("Frame", {
			Name = "Chevron",
			Size = UDim2.fromOffset(16, 16),
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, 0),
			Parent = header,
		})
		glyph("chevron", chevronSlot, Theme.TextMuted)
	end
	local body = make("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = 2,
		Parent = frame,
	})
	list(body, Vertical, S.sm)

	local section = setmetatable({
		_window = self._window,
		_scroller = self._scroller,
		_holder = body,
		_order = 0,
		Instance = frame,
	}, Container)
	local open = cfg.Opened ~= false
	function section:SetOpen(value)
		open = value == true
		body.Visible = open
		if chevronSlot then
			tween(chevronSlot, FAST, { Rotation = open and 0 or -90 })
		end
	end
	function section:SetTitle(src)
		titleBind.src = src
		renderBinding(titleBind)
	end
	function section:Destroy()
		frame:Destroy()
	end
	section:SetOpen(open)
	if collapsible then
		header.Activated:Connect(function()
			section:SetOpen(not open)
		end)
	end
	return section
end

--------------------------------------------------------------------------------
-- Root GUI and notifications
--------------------------------------------------------------------------------

local function viewport()
	local gui = Library._gui
	local size = gui and gui.AbsoluteSize or Vector2.zero
	if size.X < 100 or size.Y < 100 then
		local camera = workspace.CurrentCamera
		return camera and camera.ViewportSize or Vector2.new(1280, 720)
	end
	return size
end

local function ensureGui()
	if Library._gui and Library._gui.Parent then
		return Library._gui
	end
	local gui = make("ScreenGui", {
		Name = "Ferrite",
		ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 1000,
		IgnoreGuiInset = true,
	})
	pcall(function()
		gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	end)
	if syn and syn.protect_gui then
		pcall(syn.protect_gui, gui)
	end
	local mounted = false
	if type(gethui) == "function" then
		mounted = pcall(function()
			gui.Parent = gethui()
		end) and gui.Parent ~= nil
	end
	if not mounted then
		mounted = pcall(function()
			gui.Parent = game:GetService("CoreGui")
		end) and gui.Parent ~= nil
	end
	if not mounted then
		gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
	end
	Library._gui = gui

	local holder = make("Frame", {
		Name = "Notifications",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -16, 1, -16),
		Size = UDim2.new(1, -32, 1, -32),
		ZIndex = 100,
		Parent = gui,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(320, math.huge), Parent = holder })
	list(holder, Vertical, S.sm, Left, Bottom)
	Library._notifyHolder = holder
	Library._notifyOrder = 0
	return gui
end

function Library:Notify(cfg)
	cfg = cfg or {}
	ensureGui()
	local colors = { info = Theme.Info, success = Theme.Success, warning = Theme.Warning, error = Theme.Danger }
	local color = colors[cfg.Type or "info"] or Theme.Info
	local duration = cfg.Duration or 4
	Library._notifyOrder += 1

	local slot = make("Frame", {
		Name = "Notification",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = Library._notifyOrder,
		Parent = Library._notifyHolder,
	})
	local card = make("TextButton", {
		Name = "Card",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		Position = UDim2.fromOffset(340, 0),
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0,
		Parent = slot,
	})
	corner(card, R.md)
	stroke(card, Theme.Stroke, 1)
	pad(card, S.md, S.md, S.md, S.md)
	list(card, Vertical, 6)

	local top = make("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = AutoY, LayoutOrder = 1, Parent = card })
	list(top, Horizontal, 8, Left, Middle)
	local reserve = 8 + 8
	local iconSlot
	if cfg.Icon then
		iconSlot = make("Frame", { Name = "IconSlot", Size = UDim2.fromOffset(16, 16), LayoutOrder = 1, Parent = top })
		if makeIcon(iconSlot, cfg.Icon, 16, color) then
			reserve = 16 + 8
		else
			iconSlot:Destroy()
			iconSlot = nil
		end
	end
	if not iconSlot then
		local dot = make("Frame", {
			Name = "Dot",
			Size = UDim2.fromOffset(8, 8),
			BackgroundColor3 = color,
			BackgroundTransparency = 0,
			LayoutOrder = 1,
			Parent = top,
		})
		corner(dot, 4)
	end
	local title = make("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, -reserve, 0, 0),
		AutomaticSize = AutoY,
		TextWrapped = true,
		FontFace = Fonts.SemiBold,
		TextSize = T.Title,
		LayoutOrder = 2,
		Parent = top,
	})
	bindText(title, "Text", cfg.Title or "", cfg.Vars)
	if cfg.Content then
		local content = make("TextLabel", {
			Name = "Content",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = AutoY,
			TextWrapped = true,
			TextColor3 = Theme.TextMuted,
			LayoutOrder = 2,
			Parent = card,
		})
		bindText(content, "Text", cfg.Content, cfg.Vars)
	end
	local barTrack = make("Frame", {
		Name = "Progress",
		Size = UDim2.new(1, 0, 0, 2),
		BackgroundColor3 = Theme.Track,
		BackgroundTransparency = 0,
		LayoutOrder = 3,
		Parent = card,
	})
	corner(barTrack, 1)
	local barFill = make("Frame", {
		Name = "Fill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		Parent = barTrack,
	})
	corner(barFill, 1)

	local closed = false
	local handle = {}
	function handle:Close()
		if closed then
			return
		end
		closed = true
		tween(card, FAST, { Position = UDim2.fromOffset(340, 0) })
		task.delay(0.14, function()
			slot:Destroy()
		end)
	end
	card.Activated:Connect(function()
		handle:Close()
	end)
	tween(card, POP, { Position = UDim2.fromOffset(0, 0) })
	if duration > 0 then
		tween(barFill, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) })
		task.delay(duration, function()
			handle:Close()
		end)
	else
		barTrack.Visible = false
	end
	return handle
end

--------------------------------------------------------------------------------
-- Language
--------------------------------------------------------------------------------

function Library:SetLanguage(code, silent)
	local lang = code
	if code == nil or code == "auto" then
		if not Library._autoLanguage then
			Library._autoLanguage, Library.Region = detectLanguage()
		end
		lang = Library._autoLanguage
	end
	if not Strings[lang] then
		lang = "en"
	end
	Library.Language = lang
	Library.LanguageSetting = code or "auto"
	refreshLanguage()
	if not silent then
		Library:Notify({
			Title = "$language",
			Content = "$langChanged",
			Vars = { lang = LanguageNames[lang] },
			Type = "info",
			Duration = 3,
		})
	end
end

--------------------------------------------------------------------------------
-- Window
--------------------------------------------------------------------------------

local Window = {}
Window.__index = Window

function Window:_connect(signal, fn)
	local connection = signal:Connect(fn)
	table.insert(self._conns, connection)
	return connection
end

local function makeDraggable(window, handle, onBegin, onDelta)
	local active, origin = false, nil
	window:_connect(handle.InputBegan, function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			active = true
			origin = input.Position
			onBegin()
		end
	end)
	window:_connect(UserInputService.InputChanged, function(input)
		if active and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local delta = input.Position - origin
			onDelta(delta.X, delta.Y)
		end
	end)
	window:_connect(UserInputService.InputEnded, function(input)
		if active and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			active = false
		end
	end)
end

local function chromeButton(parent, kind, order, hoverColor)
	local button = make("TextButton", {
		Name = kind,
		Size = UDim2.fromOffset(32, 32),
		BackgroundColor3 = Theme.Element,
		LayoutOrder = order,
		Parent = parent,
	})
	button.BackgroundTransparency = 1
	corner(button, R.sm)
	local icon = glyph(kind, button, Theme.TextMuted)
	button.MouseEnter:Connect(function()
		button.BackgroundColor3 = hoverColor or Theme.ElementHover
		tween(button, FAST, { BackgroundTransparency = 0 })
		icon.SetColor(Theme.Text)
	end)
	button.MouseLeave:Connect(function()
		tween(button, FAST, { BackgroundTransparency = 1 })
		icon.SetColor(Theme.TextMuted)
	end)
	return button
end

function Window:SetToggleKey(key)
	self.ToggleKey = toKeyCode(key) or self.ToggleKey
end

function Window:Show()
	self.Visible = true
	self._root.Visible = true
	self._float.Visible = false
end

function Window:Hide(silent)
	self.Visible = false
	self._root.Visible = false
	self._float.Visible = true
	if not silent and not self._hintShown then
		self._hintShown = true
		Library:Notify({
			Title = self._titleSrc,
			Content = "$hiddenHint",
			Vars = { key = self.ToggleKey.Name },
			Type = "info",
			Duration = 5,
		})
	end
end

function Window:Toggle()
	if self.Visible then
		self:Hide()
	else
		self:Show()
	end
end

function Window:Notify(cfg)
	return Library:Notify(cfg)
end

function Window:SetLanguage(code)
	Library:SetLanguage(code)
end

function Window:SelectTab(tab)
	if self._active == tab then
		return
	end
	if self._active then
		self._active:_setActive(false)
	end
	self._active = tab
	tab:_setActive(true)
end

function Window:_applyCompact()
	local compact = self._root.AbsoluteSize.X < COMPACT_BELOW
	if self._compact == compact then
		return
	end
	self._compact = compact
	local width = compact and SIDEBAR_COMPACT_W or SIDEBAR_W
	self._sidebar.Size = UDim2.new(0, width, 1, 0)
	self._pages.Size = UDim2.new(1, -(width + S.sm), 1, 0)
	for _, tab in self._tabs do
		tab._label.Visible = not compact
	end
end

function Window:Destroy()
	for _, connection in self._conns do
		connection:Disconnect()
	end
	table.clear(self._conns)
	self._root:Destroy()
	self._float:Destroy()
	local index = table.find(Library._windows, self)
	if index then
		table.remove(Library._windows, index)
	end
end

local TabClass = setmetatable({}, { __index = Container })
TabClass.__index = TabClass

function TabClass:_setActive(active)
	self._page.Visible = active
	self._button.BackgroundTransparency = active and 0 or 1
	local iconColor = active and Theme.Accent or Theme.TextMuted
	if self._icon then
		self._icon.ImageColor3 = iconColor
	end
	if self._initial then
		self._initial.TextColor3 = iconColor
	end
	self._label.TextColor3 = active and Theme.Text or Theme.TextMuted
end

function TabClass:SetTitle(src)
	self._titleBind.src = src
	renderBinding(self._titleBind)
	self._headerBind.src = src
	renderBinding(self._headerBind)
end

function Window:Tab(cfg)
	cfg = cfg or {}
	local window = self
	local parent = cfg.Pinned and self._pinList or self._tabList

	local button = make("TextButton", {
		Name = "Tab",
		Size = UDim2.new(1, 0, 0, TAB_H),
		BackgroundColor3 = Theme.Element,
		LayoutOrder = #self._tabs + 1,
		Parent = parent,
	})
	button.BackgroundTransparency = 1
	corner(button, R.md)
	pad(button, 9, 0, 9, 0)
	list(button, Horizontal, 10, Left, Middle)
	local slot = make("Frame", { Name = "IconSlot", Size = UDim2.fromOffset(18, 18), LayoutOrder = 1, Parent = button })
	local icon = makeIcon(slot, cfg.Icon, 18, Theme.TextMuted)
	local initial
	if not icon then
		initial = make("TextLabel", {
			Name = "Initial",
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Fonts.Bold,
			TextColor3 = Theme.TextMuted,
			Parent = slot,
		})
		initial.Text = string.upper(firstChar(localize(cfg.Title or "?")))
		onLanguage(button, function()
			initial.Text = string.upper(firstChar(localize(cfg.Title or "?")))
		end)
	end
	local label = make("TextLabel", {
		Name = "Label",
		Size = UDim2.new(1, -28, 1, 0),
		TextColor3 = Theme.TextMuted,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 2,
		Parent = button,
	})
	local titleBind = bindText(label, "Text", cfg.Title or "", cfg.Vars)

	local page = make("ScrollingFrame", {
		Name = "Page",
		Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = AutoY,
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.Track,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Visible = false,
		Parent = self._pages,
	})
	pad(page, S.lg, S.lg, S.lg, S.lg)
	list(page, Vertical, S.sm)
	local header = make("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = 0,
		Parent = page,
	})
	list(header, Vertical, 2)
	pad(header, 0, 0, 0, 6)
	local heading = make("TextLabel", {
		Name = "Heading",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = AutoY,
		TextWrapped = true,
		FontFace = Fonts.Bold,
		TextSize = T.Heading,
		LayoutOrder = 1,
		Parent = header,
	})
	local headerBind = bindText(heading, "Text", cfg.Title or "", cfg.Vars)
	if cfg.Desc then
		local sub = make("TextLabel", {
			Name = "Sub",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = AutoY,
			TextWrapped = true,
			TextColor3 = Theme.TextMuted,
			LayoutOrder = 2,
			Parent = header,
		})
		bindText(sub, "Text", cfg.Desc, cfg.Vars)
	end

	local tab = setmetatable({
		_window = self,
		_scroller = page,
		_holder = page,
		_page = page,
		_button = button,
		_icon = icon,
		_initial = initial,
		_label = label,
		_titleBind = titleBind,
		_headerBind = headerBind,
		_order = 0,
		Instance = page,
	}, TabClass)

	button.MouseEnter:Connect(function()
		if window._active ~= tab then
			tween(button, FAST, { BackgroundTransparency = 0.6 })
		end
	end)
	button.MouseLeave:Connect(function()
		if window._active ~= tab then
			tween(button, FAST, { BackgroundTransparency = 1 })
		end
	end)
	button.Activated:Connect(function()
		window:SelectTab(tab)
	end)
	onAccent(function()
		if window._active == tab then
			tab:_setActive(true)
		end
	end)

	table.insert(self._tabs, tab)
	label.Visible = not self._compact
	if not self._active and not cfg.Pinned then
		self:SelectTab(tab)
	else
		tab:_setActive(false)
	end
	return tab
end

function Window:_buildLanguageTab()
	local tab = self:Tab({ Title = "$language", Icon = "globe", Pinned = true })
	local info
	local picker = tab:Dropdown({
		Title = "$language",
		Options = {
			{ Label = "$langAuto", Value = "auto" },
			{ Label = LanguageNames.en, Value = "en" },
			{ Label = LanguageNames.id, Value = "id" },
			{ Label = LanguageNames.th, Value = "th" },
			{ Label = LanguageNames.fil, Value = "fil" },
		},
		Default = Library.LanguageSetting,
		Callback = function(code)
			if code and code ~= Library.LanguageSetting then
				Library:SetLanguage(code)
				info.Binding.vars.region = Library.Region or "-"
				renderBinding(info.Binding)
			end
		end,
	})
	info = tab:Label({ Title = "$detected", Vars = { region = Library.Region or "-" } })
	return tab, picker
end

function Library:CreateWindow(cfg)
	cfg = cfg or {}
	if cfg.IconProvider then
		Library:SetIconProvider(cfg.IconProvider)
	end
	if cfg.Translations then
		Library:AddTranslations(cfg.Translations)
	end
	Library:SetLanguage(cfg.Language or "auto", true)
	local gui = ensureGui()

	local self = setmetatable({
		_conns = {},
		_tabs = {},
		_titleSrc = cfg.Title or "Ferrite",
		_hintShown = false,
		_compact = nil,
		Visible = true,
		ToggleKey = toKeyCode(cfg.ToggleKey) or Enum.KeyCode.RightShift,
	}, Window)

	local vp = viewport()
	local want = cfg.Size
	if typeof(want) == "UDim2" then
		want = Vector2.new(want.X.Offset, want.Y.Offset)
	end
	want = want or (IS_TOUCH and Vector2.new(540, 330) or Vector2.new(640, 420))
	local width = math.clamp(want.X, MIN_W, math.max(MIN_W, vp.X - 24))
	local height = math.clamp(want.Y, MIN_H, math.max(MIN_H, vp.Y - 24))

	local root = make("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(width, height),
		Position = UDim2.fromOffset(math.floor((vp.X - width) / 2), math.floor((vp.Y - height) / 2)),
		BackgroundColor3 = Theme.Window,
		BackgroundTransparency = 0,
		Active = true,
		ClipsDescendants = true,
		Parent = gui,
	})
	corner(root, R.lg)
	stroke(root, Theme.Stroke, 1)
	self._root = root

	-- Top bar
	local topbar = make("Frame", { Name = "Topbar", Size = UDim2.new(1, 0, 0, TOPBAR_H), Active = true, Parent = root })
	local brand = make("Frame", { Name = "Brand", Size = UDim2.new(1, -(3 * 32 + 2 * 4 + 16), 1, 0), Parent = topbar })
	pad(brand, S.lg, 0, 0, 0)
	list(brand, Horizontal, 10, Left, Middle)
	local brandReserve = 0
	local brandIconSlot = make("Frame", { Name = "IconSlot", Size = UDim2.fromOffset(22, 22), LayoutOrder = 1, Parent = brand })
	if makeIcon(brandIconSlot, cfg.Icon, 22, Theme.Accent) then
		brandReserve = 22 + 10
	else
		brandIconSlot:Destroy()
	end
	local brandText = make("Frame", {
		Name = "Text",
		Size = UDim2.new(1, -brandReserve, 0, 0),
		AutomaticSize = AutoY,
		LayoutOrder = 2,
		Parent = brand,
	})
	list(brandText, Vertical, 0)
	local titleLabel = make("TextLabel", {
		Name = "Title",
		Size = UDim2.new(1, 0, 0, 18),
		FontFace = Fonts.SemiBold,
		TextSize = T.Title,
		TextTruncate = Enum.TextTruncate.AtEnd,
		LayoutOrder = 1,
		Parent = brandText,
	})
	bindText(titleLabel, "Text", self._titleSrc, cfg.Vars)
	if cfg.Author then
		local authorLabel = make("TextLabel", {
			Name = "Author",
			Size = UDim2.new(1, 0, 0, 16),
			TextSize = T.Caption,
			TextColor3 = Theme.TextMuted,
			TextTruncate = Enum.TextTruncate.AtEnd,
			LayoutOrder = 2,
			Parent = brandText,
		})
		bindText(authorLabel, "Text", cfg.Author, cfg.Vars)
	end
	local controls = make("Frame", {
		Name = "Controls",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -S.sm, 0.5, 0),
		Size = UDim2.fromOffset(3 * 32 + 2 * 4, 32),
		Parent = topbar,
	})
	list(controls, Horizontal, 4, Left, Middle)
	local minimizeButton = chromeButton(controls, "minimize", 1)
	local maximizeButton = chromeButton(controls, "maximize", 2)
	local closeButton = chromeButton(controls, "close", 3, Theme.Danger)
	make("Frame", {
		Name = "Rule",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 1),
		BackgroundColor3 = Theme.Stroke,
		BackgroundTransparency = 0,
		Parent = topbar,
	})

	-- Body: sidebar + pages
	local body = make("Frame", {
		Name = "Body",
		Position = UDim2.fromOffset(0, TOPBAR_H),
		Size = UDim2.new(1, 0, 1, -TOPBAR_H),
		Parent = root,
	})
	pad(body, S.sm, S.sm, S.sm, 14)
	list(body, Horizontal, S.sm)
	local sidebar = make("Frame", {
		Name = "Sidebar",
		Size = UDim2.new(0, SIDEBAR_W, 1, 0),
		BackgroundColor3 = Theme.Sidebar,
		BackgroundTransparency = 0,
		LayoutOrder = 1,
		Parent = body,
	})
	corner(sidebar, R.md)
	pad(sidebar, S.sm, S.sm, S.sm, S.sm)
	local tabList = make("ScrollingFrame", {
		Name = "Tabs",
		Size = UDim2.new(1, 0, 1, -(TAB_H + S.sm)),
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = AutoY,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = sidebar,
	})
	list(tabList, Vertical, 4)
	local pinList = make("Frame", {
		Name = "Pinned",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, TAB_H),
		Parent = sidebar,
	})
	list(pinList, Vertical, 4)
	local pages = make("Frame", {
		Name = "Pages",
		Size = UDim2.new(1, -(SIDEBAR_W + S.sm), 1, 0),
		BackgroundColor3 = Theme.Content,
		BackgroundTransparency = 0,
		ClipsDescendants = true,
		LayoutOrder = 2,
		Parent = body,
	})
	corner(pages, R.md)
	self._sidebar, self._tabList, self._pinList, self._pages = sidebar, tabList, pinList, pages

	-- Resize grip sits in the free strip under the pages
	local grip = make("TextButton", {
		Name = "Grip",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -2, 1, -2),
		Size = UDim2.fromOffset(12, 12),
		ZIndex = 5,
		Parent = root,
	})
	local gripGlyph = glyph("grip", grip, Theme.TextFaint)
	gripGlyph.Holder.Size = UDim2.fromOffset(12, 12)

	-- Floating restore button (shown while the window is hidden)
	local float = make("TextButton", {
		Name = "Restore",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		Size = UDim2.fromOffset(44, 44),
		BackgroundColor3 = Theme.Element,
		BackgroundTransparency = 0,
		Visible = false,
		ZIndex = 50,
		Parent = gui,
	})
	corner(float, R.lg)
	stroke(float, Theme.Stroke, 1)
	if not makeIcon(float, cfg.Icon, 22, Theme.Accent) then
		local mark = make("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Fonts.Bold,
			TextSize = T.Heading,
			TextColor3 = Theme.Accent,
			Parent = float,
		})
		mark.Text = string.upper(firstChar(localize(self._titleSrc)))
	end
	self._float = float
	float.Activated:Connect(function()
		self:Show()
	end)

	-- Window behaviour
	makeDraggable(self, topbar, function()
		self._dragStart = root.Position
	end, function(dx, dy)
		local start = self._dragStart
		local x, y = clampWindowPosition(start.X.Offset + dx, start.Y.Offset + dy, root.AbsoluteSize.X, viewport())
		root.Position = UDim2.fromOffset(x, y)
	end)
	makeDraggable(self, grip, function()
		self._resizeStart = root.AbsoluteSize
		self._maximized = false
	end, function(dx, dy)
		local start = self._resizeStart
		local limit = viewport()
		local newWidth = math.clamp(start.X + dx, MIN_W, math.max(MIN_W, limit.X - root.Position.X.Offset - 8))
		local newHeight = math.clamp(start.Y + dy, MIN_H, math.max(MIN_H, limit.Y - root.Position.Y.Offset - 8))
		root.Size = UDim2.fromOffset(newWidth, newHeight)
	end)
	self:_connect(root:GetPropertyChangedSignal("AbsoluteSize"), function()
		self:_applyCompact()
	end)
	self:_connect(gui:GetPropertyChangedSignal("AbsoluteSize"), function()
		local limit = viewport()
		local size = root.AbsoluteSize
		local newWidth = math.min(size.X, math.max(MIN_W, limit.X - 16))
		local newHeight = math.min(size.Y, math.max(MIN_H, limit.Y - 16))
		root.Size = UDim2.fromOffset(newWidth, newHeight)
		local x, y = clampWindowPosition(root.Position.X.Offset, root.Position.Y.Offset, newWidth, limit)
		root.Position = UDim2.fromOffset(x, y)
	end)

	minimizeButton.Activated:Connect(function()
		self:Hide()
	end)
	maximizeButton.Activated:Connect(function()
		local limit = viewport()
		if self._maximized then
			self._maximized = false
			root.Size = self._restoreSize
			root.Position = self._restorePosition
		else
			self._maximized = true
			self._restoreSize = UDim2.fromOffset(root.AbsoluteSize.X, root.AbsoluteSize.Y)
			self._restorePosition = root.Position
			root.Size = UDim2.fromOffset(limit.X - 16, limit.Y - 16)
			root.Position = UDim2.fromOffset(8, 8)
		end
	end)
	closeButton.Activated:Connect(function()
		self:Destroy()
	end)
	self:_connect(UserInputService.InputBegan, function(input, processed)
		if processed or Library._capturing then
			return
		end
		if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == self.ToggleKey then
			self:Toggle()
		end
	end)

	table.insert(Library._windows, self)
	self:_applyCompact()
	if cfg.LanguageTab ~= false then
		self:_buildLanguageTab()
	end
	return self
end

function Library:Unload()
	for index = #Library._windows, 1, -1 do
		Library._windows[index]:Destroy()
	end
	if Library._gui then
		Library._gui:Destroy()
		Library._gui = nil
	end
	Bindings = {}
	LanguageListeners = {}
	Library._accentListeners = {}
end

local env = (type(getgenv) == "function" and getgenv()) or _G
if env.__FerriteUI and env.__FerriteUI ~= Library then
	pcall(function()
		env.__FerriteUI:Unload()
	end)
end
env.__FerriteUI = Library

return Library
