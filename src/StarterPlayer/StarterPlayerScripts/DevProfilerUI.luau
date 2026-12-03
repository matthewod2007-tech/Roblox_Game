--!strict
-- DevProfilerUI.luau
-- Lightweight FPS, Frame-Time (ms), Luau Heap (gcinfo), and Instance Count overlay.
-- STRICTLY gated to RunService:IsStudio() or server-verified profile.IsAdmin == true!
-- Zero UI instances and zero RenderStepped connections for regular players.

local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DevProfilerUI = {}

function DevProfilerUI.Create(playerGui: PlayerGui, getContextLabel: (() -> string)?)
	local authorized = RunService:IsStudio()
	local visible = false
	local built = false

	local gui: ScreenGui? = nil
	local toggleBtn: TextButton? = nil
	local panel: Frame? = nil
	local fpsLbl: TextLabel? = nil
	local memLbl: TextLabel? = nil
	local instLbl: TextLabel? = nil
	local ctxLbl: TextLabel? = nil

	local renderConn: RBXScriptConnection? = nil
	local inputConn: RBXScriptConnection? = nil

	local frameCount = 0
	local timeAccum = 0
	local peakDt = 0
	local lastInstScan = 0
	local cachedGuiCount = 0
	local cachedWsCount = 0

	local function buildIfAuthorized()
		if built or not authorized then
			return
		end
		built = true

		local sg = Instance.new("ScreenGui")
		sg.Name = "DevProfilerUI"
		sg.ResetOnSpawn = false
		sg.IgnoreGuiInset = true
		sg.DisplayOrder = 95
		sg.Parent = playerGui
		gui = sg

		-- Tiny unobtrusive corner toggle pill for Studio / Admin (also toggles with F8)
		local btn = Instance.new("TextButton")
		btn.Name = "DevTogglePill"
		btn.Size = UDim2.fromOffset(52, 22)
		btn.Position = UDim2.new(0, 8, 1, -30)
		btn.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
		btn.BackgroundTransparency = 0.2
		btn.Font = Enum.Font.Code
		btn.Text = "[DEV]"
		btn.TextColor3 = Color3.fromRGB(110, 245, 165)
		btn.TextSize = 11
		btn.Selectable = false
		btn.ZIndex = 95
		btn.Parent = sg
		local bStroke = Instance.new("UIStroke")
		bStroke.Color = Color3.fromRGB(68, 145, 98)
		bStroke.Thickness = 1
		bStroke.Parent = btn
		toggleBtn = btn

		local card = Instance.new("Frame")
		card.Name = "ProfilerCard"
		card.Size = UDim2.fromOffset(238, 92)
		card.Position = UDim2.new(0, 8, 1, -126)
		card.BackgroundColor3 = Color3.fromRGB(10, 14, 22)
		card.BackgroundTransparency = 0.14
		card.Visible = false
		card.ZIndex = 95
		card.Parent = sg
		local cStroke = Instance.new("UIStroke")
		cStroke.Color = Color3.fromRGB(85, 225, 145)
		cStroke.Thickness = 1.5
		cStroke.Parent = card
		panel = card

		local function makeLine(y: number, defaultText: string, col: Color3): TextLabel
			local l = Instance.new("TextLabel")
			l.Size = UDim2.new(1, -12, 0, 20)
			l.Position = UDim2.fromOffset(6, y)
			l.BackgroundTransparency = 1
			l.Font = Enum.Font.Code
			l.TextXAlignment = Enum.TextXAlignment.Left
			l.TextTruncate = Enum.TextTruncate.AtEnd
			l.Text = defaultText
			l.TextColor3 = col
			l.TextSize = 11
			l.ZIndex = 96
			l.Parent = card
			return l
		end

		fpsLbl = makeLine(4, "FPS: --  |  --.-ms (pk --.-)", Color3.fromRGB(115, 250, 155))
		memLbl = makeLine(24, "LUAU HEAP: --.- MB", Color3.fromRGB(145, 215, 255))
		instLbl = makeLine(44, "INSTANCES: GUI -- | WS --", Color3.fromRGB(255, 224, 115))
		ctxLbl = makeLine(64, "CTX: --  [F8 TOGGLE]", Color3.fromRGB(190, 200, 225))

		local function setVisible(v: boolean)
			visible = v
			if panel then
				panel.Visible = visible
			end
			if toggleBtn then
				toggleBtn.TextColor3 = if visible then Color3.fromRGB(255, 225, 90) else Color3.fromRGB(110, 245, 165)
			end
			if visible and not renderConn then
				frameCount = 0
				timeAccum = 0
				peakDt = 0
				lastInstScan = 0
				renderConn = RunService.RenderStepped:Connect(function(dt: number)
					frameCount += 1
					timeAccum += dt
					if dt > peakDt then
						peakDt = dt
					end
					if timeAccum >= 0.5 then
						local fps = math.floor((frameCount / timeAccum) + 0.5)
						local avgMs = (timeAccum / frameCount) * 1000
						local peakMs = peakDt * 1000
						if fpsLbl then
							fpsLbl.Text = string.format("FPS: %d  |  %.1fms (pk %.1f)", fps, avgMs, peakMs)
							fpsLbl.TextColor3 = if fps >= 55
								then Color3.fromRGB(105, 250, 150)
								elseif fps >= 35 then Color3.fromRGB(255, 215, 85)
								else Color3.fromRGB(255, 95, 105)
						end
						if memLbl then
							local kb = gcinfo()
							memLbl.Text = string.format("LUAU HEAP: %.2f MB (%d KB)", kb / 1024, math.floor(kb))
						end
						local now = os.clock()
						if now - lastInstScan >= 1.5 then
							lastInstScan = now
							cachedGuiCount = #playerGui:GetDescendants()
							cachedWsCount = #workspace:GetDescendants()
						end
						if instLbl then
							instLbl.Text = string.format("INSTANCES: GUI %d | WS %d", cachedGuiCount, cachedWsCount)
						end
						if ctxLbl then
							local ctx = if getContextLabel then getContextLabel() else "LIVE"
							ctxLbl.Text = string.format("CTX: %s [F8]", ctx)
						end
						frameCount = 0
						timeAccum = 0
						peakDt = 0
					end
				end)
			elseif not visible and renderConn then
				renderConn:Disconnect()
				renderConn = nil
			end
		end

		btn.Activated:Connect(function()
			setVisible(not visible)
		end)

		inputConn = UserInputService.InputBegan:Connect(function(input, gp)
			if gp then
				return
			end
			if input.KeyCode == Enum.KeyCode.F8 then
				setVisible(not visible)
			end
		end)
	end

	-- In Studio, authorize immediately
	if authorized then
		buildIfAuthorized()
	end

	local api = {}

	function api.SetAuthorized(isAdmin: boolean)
		if isAdmin or RunService:IsStudio() then
			authorized = true
			buildIfAuthorized()
		end
	end

	function api.Destroy()
		if renderConn then
			renderConn:Disconnect()
			renderConn = nil
		end
		if inputConn then
			inputConn:Disconnect()
			inputConn = nil
		end
		if gui then
			gui:Destroy()
			gui = nil
		end
	end

	return api
end

return DevProfilerUI
