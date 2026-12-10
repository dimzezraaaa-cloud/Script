local Services = setmetatable({}, {
    __index = function(_, serviceName)
        return cloneref(game:GetService(serviceName))
    end,
})

local Players = Services.Players
local UserInputService = Services.UserInputService
local Workspace = Services.Workspace
local TweenService = Services.TweenService
local RunService = Services.RunService
local ContentProvider = Services.ContentProvider
local LocalPlayer = Players.LocalPlayer

local App = require(game.ReplicatedStorage.ChessClient.App)
local VortexBot = require(game.ReplicatedStorage.Chess.VortexBot)
local BoardHelper = require(game.ReplicatedStorage.Chess.Engine)

-- SETTINGS
local PANEL_WIDTH = 220
local PANEL_HEIGHT = 116
local TITLE_HEIGHT = 26
local BOT_RATING = 1200

local ARROW_PARAM = 0.2
local RAINBOW_CYCLES_PER_SECOND = 0.2
local RAINBOW_FPS = 30
local REDRAW_COOLDOWN = 0.5

-- wind streaks on the arrow (white frames that travel forward, fade out, return from behind)
local WIND_STREAK_COUNT = 3
local WIND_TRANSPARENCY = 0.5      -- transparency while fully visible
local WIND_THICKNESS_PX = 2        -- thin line
local WIND_LENGTH = 0.28           -- streak length as a fraction of the arrow length
local WIND_CYCLES_PER_SECOND = 0.7 -- trips along the arrow per second
local WIND_FADE_IN = 0.2           -- share of the trip spent fading in at the back
local WIND_FADE_OUT = 0.3          -- share of the trip spent fading out at the front
local WIND_AUTO_DIRECTION = true   -- find the arrow head and move toward it
local WIND_REVERSE = false         -- used when the head isn't found, or when WIND_AUTO_DIRECTION is false
local WIND_DEBUG = false           -- true prints which arrow piece the streaks were attached to

local STROKE_ROTATION_TIME = 3

-- floating chess pieces inside the panel (decorative, clipped to the panel)
local PIECES = {
    { name = "King",   image = "rbxassetid://133008628824656" },
    { name = "Queen",  image = "rbxassetid://75180208780484" },
    { name = "Pawn",   image = "rbxassetid://111851101611099" },
    { name = "Bishop", image = "rbxassetid://16293438710" },
    { name = "Rook",   image = "rbxassetid://12705040502" },
    { name = "Knight", image = "rbxassetid://139556054457546" },
}
local PIECE_ROTATIONS = { 47, 43, 27, 53, 18, 32 }
local PIECE_SIZE = 24
local PIECE_LANES = 6                -- pieces rise in fixed columns so they never pile up
local PIECE_MAX_COUNT = 6
local PIECE_SPAWN_INTERVAL = 1.2     -- seconds between spawns
local PIECE_RISE_TIME_MIN = 9        -- seconds for one trip from bottom to top
local PIECE_RISE_TIME_MAX = 13
local PIECE_IMAGE_TRANSPARENCY = 0.5

local GREEN = Color3.fromRGB(45, 160, 85)
local RED = Color3.fromRGB(185, 55, 55)
local WHITE = Color3.fromRGB(255, 255, 255)
local BLACK = Color3.fromRGB(0, 0, 0)

local PANEL_COLOR = Color3.fromRGB(18, 18, 22)
local TITLE_COLOR = Color3.fromRGB(26, 26, 32)
local DIVIDER_COLOR = Color3.fromRGB(46, 46, 54)
local MUTED_TEXT = Color3.fromRGB(125, 125, 138)

-- STATE
local activeArrow = nil
local lastPlyCount = -1

local dragging = false
local dragStart = nil
local panelStartPos = nil
local dragInput = nil
local collapsed = false
local showArrow = true

-- HELPERS
local function rainbowColor(seconds)
    return Color3.fromHSV(
        (seconds * RAINBOW_CYCLES_PER_SECOND) % 1,
        1,
        1
    )
end

