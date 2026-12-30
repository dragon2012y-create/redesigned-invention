---------------------------------------------------------------
-- โลกของเป๊ปซี่ UI
-- PC: กด RShift เพื่อเปิด/ปิด UI
-- มือถือ: แตะ 3 นิ้วพร้อมกัน 2 ครั้ง เพื่อเปิด/ปิด UI
---------------------------------------------------------------
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

local isMobile = UIS.TouchEnabled and not UIS.KeyboardEnabled
local FONT = Enum.Font.Code
local TITLE = "โลกของเป๊ปซี่"
local LIB_VERSION = "0.36"
local TAP_MAX_TIME = 0.35
local TAP_MAX_MOVE = 20
local DOUBLE_TAP_GAP = 0.5
local DEFAULT_WALKSPEED = 16
local DEFAULT_JUMPPOWER = 50

-- สีที่ปรับได้ (key, ชื่อที่แสดง, ค่าเริ่มต้น R G B)
local COLOR_DEFS = {
	{ "Main", "สีหลัก", 215, 30, 30 },
	{ "Background", "พื้นหลัง", 20, 20, 20 },
	{ "Border", "เส้นขอบ", 58, 58, 58 },
	{ "Box", "กล่องปุ่ม", 30, 30, 30 },
	{ "Text", "ตัวอักษร", 175, 175, 175 },
	{ "White", "ตัวอักษรเด่น", 225, 225, 225 },
}

-- สีปัจจุบันที่ใช้วาด UI
local C = {}
-- ค่า RGB ของแต่ละสี + สถานะสีรุ้ง
local COL = {}
for _, d in ipairs(COLOR_DEFS) do
	COL[d[1]] = { r = d[3], g = d[4], b = d[5], rainbow = false }
	C[d[1]] = Color3.fromRGB(d[3], d[4], d[5])
end
local selectedKey = "Main"

-- สถานะของแต่ละฟังชั่น (เก็บไว้ตอนสร้าง UI ใหม่)
local F = {
	Speed = { on = false, value = 50 },
	NoClip = { on = false },
	InfJump = { on = false },
	JumpHeight = { on = false, value = 100 },
	Fly = { on = false, value = 50 },
	Farm = { on = false, value = 50 },
	ESPSurvivor = { on = false },
	ESPSheriff = { on = false },
	ESPMurderer = { on = false },
	SheriffShoot = { on = false },
	Penetrate = { on = false },
	KnifeThrow = { on = false },
	KnifePenetrate = { on = false },
}

local applied = {}      -- ฟังชั่นไหนเคยเปลี่ยนค่าไว้ เพื่อคืนค่าตอนปิด
local bindings = {}     -- อ็อบเจกต์ UI ที่ผูกกับสี {obj, prop, key}
local coreConns = {}    -- connection ระดับสคริปต์
local uiConns = {}      -- connection ของ UI ตัดตอนทุกครั้งที่สร้าง UI ใหม่
local gui = nil
local buildUI
local shutdown
local lastPage = "home"

---------------------------------------------------------------
-- helper
---------------------------------------------------------------
local function new(className, props, parent)
	local obj = Instance.new(className)
	for k, v in pairs(props or {}) do
		obj[k] = v
	end
	if parent then
		obj.Parent = parent
	end
	return obj
end

local function stroke(parent, color, thick)
	return new("UIStroke", {
		Color = color,
		Thickness = thick or 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function getParent()
	if typeof(gethui) == "function" then
		local ok, result = pcall(gethui)
		if ok and result then
			return result
		end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local function label(parent, text, color, size)
	return new("TextLabel", {
		Size = size or UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		Text = text,
		TextColor3 = color or C.Text,
		Font = FONT,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, parent)
end

local function nxt(sec)
	sec.n = sec.n + 1
	return sec.n
end

local function count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

-- อัปเดตสีของ UI ที่ผูกไว้ทั้งหมดตามค่า C
local function applyColors()
	for _, b in ipairs(bindings) do
		if b.obj.Parent then
			b.obj[b.prop] = C[b.key]
		end
	end
end

-- ผูก UI ที่สร้างเสร็จแล้วเข้ากับสี โดยดูจากค่าสีปัจจุบันที่ตรงกัน
local SCAN_PROPS = { "BackgroundColor3", "TextColor3", "PlaceholderColor3", "Color" }
local function rebindAll()
	table.clear(bindings)
	for _, obj in ipairs(gui:GetDescendants()) do
		for _, prop in ipairs(SCAN_PROPS) do
			local ok, val = pcall(function()
				return obj[prop]
			end)
			if ok and typeof(val) == "Color3" then
				for _, d in ipairs(COLOR_DEFS) do
					if C[d[1]] == val then
						table.insert(bindings, { obj = obj, prop = prop, key = d[1] })
						break
					end
				end
			end
		end
	end
end

-- ตั้งค่า RGB ของสี หนึ่งองค์ประกอบ
local function setComp(key, comp, v)
	COL[key][comp] = math.floor(v + 0.5)
	if not COL[key].rainbow then
		C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
		applyColors()
	end
end

-- ไอคอนฟันเฟือง: วงกลมตรงกลาง + ฟัน 8 อัน หมุนรอบจุดกึ่งกลาง
local function gearIcon(parent)
	local holder = new("Frame", {
		Size = UDim2.fromOffset(18, 18),
		Position = UDim2.new(0.5, -9, 0.5, -9),
		BackgroundTransparency = 1,
	}, parent)
	for i = 0, 7 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			Size = UDim2.fromOffset(4, 18),
			Rotation = i * 45,
			BackgroundColor3 = C.Text,
			BorderSizePixel = 0,
		}, holder)
	end
	local body = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = C.Text,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, body)
	local hole = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.fromOffset(5, 5),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
	}, holder)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, hole)
	return holder
