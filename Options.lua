-- ChattRoom: options window, hotkey and minimap button (3.3.5a)
local ART = "Interface\\AddOns\\ChattRoom\\"
local FONT = ART .. "fonts\\Roboto-Regular.ttf"
local P = ChattRoom
local W, H = 360, 440
local refreshers = {}

local function Fill(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    ChattRoom.Paint(t, r, g, b, a)
    return t
end

local function Text(parent, size, r, g, b, ...)
    local t = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetFont(FONT, size)
    if not t:GetFont() then t:SetFont(STANDARD_TEXT_FONT, size) end
    t:SetTextColor(r, g, b)
    t:SetPoint(...)
    t:SetJustifyH("LEFT")
    return t
end

local function Circle(parent, size, layer)
    local t = parent:CreateTexture(nil, layer)
    t:SetTexture(ART .. "icons\\circle")
    t:SetWidth(size)
    t:SetHeight(size)
    return t
end

-- window
local win = CreateFrame("Frame", "ChattRoomOptions", UIParent)
win:Hide()
win:SetWidth(W)
win:SetHeight(H)
win:SetPoint("CENTER")
win:SetFrameStrata("HIGH")
win:SetToplevel(true)
win:EnableMouse(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:RegisterForDrag("LeftButton")
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", win.StopMovingOrSizing)
win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
win:SetBackdropColor(0.06, 0.07, 0.09, 0.97)
table.insert(UISpecialFrames, "ChattRoomOptions")

local logo = win:CreateTexture(nil, "ARTWORK")
logo:SetTexture(ART .. "icons\\chat")
logo:SetWidth(26)
logo:SetHeight(26)
logo:SetPoint("TOPLEFT", 16, -13)
Text(win, 15, 1, 1, 1, "TOPLEFT", 50, -19):SetText("ChattRoom settings")
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -6, -9)

-- tabs
local pages, tabs = {}, {}
local function Select(key)
    for _, refresh in ipairs(refreshers) do
        if ChattRoomDB then refresh() end
    end
    for k, page in pairs(pages) do
        if k == key then
            page:Show()
            tabs[k].line:Show()
            tabs[k].label:SetTextColor(1, 1, 1)
        else
            page:Hide()
            tabs[k].line:Hide()
            tabs[k].label:SetTextColor(0.55, 0.58, 0.64)
        end
    end
end
local function Tab(key, label, index)
    local b = CreateFrame("Button", nil, win)
    b:SetWidth(84)
    b:SetHeight(28)
    b:SetPoint("TOPLEFT", 12 + (index - 1) * 84, -48)
    b.label = Text(b, 12, 1, 1, 1, "CENTER")
    b.label:SetText(label)
    b.line = Fill(b, 0.24, 0.84, 0.43, 1, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT", 10, 0)
    b.line:SetPoint("BOTTOMRIGHT", -10, 0)
    b.line:SetHeight(2)
    Fill(b, 1, 1, 1, 0.05, "HIGHLIGHT"):SetAllPoints()
    b:SetScript("OnClick", function() Select(key) end)
    tabs[key] = b
    local page = CreateFrame("Frame", nil, win)
    page:SetPoint("TOPLEFT", 16, -86)
    page:SetPoint("BOTTOMRIGHT", -16, 14)
    pages[key] = page
    return page
end
local general = Tab("general", "General", 1)
local popups = Tab("popups", "Pop-ups", 2)
local window = Tab("window", "Chat window", 3)
local sounds = Tab("sounds", "Sounds", 4)
local rule = Fill(win, 1, 1, 1, 0.08, "ARTWORK")
rule:SetPoint("TOPLEFT", 12, -76)
rule:SetPoint("TOPRIGHT", -12, -76)
rule:SetHeight(1)

-- on/off switch
local function Switch(page, label, note, y, get, set)
    local row = CreateFrame("Button", nil, page)
    local tall = note and 38 or 28
    row:SetWidth(W - 32)
    row:SetHeight(tall)
    row:SetPoint("TOPLEFT", 0, y)
    Fill(row, 1, 1, 1, 0.04, "HIGHLIGHT"):SetAllPoints()
    if note then
        Text(row, 12, 1, 1, 1, "TOPLEFT", 6, -5):SetText(label)
        Text(row, 10, 0.55, 0.58, 0.64, "TOPLEFT", 6, -22):SetText(note)
    else
        Text(row, 12, 1, 1, 1, "LEFT", 6, 0):SetText(label)
    end
    local a = Circle(row, 18, "BORDER")
    a:SetPoint("RIGHT", -24, 0)
    local b = Circle(row, 18, "BORDER")
    b:SetPoint("RIGHT", -6, 0)
    local mid = row:CreateTexture(nil, "BORDER")
    mid:SetPoint("TOPLEFT", a, "TOP")
    mid:SetPoint("BOTTOMRIGHT", b, "BOTTOM")
    local knob = Circle(row, 14, "ARTWORK")
    local function Draw()
        local on = get()
        local r, g, bl = 0.25, 0.27, 0.32
        if on then r, g, bl = P.Accent() end
        a:SetVertexColor(r, g, bl)
        b:SetVertexColor(r, g, bl)
        mid:SetTexture(r, g, bl, 1)
        knob:ClearAllPoints()
        knob:SetPoint("CENTER", on and b or a, "CENTER")
    end
    row:SetScript("OnClick", function()
        set(not get())
        PlaySound("igMainMenuOptionCheckBoxOn")
        Draw()
    end)
    table.insert(refreshers, Draw)
end

local function Slider(page, key, label, low, high, step, default, suffix, y, release)
    local name = Text(page, 12, 1, 1, 1, "TOPLEFT", 6, y)
    name:SetText(label)
    local value = Text(page, 12, 0.24, 0.84, 0.43, "TOPRIGHT", -6, y)
    local s = CreateFrame("Slider", nil, page)
    s:SetOrientation("HORIZONTAL")
    s:SetWidth(W - 44)
    s:SetHeight(16)
    s:SetPoint("TOPLEFT", 6, y - 18)
    local track = Fill(s, 0.25, 0.27, 0.32, 1)
    track:SetPoint("LEFT")
    track:SetPoint("RIGHT")
    track:SetHeight(4)
    local done = Fill(s, 0.18, 0.68, 0.36, 1, "BORDER")
    done:SetPoint("LEFT")
    done:SetHeight(4)
    s:SetThumbTexture(ART .. "icons\\circle")
    local thumb = s:GetThumbTexture()
    thumb:SetWidth(14)
    thumb:SetHeight(14)
    s:SetMinMaxValues(low, high)
    s:SetValueStep(step)
    if release then s:SetScript("OnMouseUp", release) end
    local loading
    local function Draw(v)
        value:SetText(v .. suffix)
        done:SetWidth(math.max(0.1, (v - low) / (high - low) * (W - 58) + 7))
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Draw(v)
        if not loading then ChattRoomDB[key] = v end
    end)
    table.insert(refreshers, function()
        local v = ChattRoomDB[key] or default
        loading = true
        s:SetValue(v)
        loading = false
        Draw(v)
    end)
end

local function Button(page, label, width, point, x, y, action)
    local b = CreateFrame("Button", nil, page)
    b:SetWidth(width)
    b:SetHeight(26)
    b:SetPoint(point, x, y)
    Fill(b, 1, 1, 1, 0.09):SetAllPoints()
    Fill(b, 0.24, 0.84, 0.43, 0.25, "HIGHLIGHT"):SetAllPoints()
    b.label = Text(b, 12, 1, 1, 1, "CENTER")
    b.label:SetText(label)
    b:SetScript("OnClick", action)
    return b
end

-- minimap button: click for options, drag to move around the edge
local mini = CreateFrame("Button", "ChattRoomMinimapButton", Minimap)
mini:SetWidth(31)
mini:SetHeight(31)
mini:SetFrameStrata("MEDIUM")
mini:SetFrameLevel(8)
mini:RegisterForDrag("LeftButton")
mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
local icon = mini:CreateTexture(nil, "BACKGROUND")
icon:SetWidth(20)
icon:SetHeight(20)
icon:SetPoint("TOPLEFT", 6, -5)
icon:SetTexture(ART .. "icons\\chat")
local ring = mini:CreateTexture(nil, "OVERLAY")
ring:SetWidth(53)
ring:SetHeight(53)
ring:SetPoint("TOPLEFT")
ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- unread count, only needed when the icon under Social is off
local badge = CreateFrame("Frame", nil, mini)
badge:SetWidth(15)
badge:SetHeight(15)
badge:SetPoint("TOPRIGHT", 2, 2)
badge:SetFrameLevel(mini:GetFrameLevel() + 2)
local red = Circle(badge, 15, "ARTWORK")
red:SetPoint("CENTER")
red:SetVertexColor(0.9, 0.15, 0.15)
local count = Text(badge, 9, 1, 1, 1, "CENTER")
count.keep = true
badge:Hide()
local unread = 0
local function DrawBadge()
    if unread > 0 and ChattRoomDB and ChattRoomDB.icon == false then
        count:SetText(unread > 9 and "9+" or unread)
        badge:Show()
    else
        badge:Hide()
    end
end
function P.OnUnread(n)
    unread = n
    DrawBadge()
end

local function PlaceMini()
    local a = math.rad(ChattRoomDB.miniAngle or 200)
    mini:ClearAllPoints()
    mini:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
end
local function Follow()
    local mx, my = Minimap:GetCenter()
    local x, y = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ChattRoomDB.miniAngle = math.deg(math.atan2(y / scale - my, x / scale - mx))
    PlaceMini()
end
mini:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", Follow) end)
mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
mini:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
        GameTooltip:Hide()
        P.ClearMenu()
    else
        P.ToggleOptions()
    end
end)
mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("ChattRoom")
    GameTooltip:AddLine("Click: options. Right-click: clear notifications. Drag: move.", 1, 1, 1)
    GameTooltip:Show()
