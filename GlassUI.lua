-- GlassUI: put this in a ModuleScript named "GlassUI" inside ReplicatedStorage
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local rgb = Color3.fromRGB
local Library = {}

Library.Themes = {
	Frost = { -- soft glass over a blurred world
		top = rgb(125,175,215), bottom = rgb(35,55,90), card = rgb(225,242,255),
		text = rgb(245,250,255), muted = rgb(195,212,228), accent = rgb(232,245,255), onAccent = rgb(25,45,70),
		stroke = rgb(220,238,255), strokeAlpha = 0.6, strokeSize = 1,
		windowAlpha = 0.25, cardAlpha = 0.86, radius = 16, blur = 18, font = Enum.Font.GothamMedium,
	},
	Neon = { -- sharp cyberpunk terminal
		top = rgb(22,8,38), bottom = rgb(4,4,10), card = rgb(20,12,34),
		text = rgb(80,255,240), muted = rgb(190,110,220), accent = rgb(255,35,160), onAccent = rgb(255,255,255),
		stroke = rgb(0,240,255), strokeAlpha = 0.15, strokeSize = 2,
		windowAlpha = 0.02, cardAlpha = 0, radius = 0, blur = 0, font = Enum.Font.Code,
	},
	Sakura = { -- bright, round and bubbly
		top = rgb(255,247,250), bottom = rgb(255,205,222), card = rgb(255,255,255),
		text = rgb(95,45,70), muted = rgb(165,110,135), accent = rgb(240,90,140), onAccent = rgb(255,255,255),
		stroke = rgb(245,150,185), strokeAlpha = 0.35, strokeSize = 2,
		windowAlpha = 0, cardAlpha = 0.1, radius = 24, blur = 0, font = Enum.Font.FredokaOne,
	},
}

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function isPress(i)
	return i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch
end

local function list(parent, gap, horizontal)
	return make("UIListLayout", {
		Padding = UDim.new(0, gap), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirection = horizontal and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical,
	}, parent)
end

local function pad(parent, n)
	local u = UDim.new(0, n)
	make("UIPadding", { PaddingTop = u, PaddingBottom = u, PaddingLeft = u, PaddingRight = u }, parent)
end