end

---------------------------------------------------------------
-- กรอบหัวข้อ: ชื่อหมวดคร่อมอยู่บนเส้นขอบ
---------------------------------------------------------------
local function newSection(parent, title)
	local outer = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, parent)
	new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, outer)

	local legendRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 8),
		BackgroundTransparency = 1,
		LayoutOrder = 1,
		ZIndex = 2,
	}, outer)
	new("TextLabel", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 1, 0),
		Size = UDim2.new(0, 0, 0, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
		Text = " " .. title .. " ",
		TextColor3 = C.White,
		Font = FONT,
		TextSize = 14,
		ZIndex = 2,
	}, legendRow)

	local box = new("Frame", {
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 2,
	}, outer)
	stroke(box, C.Border)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 12),
		PaddingBottom = UDim.new(0, 10),
		PaddingLeft = UDim.new(0, 10),
		PaddingRight = UDim.new(0, 10),
	}, box)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, box)

	return { frame = box, n = 0 }
end

-- คอลัมน์แบบคงที่ ไม่มีการเลื่อน
local function column(parent, xScale)
	local s = new("Frame", {
		Position = UDim2.new(xScale, 0, 0, 0),
		Size = UDim2.new(0.5, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
	}, parent)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 8),
		PaddingLeft = UDim.new(0, 8),
		PaddingRight = UDim.new(0, 8),
		PaddingBottom = UDim.new(0, 8),
	}, s)
	new("UIListLayout", { Padding = UDim.new(0, 14), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	return s
end

---------------------------------------------------------------
-- องค์ประกอบ
---------------------------------------------------------------
local function buttonRow(sec, specs, selectedName)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(sec),
	}, sec.frame)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 0),
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, row)
	local n = #specs
	for i, s in ipairs(specs) do
		local b = new("TextButton", {
			Size = UDim2.new(1 / n, -4, 1, 0),
			BackgroundColor3 = C.Box,
			BorderSizePixel = 0,
			Text = s[1],
			TextColor3 = C.Text,
			Font = FONT,
			TextSize = 13,
			LayoutOrder = i,
			AutoButtonColor = true,
		}, row)
		stroke(b, C.Border)
		if s[2] then
			b.Activated:Connect(s[2])
		end
	end
end

-- ช่องติ๊กเปิด/ปิด
local function checkbox(parent, name, order, initialOn, onToggle)
	local state = initialOn
	local row = new("TextButton", {
		Size = UDim2.new(1, 0, 0, 20),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		LayoutOrder = order,
	}, parent)
	local box = new("Frame", {
		Size = UDim2.fromOffset(14, 14),
		Position = UDim2.new(0, 0, 0.5, -7),
		BackgroundColor3 = C.Box,
		BorderSizePixel = 0,
	}, row)
	stroke(box, C.Border)
	local mark = new("Frame", {
		Size = UDim2.new(1, -6, 1, -6),
		Position = UDim2.fromOffset(3, 3),
		BackgroundColor3 = C.Main,
		BorderSizePixel = 0,
		Visible = state,
	}, box)
	local lbl = label(row, name, nil, UDim2.new(1, -22, 1, 0))
	lbl.Position = UDim2.fromOffset(22, 0)
	row.Activated:Connect(function()
		state = not state
		mark.Visible = state
		if onToggle then
			onToggle(state)
		end
	end)
	return row
end

-- ฟังชั่นแบบเปิด/ปิด (+ ช่องพิมพ์ค่าถ้า hasValue = true)
local function feature(sec, name, key, hasValue, placeholder)
	local f = F[key]
	checkbox(sec.frame, name, nxt(sec), f.on, function(on)
		f.on = on
	end)

	if hasValue then
		local tb = new("TextBox", {
			Size = UDim2.new(1, 0, 0, 22),
			BackgroundColor3 = C.Box,
			BorderSizePixel = 0,
			Text = tostring(f.value),
			PlaceholderText = placeholder or "",
			PlaceholderColor3 = C.Text,
			TextColor3 = C.Text,
			Font = FONT,
			TextSize = 13,
			ClearTextOnFocus = false,
			TextXAlignment = Enum.TextXAlignment.Left,
			LayoutOrder = nxt(sec),
		}, sec.frame)
		new("UIPadding", { PaddingLeft = UDim.new(0, 6) }, tb)
		stroke(tb, C.Border)
		tb.FocusLost:Connect(function()
			local n = tonumber(tb.Text)
			if n then
				f.value = n
			end
			tb.Text = tostring(f.value)
		end)
	end