end)
mini:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- messenger hotkey (an override binding, so your own keybindings are not changed)
local hotkey = CreateFrame("Button", "ChattRoomHotkey", UIParent)
hotkey:Hide()
hotkey:SetScript("OnClick", function() P.ToggleWindow() end)
local waiting
local function Key()
    local k = ChattRoomDB.hotkey
    if k == nil then return "UP" end
    return k or nil
end
local function ApplyKey()
    if InCombatLockdown() then waiting = true return end
    waiting = nil
    ClearOverrideBindings(hotkey)
    if Key() then SetOverrideBindingClick(hotkey, true, Key(), "ChattRoomHotkey") end
end

local function ScaleOptions()
    win:SetScale((ChattRoomDB.uiScale or 100) / 100)
    win:ClearAllPoints()
    win:SetPoint("CENTER")
end

-- General tab
Switch(general, "Hide-chat handle", "Slider on the game chat's edge", 0,
    function() return ChattRoomDB.handle ~= false end,
    function(on) P.SetHandle(on) end)
Switch(general, "ChattRoom icon under Social", "The hotkey still opens the messenger", -44,
    function() return ChattRoomDB.icon ~= false end,
    function(on)
        ChattRoomDB.icon = on
        P.SetIcon(on)
        DrawBadge()
    end)
