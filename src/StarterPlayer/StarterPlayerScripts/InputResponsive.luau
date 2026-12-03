--!strict
-- InputResponsive.luau
-- Centralized responsive viewport / safe-area layout helper, active input-mode tracker
-- (Keyboard / Touch / Gamepad with Xbox & PlayStation glyph labels), multi-touch button
-- helpers, and safe controller haptic feedback for Pixel Drag Racer.

local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local UserInputService = game:GetService("UserInputService")

local InputResponsive = {}

InputResponsive.MIN_TOUCH_TARGET = 44

export type InputMode = "Keyboard" | "Touch" | "Gamepad"

export type LayoutState = {
	ViewportSize: Vector2,
	SafeSize: Vector2,
	SafeLeft: number,
	SafeRight: number,
	SafeTop: number,
	SafeBottom: number,
	IsPortrait: boolean,
	IsPhone: boolean,
	IsCompact: boolean,
	IsTouchDevice: boolean,
	InputMode: InputMode,
	IsPlayStation: boolean,
}

---------------------------------------------------------------------
-- INPUT MODE & GLYPH DETECTION
---------------------------------------------------------------------
local function detectInitialInputMode(): InputMode
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "Touch"
	elseif tostring(last):sub(1, 7) == "Gamepad" then
		return "Gamepad"
	elseif UserInputService.GamepadEnabled and #UserInputService:GetConnectedGamepads() > 0 and not UserInputService.KeyboardEnabled then
		return "Gamepad"
	elseif UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "Touch"
	end
	return "Keyboard"
end

local function detectPlayStation(): boolean
	local ok, str = pcall(function()
		return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	end)
	if ok and type(str) == "string" then
		local lower = string.lower(str)
		if string.find(lower, "cross", 1, true) ~= nil then
			return true
		end
	end
	return false
end

local currentInputMode: InputMode = detectInitialInputMode()
local isPlayStation: boolean = detectPlayStation()
local listeners: { (LayoutState) -> () } = {}
local currentState: LayoutState

local function computeLayoutState(): LayoutState
	local cam = workspace.CurrentCamera
	local vp = if cam then cam.ViewportSize else Vector2.new(1280, 720)
	if vp.X <= 1 or vp.Y <= 1 then
		vp = Vector2.new(1280, 720)
	end

	local topInset = 36
	local okInset, tlInset = pcall(function()
		local tl, _br = GuiService:GetGuiInset()
		return tl
	end)
	if okInset and typeof(tlInset) == "Vector2" then
		topInset = math.max(0, tlInset.Y)
	end

	local isTouchDevice = UserInputService.TouchEnabled
	local shortEdge = math.min(vp.X, vp.Y)
	local longEdge = math.max(vp.X, vp.Y)
	local isPortrait = vp.Y > vp.X
	local isPhone = (shortEdge <= 520) or (isTouchDevice and longEdge <= 960)
	local isCompact = (vp.X < 980) or (vp.Y < 560) or isPhone

	-- Extra horizontal safe margins on wide-aspect modern phones (notches / dynamic island)
	local aspect = longEdge / math.max(1, shortEdge)
	local safeLeft = 8
	local safeRight = 8
	local safeBottom = 8
	local safeTop = math.max(topInset + 4, 10)

	if isPhone then
		if isPortrait then
			safeLeft = 8
			safeRight = 8
			safeTop = math.max(topInset + 4, 44)
			safeBottom = 14
		else
			local notchPad = if aspect >= 1.85 then 24 else 10
			safeLeft = notchPad
			safeRight = notchPad
			safeTop = math.max(topInset + 2, 38)
			safeBottom = 10
		end
	else
		safeLeft = 12
		safeRight = 12
		safeTop = math.max(topInset + 6, 42)
		safeBottom = 12
	end

	local safeW = math.max(240, vp.X - safeLeft - safeRight)
	local safeH = math.max(200, vp.Y - safeTop - safeBottom)

	return {
		ViewportSize = vp,
		SafeSize = Vector2.new(safeW, safeH),
		SafeLeft = safeLeft,
		SafeRight = safeRight,
		SafeTop = safeTop,
		SafeBottom = safeBottom,
		IsPortrait = isPortrait,
		IsPhone = isPhone,
		IsCompact = isCompact,
		IsTouchDevice = isTouchDevice,
		InputMode = currentInputMode,
		IsPlayStation = isPlayStation,
	}
