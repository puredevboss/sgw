if _G.__gui then
    _G.__gui.running = false
    if _G.__gui.conn then pcall(function() _G.__gui.conn:Disconnect() end) end
    if _G.__gui.input then pcall(function() _G.__gui.input:Disconnect() end) end
    if _G.__gui._delPoll then pcall(function() _G.__gui._delPoll:Disconnect() end) end
    for _, d in ipairs(_G.__gui.draws or {}) do pcall(d.Remove, d) end
    _G.__gui = nil
end
if _G.__tracer then
    _G.__tracer.running = false
    if _G.__tracer.conn then pcall(function() _G.__tracer.conn:Disconnect() end) end
    for _, s in ipairs(_G.__tracer.pool or {}) do
        for _, ln in ipairs(s.lines or {}) do pcall(ln.Remove, ln) end
        if s.burst then pcall(s.burst.Remove, s.burst) end
        if s.burst2 then pcall(s.burst2.Remove, s.burst2) end
    end
    _G.__tracer = nil
end
if _G.__botESP then
    _G.__botESP.running = false
    for _, h in pairs(_G.__botESP.handles or {}) do pcall(function() h:Remove() end) end
    _G.__botESP = nil
end

local Players    = game:GetService("Players")
local RunService = game:GetService("RunService")
local LP         = Players.LocalPlayer
local Mouse      = LP:GetMouse()

local PRESETS = {
    { n="Candy",   a=Color3.fromRGB(255,120,220), b=Color3.fromRGB(100,220,255) },
    { n="Inferno", a=Color3.fromRGB(255,210,0),   b=Color3.fromRGB(255,30,0)    },
    { n="Ocean",   a=Color3.fromRGB(0,210,255),   b=Color3.fromRGB(60,60,255)   },
    { n="Galaxy",  a=Color3.fromRGB(160,70,255),  b=Color3.fromRGB(255,80,190)  },
    { n="Frost",   a=Color3.fromRGB(255,255,255), b=Color3.fromRGB(80,200,255)  },
    { n="Aurora",  a=Color3.fromRGB(60,255,170),  b=Color3.fromRGB(150,80,255)  },
    { n="Venom",   a=Color3.fromRGB(170,255,0),   b=Color3.fromRGB(0,200,90)    },
    { n="Sunset",  a=Color3.fromRGB(255,60,60),   b=Color3.fromRGB(255,200,40)  },
    { n="Rainbow", a=Color3.fromRGB(255,0,0),     b=Color3.fromRGB(128,0,255), rainbow=true },
    { n="Red",     a=Color3.fromRGB(255,45,45),   b=Color3.fromRGB(255,45,45)   },
    { n="Green",   a=Color3.fromRGB(40,230,80),   b=Color3.fromRGB(40,230,80)   },
    { n="Gold",    a=Color3.fromRGB(255,195,40),  b=Color3.fromRGB(255,195,40)  },
    { n="White",   a=Color3.fromRGB(245,245,250), b=Color3.fromRGB(245,245,250) },
}

_G.__tracer = {
    running=true, enabled=true, pool={},
    presetIdx=1, colorA=PRESETS[1].a, colorB=PRESETS[1].b, rainbow=false,
    duration=0.45, segments=22, thickness=2, muzzleOffset=1.8,
    animated=true, waveAmp=10, waveFreq=0.8, waveSpeed=18,
    lastFire={}, toolList={},
}
_G.__botESP = { running=true, enabled=true, handles={}, tracked={} }

local function lerpC(a,b,t)
    return Color3.new(a.R+(b.R-a.R)*t, a.G+(b.G-a.G)*t, a.B+(b.B-a.B)*t)
end

local function hsv(h)
    return Color3.fromHSV(h % 1, 1, 1)
end

local function getOrigin()
    local char = LP.Character
    if not char then return nil end
    for _, c in ipairs(char:GetChildren()) do
        if c.ClassName == "Tool" then
            local h = c:FindFirstChild("Handle")
            if h then
                local cf = h.CFrame
                return cf.Position + cf.LookVector * _G.__tracer.muzzleOffset
            end
        end
    end
end

local rp = RaycastParams.new()
rp.FilterType = Enum.RaycastFilterType.Exclude
rp.IgnoreWater = true