function Library:CreateWindow(config)
	config = config or {}
	local W = { theme = self.Themes[config.Theme] or self.Themes.Frost, toggleKey = config.ToggleKey or Enum.KeyCode.RightShift }
	local binds, connections, tabs = {}, {}, {}
	local drag, listening, current

	local function bind(fn) table.insert(binds, fn); fn(W.theme) end
	local function refresh() for _, fn in ipairs(binds) do fn(W.theme) end end
	local function connect(signal, fn) table.insert(connections, signal:Connect(fn)) end

	local function round(o)
		local c = make("UICorner", {}, o)
		bind(function(t) c.CornerRadius = UDim.new(0, t.radius) end)
	end
	local function outline(o)
		local s = make("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o)
		bind(function(t) s.Color = t.stroke; s.Transparency = t.strokeAlpha; s.Thickness = t.strokeSize end)
	end
	local function text(parent, str, size, class, key)
		local o = make(class or "TextLabel", {
			Text = str, TextSize = 14, Size = size, BackgroundTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
		}, parent)
		bind(function(t) o.TextColor3 = t[key or "text"]; o.Font = t.font end)
		return o
	end
	local function card(parent, height)
		local f = make("Frame", { Size = UDim2.new(1, 0, 0, height or 0), AutomaticSize = Enum.AutomaticSize.Y }, parent)
		round(f); outline(f)
		bind(function(t) f.BackgroundColor3 = t.card; f.BackgroundTransparency = t.cardAlpha end)
		return f
	end
	local function button(parent, str, size, isActive)
		local b = text(parent, str, size, "TextButton")
		b.TextXAlignment = Enum.TextXAlignment.Center
		b.AutoButtonColor = false
		round(b); outline(b)
		local hover = false
		local function paint(t)
			local on = isActive and isActive()
			b.BackgroundColor3 = on and t.accent or t.card
			b.BackgroundTransparency = on and 0 or math.max(0, t.cardAlpha - (hover and 0.15 or 0))
			b.TextColor3 = on and t.onAccent or t.text
		end
		bind(paint)
		b.MouseEnter:Connect(function() hover = true; paint(W.theme) end)
		b.MouseLeave:Connect(function() hover = false; paint(W.theme) end)
		return b, function() paint(W.theme) end
	end

	local gui = make("ScreenGui", { Name = "GlassUI", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling },
		Players.LocalPlayer:WaitForChild("PlayerGui"))
	local blur = make("BlurEffect", { Name = "GlassUIBlur", Size = 0 }, Lighting)

	local main = make("Frame", {
		Size = UDim2.fromOffset(540, 370), AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Color3.new(1, 1, 1),
	}, gui)
	round(main); outline(main)
	local gradient = make("UIGradient", { Rotation = 70 }, main)
	local scale = make("UIScale", {}, main)
	local view = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.min(1, view.X / 580, view.Y / 420) -- fits phones

	local function showBlur() blur.Size = main.Visible and W.theme.blur or 0 end
	bind(function(t)
		gradient.Color = ColorSequence.new(t.top, t.bottom)
		main.BackgroundTransparency = t.windowAlpha
		showBlur()
	end)

	local bar = make("Frame", { Size = UDim2.new(1, 0, 0, 42), BackgroundTransparency = 1, Active = true }, main)
	local title = text(bar, config.Title or "GlassUI", UDim2.new(1, -60, 1, 0))
	title.Position = UDim2.fromOffset(16, 0); title.TextSize = 18
	local hide = button(bar, "–", UDim2.fromOffset(30, 28))
	hide.Position = UDim2.new(1, -40, 0, 7)
	local opener = button(gui, "Open UI", UDim2.fromOffset(90, 34))
	opener.Position = UDim2.new(0, 12, 0.5, 0); opener.Visible = false

	local function setVisible(v) main.Visible = v; opener.Visible = not v; showBlur() end
	hide.Activated:Connect(function() setVisible(false) end)
	opener.Activated:Connect(function() setVisible(true) end)

	local side = make("ScrollingFrame", {
		Position = UDim2.fromOffset(8, 46), Size = UDim2.new(0, 120, 1, -54), BackgroundTransparency = 1,
		BorderSizePixel = 0, ScrollBarThickness = 0, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	}, main)
	list(side, 6); pad(side, 3)
	local holder = make("Frame", { Position = UDim2.fromOffset(134, 46), Size = UDim2.new(1, -142, 1, -54), BackgroundTransparency = 1 }, main)

	bar.InputBegan:Connect(function(i)
		if not isPress(i) then return end
		local start, origin = i.Position, main.Position
		drag = function(p)
			local d = p - start
			main.Position = UDim2.new(origin.X.Scale, origin.X.Offset + d.X, origin.Y.Scale, origin.Y.Offset + d.Y)
		end
	end)
	connect(UIS.InputChanged, function(i)
		if drag and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
			drag(i.Position)
		end
	end)
	connect(UIS.InputEnded, function(i) if isPress(i) then drag = nil end end)
	connect(UIS.InputBegan, function(i, processed)
		if listening then
			if i.UserInputType == Enum.UserInputType.Keyboard then
				local done = listening; listening = nil; done(i.KeyCode)
			end
		elseif not processed and i.KeyCode == W.toggleKey then
			setVisible(not main.Visible)
		end
	end)

	local notes = make("Frame", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -12), Size = UDim2.new(0, 260, 1, 0), BackgroundTransparency = 1 }, gui)
	list(notes, 8).VerticalAlignment = Enum.VerticalAlignment.Bottom

	function W:Notify(heading, body, seconds)
		local first = #binds
		local n = card(notes)
		pad(n, 10); list(n, 4)
		text(n, heading, UDim2.new(1, 0, 0, 18))
		text(n, body or "", UDim2.new(1, 0, 0, 0), nil, "muted").AutomaticSize = Enum.AutomaticSize.Y
		n.BackgroundColor3 = W.theme.bottom; n.BackgroundTransparency = 0.05
		-- notifications are temporary, so drop their theme bindings
		while #binds > first do table.remove(binds) end
		task.delay(seconds or 3, function() n:Destroy() end)
	end

	function W:SetTheme(name)
		if Library.Themes[name] then W.theme = Library.Themes[name]; refresh() end
	end

	function W:Destroy()
		for _, c in ipairs(connections) do c:Disconnect() end
		blur:Destroy(); gui:Destroy()
	end

	function W:Tab(name)
		local Tab = {}
		local page = make("ScrollingFrame", {
			Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
			ScrollBarThickness = 3, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
		}, holder)
		list(page, 8); pad(page, 4)
		local tabButton, paintTab = button(side, name, UDim2.new(1, 0, 0, 34), function() return current == page end)
		local function select()
			current = page
			for _, t in ipairs(tabs) do t.page.Visible = t.page == page; t.paint() end
		end
		table.insert(tabs, { page = page, paint = paintTab })
		tabButton.Activated:Connect(select)
		if not current then select() end

		local function row(str, height)
			local f = card(page, height or 40)
			pad(f, 8); list(f, 6)
			if str then text(f, str, UDim2.new(1, 0, 0, 20)) end
			return f
		end
		local function run(cb, ...) if cb then task.spawn(cb, ...) end end

		function Tab:Section(str)
			local l = text(page, string.upper(str), UDim2.new(1, 0, 0, 22), nil, "muted")
			l.TextSize = 12
		end
		function Tab:Label(str)
			local l = text(row(), str, UDim2.new(1, 0, 0, 22))
			return { Set = function(_, v) l.Text = v end }
		end
		function Tab:Paragraph(heading, body)
			local f = row(heading)
			local l = text(f, body, UDim2.new(1, 0, 0, 0), nil, "muted")
			l.AutomaticSize = Enum.AutomaticSize.Y
			return { Set = function(_, v) l.Text = v end }
		end
		function Tab:Button(str, cb)
			local b = button(page, str, UDim2.new(1, 0, 0, 38))
			b.Activated:Connect(function() run(cb) end)
		end

		function Tab:Toggle(str, default, cb)
			local value = default == true
			local f = row(str)
			local b, paint = button(f, "", UDim2.new(1, 0, 0, 28), function() return value end)
			local api = {}
			function api:Set(v) value = v == true; b.Text = value and "ON" or "OFF"; paint(); run(cb, value) end
			function api:Get() return value end
			b.Text = value and "ON" or "OFF"
			b.Activated:Connect(function() api:Set(not value) end)
			return api
		end

		local function slider(parent, str, min, max, default, step, cb)
			local value = default
			local label = text(parent, "", UDim2.new(1, 0, 0, 18))
			local track = make("TextButton", { Text = "", AutoButtonColor = false, Size = UDim2.new(1, 0, 0, 14) }, parent)
			round(track); outline(track)
			bind(function(t) track.BackgroundColor3 = t.card; track.BackgroundTransparency = t.cardAlpha end)
			local fill = make("Frame", { BorderSizePixel = 0 }, track)
			round(fill)
			bind(function(t) fill.BackgroundColor3 = t.accent end)
			local api = {}
			function api:Set(v, silent)
				value = math.clamp(math.floor((v - min) / step + 0.5) * step + min, min, max)
				label.Text = str .. ": " .. tostring(math.floor(value * 1000 + 0.5) / 1000)
				fill.Size = UDim2.fromScale((value - min) / (max - min), 1)
				if not silent then run(cb, value) end
			end
			function api:Get() return value end
			api:Set(default, true)
			track.InputBegan:Connect(function(i)
				if not isPress(i) then return end
				drag = function(p) api:Set(min + (max - min) * math.clamp((p.X - track.AbsolutePosition.X) / track.AbsoluteSize.X, 0, 1)) end
				drag(i.Position)
			end)
			return api
		end

		function Tab:Slider(str, min, max, default, cb, step)
			return slider(row(), str, min, max, default or min, step or 1, cb)
		end

		function Tab:Progress(str, percent)
			local f = row(str)
			local back = card(f, 12)
			back.AutomaticSize = Enum.AutomaticSize.None
			local fill = make("Frame", { BorderSizePixel = 0 }, back)
			round(fill)
			bind(function(t) fill.BackgroundColor3 = t.accent end)
			local api = {}
			function api:Set(v)
				TweenService:Create(fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.clamp(v, 0, 100) / 100, 1) }):Play()
			end
			api:Set(percent or 0)
			return api
		end

		function Tab:Textbox(str, placeholder, cb)
			local box = text(row(str), "", UDim2.new(1, 0, 0, 30), "TextBox")
			box.PlaceholderText = placeholder or "Type here..."
			box.ClearTextOnFocus = false
			outline(box); round(box)
			box.TextXAlignment = Enum.TextXAlignment.Center
			box.FocusLost:Connect(function(enter) run(cb, box.Text, enter) end)
			return { Set = function(_, v) box.Text = v end, Get = function() return box.Text end }
		end

		-- multi = true lets the player pick several
		function Tab:Dropdown(str, options, default, cb, multi)
			local selected, open, items = {}, false, {}
			if default then selected[default] = true end
			local f = row(str)
			local head = button(f, "", UDim2.new(1, 0, 0, 30))
			local box = make("Frame", { Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Visible = false }, f)
			list(box, 4)
			local function value()
				local out = {}
				for _, o in ipairs(options) do if selected[o] then table.insert(out, o) end end
				if multi then return out end
				return out[1]
			end
			local function update()
				local v = value()
				local shown = multi and table.concat(v, ", ") or v
				head.Text = ((shown and shown ~= "") and shown or "Select...") .. (open and "  ▲" or "  ▼")
				for _, item in ipairs(items) do item.paint() end
			end
			local api = {}
			function api:Get() return value() end
			function api:Refresh(new)
				options = new
				for _, item in ipairs(items) do item.button.Visible = false; item.button.Parent = nil end
				items = {}
				for _, o in ipairs(options) do
					local b, paint = button(box, o, UDim2.new(1, 0, 0, 28), function() return selected[o] end)
					table.insert(items, { button = b, paint = paint })
					b.Activated:Connect(function()
						if multi then selected[o] = not selected[o]
						else selected = { [o] = true }; open = false; box.Visible = false end
						update(); run(cb, value())
					end)
				end
				update()
			end
			head.Activated:Connect(function() open = not open; box.Visible = open; update() end)
			api:Refresh(options)
			return api
		end

		function Tab:Keybind(str, default, cb)
			local key = default or Enum.KeyCode.E
			local b = button(row(str), key.Name, UDim2.new(1, 0, 0, 30))
			b.Activated:Connect(function()
				b.Text = "Press a key..."
				listening = function(k)
					-- wait a frame so choosing the key does not also fire it
					b.Text = k.Name; task.defer(function() key = k end)
				end
			end)
			connect(UIS.InputBegan, function(i, processed)
				if not processed and not listening and i.KeyCode == key then run(cb, key) end
			end)
			return { Get = function() return key end }
		end

		function Tab:ColorPicker(str, default, cb)
			local color = default or rgb(255, 0, 0)
			local h, s, v = color:ToHSV()
			local f = row(str)
			local preview = make("Frame", { Size = UDim2.new(1, 0, 0, 20), BackgroundColor3 = color }, f)
			round(preview); outline(preview)
			local function update()
				color = Color3.fromHSV(h, s, v)
				preview.BackgroundColor3 = color
				run(cb, color)
			end
			slider(f, "Hue", 0, 1, h, 0.01, function(x) h = x; update() end)
			slider(f, "Saturation", 0, 1, s, 0.01, function(x) s = x; update() end)
			slider(f, "Brightness", 0, 1, v, 0.01, function(x) v = x; update() end)
			return { Get = function() return color end }
		end

		return Tab
	end

	return W
end

return Library