-- 0 at the very back and front of the trip, 1 in the middle; phase is 0..1
local function windVisibility(phase)
    local fadeIn = math.min(phase / WIND_FADE_IN, 1)
    local fadeOut = math.min((1 - phase) / WIND_FADE_OUT, 1)
    return math.min(fadeIn, fadeOut)
end

local function windTransparency(phase)
    return 1 - (1 - WIND_TRANSPARENCY) * windVisibility(phase)
end

local function destroyStroke(data)
    if not data then return end

    if data.tween then
        data.tween:Cancel()
    end

    if data.stroke then
        data.stroke:Destroy()
    end
end

local function createGradientStroke(parent, name, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Name = name
    stroke.Thickness = thickness
    stroke.Transparency = 0
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    stroke.Color = WHITE
    stroke.Parent = parent

    local gradient = Instance.new("UIGradient")
    gradient.Name = "BlackWhiteGradient"
    gradient.Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, BLACK),
        ColorSequenceKeypoint.new(0.5, WHITE),
        ColorSequenceKeypoint.new(1, BLACK)
    })
    gradient.Rotation = 0
    gradient.Parent = stroke

    local tween = TweenService:Create(
        gradient,
        TweenInfo.new(
            STROKE_ROTATION_TIME,
            Enum.EasingStyle.Linear,
            Enum.EasingDirection.InOut,
            -1,
            false
        ),
        {Rotation = 360}
    )

    tween:Play()

    return {
        stroke = stroke,
        gradient = gradient,
        tween = tween
    }
end

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "MoveAssist"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = LocalPlayer:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "MainPanel"
panel.AnchorPoint = Vector2.new(1, 1)
panel.Size = UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT)
panel.Position = UDim2.new(1, -12, 1, -12)
panel.BackgroundColor3 = PANEL_COLOR
panel.BackgroundTransparency = 0
panel.BorderSizePixel = 0
panel.Active = true
panel.ClipsDescendants = true
panel.Parent = gui

local panelCorner = Instance.new("UICorner")
panelCorner.CornerRadius = UDim.new(0, 6)
panelCorner.Parent = panel

local panelStroke = createGradientStroke(
    panel,
    "PanelAnimatedStroke",
    1.5
)

-- layer for the floating pieces; created first so it draws underneath everything else
local pieceLayer = Instance.new("Frame")
pieceLayer.Name = "PieceLayer"
pieceLayer.BackgroundTransparency = 1
pieceLayer.BorderSizePixel = 0
pieceLayer.Position = UDim2.fromOffset(0, TITLE_HEIGHT)
pieceLayer.Size = UDim2.new(1, 0, 1, -TITLE_HEIGHT)
pieceLayer.ClipsDescendants = true
pieceLayer.Parent = panel

-- TITLE BAR
local titleBar = Instance.new("Frame")
titleBar.Name = "TitleBar"
titleBar.Size = UDim2.new(1, 0, 0, TITLE_HEIGHT)
titleBar.BackgroundColor3 = TITLE_COLOR
titleBar.BorderSizePixel = 0
titleBar.Active = true
titleBar.Parent = panel

local titleCorner = Instance.new("UICorner")
titleCorner.CornerRadius = UDim.new(0, 6)
titleCorner.Parent = titleBar

-- squares off the bottom corners of the rounded title bar
local titleFiller = Instance.new("Frame")
titleFiller.Size = UDim2.new(1, 0, 0, 6)
titleFiller.Position = UDim2.new(0, 0, 1, -6)
titleFiller.BackgroundColor3 = TITLE_COLOR
titleFiller.BorderSizePixel = 0
titleFiller.Parent = titleBar

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -65, 1, 0)
title.Position = UDim2.fromOffset(10, 0)
title.BackgroundTransparency = 1
title.Font = Enum.Font.GothamBold
title.TextSize = 12
title.TextColor3 = Color3.fromRGB(230, 230, 236)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Text = "MOVE ASSIST"
title.Parent = titleBar

local close = Instance.new("TextButton")
close.Size = UDim2.fromOffset(24, TITLE_HEIGHT)
close.Position = UDim2.new(1, -24, 0, 0)
close.BackgroundTransparency = 1
close.Font = Enum.Font.GothamBold
close.TextSize = 13
close.TextColor3 = Color3.fromRGB(255, 100, 100)
close.Text = "X"
close.Parent = titleBar

