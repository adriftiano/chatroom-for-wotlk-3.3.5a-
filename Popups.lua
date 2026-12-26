-- ChattRoom: chat-bubble pop-ups while chat is hidden (3.3.5a)
local ART = "Interface\\AddOns\\ChattRoom\\"
local MAXTEXT, CORNER = 230, 11
local pool = {}
ChattRoom = ChattRoom or {}

local EVENTS = {
    CHAT_MSG_PARTY = "normal", CHAT_MSG_PARTY_LEADER = "leader",
    CHAT_MSG_RAID = "normal", CHAT_MSG_RAID_LEADER = "leader",
    CHAT_MSG_RAID_WARNING = "warning", CHAT_MSG_WHISPER = "normal",
    CHAT_MSG_BATTLEGROUND = "normal", CHAT_MSG_BATTLEGROUND_LEADER = "leader",
}
local BORDER = {
    leader = { 1, 0.82, 0 }, assist = { 0.85, 0.9, 0.95 }, warning = { 1, 0.1, 0.1 },
}

local function Setting(key, default)
    return (ChattRoomDB and ChattRoomDB[key]) or default
end

-- two separate stacks: group messages and whispers
local function MakeStack(key, title, point, x, y)
    local a = CreateFrame("Frame", nil, UIParent)
    a:SetWidth(270)
    a:SetHeight(24)
    a:SetMovable(true)
    a:SetClampedToScreen(true)
    a:RegisterForDrag("LeftButton")
    a.back = a:CreateTexture(nil, "BACKGROUND")
    a.back:SetAllPoints()
    a.back:SetTexture(0, 0.6, 0.2, 0.9)
    a.label = a:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    a.label:SetPoint("CENTER")
    a.label:SetText(title .. ": drag, then lock")
    a.back:Hide()
    a.label:Hide()
    function a.Place()
        a:ClearAllPoints()
        local p = ChattRoomDB and ChattRoomDB[key]
        if p then
            a:SetPoint(p[1], UIParent, p[2], p[3], p[4])
        else
            a:SetPoint(point, UIParent, point, x, y)
        end
    end
    a:SetScript("OnDragStart", a.StartMoving)
    a:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self:SetUserPlaced(false)
        local from, _, rel, px, py = self:GetPoint()
        ChattRoomDB[key] = { from, rel, px, py }
    end)
    a.cards, a.key = {}, key
    return a
end
local group = MakeStack("popPos", "Group", "TOP", 0, -160)
local whisper = MakeStack("whisperPos", "Whispers", "TOPRIGHT", -260, -220)
local stacks = { group, whisper }

-- rounded rectangle built from nine slices of bubble.tga
local function MakeBubble(parent, layer)
    local t = {}
    local cuts = { 0, 0.375, 0.625, 1 }
    for row = 1, 3 do
        for col = 1, 3 do
            local tex = parent:CreateTexture(nil, layer)
            tex:SetTexture(ART .. "icons\\bubble")
            tex:SetTexCoord(cuts[col], cuts[col + 1], cuts[row], cuts[row + 1])
            t[(row - 1) * 3 + col] = tex
        end
    end
    function t:Fit(x, y, w, h)
        local ws = { CORNER, w - 2 * CORNER, CORNER }
        local hs = { CORNER, h - 2 * CORNER, CORNER }
        local top = y
        for row = 1, 3 do
            local left = x
            for col = 1, 3 do
                local tex = self[(row - 1) * 3 + col]
                tex:ClearAllPoints()
                tex:SetPoint("TOPLEFT", parent, "TOPLEFT", left, -top)
                tex:SetWidth(math.max(ws[col], 0.1))
                tex:SetHeight(math.max(hs[row], 0.1))
                left = left + ws[col]
            end
            top = top + hs[row]
        end
    end
    function t:Color(r, g, b, shown)
        for i = 1, 9 do
            self[i]:SetVertexColor(r, g, b)
            if shown then self[i]:Show() else self[i]:Hide() end
        end
    end
    return t
end

ChattRoom.MakeBubble = MakeBubble

-- the font size chosen in the options (12 is the normal size)
local function Resize(fs, size)
    local path, _, flags = fs:GetFont()
    if path then fs:SetFont(path, size, flags) end
end

local function IsFriend(name)
    for i = 1, GetNumFriends() do
        if GetFriendInfo(i) == name then return true end
    end
