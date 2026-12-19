-- Mahjong (the solitaire one). Clear the stack by matching pairs of the same tile.
-- A tile can only be taken if nothing is on top of it and its left or right side is
-- free. Click two matching free tiles to take them away.
--   H: hint   U: undo   S: shuffle (when you're stuck)   N: new game
-- Every deal can be cleared: it's made by taking a solved stack apart.
local t = term.current()

-- Faces: three suits of 1 to 6, each in its own colour and symbol.
local SUITS = {
    { sym = "o", fg = colors.blue },   -- dots
    { sym = "|", fg = colors.green },  -- bamboo
    { sym = "*", fg = colors.red },    -- characters
}
local function faceLabel(f)
    local s = SUITS[math.floor((f - 1) / 6) + 1]
    return s.sym .. tostring((f - 1) % 6 + 1), s.fg
end

-- The stack: { x, y, z } grid spots (x across, y down, z up).
local LAYOUT = {}
for y = 0, 4 do for x = 0, 9 do LAYOUT[#LAYOUT + 1] = { x, y, 0 } end end
for y = 1, 3 do for x = 2, 7 do LAYOUT[#LAYOUT + 1] = { x, y, 1 } end end
for y = 2, 2 do for x = 4, 5 do LAYOUT[#LAYOUT + 1] = { x, y, 2 } end end

local tiles, sel, undo, hint, done, W, H, OX, OY

local function key(x, y, z) return z * 10000 + y * 100 + x end

local function at(x, y, z)
    local tl = tiles[key(x, y, z)]
    return tl and not tl.gone and tl or nil
end

local function isFree(tl)
    if at(tl.x, tl.y, tl.z + 1) then return false end
    return not at(tl.x - 1, tl.y, tl.z) or not at(tl.x + 1, tl.y, tl.z)
end

local function left()
    local n = 0
    for _, tl in pairs(tiles) do if not tl.gone then n = n + 1 end end
    return n
end

-- A pair of free matching tiles, if there is one.
local function findPair()
    local byFace = {}
    for _, tl in pairs(tiles) do
        if not tl.gone and isFree(tl) then
            if byFace[tl.face] then return byFace[tl.face], tl end
            byFace[tl.face] = tl
        end
    end
end

-- Deal: put every spot in, then take the stack apart two free tiles at a time,
-- giving each pair the same face. Played forwards, that's a way to clear it.
local function deal()
    for _ = 1, 50 do
        tiles = {}
        for _, p in ipairs(LAYOUT) do tiles[key(p[1], p[2], p[3])] = { x = p[1], y = p[2], z = p[3] } end
        local faces, ok = {}, true
        for f = 1, 18 do faces[#faces + 1] = f end
        while left() > 0 do
            local free = {}
            for _, tl in pairs(tiles) do if not tl.gone and isFree(tl) then free[#free + 1] = tl end end
            if #free < 2 then ok = false break end
            local i = math.random(#free)
            local a = table.remove(free, i)
            local b = free[math.random(#free)]
            local f = faces[math.random(#faces)]
            a.face, b.face = f, f
            a.gone, b.gone = true, true
        end
        if ok then
            for _, tl in pairs(tiles) do tl.gone = false end
            sel, undo, hint, done = nil, {}, nil, false
            return
        end
    end
end

local function shuffle()
    -- shuffle the faces of what's left, keeping it clearable: deal what's left again
    local spots = {}
    for _, tl in pairs(tiles) do if not tl.gone then spots[#spots + 1] = tl end end
    for _ = 1, 50 do
        for _, tl in ipairs(spots) do tl.gone = false end
        local ok = true
        local remaining = #spots
        while remaining > 0 do
            local free = {}
            for _, tl in ipairs(spots) do if not tl.gone and isFree(tl) then free[#free + 1] = tl end end
            if #free < 2 then ok = false break end
            local a = table.remove(free, math.random(#free))
            local b = free[math.random(#free)]
            local f = math.random(18)
            a.face, b.face = f, f
            a.gone, b.gone = true, true
            remaining = remaining - 2
        end
        for _, tl in ipairs(spots) do tl.gone = false end
        if ok then break end
    end
    sel, hint, undo = nil, nil, {}
end

-- Where a tile is drawn: 4 characters apart, 2 rows apart, higher layers nudged left
-- (and a lighter colour) so the stack reads clearly.
local function spot(tl) return OX + tl.x * 4 - tl.z, OY + tl.y * 2 end

local function draw()
    W, H = t.getSize()
    OX = math.max(2, math.floor((W - 40) / 2) + 2)
    OY = 4
    t.setBackgroundColour(colors.green)
    t.clear()
    t.setCursorPos(1, 1)
    t.setBackgroundColour(colors.black)
    t.setTextColour(colors.white)
    t.write((" "):rep(W))
    t.setCursorPos(2, 1)
    t.write(left() .. " left")
    local help = W >= 44 and "H:hint U:undo S:shuffle N:new " or "H U S N "
    t.setCursorPos(math.max(1, W - #help + 1), 1)
    t.setTextColour(colors.lightGray)
    t.write(help)
    -- bottom layer first
    local list = {}
    for _, tl in pairs(tiles) do if not tl.gone then list[#list + 1] = tl end end
    table.sort(list, function(a, b)
        if a.z ~= b.z then return a.z < b.z end
        if a.y ~= b.y then return a.y < b.y end
        return a.x < b.x
    end)
    for _, tl in ipairs(list) do
        local x, y = spot(tl)
        local label, fg = faceLabel(tl.face)
        local bg = ({ colors.lightGray, colors.white, colors.lightBlue })[tl.z + 1] or colors.white
        if hint and (tl == hint[1] or tl == hint[2]) then bg = colors.cyan end
        if tl == sel then bg = colors.yellow end
        -- a sliver of shadow on the right shows its thickness
        t.setCursorPos(x + 3, y)
        t.setBackgroundColour(colors.gray)
        t.write(" ")
        t.setCursorPos(x, y)
        t.setBackgroundColour(bg)
        t.setTextColour(fg)
        t.write(" " .. label)
    end
    local msg
    if done then msg = " Cleared! N for a new game "
    elseif left() > 0 and not findPair() then msg = " No more moves: S to shuffle " end
    if msg then
        t.setCursorPos(math.max(1, math.floor((W - #msg) / 2) + 1), H)
        t.setBackgroundColour(done and colors.yellow or colors.red)
        t.setTextColour(done and colors.black or colors.white)
        t.write(msg)
    end
end

local function tileAt(x, y)
    local best
    for _, tl in pairs(tiles) do
        if not tl.gone then
            local sx, sy = spot(tl)
            if y == sy and x >= sx and x <= sx + 2 and (not best or tl.z > best.z) then best = tl end
        end
    end
    return best
end

local function pick(tl)
    hint = nil
    if not tl or not isFree(tl) then sel = nil draw() return end
    if sel == tl then sel = nil
    elseif sel and sel.face == tl.face then
        sel.gone, tl.gone = true, true
        undo[#undo + 1] = { sel, tl }
        sel = nil
        if left() == 0 then done = true end
    else
        sel = tl
    end
    draw()
end

math.randomseed(os.epoch("utc"))
deal()
draw()
while true do
    local ev, a, b, c = os.pullEvent()
    if ev == "mouse_click" or ev == "monitor_touch" then
        pick(tileAt(b, c))
    elseif ev == "key" then
        if a == keys.h then
            local p, q = findPair()
            hint = p and { p, q } or nil
            draw()
        elseif a == keys.u and #undo > 0 then
            local last = table.remove(undo)
            last[1].gone, last[2].gone = false, false
            sel, hint, done = nil, nil, false
            draw()
        elseif a == keys.s and not done then
            shuffle()
            draw()
        elseif a == keys.n then
            deal()
            draw()
        end
    elseif ev == "term_resize" then
        draw()
    end
end