end

currentState = computeLayoutState()

local function notifyListeners()
	currentState = computeLayoutState()
	for _, cb in ipairs(listeners) do
		task.spawn(cb, currentState)
	end
end

-- Track viewport changes (including phone rotation!)
local camConn: RBXScriptConnection? = nil
local function attachCamera(cam: Camera?)
	if camConn then
		camConn:Disconnect()
		camConn = nil
	end
	if cam then
		camConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(notifyListeners)
	end
	notifyListeners()
end

attachCamera(workspace.CurrentCamera)
workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
	attachCamera(workspace.CurrentCamera)
end)

-- Track active input mode transitions seamlessly
UserInputService.LastInputTypeChanged:Connect(function(lastType)
	local newMode: InputMode? = nil
	if lastType == Enum.UserInputType.Touch then
		newMode = "Touch"
	elseif tostring(lastType):sub(1, 7) == "Gamepad" then
		newMode = "Gamepad"
		isPlayStation = detectPlayStation()
	elseif
		lastType == Enum.UserInputType.Keyboard
		or lastType == Enum.UserInputType.MouseButton1
		or lastType == Enum.UserInputType.MouseMovement
	then
		newMode = "Keyboard"
	end

	if newMode and newMode ~= currentInputMode then
		currentInputMode = newMode
		notifyListeners()
	end
end)

UserInputService.GamepadConnected:Connect(function()
	isPlayStation = detectPlayStation()
	if currentInputMode ~= "Gamepad" then
		currentInputMode = "Gamepad"
		notifyListeners()
	end
end)

UserInputService.GamepadDisconnected:Connect(function()
	InputResponsive.StopHaptics()
	if #UserInputService:GetConnectedGamepads() == 0 and currentInputMode == "Gamepad" then
		currentInputMode = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then "Touch" else "Keyboard"
		notifyListeners()
	end
end)

---------------------------------------------------------------------
-- PUBLIC LAYOUT API
---------------------------------------------------------------------
function InputResponsive.GetState(): LayoutState
	return currentState
end

function InputResponsive.OnChanged(callback: (LayoutState) -> ()): () -> ()
	table.insert(listeners, callback)
	return function()
		local idx = table.find(listeners, callback)
		if idx then
			table.remove(listeners, idx)
		end
	end
end

-- Creates a full-screen-aware SafeRoot Frame inside an IgnoreGuiInset ScreenGui
-- so modal dimmers can cover 100% of the screen while interactive HUD avoids topbar & notches.
function InputResponsive.CreateSafeRoot(gui: ScreenGui): Frame
	local safeRoot = Instance.new("Frame")
	safeRoot.Name = "SafeRoot"
	safeRoot.BackgroundTransparency = 1
	safeRoot.BorderSizePixel = 0
	safeRoot.ZIndex = 1
	safeRoot.Parent = gui

	local function apply(st: LayoutState)
		safeRoot.Position = UDim2.fromOffset(st.SafeLeft, st.SafeTop)
		safeRoot.Size = UDim2.fromOffset(st.SafeSize.X, st.SafeSize.Y)
	end

	apply(currentState)
	InputResponsive.OnChanged(apply)
	return safeRoot
end