Switch(general, "Minimap button", "Without it, use /cr options", -88,
    function() return ChattRoomDB.minimap ~= false end,
    function(on)
        ChattRoomDB.minimap = on
        if on then mini:Show() else mini:Hide() end
    end)
-- applied when the mouse is released, so the window doesn't move under the cursor
Slider(general, "uiScale", "UI size", 80, 150, 5, 100, "%", -136, function()
    P.ApplyScale()
    ScaleOptions()
end)
Slider(general, "fontSize", "Font size", 10, 16, 1, 12, "", -178, function() P.ApplyFont() end)
Button(general, "Clear cache", W - 44, "TOP", 0, -232, function() StaticPopup_Show("CHATTROOM_CLEAR") end)
Button(general, "Reset all settings", W - 44, "TOP", 0, -266, function() StaticPopup_Show("CHATTROOM_RESET") end)

-- Pop-ups tab, in three sections
local sections, picks = {}, {}
local function Section(key)
    for k, f in pairs(sections) do
        if k == key then f:Show() else f:Hide() end
        picks[k].label:SetTextColor(k == key and 0.24 or 0.55, k == key and 0.84 or 0.58, k == key and 0.43 or 0.64)
    end
end
for i, info in ipairs({ { "style", "Look" }, { "group", "Group" }, { "whisper", "Whispers" },
    { "quiet", "Quiet" } }) do
    local key = info[1]
    picks[key] = Button(popups, info[2], 79, "TOPLEFT", (i - 1) * 83, 0, function() Section(key) end)
    local f = CreateFrame("Frame", nil, popups)
    f:SetPoint("TOPLEFT", 0, -34)
    f:SetPoint("BOTTOMRIGHT")
    sections[key] = f
