--[[
    Tobi Auto Click Hub
    Auto clicker + Farm (Spawn Point / TP Point) + Anti Lag para Roblox

    Abas:
    Click  -> mira, velocidade (digite ou use - e +), START/STOP
    Farm   -> salvar Spawn e TP, ir até eles, voltar sozinho ao Spawn quando morrer
    Lag    -> Anti Lag (remove sombras, texturas, partículas e efeitos) + FPS
]]

-- CONFIGURAÇÃO
local MIN_CPS = 1
local MAX_CPS = 500          -- limite máximo de cliques por segundo
local MAX_PER_FRAME = 25     -- máximo de cliques por frame (evita congelar o jogo)
local START_CPS = 10

-- Imagem do botão minimizado (Tobi). Troque SEU_USUARIO e SEU_REPO pelos do seu GitHub.
-- O arquivo tobi.png precisa estar no repositório (link "Raw").
local TOGGLE_IMAGE_URL = "https://raw.githubusercontent.com/SEU_USUARIO/SEU_REPO/main/tobi.png"

local Players = game:GetService("Players")
local Player = Players.LocalPlayer
local VIM = game:GetService("VirtualInputManager")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local parent = (gethui and gethui()) or Player:WaitForChild("PlayerGui")
pcall(function() parent.TobiAutoClickHub:Destroy() end)

local ScreenGui = Instance.new("ScreenGui")
ScreenGui.Name = "TobiAutoClickHub"
ScreenGui.ResetOnSpawn = false
ScreenGui.IgnoreGuiInset = true
ScreenGui.Parent = parent

local FAKE_TOUCH_ID = 77 -- ID separado do seu dedo (evita travar a câmera)

local COLOR_ON = Color3.fromRGB(0, 170, 255)
local COLOR_OFF = Color3.fromRGB(55, 55, 70)
local COLOR_GREEN = Color3.fromRGB(0, 170, 0)
local COLOR_RED = Color3.fromRGB(200, 0, 0)

---------------------------------------------------------------------
-- Helpers de UI
---------------------------------------------------------------------
local function round(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 10)
	c.Parent = o
end

local function label(props)
	local l = Instance.new("TextLabel")
	l.BackgroundColor3 = Color3.fromRGB(55, 55, 70)
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextScaled = true
	l.Font = Enum.Font.GothamBold
	for k, v in pairs(props) do l[k] = v end
	return l
end

local function button(props)
	local b = Instance.new("TextButton")
	b.TextScaled = true
	b.Font = Enum.Font.GothamBold
	b.TextColor3 = Color3.new(1, 1, 1)
	for k, v in pairs(props) do b[k] = v end
	round(b, 12)
	return b
end

-- Arrastar com toque ou mouse (segura no "handle" e move o "target")
local function makeDraggable(handle, target)
	local state = {moved = false}
	local dragIn, startPos, startFramePos
	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragIn = input
			startPos = input.Position
			startFramePos = target.Position
			state.moved = false
		end
	end)
	UIS.InputChanged:Connect(function(input)
		if dragIn and (input == dragIn or (input.UserInputType == Enum.UserInputType.MouseMovement
			and dragIn.UserInputType == Enum.UserInputType.MouseButton1)) then
			local d = input.Position - startPos
			if d.Magnitude > 8 then state.moved = true end
			if state.moved then
				local vp, sz = ScreenGui.AbsoluteSize, target.AbsoluteSize
				local x = math.clamp(startFramePos.X.Offset + d.X, 0, math.max(0, vp.X - sz.X))
				local y = math.clamp(startFramePos.Y.Offset + d.Y, 0, math.max(0, vp.Y - sz.Y))
				target.Position = UDim2.new(0, x, 0, y)
			end
		end
	end)
	UIS.InputEnded:Connect(function(input)
		if input == dragIn then dragIn = nil end
	end)
	return state
end

---------------------------------------------------------------------
-- Variáveis
---------------------------------------------------------------------
local Clicking, ClickCount, lastCount = false, 0, 0
local cps, acc, lastTime, frames = START_CPS, 0, tick(), 0
local dragging, grabOffset, dragInput = false, Vector2.zero, nil