end

-- สไลเดอร์ลากได้ (ใช้ปรับค่า R G B)
local function dragSlider(sec, name, minV, maxV, getV, setV)
	local row = new("Frame", {
		Size = UDim2.new(1, 0, 0, 44),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(sec),
	}, sec.frame)
	local lbl = label(row, "", nil, UDim2.new(1, 0, 0, 14))
	local bar = new("Frame", {
		Position = UDim2.new(0, 0, 0, 18),
		Size = UDim2.new(1, 0, 0, isMobile and 22 or 10),
		BackgroundColor3 = C.Box,
		BorderSizePixel = 0,
		Active = true,
	}, row)
	stroke(bar, C.Border)
	local fill = new("Frame", {
		Size = UDim2.new(0, 0, 1, 0),
		BackgroundColor3 = C.Main,
		BorderSizePixel = 0,
	}, bar)

	local function refresh()
		local v = getV()
		fill.Size = UDim2.new((v - minV) / (maxV - minV), 0, 1, 0)
		lbl.Text = name .. ": " .. math.floor(v + 0.5)
	end
	refresh()

	local dragging = false
	local function fromInput(input)
		local w = bar.AbsoluteSize.X
		if w <= 0 then
			return
		end
		local r = math.clamp((input.Position.X - bar.AbsolutePosition.X) / w, 0, 1)
		setV(minV + r * (maxV - minV))
		refresh()
	end

	bar.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			fromInput(input)
		end
	end)
	table.insert(uiConns, UIS.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseMovement) then
			fromInput(input)
		end
	end))
	table.insert(uiConns, UIS.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1) then
			dragging = false
		end
	end))
end

-- ปรับค่าสีด้วยการแตะปุ่ม (ใช้ได้แน่นอนบนมือถือ ไม่ต้องลาก)
local function slider(sec, name, minV, maxV, getV, setV)
	local lbl = label(sec.frame, "", nil, UDim2.new(1, 0, 0, 18))
	lbl.LayoutOrder = nxt(sec)
	local function refresh()
		lbl.Text = name .. ": " .. math.floor(getV() + 0.5)
	end
	local function step(delta)
		setV(math.clamp(getV() + delta, minV, maxV))
		refresh()
	end
	refresh()
	buttonRow(sec, {
		{ "-10", function() step(-10) end },
		{ "-1", function() step(-1) end },
		{ "+1", function() step(1) end },
		{ "+10", function() step(10) end },
	})
end

