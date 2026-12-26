-- ChattRoom, step 1: slide the chat away, keep the social button (3.3.5a)
local DURATION, SLIDE = 0.25, 90     -- seconds, pixels
local GAP = 6                        -- space between chat and handle
local db, busy, ready, pending
local stashed, pinned = {}, {}
local holder = CreateFrame("Frame", nil, UIParent)
holder:SetAllPoints(UIParent)
local driver = CreateFrame("Frame")

local function Say(text)
    UIErrorsFrame:AddMessage("ChattRoom: " .. text, 1, 0.8, 0)
    DEFAULT_CHAT_FRAME:AddMessage("ChattRoom: " .. text, 1, 0.8, 0)
end

ChattRoom = ChattRoom or {}
local ART = "Interface\\AddOns\\ChattRoom\\"

-- class icon, or a grey circle with the first letter when the class is unknown
function ChattRoom.SetAvatar(tex, class, name)
    local c = CLASS_ICON_TCOORDS[class or ""]
    if not tex.letter then
        tex.letter = tex:GetParent():CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        tex.letter:SetPoint("CENTER", tex, "CENTER", 0, 0)
    end
    if c then
        tex:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        tex:SetTexCoord(unpack(c))
        tex:SetVertexColor(1, 1, 1)
        tex.letter:Hide()
    else
        tex:SetTexture(ART .. "icons\\circle")
        tex:SetTexCoord(0, 1, 0, 1)
        tex:SetVertexColor(0.32, 0.36, 0.43)
        -- first whole character, so accented and Cyrillic names work
        tex.letter:SetText((name or "?"):match("^[%z\1-\127\194-\244][\128-\191]*"))
        tex.letter:Show()
    end
end

-- slim pill with a chevron; returns a function that sets the direction
function ChattRoom.StyleHandle(b)
    b:SetWidth(16)
    b:SetHeight(64)
    local pill = b:CreateTexture(nil, "BACKGROUND")
    pill:SetAllPoints()
    pill:SetTexture(ART .. "icons\\pill")
    local icon = b:CreateTexture(nil, "OVERLAY")
    icon:SetWidth(14)
    icon:SetHeight(14)
    icon:SetPoint("CENTER")
    icon:SetTexture(ART .. "icons\\chevron")
    icon:SetVertexColor(0.75, 0.78, 0.82)
    b:SetScript("OnEnter", function() icon:SetVertexColor(0.15, 0.85, 0.4) end)
    b:SetScript("OnLeave", function() icon:SetVertexColor(0.75, 0.78, 0.82) end)
    return function(right)
        if right then icon:SetTexCoord(1, 0, 0, 1) else icon:SetTexCoord(0, 1, 0, 1) end
    end
end

local function GetPoints(f)
    local t = {}
    for i = 1, f:GetNumPoints() do t[i] = { f:GetPoint(i) } end
    return t
end

local function SetPoints(f, points, dx)
    f:ClearAllPoints()
    for _, p in ipairs(points) do
        f:SetPoint(p[1], p[2] or UIParent, p[3], p[4] + (dx or 0), p[5])
    end
end

-- freeze the social button where it is, so it doesn't move or hide with the chat
local function Pin(f)
    if not f or pinned[f] or not f:GetLeft() then return end
    pinned[f] = { parent = f:GetParent(), points = GetPoints(f),
        x = f:GetLeft(), y = f:GetBottom(), w = f:GetWidth(), h = f:GetHeight() }
    f:SetParent(UIParent)
end

local function HoldPins()
    for f, s in pairs(pinned) do
        f:ClearAllPoints()
        f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", s.x, s.y)
        f:SetWidth(s.w)
        f:SetHeight(s.h)
        f:SetAlpha(1)
    end
end

local function PinColumn()
    Pin(FriendsMicroButton)
    HoldPins()
end

