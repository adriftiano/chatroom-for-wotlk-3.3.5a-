-- ChattRoom, step 3: saved whisper history (3.3.5a)
local function Limit()                  -- messages kept per chat
    return (ChattRoomDB and ChattRoomDB.histLimit) or 200
end

-- each character gets its own history
local function Book()
    ChattRoomDB = ChattRoomDB or {}
    ChattRoomDB.history = ChattRoomDB.history or {}
    local me = GetRealmName() .. "-" .. UnitName("player")
    ChattRoomDB.history[me] = ChattRoomDB.history[me] or {}
    return ChattRoomDB.history[me]
end

ChattRoom.Book = Book

local function Say(text)
    DEFAULT_CHAT_FRAME:AddMessage("ChattRoom: " .. text, 1, 0.8, 0)
end

local function Record(name, msg, out, guid, failed)
    local book = Book()
    local person = book[name] or { msgs = {} }
    book[name] = person
    -- never take our own class from an outgoing whisper
    if guid and guid ~= "" and guid ~= UnitGUID("player") then
        person.guid = guid
        person.class = select(2, GetPlayerInfoByGUID(guid)) or person.class
    end
    person.last = time()
    table.insert(person.msgs, { t = person.last, out = out, msg = msg, failed = failed })
    while #person.msgs > Limit() do table.remove(person.msgs, 1) end
    if ChattRoom.OnWhisper then ChattRoom.OnWhisper(name, person, out) end
end

-- group and guild chats are stored apart from whispers
local function Channels()
    ChattRoomDB = ChattRoomDB or {}
    ChattRoomDB.channels = ChattRoomDB.channels or {}
    local me = GetRealmName() .. "-" .. UnitName("player")
    local all = ChattRoomDB.channels[me] or { ["*guild"] = { msgs = {} } }
    ChattRoomDB.channels[me] = all
    return all
end
ChattRoom.Channels = Channels

-- every group gets its own saved chat: "*group:1", "*group:2", ...
local invite, invitedAt
local function State()
    ChattRoomDB.groups = ChattRoomDB.groups or {}
    local me = GetRealmName() .. "-" .. UnitName("player")
    local state = ChattRoomDB.groups[me]
    if not state then
        state = { seq = 0 }
        ChattRoomDB.groups[me] = state
        local all = Channels()
        local old = all["*group"]                -- the single chat of older versions
        if old then
            if old.active then
                state.active = "*group"
            elseif #old.msgs == 0 then
                all["*group"] = nil
            end
            old.active = nil
        end
    end
    return state
end

local function InBattleground() return select(2, IsInInstance()) == "pvp" end
local function Grouped() return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0 end

-- the chat of the group we are in right now, if any
function ChattRoom.CurrentGroup()
    if not ChattRoomDB then return end
    local state = State()
    local key
    if InBattleground() then key = state.bg else key = state.active end
    if key and Grouped() and Channels()[key] then return key end
end

local function LeaderName()
    if GetNumRaidMembers() > 0 then
        if IsRaidLeader() then return UnitName("player") end
        for i = 1, GetNumRaidMembers() do
            local name, rank = GetRaidRosterInfo(i)
            if rank == 2 then return name end
        end
    else
        if IsPartyLeader() then return UnitName("player") end
        local i = GetPartyLeaderIndex()
        if i > 0 then return UnitName("party" .. i) end
    end
end

-- the same name again gets the next number
local function SetName(conv, from)
    if not from or from == UNKNOWN then return end
    local highest = 0
    for _, other in pairs(Channels()) do
        if other ~= conv and other.from == from then highest = math.max(highest, other.num or 1) end
    end
    conv.from, conv.num = from, highest + 1
end

local fresh = true          -- nothing seen yet since login or reload
local function Close(key)
    if key then Channels()[key] = nil end
end