local minimize = Instance.new("TextButton")
minimize.Size = UDim2.fromOffset(24, TITLE_HEIGHT)
minimize.Position = UDim2.new(1, -48, 0, 0)
minimize.BackgroundTransparency = 1
minimize.Font = Enum.Font.GothamBold
minimize.TextSize = 14
minimize.TextColor3 = WHITE
minimize.Text = "-"
minimize.Parent = titleBar

-- SECTION: MAIN
local function createDivider(y)
    local divider = Instance.new("Frame")
    divider.Size = UDim2.new(1, -16, 0, 1)
    divider.Position = UDim2.fromOffset(8, y)
    divider.BackgroundColor3 = DIVIDER_COLOR
    divider.BorderSizePixel = 0
    divider.Parent = panel
    return divider
end

local sectionLabel = Instance.new("TextLabel")
sectionLabel.Size = UDim2.new(1, -16, 0, 14)
sectionLabel.Position = UDim2.fromOffset(8, TITLE_HEIGHT + 6)
sectionLabel.BackgroundTransparency = 1
sectionLabel.Font = Enum.Font.GothamBold
sectionLabel.TextSize = 10
sectionLabel.TextColor3 = MUTED_TEXT
sectionLabel.TextXAlignment = Enum.TextXAlignment.Left
sectionLabel.Text = "MAIN"
sectionLabel.Parent = panel

createDivider(TITLE_HEIGHT + 22)

local status = Instance.new("TextLabel")
status.Name = "Status"
status.Size = UDim2.new(1, -16, 0, 22)
status.Position = UDim2.fromOffset(8, TITLE_HEIGHT + 26)
status.BackgroundTransparency = 1
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.TextColor3 = Color3.fromRGB(225, 225, 232)
status.TextXAlignment = Enum.TextXAlignment.Left
status.Text = "Join a Game"
status.Parent = panel

createDivider(TITLE_HEIGHT + 52)

-- SHOW ARROW SLIDER
local toggleArea = Instance.new("Frame")
toggleArea.Name = "ShowArrowArea"
toggleArea.Size = UDim2.new(1, -16, 0, 26)
toggleArea.Position = UDim2.fromOffset(8, TITLE_HEIGHT + 56)
toggleArea.BackgroundTransparency = 1
toggleArea.Parent = panel

local toggleLabel = Instance.new("TextLabel")
toggleLabel.Size = UDim2.new(1, -62, 1, 0)
toggleLabel.BackgroundTransparency = 1
toggleLabel.Font = Enum.Font.Gotham
toggleLabel.TextSize = 12
toggleLabel.TextColor3 = WHITE
toggleLabel.TextXAlignment = Enum.TextXAlignment.Left
toggleLabel.Text = "Show arrow"
toggleLabel.Parent = toggleArea

local slider = Instance.new("TextButton")
slider.Name = "ArrowSlider"
slider.Size = UDim2.fromOffset(48, 21)
slider.Position = UDim2.new(1, -48, 0.5, -10)
slider.BackgroundColor3 = GREEN
slider.BorderSizePixel = 0
slider.Text = ""
slider.AutoButtonColor = false
slider.Parent = toggleArea

local sliderCorner = Instance.new("UICorner")
sliderCorner.CornerRadius = UDim.new(0, 3)
sliderCorner.Parent = slider

local sliderKnob = Instance.new("Frame")
sliderKnob.Name = "SliderSegment"
sliderKnob.Size = UDim2.fromOffset(20, 15)
sliderKnob.Position = UDim2.fromOffset(3, 3)
sliderKnob.BackgroundColor3 = WHITE
sliderKnob.BorderSizePixel = 0
sliderKnob.Parent = slider

local knobCorner = Instance.new("UICorner")
knobCorner.CornerRadius = UDim.new(0, 2)
knobCorner.Parent = sliderKnob

local function updateSlider()
    TweenService:Create(
        slider,
        TweenInfo.new(0.2, Enum.EasingStyle.Quad),
        {
            BackgroundColor3 = showArrow and GREEN or RED
        }
    ):Play()

    TweenService:Create(
        sliderKnob,
        TweenInfo.new(0.2, Enum.EasingStyle.Quad),
        {
            Position = showArrow
                and UDim2.new(1, -23, 0, 3)
                or UDim2.fromOffset(3, 3)
        }
    ):Play()