end
local style = sections.style
Slider(style, "popMax", "Max pop-up lines", 1, 10, 1, 4, "", -2)
Slider(style, "popTime", "Fade time", 2, 30, 1, 6, " s", -42)
Slider(style, "popScale", "Pop-up size", 80, 150, 5, 100, "%", -82)
local function Highlight(key, label, y)
    Switch(style, label, nil, y,
        function() return ChattRoomDB[key] ~= false end,
        function(on) ChattRoomDB[key] = on end)
end
Highlight("hl_leader", "Highlight leader (gold)", -122)
Highlight("hl_assist", "Highlight assistant (silver)", -150)
Highlight("hl_warning", "Highlight raid warning (red)", -178)
local lock = Button(style, "Unlock to drag", 154, "TOPLEFT", 6, -214, function() P.Move() end)
Button(style, "Reset positions", 154, "TOPRIGHT", -6, -214, function() P.ResetPositions() end)
Button(style, "Test pop-ups", W - 44, "TOP", 0, -246, function() P.Test() end)
function P.OnMove(unlocked) lock.label:SetText(unlocked and "Lock positions" or "Unlock to drag") end

local function Flag(page, key, label, note, y)
    Switch(page, label, note, y,
        function() return ChattRoomDB[key] ~= false end,
        function(on) ChattRoomDB[key] = on end)
end
local MODES = { { "never", "Never" }, { "always", "Always" }, { "hidden", "Chat hidden" } }
local function Rules(page, key)
    Text(page, 12, 1, 1, 1, "TOPLEFT", 6, -6):SetText("Show pop-ups")
    local buttons = {}
    local function Draw()
        local now = ChattRoomDB[key .. "show"] or "hidden"
        for mode, b in pairs(buttons) do
            if mode == now then b.on:Show() else b.on:Hide() end
        end
    end
    for i, info in ipairs(MODES) do
        local mode = info[1]
        local b = Button(page, info[2], 104, "TOPLEFT", (i - 1) * 112, -28, function()
            ChattRoomDB[key .. "show"] = mode
            Draw()
        end)
        b.on = Fill(b, 0.18, 0.68, 0.36, 0.85, "BORDER")
        b.on:SetAllPoints()
        buttons[mode] = b
    end
    table.insert(refreshers, Draw)
    local note = Text(page, 10, 0.55, 0.58, 0.64, "TOPLEFT", 6, -60)
    note:SetText('"Chat hidden" means only while the game chat is hidden.')
    Flag(page, key .. "combat", "In combat", nil, -84)
    Flag(page, key .. "calm", "Out of combat", nil, -114)
end
Rules(sections.group, "group_")
Flag(sections.group, "group_urgent", "Leader and warnings in combat",
    "Shown even if In combat is off", -148)
Rules(sections.whisper, "whisper_")