end

-- may a pop-up of this sort show right now?
local function ShowMode(chat)
    local key = chat == "WHISPER" and "whisper_" or "group_"
    local mode = Setting(key .. "show", "hidden")
    local ok = mode == "always" or (mode == "hidden" and ChattRoomDB and ChattRoomDB.hidden)
    local db = ChattRoomDB or {}
    local inside, place = IsInInstance()
    if db.dnd or (inside and db["hide_" .. (place or "")]) then ok = false end
    return ok, key
end
local function Allowed(chat, kind)
    local ok, key = ShowMode(chat)
    if not ok then return false end
    local db = ChattRoomDB
    if UnitAffectingCombat("player") then
        if db[key .. "combat"] ~= false then return true end
        return key == "group_" and db.group_urgent ~= false and (kind == "leader" or kind == "warning")
    end
    return db[key .. "calm"] ~= false
end

local function NewCard()
    local f = CreateFrame("Frame", nil, UIParent)   -- no mouse: clicks pass through
    f:SetWidth(270)
    f:SetFrameStrata("HIGH")
    f.avatar = f:CreateTexture(nil, "ARTWORK")
    f.avatar:SetWidth(30)
    f.avatar:SetHeight(30)
    f.avatar:SetPoint("TOPLEFT", 0, -2)
    f.crown = f:CreateTexture(nil, "OVERLAY")
    f.crown:SetWidth(14)
    f.crown:SetHeight(14)
    f.name = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.name:SetPoint("TOPLEFT", 42, -1)
    f.name:SetShadowColor(0, 0, 0, 1)
    f.name:SetShadowOffset(1, -1)
    f.edge = MakeBubble(f, "BACKGROUND")
    f.fill = MakeBubble(f, "BORDER")
    f.tail = f:CreateTexture(nil, "BORDER")
    f.tail:SetTexture(ART .. "icons\\tail")
    f.tail:SetWidth(8)
    f.tail:SetHeight(8)
    f.tail:SetPoint("TOPLEFT", 35, -20)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.text:SetPoint("TOPLEFT", 52, -24)
    f.text:SetJustifyH("LEFT")
    f:SetScript("OnMouseUp", function(self)      -- whisper pop-ups only
        if ChattRoom.Open then ChattRoom.Open(self.who) end
    end)
    return f
end

local function Layout()
    for _, stack in ipairs(stacks) do
        local y = 0
        for pass = 1, 2 do              -- raid warnings go on top
            for _, f in ipairs(stack.cards) do
                if (f.rank == 3) == (pass == 1) then
                    local scale = f:GetScale()
                    f:ClearAllPoints()
                    f:SetPoint("TOP", stack, "TOP", 0, -y / scale)
                    y = y + f:GetHeight() * scale + 6
                end
            end
        end
    end
end

local function Remove(stack, i)
    local f = table.remove(stack.cards, i)
    f:Hide()
    table.insert(pool, f)
end

-- turn {skull}, {rt8} and so on into the raid icons
-- text smileys become little pictures (only when typed as separate words)
local EMOJI = {}
for code, file in pairs({ [":)"] = "smile", [":D"] = "grin", [":("] = "sad", [";)"] = "wink",
    [":P"] = "tongue", [":O"] = "wow", [":'("] = "cry", ["<3"] = "heart" }) do
    EMOJI[code] = "|T" .. ART .. "icons\\e_" .. file .. ":16|t"
end

-- small letters work too
EMOJI[":d"], EMOJI[":p"], EMOJI[":o"] = EMOJI[":D"], EMOJI[":P"], EMOJI[":O"]

local function Icons(msg)
    msg = msg:gsub("%S+", EMOJI)
    return (msg:gsub("%b{}", function(tag)
        local i = ICON_TAG_LIST and ICON_TAG_LIST[tag:sub(2, -2):lower()]
        if i and ICON_LIST[i] then return ICON_LIST[i] .. "0|t" end
    end))
end

ChattRoom.Icons = Icons

