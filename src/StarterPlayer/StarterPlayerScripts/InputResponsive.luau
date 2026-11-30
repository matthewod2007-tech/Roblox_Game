--!strict
-- InputResponsive.luau
-- Centralized responsive viewport / safe-area layout helper, active input-mode tracker
-- (Keyboard / Touch / Gamepad with Xbox & PlayStation glyph labels), multi-touch button
-- helpers, and safe controller haptic feedback for Pixel Drag Racer.

local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local UserInputService = game:GetService("UserInputService")

local InputResponsive = {}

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

---------------------------------------------------------------------
-- DYNAMIC BUTTON GLYPH LABELS (Keyboard / Touch / Xbox / PlayStation)
---------------------------------------------------------------------
function InputResponsive.GetGlyph(action: string, st: LayoutState?): string
	local state = st or currentState
	local mode = state.InputMode
	local ps = state.IsPlayStation

	if mode == "Gamepad" then
		if action == "GAS" then
			return if ps then "R2" else "RT"
		elseif action == "SHIFT_UP" then
			return if ps then "R1 / ✕" else "RB / A"
		elseif action == "SHIFT_DOWN" then
			return if ps then "L1 / □" else "LB / X"
		elseif action == "NOS" then
			return if ps then "L2 / △" else "LT / Y"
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
			return if ps then "R1 / ✕" else "RB / A"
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

	-- Default Keyboard labels
	if action == "GAS" then
		return "W"
	elseif action == "SHIFT_UP" then
		return "E"
	elseif action == "SHIFT_DOWN" then
		return "Q"
	elseif action == "NOS" then
		return "F / SPACE"
	elseif action == "CONFIRM" then
		return "SPACE"
	elseif action == "BACK" then
		return "ESC"
	elseif action == "STAGE" then
		return "E"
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
	if currentInputMode ~= "Gamepad" then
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
	if currentInputMode ~= "Gamepad" then
		return
	end
	InputResponsive.SetContinuousRumble(largePower, smallPower)
	task.delay(durationSec, function()
		InputResponsive.SetContinuousRumble(0, 0)
	end)
end

function InputResponsive.StopHaptics()
	pcall(function()
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Large, 0)
		HapticService:SetMotor(Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small, 0)
	end)
end

return InputResponsive
