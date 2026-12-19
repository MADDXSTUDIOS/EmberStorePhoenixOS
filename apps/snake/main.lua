-- Snake. Steer with the arrow keys (or WASD), eat the apples, don't hit the walls
-- or yourself. Every apple makes you longer and a little faster.
--   Space or P: pause   Enter: new game   1 / 2 / 3: slow / normal / fast
-- On a touch screen: tap above, below, left or right of the snake's head to turn,
-- and tap the top bar to pause. The board fills the window, so make it bigger for
-- a bigger board. Your best score is kept for each speed.
local t = term.current()

local SPEEDS = { { name = "Slow", step = 0.22 }, { name = "Normal", step = 0.15 }, { name = "Fast", step = 0.09 } }
local speed = tonumber(settings.get("snake.speed")) or 2
if not SPEEDS[speed] then speed = 2 end

local BG, WALL, BODY, HEAD, APPLE = colors.green, colors.gray, colors.lime, colors.yellow, colors.red
local W, H, cols, rows
local snake, dir, nextDir, apple, score, state, grow, stepTime

-- The board is drawn two characters wide per square, so squares look square.
local function measure()
    W, H = t.getSize()
    cols = math.max(5, math.floor((W - 2) / 2))
    rows = math.max(4, H - 3)
end

local function best()
    return tonumber(settings.get("snake.best." .. SPEEDS[speed].name)) or 0
end

