-- ChattRoom: color themes for the chat and options windows (3.3.5a)
local P = ChattRoom
local THEMES = {
    dark    = { bg = { .06, .07, .09 }, panel = { .14, .15, .18 }, border = { .55, .48, .30 }, accent = { .24, .84, .43 } },
    blue    = { bg = { .03, .07, .16 }, panel = { .07, .13, .27 }, border = { .30, .45, .75 }, accent = { .30, .65, 1 } },
    purple  = { bg = { .10, .05, .14 }, panel = { .19, .10, .26 }, border = { .55, .38, .70 }, accent = { .72, .48, 1 } },
    crimson = { bg = { .10, .03, .04 }, panel = { .20, .07, .08 }, border = { .65, .25, .25 }, accent = { 1, .30, .32 } },
    light   = { bg = { .91, .92, .94 }, panel = { .99, .99, 1 }, border = { .55, .57, .62 }, accent = { .05, .50, .25 }, light = true },
}
local function Current() return THEMES[ChattRoomDB and ChattRoomDB.theme or "dark"] or THEMES.dark end
local function IsGreen(r, g, b) return g > .6 and r < .3 and b < .5 end

function P.Accent() return unpack(Current().accent) end

-- every flat color texture is remembered with its original color
local paints = {}
local function Color(t, o)
    local theme = Current()
    local r, g, b, a = o[1], o[2], o[3], o[4]
    if IsGreen(r, g, b) then
        r, g, b = unpack(theme.accent)
    elseif theme.light then
        if r > .9 and g > .9 then r, g, b, a = 0, 0, 0, a * 1.3 else r, g, b = .72, .74, .78 end
    end
    t:SetTexture(r, g, b, a)
end
function P.Paint(t, r, g, b, a)
    paints[t] = { r, g, b, a or 1 }
    Color(t, paints[t])
end

local function Same(x, y) return math.abs(x - y) < .01 end

local function Words(t)
    if t.keep then return end           -- text that sits on a colored bubble or badge
    local r, g, b, a = t:GetTextColor()
    local set = t.themed
    if not (set and Same(r, set[1]) and Same(g, set[2]) and Same(b, set[3])) then
        t.original = { r, g, b }        -- new, or changed by the window since last time
    end
    r, g, b = unpack(t.original)
    local theme = Current()
    if IsGreen(r, g, b) then
        r, g, b = unpack(theme.accent)
    elseif theme.light then
        if r > .9 and g > .9 and b > .9 then r, g, b = .10, .10, .13
        elseif math.abs(r - g) < .15 and math.abs(g - b) < .15 then r, g, b = .34, .36, .40
        else r, g, b = r * .6, g * .6, b * .6 end
    end
    t.themed = t.themed or {}
    t.themed[1], t.themed[2], t.themed[3] = r, g, b
    t:SetTextColor(r, g, b, a)
end

local function Walk(f)
    local theme = Current()
    local backdrop = f:GetBackdrop()
    if backdrop and backdrop.bgFile and backdrop.bgFile:find("WHITE8X8") then
        local r, _, _, a = f:GetBackdropColor()
        f.shade = f.shade or { r < .08 and "bg" or "panel", a }
        local c = theme[f.shade[1]]
        f:SetBackdropColor(c[1], c[2], c[3], f.shade[2])
        f:SetBackdropBorderColor(unpack(theme.border))
    end
    if f:GetObjectType() == "EditBox" then
        local v = theme.light and .1 or 1
        f:SetTextColor(v, v, v)
    end
    for _, region in ipairs({ f:GetRegions() }) do
        if region:GetObjectType() == "FontString" then Words(region) end
    end
    for _, child in ipairs({ f:GetChildren() }) do Walk(child) end
end

local roots = {}
function P.ApplyTheme()
    for t, o in pairs(paints) do Color(t, o) end
    for _, f in ipairs(roots) do
        if f:IsShown() then Walk(f) end
    end
end

-- keep a window themed while it is open (hover, scrolling and tabs change colors)
function P.Themed(f)
    table.insert(roots, f)
    local tick, wait = CreateFrame("Frame", nil, f), 0
    tick:SetScript("OnShow", function() Walk(f) end)
    tick:SetScript("OnUpdate", function(_, elapsed)
        wait = wait + elapsed
        if wait < .05 then return end
        wait = 0
        Walk(f)
    end)
end