local function Push(name, class, msg, chat, kind, test)
    if chat == "WHISPER" and not test and ChattRoom.Viewing and ChattRoom.Viewing(name) then
        return
    end
    if chat ~= "WHISPER" and kind ~= "warning" and not test
        and ChattRoom.Viewing and ChattRoom.Viewing("*group") then
        return
    end
    local stack = chat == "WHISPER" and whisper or group
    local f = table.remove(pool) or NewCard()

    ChattRoom.SetAvatar(f.avatar, class, name)

    local color = RAID_CLASS_COLORS[class or ""] or { r = 1, g = 1, b = 1 }
    local size = Setting("fontSize", 12)
    Resize(f.name, size)
    Resize(f.text, size)
    f.name:SetText(name)
    f.name:SetTextColor(color.r, color.g, color.b)
    -- highlights can be switched off in the options
    local lit = kind ~= "normal" and not (ChattRoomDB and ChattRoomDB["hl_" .. kind] == false)
    if lit and (kind == "leader" or kind == "assist") then
        f.crown:SetTexture("Interface\\GroupFrame\\UI-Group-" ..
            (kind == "leader" and "LeaderIcon" or "AssistantIcon"))
        f.crown:ClearAllPoints()
        f.crown:SetPoint("LEFT", f.name, "RIGHT", 4, 0)
        f.crown:Show()
    else
        f.crown:Hide()
    end

    -- our friend badge, for whispers from friends
    if chat == "WHISPER" and (test or IsFriend(name)) then
        if not f.friend then
            f.friend = f:CreateTexture(nil, "OVERLAY")
            f.friend:SetWidth(11)
            f.friend:SetHeight(11)
            f.friend:SetPoint("RIGHT", f.name, "LEFT", -3, 0)
        end
        f.friend:SetTexture(ART .. "icons\\friend")
        f.friend:Show()
        f.name:SetPoint("TOPLEFT", 56, -1)
    else
        if f.friend then f.friend:Hide() end
        f.name:SetPoint("TOPLEFT", 42, -1)      -- cards are reused
    end

    f.text:SetWidth(0)
    f.text:SetText(Icons(msg))
    if f.text:GetStringWidth() > MAXTEXT then f.text:SetWidth(MAXTEXT) end
    local w = math.max(math.min(f.text:GetStringWidth(), MAXTEXT) + 24, 48)
    local h = f.text:GetHeight() + 16

    -- same colors as the game's chat, darkened so white text stays readable
    local c = ChatTypeInfo[chat]
    local r, g, b = c.r * 0.55, c.g * 0.55, c.b * 0.55
    f.fill:Fit(42, 16, w, h)
    f.fill:Color(r, g, b, true)
    f.tail:SetVertexColor(r, g, b)
    local edge = lit and BORDER[kind]
    f.edge:Fit(40, 14, w + 4, h + 4)
    if edge then
        f.edge:Color(edge[1], edge[2], edge[3], true)
    else
        f.edge:Color(0, 0, 0, false)
    end

    f:SetHeight(18 + h)
    f.rank = kind == "warning" and 3 or kind == "leader" and 2 or 1
    f:SetScale(Setting("popScale", 100) / 100 * (kind == "warning" and 1.2 or 1))
    f.life = Setting("popTime", 6) + ((kind == "warning" or chat == "WHISPER") and 4 or 0)
    f.age, f.test = 0, test
    f.who = name
    f:EnableMouse(chat == "WHISPER")
    f:SetAlpha(1)
    f:Show()
    table.insert(stack.cards, f)

    while #stack.cards > Setting("popMax", 4) do
        local drop = 1                  -- oldest of the least important
        for i, card in ipairs(stack.cards) do
            if card.rank < stack.cards[drop].rank then drop = i end
        end
        Remove(stack, drop)
    end
    Layout()
end

local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function(_, elapsed)
    local changed
    for _, stack in ipairs(stacks) do
        for i = #stack.cards, 1, -1 do
            local f = stack.cards[i]
            f.age = f.age + elapsed
            if f.age >= f.life or not (f.test or ShowMode(stack == whisper and "WHISPER")) then
                Remove(stack, i)
                changed = true
            elseif f.life - f.age < 1 then
                f:SetAlpha(f.life - f.age)
            end
        end
    end
    if changed then Layout() end
end)