end

updateSlider()

-- FLOATING PIECES
local activePieces = 0
local lastLane = nil

local function spawnPiece()
    local pieceData = PIECES[math.random(#PIECES)]

    -- pick a column different from the previous piece
    local lane = math.random(PIECE_LANES)
    if PIECE_LANES > 1 then
        while lane == lastLane do
            lane = math.random(PIECE_LANES)
        end
    end
    lastLane = lane

    local xScale = (lane - 0.5) / PIECE_LANES

    local piece = Instance.new("ImageLabel")
    piece.Name = "Piece" .. pieceData.name
    piece.BackgroundTransparency = 1
    piece.BorderSizePixel = 0
    piece.Image = pieceData.image
    piece.ImageTransparency = PIECE_IMAGE_TRANSPARENCY
    piece.AnchorPoint = Vector2.new(0.5, 0.5)
    piece.Size = UDim2.fromOffset(PIECE_SIZE, PIECE_SIZE)
    piece.Rotation = PIECE_ROTATIONS[math.random(#PIECE_ROTATIONS)]
    -- starts just below the bottom edge, ends just above the top edge
    piece.Position = UDim2.new(xScale, 0, 1, PIECE_SIZE)
    piece.Parent = pieceLayer

    activePieces += 1

    local riseTime = PIECE_RISE_TIME_MIN
        + math.random() * (PIECE_RISE_TIME_MAX - PIECE_RISE_TIME_MIN)

    local tween = TweenService:Create(
        piece,
        TweenInfo.new(riseTime, Enum.EasingStyle.Linear),
        {Position = UDim2.new(xScale, 0, 0, -PIECE_SIZE)}
    )

    tween.Completed:Connect(function()
        activePieces -= 1
        piece:Destroy()
    end)

    tween:Play()
end

task.spawn(function()
    while task.wait(PIECE_SPAWN_INTERVAL) do
        if not gui.Parent then break end

        if not collapsed and activePieces < PIECE_MAX_COUNT then
            spawnPiece()
        end
    end
end)

-- reports piece images that fail to load (shows in the F9 console)
task.spawn(function()
    local images = {}

    for _, pieceData in ipairs(PIECES) do
        table.insert(images, pieceData.image)
    end

    pcall(function()
        ContentProvider:PreloadAsync(images, function(assetId, fetchStatus)
            if fetchStatus ~= Enum.AssetFetchStatus.Success then
                warn("[MoveAssist] Piece image failed to load:", assetId, fetchStatus)
            end
        end)
    end)
end)

-- DRAG SUPPORT
titleBar.InputBegan:Connect(function(input)
    if input.UserInputType == Enum.UserInputType.MouseButton1
    or input.UserInputType == Enum.UserInputType.Touch then
        dragging = true
        dragStart = input.Position
        panelStartPos = panel.Position
        dragInput = input
    end
end)

UserInputService.InputChanged:Connect(function(input)
    if not dragging then return end

    if input.UserInputType == Enum.UserInputType.MouseMovement
    or input.UserInputType == Enum.UserInputType.Touch then

        if dragInput.UserInputType == Enum.UserInputType.Touch
        and input ~= dragInput then
            return
        end

        local delta = input.Position - dragStart

        panel.Position = UDim2.new(
            panelStartPos.X.Scale,
            panelStartPos.X.Offset + delta.X,
            panelStartPos.Y.Scale,
            panelStartPos.Y.Offset + delta.Y
        )
    end
end)

UserInputService.InputEnded:Connect(function(input)
    if input == dragInput
    or input.UserInputType == Enum.UserInputType.MouseButton1 then
        dragging = false
        dragInput = nil
    end
end)

-- MINIMIZE
minimize.MouseButton1Click:Connect(function()
    collapsed = not collapsed

    local height = collapsed and TITLE_HEIGHT or PANEL_HEIGHT

    TweenService:Create(
        panel,
        TweenInfo.new(0.2, Enum.EasingStyle.Quad),
        {Size = UDim2.fromOffset(PANEL_WIDTH, height)}
    ):Play()

    minimize.Text = collapsed and "+" or "-"
end)

-- KEYBIND
UserInputService.InputBegan:Connect(function(input, processed)
    if not processed and input.KeyCode == Enum.KeyCode.RightShift then
        gui.Enabled = not gui.Enabled
    end
end)

-- ARROW HELPERS
local function colorProperty(instance)
    if instance:IsA("ImageLabel")
    or instance:IsA("ImageButton") then
        return "ImageColor3"
    elseif instance:IsA("Frame") then
        return "BackgroundColor3"
    elseif instance:IsA("UIStroke") then
        return "Color"
    end

    return nil
end

local function makeSolid(instance)
    if instance:IsA("ImageLabel")
    or instance:IsA("ImageButton") then
        if instance.ImageTransparency < 1 then
            instance.ImageTransparency = 0
        end
    elseif instance:IsA("Frame") then
        if instance.BackgroundTransparency < 1 then
            instance.BackgroundTransparency = 0
        end
    elseif instance:IsA("UIStroke") then
        if instance.Transparency < 1 then
            instance.Transparency = 0
        end
    end
end

local function hasArrowInName(instance)
    local current = instance

    while current and current ~= game do
        if string.find(
            string.lower(current.Name),
            "arrow",
            1,
            true
        ) then
            return true
        end

        current = current.Parent
    end

    return false
end

local function snapshotDescendants(roots)
    local seen = {}

    for _, root in ipairs(roots) do
        for _, descendant in ipairs(root:GetDescendants()) do
            seen[descendant] = true
        end
    end

    return seen
end

local function gatherNewTargets(roots, before)
    local found = {}

    for _, root in ipairs(roots) do
        for _, descendant in ipairs(root:GetDescendants()) do
            if not before[descendant]
            and not descendant:IsDescendantOf(gui) then

                local property = colorProperty(descendant)

                if property then
                    table.insert(found, {
                        instance = descendant,
                        property = property
                    })
                end
            end
        end
    end

    return found
end

-- WIND EFFECT
local function clearWind(arrow)
    if not arrow then return end

    if arrow.windConnection then
        arrow.windConnection:Disconnect()
        arrow.windConnection = nil
    end

    if arrow.windStreaks then
        for _, streak in ipairs(arrow.windStreaks) do
            streak.frame:Destroy()
        end

        arrow.windStreaks = nil
    end
end

local function createWind(arrow)
    if not arrow or not arrow.targets then return end

    clearWind(arrow)

    -- AbsoluteSize / AbsolutePosition are only valid one frame after the GUI is created
    RunService.RenderStepped:Wait()

    if activeArrow ~= arrow or not gui.Parent then return end

    local function shapeScore(instance)
        local long = math.max(instance.AbsoluteSize.X, instance.AbsoluteSize.Y)
        local short = math.max(math.min(instance.AbsoluteSize.X, instance.AbsoluteSize.Y), 1)
        return long / short, long
    end

    -- the shaft is the most elongated piece (the head is close to square);
    -- pieces whose name (or an ancestor's) contains "arrow" come first
    local target = nil
    local targetNamed = false
    local targetAspect = -1
    local targetLength = -1

    for _, data in ipairs(arrow.targets) do
        local instance = data.instance

        if instance.Parent and instance:IsA("GuiObject") then
            local named = hasArrowInName(instance)
            local aspect, length = shapeScore(instance)
            local better = false

            if named ~= targetNamed then
                better = named
            elseif aspect > targetAspect + 0.01 then
                better = true
            elseif math.abs(aspect - targetAspect) <= 0.01 and length > targetLength then
                better = true
            end

            if better then
                target = instance
                targetNamed = named
                targetAspect = aspect
                targetLength = length
            end
        end
    end

    if not target then return end

    -- the streaks travel along the longer side of the shaft
    local alongX = target.AbsoluteSize.X >= target.AbsoluteSize.Y

    -- direction of travel: toward the arrow head, which is the piece whose center
    -- sits farthest from the shaft's center
    local reverse = WIND_REVERSE
    local headFound = false

    if WIND_AUTO_DIRECTION then
        local targetCenter = target.AbsolutePosition + target.AbsoluteSize / 2
        local headCenter = nil
        local farthest = 2

        for _, data in ipairs(arrow.targets) do
            local instance = data.instance

            if instance ~= target and instance.Parent and instance:IsA("GuiObject") then
                local center = instance.AbsolutePosition + instance.AbsoluteSize / 2
                local distance = (center - targetCenter).Magnitude

                if distance > farthest then
                    farthest = distance
                    headCenter = center
                end
            end
        end

        if headCenter then
            local angle = math.rad(target.AbsoluteRotation)
            local axis = alongX
                and Vector2.new(math.cos(angle), math.sin(angle))
                or Vector2.new(-math.sin(angle), math.cos(angle))

            reverse = (headCenter - targetCenter):Dot(axis) < 0
            headFound = true
        end
    end

    if WIND_DEBUG then
        print(
            "[MoveAssist] wind target:", target:GetFullName(),
            "| class:", target.ClassName,
            "| size:", target.AbsoluteSize,
            "| rotation:", target.AbsoluteRotation,
            "| alongX:", alongX,
            "| headFound:", headFound,
            "| reverse:", reverse
        )
    end

    local streaks = {}

    for index = 1, WIND_STREAK_COUNT do
        local frame = Instance.new("Frame")
        frame.Name = "MoveAssistWind"
        frame.BackgroundColor3 = WHITE
        frame.BackgroundTransparency = 1
        frame.BorderSizePixel = 0
        frame.AnchorPoint = Vector2.new(0.5, 0.5)
        frame.ZIndex = target.ZIndex + 1

        if alongX then
            frame.Size = UDim2.new(WIND_LENGTH, 0, 0, WIND_THICKNESS_PX)
        else
            frame.Size = UDim2.new(0, WIND_THICKNESS_PX, WIND_LENGTH, 0)
        end

        frame.Parent = target

        table.insert(streaks, {
            frame = frame,
            lane = index / (WIND_STREAK_COUNT + 1),
            offset = (index - 1) / WIND_STREAK_COUNT,
        })
    end

    arrow.windStreaks = streaks

    arrow.windConnection = RunService.RenderStepped:Connect(function()
        local now = os.clock()

        for _, streak in ipairs(streaks) do
            if streak.frame.Parent then
                local phase = (now * WIND_CYCLES_PER_SECOND + streak.offset) % 1
                local travel = reverse and (1 - phase) or phase
                local along = WIND_LENGTH / 2 + travel * (1 - WIND_LENGTH)

                if alongX then
                    streak.frame.Position = UDim2.fromScale(along, streak.lane)
                else
                    streak.frame.Position = UDim2.fromScale(streak.lane, along)
                end

                streak.frame.BackgroundTransparency = windTransparency(phase)
            end
        end
    end)
end

-- CORNER MANAGEMENT
local function applyCornerMode(arrow)
    if not arrow or not arrow.corners then return end

    for _, data in ipairs(arrow.corners) do
        local corner = data.instance

        if corner.Parent then
            if showArrow then
                corner.CornerRadius = UDim.new(0, 0)
            else
                corner.CornerRadius = data.original
            end
        end
    end
end

local function restoreCorners(arrow)
    if not arrow or not arrow.corners then return end

    for _, data in ipairs(arrow.corners) do
        if data.instance.Parent then
            data.instance.CornerRadius = data.original
        end
    end
end

-- DRAW ARROW
local function drawArrow(arrow)
    if not showArrow or not arrow then return end

    clearWind(arrow)

    local roots = {
        LocalPlayer:WaitForChild("PlayerGui"),
        Workspace
    }

    local before = snapshotDescendants(roots)

    pcall(function()
        App.board:setArrow(
            "best",
            arrow.from,
            arrow.to,
            rainbowColor(os.clock()),
            ARROW_PARAM
        )
    end)

    arrow.drawnAt = os.clock()

    local found = gatherNewTargets(roots, before)

    if #found == 0 then
        task.wait()
        found = gatherNewTargets(roots, before)
    end

    local named = {}

    for _, target in ipairs(found) do
        if hasArrowInName(target.instance) then
            table.insert(named, target)
        end
    end

    if #named > 0 then
        found = named
    end

    arrow.targets = found
    arrow.corners = {}

    local cornerSeen = {}

    for _, target in ipairs(found) do
        for _, child in ipairs(target.instance:GetDescendants()) do
            if child:IsA("UICorner")
            and not cornerSeen[child] then

                cornerSeen[child] = true

                table.insert(arrow.corners, {
                    instance = child,
                    original = child.CornerRadius
                })
            end
        end
    end

    applyCornerMode(arrow)
    createWind(arrow)

    if #found == 0 then
        arrow.unresolved = true
        warn("[MoveAssist] Arrow instances not found.")
    end
end

-- CLEAR ARROW
local function clearArrow()
    if activeArrow then
        clearWind(activeArrow)
        restoreCorners(activeArrow)
        activeArrow = nil
    end

    pcall(function()
        App.board:setArrow("best", nil)
    end)
end

-- SHOW ARROW TOGGLE
slider.MouseButton1Click:Connect(function()
    showArrow = not showArrow
    updateSlider()

    if not showArrow then
        pcall(function()
            App.board:setArrow("best", nil)
        end)

        if activeArrow then
            clearWind(activeArrow)
            restoreCorners(activeArrow)
            activeArrow.drawn = false
            activeArrow.targets = {}
            activeArrow.corners = {}
        end
    else
        if activeArrow then
            local arrow = activeArrow
            arrow.unresolved = false
            arrow.drawn = true
            drawArrow(arrow)
        end
    end
end)

-- CLOSE
close.MouseButton1Click:Connect(function()
    clearArrow()
    destroyStroke(panelStroke)
    gui:Destroy()
end)

-- RAINBOW LOOP
task.spawn(function()
    while task.wait(1 / RAINBOW_FPS) do
        if not gui.Parent then break end

        local arrow = activeArrow

        if arrow and showArrow and not arrow.unresolved then
            if not arrow.drawn then
                arrow.drawn = true
                drawArrow(arrow)
            end

            local color = rainbowColor(os.clock())
            local alive = 0

            for _, target in ipairs(arrow.targets) do
                local instance = target.instance

                if instance.Parent then
                    alive += 1
                    makeSolid(instance)

                    pcall(function()
                        instance[target.property] = color
                    end)
                end
            end

            if alive == 0
            and #arrow.targets > 0
            and os.clock() - arrow.drawnAt > REDRAW_COOLDOWN then
                arrow.drawn = false
            end
        end
    end
end)

-- MAIN LOOP
task.spawn(function()
    while task.wait(0.25) do
        if not gui.Parent then break end

        local session = App.session

        if not session
        or session.kind ~= "online"
        or session.over then

            status.Text = "Join a Game"
            clearArrow()
            lastPlyCount = -1

        elseif not session:isMyTurn() then

            if #session.ucis ~= lastPlyCount then
                clearArrow()
                lastPlyCount = -1
            end

            status.Text = "Wait for your turn"

        elseif #session.ucis ~= lastPlyCount then

            local success, bestMove = pcall(function()
                return VortexBot.think(
                    session.startFen,
                    table.clone(session.ucis),
                    {rating = BOT_RATING},
                    {}
                )
            end)

            if success
            and type(bestMove) == "string"
            and #bestMove >= 4 then

                local fromSquare = bestMove:sub(1, 2)
                local toSquare = bestMove:sub(3, 4)

                activeArrow = {
                    from = BoardHelper.algToIndex64(fromSquare),
                    to = BoardHelper.algToIndex64(toSquare),

                    targets = {},
                    corners = {},

                    drawn = false,
                    unresolved = false,
                    drawnAt = 0,

                    windStreaks = nil,
                    windConnection = nil,
                }

                lastPlyCount = #session.ucis
                status.Text = fromSquare .. " > " .. toSquare

                if showArrow then
                    local arrow = activeArrow
                    arrow.drawn = true
                    drawArrow(arrow)
                end

            else
                status.Text = "Move analysis failed"
                warn("[MoveAssist] VortexBot error:", bestMove)
            end
        end
    end
end)