local function spawnTracer()
    if not _G.__tracer.enabled then return end
    local origin = getOrigin()
    if not origin then return end
    local camCF = workspace.CurrentCamera.CFrame
    rp.FilterDescendantsInstances = { LP.Character }
    local r = workspace:Raycast(camCF.Position, camCF.LookVector * 2000, rp)
    local hitPos = r and r.Position or (camCF.Position + camCF.LookVector * 2000)

    local n = _G.__tracer.segments
    local lines = {}
    for i = 1, n do
        local ln = Drawing.new("Line")
        ln.Thickness    = _G.__tracer.thickness
        ln.Transparency = 1
        ln.Visible      = false
        ln.ZIndex       = 5
        lines[i] = ln
    end

    local burst, burst2
    if _G.__tracer.animated and r then
        burst = Drawing.new("Circle")
        burst.Filled = false
        burst.Thickness = 2
        burst.NumSides = 32
        burst.Visible = false
        burst.ZIndex = 6
        burst2 = Drawing.new("Circle")
        burst2.Filled = false
        burst2.Thickness = 1
        burst2.NumSides = 20
        burst2.Visible = false
        burst2.ZIndex = 6
    end

    local seed = math.random() * math.pi * 2
    table.insert(_G.__tracer.pool, {
        lines = lines, burst = burst, burst2 = burst2,
        t = os.clock(), a = origin, b = hitPos,
        seed = seed, hueOff = math.random(),
    })
end

local function refreshTools()
    local list = {}
    local char = LP.Character
    if char then
        for _, c in ipairs(char:GetChildren()) do
            if c.ClassName == "Tool" and c:GetAttribute("Weapon") then
                table.insert(list, c)
            end
        end
    end
    _G.__tracer.toolList = list
end

local function registerNPC(npc)
    if _G.__botESP.tracked[npc.Name] then return end
    local ok, h = pcall(RegisterModel, {
        entry = npc,
        GetDisplayName = function() return "[BOT] "..npc.Name end,
        GetHead = function() return npc:FindFirstChild("Head") end,
        GetRoot = function() return npc:FindFirstChild("HumanoidRootPart") end,
        GetHealth = function() local hum=npc:FindFirstChildOfClass("Humanoid"); return hum and hum.Health or 100 end,
        GetMaxHealth = function() local hum=npc:FindFirstChildOfClass("Humanoid"); return hum and hum.MaxHealth or 100 end,
    })
    if ok and h then
        _G.__botESP.handles[npc.Name] = h
        _G.__botESP.tracked[npc.Name] = true
    end
end

local function clearBotESP()
    for name, h in pairs(_G.__botESP.handles) do
        pcall(function() h:Remove() end)
        _G.__botESP.handles[name] = nil
        _G.__botESP.tracked[name] = nil
    end
end

task.spawn(function()
    while _G.__botESP and _G.__botESP.running do
        local Dummies = workspace:FindFirstChild("Dummies")
        if _G.__botESP.enabled and Dummies then
            for _, c in ipairs(Dummies:GetChildren()) do
                if c.ClassName == "Model" and not _G.__botESP.tracked[c.Name] then
                    registerNPC(c)
                end
            end
            for name, h in pairs(_G.__botESP.handles) do
                if not Dummies:FindFirstChild(name) then
                    pcall(function() h:Remove() end)
                    _G.__botESP.handles[name] = nil
                    _G.__botESP.tracked[name] = nil
                end
            end
        end
        task.wait(2)
    end
end)

_G.__gui = { running=true, visible=true, draws={}, buttons={}, _delDown=false }

local PANEL_X, PANEL_Y = 24, 180
local PANEL_W, PANEL_H = 280, 318

local function mkDraw(t) local d=Drawing.new(t); table.insert(_G.__gui.draws, d); return d end