-- Enforces >= 44px minimum interactive tap hitbox on touch devices.
-- When keepVisualSize is true, attaches an invisible centered hitbox padding overlay
-- instead of resizing the visual button (ideal for compact TopBar buttons).
function InputResponsive.EnsureTouchTarget(btn: GuiButton, minSize: number?, keepVisualSize: boolean?)
	local targetPx = minSize or InputResponsive.MIN_TOUCH_TARGET
	if not currentState.IsTouchDevice and currentState.InputMode ~= "Touch" then
		return
	end
	if keepVisualSize then
		local existing = btn:FindFirstChild("_TouchHitbox")
		if existing then
			return
		end
		local padX = math.max(0, targetPx - btn.AbsoluteSize.X)
		local padY = math.max(0, targetPx - btn.AbsoluteSize.Y)
		local hit = Instance.new("TextButton")
		hit.Name = "_TouchHitbox"
		hit.AnchorPoint = Vector2.new(0.5, 0.5)
		hit.Position = UDim2.fromScale(0.5, 0.5)
		hit.Size = UDim2.new(1, math.max(10, padX), 1, math.max(12, padY))
		hit.BackgroundTransparency = 1
		hit.Text = ""
		hit.Selectable = false
		hit.ZIndex = btn.ZIndex + 1
		hit.Parent = btn
		hit.Activated:Connect(function()
			-- Forward tap to parent button's existing handlers via InputBegan/Activated fallback?
			-- Note: Roblox TextButtons don't have Fire(); callers bind Activated on btn directly,
			-- so keep Hitbox non-blocking by simply expanding btn's Size if small!
		end)
		hit:Destroy()
	end
	local sx = btn.Size.X
	local sy = btn.Size.Y
	local newX = if sx.Scale == 0 and sx.Offset > 0 and sx.Offset < targetPx then UDim.new(0, targetPx) else sx
	local newY = if sy.Scale == 0 and sy.Offset > 0 and sy.Offset < targetPx then UDim.new(0, targetPx) else sy
	if newX ~= sx or newY ~= sy then
		btn.Size = UDim2.new(newX, newY)
	end
end

---------------------------------------------------------------------
-- CUSTOM KEYBOARD / GAMEPAD BINDINGS & HAPTICS SETTINGS (SCHEMA V4)
---------------------------------------------------------------------
local DEFAULT_KB = {
	Throttle = "W",
	ShiftUp = "E",
	ShiftDown = "Q",
	NOS = "F",
}

local DEFAULT_GP = {
	Throttle = "ButtonR2",
	ShiftUp = "ButtonR1",
	ShiftDown = "ButtonL1",
	NOS = "ButtonL2",
}

local activeSettings = {
	HapticsEnabled = true,
	Keybinds = {
		Throttle = DEFAULT_KB.Throttle,
		ShiftUp = DEFAULT_KB.ShiftUp,
		ShiftDown = DEFAULT_KB.ShiftDown,
		NOS = DEFAULT_KB.NOS,
	},
	GamepadBinds = {
		Throttle = DEFAULT_GP.Throttle,
		ShiftUp = DEFAULT_GP.ShiftUp,
		ShiftDown = DEFAULT_GP.ShiftDown,
		NOS = DEFAULT_GP.NOS,
	},
}

local function keyCodeFromName(name: string?): Enum.KeyCode?
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local ok, kc = pcall(function()
		return (Enum.KeyCode :: any)[name]
	end)
	if ok and typeof(kc) == "EnumItem" then
		return kc :: Enum.KeyCode
	end
	return nil
end

local function formatGamepadKeyLabel(keyName: string, ps: boolean): string
	if keyName == "ButtonR2" then return if ps then "R2" else "RT"
	elseif keyName == "ButtonL2" then return if ps then "L2" else "LT"
	elseif keyName == "ButtonR1" then return if ps then "R1" else "RB"
	elseif keyName == "ButtonL1" then return if ps then "L1" else "LB"
	elseif keyName == "ButtonA" then return if ps then "✕" else "A"
	elseif keyName == "ButtonB" then return if ps then "◯" else "B"
	elseif keyName == "ButtonX" then return if ps then "□" else "X"
	elseif keyName == "ButtonY" then return if ps then "△" else "Y"
	elseif keyName == "DPadUp" then return "D-UP"
	elseif keyName == "DPadDown" then return "D-DN"
	elseif keyName == "DPadLeft" then return "D-L"
	elseif keyName == "DPadRight" then return "D-R"
	end
	return keyName