do      -- click a sound to choose it and hear it
    local page, chosen = sections.whisper, {}
    Text(page, 12, 0.24, 0.84, 0.43, "TOPLEFT", 6, -150):SetText("Whisper sound (click to hear)")
    local function Draw()
        local now = ChattRoomDB.sound or "message_pop.mp3"
        for file, b in pairs(chosen) do
            if file == now then b.on:Show() else b.on:Hide() end
        end
    end
    for i, info in ipairs(P.SOUNDS) do
        local file = info[1]
        local b = Button(page, info[2], 104, "TOPLEFT", ((i - 1) % 3) * 112,
            -170 - math.floor((i - 1) / 3) * 24, function()
                ChattRoomDB.sound = file
                P.PlayChosen()
                Draw()
            end)
        b:SetHeight(21)
        b.on = Fill(b, 0.18, 0.68, 0.36, 0.85, "BORDER")
        b.on:SetAllPoints()
        chosen[file] = b
    end
    table.insert(refreshers, Draw)
end

local function Off(page, key, label, note, y)      -- switches that start off
    Switch(page, label, note, y,
        function() return ChattRoomDB[key] == true end,
        function(on) ChattRoomDB[key] = on end)
end
local quiet = sections.quiet
Off(quiet, "dnd", "Do Not Disturb", "No pop-ups or sounds. Messages are saved", 0)
Off(quiet, "autoreply", "Auto-reply to whispers", "Only while Do Not Disturb is on", -40)
Text(quiet, 12, 0.24, 0.84, 0.43, "TOPLEFT", 6, -88):SetText("Hide pop-ups inside")
Off(quiet, "hide_party", "Dungeons", nil, -106)
Off(quiet, "hide_raid", "Raids", nil, -134)
Off(quiet, "hide_pvp", "Battlegrounds", nil, -162)
Off(quiet, "hide_arena", "Arenas", nil, -190)
Section("style")

-- Chat window tab
Text(window, 12, 1, 1, 1, "TOPLEFT", 6, -7):SetText("Open / close hotkey")
local capture
local keyButton = Button(window, "UP", 130, "TOPRIGHT", -6, 0, function() end)
local help = Text(window, 10, 0.55, 0.58, 0.64, "TOPLEFT", 6, -36)
help:SetWidth(W - 44)
help:SetText("Click the box, then press a key. Escape cancels, right-click removes the hotkey. "
    .. "While this key is assigned here it does not do its normal game action.")
local function DrawKey() keyButton.label:SetText(Key() or "Not set") end
table.insert(refreshers, DrawKey)
local function StopCapture()
    capture = nil
    keyButton:EnableKeyboard(false)
    DrawKey()
end
local IGNORE = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true,
    LALT = true, RALT = true, UNKNOWN = true, ENTER = true, PRINTSCREEN = true }
keyButton:EnableKeyboard(false)
keyButton:SetScript("OnKeyDown", function(_, key)
    if not capture or IGNORE[key] then return end
    if key ~= "ESCAPE" then
        if IsShiftKeyDown() then key = "SHIFT-" .. key end
        if IsControlKeyDown() then key = "CTRL-" .. key end
        if IsAltKeyDown() then key = "ALT-" .. key end
        ChattRoomDB.hotkey = key
        ApplyKey()
    end
    StopCapture()
end)
keyButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
keyButton:SetScript("OnClick", function(self, mouse)
    if mouse == "RightButton" then
        ChattRoomDB.hotkey = false
        ApplyKey()
        StopCapture()
    else
        capture = true
        self:EnableKeyboard(true)
        self.label:SetText("Press a key...")
    end
end)
Button(window, "Reset window position and size", W - 44, "TOP", 0, -90, function() P.ResetWindow() end)

Switch(window, "Close when combat starts", nil, -128,
    function() return ChattRoomDB.closeCombat == true end,
    function(on) ChattRoomDB.closeCombat = on end)
Text(window, 12, 1, 1, 1, "TOPLEFT", 6, -172):SetText("Messages kept per chat")
local limits = {}
local function DrawLimits()
    for n, b in pairs(limits) do
        if n == (ChattRoomDB.histLimit or 200) then b.on:Show() else b.on:Hide() end
    end
end
for i, n in ipairs({ 50, 200, 500 }) do
    local b = Button(window, n, 104, "TOPLEFT", (i - 1) * 112, -192, function()
        ChattRoomDB.histLimit = n
        DrawLimits()
    end)
    b.on = Fill(b, 0.18, 0.68, 0.36, 0.85, "BORDER")
    b.on:SetAllPoints()
    limits[n] = b
