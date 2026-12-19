-- Sudoku. Fill the grid so every row, column and 3x3 box has 1 to 9 once each.
-- Click a square (or use the arrow keys) and type a number, or tap one on the bar at
-- the bottom. Backspace or 0 clears it. Clashes show in red. N: new puzzle,
-- D: difficulty (Easy, Medium, Hard). Every puzzle has exactly one answer.
local t = term.current()

local LEVELS = { { name = "Easy", holes = 38 }, { name = "Medium", holes = 46 }, { name = "Hard", holes = 53 } }
local level = tonumber(settings.get("sudoku.level")) or 1
if not LEVELS[level] then level = 1 end

local W, H
local solution, given, grid, sel, startTime, doneTime, generating

------------------------------------------------------------------ making puzzles
local function canPlace(g, r, c, n)
    for i = 1, 9 do
        if g[r][i] == n or g[i][c] == n then return false end
    end
    local br, bc = r - (r - 1) % 3, c - (c - 1) % 3
    for y = br, br + 2 do
        for x = bc, bc + 2 do
            if g[y][x] == n then return false end
        end
    end
    return true
end

local function shuffled()
    local n = { 1, 2, 3, 4, 5, 6, 7, 8, 9 }
    for i = 9, 2, -1 do
        local j = math.random(i)
        n[i], n[j] = n[j], n[i]
    end
    return n
end

-- Fill every empty square (backtracking, in a random order so each grid differs).
local function fill(g)
    for r = 1, 9 do
        for c = 1, 9 do
            if g[r][c] == 0 then
                for _, n in ipairs(shuffled()) do
                    if canPlace(g, r, c, n) then
                        g[r][c] = n
                        if fill(g) then return true end
                        g[r][c] = 0
                    end
                end
                return false
            end
        end
    end
    return true
end

-- How many answers (stops counting at 2: all we need to know is "exactly one").
local function count(g, limit)
    local br, bc, bestN
    for r = 1, 9 do
        for c = 1, 9 do
            if g[r][c] == 0 then
                local n = 0
                for v = 1, 9 do if canPlace(g, r, c, v) then n = n + 1 end end
                if n == 0 then return 0 end
                if not bestN or n < bestN then br, bc, bestN = r, c, n end
            end
        end
    end
    if not br then return 1 end
    local total = 0
    for v = 1, 9 do
        if canPlace(g, br, bc, v) then
            g[br][bc] = v
            total = total + count(g, limit - total)
            g[br][bc] = 0
            if total >= limit then return total end
        end
    end
    return total
end

local function copy(g)
    local out = {}
    for r = 1, 9 do out[r] = {} for c = 1, 9 do out[r][c] = g[r][c] end end
    return out
end

local function newPuzzle()
    local g = {}
    for r = 1, 9 do g[r] = {} for c = 1, 9 do g[r][c] = 0 end end
    fill(g)
    solution = copy(g)
    -- take numbers away, keeping only one possible answer
    local cells = {}
    for i = 1, 81 do cells[i] = i end
    for i = 81, 2, -1 do local j = math.random(i) cells[i], cells[j] = cells[j], cells[i] end
    local holes, steps = 0, 0
    for _, i in ipairs(cells) do
        if holes >= LEVELS[level].holes then break end
        local r, c = math.floor((i - 1) / 9) + 1, (i - 1) % 9 + 1
        local keep = g[r][c]
        g[r][c] = 0
        if count(copy(g), 2) == 1 then holes = holes + 1 else g[r][c] = keep end
        steps = steps + 1
        if steps % 8 == 0 then os.queueEvent("sudoku_breathe") os.pullEvent("sudoku_breathe") end
    end
    given, grid = {}, copy(g)
    for r = 1, 9 do given[r] = {} for c = 1, 9 do given[r][c] = g[r][c] ~= 0 end end
    sel = { 5, 5 }
    startTime, doneTime = os.epoch("utc"), nil
end

------------------------------------------------------------------ drawing
-- Each square is 3 characters wide; boxes are split by a line.
local OX, OY = 2, 3
local function cellX(c) return OX + (c - 1) * 3 + math.floor((c - 1) / 3) end
local function cellY(r) return OY + (r - 1) + math.floor((r - 1) / 3) end
local GRID_W, GRID_H = 9 * 3 + 2, 9 + 2

local function clash(r, c)
    local n = grid[r][c]
    if n == 0 then return false end
    grid[r][c] = 0
    local ok = canPlace(grid, r, c, n)
    grid[r][c] = n
    return not ok
end

local function solved()
    for r = 1, 9 do
        for c = 1, 9 do
            if grid[r][c] ~= solution[r][c] then return false end
        end
    end
    return true
end

local function best()
    return tonumber(settings.get("sudoku.best." .. LEVELS[level].name))
end

