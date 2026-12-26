-- ChattRoom, step 4: chat icon and messenger window (3.3.5a)
local ART = "Interface\\AddOns\\ChattRoom\\"
local P = ChattRoom
local ROWS, ROWH, AREA, MAXTEXT = 7, 44, 258, 230
local MAXROWS, BW, lift = 15, 326, 0
local NAMES = setmetatable({ ["*guild"] = "Guild" }, { __index = function(_, key)
    if type(key) == "string" and key:match("^%*group") then return "Group" end
end })
local function Tag(conv)        -- who the group is named after, numbered from the second on
    if not (conv and conv.from) then return "" end
    return (conv.num or 1) > 1 and (conv.from .. " " .. conv.num) or conv.from
end
local RANKS = { leader = "Interface\\GroupFrame\\UI-Group-LeaderIcon" }
local menu, OpenMenu
local openedAt = 0
local GREEN = "3cd76e"        -- same green as the chat icon
local GAP = 10 * 60          -- seconds of silence before a new time label
local tab, selected, listOffset, msgOffset, typing = "recent", nil, 0, 0, false
local Refresh

local FONT = ART .. "fonts\\Roboto-Regular.ttf"
local hasFont = UIParent:CreateFontString():SetFont(FONT, 12)

local function UseFont(obj)
    if not hasFont then return end
    local _, size, flags = obj:GetFont()
    obj:SetFont(FONT, size, flags)
end

local function Text(parent, font, ...)
    local t = parent:CreateFontString(nil, "OVERLAY", font)
    t:SetPoint(...)
    t:SetJustifyH("LEFT")
    UseFont(t)
    return t
end

local function Fill(parent, r, g, b, a, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    ChattRoom.Paint(t, r, g, b, a)
    return t
end

local function Badge(parent, ...)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(16)
    f:SetHeight(16)
    f:SetPoint(...)
    local t = f:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints()
    t:SetTexture(ART .. "icons\\circle")
    t:SetVertexColor(0.9, 0.15, 0.15)
    f.num = Text(f, "GameFontHighlightSmall", "CENTER")
    f.num.keep = true
    function f:Set(n)
        if n and n > 0 then
            self.num:SetText(n > 9 and "9+" or n)
            self:Show()
        else
            self:Hide()
        end
    end
    f:Hide()
    return f
end

local function Friends()
    local token = {}
    for k, v in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do token[v] = k end
    for k, v in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do token[v] = k end
    local list, byName = {}, {}
    for i = 1, GetNumFriends() do
        local name, level, class, area, online = GetFriendInfo(i)
        if name then
            ChattRoomDB.classes = ChattRoomDB.classes or {}
            ChattRoomDB.classes[name] = token[class] or ChattRoomDB.classes[name]
            local f = { name = name, class = ChattRoomDB.classes[name], online = online,
                info = online and (level .. " " .. class .. " - " .. (area or "")) or "Offline" }
            table.insert(list, f)
            byName[name] = f
        end
    end
    table.sort(list, function(a, b)
        if not a.online ~= not b.online then return a.online and true or false end
        return a.name < b.name
    end)
    return list, byName
end

-- window
local win = CreateFrame("Frame", "ChattRoomWindow", UIParent)
win:Hide()
win:SetWidth(540)
win:SetHeight(360)
win:SetFrameStrata("HIGH")
win:SetToplevel(true)
win:EnableMouse(true)
win:SetMovable(true)
win:SetClampedToScreen(true)
win:RegisterForDrag("LeftButton")
win:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
win:SetBackdropColor(0.06, 0.07, 0.09, 0.96)
win:SetScript("OnDragStart", win.StartMoving)
win:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    self:SetUserPlaced(false)
    local point, _, rel, x, y = self:GetPoint()
    ChattRoomDB.winPos = { point, rel, x, y }
end)
table.insert(UISpecialFrames, "ChattRoomEscape")          -- Escape closes it
local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
close:SetPoint("TOPRIGHT", -6, -9)
close:SetFrameLevel(win:GetFrameLevel() + 10)

local FULL, SMALL = 540, 350
local listPane = CreateFrame("Frame", nil, win)
listPane:SetPoint("TOPLEFT")
listPane:SetWidth(196)
listPane:SetHeight(360)
local chat = CreateFrame("Frame", nil, win)
chat:SetPoint("TOPRIGHT")
chat:SetWidth(344)
chat:SetHeight(360)

local side = Fill(listPane, 1, 1, 1, 0.04, "BORDER")
side:SetPoint("TOPLEFT", 5, -5)
side:SetPoint("BOTTOMRIGHT", -2, 5)

local tabs = {}
local function MakeTab(key, label, x)
    local b = CreateFrame("Button", nil, listPane)
    b:SetWidth(78)
    b:SetHeight(26)
    b:SetPoint("TOPLEFT", x, -10)
    b.label = Text(b, "GameFontNormal", "CENTER")
    b.label:SetText(label)
    b.line = Fill(b, 0.15, 0.75, 0.35, 1, "ARTWORK")
    b.line:SetPoint("BOTTOMLEFT")
    b.line:SetPoint("BOTTOMRIGHT")
    b.line:SetHeight(2)
    b:SetScript("OnClick", function()
        tab, listOffset = key, 0
        if key == "friends" then ShowFriends() end
        Refresh()
    end)
    tabs[key] = b
end
MakeTab("recent", "Recent", 34)
MakeTab("friends", "Friends", 114)

local gear = CreateFrame("Button", nil, listPane)
gear:SetWidth(18)
gear:SetHeight(18)
gear:SetPoint("TOPLEFT", 12, -14)
local cog = gear:CreateTexture(nil, "ARTWORK")
cog:SetAllPoints()
cog:SetTexture(ART .. "icons\\gear")
cog:SetVertexColor(0.75, 0.78, 0.82)
gear:SetScript("OnEnter", function() cog:SetVertexColor(0.15, 0.85, 0.4) end)
gear:SetScript("OnLeave", function() cog:SetVertexColor(0.75, 0.78, 0.82) end)
gear:SetScript("OnClick", function() P.ToggleOptions() end)