local function Stash(f)
    if not f or pinned[f] or f:GetParent() == holder then return end
    stashed[f] = { f:GetParent(), f:GetFrameStrata(), f:GetFrameLevel() }
    f:SetParent(holder)
    f:SetFrameStrata(stashed[f][2])
end

-- typing boxes are cut loose from the chat windows once, and never moved again
local function DetachBoxes()
    for i = 1, (NUM_CHAT_WINDOWS or 10) + 10 do
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and eb:GetParent() ~= UIParent then
            eb:SetParent(UIParent)
            eb:SetFrameStrata("DIALOG")
            if eb ~= ACTIVE_CHAT_EDIT_BOX then eb:Hide() end
        end
    end
end

local function HideIdleBoxes()
    for i = 1, (NUM_CHAT_WINDOWS or 10) + 10 do
        local eb = _G["ChatFrame" .. i .. "EditBox"]
        if eb and eb ~= ACTIVE_CHAT_EDIT_BOX then eb:Hide() end
    end
end

local function StashChat()
    DetachBoxes()
    for i = 1, (NUM_CHAT_WINDOWS or 10) + 10 do
        local name = "ChatFrame" .. i
        Stash(_G[name])
        Stash(_G[name .. "Tab"])
    end
    Stash(GeneralDockManager)
    Stash(ChatFrameMenuButton)
end

-- moving the typing box between frames drops the keyboard cursor; give it back
local focuser = CreateFrame("Frame")
focuser:Hide()
local function Focus()
    local eb = ACTIVE_CHAT_EDIT_BOX
    if eb then
        eb:Show()
        eb:SetFocus()
    end
end
focuser:SetScript("OnUpdate", function(self)
    self:Hide()
    Focus()
end)

local function RestoreAll()
    for f, old in pairs(stashed) do
        f:SetParent(old[1])
        f:SetFrameStrata(old[2])
        f:SetFrameLevel(old[3])
    end
    wipe(stashed)
    for f, s in pairs(pinned) do
        f:SetParent(s.parent)
        SetPoints(f, s.points)
    end
    wipe(pinned)
    if GetCVar("chatStyle") == "im" and not ACTIVE_CHAT_EDIT_BOX then ChatEdit_DeactivateChat(ChatFrame1EditBox) end
    Focus()
    focuser:Show()      -- and once more on the next frame
end

-- the handle on the chat's right edge
local button = CreateFrame("Button", "ChattRoomToggle", UIParent)
button:SetFrameStrata("HIGH")
local SetArrow = ChattRoom.StyleHandle(button)
SetArrow(false)

local Run, Unhide

-- progress: 0 = chat fully shown, 1 = fully hidden
local function PlaceButton(progress, left, right, y)
    button:ClearAllPoints()
    if progress == 0 then
        button:SetPoint("LEFT", ChatFrame1, "RIGHT", GAP, 0)
    else
        local open = right + GAP
        local social = FriendsMicroButton and FriendsMicroButton:GetCenter()
        local closed = social and (social - 8) or (left - 32)
        button:SetPoint("LEFT", UIParent, "BOTTOMLEFT",
            open + (closed - open) * progress, y)
    end
    SetArrow(progress == 1)
end

function Run(hide, instant)
    if busy then return end
    local points = GetPoints(ChatFrame1)
    local left, right = ChatFrame1:GetLeft(), ChatFrame1:GetRight()
    local _, y = ChatFrame1:GetCenter()
    if not left then return end
    busy = true

    PinColumn()
    StashChat()
    if hide then HideIdleBoxes() end
    holder:Show()

    local t = instant and DURATION or 0
    local function Step(_, elapsed)
        t = math.min(t + (elapsed or 0), DURATION)
        local k = t / DURATION
        k = k * k * (3 - 2 * k)                  -- ease in and out
        local progress = hide and k or 1 - k
        SetPoints(ChatFrame1, points, -SLIDE * progress)
        holder:SetAlpha(1 - progress)
        HoldPins()
        PlaceButton(progress, left, right, y)
        if t >= DURATION then
            driver:SetScript("OnUpdate", nil)
            SetPoints(ChatFrame1, points)
            if hide then holder:Hide() else RestoreAll() end
            busy = false
            Unhide()
            if pending then      -- Enter was pressed while chat was closing
                pending = nil
                if db.hidden then db.hidden = false Run(false) end
            end
        end
    end
    driver:SetScript("OnUpdate", Step)
    Step()