local function Track()
    if not Grouped() then return end
    fresh = nil
    local state, all = State(), Channels()
    local bg = InBattleground()
    local slot = bg and "bg" or "active"
    if not bg and state.bg then
        if ChattRoomDB.closeGroup == "leave" then Close(state.bg) end
        state.bg = nil
    end
    local conv = state[slot] and all[state[slot]]
    if not conv then
        state.seq = state.seq + 1
        state[slot] = "*group:" .. state.seq
        conv = { msgs = {}, last = time() }
        all[state[slot]] = conv
    end
    if not conv.from then
        local from
        if bg then
            from = "Battleground"
        elseif invite and time() - invitedAt < 90 and not IsPartyLeader() and not IsRaidLeader() then
            from = invite
        else
            from = LeaderName()
        end
        SetName(conv, from)
        if conv.from then invite = nil end
    end
    return state[slot]
end

local function Left()
    local state = State()
    local mode = ChattRoomDB.closeGroup
    if mode == "leave" or (mode == "reload" and fresh) then
        Close(state.active)
        Close(state.bg)
    end
    fresh = nil
    state.active, state.bg = nil, nil
    if ChattRoom.Refresh then ChattRoom.Refresh() end
end

-- an empty roster can be a loading hiccup, so wait before calling the group over
local wait
local timer = CreateFrame("Frame")
timer:Hide()
timer:SetScript("OnUpdate", function(self, elapsed)
    wait = wait - elapsed
    if wait > 0 then return end
    self:Hide()
    wait = nil
    if not Grouped() then Left() else Track() end
    if ChattRoom.Refresh then ChattRoom.Refresh() end
end)
local function Later(seconds)
    wait = math.max(wait or 0, seconds)
    timer:Show()
end