-- ระบบทำงานของฟังชั่นและสีรุ้ง (ทำงานทุกเฟรม)
table.insert(coreConns, RunService.Heartbeat:Connect(function()
	-- สีรุ้ง
	local anyRainbow = false
	for i, d in ipairs(COLOR_DEFS) do
		local key = d[1]
		if COL[key].rainbow then
			anyRainbow = true
			C[key] = Color3.fromHSV((os.clock() * 0.2 + i / #COLOR_DEFS) % 1, 1, 1)
		end
	end
	if anyRainbow then
		applyColors()
	end

	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not hum or not root then
		return
	end

	-- วิ่งเร็ว
	if F.Speed.on then
		hum.WalkSpeed = F.Speed.value
		applied.Speed = true
	elseif applied.Speed then
		hum.WalkSpeed = DEFAULT_WALKSPEED
		applied.Speed = false
	end

	-- กระโดดสูง
	if F.JumpHeight.on then
		hum.UseJumpPower = true
		hum.JumpPower = F.JumpHeight.value
		applied.JumpHeight = true
	elseif applied.JumpHeight then
		hum.JumpPower = DEFAULT_JUMPPOWER
		applied.JumpHeight = false
	end

	-- เดินทะลุ
	if F.NoClip.on then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
		applied.NoClip = true
	elseif applied.NoClip then
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				p.CanCollide = true
			end
		end
		applied.NoClip = false
	end

	-- บิน
	if F.Fly.on then
		local cam = workspace.CurrentCamera.CFrame
		local rel = cam:VectorToObjectSpace(hum.MoveDirection)
		local dir = cam.RightVector * rel.X - cam.LookVector * rel.Z
		local up = hum.Jump and Vector3.new(0, 1, 0) or Vector3.new(0, 0, 0)
		root.AssemblyLinearVelocity = (dir + up) * F.Fly.value
		applied.Fly = true
	elseif applied.Fly then
		applied.Fly = false
	end
end))

-- กระโดดไม่จำกัด
table.insert(coreConns, UIS.JumpRequest:Connect(function()
	if not F.InfJump.on then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end))

---------------------------------------------------------------
-- ฟาร์ม: วาปไปหาเหรียญ
local farmAlive = true
-- หาเหรียญจากชื่อที่มีคำว่า coin (ไม่สนตัวพิมพ์เล็กใหญ่) และไม่กรองจาก Transparency
-- เพราะ part ที่ใช้เก็บเหรียญมักโปร่งใส ทำให้กรองทิ้งทั้งหมด
local function findCoins()
	local coins = {}
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") and string.find(string.lower(obj.Name), "coin") then
			table.insert(coins, obj)
		end
	end
	return coins
end

task.spawn(function()
	while farmAlive do
		if F.Farm.on then
			local char = LocalPlayer.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root then
				for _, coin in ipairs(findCoins()) do
					if not (F.Farm.on and farmAlive) then
						break
					end
					if coin.Parent then
						root.CFrame = coin.CFrame + Vector3.new(0, 3, 0)
						-- ความเร็ว 100 = หน่วง 0.005 วินาที, ความเร็ว 1 = หน่วง 0.5 วินาที
						task.wait((101 - F.Farm.value) / 100 * 0.5)
					end
				end
			end
		end
		task.wait(0.1)
	end
end)

---------------------------------------------------------------
-- ESP: ไฮไลต์ผู้เล่นตามบทบาท (มีด = นักฆ่า, ปืน = นายอำเภอ, อื่นๆ = ผู้รอดชีวิต)
local espAlive = true
local espHighlights = {}
local ESP_COLORS = {
	Survivor = Color3.fromRGB(0, 255, 0),
	Sheriff = Color3.fromRGB(0, 120, 255),
	Murderer = Color3.fromRGB(255, 0, 0),
}
local ESP_KEYS = { Survivor = "ESPSurvivor", Sheriff = "ESPSheriff", Murderer = "ESPMurderer" }

local function hasTool(plr, char, name)
	if char:FindFirstChild(name) then
		return true
	end
	local bp = plr:FindFirstChildOfClass("Backpack")
	return bp ~= nil and bp:FindFirstChild(name) ~= nil
end

-- ข้อมูลบทบาทจากโมดูลของรอบ (PlayerData[ชื่อผู้เล่น].Role) ใช้ได้ก่อนมีอาวุธแจกลงมา
-- ถ้ายังไม่มีข้อมูลในรอบนั้น ค่อย fallback ไปดูอาวุธ
local okRound, RoundClient = pcall(function()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("CurrentRoundClient"))
end)

local function getRole(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local data = okRound and RoundClient.PlayerData and RoundClient.PlayerData[plr.Name]
	if data and data.Dead == true then
		return nil
	end
	local r = data and data.Role
	if r == "Murderer" then
		return "Murderer"
	end
	if r == "Sheriff" or r == "Hero" then
		return "Sheriff"
	end
	if r then
		return "Survivor"
	end
	if hasTool(plr, char, "Knife") then
		return "Murderer"
	end
	if hasTool(plr, char, "Gun") then
		return "Sheriff"
	end
	return "Survivor"
end

local function clearESP()
	for _, hl in pairs(espHighlights) do
		hl:Destroy()
	end
	table.clear(espHighlights)
end

task.spawn(function()
	while espAlive do
		for plr, hl in pairs(espHighlights) do
			if not plr.Parent then
				hl:Destroy()
				espHighlights[plr] = nil
			end
		end
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then
				local role = getRole(plr)
				local key = role and ESP_KEYS[role]
				local hl = espHighlights[plr]
				if hl and hl.Parent ~= plr.Character then
					hl:Destroy()
					hl = nil
					espHighlights[plr] = nil
				end
				if key and F[key].on and plr.Character then
					if not hl then
						hl = new("Highlight", {
							DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
							FillTransparency = 0.5,
							OutlineTransparency = 0,
						}, plr.Character)
						espHighlights[plr] = hl
					end
					hl.FillColor = ESP_COLORS[role]
					hl.OutlineColor = ESP_COLORS[role]
				elseif hl then
					hl:Destroy()
					espHighlights[plr] = nil
				end
			end
		end
		task.wait(0.25)
	end
end)

---------------------------------------------------------------
-- นายอำเภอ: ปุ่มวงกลมรูป D ยิงนักฆ่า
local LOGO_URL = "https://raw.githubusercontent.com/dragon2012y-create/effective-octo-carnival/refs/heads/main/file_00000000a6049211a704ea35deee5948.png"
local logoAsset = nil
pcall(function()
	if typeof(writefile) == "function" and typeof(getcustomasset) == "function" then
		writefile("dragon_logo.png", game:HttpGet(LOGO_URL))
		logoAsset = getcustomasset("dragon_logo.png")
	end
end)

local sheriffGui = nil
local sheriffLocked = false
local sheriffConns = {}

local function getMurdererHead()
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and getRole(plr) == "Murderer" then
			local head = plr.Character and plr.Character:FindFirstChild("Head")
			if head then
				return head
			end
		end
	end
	return nil
end

local function shootMurderer()
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = getMurdererHead()
	if not hum or not head then
		return
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	local gun = char:FindFirstChild("Gun") or (backpack and backpack:FindFirstChild("Gun"))
	if not gun then
		return
	end
	if gun.Parent ~= char then
		hum:EquipTool(gun)
	end
	-- หันกล้องไปที่หัวนักฆ่า แล้วให้สคริปต์ปืนของเกมยิงตามทิศกล้อง
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, head.Position)
	gun:Activate()
end

local function setSheriffButton(on)
	if not on then
		for _, c in ipairs(sheriffConns) do
			c:Disconnect()
		end
		table.clear(sheriffConns)
		if sheriffGui then
			sheriffGui:Destroy()
			sheriffGui = nil
		end
		return
	end
	if sheriffGui then
		return
	end
	sheriffGui = new("ScreenGui", {
		Name = "SheriffShoot",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 1000,
	}, getParent())
	local circle = new("Frame", {
		Size = UDim2.fromOffset(72, 72),
		Position = UDim2.new(1, -110, 0.6, 0),
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, sheriffGui)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	stroke(circle, C.Main, 2)
	if logoAsset then
		local logo = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = logoAsset,
			ScaleType = Enum.ScaleType.Fit,
		}, circle)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, logo)
	else
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "D",
			TextColor3 = C.Main,
			Font = Enum.Font.GothamBold,
			TextSize = 36,
		}, circle)
	end
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, circle)
	-- ลากวงกลมได้ถ้าไม่ได้ล็อก ถ้าแตะเฉยๆ (ไม่ได้ลาก) จะยิง
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	table.insert(sheriffConns, btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = circle.Position
		end
	end))
	table.insert(sheriffConns, UIS.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then
			moved = true
		end
		if moved and not sheriffLocked then
			circle.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
	table.insert(sheriffConns, UIS.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		dragging = false
		if not moved then
			shootMurderer()
		end
	end))