local function placeApple()
    local taken = {}
    for _, s in ipairs(snake) do taken[s.y * 1000 + s.x] = true end
    local free = {}
    for y = 1, rows do
        for x = 1, cols do
            if not taken[y * 1000 + x] then free[#free + 1] = { x = x, y = y } end
        end
    end
    apple = #free > 0 and free[math.random(#free)] or nil
end

local function newGame()
    measure()
    local cx, cy = math.floor(cols / 2), math.floor(rows / 2)
    snake = { { x = cx, y = cy }, { x = cx - 1, y = cy }, { x = cx - 2, y = cy } }
    dir, nextDir = { 1, 0 }, { 1, 0 }
    score, grow, state = 0, 0, "ready"
    stepTime = SPEEDS[speed].step
    placeApple()
end

local function square(x, y, colour, text, fg)
    t.setCursorPos(1 + (x - 1) * 2 + 1, y + 2)
    t.setBackgroundColour(colour)
    t.setTextColour(fg or colors.white)
    t.write(text or "  ")
end

local function centre(y, text, fg, bg)
    t.setCursorPos(math.max(1, math.floor((W - #text) / 2) + 1), y)
    t.setTextColour(fg)
    t.setBackgroundColour(bg)
    t.write(text)
end

local function draw()
    t.setBackgroundColour(WALL)
    t.clear()
    -- top bar: score, best, speed
    t.setCursorPos(1, 1)
    t.setBackgroundColour(colors.black)
    t.setTextColour(colors.white)
    t.write((" "):rep(W))
    t.setCursorPos(2, 1)
    t.write("Score " .. score)
    local right = SPEEDS[speed].name .. "  Best " .. math.max(best(), score) .. " "
    t.setCursorPos(math.max(1, W - #right + 1), 1)
    t.setTextColour(colors.lightGray)
    t.write(right)
    -- the field
    for y = 1, rows do
        t.setCursorPos(2, y + 2)
        t.setBackgroundColour(BG)
        t.write((" "):rep(cols * 2))
    end
    if apple then square(apple.x, apple.y, APPLE) end
    for i = #snake, 1, -1 do
        local s = snake[i]
        if i == 1 then
            local eyes = dir[1] > 0 and " :" or dir[1] < 0 and ": " or ".."
            square(s.x, s.y, HEAD, eyes, colors.black)
        else
            square(s.x, s.y, BODY)
        end
    end
    -- messages go below the middle, where the snake starts
    local mid = math.min(H - 1, math.floor(rows / 2) + 5)
    if state == "ready" then
        centre(mid, " Arrow keys to start ", colors.black, colors.white)
        centre(mid + 1, " 1/2/3: speed (" .. SPEEDS[speed].name .. ") ", colors.gray, colors.white)
    elseif state == "paused" then
        centre(mid, " Paused: Space to carry on ", colors.black, colors.white)
    elseif state == "over" then
        local msg = score > 0 and score >= best() and " New best: " .. score .. "! " or " Game over: " .. score .. " "
        centre(mid, msg, colors.white, colors.red)
        centre(mid + 1, " Enter to play again ", colors.black, colors.white)
    end
end

local function gameOver()
    state = "over"
    if score > best() then
        settings.set("snake.best." .. SPEEDS[speed].name, score)
        pcall(settings.save)
    end
end

local function step()
    -- no turning straight back on yourself
    if nextDir[1] ~= -dir[1] or nextDir[2] ~= -dir[2] then dir = nextDir end
    local head = snake[1]
    local nx, ny = head.x + dir[1], head.y + dir[2]
    if nx < 1 or nx > cols or ny < 1 or ny > rows then return gameOver() end
    -- the tail moves out of the way this step, unless it's growing
    local last = grow > 0 and #snake or #snake - 1
    for i = 1, last do
        if snake[i].x == nx and snake[i].y == ny then return gameOver() end
    end
    table.insert(snake, 1, { x = nx, y = ny })
    if apple and nx == apple.x and ny == apple.y then
        score = score + 1
        grow = grow + 2
        stepTime = math.max(0.05, stepTime * 0.97)
        placeApple()
        if not apple then return gameOver() end -- the whole board is snake: you win, really
    end
    if grow > 0 then grow = grow - 1 else table.remove(snake) end
end

local KEYS = {
    [keys.up] = { 0, -1 }, [keys.w] = { 0, -1 },
    [keys.down] = { 0, 1 }, [keys.s] = { 0, 1 },
    [keys.left] = { -1, 0 }, [keys.a] = { -1, 0 },
    [keys.right] = { 1, 0 }, [keys.d] = { 1, 0 },
}

local function turn(d)
    nextDir = d
    if state == "ready" then
        -- starting off backwards into your own tail: face the other way first
        if d[1] == -dir[1] and d[2] == -dir[2] then
            local head = snake[1]
            for i, s in ipairs(snake) do snake[i] = { x = head.x - (s.x - head.x), y = s.y } end
            dir = d
        end
        state = "playing"
    end
end

math.randomseed(os.epoch and os.epoch("utc") or os.time())
newGame()
draw()
local timer = os.startTimer(stepTime)
while true do
    local ev, a, b, c = os.pullEvent()
    if ev == "timer" and a == timer then
        if state == "playing" then step() draw() end
        timer = os.startTimer(stepTime)
    elseif ev == "key" then
        if KEYS[a] and (state == "playing" or state == "ready") then
            turn(KEYS[a])
        elseif (a == keys.space or a == keys.p) and (state == "playing" or state == "paused") then
            state = state == "playing" and "paused" or "playing"
            draw()
        elseif a == keys.enter and (state == "over" or state == "paused") then
            newGame()
            draw()
        elseif state ~= "playing" and (a == keys.one or a == keys.two or a == keys.three) then
            speed = a == keys.one and 1 or a == keys.two and 2 or 3
            settings.set("snake.speed", speed)
            pcall(settings.save)
            newGame()
            draw()
        end
    elseif ev == "mouse_click" or ev == "monitor_touch" then
        local x, y = b, c
        if y == 1 then
            if state == "playing" or state == "paused" then state = state == "playing" and "paused" or "playing" draw() end
        elseif state == "over" then
            newGame()
            draw()
        else
            -- tap beside the head to turn that way
            local head = snake[1]
            local hx, hy = 2 + (head.x - 1) * 2, head.y + 2
            local dx, dy = (x - hx) / 2, y - hy
            if math.abs(dx) > math.abs(dy) then turn({ dx > 0 and 1 or -1, 0 })
            elseif dy ~= 0 then turn({ 0, dy > 0 and 1 or -1 }) end
        end
    elseif ev == "term_resize" then
        -- a different board size: a new board to fit it
        newGame()
        draw()
    end
end