local rows = {}
for i = 1, MAXROWS do
    local r = CreateFrame("Button", nil, listPane)
    r:SetWidth(186)
    r:SetHeight(ROWH)
    r:SetPoint("TOPLEFT", 8, -40 - (i - 1) * ROWH)
    r.sel = Fill(r, 1, 1, 1, 0.12)
    r.sel:SetAllPoints()
    local hl = Fill(r, 1, 1, 1, 0.07, "HIGHLIGHT")
    hl:SetAllPoints()
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetWidth(28)
    r.icon:SetHeight(28)
    r.icon:SetPoint("LEFT", 3, 0)
    r.name = Text(r, "GameFontNormal", "TOPLEFT", 36, -4)
    r.info = Text(r, "GameFontDisableSmall", "TOPLEFT", 36, -18)
    r.state = Text(r, "GameFontDisableSmall", "TOPLEFT", 36, -31)
    r.info:SetWidth(128)
    r.info:SetHeight(11)
    r.state:SetWidth(128)
    r.state:SetHeight(11)
    r.badge = Badge(r, "RIGHT", -3, 0)
    r.pin = Text(r, "GameFontDisableSmall", "TOPRIGHT", -6, -5)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    rows[i] = r
end

-- bordered header above the conversation
local function Panel(parent, r, g, b, a)
    local f = CreateFrame("Frame", nil, parent)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    f:SetBackdropColor(r, g, b, a)
    f:SetBackdropBorderColor(0.55, 0.48, 0.3)
    return f
end
local header = Panel(chat, 0.14, 0.15, 0.18, 1)
header:SetPoint("TOPLEFT", 4, -6)
header:SetWidth(334)
header:SetHeight(42)
local face = header:CreateTexture(nil, "ARTWORK")
face:SetWidth(30)
face:SetHeight(30)
face:SetPoint("LEFT", 7, 0)
local title = Text(header, "GameFontNormalLarge", "TOPLEFT", 44, -7)
local status = Text(header, "GameFontDisableSmall", "TOPLEFT", 44, -26)
local hint = Text(chat, "GameFontDisable", "CENTER", 0, 0)

local input = CreateFrame("EditBox", nil, chat)
input:SetPoint("BOTTOMLEFT", 8, 20)
input:SetWidth(326)
input:SetHeight(30)
input:SetAutoFocus(false)
input:SetFontObject(ChatFontNormal)
UseFont(input)
input:SetTextInsets(10, 32, 0, 0)
input:SetMaxBytes(256)
input:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
input:SetBackdropColor(0.14, 0.15, 0.18, 1)
input:SetScript("OnEditFocusGained", function() typing = true end)
input:SetScript("OnEditFocusLost", function() typing = false end)
input:SetScript("OnEscapePressed", input.ClearFocus)
-- hand a "/" line to the game's own chat box, then put that box back as it was
local function RunCommand(text)
    local eb = DEFAULT_CHAT_FRAME.editBox or ChatFrame1EditBox
    local kind, tell, chan = eb:GetAttribute("chatType"), eb:GetAttribute("tellTarget"),
        eb:GetAttribute("channelTarget")
    eb:SetText(text)
    ChatEdit_SendText(eb, 1)
    eb:SetText("")
    eb:SetAttribute("chatType", kind)
    eb:SetAttribute("tellTarget", tell)
    eb:SetAttribute("channelTarget", chan)
end
input:SetScript("OnEnterPressed", function(self)
    local text = self:GetText()
    if ChattRoomDB.commands ~= false and text:sub(1, 1) == "/" then
        self:SetText("")
        self:ClearFocus()
        RunCommand(text)
        return
    end
    if selected and text:match("%S") then
        local channel = "WHISPER"
        if selected == "*guild" then
            channel = IsInGuild() and "GUILD"
        elseif selected == P.CurrentGroup() then
            channel = select(2, IsInInstance()) == "pvp" and "BATTLEGROUND"
                or GetNumRaidMembers() > 0 and "RAID" or GetNumPartyMembers() > 0 and "PARTY"
        elseif NAMES[selected] then
            channel = false             -- an ended group: never send it anywhere
        end
        if not channel then
            UIErrorsFrame:AddMessage("ChattRoom: you are not in that chat", 1, 0.8, 0)
            return
        end
        P.sending = true
        SendChatMessage(text, channel, nil, channel == "WHISPER" and selected or nil)
        P.sending = nil
        self:SetText("")
        msgOffset = 0
    end
    self:ClearFocus()
end)
hooksecurefunc("ChatEdit_InsertLink", function(link)      -- shift-click item links
    if typing and link then input:Insert(link) end
end)

-- picker for raid icons and smileys
local picker = Panel(chat, 0.1, 0.11, 0.13, 1)
picker:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, 2)
picker:SetWidth(208)
picker:SetHeight(60)
picker:SetFrameLevel(chat:GetFrameLevel() + 8)
picker:EnableMouse(true)
picker:Hide()
local function Pick(code, texture, col, row)
    local b = CreateFrame("Button", nil, picker)
    b:SetWidth(20)
    b:SetHeight(20)
    b:SetPoint("TOPLEFT", 8 + col * 24, -8 - row * 24)
    b:SetNormalTexture(texture)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function()
        input:SetFocus()
        local text = input:GetText()
        local space = (text == "" or text:match("%s$")) and "" or " "
        input:Insert(space .. code .. " ")
    end)