local function IsAssistant(sender)
    for i = 1, GetNumRaidMembers() do
        local name, rank = GetRaidRosterInfo(i)
        if name == sender then return rank == 1 end
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
for event in pairs(EVENTS) do events:RegisterEvent(event) end
events:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then group.Place() whisper.Place() return end
    if not ChattRoomDB then return end
    local msg, sender = ...
    local chat = event:sub(10)        -- strip "CHAT_MSG_"
    if chat ~= "WHISPER" and sender == UnitName("player") then return end
    local guid = select(12, ...)
    local class
    if guid and guid ~= "" then class = select(2, GetPlayerInfoByGUID(guid)) end
    class = class or select(2, UnitClass(sender))
    local kind = EVENTS[event]
    if event == "CHAT_MSG_RAID" and IsAssistant(sender) then kind = "assist" end
    if Allowed(chat, kind) then Push(sender, class, msg, chat, kind) end
end)

function ChattRoom.Test()
    Push("Thrall", "SHAMAN", "Low on mana", "PARTY", "normal", true)
    Push("Jaina", "MAGE", "Focus {skull} then {cross}", "RAID", "assist", true)
    Push("Uther", "PALADIN", "Stack on me, big damage coming in a few seconds", "RAID_LEADER", "leader", true)
    Push("Garrosh", "WARRIOR", "MOVE OUT OF THE FIRE", "RAID_WARNING", "warning", true)
    Push("Valeera", "ROGUE", "hey, got a minute?", "WHISPER", "normal", true)
end

local unlocked = false
function ChattRoom.Move(show)
    if show == nil then show = not unlocked end
    unlocked = show
    for _, a in ipairs(stacks) do
        if show then a.back:Show() a.label:Show() else a.back:Hide() a.label:Hide() end
        a:EnableMouse(show)
    end
    if ChattRoom.OnMove then ChattRoom.OnMove(show) end
end

function ChattRoom.ResetPositions()
    ChattRoomDB.popPos, ChattRoomDB.whisperPos = nil, nil
    group.Place()
    whisper.Place()
end

local toggle = SlashCmdList["CHATTROOM"]
SlashCmdList["CHATTROOM"] = function(input)
    local cmd, value = (input or ""):lower():match("^(%S*)%s*(%d*)")
    value = tonumber(value)
    if cmd == "test" then
        ChattRoom.Test()
    elseif cmd == "move" then
        ChattRoom.Move()
    elseif cmd == "max" and value then
        ChattRoomDB.popMax = math.max(1, math.min(value, 10))
    elseif cmd == "time" and value then
        ChattRoomDB.popTime = math.max(2, math.min(value, 30))
    elseif cmd == "reset" then
        ChattRoom.ResetPositions()
    else
        toggle()
    end
end

-- Do Not Disturb auto-reply: at most once every 5 minutes per person
local REPLY = "[Auto-reply] I can't chat right now."
local replied = {}
local auto = CreateFrame("Frame")
auto:RegisterEvent("CHAT_MSG_WHISPER")
auto:SetScript("OnEvent", function(_, _, msg, sender, _, _, _, flag)
    local db = ChattRoomDB
    if not (db and db.dnd and db.autoreply) then return end
    -- never answer GMs, ourselves or another auto-reply
    if flag == "GM" or sender == UnitName("player") or msg:find("^%[Auto%-reply%]") then return end
    if replied[sender] and time() - replied[sender] < 300 then return end
    replied[sender] = time()
    SendChatMessage(REPLY, "WHISPER", nil, sender)
end)

-- whisper sounds: the key is saved, "none" means muted
ChattRoom.SOUNDS = {
    { "bloop.mp3", "Bloop" }, { "brling.mp3", "Brling" }, { "correct_answer.wav", "Correct Answer" },
    { "dling.mp3", "Dling" }, { "double_beep.wav", "Double Beep" }, { "elevator.wav", "Elevator" },
    { "long_pop.wav", "Long Pop" }, { "key_press.wav", "Key Press" }, { "message_pop.mp3", "Message Pop" },
    { "plug_pull.mp3", "Plug Pull" }, { "soft_brap.mp3", "Soft Brap" }, { "startup.wav", "Startup" },
    { "none", "Mute" },
}
function ChattRoom.PlayChosen()
    local file = (ChattRoomDB and ChattRoomDB.sound) or "message_pop.mp3"
    if file ~= "none" then PlaySoundFile(ART .. "sounds\\" .. file) end
end
local played
local ping = CreateFrame("Frame")
ping:RegisterEvent("CHAT_MSG_WHISPER")
ping:SetScript("OnEvent", function()
    if not ChattRoomDB or ChattRoomDB.dnd or played == time() then return end
    played = time()                     -- no machine-gun on split messages
    ChattRoom.PlayChosen()
end)