local function mkButton(x, y, w, h, label, onClick)
    local bg = mkDraw("Square")
    bg.Position = Vector2.new(x, y); bg.Size = Vector2.new(w, h)
    bg.Color = Color3.fromRGB(28,28,36); bg.Filled = true
    bg.Transparency = 0.95; bg.ZIndex = 13
    local border = mkDraw("Square")
    border.Position = Vector2.new(x, y); border.Size = Vector2.new(w, h)
    border.Color = Color3.fromRGB(80,80,100); border.Filled = false
    border.Thickness = 1; border.ZIndex = 14
    local txt = mkDraw("Text")
    txt.Position = Vector2.new(x + w/2, y + h/2 - 7)
    txt.Size = 13; txt.Color = Color3.fromRGB(230,230,240)
    txt.Center = true; txt.Outline = true; txt.Font = 2; txt.ZIndex = 15
    txt.Text = label
    local btn = { x=x, y=y, w=w, h=h, bg=bg, border=border, txt=txt, onClick=onClick }
    table.insert(_G.__gui.buttons, btn)
    return btn
end

local bg = mkDraw("Square")
bg.Position = Vector2.new(PANEL_X, PANEL_Y)
bg.Size = Vector2.new(PANEL_W, PANEL_H)
bg.Color = Color3.fromRGB(14,14,18); bg.Filled = true
bg.Transparency = 0.85; bg.ZIndex = 10

local border = mkDraw("Square")
border.Position = Vector2.new(PANEL_X, PANEL_Y)
border.Size = Vector2.new(PANEL_W, PANEL_H)
border.Color = Color3.fromRGB(255,120,220); border.Thickness = 1
border.Filled = false; border.ZIndex = 11

local accent = mkDraw("Square")
accent.Position = Vector2.new(PANEL_X, PANEL_Y)
accent.Size = Vector2.new(PANEL_W, 24)
accent.Color = Color3.fromRGB(100,220,255); accent.Filled = true
accent.Transparency = 0.25; accent.ZIndex = 12

local title = mkDraw("Text")
title.Position = Vector2.new(PANEL_X + 12, PANEL_Y + 5)
title.Size = 15; title.Color = Color3.fromRGB(255,255,255)
title.Font = 2; title.Outline = true; title.ZIndex = 15
title.Text = "SGW"

local hideHint = mkDraw("Text")
hideHint.Size = 12; hideHint.Color = Color3.fromRGB(180,180,195)
hideHint.Font = 0; hideHint.Outline = true; hideHint.ZIndex = 15
hideHint.Text = "hide: DEL"
hideHint.Position = Vector2.new(PANEL_X + PANEL_W - 10 - hideHint.TextBounds.X, PANEL_Y + 7)

local function sectionLabel(y, text)
    local t = mkDraw("Text")
    t.Position = Vector2.new(PANEL_X + 12, y)
    t.Size = 12; t.Color = Color3.fromRGB(140,140,160)
    t.Font = 0; t.Outline = true; t.ZIndex = 13
    t.Text = text
    return t
end

sectionLabel(PANEL_Y + 34, "FEATURES")

local tracerBtn = mkButton(PANEL_X + 12, PANEL_Y + 52, 82, 26, "Tracers: ON", function()
    _G.__tracer.enabled = not _G.__tracer.enabled
    if not _G.__tracer.enabled then
        for _, s in ipairs(_G.__tracer.pool) do
            for _, ln in ipairs(s.lines) do pcall(ln.Remove, ln) end
            if s.burst then pcall(s.burst.Remove, s.burst) end
            if s.burst2 then pcall(s.burst2.Remove, s.burst2) end
        end
        _G.__tracer.pool = {}
    end
end)

local animBtn = mkButton(PANEL_X + 102, PANEL_Y + 52, 72, 26, "Anim: ON", function()
    _G.__tracer.animated = not _G.__tracer.animated
end)

local espBtn = mkButton(PANEL_X + 182, PANEL_Y + 52, 86, 26, "Bot ESP: ON", function()
    _G.__botESP.enabled = not _G.__botESP.enabled
    if not _G.__botESP.enabled then clearBotESP() end
end)

sectionLabel(PANEL_Y + 90, "TRACER COLOR")

local colorPrev = mkDraw("Square")
colorPrev.Position = Vector2.new(PANEL_X + 12, PANEL_Y + 108)
colorPrev.Size = Vector2.new(64, 26); colorPrev.Color = PRESETS[1].a
colorPrev.Filled = true; colorPrev.ZIndex = 13

local colorPrevB = mkDraw("Square")
colorPrevB.Position = Vector2.new(PANEL_X + 76, PANEL_Y + 108)
colorPrevB.Size = Vector2.new(64, 26); colorPrevB.Color = PRESETS[1].b
colorPrevB.Filled = true; colorPrevB.ZIndex = 13