end
for i, name in ipairs({ "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }) do
    Pick("{" .. name .. "}", "Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. i, i - 1, 0)
end
for i, e in ipairs({ { ":)", "smile" }, { ":D", "grin" }, { ":(", "sad" }, { ";)", "wink" },
    { ":P", "tongue" }, { ":O", "wow" }, { ":'(", "cry" }, { "<3", "heart" } }) do
    Pick(e[1], ART .. "icons\\e_" .. e[2], i - 1, 1)
end
local emoji = CreateFrame("Button", nil, input)
emoji:SetWidth(20)
emoji:SetHeight(20)
emoji:SetPoint("RIGHT", -6, 0)
emoji:SetNormalTexture(ART .. "icons\\e_smile")
emoji:SetScript("OnClick", function()
    if picker:IsShown() then picker:Hide() else picker:Show() end
end)

-- a click anywhere else closes the picker (and still does its normal job)
local wasDown
picker:SetScript("OnShow", function() wasDown = IsMouseButtonDown() end)
picker:SetScript("OnUpdate", function(self)
    local down = IsMouseButtonDown()
    if down and not wasDown and not MouseIsOver(self) and not MouseIsOver(emoji) then
        self:Hide()
    end
    wasDown = down
end)

-- live preview: shows smileys and raid icons before sending
local preview = CreateFrame("Frame", nil, chat)
preview:SetPoint("BOTTOMLEFT", input, "TOPLEFT", 0, 2)
preview:SetFrameLevel(chat:GetFrameLevel() + 5)
preview:Hide()
local pfill = P.MakeBubble(preview, "BORDER")
local ptext = Text(preview, "GameFontHighlight", "TOPLEFT", 12, -8)
ptext.keep = true
input:SetScript("OnTextChanged", function(self)
    local raw = self:GetText()
    local shown = P.Icons(raw)
    local h = 0
    if shown ~= raw then
        ptext:SetWidth(0)
        ptext:SetText(shown)
        if ptext:GetStringWidth() > MAXTEXT then ptext:SetWidth(MAXTEXT) end
        local w = math.max(math.min(ptext:GetStringWidth(), MAXTEXT) + 24, 48)
        h = ptext:GetHeight() + 16
        preview:SetWidth(w)
        preview:SetHeight(h)
        pfill:Fit(0, 0, w, h)
        pfill:Color(0.18, 0.2, 0.26, true)
        preview:Show()
    else
        preview:Hide()
    end
    local new = h > 0 and h + 4 or 0
    picker:SetPoint("BOTTOMRIGHT", input, "TOPRIGHT", 0, 2 + new)
    if new ~= lift then
        lift = new
        Refresh()
    end
end)

local function Resize(fs, size)
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags) end
end
local function FontSize() return (ChattRoomDB and ChattRoomDB.fontSize) or 12 end

-- conversation bubbles, newest at the bottom
local bubbles = {}
local function Bubble(i)
    if bubbles[i] then return bubbles[i] end
    local f = CreateFrame("Frame", nil, chat)
    f:SetFrameLevel(chat:GetFrameLevel())
    f.fill = P.MakeBubble(f, "BORDER")
    f.text = Text(f, "GameFontHighlight", "TOPLEFT", 0, 0)
    f.time = Text(f, "GameFontDisableSmall", "TOPLEFT", 0, 0)
    f.text.keep = true
    f.under = Text(f, "GameFontDisableSmall", "BOTTOMRIGHT", -6, 2)
    f.sender = Text(f, "GameFontHighlightSmall", "TOPLEFT", 0, 0)
    bubbles[i] = f
    return f
end

-- turn web addresses into links that can be right-clicked
local ENDINGS = { com = true, net = true, org = true, gg = true, io = true, ru = true, de = true,
    fr = true, uk = true, eu = true, tv = true, me = true, be = true, co = true, info = true }
local function Linkify(msg)
    return (msg:gsub("%S+", function(word)
        if word:find("|") then return end
        local url, tail = word:match("^(.-)([%.,!%?%)]*)$")
        local lower = url:lower()
        local ending = lower:match("^[%w%-%.]+%.(%a+)$") or lower:match("^[%w%-%.]+%.(%a+)[/:]")
        if lower:match("^https?://.") or lower:match("^www%..") or ENDINGS[ending or ""] then
            return "|cff6cc4ff|Hurl:" .. url .. "|h" .. url .. "|h|r" .. tail
        end
    end))
end

-- the whole bubble is clickable, so there is no second text layer to fall out of place
local function BubbleClick(self, button)
    local urls, first = {}, nil
    for full, link in self.shown:gmatch("(|c%x%x%x%x%x%x%x%x|H(.-)|h.-|h|r)") do
        if link:sub(1, 4) == "url:" then
            table.insert(urls, link:sub(5))
        else
            first = first or { link, full }
        end
    end
    if button == "RightButton" then
        if #urls > 0 then P.LinkMenu(urls) end
    elseif self.message.failed then
        P.Retry(self.name, self.message)
    elseif first then
        SetItemRef(first[1], first[2], button)
    end
end

local function ShowLinks(f, shown, m, x, y, w, h)
    if not shown:find("|H") then
        if f.hit then f.hit:Hide() end
        return
    end
    if not f.hit then
        f.hit = CreateFrame("Button", nil, f)
        f.hit:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        f.hit:SetScript("OnClick", BubbleClick)
    end
    f.hit.shown, f.hit.message, f.hit.name = shown, m, selected
    f.hit:ClearAllPoints()
    f.hit:SetPoint("TOPLEFT", f, "TOPLEFT", x, -y)
    f.hit:SetWidth(w)
    f.hit:SetHeight(h)
    f.hit:SetFrameLevel(f:GetFrameLevel() + 2)
    f.hit:Show()
end

local function ShowStatus(f, m, x, y, w, h)
    if not f.status then
        f.status = Text(f, "GameFontHighlightSmall", "TOPRIGHT", 0, 0)
        f.status:SetJustifyH("RIGHT")
        f.mark = Text(f, "GameFontNormalLarge", "TOPLEFT", 0, 0)
        f.mark:SetText("|cffff4040!|r")
        f.retry = CreateFrame("Button", nil, f)
        f.retry:SetScript("OnClick", function(self) P.Retry(self.name, self.message) end)
    end
    f.status:ClearAllPoints()
    f.status:SetPoint("TOPRIGHT", f, "TOPRIGHT", -4, -y - h - 2)
    f.status:SetWidth(BW - 8)
    if m.failed then
        f.status:SetText("|cffff4040Not delivered. " .. m.failed .. " Click to retry.|r")
        f.mark:ClearAllPoints()
        f.mark:SetPoint("TOPLEFT", f, "TOPLEFT", math.max(0, x - 12), -y - h / 2 + 8)
        f.mark:Show()
        f.retry:ClearAllPoints()
        f.retry:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
        f.retry:SetWidth(BW)
        f.retry:SetHeight(h + 28)
        f.retry:SetFrameLevel(f:GetFrameLevel())     -- stays under any links
        f.retry.name, f.retry.message = selected, m
        f.retry:Show()
    else
        f.status:SetText(m.notice and ("|cff9aa0aa" .. m.notice .. "|r") or "")
        f.mark:Hide()
        f.retry:Hide()
    end
end

local function DrawMessages(msgs)
    local used, n = 0, 0
    msgOffset = math.max(0, math.min(msgOffset, #msgs - 1))
    for i = #msgs - msgOffset, 1, -1 do
        local m = msgs[i]
        local f = Bubble(n + 1)
        f.text:SetWidth(0)
        Resize(f.text, FontSize())
        Resize(f.sender, 10 + math.min(FontSize() - 12, 2))
        local shown = P.Icons(Linkify(m.msg))
        f.text:SetNonSpaceWrap(true)
        f.text:SetText(shown)
        if f.text:GetStringWidth() > MAXTEXT then f.text:SetWidth(MAXTEXT) end
        local w = math.max(math.min(f.text:GetStringWidth(), MAXTEXT) + 24, 48)
        local h = f.text:GetHeight() + 16
        -- one time label per conversation, not one per message
        local before = msgs[i - 1]
        local top = (not before or m.t - before.t >= GAP) and 18 or 0
        local under = (i == #msgs and openedAt - m.t >= GAP) and 16 or 0
        -- name once per run: again after a time label, a new speaker or a rank change
        local named = m.who and (top > 0 or before.who ~= m.who or before.rank ~= m.rank)
        local head = named and 21 or 0
        local tail = m.failed and 28 or m.notice and 26 or 0
        if used + h + top + head + under + tail > AREA - lift then f:Hide() break end
        f:SetWidth(BW)
        local x = m.out and (BW - w) or 0
        f.fill:Fit(x, top + head, w, h)

        local c = ChatTypeInfo.WHISPER
        local k = m.out and 0.55 or 0.3
        f.fill:Color(c.r * k, c.g * k, c.b * k, true)
        f.text:ClearAllPoints()
        f.text:SetPoint("TOPLEFT", x + 12, -top - head - 8)
        ShowLinks(f, shown, m, x, top + head, w, h)
        ShowStatus(f, m, x, top + head, w, h)
        if named then
            local art = RANKS[m.rank] or (m.rank == "officer" and ART .. "icons\\star") or (m.rank == "member" and ART .. "icons\\dot")
            local c2 = RAID_CLASS_COLORS[m.class or ""] or { r = 1, g = 1, b = 1 }
            local side = m.out and "TOPRIGHT" or "TOPLEFT"
            f.sender:ClearAllPoints()
            f.sender:SetPoint(side, f, side, m.out and -4 or 4, -top - 1)
            f.sender:SetText((art and "|T" .. art .. ":18|t " or "") .. m.who)
            f.sender:SetTextColor(c2.r, c2.g, c2.b)
            f.sender:Show()
        else
            f.sender:Hide()
        end
        if top > 0 then
            local today = date("%d/%m", m.t) == date("%d/%m")
            f.time:ClearAllPoints()
            f.time:SetPoint("TOP", f, "TOP", 0, -3)
            f.time:SetText(date(today and "%H:%M" or "%d/%m %H:%M", m.t))
            f.time:Show()
        else
            f.time:Hide()
        end
        if under > 0 then
            local today = date("%d/%m", m.t) == date("%d/%m")
            f.under:ClearAllPoints()
            f.under:SetPoint(m.out and "BOTTOMRIGHT" or "BOTTOMLEFT", f, m.out and "BOTTOMRIGHT" or "BOTTOMLEFT", m.out and -6 or 6, 2)
            f.under:SetText(date(today and "%H:%M" or "%d/%m %H:%M", m.t))
            f.under:Show()
        else
            f.under:Hide()
        end
        f:SetHeight(h + top + head + under + tail)
        f:ClearAllPoints()
        f.y = 56 + lift + used
        f:SetPoint("BOTTOMLEFT", chat, "BOTTOMLEFT", 8, f.y)
        f:SetAlpha(1)
        f:Show()
        used, n = used + h + top + head + under + tail + 4, n + 1
    end
    for i = n + 1, #bubbles do bubbles[i]:Hide() end
end

-- chat icon under the social button
local chatIcon = CreateFrame("Button", "ChattRoomIcon", UIParent)
chatIcon:SetWidth(FriendsMicroButton:GetWidth())
chatIcon:SetHeight(FriendsMicroButton:GetHeight())
chatIcon:SetPoint("TOP", FriendsMicroButton, "BOTTOM", 0, -4)
chatIcon:SetNormalTexture(ART .. "icons\\chat")
chatIcon:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
chatIcon.badge = Badge(chatIcon, "TOPRIGHT", 5, 5)

local function Pins()
    ChattRoomDB.pins = ChattRoomDB.pins or {}
    local me = GetRealmName() .. "-" .. UnitName("player")
    ChattRoomDB.pins[me] = ChattRoomDB.pins[me] or {}
    return ChattRoomDB.pins[me]
end

function Refresh()
    if not ChattRoomDB then return end
    local book, channels = P.Book(), P.Channels()
    if selected and NAMES[selected] and not channels[selected] then selected = nil end
    local function Conv(key) return key and (channels[key] or book[key]) end
    if win:IsShown() and Conv(selected) then Conv(selected).unread = nil end
    local total = 0
    for _, person in pairs(book) do total = total + (person.unread or 0) end
    chatIcon.badge:Set(total)
    if P.OnUnread then P.OnUnread(total) end
    if not win:IsShown() then return end

    local friends, byName = Friends()
    local list, pins = friends, Pins()
    if tab == "friends" then
        table.sort(list, function(a, b)
            if (pins[a.name] or false) ~= (pins[b.name] or false) then return pins[a.name] == true end
            local x = book[a.name] and book[a.name].last or 0
            local y = book[b.name] and book[b.name].last or 0
            if x ~= y then return x > y end
            if (a.online and true or false) ~= (b.online and true or false) then return a.online and true or false end
            return a.name < b.name
        end)
    end
    if tab == "recent" then
        list = {}
        for name, person in pairs(book) do
            local last = person.msgs[#person.msgs]
            table.insert(list, { name = name, class = P.ClassOf(name), when = person.last,
                info = last and ((last.failed and "|cffff4040!|r " or "")
                    .. (last.out and "You: " or "") .. last.msg) or "" })
        end
        table.sort(list, function(a, b) return a.when > b.when end)
        -- current group and guild stay at the top, then earlier groups, newest first
        local top, old = {}, {}
        local current = P.CurrentGroup()
        local function Entry(key)
            local conv = channels[key]
            local last = conv.msgs[#conv.msgs]
            local tag
            if key == "*guild" then tag = GetGuildInfo("player") else tag = Tag(conv) end
            return { name = key, tag = tag or "", when = conv.last or 0,
                info = last and (last.who .. ": " .. last.msg) or "" }
        end
        if current then table.insert(top, Entry(current)) end
        local guild = channels["*guild"]
        if guild and (IsInGuild() or #guild.msgs > 0) then table.insert(top, Entry("*guild")) end
        for key in pairs(channels) do
            if key:match("^%*group") and key ~= current then table.insert(old, Entry(key)) end
        end
        table.sort(old, function(a, b) return a.when > b.when end)
        for _, e in ipairs(old) do table.insert(top, e) end
        for i, e in ipairs(top) do table.insert(list, i, e) end
    end
    listOffset = math.max(0, math.min(listOffset, #list - ROWS))
    for key, b in pairs(tabs) do
        if key == tab then b.line:Show() else b.line:Hide() end
    end
    for i, r in ipairs(rows) do
        local e = i <= ROWS and list[i + listOffset]
        if e then
            local person = Conv(e.name)
            P.SetAvatar(r.icon, e.class or (person and person.class), e.name)
            if NAMES[e.name] then
                r.icon:SetTexture(ART .. "icons\\" .. e.name:match("%a+"))
                r.icon:SetTexCoord(0, 1, 0, 1)
                r.icon:SetVertexColor(1, 1, 1)
                r.icon.letter:Hide()
            end
            r.name:SetText(NAMES[e.name] or e.name)
            local c = RAID_CLASS_COLORS[e.class or ""] or { r = 1, g = 0.82, b = 0 }
            if tab == "friends" and not e.online then c = { r = 0.5, g = 0.5, b = 0.5 } end
            r.name:SetTextColor(c.r, c.g, c.b)
            r.info:SetText(e.info)
            -- only friends have a known status
            local known = byName[e.name]
            if known and known.online then
                r.state:SetText("|cff" .. GREEN .. "Online|r")
            elseif known and tab == "recent" then
                r.state:SetText("Offline")
            else
                r.state:SetText("")
            end
            if NAMES[e.name] then       -- guild or inviter name, then the latest message
                r.info:SetText("|cff" .. GREEN .. (e.tag or "") .. "|r")
                r.state:SetText(e.info)
            end
            r.badge:Set(person and person.unread)
            if e.name == selected then r.sel:Show() else r.sel:Hide() end
            r.pin:SetText(tab == "friends" and pins[e.name] and "|cff" .. GREEN .. "Pin|r" or "")
            r:SetScript("OnClick", function(_, button)
                if button == "RightButton" then
                    OpenMenu(e.name, byName[e.name])
                else
                    menu:Hide()
                    P.Open(e.name)
                end
            end)
            r:Show()
        else
            r:Hide()
        end
    end

    local friend = selected and byName[selected]
    title:SetText(NAMES[selected] or selected or "Messages")
    if selected then
        P.SetAvatar(face, P.ClassOf(selected) or (friend and friend.class), selected)
        if NAMES[selected] then
            face:SetTexture(ART .. "icons\\" .. selected:match("%a+"))
            face:SetTexCoord(0, 1, 0, 1)
            face:SetVertexColor(1, 1, 1)
            face.letter:Hide()
        end
        face:Show()
    else
        face:Hide()
        if face.letter then face.letter:Hide() end
    end
    status:SetText(friend and (friend.online and ("|cff" .. GREEN .. "Online|r - " .. friend.info) or "Offline") or "")
    if selected == "*guild" then
        status:SetText(GetGuildInfo("player") or "Not in a guild")
    elseif NAMES[selected] then
        local kind = "Ended"
        if selected == P.CurrentGroup() then kind = GetNumRaidMembers() > 0 and "Raid" or "Party" end
        local tag = Tag(channels[selected])
        status:SetText(tag ~= "" and (kind .. " - " .. tag) or kind)
    end
    if selected then input:Show() else input:Hide() end
    local msgs = Conv(selected) and Conv(selected).msgs or {}
    hint:SetText(not selected and "Pick a chat on the left" or #msgs == 0 and "No messages yet" or "")
    DrawMessages(msgs)
end

win:EnableMouseWheel(true)
win:SetScript("OnMouseWheel", function(self, delta)
    local x = GetCursorPosition() / self:GetEffectiveScale()
    if listPane:IsShown() and x < self:GetLeft() + 196 then
        listOffset = listOffset - delta
    else
        msgOffset = msgOffset + delta
    end
    Refresh()
end)
win:SetScript("OnShow", function() openedAt = time() ShowFriends() Refresh() end)
win:SetScript("OnHide", function() input:ClearFocus() picker:Hide() end)

local handle = CreateFrame("Button", nil, win)
handle:SetPoint("RIGHT", win, "LEFT", 2, 0)
local SetArrow = P.StyleHandle(handle)

local slider = CreateFrame("Frame", nil, win)
slider:Hide()
local progress, goal = 0, 0             -- 0 = list open, 1 = closed
local function SetList(k)
    local shrink = math.max(0, (k - 0.4) / 0.6)
    win:SetWidth(FULL - (FULL - SMALL) * shrink)
    listPane:SetAlpha(math.max(0, 1 - k / 0.4))
    if k >= 0.4 then listPane:Hide() else listPane:Show() end
    SetArrow(k < 1)
end
slider:SetScript("OnUpdate", function(self, elapsed)
    local step = elapsed / 0.26
    if goal > progress then
        progress = math.min(goal, progress + step)
    else
        progress = math.max(goal, progress - step)
    end
    SetList(progress)
    if progress == goal then self:Hide() end
end)
handle:SetScript("OnClick", function()
    -- hold the right edge still, so the conversation doesn't jump
    local right, top = win:GetRight(), win:GetTop()
    if right then
        win:ClearAllPoints()
        win:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", right, top)
        ChattRoomDB.winPos = { "TOPRIGHT", "BOTTOMLEFT", right, top }
    end
    ChattRoomDB.listClosed = not ChattRoomDB.listClosed
    goal = ChattRoomDB.listClosed and 1 or 0
    slider:Show()
end)

local function Place()
    progress = ChattRoomDB.listClosed and 1 or 0
    goal = progress
    SetList(progress)
    win:ClearAllPoints()
    local p = ChattRoomDB and ChattRoomDB.winPos
    if p then win:SetPoint(p[1], UIParent, p[2], p[3], p[4]) else win:SetPoint("CENTER") end
end

local anim, at = CreateFrame("Frame"), 0
anim:Hide()
local function Animate(_, elapsed)
    at = math.min(at + elapsed, 0.22)
    local k = at / 0.22
    k = 1 - (1 - k) ^ 3                       -- quick start, soft landing
    local newest = bubbles[1]
    if newest and newest:IsShown() then
        local shift = (1 - k) * (newest:GetHeight() + 4)
        for i, f in ipairs(bubbles) do
            if f:IsShown() then
                f:ClearAllPoints()
                f:SetPoint("BOTTOMLEFT", chat, "BOTTOMLEFT", 8, f.y - shift)
                if i == 1 then f:SetAlpha(k) end
            end
        end
    end
    if at >= 0.22 then anim:Hide() end
end
anim:SetScript("OnUpdate", Animate)

local vis, want = 0, 0
local fader = CreateFrame("Frame")
fader:Hide()
local function Pose()
    local k = 1 - (1 - vis) ^ 3
    local p = ChattRoomDB.winPos or { "CENTER", "CENTER", 0, 0 }
    win:SetAlpha(k)
    win:ClearAllPoints()
    win:SetPoint(p[1], UIParent, p[2], p[3], p[4] - (1 - k) * 18)
end
fader:SetScript("OnUpdate", function(self, elapsed)
    local step = math.min(elapsed, 0.05) / 0.16
    if want == 1 then vis = math.min(1, vis + step) else vis = math.max(0, vis - step) end
    Pose()
    if vis == want then
        self:Hide()
        if want == 0 then win:Hide() end
    end
end)

-- stands in for the window so Escape can animate too
local esc = CreateFrame("Frame", "ChattRoomEscape", UIParent)
esc:Hide()

local function OpenWindow()
    if not win:IsShown() then
        vis = 0
        Place()
        Pose()
        win:Show()
    end
    want = 1
    esc:Show()
    fader:Show()
end
local function CloseWindow()
    want = 0
    esc:Hide()
    input:ClearFocus()
    fader:Show()
end
esc:SetScript("OnHide", function(self)
    if not self:IsShown() and want == 1 then CloseWindow() end
end)
close:SetScript("OnClick", CloseWindow)

function P.Open(name)
    if name == "*group" then name = P.CurrentGroup() end
    if name then selected, msgOffset = name, 0 end
    OpenWindow()
    Refresh()
end
function P.Viewing(name)
    if name == "*group" then name = P.CurrentGroup() end
    return win:IsShown() and want == 1 and selected == name
end
function P.OnWhisper(name, person, out)
    if not out and not P.Viewing(name) then person.unread = (person.unread or 0) + 1 end
    if out and P.Viewing(name) then
        msgOffset, at = 0, 0
        Refresh()
        anim:Show()
        Animate(anim, 0)
        return
    end
    Refresh()
end
P.Refresh = Refresh

chatIcon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
chatIcon:SetScript("OnClick", function(_, button)
    if button == "RightButton" then P.ClearMenu() return end
    if win:IsShown() and want == 1 then CloseWindow() else P.Open() end
end)

-- while the window is open, Enter types here instead of in the game chat
local focus = CreateFrame("Frame")
focus:Hide()
focus:SetScript("OnUpdate", function(self)
    self:Hide()
    if win:IsShown() and selected then input:SetFocus() end
end)
hooksecurefunc("ChatFrame_OpenChat", function(text)
    if win:IsShown() and selected and (not text or text == "") and ACTIVE_CHAT_EDIT_BOX then
        ChatEdit_DeactivateChat(ACTIVE_CHAT_EDIT_BOX)
        focus:Show()
    end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("FRIENDLIST_UPDATE")
events:RegisterEvent("PLAYER_GUILD_UPDATE")
events:RegisterEvent("GUILD_ROSTER_UPDATE")
events:SetScript("OnEvent", function() Refresh() end)

events:HookScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    chatIcon:SetWidth(FriendsMicroButton:GetWidth())
    chatIcon:SetHeight(FriendsMicroButton:GetHeight())
    if not hasFont then
        DEFAULT_CHAT_FRAME:AddMessage("ChattRoom: fonts\\Roboto-Regular.ttf not found, using the game font", 1, 0.8, 0)
    end
end)

-- right-click menu
menu = Panel(win, 0.1, 0.11, 0.13, 1)
menu:SetWidth(130)
menu:SetFrameLevel(win:GetFrameLevel() + 20)
menu:EnableMouse(true)
menu:Hide()
local items = {}
for i = 1, 4 do
    local b = CreateFrame("Button", nil, menu)
    b:SetWidth(120)
    b:SetHeight(20)
    b:SetPoint("TOPLEFT", 5, -5 - (i - 1) * 20)
    Fill(b, 0.24, 0.84, 0.43, 0.25, "HIGHLIGHT"):SetAllPoints()
    b.label = Text(b, "GameFontHighlightSmall", "LEFT", 6, 0)
    b:SetScript("OnClick", function(self)
        menu:Hide()
        self.run()
    end)
    items[i] = b
end

local function Confirm(key, text, action)
    StaticPopupDialogs[key] = { text = text, button1 = YES, button2 = NO,
        OnAccept = function(_, name) action(name) Refresh() end,
        timeout = 0, whileDead = 1, hideOnEscape = 1 }
end
Confirm("CHATTROOM_CLEARCHAT", "Delete your chat with %s?", function(name)
    if P.Channels()[name] then
        P.ClearChat(name)
        if not P.Channels()[name] and selected == name then selected = nil end
        msgOffset = 0
    elseif P.Book()[name] then
        local person = P.Book()[name]
        person.msgs, person.unread, msgOffset = {}, nil, 0
    end
end)
Confirm("CHATTROOM_UNFRIEND", "Remove %s from your friends?", function(name)
    Pins()[name] = nil
    RemoveFriend(name)
end)

-- "invite", "kick" or nothing, depending on your rank and whether they are with you
local function GroupAction(name)
    local raid, inside, rank = GetNumRaidMembers() > 0, false, 0
    for i = 1, GetNumRaidMembers() do
        local who, r = GetRaidRosterInfo(i)
        if who == name then inside, rank = true, r end
    end
    if not raid then
        for i = 1, GetNumPartyMembers() do
            if UnitName("party" .. i) == name then inside = true end
        end
    end
    if not raid and GetNumPartyMembers() == 0 then return "invite" end
    local lead, assist
    if raid then
        lead, assist = IsRaidLeader(), IsRaidOfficer()
    else
        lead = IsPartyLeader()
    end
    if not (lead or assist) then return end
    if not inside then return "invite" end
    if select(2, IsInInstance()) == "pvp" then return end
    if lead or rank == 0 then return "kick" end
end

function OpenMenu(name, friend)
    local pins = Pins()
    local list = {}
    if friend then
        table.insert(list, { pins[name] and "Unpin" or "Pin", function()
            local count = 0
            for _ in pairs(pins) do count = count + 1 end
            if pins[name] then
                pins[name] = nil
            elseif count < 5 then
                pins[name] = true
            else
                UIErrorsFrame:AddMessage("ChattRoom: you can pin up to 5 friends", 1, 0.8, 0)
            end
            Refresh()
        end })
    end
    if not NAMES[name] then
        local action = GroupAction(name)
        if action == "invite" then
            table.insert(list, { "Invite", function() InviteUnit(name) end })
        elseif action == "kick" then
            table.insert(list, { "Kick", function() UninviteUnit(name) end })
        end
        if not friend then
            table.insert(list, { "Add friend", function() AddFriend(name) end })
        end
    end
    table.insert(list, { "Clear chat", function() StaticPopup_Show("CHATTROOM_CLEARCHAT", name:match("^%*group") and ("Group " .. Tag(P.Channels()[name])) or NAMES[name] or name, nil, name) end })
    if friend then
        table.insert(list, { "Remove friend", function() StaticPopup_Show("CHATTROOM_UNFRIEND", name, nil, name) end })
    end
    for i, b in ipairs(items) do
        if list[i] then
            b.label:SetText(list[i][1])
            b.run = list[i][2]
            b:Show()
        else
            b:Hide()
        end
    end
    menu:SetHeight(10 + #list * 20)
    local x, y = GetCursorPosition()
    local scale = menu:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    menu:Show()
end

local wasDown
menu:SetScript("OnShow", function() wasDown = true end)
menu:SetScript("OnUpdate", function(self)
    local down = IsMouseButtonDown()
    if down and not wasDown and not MouseIsOver(self) then self:Hide() end
    wasDown = down
end)

-- resize grip
local ew, eh = 0, 0
local function ApplySize()
    FULL, SMALL, BW = 540 + ew, 350 + ew, 326 + ew
    AREA, MAXTEXT = 248 + eh, 230 + math.floor(ew * 0.7)
    ROWS = math.min(MAXROWS, math.floor((312 + eh) / ROWH))
    win:SetHeight(360 + eh)
    listPane:SetHeight(360 + eh)
    chat:SetHeight(360 + eh)
    chat:SetWidth(344 + ew)
    header:SetWidth(334 + ew)
    input:SetWidth(326 + ew)
    SetList(progress)
end

local grip = CreateFrame("Button", nil, win)
grip:SetWidth(12)
grip:SetHeight(12)
grip:SetPoint("BOTTOMRIGHT", -10, 6)
grip:SetFrameLevel(win:GetFrameLevel() + 15)
local mark = grip:CreateTexture(nil, "ARTWORK")
mark:SetAllPoints()
mark:SetTexture(ART .. "icons\\gripmark")
mark:SetVertexColor(0.75, 0.78, 0.82)
grip:SetScript("OnEnter", function() mark:SetVertexColor(0.24, 0.84, 0.43) end)
grip:SetScript("OnLeave", function() mark:SetVertexColor(0.75, 0.78, 0.82) end)

local function Stop(self)
    if not self:GetScript("OnUpdate") then return end
    self:SetScript("OnUpdate", nil)
    ChattRoomDB.extra = { ew, eh }
end
grip:SetScript("OnMouseDown", function(self)
    local left, top = win:GetLeft(), win:GetTop()
    win:ClearAllPoints()
    win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    ChattRoomDB.winPos = { "TOPLEFT", "BOTTOMLEFT", left, top }
    local scale = win:GetEffectiveScale()
    local sx, sy = GetCursorPosition()
    local bw, bh = ew, eh
    self:SetScript("OnUpdate", function()
        local x, y = GetCursorPosition()
        local nw = math.floor(math.max(0, math.min(360, bw + (x - sx) / scale)))
        local nh = math.floor(math.max(0, math.min(360, bh + (sy - y) / scale)))
        if nw ~= ew or nh ~= eh then
            ew, eh = nw, nh
            ApplySize()
            Refresh()
        end
    end)
end)
grip:SetScript("OnMouseUp", Stop)
grip:SetScript("OnHide", Stop)

events:HookScript("OnEvent", function(_, event)
    if event ~= "PLAYER_LOGIN" then return end
    local saved = ChattRoomDB.extra
    if saved then ew, eh = saved[1], saved[2] end
    ApplySize()
    Refresh()
end)

function P.ToggleWindow()
    if win:IsShown() and want == 1 then CloseWindow() else P.Open() end
end

function P.SetIcon(on)
    if on then chatIcon:Show() else chatIcon:Hide() end
end

function P.ResetWindow()
    ChattRoomDB.winPos, ChattRoomDB.extra, ChattRoomDB.listClosed = nil, nil, nil
    ew, eh = 0, 0
    ApplySize()
    Place()
    Refresh()
end

function P.ApplyFont()
    local size = FontSize()
    Resize(input, size)
    Resize(ptext, size)
    local extra = math.min(size - 12, 2)        -- the list has less room
    for _, r in ipairs(rows) do
        Resize(r.name, 12 + extra)
        Resize(r.info, 10 + extra)
        r.info:SetHeight(11 + math.max(extra, 0))
        Resize(r.state, 10 + extra)
        r.state:SetHeight(11 + math.max(extra, 0))
    end
    Refresh()
end

function P.ApplyScale()
    local new = (ChattRoomDB.uiScale or 100) / 100
    -- saved positions are in the window's own units, so convert them
    local at = ChattRoomDB.winPos
    local old = ChattRoomDB.winScale or 1
    if at then at[3], at[4] = at[3] * old / new, at[4] * old / new end
    ChattRoomDB.winScale = new
    win:SetScale(new)
    chatIcon:SetScale(new)
    if win:IsShown() then Place() end
end

local combat = CreateFrame("Frame")
combat:RegisterEvent("PLAYER_REGEN_DISABLED")
combat:SetScript("OnEvent", function()
    if ChattRoomDB and ChattRoomDB.closeCombat and win:IsShown() then CloseWindow() end
end)

-- right-click menu of the chat icon and minimap button
function P.ClearUnread()
    for _, list in ipairs({ P.Book(), P.Channels() }) do
        for _, conv in pairs(list) do conv.unread = nil end
    end
    Refresh()
end

local clear = Panel(UIParent, 0.06, 0.07, 0.09, 0.97)
clear:SetWidth(140)
clear:SetHeight(30)
clear:SetFrameStrata("DIALOG")
clear:SetClampedToScreen(true)
clear:EnableMouse(true)
clear:Hide()
local item = CreateFrame("Button", nil, clear)
item:SetWidth(130)
item:SetHeight(20)
item:SetPoint("CENTER")
Fill(item, 0.24, 0.84, 0.43, 0.25, "HIGHLIGHT"):SetAllPoints()
Text(item, "GameFontHighlightSmall", "LEFT", 6, 0):SetText("Clear notifications")
item:SetScript("OnClick", function()
    clear:Hide()
    P.ClearUnread()
end)
local held
clear:SetScript("OnShow", function() held = true end)
clear:SetScript("OnUpdate", function(self)          -- a click elsewhere closes it
    local down = IsMouseButtonDown()
    if down and not held and not MouseIsOver(self) then self:Hide() end
    held = down
end)
function P.ClearMenu()
    local x, y = GetCursorPosition()
    local scale = clear:GetEffectiveScale()
    clear:ClearAllPoints()
    clear:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)
    clear:Show()
end

-- "Copy link": addons can't reach the clipboard, so the address is shown selected
local copy = Panel(win, 0.1, 0.11, 0.13, 1)
copy:SetWidth(300)
copy:SetHeight(70)
copy:SetPoint("CENTER")
copy:SetFrameLevel(win:GetFrameLevel() + 25)
copy:EnableMouse(true)
copy:Hide()
Text(copy, "GameFontHighlightSmall", "TOPLEFT", 12, -12):SetText("Press Ctrl+C to copy, Escape to close")
local box = CreateFrame("EditBox", nil, copy)
box:SetPoint("BOTTOMLEFT", 12, 12)
box:SetWidth(276)
box:SetHeight(22)
box:SetAutoFocus(false)
box:SetFontObject(ChatFontNormal)
Fill(box, 1, 1, 1, 0.08):SetAllPoints()
box:SetTextInsets(4, 4, 0, 0)
box:SetScript("OnEscapePressed", function() copy:Hide() end)
box:SetScript("OnEnterPressed", function() copy:Hide() end)
box:SetScript("OnEditFocusLost", function() copy:Hide() end)
box:SetScript("OnTextChanged", function(self)        -- keep the address as it was
    if copy.url and self:GetText() ~= copy.url then
        self:SetText(copy.url)
        self:HighlightText()
    end
end)

function P.LinkMenu(urls)
    local count = math.min(#urls, #items)
    for i, b in ipairs(items) do
        local url = i <= count and urls[i]
        if url then
            b.label:SetText(count == 1 and "Copy link" or "Copy " .. url:gsub("^https?://", ""):sub(1, 14))
            b.run = function()
                copy.url = url
                copy:Show()
                box:SetText(url)
                box:SetFocus()
                box:HighlightText()
            end
            b:Show()
        else
            b:Hide()
        end
    end
    menu:SetHeight(10 + count * 20)
    local x, y = GetCursorPosition()
    local s = menu:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
    menu:Show()
end

P.Themed(win)
P.Themed(clear)