end

---------------------------------------------------------------
-- ฆ่าตะกร: ปุ่มวงกลมรูป D ปามีดใส่นักฆ่า + มีดทะลุ
local okWeapon, WeaponService = pcall(function()
	return require(game:GetService("ReplicatedStorage"):WaitForChild("ClientServices"):WaitForChild("WeaponService"))
end)
local CollectionService = game:GetService("CollectionService")
local PASS_TAG = "WeaponPassthrough"

local knifeGui = nil
local knifeLocked = false
local knifeConns = {}
local knifePassConn = nil
local knifeTagged = {}

local function findKnifeTool()
	local containers = {}
	if LocalPlayer.Character then
		table.insert(containers, LocalPlayer.Character)
	end
	local backpack = LocalPlayer:FindFirstChildOfClass("Backpack")
	if backpack then
		table.insert(containers, backpack)
	end
	for _, container in ipairs(containers) do
		for _, t in ipairs(container:GetChildren()) do
			if t:IsA("Tool") and t:HasTag("Weapon_Knife") then
				return t
			end
		end
	end
	return nil
end

local function throwKnifeAtMurderer()
	if not okWeapon then
		return
	end
	local char = LocalPlayer.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local head = getMurdererHead()
	if not hum or not head then
		return
	end
	local knife = findKnifeTool()
	if not knife then
		return
	end
	if knife.Parent ~= char then
		hum:EquipTool(knife)
		task.wait(0.15) -- รอให้ถือมีดก่อนค่อยปา
	end
	-- เอาแท็กทะลุออกจากตัวผู้เล่น เพื่อให้มีดชนผู้เล่น
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			for _, d in ipairs(p.Character:GetDescendants()) do
				if d:IsA("BasePart") and CollectionService:HasTag(d, PASS_TAG) then
					CollectionService:RemoveTag(d, PASS_TAG)
				end
			end
		end
	end
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(cam.CFrame.Position, head.Position)
	WeaponService.KnifeThrown:Fire()
end

local function isPlayerPart(part)
	local anc = part
	while anc do
		if Players:GetPlayerFromCharacter(anc) then
			return true
		end
		anc = anc.Parent
	end
	return false
end

local function tagPassthrough(obj)
	if obj:IsA("BasePart") and not isPlayerPart(obj) then
		CollectionService:AddTag(obj, PASS_TAG)
		table.insert(knifeTagged, obj)
	end
end

local function setKnifePenetration(on)
	if on then
		if knifePassConn then
			return
		end
		for _, obj in ipairs(workspace:GetDescendants()) do
			tagPassthrough(obj)
		end
		knifePassConn = workspace.DescendantAdded:Connect(tagPassthrough)
	else
		if knifePassConn then
			knifePassConn:Disconnect()
			knifePassConn = nil
		end
		for _, p in ipairs(knifeTagged) do
			if p.Parent then
				CollectionService:RemoveTag(p, PASS_TAG)
			end
		end
		table.clear(knifeTagged)
	end
end