---------------------------------------------------------------------
-- Painel principal
---------------------------------------------------------------------
local MainFrame = Instance.new("Frame")
MainFrame.Size = UDim2.new(0, 250, 0, 262)
MainFrame.Position = UDim2.new(0, 15, 0, 60)
MainFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
MainFrame.BorderSizePixel = 0
MainFrame.Active = true
MainFrame.Parent = ScreenGui
round(MainFrame, 16)
local Stroke = Instance.new("UIStroke")
Stroke.Color = Color3.fromRGB(100, 200, 255)
Stroke.Thickness = 3
Stroke.Parent = MainFrame

-- Barra de título (segure e arraste pra mover o Hub)
local TitleBar = Instance.new("Frame")
TitleBar.Size = UDim2.new(1, -90, 0, 40)
TitleBar.BackgroundTransparency = 1
TitleBar.Active = true
TitleBar.Parent = MainFrame
label({Size = UDim2.new(1, -10, 1, -6), Position = UDim2.new(0, 10, 0, 3),
	BackgroundTransparency = 1, Text = "≡ TOBI AUTO CLICK HUB", Parent = TitleBar})
makeDraggable(TitleBar, MainFrame)

local MinimizeBtn = button({Size = UDim2.new(0, 34, 0, 34), Position = UDim2.new(1, -78, 0, 6),
	BackgroundColor3 = Color3.fromRGB(255, 200, 50), Text = "−", TextColor3 = Color3.new(0, 0, 0), Parent = MainFrame})
local CloseBtn = button({Size = UDim2.new(0, 34, 0, 34), Position = UDim2.new(1, -40, 0, 6),
	BackgroundColor3 = Color3.fromRGB(220, 50, 50), Text = "×", Parent = MainFrame})

-- Páginas (abas)
local function makePage()
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Position = UDim2.new(0, 0, 0, 82)
	f.Size = UDim2.new(1, 0, 1, -82)
	f.Visible = false
	f.Parent = MainFrame
	return f
end
local ClickPage, FarmPage, LagPage = makePage(), makePage(), makePage()

local tabs = {}
local function selectTab(page)
	for _, t in ipairs(tabs) do
		t.page.Visible = (t.page == page)
		t.btn.BackgroundColor3 = (t.page == page) and COLOR_ON or COLOR_OFF
	end