end
table.insert(refreshers, DrawLimits)
local older = Text(window, 10, 0.55, 0.58, 0.64, "TOPLEFT", 6, -224)
older:SetWidth(W - 44)
older:SetText("A chat over the limit loses its oldest messages when its next message arrives.")

-- Sounds tab: the player's own files. Addons can't read folders, so names are typed in.
do
    local MAX = 8
    local rows = {}
    local function List()
        ChattRoomDB.customSounds = ChattRoomDB.customSounds or {}
        return ChattRoomDB.customSounds
    end
    local function Warn(text) UIErrorsFrame:AddMessage("ChattRoom: " .. text, 1, 0.8, 0) end

    Text(sounds, 12, 0.24, 0.84, 0.43, "TOPLEFT", 6, -6):SetText("Your own whisper sounds")
    local help = Button(sounds, "?", 22, "TOPRIGHT", -6, 0, function() end)
    help:SetHeight(22)
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Add your own sound")
        GameTooltip:AddLine("1. Put the file in ChattRoom\\sounds", 1, 1, 1)
        GameTooltip:AddLine("2. Restart WoW", 1, 1, 1)
        GameTooltip:AddLine("3. Type the file name, click Add", 1, 1, 1)
        GameTooltip:AddLine(".mp3, .wav or .ogg", 0.55, 0.58, 0.64)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", function() GameTooltip:Hide() end)

    local box = CreateFrame("EditBox", nil, sounds)
    box:SetPoint("TOPLEFT", 6, -30)
    box:SetWidth(240)
    box:SetHeight(26)
    box:SetAutoFocus(false)
    box:SetFontObject(ChatFontNormal)
    box:SetTextInsets(6, 6, 0, 0)
    box:SetMaxLetters(60)
    Fill(box, 1, 1, 1, 0.08):SetAllPoints()

    local function Draw()
        local list = List()
        for i, r in ipairs(rows) do
            local file = list[i]
            if file then
                r.pick.label:SetText(file)
                if ChattRoomDB.sound == file then r.pick.on:Show() else r.pick.on:Hide() end
                r.pick:Show()
                r.remove:Show()
            else
                r.pick:Hide()
                r.remove:Hide()
            end
        end
    end

    local function Add()
        local name = box:GetText():match("^%s*(.-)%s*$")
        local list = List()
        local ext = name:lower():match("%.(%w+)$")
        if name:find("[\\/|]") or not (ext == "mp3" or ext == "wav" or ext == "ogg") then
            Warn("type a file name ending in .mp3, .wav or .ogg")
            return
        end
        for _, file in ipairs(list) do
            if file:lower() == name:lower() then Warn("already added") return end
        end
        if #list >= MAX then Warn("you can add up to " .. MAX .. " sounds") return end
        table.insert(list, name)
        ChattRoomDB.sound = name
        P.PlayChosen()
        box:SetText("")
        box:ClearFocus()
        Draw()
    end
    Button(sounds, "Add", 74, "TOPRIGHT", -6, -30, Add)
    box:SetScript("OnEnterPressed", Add)
    box:SetScript("OnEscapePressed", box.ClearFocus)

    for i = 1, MAX do
        local y = -66 - (i - 1) * 26
        local r = {}
        r.pick = Button(sounds, "", 288, "TOPLEFT", 6, y, function()
            ChattRoomDB.sound = List()[i]
            P.PlayChosen()
            Draw()
        end)
        r.pick:SetHeight(23)
        r.pick.on = Fill(r.pick, 0.18, 0.68, 0.36, 0.85, "BORDER")
        r.pick.on:SetAllPoints()
        r.remove = Button(sounds, "X", 24, "TOPRIGHT", -6, y, function()
            local file = table.remove(List(), i)
            if ChattRoomDB.sound == file then ChattRoomDB.sound = nil end
            Draw()
        end)
        r.remove:SetHeight(23)
        rows[i] = r
    end
    Text(sounds, 10, 0.55, 0.58, 0.64, "TOPLEFT", 6, -282):SetText("Click a sound to hear it and use it.")
    table.insert(refreshers, Draw)