local function setKnifeButton(on)
	if not on then
		for _, c in ipairs(knifeConns) do
			c:Disconnect()
		end
		table.clear(knifeConns)
		if knifeGui then
			knifeGui:Destroy()
			knifeGui = nil
		end
		return
	end
	if knifeGui then
		return
	end
	knifeGui = new("ScreenGui", {
		Name = "KnifeThrow",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		DisplayOrder = 1001,
	}, getParent())
	local circle = new("Frame", {
		Size = UDim2.fromOffset(72, 72),
		Position = UDim2.new(1, -110, 0.35, 0),
		BackgroundColor3 = Color3.fromRGB(20, 20, 20),
		BorderSizePixel = 0,
		ClipsDescendants = true,
	}, knifeGui)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, circle)
	stroke(circle, C.Main, 2)
	if logoAsset then
		local logo = new("ImageLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = logoAsset,
			ScaleType = Enum.ScaleType.Fit,
		}, circle)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, logo)
	else
		new("TextLabel", {
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Text = "D",
			TextColor3 = C.Main,
			Font = Enum.Font.GothamBold,
			TextSize = 36,
		}, circle)
	end
	local btn = new("TextButton", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Text = "",
		AutoButtonColor = false,
		ZIndex = 2,
	}, circle)
	-- ลากได้ถ้าไม่ได้ล็อก ถ้าแตะเฉยๆ จะปามีด
	local dragging, dragStart, startPos, moved = false, nil, nil, false
	table.insert(knifeConns, btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			moved = false
			dragStart = input.Position
			startPos = circle.Position
		end
	end))
	table.insert(knifeConns, UIS.InputChanged:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseMovement then
			return
		end
		local delta = input.Position - dragStart
		if delta.Magnitude > 6 then
			moved = true
		end
		if moved and not knifeLocked then
			circle.Position = UDim2.new(
				startPos.X.Scale,
				startPos.X.Offset + delta.X,
				startPos.Y.Scale,
				startPos.Y.Offset + delta.Y
			)
		end
	end))
	table.insert(knifeConns, UIS.InputEnded:Connect(function(input)
		if not dragging then
			return
		end
		if input.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType ~= Enum.UserInputType.MouseButton1 then
			return
		end
		dragging = false
		if not moved then
			task.spawn(throwKnifeAtMurderer)
		end
	end))
end