local function clock(ms)
    local s = math.floor(ms / 1000)
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local function draw()
    W, H = t.getSize()
    OX = math.max(1, math.floor((W - GRID_W) / 2) + 1)
    t.setBackgroundColour(colors.lightGray)
    t.clear()
    -- top bar
    t.setCursorPos(1, 1)
    t.setBackgroundColour(colors.gray)
    t.setTextColour(colors.white)
    t.write((" "):rep(W))
    t.setCursorPos(2, 1)
    t.write(LEVELS[level].name)
    local b = best()
    local right = (generating and "" or clock((doneTime or os.epoch("utc")) - startTime)) .. (b and ("  Best " .. clock(b)) or "") .. " "
    t.setCursorPos(math.max(1, W - #right + 1), 1)
    t.write(right)
    if generating then
        t.setCursorPos(math.floor((W - 18) / 2) + 1, math.floor(H / 2))
        t.setBackgroundColour(colors.lightGray)
        t.setTextColour(colors.black)
        t.write("Making a puzzle...")
        return
    end
    -- the grid: box lines in grey, squares white
    for y = 0, GRID_H - 1 do
        t.setCursorPos(OX, OY + y)
        t.setBackgroundColour(colors.gray)
        t.write((" "):rep(GRID_W))
    end
    local sr, sc = sel[1], sel[2]
    local selN = grid[sr][sc]
    for r = 1, 9 do
        for c = 1, 9 do
            local n = grid[r][c]
            local bg = colors.white
            if r == sr or c == sc or (math.floor((r - 1) / 3) == math.floor((sr - 1) / 3) and math.floor((c - 1) / 3) == math.floor((sc - 1) / 3)) then
                bg = colors.lightBlue
            end
            if selN ~= 0 and n == selN then bg = colors.cyan end
            if r == sr and c == sc then bg = colors.yellow end
            local fg = given[r][c] and colors.black or colors.blue
            if not given[r][c] and clash(r, c) then fg = colors.red end
            t.setCursorPos(cellX(c), cellY(r))
            t.setBackgroundColour(bg)
            t.setTextColour(fg)
            t.write(n == 0 and "   " or (" " .. n .. " "))
        end
    end
    -- number bar for touch screens, and the message line
    local barY = OY + GRID_H
    if barY <= H then
        t.setCursorPos(OX, barY)
        for n = 1, 9 do
            t.setBackgroundColour(colors.white)
            t.setTextColour(colors.blue)
            t.write(" " .. n)
        end
        t.setBackgroundColour(colors.red)
        t.setTextColour(colors.white)
        t.write(" x ")
        t.setBackgroundColour(colors.lightGray)
        t.setTextColour(colors.gray)
        t.write(" N D")
    end
    if doneTime then
        local msg = " Solved in " .. clock(doneTime - startTime) .. "! N for another "
        t.setCursorPos(math.max(1, math.floor((W - #msg) / 2) + 1), 2)
        t.setBackgroundColour(colors.green)
        t.setTextColour(colors.white)
        t.write(msg)
    end
end

local function start()
    generating = true
    startTime, doneTime = startTime or os.epoch("utc"), nil
    draw()
    newPuzzle()
    generating = false
    draw()
end

local function put(n)
    if doneTime then return end
    local r, c = sel[1], sel[2]
    if given[r][c] then return end
    grid[r][c] = n
    if solved() then
        doneTime = os.epoch("utc")
        local took = doneTime - startTime
        local b = best()
        if not b or took < b then
            settings.set("sudoku.best." .. LEVELS[level].name, took)
            pcall(settings.save)
        end
    end
    draw()
end

local function newLevel()
    level = level % #LEVELS + 1
    settings.set("sudoku.level", level)
    pcall(settings.save)
    start()
end

math.randomseed(os.epoch("utc"))
start()
local tick = os.startTimer(1)
while true do
    local ev, a, b, c = os.pullEvent()
    if ev == "timer" and a == tick then
        if not doneTime and not generating then draw() end
        tick = os.startTimer(1)
    elseif ev == "key" then
        if a == keys.up then sel[1] = (sel[1] - 2) % 9 + 1 draw()
        elseif a == keys.down then sel[1] = sel[1] % 9 + 1 draw()
        elseif a == keys.left then sel[2] = (sel[2] - 2) % 9 + 1 draw()
        elseif a == keys.right then sel[2] = sel[2] % 9 + 1 draw()
        elseif a == keys.backspace or a == keys.delete or a == keys.zero then put(0)
        elseif a == keys.n then start()
        elseif a == keys.d then newLevel()
        end
    elseif ev == "char" and a:match("^[1-9]$") then
        put(tonumber(a))
    elseif ev == "mouse_click" or ev == "monitor_touch" then
        local x, y = b, c
        local barY = OY + GRID_H
        if y == barY then
            local i = math.floor((x - OX) / 2) + 1
            if x >= OX and x <= OX + 17 and i >= 1 and i <= 9 then put(i)
            elseif x >= OX + 18 and x <= OX + 20 then put(0)
            elseif x >= OX + 22 and x <= OX + 23 then start()
            elseif x >= OX + 24 and x <= OX + 25 then newLevel() end
        else
            for r = 1, 9 do
                for cc = 1, 9 do
                    if y == cellY(r) and x >= cellX(cc) and x <= cellX(cc) + 2 then
                        sel = { r, cc }
                        draw()
                    end
                end
            end
        end
    elseif ev == "term_resize" then
        draw()
    end
end