local roster = CreateFrame("Frame")
for _, e in ipairs({ "PARTY_INVITE_REQUEST", "PARTY_INVITE_CANCEL", "PARTY_MEMBERS_CHANGED",
    "RAID_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "CHAT_MSG_SYSTEM" }) do
    roster:RegisterEvent(e)
end
roster:SetScript("OnEvent", function(_, event, arg)
    if event == "PARTY_INVITE_REQUEST" then         -- only possible when not grouped
        Left()
        invite, invitedAt = arg, time()
    elseif event == "PARTY_INVITE_CANCEL" then
        invite = nil
    elseif event == "PLAYER_ENTERING_WORLD" then
        Later(10)
    elseif event == "CHAT_MSG_SYSTEM" then
        if arg == ERR_LEFT_GROUP_YOU or arg == ERR_UNINVITE_YOU or arg == ERR_GROUP_DISBANDED
            or arg == ERR_RAID_YOU_LEFT then
            Left()
        end
    elseif Grouped() then
        Track()
        if ChattRoom.Refresh then ChattRoom.Refresh() end
    else
        Later(3)
    end
end)
ChattRoom.TrackGroup = Track

local start = CreateFrame("Frame")
start:RegisterEvent("PLAYER_LOGIN")
start:SetScript("OnEvent", function()
    ChattRoomDB = ChattRoomDB or {}
    if ChattRoomDB.closeGroup ~= "reload" then return end
    local state, ended = State(), {}
    for key in pairs(Channels()) do
        if key:match("^%*group") and key ~= state.active and key ~= state.bg then
            table.insert(ended, key)
        end
    end
    for _, key in ipairs(ended) do Close(key) end
end)

-- clearing removes a finished group; the current one is only emptied
function ChattRoom.ClearChat(key)
    local all = Channels()
    local conv = all[key]
    if not conv then return end
    if key:match("^%*group") and key ~= ChattRoom.CurrentGroup() then
        all[key] = nil
    else
        conv.msgs, conv.unread = {}, nil
    end
end

-- look everywhere we can for a class, and remember it once found
local function FindClass(name, person)
    local class = person.guid and select(2, GetPlayerInfoByGUID(person.guid))
    class = class or (ChattRoomDB.classes and ChattRoomDB.classes[name])
    class = class or select(2, UnitClass(name))        -- party and raid members
    if class then return class end
    for i = 1, GetNumGuildMembers(true) do
        local who = GetGuildRosterInfo(i)
        if who == name then return (select(11, GetGuildRosterInfo(i))) end
    end
    for _, conv in pairs(Channels()) do                -- seen in group or guild chat
        for _, m in ipairs(conv.msgs) do
            if m.who == name and m.class then return m.class end
        end
    end
end
function ChattRoom.ClassOf(name)
    local person = Book()[name]
    if not person then return end
    person.class = person.class or FindClass(name, person)
    return person.class
end

local function GuildRank(who)
    for i = 1, GetNumGuildMembers() do
        local name, _, index = GetGuildRosterInfo(i)
        if name == who then
            return index == 0 and "leader" or index <= 2 and "officer" or "member"
        end
    end
    return "member"
end

local function GroupRank(who, event)
    if event:match("LEADER$") then return "leader" end
    for i = 1, GetNumRaidMembers() do
        local name, rank = GetRaidRosterInfo(i)
        if name == who then return rank == 2 and "leader" or rank == 1 and "officer" or nil end
    end
end

local chats = CreateFrame("Frame")
for _, e in ipairs({ "GUILD", "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING",
    "BATTLEGROUND", "BATTLEGROUND_LEADER" }) do
    chats:RegisterEvent("CHAT_MSG_" .. e)
end
chats:RegisterEvent("PLAYER_LOGIN")
chats:SetScript("OnEvent", function(_, event, ...)
    if event == "PLAYER_LOGIN" then
        if IsInGuild() then GuildRoster() end
        return
    end
    local msg, who = ...
    local key = event == "CHAT_MSG_GUILD" and "*guild" or ChattRoom.TrackGroup()
    if not key then return end
    local conv = Channels()[key]
    local guid = select(12, ...)
    local class
    if guid and guid ~= "" then class = select(2, GetPlayerInfoByGUID(guid)) end
    local rank
    if key == "*guild" then rank = GuildRank(who) else rank = GroupRank(who, event) end
    local out = who == UnitName("player")
    conv.last = time()
    table.insert(conv.msgs, { t = conv.last, out = out, msg = msg, who = who, class = class, rank = rank })
    while #conv.msgs > Limit() do table.remove(conv.msgs, 1) end
    if ChattRoom.OnWhisper then ChattRoom.OnWhisper(key, conv, out) end
end)

local events = CreateFrame("Frame")
events:RegisterEvent("CHAT_MSG_WHISPER")
events:RegisterEvent("CHAT_MSG_WHISPER_INFORM")
events:SetScript("OnEvent", function(_, event, ...)
    local msg, name = ...
    if event == "CHAT_MSG_WHISPER" then
        Record(name, msg, false, (select(12, ...)))
    else
        Record(name, msg, true, (select(12, ...)))
    end
end)

local function Show(who)
    local book = Book()
    if who == "" then
        local names = {}
        for name in pairs(book) do table.insert(names, name) end
        table.sort(names, function(a, b) return book[a].last > book[b].last end)
        Say(#names == 0 and "no saved whispers" or "saved: " .. table.concat(names, ", "))
        return
    end
    for name, person in pairs(book) do
        if name:lower() == who:lower() then
            Say("last messages with " .. name)
            for i = math.max(1, #person.msgs - 9), #person.msgs do
                local m = person.msgs[i]
                DEFAULT_CHAT_FRAME:AddMessage(date("%d/%m %H:%M ", m.t) ..
                    (m.out and "You: " or name .. ": ") .. m.msg, 1, 0.5, 1)
            end
            return
        end
    end
    Say("nothing saved for " .. who)
end

StaticPopupDialogs["CHATTROOM_CLEAR"] = {
    text = "ChattRoom: delete this character's saved whisper, group and guild history?",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        wipe(Book())
        local keys = {}
        for key in pairs(Channels()) do table.insert(keys, key) end
        for _, key in ipairs(keys) do ChattRoom.ClearChat(key) end
        if ChattRoom.Refresh then ChattRoom.Refresh() end
        Say("saved history cleared")
    end,
    timeout = 0,
    whileDead = 1,
    hideOnEscape = 1,
}

local previous = SlashCmdList["CHATTROOM"]
SlashCmdList["CHATTROOM"] = function(input)
    local cmd, rest = (input or ""):match("^(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "history" then
        Show(rest)
    elseif cmd == "clear" then
        StaticPopup_Show("CHATTROOM_CLEAR")
    else
        previous(input)
    end
end

-- delivery: remember what was sent until the server answers
local pending = {}                      -- lower-case name -> list, oldest first
local function Take(name, msg)         -- same text if known, else the oldest
    local list = pending[(name or ""):lower()]
    if not list then return end
    for i = #list, 1, -1 do             -- forget ones the server never answered
        if time() - list[i].at >= 30 then table.remove(list, i) end
    end
    for i, p in ipairs(list) do
        if p.msg == msg then return table.remove(list, i) end
    end
    return table.remove(list, 1)
end
hooksecurefunc("SendChatMessage", function(msg, kind, _, target)
    if not (kind and kind:upper() == "WHISPER" and target) then return end
    local key = target:lower()
    pending[key] = pending[key] or {}
    table.insert(pending[key], { name = target, msg = msg, at = time(),
        own = ChattRoom.sending, retry = ChattRoom.retrying })
end)

local function Drop(name, message)
    local person = Book()[name]
    for i, m in ipairs(person and person.msgs or {}) do
        if m == message then table.remove(person.msgs, i) return end
    end
end

local function Fail(p, reason)
    if p.retry then
        p.retry.failed, p.retry.retrying = reason, nil
    else
        local name = p.name
        for known in pairs(Book()) do
            if known:lower() == name:lower() then name = known end
        end
        -- a mistyped /w in the game chat should not start a conversation
        if Book()[name] or p.own then Record(name, p.msg, true, nil, reason) end
    end
    if ChattRoom.Refresh then ChattRoom.Refresh() end
end

function ChattRoom.Retry(name, message)
    if message.retrying and time() - message.retrying < 5 then return end
    message.retrying = time()
    ChattRoom.sending, ChattRoom.retrying = true, message
    SendChatMessage(message.msg, "WHISPER", nil, name)
    ChattRoom.sending, ChattRoom.retrying = nil, nil
end

-- "No player named 'X' is currently playing."
local offline = "^" .. ERR_CHAT_PLAYER_NOT_FOUND_S:gsub("[%^%$%(%)%.%[%]%*%+%-%?]", "%%%0")
    :gsub("%%s", "(.+)") .. "$"

local delivery = CreateFrame("Frame")
for _, e in ipairs({ "SYSTEM", "WHISPER_INFORM", "IGNORED", "AFK", "DND" }) do
    delivery:RegisterEvent("CHAT_MSG_" .. e)
end
delivery:SetScript("OnEvent", function(_, event, msg, who)
    if event == "CHAT_MSG_SYSTEM" then
        local name = msg:match(offline)
        local p = name and Take(name)
        if p then Fail(p, name .. " is offline.") end
    elseif event == "CHAT_MSG_WHISPER_INFORM" then
        local p = Take(who, msg)
        if p and p.retry then
            Drop(who, p.retry)      -- the new copy is already saved
            if ChattRoom.Refresh then ChattRoom.Refresh() end
        end
    elseif event == "CHAT_MSG_IGNORED" then
        local name = who or msg
        local p = Take(name)
        if p then Fail(p, name .. " is ignoring you.") end
    else                            -- away or busy: show their notice
        local person = Book()[who]
        local last = person and person.msgs[#person.msgs]
        if last and last.out and time() - last.t < 10 then
            last.notice = who .. (event == "CHAT_MSG_AFK" and " is away: " or " is busy: ") .. msg
            if ChattRoom.Refresh then ChattRoom.Refresh() end
        end
    end
end)