end

local function Toggle()
    if not ready or busy then return end
    if db.handle == false then
        Say("the hide-chat handle is off (see /cr options)")
        return
    end
    db.hidden = not db.hidden
    Run(db.hidden)
end
button:SetScript("OnClick", Toggle)

-- with the handle switched off, the game chat is always shown
function Unhide()
    if ready and db.handle == false and db.hidden and not busy then
        db.hidden = false
        Run(false)
    end
end

function ChattRoom.SetHandle(on)
    if not db then return end
    db.handle = on
    if on then
        button:Show()
    else
        button:Hide()
        pending = nil
        Unhide()
    end
end

local linger = 0
local hover = CreateFrame("Frame")
hover:SetScript("OnUpdate", function(_, elapsed)
    local over = busy or MouseIsOver(button)
        or (db and not db.hidden and MouseIsOver(ChatFrame1, 30, -10, -35, GAP + 20))
    if over then linger = 2.3 else linger = math.max(0, linger - elapsed) end
    button:SetAlpha(math.min(1, linger / 0.3))
end)

SLASH_CHATTROOM1 = "/chattroom"
SLASH_CHATTROOM2 = "/cr"
SlashCmdList["CHATTROOM"] = Toggle

-- settings saved under the old name (PhoneChat) carry over
local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:SetScript("OnEvent", function(self, _, addon)
    if addon ~= "ChattRoom" then return end
    self:UnregisterEvent("ADDON_LOADED")
    ChattRoomDB = ChattRoomDB or PhoneChatDB or {}
    ChattRoomDB.phoneSize = nil
end)

local function Reapply()
    if ready then DetachBoxes() end
    if ready and db.hidden and not busy then
        StashChat()
        HoldPins()
    end
end

button:RegisterEvent("PLAYER_LOGIN")
button:RegisterEvent("PLAYER_ENTERING_WORLD")
button:SetScript("OnEvent", function(self, event)
    if event ~= "PLAYER_LOGIN" then Reapply() return end
    ChattRoomDB = ChattRoomDB or {}
    db = ChattRoomDB
    PlaceButton(0)
    if db.handle == false then
        db.hidden = false
        button:Hide()
    end
    -- wait a moment so the game has positioned the chat
    local waited = 0
    driver:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 1 then return end
        driver:SetScript("OnUpdate", nil)
        ready = true
        DetachBoxes()
        if not db.hidden and GetCVar("chatStyle") == "im" then
            ChatEdit_DeactivateChat(ChatFrame1EditBox)
        end
        if db.hidden then Run(true, true) end
        Say("v0.34 loaded")
    end)
    for _, fn in ipairs({ "FCF_DockUpdate", "FCFDock_UpdateTabs", "FCF_OpenTemporaryWindow" }) do
        if _G[fn] then hooksecurefunc(fn, Reapply) end
    end
    -- checked one frame later, in case the messenger window took the key
    local later = CreateFrame("Frame")
    later:Hide()
    later:SetScript("OnUpdate", function(self)
        self:Hide()
        if not ACTIVE_CHAT_EDIT_BOX or not db.hidden then return end
        if busy then
            pending = true
        else
            Toggle()
        end
    end)
    -- Enter (or /r, or clicking a name) opens chat and keeps it open
    hooksecurefunc("ChatEdit_ActivateChat", function()
        if ready and db.hidden then later:Show() end
    end)
    hooksecurefunc("ChatEdit_DeactivateChat", function(eb)
        local window = eb.chatFrame
        if db.hidden or (window and not window:IsVisible()) then eb:Hide() end
    end)
end)