end
local function addTab(text, page, x)
	local b = button({Size = UDim2.new(0.3, 0, 0, 30), Position = UDim2.new(x, 0, 0, 44),
		BackgroundColor3 = COLOR_OFF, Text = text, Parent = MainFrame})
	tabs[#tabs + 1] = {btn = b, page = page}
	b.Activated:Connect(function() selectTab(page) end)
end
addTab("Click", ClickPage, 0.05)
addTab("Farm", FarmPage, 0.35)
addTab("Lag", LagPage, 0.65)
selectTab(ClickPage)

---------------------------------------------------------------------
-- ABA CLICK
---------------------------------------------------------------------
local ToggleBtn = button({Size = UDim2.new(0.9, 0, 0, 42), Position = UDim2.new(0.05, 0, 0, 0),
	BackgroundColor3 = COLOR_GREEN, Text = "START", Parent = ClickPage})

local MinusBtn = button({Size = UDim2.new(0, 44, 0, 34), Position = UDim2.new(0.05, 0, 0, 52),
	BackgroundColor3 = COLOR_OFF, Text = "-", Parent = ClickPage})
local PlusBtn = button({Size = UDim2.new(0, 44, 0, 34), Position = UDim2.new(0.95, -44, 0, 52),
	BackgroundColor3 = COLOR_OFF, Text = "+", Parent = ClickPage})

local SpeedBox = Instance.new("TextBox")
SpeedBox.Size = UDim2.new(0, 100, 0, 34)
SpeedBox.Position = UDim2.new(0.5, -50, 0, 52)
SpeedBox.BackgroundColor3 = Color3.fromRGB(70, 70, 95)
SpeedBox.TextColor3 = Color3.new(1, 1, 1)
SpeedBox.PlaceholderText = "CPS"
SpeedBox.TextScaled = true
SpeedBox.Font = Enum.Font.GothamBold
SpeedBox.ClearTextOnFocus = true
SpeedBox.Text = cps .. " CPS"
SpeedBox.Parent = ClickPage
round(SpeedBox)

local CPSLabel = label({Size = UDim2.new(0.9, 0, 0, 34), Position = UDim2.new(0.05, 0, 0, 94),
	Text = "CPS real: 0", TextColor3 = Color3.fromRGB(0, 255, 150), Parent = ClickPage})
round(CPSLabel)
local CounterLabel = label({Size = UDim2.new(0.9, 0, 0, 34), Position = UDim2.new(0.05, 0, 0, 136),
	Text = "Cliques: 0", TextColor3 = Color3.fromRGB(255, 255, 100), Parent = ClickPage})
round(CounterLabel)

---------------------------------------------------------------------
-- ABA FARM (Spawn Point / TP Point)
---------------------------------------------------------------------
local spawnCF, tpCF, autoSpawn = nil, nil, false

local SetSpawnBtn = button({Size = UDim2.new(0.43, 0, 0, 36), Position = UDim2.new(0.05, 0, 0, 0),
	BackgroundColor3 = COLOR_OFF, Text = "Salvar Spawn", Parent = FarmPage})
local GoSpawnBtn = button({Size = UDim2.new(0.43, 0, 0, 36), Position = UDim2.new(0.52, 0, 0, 0),
	BackgroundColor3 = COLOR_ON, Text = "Ir p/ Spawn", Parent = FarmPage})
local SetTpBtn = button({Size = UDim2.new(0.43, 0, 0, 36), Position = UDim2.new(0.05, 0, 0, 44),
	BackgroundColor3 = COLOR_OFF, Text = "Salvar TP", Parent = FarmPage})
local GoTpBtn = button({Size = UDim2.new(0.43, 0, 0, 36), Position = UDim2.new(0.52, 0, 0, 44),
	BackgroundColor3 = COLOR_ON, Text = "Ir p/ TP", Parent = FarmPage})
local AutoSpawnBtn = button({Size = UDim2.new(0.9, 0, 0, 36), Position = UDim2.new(0.05, 0, 0, 88),
	BackgroundColor3 = COLOR_RED, Text = "Voltar ao Spawn: OFF", Parent = FarmPage})
local StatusLabel = label({Size = UDim2.new(0.9, 0, 0, 34), Position = UDim2.new(0.05, 0, 0, 132),
	Text = "", Parent = FarmPage})
round(StatusLabel)

local function updateStatus()
	StatusLabel.Text = "Spawn: " .. (spawnCF and "OK" or "—") .. "   |   TP: " .. (tpCF and "OK" or "—")
end
updateStatus()

local function getRoot()
	local c = Player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

local function flash(msg)
	StatusLabel.Text = msg
	task.delay(1.5, updateStatus)
end

local function goTo(cf)
	local r = getRoot()
	if not r then return flash("Sem personagem") end
	if not cf then return flash("Ponto não salvo") end
	r.AssemblyLinearVelocity = Vector3.zero
	r.CFrame = cf + Vector3.new(0, 3, 0)
end

SetSpawnBtn.Activated:Connect(function()
	local r = getRoot()
	if not r then return flash("Sem personagem") end
	spawnCF = r.CFrame
	flash("Spawn salvo!")
end)
SetTpBtn.Activated:Connect(function()
	local r = getRoot()
	if not r then return flash("Sem personagem") end
	tpCF = r.CFrame
	flash("TP salvo!")
end)
GoSpawnBtn.Activated:Connect(function() goTo(spawnCF) end)
GoTpBtn.Activated:Connect(function() goTo(tpCF) end)

AutoSpawnBtn.Activated:Connect(function()
	autoSpawn = not autoSpawn
	AutoSpawnBtn.Text = "Voltar ao Spawn: " .. (autoSpawn and "ON" or "OFF")
	AutoSpawnBtn.BackgroundColor3 = autoSpawn and COLOR_GREEN or COLOR_RED
	if autoSpawn and not spawnCF then flash("Salve o Spawn antes!") end
end)

-- Quando morrer e renascer, volta pro Spawn salvo
local charConn = Player.CharacterAdded:Connect(function(char)
	if not autoSpawn or not spawnCF then return end
	local root = char:WaitForChild("HumanoidRootPart", 5)
	if not root then return end
	for _ = 1, 4 do
		task.wait(0.25)
		if not autoSpawn then break end
		root.CFrame = spawnCF + Vector3.new(0, 3, 0)
	end
end)

---------------------------------------------------------------------
-- ABA LAG (Anti Lag)
---------------------------------------------------------------------
local lagOn, lagBackup, lagConn, oldQuality = false, {}, nil, nil

local LagBtn = button({Size = UDim2.new(0.9, 0, 0, 42), Position = UDim2.new(0.05, 0, 0, 0),
	BackgroundColor3 = COLOR_RED, Text = "ANTI LAG: OFF", Parent = LagPage})
local FpsLabel = label({Size = UDim2.new(0.9, 0, 0, 34), Position = UDim2.new(0.05, 0, 0, 52),
	Text = "FPS: 0", TextColor3 = Color3.fromRGB(0, 255, 150), Parent = LagPage})
round(FpsLabel)
local InfoLabel = label({Size = UDim2.new(0.9, 0, 0, 60), Position = UDim2.new(0.05, 0, 0, 94),
	BackgroundTransparency = 1, TextScaled = false, TextWrapped = true, TextSize = 12,
	Font = Enum.Font.Gotham, TextColor3 = Color3.fromRGB(190, 190, 200),
	Text = "Remove sombras, texturas, partículas e efeitos pra ganhar FPS. Desligue pra voltar tudo ao normal.",
	Parent = LagPage})

local function setProp(inst, prop, val)
	local ok, old = pcall(function() return inst[prop] end)
	if ok and old ~= val then
		lagBackup[#lagBackup + 1] = {inst, prop, old}
		pcall(function() inst[prop] = val end)
	end
end

local function optimize(o)
	if o:IsA("BasePart") and not o:IsA("Terrain") then
		setProp(o, "Material", Enum.Material.SmoothPlastic)
		setProp(o, "Reflectance", 0)
		setProp(o, "CastShadow", false)
	elseif o:IsA("Decal") then -- inclui Texture
		setProp(o, "Transparency", 1)
	elseif o:IsA("ParticleEmitter") or o:IsA("Trail") or o:IsA("Smoke")
		or o:IsA("Fire") or o:IsA("Sparkles") or o:IsA("Beam") then
		setProp(o, "Enabled", false)
	elseif o:IsA("PostEffect") then
		setProp(o, "Enabled", false)
	end
end

local function enableLag()
	lagOn = true
	pcall(function() oldQuality = settings().Rendering.QualityLevel end)
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	setProp(Lighting, "GlobalShadows", false)
	setProp(Lighting, "FogEnd", 9e9)
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		setProp(terrain, "WaterWaveSize", 0)
		setProp(terrain, "WaterWaveSpeed", 0)
		setProp(terrain, "WaterReflectance", 0)
	end
	task.spawn(function()
		local n = 0
		for _, o in ipairs(workspace:GetDescendants()) do
			if not lagOn then return end
			optimize(o)
			n += 1
			if n % 400 == 0 then task.wait() end
		end
		for _, o in ipairs(Lighting:GetDescendants()) do optimize(o) end
	end)
	lagConn = workspace.DescendantAdded:Connect(function(o)
		if lagOn then optimize(o) end
	end)
end

local function disableLag()
	lagOn = false
	if lagConn then lagConn:Disconnect() lagConn = nil end
	local list = lagBackup
	lagBackup = {}
	task.spawn(function()
		for i = #list, 1, -1 do
			local b = list[i]
			pcall(function() b[1][b[2]] = b[3] end)
			if i % 400 == 0 then task.wait() end
		end
		pcall(function()
			if oldQuality then settings().Rendering.QualityLevel = oldQuality end
		end)
	end)
end

LagBtn.Activated:Connect(function()
	if lagOn then disableLag() else enableLag() end
	LagBtn.Text = "ANTI LAG: " .. (lagOn and "ON" or "OFF")
	LagBtn.BackgroundColor3 = lagOn and COLOR_GREEN or COLOR_RED
end)

---------------------------------------------------------------------
-- Mira
---------------------------------------------------------------------
local CursorHitbox = Instance.new("Frame")
CursorHitbox.Size = UDim2.new(0, 80, 0, 80)
CursorHitbox.AnchorPoint = Vector2.new(0.5, 0.5)
CursorHitbox.Position = UDim2.new(0.5, 0, 0.5, 0)
CursorHitbox.BackgroundTransparency = 1
CursorHitbox.Active = true
CursorHitbox.ZIndex = 999
CursorHitbox.Parent = ScreenGui

local CursorVisual = Instance.new("Frame")
CursorVisual.Size = UDim2.new(0, 50, 0, 50)
CursorVisual.AnchorPoint = Vector2.new(0.5, 0.5)
CursorVisual.Position = UDim2.new(0.5, 0, 0.5, 0)
CursorVisual.BackgroundTransparency = 1
CursorVisual.Parent = CursorHitbox

local HLine = Instance.new("Frame")
HLine.Size = UDim2.new(1, 0, 0, 4)
HLine.Position = UDim2.new(0, 0, 0.5, -2)
HLine.BorderSizePixel = 0
HLine.Parent = CursorVisual
local VLine = HLine:Clone()
VLine.Size = UDim2.new(0, 4, 1, 0)
VLine.Position = UDim2.new(0.5, -2, 0, 0)
VLine.Parent = CursorVisual
local CenterDot = Instance.new("Frame")
CenterDot.Size = UDim2.new(0, 14, 0, 14)
CenterDot.Position = UDim2.new(0.5, -7, 0.5, -7)
CenterDot.BackgroundColor3 = Color3.fromRGB(255, 50, 50)
CenterDot.BorderSizePixel = 0
CenterDot.ZIndex = 10
CenterDot.Parent = CursorVisual
Instance.new("UICorner", CenterDot).CornerRadius = UDim.new(1, 0)

local OpenBtn = button({Size = UDim2.new(0, 64, 0, 64), Position = UDim2.new(0, 20, 0, 70),
	BackgroundColor3 = COLOR_ON, Text = "Tobi", Visible = false, Parent = ScreenGui})
OpenBtn.UICorner.CornerRadius = UDim.new(1, 0)
local OpenState = makeDraggable(OpenBtn, OpenBtn)

---------------------------------------------------------------------
-- Velocidade
---------------------------------------------------------------------
local function setCps(v)
	v = tonumber(v)
	if not v then v = cps end
	cps = math.clamp(math.floor(v + 0.5), MIN_CPS, MAX_CPS)
	SpeedBox.Text = cps .. " CPS"
end

SpeedBox.FocusLost:Connect(function()
	setCps(SpeedBox.Text:match("%d+%.?%d*"))
end)
MinusBtn.Activated:Connect(function() setCps(cps - 1) end)
PlusBtn.Activated:Connect(function() setCps(cps + 1) end)

---------------------------------------------------------------------
-- Arrastar mira (só segue o dedo que começou o arraste)
---------------------------------------------------------------------
CursorHitbox.InputBegan:Connect(function(input)
	if not Clicking and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
		local c = CursorHitbox.AbsolutePosition + CursorHitbox.AbsoluteSize / 2
		grabOffset = Vector2.new(input.Position.X, input.Position.Y) - c
		dragging, dragInput = true, input
	end
end)
UIS.InputChanged:Connect(function(input)
	if dragging and (input == dragInput or input.UserInputType == Enum.UserInputType.MouseMovement) then
		local p = Vector2.new(input.Position.X, input.Position.Y) - grabOffset
		CursorHitbox.Position = UDim2.new(0, p.X, 0, p.Y)
	end
end)
UIS.InputEnded:Connect(function(input)
	if input == dragInput then
		dragging, dragInput = false, nil
	end
end)

---------------------------------------------------------------------
-- Câmera / cliques
---------------------------------------------------------------------
local function fixCamera()
	pcall(function()
		VIM:SendTouchEvent(FAKE_TOUCH_ID, 2, 0, 0)
		local cam = workspace.CurrentCamera
		if cam then cam.CameraType = Enum.CameraType.Custom end
	end)
end

local function sendClick(x, y)
	if UIS.TouchEnabled then
		pcall(function()
			VIM:SendTouchEvent(FAKE_TOUCH_ID, 0, x, y)
			VIM:SendTouchEvent(FAKE_TOUCH_ID, 2, x, y)
		end)
	else
		pcall(function()
			VIM:SendMouseButtonEvent(x, y, 0, true, game, 0)
			VIM:SendMouseButtonEvent(x, y, 0, false, game, 0)
		end)
	end
end

local lastPulse = 0
local function doClick()
	local pos = CursorHitbox.AbsolutePosition + CursorHitbox.AbsoluteSize / 2
	sendClick(pos.X + math.random(-2, 2), pos.Y + math.random(-2, 2))
	-- animação da mira só de vez em quando (muitos tweens causam lag)
	if tick() - lastPulse > 0.1 then
		lastPulse = tick()
		TweenService:Create(CursorVisual, TweenInfo.new(0.05), {Size = UDim2.new(0, 56, 0, 56)}):Play()
		task.delay(0.05, function()
			TweenService:Create(CursorVisual, TweenInfo.new(0.05), {Size = UDim2.new(0, 50, 0, 50)}):Play()
		end)
	end
	ClickCount += 1
end

---------------------------------------------------------------------
-- Loop principal
---------------------------------------------------------------------
local loopConn = RunService.Heartbeat:Connect(function(dt)
	frames += 1
	if Clicking then
		acc += dt
		local interval = 1 / cps
		local n = 0
		-- vários cliques por frame quando o CPS é maior que o FPS
		while acc >= interval and n < MAX_PER_FRAME do
			acc -= interval
			doClick()
			n += 1
		end
		if acc > interval then acc = 0 end
		if n > 0 then
			CounterLabel.Text = "Cliques: " .. ClickCount
		end
	end
	if tick() - lastTime >= 1 then
		CPSLabel.Text = "CPS real: " .. (ClickCount - lastCount)
		FpsLabel.Text = "FPS: " .. frames
		lastCount = ClickCount
		frames = 0
		lastTime = tick()
	end
end)

---------------------------------------------------------------------
-- Botões gerais
---------------------------------------------------------------------
local aimShown = true
local function setAimShown(v)
	aimShown = v
	CursorVisual.Visible = v
	CursorHitbox.Active = v and not Clicking
end
-- Imagem do botão minimizado (carregada do GitHub)
local OpenImg = Instance.new("ImageLabel")
OpenImg.Size = UDim2.new(1, 0, 1, 0)
OpenImg.BackgroundTransparency = 1
OpenImg.ScaleType = Enum.ScaleType.Crop
OpenImg.Visible = false
OpenImg.Parent = OpenBtn
Instance.new("UICorner", OpenImg).CornerRadius = UDim.new(1, 0)

local OpenStroke = Instance.new("UIStroke")
OpenStroke.Thickness = 3
OpenStroke.Color = COLOR_ON
OpenStroke.Parent = OpenBtn

local imgLoaded = false

local function refreshOpenBtn()
	OpenBtn.BackgroundColor3 = Clicking and COLOR_GREEN or COLOR_ON
	OpenStroke.Color = Clicking and COLOR_GREEN or COLOR_ON -- anel verde = clicando
	if imgLoaded then
		OpenBtn.Text = ""
	else
		OpenBtn.Text = Clicking and "ON" or "Tobi"
	end
end

task.spawn(function()
	local ok = pcall(function()
		local data = game:HttpGet(TOGGLE_IMAGE_URL)
		writefile("tobi_toggle.png", data)
		OpenImg.Image = getcustomasset("tobi_toggle.png")
	end)
	-- se falhar (link errado ou executor sem suporte), continua com o texto "Tobi"
	if ok then
		imgLoaded = true
		OpenImg.Visible = true
		refreshOpenBtn()
	end
end)

ToggleBtn.Activated:Connect(function()
	Clicking = not Clicking
	acc = 0
	dragging, dragInput = false, nil
	ToggleBtn.Text = Clicking and "STOP" or "START"
	ToggleBtn.BackgroundColor3 = Clicking and COLOR_RED or COLOR_GREEN
	CursorHitbox.Active = aimShown and not Clicking
	refreshOpenBtn()
	if not Clicking then fixCamera() end
end)

MinimizeBtn.Activated:Connect(function()
	OpenBtn.Position = MainFrame.Position
	MainFrame.Visible = false
	setAimShown(false)
	refreshOpenBtn()
	OpenBtn.Visible = true
end)
OpenBtn.Activated:Connect(function()
	if OpenState.moved then return end -- se arrastou, não abre
	MainFrame.Visible = true
	setAimShown(true)
	OpenBtn.Visible = false
end)
CloseBtn.Activated:Connect(function()
	Clicking = false
	autoSpawn = false
	loopConn:Disconnect()
	charConn:Disconnect()
	if lagOn then disableLag() end
	fixCamera()
	ScreenGui:Destroy()
end)

-- Animação de entrada
MainFrame.Size = UDim2.new(0, 0, 0, 0)
TweenService:Create(MainFrame, TweenInfo.new(0.5, Enum.EasingStyle.Back), {Size = UDim2.new(0, 250, 0, 262)}):Play()