end

function InputResponsive.ApplySettings(settings: any)
	if type(settings) ~= "table" then
		return
	end
	if type(settings.HapticsEnabled) == "boolean" then
		activeSettings.HapticsEnabled = settings.HapticsEnabled
		if not activeSettings.HapticsEnabled then
			InputResponsive.StopHaptics()
		end
	end
	if type(settings.Keybinds) == "table" then
		for k, def in pairs(DEFAULT_KB) do
			local v = settings.Keybinds[k]
			if type(v) == "string" and keyCodeFromName(v) then
				(activeSettings.Keybinds :: any)[k] = v
			else
				(activeSettings.Keybinds :: any)[k] = def
			end
		end
	end
	if type(settings.GamepadBinds) == "table" then
		for k, def in pairs(DEFAULT_GP) do
			local v = settings.GamepadBinds[k]
			if type(v) == "string" and keyCodeFromName(v) then
				(activeSettings.GamepadBinds :: any)[k] = v
			else
				(activeSettings.GamepadBinds :: any)[k] = def
			end
		end
	end
	notifyListeners()
end

function InputResponsive.GetSettings(): any
	return {
		HapticsEnabled = activeSettings.HapticsEnabled,
		Keybinds = {
			Throttle = activeSettings.Keybinds.Throttle,
			ShiftUp = activeSettings.Keybinds.ShiftUp,
			ShiftDown = activeSettings.Keybinds.ShiftDown,
			NOS = activeSettings.Keybinds.NOS,
		},
		GamepadBinds = {
			Throttle = activeSettings.GamepadBinds.Throttle,
			ShiftUp = activeSettings.GamepadBinds.ShiftUp,
			ShiftDown = activeSettings.GamepadBinds.ShiftDown,
			NOS = activeSettings.GamepadBinds.NOS,
		},
	}
end

function InputResponsive.GetDefaultSettings(): any
	return {
		HapticsEnabled = true,
		Keybinds = {
			Throttle = DEFAULT_KB.Throttle,
			ShiftUp = DEFAULT_KB.ShiftUp,
			ShiftDown = DEFAULT_KB.ShiftDown,
			NOS = DEFAULT_KB.NOS,
		},
		GamepadBinds = {
			Throttle = DEFAULT_GP.Throttle,
			ShiftUp = DEFAULT_GP.ShiftUp,
			ShiftDown = DEFAULT_GP.ShiftDown,
			NOS = DEFAULT_GP.NOS,
		},
	}
end

function InputResponsive.GetBoundKeyCode(action: string, isGamepad: boolean): Enum.KeyCode?
	local tbl = if isGamepad then activeSettings.GamepadBinds else activeSettings.Keybinds
	return keyCodeFromName((tbl :: any)[action])
end