---------------------------------------------------------------
-- สร้าง UI (เรียกซ้ำได้: Reset GUI / เลือกสีที่จะปรับ)
---------------------------------------------------------------
buildUI = function()
	for _, c in ipairs(uiConns) do
		c:Disconnect()
	end
	table.clear(uiConns)
	if gui then
		gui:Destroy()
	end

	gui = new("ScreenGui", {
		Name = "PepsiWorldUI",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999,
	}, getParent())

	local main = new("Frame", {
		Name = "Main",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = isMobile and UDim2.new(0.5, 0, 0.94, 0) or UDim2.fromOffset(640, 500),
		BackgroundColor3 = C.Background,
		BorderSizePixel = 0,
		Active = true,
	}, gui)
	new("UISizeConstraint", { MinSize = Vector2.new(320, 240), MaxSize = Vector2.new(680, 900) }, main)
	stroke(main, C.Main, 2)

	---------------------------------------------------------------
	-- แถบหัวข้อ: ชื่อ | หน้าหลัก | ฟังชั่น | เฟือง
	---------------------------------------------------------------
	local header = new("Frame", {
		Size = UDim2.new(1, 0, 0, 36),
		BackgroundTransparency = 1,
	}, main)
	local tabRow = new("Frame", {
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		BackgroundTransparency = 1,
	}, header)
	new("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		Padding = UDim.new(0, 10),
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, tabRow)

	local function tabText(text, color, order, size)
		return new("TextButton", {
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundTransparency = 1,
			Text = text,
			TextColor3 = color,
			Font = FONT,
			TextSize = size or 15,
			LayoutOrder = order,
			AutoButtonColor = false,
		}, tabRow)
	end

	local function underline(tab)
		return new("Frame", {
			Size = UDim2.new(1, 0, 0, 2),
			Position = UDim2.new(0, 0, 1, -2),
			BackgroundColor3 = C.Main,
			BorderSizePixel = 0,
			Visible = false,
		}, tab)
	end

	tabText(TITLE, C.Main, 1, 16)
	tabText("|", C.Text, 2, 16)
	local homeTab = tabText("หน้าหลัก", C.White, 3)
	local homeLine = underline(homeTab)
	local funcTab = tabText("ฟังชั่น", C.White, 4)
	local funcLine = underline(funcTab)

	local gearTab = new("TextButton", {
		Size = UDim2.fromOffset(26, 26),
		BackgroundTransparency = 1,
		Text = "",
		LayoutOrder = 5,
		AutoButtonColor = false,
	}, tabRow)
	gearIcon(gearTab)
	local gearLine = underline(gearTab)

	---------------------------------------------------------------
	-- หน้า
	---------------------------------------------------------------
	local pageArea = new("Frame", {
		Position = UDim2.fromOffset(0, 38),
		Size = UDim2.new(1, 0, 1, -38),
		BackgroundTransparency = 1,
	}, main)

	-- หน้าหลัก: หัวข้อ "พื้นฐาน"
	local pageHome = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	}, pageArea)
	local homeLeft = column(pageHome, 0)

	local basic = newSection(homeLeft, "พื้นฐาน")
	feature(basic, "วิ่งเร็ว", "Speed", true, "ความเร็ว")
	feature(basic, "เดินทะลุ", "NoClip")
	feature(basic, "กระโดดไม่จำกัด", "InfJump")
	feature(basic, "กระโดดสูง", "JumpHeight", true, "ค่ากระโดด")
	feature(basic, "บิน", "Fly", true, "ปรับบิน")

	-- หัวข้อ "ฟาร์ม" อยู่ฝั่งขวาของหน้าหลัก
	local homeRight = column(pageHome, 0.5)
	local farmSec = newSection(homeRight, "ฟาร์ม")
	checkbox(farmSec.frame, "วาปเก็บเหรียญ", nxt(farmSec), F.Farm.on, function(on)
		F.Farm.on = on
	end)
	dragSlider(farmSec, "ความเร็ว", 1, 100, function()
		return F.Farm.value
	end, function(v)
		F.Farm.value = math.floor(v + 0.5)
	end)

	-- หัวข้อ "ESP" อยู่ใต้ "ฟาร์ม" ฝั่งขวา
	local espSec = newSection(homeRight, "ESP")
	checkbox(espSec.frame, "มองผู้รอดชีวิต", nxt(espSec), F.ESPSurvivor.on, function(on)
		F.ESPSurvivor.on = on
	end)
	checkbox(espSec.frame, "มองนายอำเภอ", nxt(espSec), F.ESPSheriff.on, function(on)
		F.ESPSheriff.on = on
	end)
	checkbox(espSec.frame, "มองนักฆ่า", nxt(espSec), F.ESPMurderer.on, function(on)
		F.ESPMurderer.on = on
	end)

	-- หัวข้อ "นายอำเภอ" อยู่ใต้ "ESP" ฝั่งขวา
	local sheriffSec = newSection(homeRight, "นายอำเภอ")
	checkbox(sheriffSec.frame, "ยิงนักฆ่า", nxt(sheriffSec), F.SheriffShoot.on, function(on)
		F.SheriffShoot.on = on
		setSheriffButton(on)
	end)
	checkbox(sheriffSec.frame, "ล็อควงกลม", nxt(sheriffSec), sheriffLocked, function(on)
		sheriffLocked = on
	end)
	checkbox(sheriffSec.frame, "กระสุนทะลุ", nxt(sheriffSec), F.Penetrate.on, function(on)
		F.Penetrate.on = on
	end)
	setSheriffButton(F.SheriffShoot.on)

	-- หัวข้อ "ฆ่าตะกร" อยู่ใต้ "นายอำเภอ" ฝั่งขวา
	local knifeSec = newSection(homeRight, "ฆ่าตะกร")
	checkbox(knifeSec.frame, "ปามีด", nxt(knifeSec), F.KnifeThrow.on, function(on)
		F.KnifeThrow.on = on
		setKnifeButton(on)
	end)
	checkbox(knifeSec.frame, "ล็อควงกลม", nxt(knifeSec), knifeLocked, function(on)
		knifeLocked = on
	end)
	checkbox(knifeSec.frame, "โยนมีดทะลุ", nxt(knifeSec), F.KnifePenetrate.on, function(on)
		F.KnifePenetrate.on = on
		setKnifePenetration(on)
	end)
	setKnifeButton(F.KnifeThrow.on)
	setKnifePenetration(F.KnifePenetrate.on)

	-- หน้าฟังชั่น: ว่างเปล่า
	local pageFunc = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, pageArea)

	-- หน้าตั้งค่า (เฟือง): ซ้าย Settings / ขวา ปรับแต่งui
	local pageGear = new("Frame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = false,
	}, pageArea)
	local gearLeft = column(pageGear, 0)
	local gearRight = column(pageGear, 0.5)

	local setSec = newSection(gearLeft, "Settings")
	buttonRow(setSec, {
		{ "Terminate GUI", function() shutdown() end },
		{ "Reset GUI", function() buildUI() end },
	})
	local keyRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(setSec),
	}, setSec.frame)
	label(keyRow, "Show/Hide Key", nil, UDim2.new(0.6, 0, 1, 0))
	local keyVal = label(keyRow, "[RShift]", nil, UDim2.new(0.4, 0, 1, 0))
	keyVal.Position = UDim2.new(0.6, 0, 0, 0)
	keyVal.TextXAlignment = Enum.TextXAlignment.Right
	label(setSec.frame, "Library Version: " .. LIB_VERSION, nil).LayoutOrder = nxt(setSec)

	-- หัวข้อ "ปรับแต่งui": เลือกสีทีละสี แล้วปรับ RGB หรือเปิดสีรุ้ง
	local customSec = newSection(gearRight, "ปรับแต่งui")

	local selDef
	for _, d in ipairs(COLOR_DEFS) do
		if d[1] == selectedKey then
			selDef = d
		end
	end
	for i = 1, #COLOR_DEFS, 2 do
		local specs = {}
		for j = i, math.min(i + 1, #COLOR_DEFS) do
			local d = COLOR_DEFS[j]
			local text = d[1] == selectedKey and ("> " .. d[2]) or d[2]
			table.insert(specs, {
				text,
				function()
					selectedKey = d[1]
					buildUI()
				end,
			})
		end
		buttonRow(customSec, specs)
	end

	local key = selectedKey
	local nameRow = new("Frame", {
		Size = UDim2.new(1, 0, 0, 18),
		BackgroundTransparency = 1,
		LayoutOrder = nxt(customSec),
	}, customSec.frame)
	label(nameRow, selDef[2], nil, UDim2.new(1, -40, 1, 0))
	local sw = new("Frame", {
		Size = UDim2.fromOffset(34, 14),
		Position = UDim2.new(1, -34, 0.5, -7),
		BackgroundColor3 = C[key],
		BorderSizePixel = 0,
	}, nameRow)
	stroke(sw, C.Border)

	slider(customSec, "แดง", 0, 255, function()
		return COL[key].r
	end, function(v)
		setComp(key, "r", v)
	end)
	slider(customSec, "เขียว", 0, 255, function()
		return COL[key].g
	end, function(v)
		setComp(key, "g", v)
	end)
	slider(customSec, "น้ำเงิน", 0, 255, function()
		return COL[key].b
	end, function(v)
		setComp(key, "b", v)
	end)

	buttonRow(customSec, {
		{ "คืนค่าเดิม", function()
			for _, d in ipairs(COLOR_DEFS) do
				if d[1] == key then
					COL[key] = { r = d[3], g = d[4], b = d[5], rainbow = false }
				end
			end
			C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
			buildUI()
		end },
	})
	checkbox(customSec.frame, "สีสายรุ้ง", nxt(customSec), COL[key].rainbow, function(on)
		COL[key].rainbow = on
		if not on then
			C[key] = Color3.fromRGB(COL[key].r, COL[key].g, COL[key].b)
			applyColors()
		end
	end)

	---------------------------------------------------------------
	-- สลับหน้า
	---------------------------------------------------------------
	local pages = {
		home = { page = pageHome, tab = homeLine },
		func = { page = pageFunc, tab = funcLine },
		gear = { page = pageGear, tab = gearLine },
	}

	local function showPage(name)
		lastPage = name
		for k, p in pairs(pages) do
			local on = k == name
			p.page.Visible = on
			p.tab.Visible = on
		end
	end
	homeTab.Activated:Connect(function() showPage("home") end)
	funcTab.Activated:Connect(function() showPage("func") end)
	gearTab.Activated:Connect(function() showPage("gear") end)
	showPage(lastPage)

	-- ผูก UI กับสีหลังสร้างเสร็จ เพื่อให้เปลี่ยนสีได้ทันที
	rebindAll()
	applyColors()
end

---------------------------------------------------------------
-- ปิดสคริปต์
---------------------------------------------------------------
shutdown = function()
	farmAlive = false
	espAlive = false
	clearESP()
	setSheriffButton(false)
	setKnifeButton(false)
	setKnifePenetration(false)
	for _, c in ipairs(uiConns) do
		c:Disconnect()
	end
	for _, c in ipairs(coreConns) do
		c:Disconnect()
	end
	table.clear(uiConns)
	table.clear(coreConns)
	table.clear(bindings)
	if gui then
		gui:Destroy()
		gui = nil
	end
end

---------------------------------------------------------------
-- เปิด/ปิด UI
---------------------------------------------------------------
table.insert(coreConns, UIS.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.RightShift and gui then
		gui.Enabled = not gui.Enabled
	end
end))

-- มือถือ: แตะ 3 นิ้วพร้อมกัน 2 ครั้ง
local active = {}
local peak = 0
local groupStart = 0
local groupMoved = false
local lastTriple = -math.huge

table.insert(coreConns, UIS.InputBegan:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if next(active) == nil then
		peak = 0
		groupStart = os.clock()
		groupMoved = false
	end
	active[input] = { pos = input.Position }
	peak = math.max(peak, count(active))
end))

table.insert(coreConns, UIS.InputChanged:Connect(function(input)
	local rec = active[input]
	if rec and (input.Position - rec.pos).Magnitude > TAP_MAX_MOVE then
		groupMoved = true
	end
end))

table.insert(coreConns, UIS.InputEnded:Connect(function(input)
	if input.UserInputType ~= Enum.UserInputType.Touch or not active[input] then
		return
	end
	active[input] = nil
	if next(active) ~= nil then
		return
	end
	local now = os.clock()
	if peak == 3 and not groupMoved and (now - groupStart) <= TAP_MAX_TIME then
		if now - lastTriple <= DOUBLE_TAP_GAP then
			lastTriple = -math.huge
			if gui then
				gui.Enabled = not gui.Enabled
			end
		else
			lastTriple = now
		end
	end
end))

buildUI()