end

Switch(window, "Allow / commands", "Type /reload and others in the chat box", -250,
    function() return ChattRoomDB.commands ~= false end,
    function(on) ChattRoomDB.commands = on end)
do
    Text(window, 12, 1, 1, 1, "TOPLEFT", 6, -294):SetText("Close group chat")
    local picks = {}
    local function Draw()
        for mode, b in pairs(picks) do
            if mode == (ChattRoomDB.closeGroup or "never") then b.on:Show() else b.on:Hide() end
        end
    end
    for i, info in ipairs({ { "leave", "After leaving" }, { "reload", "After reload" }, { "never", "Never" } }) do
        local mode = info[1]
        local b = Button(window, info[2], 104, "TOPLEFT", (i - 1) * 112, -312, function()
            ChattRoomDB.closeGroup = mode
            Draw()
        end)
        b.on = Fill(b, 0.18, 0.68, 0.36, 0.85, "BORDER")
        b.on:SetAllPoints()
        picks[mode] = b
    end
    table.insert(refreshers, Draw)
end

do      -- theme picker
    Text(general, 12, 1, 1, 1, "TOPLEFT", 6, -298):SetText("Theme")
    local picks = {}
    local function Draw()
        for key, b in pairs(picks) do
            if key == (ChattRoomDB.theme or "dark") then b.on:Show() else b.on:Hide() end
        end
    end
    for i, info in ipairs({ { "dark", "Dark" }, { "blue", "Blue" }, { "purple", "Purple" },
        { "crimson", "Crimson" }, { "light", "Light" } }) do
        local key = info[1]
        local b = Button(general, info[2], 62, "TOPLEFT", (i - 1) * 66, -314, function()
            ChattRoomDB.theme = key
            for _, refresh in ipairs(refreshers) do refresh() end
            P.ApplyTheme()
        end)
        b:SetHeight(22)
        b.on = Fill(b, 0.18, 0.68, 0.36, 0.85, "BORDER")
        b.on:SetAllPoints()
        picks[key] = b
    end
    table.insert(refreshers, Draw)
end

StaticPopupDialogs["CHATTROOM_RESET"] = {
    text = "ChattRoom: reset all settings and reload the interface? Your chat history is kept.",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        for _, key in ipairs({ "popMax", "popTime", "popScale", "hl_leader", "hl_assist",
            "hl_warning", "popPos", "whisperPos", "handle", "icon", "minimap", "miniAngle",
            "hotkey", "winPos", "extra", "listClosed", "uiScale", "fontSize", "winScale",
            "group_show", "group_combat", "group_calm", "group_urgent",
            "whisper_show", "whisper_combat", "whisper_calm", "dnd", "autoreply", "hide_party",
            "hide_raid", "hide_pvp", "hide_arena", "closeCombat", "sound",
            "commands", "closeGroup", "theme" }) do
            ChattRoomDB[key] = nil
        end
        ReloadUI()
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

win:SetScript("OnShow", function()
    for _, refresh in ipairs(refreshers) do refresh() end
end)
win:SetScript("OnHide", function()
    StopCapture()
    P.Move(false)
end)
Select("general")

function P.ToggleOptions()
    if win:IsShown() then win:Hide() else win:Show() end
end

P.Themed(win)
local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if waiting then ApplyKey() end
        return
    end
    PlaceMini()
    if ChattRoomDB.minimap == false then mini:Hide() end
    P.SetIcon(ChattRoomDB.icon ~= false)
    ApplyKey()
    ScaleOptions()
    P.ApplyScale()
    P.ApplyFont()
    P.ApplyTheme()
end)

local previous = SlashCmdList["CHATTROOM"]
SlashCmdList["CHATTROOM"] = function(input)
    local cmd = (input or ""):lower():match("^(%S*)")
    if cmd == "options" then P.ToggleOptions() else previous(input) end
end