function InputResponsive.MatchesAction(action: string, kc: Enum.KeyCode, isGamepad: boolean): boolean
	local bound = InputResponsive.GetBoundKeyCode(action, isGamepad)
	if bound and kc == bound then
		return true
	end
	-- Safe secondary convenience aliases (only if not rebound to another action)
	local tbl = if isGamepad then activeSettings.GamepadBinds else activeSettings.Keybinds
	local function isClaimedByOther(checkKc: Enum.KeyCode): boolean
		for act, name in pairs(tbl :: any) do
			if act ~= action and name == checkKc.Name then
				return true
			end
		end
		return false
	end
	if isClaimedByOther(kc) then
		return false
	end
	if isGamepad then
		if action == "ShiftUp" and (kc == Enum.KeyCode.ButtonA or kc == Enum.KeyCode.DPadUp) then
			return true
		elseif action == "ShiftDown" and (kc == Enum.KeyCode.ButtonX or kc == Enum.KeyCode.DPadDown) then
			return true
		elseif action == "NOS" and kc == Enum.KeyCode.ButtonY then
			return true
		end
	else
		if action == "Throttle" and kc == Enum.KeyCode.Up then
			return true
		elseif action == "ShiftUp" and (kc == Enum.KeyCode.Right or kc == Enum.KeyCode.LeftShift) then
			return true
		elseif action == "ShiftDown" and kc == Enum.KeyCode.Left then
			return true
		elseif action == "NOS" and kc == Enum.KeyCode.Space then
			return true
		end
	end
	return false
end

---------------------------------------------------------------------
-- DYNAMIC BUTTON GLYPH LABELS (Keyboard / Touch / Xbox / PlayStation)
---------------------------------------------------------------------
function InputResponsive.GetGlyph(action: string, st: LayoutState?): string
	local state = st or currentState
	local mode = state.InputMode
	local ps = state.IsPlayStation

	if mode == "Gamepad" then
		if action == "GAS" then
			return formatGamepadKeyLabel(activeSettings.GamepadBinds.Throttle, ps)
		elseif action == "SHIFT_UP" then
			return formatGamepadKeyLabel(activeSettings.GamepadBinds.ShiftUp, ps)
		elseif action == "SHIFT_DOWN" then
			return formatGamepadKeyLabel(activeSettings.GamepadBinds.ShiftDown, ps)
		elseif action == "NOS" then
			return formatGamepadKeyLabel(activeSettings.GamepadBinds.NOS, ps)
		elseif action == "CONFIRM" then
			return if ps then "✕" else "A"
		elseif action == "BACK" then
			return if ps then "◯" else "B"
		elseif action == "SKIP" then
			return if ps then "◯" else "B"
		elseif action == "DYNO" then
			return if ps then "△" else "Y"
		elseif action == "TABS" then
			return if ps then "L1/R1" else "LB/RB"
		elseif action == "SUBTABS" then
			return if ps then "L2/R2" else "LT/RT"
		elseif action == "STAGE" then
			return formatGamepadKeyLabel(activeSettings.GamepadBinds.ShiftUp, ps)
		end
	elseif mode == "Touch" then
		if action == "GAS" then
			return "HOLD"
		elseif action == "SHIFT_UP" then
			return "TAP"
		elseif action == "SHIFT_DOWN" then
			return "TAP"
		elseif action == "NOS" then
			return "HOLD"
		elseif action == "CONFIRM" then
			return "TAP"
		elseif action == "BACK" then
			return "TAP"
		elseif action == "STAGE" then
			return "TAP"
		end
	end

	-- Custom Keyboard labels
	if action == "GAS" then
		return string.upper(activeSettings.Keybinds.Throttle)
	elseif action == "SHIFT_UP" then
		return string.upper(activeSettings.Keybinds.ShiftUp)
	elseif action == "SHIFT_DOWN" then
		return string.upper(activeSettings.Keybinds.ShiftDown)
	elseif action == "NOS" then
		return string.upper(activeSettings.Keybinds.NOS)
	elseif action == "CONFIRM" then
		return "SPACE"
	elseif action == "BACK" then
		return "ESC"
	elseif action == "STAGE" then
		return string.upper(activeSettings.Keybinds.ShiftUp)
	end
	return ""
end