local function applyPreset()
    local p = PRESETS[_G.__tracer.presetIdx]
    _G.__tracer.colorA = p.a; _G.__tracer.colorB = p.b
    _G.__tracer.rainbow = p.rainbow == true
end

local prevBtn = mkButton(PANEL_X + 148, PANEL_Y + 108, 56, 26, "<", function()
    _G.__tracer.presetIdx = _G.__tracer.presetIdx - 1
    if _G.__tracer.presetIdx < 1 then _G.__tracer.presetIdx = #PRESETS end
    applyPreset()
end)
local nextBtn = mkButton(PANEL_X + 212, PANEL_Y + 108, 56, 26, ">", function()
    _G.__tracer.presetIdx = (_G.__tracer.presetIdx % #PRESETS) + 1
    applyPreset()
end)

local colorName = mkDraw("Text")
colorName.Position = Vector2.new(PANEL_X + 12, PANEL_Y + 140)
colorName.Size = 13; colorName.Color = Color3.fromRGB(230,230,240)
colorName.Font = 2; colorName.Outline = true; colorName.ZIndex = 14
colorName.Text = "Candy"

sectionLabel(PANEL_Y + 166, "MUZZLE OFFSET")
local offMinus = mkButton(PANEL_X + 12, PANEL_Y + 184, 36, 26, "-", function()
    _G.__tracer.muzzleOffset = math.max(0, _G.__tracer.muzzleOffset - 0.2)
end)
local offVal = mkDraw("Text")
offVal.Position = Vector2.new(PANEL_X + 72, PANEL_Y + 188)
offVal.Size = 14; offVal.Color = Color3.fromRGB(100,220,255)
offVal.Font = 2; offVal.Outline = true; offVal.Center = true; offVal.ZIndex = 14
offVal.Text = "1.8"
local offPlus = mkButton(PANEL_X + 108, PANEL_Y + 184, 36, 26, "+", function()
    _G.__tracer.muzzleOffset = math.min(6, _G.__tracer.muzzleOffset + 0.2)
end)

local fadeLabel = mkDraw("Text")
fadeLabel.Position = Vector2.new(PANEL_X + 160, PANEL_Y + 166)
fadeLabel.Size = 12; fadeLabel.Color = Color3.fromRGB(140,140,160)
fadeLabel.Font = 0; fadeLabel.Outline = true; fadeLabel.ZIndex = 13
fadeLabel.Text = "FADE"

local durMinus = mkButton(PANEL_X + 160, PANEL_Y + 184, 30, 26, "-", function()
    _G.__tracer.duration = math.max(0.05, _G.__tracer.duration - 0.05)
end)
local durVal = mkDraw("Text")
durVal.Position = Vector2.new(PANEL_X + 215, PANEL_Y + 188)
durVal.Size = 14; durVal.Color = Color3.fromRGB(100,220,255)
durVal.Font = 2; durVal.Outline = true; durVal.Center = true; durVal.ZIndex = 14
durVal.Text = "0.45s"
local durPlus = mkButton(PANEL_X + 238, PANEL_Y + 184, 30, 26, "+", function()
    _G.__tracer.duration = math.min(2, _G.__tracer.duration + 0.05)
end)

sectionLabel(PANEL_Y + 220, "WAVE AMP")
local waveMinus = mkButton(PANEL_X + 12, PANEL_Y + 238, 36, 26, "-", function()
    _G.__tracer.waveAmp = math.max(0, _G.__tracer.waveAmp - 2)
end)
local waveVal = mkDraw("Text")
waveVal.Position = Vector2.new(PANEL_X + 72, PANEL_Y + 242)
waveVal.Size = 14; waveVal.Color = Color3.fromRGB(100,220,255)
waveVal.Font = 2; waveVal.Outline = true; waveVal.Center = true; waveVal.ZIndex = 14
waveVal.Text = "10"
local wavePlus = mkButton(PANEL_X + 108, PANEL_Y + 238, 36, 26, "+", function()
    _G.__tracer.waveAmp = math.min(60, _G.__tracer.waveAmp + 2)
end)

local clearBtn = mkButton(PANEL_X + 160, PANEL_Y + 238, 108, 26, "Clear Trails", function()
    for _, s in ipairs(_G.__tracer.pool) do
        for _, ln in ipairs(s.lines) do pcall(ln.Remove, ln) end
        if s.burst then pcall(s.burst.Remove, s.burst) end
        if s.burst2 then pcall(s.burst2.Remove, s.burst2) end
    end
    _G.__tracer.pool = {}
end)

sectionLabel(PANEL_Y + 274, "THICKNESS")
local thMinus = mkButton(PANEL_X + 100, PANEL_Y + 272, 24, 22, "-", function()
    _G.__tracer.thickness = math.max(1, _G.__tracer.thickness - 1)
end)
local thVal = mkDraw("Text")
thVal.Position = Vector2.new(PANEL_X + 148, PANEL_Y + 274)
thVal.Size = 14; thVal.Color = Color3.fromRGB(100,220,255)
thVal.Font = 2; thVal.Outline = true; thVal.Center = true; thVal.ZIndex = 14
thVal.Text = "2"
local thPlus = mkButton(PANEL_X + 172, PANEL_Y + 272, 24, 22, "+", function()
    _G.__tracer.thickness = math.min(10, _G.__tracer.thickness + 1)
end)

local function setVisible(v)
    _G.__gui.visible = v
    for _, d in ipairs(_G.__gui.draws) do d.Visible = v end
end

local function redraw()
    tracerBtn.txt.Text = "Tracers: " .. (_G.__tracer.enabled and "ON" or "OFF")
    tracerBtn.border.Color = _G.__tracer.enabled and Color3.fromRGB(100,255,160) or Color3.fromRGB(255,100,120)
    animBtn.txt.Text = "Anim: " .. (_G.__tracer.animated and "ON" or "OFF")
    animBtn.border.Color = _G.__tracer.animated and Color3.fromRGB(100,255,160) or Color3.fromRGB(255,100,120)
    espBtn.txt.Text = "Bot ESP: " .. (_G.__botESP.enabled and "ON" or "OFF")
    espBtn.border.Color = _G.__botESP.enabled and Color3.fromRGB(100,255,160) or Color3.fromRGB(255,100,120)
    colorPrev.Color = _G.__tracer.colorA
    colorPrevB.Color = _G.__tracer.colorB
    colorName.Text = PRESETS[_G.__tracer.presetIdx].n
    offVal.Text = string.format("%.1f", _G.__tracer.muzzleOffset)
    durVal.Text = string.format("%.2fs", _G.__tracer.duration)
    thVal.Text  = tostring(_G.__tracer.thickness)
    waveVal.Text = tostring(math.floor(_G.__tracer.waveAmp))
end

local mouseDown = false
local hovered = nil

local function pointIn(btn, mx, my)
    return mx >= btn.x and mx <= btn.x + btn.w and my >= btn.y and my <= btn.y + btn.h
end

local lastRefresh = 0
_G.__gui.conn = RunService.RenderStepped:Connect(function()
    if not _G.__gui.running then return end
    local now = os.clock()
    if now - lastRefresh > 1 then refreshTools(); lastRefresh = now end

    local delDown = iskeypressed(127) or iskeypressed(46)
    if delDown and not _G.__gui._delDown then
        setVisible(not _G.__gui.visible)
    end
    _G.__gui._delDown = delDown

    if _G.__tracer.enabled then
        for _, tool in ipairs(_G.__tracer.toolList) do
            if tool.Parent then
                local key = tool:GetAttribute("IdCopie") or tool.Name
                local v = tool:GetAttribute("EclatTir")
                if v ~= _G.__tracer.lastFire[key] then
                    if _G.__tracer.lastFire[key] ~= nil then spawnTracer() end
                    _G.__tracer.lastFire[key] = v
                end
            end
        end
    end

    local dur = _G.__tracer.duration
    local animated = _G.__tracer.animated
    local waveAmp = _G.__tracer.waveAmp
    local waveFreq = _G.__tracer.waveFreq
    local waveSpeed = _G.__tracer.waveSpeed
    local rainbow = _G.__tracer.rainbow

    for i = #_G.__tracer.pool, 1, -1 do
        local seg = _G.__tracer.pool[i]
        local age = now - seg.t
        if age >= dur then
            for _, ln in ipairs(seg.lines) do pcall(ln.Remove, ln) end
            if seg.burst then pcall(seg.burst.Remove, seg.burst) end
            if seg.burst2 then pcall(seg.burst2.Remove, seg.burst2) end
            table.remove(_G.__tracer.pool, i)
        else
            local life = age / dur
            local alpha = 1 - life
            local n = #seg.lines
            local scroll = age * waveSpeed * 0.1

            local screenPts = {}
            local visPts = {}
            for j = 0, n do
                local t = j / n
                local p = seg.a:Lerp(seg.b, t)
                local sp, vis = WorldToScreen(p)
                screenPts[j] = sp
                visPts[j] = vis
            end

            local pulse = animated and (1 + math.sin(age * 40) * 0.4) or 1

            for j = 1, n do
                local ln = seg.lines[j]
                local s0, s1 = screenPts[j-1], screenPts[j]
                local v0, v1 = visPts[j-1], visPts[j]
                if v0 and v1 then
                    if animated and waveAmp > 0 then
                        local dx = s1.X - s0.X
                        local dy = s1.Y - s0.Y
                        local len = math.sqrt(dx*dx + dy*dy)
                        if len > 0.001 then
                            local px, py = -dy/len, dx/len
                            local phase0 = (j-1) * waveFreq + age * waveSpeed + seg.seed
                            local phase1 = j * waveFreq + age * waveSpeed + seg.seed
                            local decay = 1 - life * 0.5
                            local a0 = math.sin(phase0) * waveAmp * decay
                            local a1 = math.sin(phase1) * waveAmp * decay
                            s0 = Vector2.new(s0.X + px*a0, s0.Y + py*a0)
                            s1 = Vector2.new(s1.X + px*a1, s1.Y + py*a1)
                        end
                    end

                    local colT = (j-0.5)/n
                    local col
                    if rainbow then
                        col = hsv((seg.hueOff + colT + age * 2) % 1)
                    elseif animated then
                        local phase = (colT + scroll) % 1
                        if phase > 0.5 then phase = 1 - phase end
                        col = lerpC(_G.__tracer.colorA, _G.__tracer.colorB, phase * 2)
                    else
                        col = lerpC(_G.__tracer.colorA, _G.__tracer.colorB, colT)
                    end

                    ln.From = s0
                    ln.To = s1
                    ln.Color = col
                    ln.Thickness = _G.__tracer.thickness * pulse
                    ln.Transparency = alpha
                    ln.Visible = true
                else
                    ln.Visible = false
                end
            end

            if animated and seg.burst then
                local hitSP, hitVis = WorldToScreen(seg.b)
                if hitVis then
                    local r1 = life * 80
                    local r2 = life * 140
                    seg.burst.Position = hitSP
                    seg.burst.Radius = r1
                    seg.burst.Color = rainbow and hsv((seg.hueOff + age*2) % 1) or _G.__tracer.colorA
                    seg.burst.Transparency = alpha * 0.9
                    seg.burst.Visible = true
                    if seg.burst2 then
                        seg.burst2.Position = hitSP
                        seg.burst2.Radius = r2
                        seg.burst2.Color = rainbow and hsv((seg.hueOff + 0.5 + age*2) % 1) or _G.__tracer.colorB
                        seg.burst2.Transparency = alpha * 0.5
                        seg.burst2.Visible = true
                    end
                else
                    seg.burst.Visible = false
                    if seg.burst2 then seg.burst2.Visible = false end
                end
            elseif seg.burst then
                seg.burst.Visible = false
                if seg.burst2 then seg.burst2.Visible = false end
            end
        end
    end

    if _G.__gui.visible then
        local mx, my = Mouse.X, Mouse.Y
        local newHover = nil
        for _, btn in ipairs(_G.__gui.buttons) do
            if pointIn(btn, mx, my) then newHover = btn; break end
        end
        if newHover ~= hovered then
            if hovered then hovered.bg.Color = Color3.fromRGB(28,28,36) end
            if newHover then newHover.bg.Color = Color3.fromRGB(50,50,70) end
            hovered = newHover
        end

        local pressed = ismouse1pressed()
        if pressed and not mouseDown then
            if newHover and newHover.onClick then
                newHover.onClick()
            end
        end
        mouseDown = pressed

        redraw()
    end
end)

refreshTools()
redraw()
print("work in progress, probably buggy.")