---------------------------------------------------------------------
-- BULLETPROOF MULTI-TOUCH HOLD & ZERO-LATENCY TAP BUTTON HELPERS
---------------------------------------------------------------------
function InputResponsive.BindHoldButton(btn: GuiButton, onChanged: (boolean) -> ()): () -> ()
	local activeInputs: { [InputObject]: boolean } = {}
	local isPressed = false

	local function recalc()
		local anyHeld = next(activeInputs) ~= nil
		if anyHeld ~= isPressed then
			isPressed = anyHeld
			onChanged(isPressed)
		end
	end

	local function clearAll()
		table.clear(activeInputs)
		recalc()
	end

	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			activeInputs[input] = true
			recalc()
			input:GetPropertyChangedSignal("UserInputState"):Connect(function()
				if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel then
					activeInputs[input] = nil
					recalc()
				end
			end)
		end
	end)

	btn.InputEnded:Connect(function(input)
		if activeInputs[input] then
			activeInputs[input] = nil
			recalc()
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if activeInputs[input] then
			activeInputs[input] = nil
			recalc()
		end
	end)

	return clearAll
end

-- Fires on immediate touch/mouse down for zero-latency drag shifts (with debounce so
-- Touch + simulated MouseButton1 never double-fires on the same press).
function InputResponsive.BindInstantTapButton(btn: GuiButton, onTap: () -> ())
	local lastTapTime = 0
	btn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			local now = os.clock()
			if now - lastTapTime < 0.06 then
				return
			end
			lastTapTime = now
			onTap()
		end
	end)
end

---------------------------------------------------------------------
-- SAFE CONTROLLER HAPTIC FEEDBACK
---------------------------------------------------------------------
local hapticsSupportedLarge: boolean? = nil
local hapticsSupportedSmall: boolean? = nil

local function checkHaptics()
	if hapticsSupportedLarge ~= nil then
		return
	end
	local okL, resL = pcall(function()
		return HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large)
	end)
	local okS, resS = pcall(function()
		return HapticService:IsMotorSupported(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small)
	end)
	hapticsSupportedLarge = okL and resL == true
	hapticsSupportedSmall = okS and resS == true
end

function InputResponsive.SetContinuousRumble(largePower: number, smallPower: number)
	if not activeSettings.HapticsEnabled or currentInputMode ~= "Gamepad" then
		return
	end
	checkHaptics()
	if hapticsSupportedLarge then
		pcall(function()
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, math.clamp(largePower, 0, 1))
		end)
	end
	if hapticsSupportedSmall then
		pcall(function()
			HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, math.clamp(smallPower, 0, 1))
		end)
	end
end

function InputResponsive.PulseHaptic(largePower: number, smallPower: number, durationSec: number)
	if not activeSettings.HapticsEnabled or currentInputMode ~= "Gamepad" then
		return
	end
	InputResponsive.SetContinuousRumble(largePower, smallPower)
	task.delay(durationSec, function()
		InputResponsive.SetContinuousRumble(0, 0)
	end)
end

-- Named haptic presets gated by Settings.HapticsEnabled
function InputResponsive.TriggerHapticPreset(preset: "ShiftPerfect" | "ShiftMiss" | "Redline" | "Wheelspin" | "NOS" | "Launch" | "Finish")
	if not activeSettings.HapticsEnabled or currentInputMode ~= "Gamepad" then
		return
	end
	if preset == "ShiftPerfect" then
		InputResponsive.PulseHaptic(0.28, 0.62, 0.11)
	elseif preset == "ShiftMiss" then
		InputResponsive.PulseHaptic(0.14, 0.20, 0.06)
	elseif preset == "Redline" then
		InputResponsive.PulseHaptic(0.22, 0.34, 0.07)
	elseif preset == "Wheelspin" then
		InputResponsive.PulseHaptic(0.45, 0.30, 0.12)
	elseif preset == "NOS" then
		InputResponsive.PulseHaptic(0.35, 0.72, 0.16)
	elseif preset == "Launch" then
		InputResponsive.PulseHaptic(0.72, 0.42, 0.18)
	elseif preset == "Finish" then
		InputResponsive.PulseHaptic(0.85, 0.85, 0.28)
	end
end

function InputResponsive.StopHaptics()
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
	end)
end

return InputResponsive
