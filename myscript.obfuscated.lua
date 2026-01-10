local CoreGui = game:GetService("CoreGui")
local Players = game:GetService("Players")
local StarterGui = game:GetService("StarterGui")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local LocalPlayer = Players.LocalPlayer

-- // SETTINGS // --
local Settings = {
	LineThickness = 0.8,
	LineColor = Color3.fromRGB(138, 43, 226),
	PointColor = Color3.fromRGB(200, 150, 255),
	GhostColor = Color3.fromRGB(100, 100, 255),
	PointSize = 1.5,
	TeleportDelay = 0.5,
	FlySpeed = 50,
	AutoFlyEnabled = true
}

-- // VARIABLES // --
local SavedPositions = {
	[1] = nil, [2] = nil
}
local GhostPositions = {
	[1] = nil, [2] = nil
}
local SavedConfigs = {}
local ButtonRefs = {}
local SettingsOpen = false
local ConfigsOpen = false
local CurrentConfigName = ""
local CurrentTab = "main"
local IsFlying = false
local FlyConnection = nil
local BodyGyro = nil
local BodyVelocity = nil

-- // FILE SYSTEM // --
local SaveFolder = "MoonHubConfigs"
local ConfigFile = SaveFolder .. "/positions.json"

local function EnsureFolder()
	if isfolder and not isfolder(SaveFolder) then
		makefolder(SaveFolder)
	end
end

local function SaveConfigsToFile()
	EnsureFolder()
	if writefile then
		local data = HttpService:JSONEncode(SavedConfigs)
		writefile(ConfigFile, data)
	end
end

local function LoadConfigsFromFile()
	EnsureFolder()
	if readfile and isfile and isfile(ConfigFile) then
		local success, data = pcall(function()
			return HttpService:JSONDecode(readfile(ConfigFile))
		end)
		if success and data then
			SavedConfigs = data
		end
	end
end

-- // CLEANUP // --
local MoonHubUI = CoreGui:FindFirstChild("MoonHubUI")
if MoonHubUI then MoonHubUI:Destroy() end

local OldVisuals = Workspace:FindFirstChild("MoonHubVisuals")
if OldVisuals then OldVisuals:Destroy() end

local VisualFolder = Instance.new("Folder")
VisualFolder.Name = "MoonHubVisuals"
VisualFolder.Parent = Workspace

LoadConfigsFromFile()

-- // UI CREATION // --
MoonHubUI = Instance.new("ScreenGui")
MoonHubUI.Name = "MoonHubUI"
MoonHubUI.ResetOnSpawn = false

if not pcall(function() MoonHubUI.Parent = CoreGui end) then
	MoonHubUI.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

-- // UTILITY FUNCTIONS // --
local function CreateGradient(parent, color1, color2, rotation)
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color1),
		ColorSequenceKeypoint.new(1, color2)
	})
	gradient.Rotation = rotation or 90
	gradient.Parent = parent
	return gradient
end

local function CreateShadow(parent)
	local shadow = Instance.new("ImageLabel")
	shadow.Name = "Shadow"
	shadow.BackgroundTransparency = 1
	shadow.Position = UDim2.new(0, -15, 0, -15)
	shadow.Size = UDim2.new(1, 30, 1, 30)
	shadow.ZIndex = parent.ZIndex - 1
	shadow.Image = "rbxassetid://5554236805"
	shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
	shadow.ImageTransparency = 0.5
	shadow.ScaleType = Enum.ScaleType.Slice
	shadow.SliceCenter = Rect.new(23, 23, 277, 277)
	shadow.Parent = parent
	return shadow
end

local function Ripple(button)
	local ripple = Instance.new("Frame")
	ripple.Name = "Ripple"
	ripple.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	ripple.BackgroundTransparency = 0.7
	ripple.BorderSizePixel = 0
	ripple.ZIndex = button.ZIndex + 1
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = ripple
	
	local mouse = UserInputService:GetMouseLocation()
	local relativePos = Vector2.new(mouse.X - button.AbsolutePosition.X, mouse.Y - button.AbsolutePosition.Y - 36)
	
	ripple.Position = UDim2.new(0, relativePos.X, 0, relativePos.Y)
	ripple.Size = UDim2.new(0, 0, 0, 0)
	ripple.AnchorPoint = Vector2.new(0.5, 0.5)
	ripple.Parent = button
	
	local size = math.max(button.AbsoluteSize.X, button.AbsoluteSize.Y) * 2
	
	TweenService:Create(ripple, TweenInfo.new(0.5, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, size, 0, size),
		BackgroundTransparency = 1
	}):Play()
	
	task.delay(0.5, function()
		ripple:Destroy()
	end)
end

-- // FLY SYSTEM // --
local function StartFly()
	local Char = LocalPlayer.Character
	if not Char then return end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	local Humanoid = Char:FindFirstChild("Humanoid")
	if not HRP or not Humanoid then return end
	
	IsFlying = true
	
	-- Create BodyGyro for rotation stabilization
	BodyGyro = Instance.new("BodyGyro")
	BodyGyro.MaxTorque = Vector3.new(math.huge, math.huge, math.huge)
	BodyGyro.P = 10000
	BodyGyro.D = 500
	BodyGyro.Parent = HRP
	
	-- Create BodyVelocity for movement
	BodyVelocity = Instance.new("BodyVelocity")
	BodyVelocity.MaxForce = Vector3.new(math.huge, math.huge, math.huge)
	BodyVelocity.Velocity = Vector3.new(0, 0, 0)
	BodyVelocity.Parent = HRP
	
	Humanoid.PlatformStand = true
end

local function StopFly()
	IsFlying = false
	
	if BodyGyro then
		BodyGyro:Destroy()
		BodyGyro = nil
	end
	
	if BodyVelocity then
		BodyVelocity:Destroy()
		BodyVelocity = nil
	end
	
	local Char = LocalPlayer.Character
	if Char then
		local Humanoid = Char:FindFirstChild("Humanoid")
		if Humanoid then
			Humanoid.PlatformStand = false
		end
	end
	
	if FlyConnection then
		FlyConnection:Disconnect()
		FlyConnection = nil
	end
end

local function FlyToPosition(targetPos, onArrival)
	local Char = LocalPlayer.Character
	if not Char then return end
	local HRP = Char:FindFirstChild("HumanoidRootPart")
	if not HRP then return end
	
	StartFly()
	
	local arrived = false
	
	FlyConnection = RunService.Heartbeat:Connect(function()
		if not IsFlying or not HRP or not HRP.Parent then
			StopFly()
			return
		end
		
		local currentPos = HRP.Position
		local direction = (targetPos - currentPos)
		local distance = direction.Magnitude
		
		if distance < 2 then
			arrived = true
			StopFly()
			if onArrival then
				onArrival()
			end
			return
		end
		
		local velocity = direction.Unit * math.min(Settings.FlySpeed, distance * 2)
		
		if BodyVelocity then
			BodyVelocity.Velocity = velocity
		end
		
		if BodyGyro then
			BodyGyro.CFrame = CFrame.lookAt(currentPos, targetPos)
		end
	end)
end

-- // AUTO FLY AND SET POSITIONS // --
local function AutoFlyAndSetPositions(configName, configData)
	local Char = LocalPlayer.Character
	if not Char or not Char:FindFirstChild("HumanoidRootPart") then
		return
	end
	
	local positions = {}
	if configData.pos1 then
		table.insert(positions, {index = 1, pos = Vector3.new(configData.pos1.X, configData.pos1.Y, configData.pos1.Z)})
	end
	if configData.pos2 then
		table.insert(positions, {index = 2, pos = Vector3.new(configData.pos2.X, configData.pos2.Y, configData.pos2.Z)})
	end
	
	if #positions == 0 then
		return
	end
	
	local currentIndex = 1
	
	local function FlyToNext()
		if currentIndex > #positions then
			-- All positions set!
			pcall(function()
				StarterGui:SetCore("SendNotification", {
					Title = "MoonHub",
					Text = "✓ All positions from '" .. configName .. "' set!",
					Duration = 3
				})
			end)
			UpdateVisuals()
			return
		end
		
		local posData = positions[currentIndex]
		
		pcall(function()
			StarterGui:SetCore("SendNotification", {
				Title = "MoonHub",
				Text = "🛫 Flying to Position " .. posData.index .. "...",
				Duration = 2
			})
		end)
		
		FlyToPosition(posData.pos, function()
			-- Arrived at position, save it
			SavedPositions[posData.index] = posData.pos
			
			-- Update button UI
			if ButtonRefs[posData.index] then
				ButtonRefs[posData.index].SubText.Text = "✓ Set from config"
				ButtonRefs[posData.index].SubText.TextColor3 = Color3.fromRGB(100, 200, 130)
				TweenService:Create(ButtonRefs[posData.index].Icon, TweenInfo.new(0.3), {
					BackgroundColor3 = Color3.fromRGB(50, 200, 100)
				}):Play()
				TweenService:Create(ButtonRefs[posData.index].Stroke, TweenInfo.new(0.3), {
					Color = Color3.fromRGB(50, 200, 100)
				}):Play()
			end
			
			UpdateVisuals()
			
			task.wait(0.5)
			
			currentIndex = currentIndex + 1
			FlyToNext()
		end)
	end
	
	FlyToNext()
end

-- // MAIN FRAME // --
local MainFrame = Instance.new("Frame")
MainFrame.Name = "MainFrame"
MainFrame.Size = UDim2.new(0, 320, 0, 300)
MainFrame.Position = UDim2.new(0.5, -160, 0.6, -150)
MainFrame.BackgroundColor3 = Color3.fromRGB(15, 10, 25)
MainFrame.BorderSizePixel = 0
MainFrame.ClipsDescendants = true
MainFrame.Parent = MoonHubUI
MainFrame.Active = true
MainFrame.Draggable = true

local MainCorner = Instance.new("UICorner")
MainCorner.Parent = MainFrame
MainCorner.CornerRadius = UDim.new(0, 12)

CreateShadow(MainFrame)

local MainStroke = Instance.new("UIStroke")
MainStroke.Parent = MainFrame
MainStroke.Color = Color3.fromRGB(100, 50, 150)
MainStroke.Thickness = 1.5
MainStroke.Transparency = 0.3

-- Glow Effect
local GlowFrame = Instance.new("Frame")
GlowFrame.Size = UDim2.new(1, 20, 0, 60)
GlowFrame.Position = UDim2.new(0, -10, 0, -30)
GlowFrame.BackgroundColor3 = Color3.fromRGB(138, 43, 226)
GlowFrame.BackgroundTransparency = 0.9
GlowFrame.BorderSizePixel = 0
GlowFrame.ZIndex = 0
GlowFrame.Parent = MainFrame

local GlowCorner = Instance.new("UICorner")
GlowCorner.CornerRadius = UDim.new(0, 30)
GlowCorner.Parent = GlowFrame

-- Top Bar
local TopBar = Instance.new("Frame")
TopBar.Size = UDim2.new(1, 0, 0, 45)
TopBar.Parent = MainFrame
TopBar.BackgroundColor3 = Color3.fromRGB(20, 12, 35)
TopBar.BorderSizePixel = 0

local TopBarCorner = Instance.new("UICorner")
TopBarCorner.Parent = TopBar
TopBarCorner.CornerRadius = UDim.new(0, 12)

CreateGradient(TopBar, Color3.fromRGB(30, 15, 50), Color3.fromRGB(15, 8, 25), 90)

-- Logo Icon
local LogoIcon = Instance.new("TextLabel")
LogoIcon.Size = UDim2.new(0, 32, 0, 32)
LogoIcon.Position = UDim2.new(0, 8, 0.5, -16)
LogoIcon.BackgroundColor3 = Color3.fromRGB(138, 43, 226)
LogoIcon.Text = "🌙"
LogoIcon.TextSize = 16
LogoIcon.Font = Enum.Font.GothamBold
LogoIcon.TextColor3 = Color3.new(1, 1, 1)
LogoIcon.Parent = TopBar

local LogoCorner = Instance.new("UICorner")
LogoCorner.CornerRadius = UDim.new(0, 8)
LogoCorner.Parent = LogoIcon

local TitleLabel = Instance.new("TextLabel")
TitleLabel.Size = UDim2.new(0, 100, 1, 0)
TitleLabel.Position = UDim2.new(0, 48, 0, 0)
TitleLabel.BackgroundTransparency = 1
TitleLabel.Text = "MoonHub"
TitleLabel.Font = Enum.Font.GothamBlack
TitleLabel.TextSize = 16
TitleLabel.TextColor3 = Color3.fromRGB(200, 180, 255)
TitleLabel.TextXAlignment = Enum.TextXAlignment.Left
TitleLabel.Parent = TopBar

-- Tab Buttons
local TabsFrame = Instance.new("Frame")
TabsFrame.Size = UDim2.new(0, 120, 0, 28)
TabsFrame.Position = UDim2.new(1, -180, 0.5, -14)
TabsFrame.BackgroundColor3 = Color3.fromRGB(25, 15, 40)
TabsFrame.Parent = TopBar

local TabsCorner = Instance.new("UICorner")
TabsCorner.CornerRadius = UDim.new(0, 8)
TabsCorner.Parent = TabsFrame

local TabsLayout = Instance.new("UIListLayout")
TabsLayout.FillDirection = Enum.FillDirection.Horizontal
TabsLayout.Parent = TabsFrame

local function CreateTabButton(name, icon, tabId)
	local btn = Instance.new("TextButton")
	btn.Name = tabId
	btn.Size = UDim2.new(0, 40, 1, 0)
	btn.BackgroundColor3 = tabId == "main" and Color3.fromRGB(138, 43, 226) or Color3.fromRGB(35, 20, 55)
	btn.BackgroundTransparency = tabId == "main" and 0 or 0.5
	btn.Text = icon
	btn.TextSize = 14
	btn.Font = Enum.Font.GothamBold
	btn.TextColor3 = Color3.fromRGB(200, 180, 255)
	btn.AutoButtonColor = false
	btn.Parent = TabsFrame
	
	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = btn
	
	return btn
end

local MainTabBtn = CreateTabButton("Main", "🏠", "main")
local ConfigsTabBtn = CreateTabButton("Configs", "💾", "configs")
local SettingsTabBtn = CreateTabButton("Settings", "⚙", "settings")

-- Close Button
local CloseBtn = Instance.new("TextButton")
CloseBtn.Size = UDim2.new(0, 28, 0, 28)
CloseBtn.Position = UDim2.new(1, -36, 0.5, -14)
CloseBtn.BackgroundColor3 = Color3.fromRGB(80, 30, 50)
CloseBtn.Text = "✕"
CloseBtn.TextSize = 12
CloseBtn.Font = Enum.Font.GothamBold
CloseBtn.TextColor3 = Color3.fromRGB(255, 150, 150)
CloseBtn.AutoButtonColor = false
CloseBtn.Parent = TopBar

local CloseBtnCorner = Instance.new("UICorner")
CloseBtnCorner.CornerRadius = UDim.new(0, 6)
CloseBtnCorner.Parent = CloseBtn

-- // CONTENT PAGES // --

-- Main Page
local MainPage = Instance.new("Frame")
MainPage.Name = "MainPage"
MainPage.Size = UDim2.new(1, -24, 1, -57)
MainPage.Position = UDim2.new(0, 12, 0, 51)
MainPage.BackgroundTransparency = 1
MainPage.Visible = true
MainPage.Parent = MainFrame

-- Status Label
local StatusLabel = Instance.new("TextLabel")
StatusLabel.Size = UDim2.new(1, 0, 0, 20)
StatusLabel.BackgroundTransparency = 1
StatusLabel.Text = "⏳ Waiting for positions..."
StatusLabel.Font = Enum.Font.Gotham
StatusLabel.TextSize = 11
StatusLabel.TextColor3 = Color3.fromRGB(120, 100, 150)
StatusLabel.TextXAlignment = Enum.TextXAlignment.Left
StatusLabel.Parent = MainPage

-- Ghost Status
local GhostStatusLabel = Instance.new("TextLabel")
GhostStatusLabel.Size = UDim2.new(1, 0, 0, 16)
GhostStatusLabel.Position = UDim2.new(0, 0, 0, 18)
GhostStatusLabel.BackgroundTransparency = 1
GhostStatusLabel.Text = ""
GhostStatusLabel.Font = Enum.Font.Gotham
GhostStatusLabel.TextSize = 10
GhostStatusLabel.TextColor3 = Color3.fromRGB(100, 100, 200)
GhostStatusLabel.TextXAlignment = Enum.TextXAlignment.Left
GhostStatusLabel.Parent = MainPage

-- Position Buttons Container
local ButtonsFrame = Instance.new("Frame")
ButtonsFrame.Size = UDim2.new(1, 0, 0, 55)
ButtonsFrame.Position = UDim2.new(0, 0, 0, 40)
ButtonsFrame.BackgroundTransparency = 1
ButtonsFrame.Parent = MainPage

local ButtonsLayout = Instance.new("UIListLayout")
ButtonsLayout.FillDirection = Enum.FillDirection.Horizontal
ButtonsLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
ButtonsLayout.Padding = UDim.new(0, 12)
ButtonsLayout.Parent = ButtonsFrame

-- Create Position Buttons
for i = 1, 2 do
	local Btn = Instance.new("TextButton")
	Btn.Name = "PosButton" .. i
	Btn.Size = UDim2.new(0, 135, 0, 50)
	Btn.BackgroundColor3 = Color3.fromRGB(30, 20, 45)
	Btn.Text = ""
	Btn.AutoButtonColor = false
	Btn.ClipsDescendants = true
	Btn.Parent = ButtonsFrame
	
	local BtnCorner = Instance.new("UICorner")
	BtnCorner.CornerRadius = UDim.new(0, 10)
	BtnCorner.Parent = Btn
	
	local BtnStroke = Instance.new("UIStroke")
	BtnStroke.Parent = Btn
	BtnStroke.Color = Color3.fromRGB(80, 50, 120)
	BtnStroke.Thickness = 1.5
	BtnStroke.Transparency = 0.5
	
	CreateGradient(Btn, Color3.fromRGB(35, 22, 55), Color3.fromRGB(25, 15, 40), 90)
	
	local BtnIcon = Instance.new("TextLabel")
	BtnIcon.Size = UDim2.new(0, 28, 0, 28)
	BtnIcon.Position = UDim2.new(0, 10, 0.5, -14)
	BtnIcon.BackgroundColor3 = Color3.fromRGB(138, 43, 226)
	BtnIcon.BackgroundTransparency = 0.3
	BtnIcon.Text = tostring(i)
	BtnIcon.TextSize = 13
	BtnIcon.Font = Enum.Font.GothamBlack
	BtnIcon.TextColor3 = Color3.new(1, 1, 1)
	BtnIcon.Parent = Btn
	
	local IconCorner = Instance.new("UICorner")
	IconCorner.CornerRadius = UDim.new(0, 6)
	IconCorner.Parent = BtnIcon
	
	local BtnText = Instance.new("TextLabel")
	BtnText.Name = "BtnText"
	BtnText.Size = UDim2.new(1, -48, 0, 16)
	BtnText.Position = UDim2.new(0, 44, 0, 8)
	BtnText.BackgroundTransparency = 1
	BtnText.Text = "Position " .. i
	BtnText.TextSize = 11
	BtnText.Font = Enum.Font.GothamBold
	BtnText.TextColor3 = Color3.fromRGB(200, 180, 230)
	BtnText.TextXAlignment = Enum.TextXAlignment.Left
	BtnText.Parent = Btn
	
	local BtnSubText = Instance.new("TextLabel")
	BtnSubText.Name = "BtnSubText"
	BtnSubText.Size = UDim2.new(1, -48, 0, 14)
	BtnSubText.Position = UDim2.new(0, 44, 0, 26)
	BtnSubText.BackgroundTransparency = 1
	BtnSubText.Text = "Click to save"
	BtnSubText.TextSize = 9
	BtnSubText.Font = Enum.Font.Gotham
	BtnSubText.TextColor3 = Color3.fromRGB(120, 100, 150)
	BtnSubText.TextXAlignment = Enum.TextXAlignment.Left
	BtnSubText.Parent = Btn
	
	ButtonRefs[i] = {Button = Btn, Stroke = BtnStroke, Text = BtnText, SubText = BtnSubText, Icon = BtnIcon}
	
	Btn.MouseEnter:Connect(function()
		TweenService:Create(Btn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(45, 30, 65)}):Play()
		TweenService:Create(BtnStroke, TweenInfo.new(0.2), {Color = Color3.fromRGB(138, 80, 200)}):Play()
	end)
	
	Btn.MouseLeave:Connect(function()
		TweenService:Create(Btn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(30, 20, 45)}):Play()
		TweenService:Create(BtnStroke, TweenInfo.new(0.2), {Color = Color3.fromRGB(80, 50, 120)}):Play()
	end)
	
	Btn.MouseButton1Click:Connect(function()
		Ripple(Btn)
		if LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart") then
			SavedPositions[i] = LocalPlayer.Character.HumanoidRootPart.Position
			
			TweenService:Create(BtnIcon, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(50, 200, 100)}):Play()
			TweenService:Create(BtnStroke, TweenInfo.new(0.2), {Color = Color3.fromRGB(50, 200, 100)}):Play()
			BtnSubText.Text = "✓ Saved!"
			BtnSubText.TextColor3 = Color3.fromRGB(100, 200, 130)
			
			UpdateVisuals()
			
			task.wait(1)
			TweenService:Create(BtnIcon, TweenInfo.new(0.3), {BackgroundColor3 = Color3.fromRGB(100, 60, 180)}):Play()
			TweenService:Create(BtnStroke, TweenInfo.new(0.3), {Color = Color3.fromRGB(100, 60, 180)}):Play()
			BtnSubText.TextColor3 = Color3.fromRGB(120, 100, 150)
		end
	end)
end

-- Stop Fly Button (Emergency)
local StopFlyBtn = Instance.new("TextButton")
StopFlyBtn.Size = UDim2.new(1, 0, 0, 30)
StopFlyBtn.Position = UDim2.new(0, 0, 0, 100)
StopFlyBtn.BackgroundColor3 = Color3.fromRGB(100, 40, 50)
StopFlyBtn.Text = ""
StopFlyBtn.AutoButtonColor = false
StopFlyBtn.ClipsDescendants = true
StopFlyBtn.Visible = false
StopFlyBtn.Parent = MainPage

local StopFlyCorner = Instance.new("UICorner")
StopFlyCorner.CornerRadius = UDim.new(0, 8)
StopFlyCorner.Parent = StopFlyBtn

local StopFlyText = Instance.new("TextLabel")
StopFlyText.Size = UDim2.new(1, 0, 1, 0)
StopFlyText.BackgroundTransparency = 1
StopFlyText.Text = "🛑 STOP FLYING"
StopFlyText.TextSize = 11
StopFlyText.Font = Enum.Font.GothamBold
StopFlyText.TextColor3 = Color3.fromRGB(255, 180, 180)
StopFlyText.Parent = StopFlyBtn

StopFlyBtn.MouseButton1Click:Connect(function()
	Ripple(StopFlyBtn)
	StopFly()
	StopFlyBtn.Visible = false
	StatusLabel.Text = "🛑 Flight stopped"
	StatusLabel.TextColor3 = Color3.fromRGB(200, 100, 100)
end)

-- Start Button
local StartBtn = Instance.new("TextButton")
StartBtn.Size = UDim2.new(1, 0, 0, 42)
StartBtn.Position = UDim2.new(0, 0, 0, 138)
StartBtn.BackgroundColor3 = Color3.fromRGB(100, 50, 180)
StartBtn.Text = ""
StartBtn.AutoButtonColor = false
StartBtn.ClipsDescendants = true
StartBtn.Parent = MainPage

local StartBtnCorner = Instance.new("UICorner")
StartBtnCorner.CornerRadius = UDim.new(0, 10)
StartBtnCorner.Parent = StartBtn

CreateGradient(StartBtn, Color3.fromRGB(138, 60, 220), Color3.fromRGB(80, 30, 150), 45)

local StartBtnText = Instance.new("TextLabel")
StartBtnText.Size = UDim2.new(1, 0, 1, 0)
StartBtnText.BackgroundTransparency = 1
StartBtnText.Text = "🚀  START SEQUENCE"
StartBtnText.TextSize = 14
StartBtnText.Font = Enum.Font.GothamBlack
StartBtnText.TextColor3 = Color3.new(1, 1, 1)
StartBtnText.Parent = StartBtn

StartBtn.MouseEnter:Connect(function()
	TweenService:Create(StartBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(130, 70, 210)}):Play()
end)

StartBtn.MouseLeave:Connect(function()
	TweenService:Create(StartBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(100, 50, 180)}):Play()
end)

-- Clear Positions Button
local ClearPosBtn = Instance.new("TextButton")
ClearPosBtn.Size = UDim2.new(1, 0, 0, 30)
ClearPosBtn.Position = UDim2.new(0, 0, 0, 188)
ClearPosBtn.BackgroundColor3 = Color3.fromRGB(70, 35, 50)
ClearPosBtn.Text = "🗑 Clear Positions"
ClearPosBtn.TextSize = 10
ClearPosBtn.Font = Enum.Font.GothamMedium
ClearPosBtn.TextColor3 = Color3.fromRGB(220, 160, 180)
ClearPosBtn.AutoButtonColor = false
ClearPosBtn.Parent = MainPage

local ClearPosCorner = Instance.new("UICorner")
ClearPosCorner.CornerRadius = UDim.new(0, 6)
ClearPosCorner.Parent = ClearPosBtn

ClearPosBtn.MouseButton1Click:Connect(function()
	Ripple(ClearPosBtn)
	SavedPositions = {[1] = nil, [2] = nil}
	for i = 1, 2 do
		ButtonRefs[i].SubText.Text = "Click to save"
		ButtonRefs[i].SubText.TextColor3 = Color3.fromRGB(120, 100, 150)
		TweenService:Create(ButtonRefs[i].Icon, TweenInfo.new(0.3), {BackgroundColor3 = Color3.fromRGB(138, 43, 226)}):Play()
		TweenService:Create(ButtonRefs[i].Stroke, TweenInfo.new(0.3), {Color = Color3.fromRGB(80, 50, 120)}):Play()
	end
	UpdateVisuals()
end)

-- // CONFIGS PAGE // --
local ConfigsPage = Instance.new("Frame")
ConfigsPage.Name = "ConfigsPage"
ConfigsPage.Size = UDim2.new(1, -24, 1, -57)
ConfigsPage.Position = UDim2.new(0, 12, 0, 51)
ConfigsPage.BackgroundTransparency = 1
ConfigsPage.Visible = false
ConfigsPage.Parent = MainFrame

-- Config Name Input
local ConfigNameFrame = Instance.new("Frame")
ConfigNameFrame.Size = UDim2.new(1, 0, 0, 40)
ConfigNameFrame.BackgroundTransparency = 1
ConfigNameFrame.Parent = ConfigsPage

local ConfigNameLabel = Instance.new("TextLabel")
ConfigNameLabel.Size = UDim2.new(0, 80, 1, 0)
ConfigNameLabel.BackgroundTransparency = 1
ConfigNameLabel.Text = "Name:"
ConfigNameLabel.TextSize = 11
ConfigNameLabel.Font = Enum.Font.GothamMedium
ConfigNameLabel.TextColor3 = Color3.fromRGB(150, 130, 180)
ConfigNameLabel.TextXAlignment = Enum.TextXAlignment.Left
ConfigNameLabel.Parent = ConfigNameFrame

local ConfigNameInput = Instance.new("TextBox")
ConfigNameInput.Size = UDim2.new(1, -90, 0, 32)
ConfigNameInput.Position = UDim2.new(0, 60, 0, 4)
ConfigNameInput.BackgroundColor3 = Color3.fromRGB(25, 18, 40)
ConfigNameInput.Text = ""
ConfigNameInput.PlaceholderText = "Enter config name..."
ConfigNameInput.PlaceholderColor3 = Color3.fromRGB(80, 70, 100)
ConfigNameInput.TextSize = 11
ConfigNameInput.Font = Enum.Font.Gotham
ConfigNameInput.TextColor3 = Color3.fromRGB(200, 180, 230)
ConfigNameInput.ClearTextOnFocus = false
ConfigNameInput.Parent = ConfigNameFrame

local ConfigInputCorner = Instance.new("UICorner")
ConfigInputCorner.CornerRadius = UDim.new(0, 8)
ConfigInputCorner.Parent = ConfigNameInput

local ConfigInputStroke = Instance.new("UIStroke")
ConfigInputStroke.Parent = ConfigNameInput
ConfigInputStroke.Color = Color3.fromRGB(80, 50, 120)
ConfigInputStroke.Thickness = 1

-- Save Config Button
local SaveConfigBtn = Instance.new("TextButton")
SaveConfigBtn.Size = UDim2.new(1, 0, 0, 35)
SaveConfigBtn.Position = UDim2.new(0, 0, 0, 48)
SaveConfigBtn.BackgroundColor3 = Color3.fromRGB(40, 80, 60)
SaveConfigBtn.Text = ""
SaveConfigBtn.AutoButtonColor = false
SaveConfigBtn.ClipsDescendants = true
SaveConfigBtn.Parent = ConfigsPage

local SaveConfigCorner = Instance.new("UICorner")
SaveConfigCorner.CornerRadius = UDim.new(0, 8)
SaveConfigCorner.Parent = SaveConfigBtn

CreateGradient(SaveConfigBtn, Color3.fromRGB(50, 120, 80), Color3.fromRGB(30, 70, 50), 45)

local SaveConfigText = Instance.new("TextLabel")
SaveConfigText.Size = UDim2.new(1, 0, 1, 0)
SaveConfigText.BackgroundTransparency = 1
SaveConfigText.Text = "💾  Save Current Positions as Config"
SaveConfigText.TextSize = 11
SaveConfigText.Font = Enum.Font.GothamBold
SaveConfigText.TextColor3 = Color3.fromRGB(180, 255, 200)
SaveConfigText.Parent = SaveConfigBtn

SaveConfigBtn.MouseEnter:Connect(function()
	TweenService:Create(SaveConfigBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(50, 100, 70)}):Play()
end)

SaveConfigBtn.MouseLeave:Connect(function()
	TweenService:Create(SaveConfigBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(40, 80, 60)}):Play()
end)

-- Configs List Title
local ConfigsListTitle = Instance.new("TextLabel")
ConfigsListTitle.Size = UDim2.new(1, 0, 0, 20)
ConfigsListTitle.Position = UDim2.new(0, 0, 0, 90)
ConfigsListTitle.BackgroundTransparency = 1
ConfigsListTitle.Text = "📂 Saved Configs (🛫 = Auto Fly & Set)"
ConfigsListTitle.TextSize = 11
ConfigsListTitle.Font = Enum.Font.GothamBold
ConfigsListTitle.TextColor3 = Color3.fromRGB(180, 160, 220)
ConfigsListTitle.TextXAlignment = Enum.TextXAlignment.Left
ConfigsListTitle.Parent = ConfigsPage

-- Configs Scroll Frame
local ConfigsScroll = Instance.new("ScrollingFrame")
ConfigsScroll.Size = UDim2.new(1, 0, 0, 120)
ConfigsScroll.Position = UDim2.new(0, 0, 0, 112)
ConfigsScroll.BackgroundColor3 = Color3.fromRGB(20, 15, 30)
ConfigsScroll.BorderSizePixel = 0
ConfigsScroll.ScrollBarThickness = 4
ConfigsScroll.ScrollBarImageColor3 = Color3.fromRGB(138, 43, 226)
ConfigsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
ConfigsScroll.Parent = ConfigsPage

local ConfigsScrollCorner = Instance.new("UICorner")
ConfigsScrollCorner.CornerRadius = UDim.new(0, 8)
ConfigsScrollCorner.Parent = ConfigsScroll

local ConfigsListLayout = Instance.new("UIListLayout")
ConfigsListLayout.Padding = UDim.new(0, 6)
ConfigsListLayout.Parent = ConfigsScroll

local ConfigsPadding = Instance.new("UIPadding")
ConfigsPadding.PaddingTop = UDim.new(0, 6)
ConfigsPadding.PaddingBottom = UDim.new(0, 6)
ConfigsPadding.PaddingLeft = UDim.new(0, 6)
ConfigsPadding.PaddingRight = UDim.new(0, 6)
ConfigsPadding.Parent = ConfigsScroll

local function RefreshConfigsList()
	for _, child in pairs(ConfigsScroll:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	
	local totalHeight = 0
	for name, data in pairs(SavedConfigs) do
		local ConfigItem = Instance.new("Frame")
		ConfigItem.Size = UDim2.new(1, -12, 0, 50)
		ConfigItem.BackgroundColor3 = Color3.fromRGB(30, 22, 48)
		ConfigItem.Parent = ConfigsScroll
		
		local ItemCorner = Instance.new("UICorner")
		ItemCorner.CornerRadius = UDim.new(0, 8)
		ItemCorner.Parent = ConfigItem
		
		local ItemStroke = Instance.new("UIStroke")
		ItemStroke.Parent = ConfigItem
		ItemStroke.Color = Color3.fromRGB(60, 40, 90)
		ItemStroke.Thickness = 1
		
		local ConfigIcon = Instance.new("TextLabel")
		ConfigIcon.Size = UDim2.new(0, 32, 0, 32)
		ConfigIcon.Position = UDim2.new(0, 8, 0.5, -16)
		ConfigIcon.BackgroundColor3 = Color3.fromRGB(80, 50, 130)
		ConfigIcon.Text = "📍"
		ConfigIcon.TextSize = 14
		ConfigIcon.Parent = ConfigItem
		
		local ConfigIconCorner = Instance.new("UICorner")
		ConfigIconCorner.CornerRadius = UDim.new(0, 6)
		ConfigIconCorner.Parent = ConfigIcon
		
		local ConfigName = Instance.new("TextLabel")
		ConfigName.Size = UDim2.new(1, -140, 0, 18)
		ConfigName.Position = UDim2.new(0, 48, 0, 6)
		ConfigName.BackgroundTransparency = 1
		ConfigName.Text = name
		ConfigName.TextSize = 11
		ConfigName.Font = Enum.Font.GothamBold
		ConfigName.TextColor3 = Color3.fromRGB(200, 180, 240)
		ConfigName.TextXAlignment = Enum.TextXAlignment.Left
		ConfigName.TextTruncate = Enum.TextTruncate.AtEnd
		ConfigName.Parent = ConfigItem
		
		local posCount = 0
		if data.pos1 then posCount = posCount + 1 end
		if data.pos2 then posCount = posCount + 1 end
		
		local ConfigInfo = Instance.new("TextLabel")
		ConfigInfo.Size = UDim2.new(1, -140, 0, 14)
		ConfigInfo.Position = UDim2.new(0, 48, 0, 26)
		ConfigInfo.BackgroundTransparency = 1
		ConfigInfo.Text = posCount .. " position(s) saved"
		ConfigInfo.TextSize = 9
		ConfigInfo.Font = Enum.Font.Gotham
		ConfigInfo.TextColor3 = Color3.fromRGB(120, 100, 150)
		ConfigInfo.TextXAlignment = Enum.TextXAlignment.Left
		ConfigInfo.Parent = ConfigItem
		
		-- Auto Fly & Set Button (NEW!)
		local AutoFlyBtn = Instance.new("TextButton")
		AutoFlyBtn.Size = UDim2.new(0, 28, 0, 28)
		AutoFlyBtn.Position = UDim2.new(1, -102, 0.5, -14)
		AutoFlyBtn.BackgroundColor3 = Color3.fromRGB(80, 120, 80)
		AutoFlyBtn.Text = "🛫"
		AutoFlyBtn.TextSize = 12
		AutoFlyBtn.AutoButtonColor = false
		AutoFlyBtn.Parent = ConfigItem
		
		local AutoFlyBtnCorner = Instance.new("UICorner")
		AutoFlyBtnCorner.CornerRadius = UDim.new(0, 6)
		AutoFlyBtnCorner.Parent = AutoFlyBtn
		
		AutoFlyBtn.MouseEnter:Connect(function()
			TweenService:Create(AutoFlyBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(100, 150, 100)}):Play()
		end)
		
		AutoFlyBtn.MouseLeave:Connect(function()
			TweenService:Create(AutoFlyBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(80, 120, 80)}):Play()
		end)
		
		AutoFlyBtn.MouseButton1Click:Connect(function()
			Ripple(AutoFlyBtn)
			
			-- Switch to main page and show stop button
			MainPage.Visible = true
			ConfigsPage.Visible = false
			SettingsPage.Visible = false
			CurrentTab = "main"
			UpdateTabButtons()
			
			StopFlyBtn.Visible = true
			StatusLabel.Text = "🛫 Auto-flying to positions from: " .. name
			StatusLabel.TextColor3 = Color3.fromRGB(100, 200, 150)
			
			-- Start auto fly
			AutoFlyAndSetPositions(name, data)
		end)
		
		-- Instant Load Button (ghost)
		local LoadBtn = Instance.new("TextButton")
		LoadBtn.Size = UDim2.new(0, 28, 0, 28)
		LoadBtn.Position = UDim2.new(1, -70, 0.5, -14)
		LoadBtn.BackgroundColor3 = Color3.fromRGB(60, 80, 120)
		LoadBtn.Text = "👻"
		LoadBtn.TextSize = 12
		LoadBtn.AutoButtonColor = false
		LoadBtn.Parent = ConfigItem
		
		local LoadBtnCorner = Instance.new("UICorner")
		LoadBtnCorner.CornerRadius = UDim.new(0, 6)
		LoadBtnCorner.Parent = LoadBtn
		
		LoadBtn.MouseButton1Click:Connect(function()
			Ripple(LoadBtn)
			-- Instant load (teleport)
			if data.pos1 then
				SavedPositions[1] = Vector3.new(data.pos1.X, data.pos1.Y, data.pos1.Z)
			end
			if data.pos2 then
				SavedPositions[2] = Vector3.new(data.pos2.X, data.pos2.Y, data.pos2.Z)
			end
			
			for i = 1, 2 do
				if SavedPositions[i] then
					ButtonRefs[i].SubText.Text = "✓ From config"
					ButtonRefs[i].SubText.TextColor3 = Color3.fromRGB(100, 150, 255)
				end
			end
			
			UpdateVisuals()
			
			MainPage.Visible = true
			ConfigsPage.Visible = false
			SettingsPage.Visible = false
			CurrentTab = "main"
			UpdateTabButtons()
			
			StatusLabel.Text = "✓ Loaded: " .. name
			StatusLabel.TextColor3 = Color3.fromRGB(100, 150, 255)
		end)
		
		-- Delete Button
		local DeleteBtn = Instance.new("TextButton")
		DeleteBtn.Size = UDim2.new(0, 28, 0, 28)
		DeleteBtn.Position = UDim2.new(1, -36, 0.5, -14)
		DeleteBtn.BackgroundColor3 = Color3.fromRGB(100, 40, 50)
		DeleteBtn.Text = "🗑"
		DeleteBtn.TextSize = 12
		DeleteBtn.AutoButtonColor = false
		DeleteBtn.Parent = ConfigItem
		
		local DeleteBtnCorner = Instance.new("UICorner")
		DeleteBtnCorner.CornerRadius = UDim.new(0, 6)
		DeleteBtnCorner.Parent = DeleteBtn
		
		DeleteBtn.MouseButton1Click:Connect(function()
			SavedConfigs[name] = nil
			SaveConfigsToFile()
			RefreshConfigsList()
		end)
		
		totalHeight = totalHeight + 56
	end
	
	ConfigsScroll.CanvasSize = UDim2.new(0, 0, 0, totalHeight)
end

SaveConfigBtn.MouseButton1Click:Connect(function()
	Ripple(SaveConfigBtn)
	
	local configName = ConfigNameInput.Text
	if configName == "" then
		configName = "Config_" .. os.time()
	end
	
	local hasPositions = SavedPositions[1] or SavedPositions[2]
	if not hasPositions then
		SaveConfigText.Text = "❌ No positions to save!"
		task.wait(1.5)
		SaveConfigText.Text = "💾  Save Current Positions as Config"
		return
	end
	
	SavedConfigs[configName] = {
		pos1 = SavedPositions[1] and {X = SavedPositions[1].X, Y = SavedPositions[1].Y, Z = SavedPositions[1].Z} or nil,
		pos2 = SavedPositions[2] and {X = SavedPositions[2].X, Y = SavedPositions[2].Y, Z = SavedPositions[2].Z} or nil
	}
	
	SaveConfigsToFile()
	RefreshConfigsList()
	
	ConfigNameInput.Text = ""
	SaveConfigText.Text = "✓ Saved as: " .. configName
	task.wait(1.5)
	SaveConfigText.Text = "💾  Save Current Positions as Config"
end)

-- // SETTINGS PAGE // --
local SettingsPage = Instance.new("Frame")
SettingsPage.Name = "SettingsPage"
SettingsPage.Size = UDim2.new(1, -24, 1, -57)
SettingsPage.Position = UDim2.new(0, 12, 0, 51)
SettingsPage.BackgroundTransparency = 1
SettingsPage.Visible = false
SettingsPage.Parent = MainFrame

-- Function to create slider
local function CreateSlider(parent, yPos, label, min, max, default, callback)
	local SliderFrame = Instance.new("Frame")
	SliderFrame.Size = UDim2.new(1, 0, 0, 50)
	SliderFrame.Position = UDim2.new(0, 0, 0, yPos)
	SliderFrame.BackgroundTransparency = 1
	SliderFrame.Parent = parent
	
	local SliderLabel = Instance.new("TextLabel")
	SliderLabel.Size = UDim2.new(0.6, 0, 0, 18)
	SliderLabel.BackgroundTransparency = 1
	SliderLabel.Text = label
	SliderLabel.TextSize = 11
	SliderLabel.Font = Enum.Font.GothamMedium
	SliderLabel.TextColor3 = Color3.fromRGB(150, 130, 180)
	SliderLabel.TextXAlignment = Enum.TextXAlignment.Left
	SliderLabel.Parent = SliderFrame
	
	local ValueLabel = Instance.new("TextLabel")
	ValueLabel.Size = UDim2.new(0, 50, 0, 18)
	ValueLabel.Position = UDim2.new(1, -50, 0, 0)
	ValueLabel.BackgroundTransparency = 1
	ValueLabel.Text = tostring(default)
	ValueLabel.TextSize = 11
	ValueLabel.Font = Enum.Font.GothamBold
	ValueLabel.TextColor3 = Color3.fromRGB(180, 150, 220)
	ValueLabel.TextXAlignment = Enum.TextXAlignment.Right
	ValueLabel.Parent = SliderFrame
	
	local SliderBG = Instance.new("Frame")
	SliderBG.Size = UDim2.new(1, 0, 0, 10)
	SliderBG.Position = UDim2.new(0, 0, 0, 26)
	SliderBG.BackgroundColor3 = Color3.fromRGB(35, 25, 50)
	SliderBG.Parent = SliderFrame
	
	local SliderBGCorner = Instance.new("UICorner")
	SliderBGCorner.CornerRadius = UDim.new(1, 0)
	SliderBGCorner.Parent = SliderBG
	
	local SliderFill = Instance.new("Frame")
	SliderFill.Size = UDim2.new((default - min) / (max - min), 0, 1, 0)
	SliderFill.BackgroundColor3 = Color3.fromRGB(138, 43, 226)
	SliderFill.Parent = SliderBG
	
	local SliderFillCorner = Instance.new("UICorner")
	SliderFillCorner.CornerRadius = UDim.new(1, 0)
	SliderFillCorner.Parent = SliderFill
	
	local SliderKnob = Instance.new("Frame")
	SliderKnob.Size = UDim2.new(0, 18, 0, 18)
	SliderKnob.Position = UDim2.new((default - min) / (max - min), -9, 0.5, -9)
	SliderKnob.BackgroundColor3 = Color3.fromRGB(200, 150, 255)
	SliderKnob.Parent = SliderBG
	
	local SliderKnobCorner = Instance.new("UICorner")
	SliderKnobCorner.CornerRadius = UDim.new(1, 0)
	SliderKnobCorner.Parent = SliderKnob
	
	local KnobStroke = Instance.new("UIStroke")
	KnobStroke.Parent = SliderKnob
	KnobStroke.Color = Color3.fromRGB(100, 50, 150)
	KnobStroke.Thickness = 2
	
	local dragging = false
	
	SliderKnob.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
		end
	end)
	
	SliderKnob.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = false
		end
	end)
	
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local relativeX = math.clamp((input.Position.X - SliderBG.AbsolutePosition.X) / SliderBG.AbsoluteSize.X, 0, 1)
			local value = min + (max - min) * relativeX
			value = math.floor(value * 100) / 100
			
			SliderFill.Size = UDim2.new(relativeX, 0, 1, 0)
			SliderKnob.Position = UDim2.new(relativeX, -9, 0.5, -9)
			ValueLabel.Text = tostring(value)
			
			if callback then callback(value) end
		end
	end)
	
	SliderBG.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local relativeX = math.clamp((input.Position.X - SliderBG.AbsolutePosition.X) / SliderBG.AbsoluteSize.X, 0, 1)
			local value = min + (max - min) * relativeX
			value = math.floor(value * 100) / 100
			
			TweenService:Create(SliderFill, TweenInfo.new(0.1), {Size = UDim2.new(relativeX, 0, 1, 0)}):Play()
			TweenService:Create(SliderKnob, TweenInfo.new(0.1), {Position = UDim2.new(relativeX, -9, 0.5, -9)}):Play()
			ValueLabel.Text = tostring(value)
			
			if callback then callback(value) end
		end
	end)
	
	return SliderFrame
end

-- Settings Title
local SettingsTitle = Instance.new("TextLabel")
SettingsTitle.Size = UDim2.new(1, 0, 0, 20)
SettingsTitle.BackgroundTransparency = 1
SettingsTitle.Text = "⚙ Visual & Flight Settings"
SettingsTitle.TextSize = 12
SettingsTitle.Font = Enum.Font.GothamBold
SettingsTitle.TextColor3 = Color3.fromRGB(180, 160, 220)
SettingsTitle.TextXAlignment = Enum.TextXAlignment.Left
SettingsTitle.Parent = SettingsPage

-- Line Thickness Slider
CreateSlider(SettingsPage, 25, "Line Thickness", 0.2, 3, Settings.LineThickness, function(value)
	Settings.LineThickness = value
	UpdateVisuals()
end)

-- Point Size Slider
CreateSlider(SettingsPage, 80, "Point Size", 0.5, 4, Settings.PointSize, function(value)
	Settings.PointSize = value
	UpdateVisuals()
end)

-- Fly Speed Slider
CreateSlider(SettingsPage, 135, "Fly Speed", 10, 150, Settings.FlySpeed, function(value)
	Settings.FlySpeed = value
end)

-- Teleport Delay Slider
CreateSlider(SettingsPage, 190, "Teleport Delay (sec)", 0.1, 3, Settings.TeleportDelay, function(value)
	Settings.TeleportDelay = value
end)

-- // TAB SWITCHING // --
local function UpdateTabButtons()
	local tabs = {
		{btn = MainTabBtn, id = "main"},
		{btn = ConfigsTabBtn, id = "configs"},
		{btn = SettingsTabBtn, id = "settings"}
	}
	
	for _, tab in ipairs(tabs) do
		if tab.id == CurrentTab then
			TweenService:Create(tab.btn, TweenInfo.new(0.2), {
				BackgroundColor3 = Color3.fromRGB(138, 43, 226),
				BackgroundTransparency = 0
			}):Play()
		else
			TweenService:Create(tab.btn, TweenInfo.new(0.2), {
				BackgroundColor3 = Color3.fromRGB(35, 20, 55),
				BackgroundTransparency = 0.5
			}):Play()
		end
	end
end

MainTabBtn.MouseButton1Click:Connect(function()
	CurrentTab = "main"
	MainPage.Visible = true
	ConfigsPage.Visible = false
	SettingsPage.Visible = false
	UpdateTabButtons()
end)

ConfigsTabBtn.MouseButton1Click:Connect(function()
	CurrentTab = "configs"
	MainPage.Visible = false
	ConfigsPage.Visible = true
	SettingsPage.Visible = false
	UpdateTabButtons()
	RefreshConfigsList()
end)

SettingsTabBtn.MouseButton1Click:Connect(function()
	CurrentTab = "settings"
	MainPage.Visible = false
	ConfigsPage.Visible = false
	SettingsPage.Visible = true
	UpdateTabButtons()
end)

CloseBtn.MouseButton1Click:Connect(function()
	StopFly()
	MoonHubUI:Destroy()
	if VisualFolder then VisualFolder:Destroy() end
end)

-- // VISUAL FUNCTIONS // --
function UpdateVisuals()
	VisualFolder:ClearAllChildren()
	local validPoints = {}
	
	-- Create Real Points
	for i = 1, 2 do
		if SavedPositions[i] then
			local Point = Instance.new("Part")
			Point.Name = "Point_" .. i
			Point.Anchored = true
			Point.CanCollide = false
			Point.CastShadow = false
			Point.Shape = Enum.PartType.Ball
			Point.Material = Enum.Material.Neon
			Point.Color = Settings.PointColor
			Point.Size = Vector3.new(Settings.PointSize, Settings.PointSize, Settings.PointSize)
			Point.Position = SavedPositions[i]
			Point.Parent = VisualFolder
			
			local BB = Instance.new("BillboardGui")
			BB.Adornee = Point
			BB.Size = UDim2.new(0, 55, 0, 28)
			BB.StudsOffset = Vector3.new(0, 2.5, 0)
			BB.AlwaysOnTop = true
			BB.Parent = Point
			
			local Lbl = Instance.new("TextLabel")
			Lbl.Size = UDim2.new(1, 0, 1, 0)
			Lbl.BackgroundColor3 = Color3.fromRGB(40, 25, 65)
			Lbl.BackgroundTransparency = 0.2
			Lbl.Text = "📍 P" .. i
			Lbl.TextColor3 = Color3.new(1, 1, 1)
			Lbl.Font = Enum.Font.GothamBlack
			Lbl.TextSize = 11
			Lbl.Parent = BB
			
			local LblCorner = Instance.new("UICorner")
			LblCorner.CornerRadius = UDim.new(0, 6)
			LblCorner.Parent = Lbl
			
			table.insert(validPoints, SavedPositions[i])
		end
	end
	
	-- Real Line
	if #validPoints == 2 then
		local p1, p2 = validPoints[1], validPoints[2]
		local distance = (p1 - p2).Magnitude
		
		local Line = Instance.new("Part")
		Line.Name = "ConnectionLine"
		Line.Anchored = true
		Line.CanCollide = false
		Line.CastShadow = false
		Line.Material = Enum.Material.Neon
		Line.Color = Settings.LineColor
		Line.Size = Vector3.new(Settings.LineThickness, Settings.LineThickness, distance)
		Line.CFrame = CFrame.lookAt(p1, p2) * CFrame.new(0, 0, -distance/2)
		Line.Parent = VisualFolder
	end
end

-- // START SEQUENCE // --
local function StartSequence()
	local hasAnyPos = SavedPositions[1] or SavedPositions[2]
	
	if not hasAnyPos then
		StatusLabel.Text = "❌ No positions saved!"
		StatusLabel.TextColor3 = Color3.fromRGB(200, 80, 80)
		task.wait(1.5)
		StatusLabel.Text = "⏳ Waiting for positions..."
		StatusLabel.TextColor3 = Color3.fromRGB(120, 100, 150)
		return
	end
	
	StatusLabel.Text = "🚀 Running sequence..."
	StatusLabel.TextColor3 = Color3.fromRGB(100, 200, 150)
	
	local Char = LocalPlayer.Character
	if Char and Char:FindFirstChild("HumanoidRootPart") then
		for i = 1, 2 do
			if SavedPositions[i] then
				Char.HumanoidRootPart.CFrame = CFrame.new(SavedPositions[i])
				task.wait(Settings.TeleportDelay)
			end
		end
		
		-- Equip Flying Carpet
		local ToolName = "Flying Carpet"
		local Tool = LocalPlayer.Backpack:FindFirstChild(ToolName)
		if Tool then
			local Humanoid = Char:FindFirstChild("Humanoid")
			if Humanoid then
				Humanoid:EquipTool(Tool)
			end
		end
		
		pcall(function()
			StarterGui:SetCore("SendNotification", {
				Title = "MoonHub",
				Text = "Sequence Complete!",
				Duration = 2
			})
		end)
	end
	
	task.wait(1)
	StatusLabel.Text = "✓ Sequence complete!"
	StatusLabel.TextColor3 = Color3.fromRGB(100, 200, 150)
	task.wait(1.5)
	StatusLabel.Text = "⏳ Waiting for positions..."
	StatusLabel.TextColor3 = Color3.fromRGB(120, 100, 150)
end

StartBtn.MouseButton1Click:Connect(function()
	Ripple(StartBtn)
	StartSequence()
end)

ProximityPromptService.PromptButtonHoldEnded:Connect(function(Prompt, PlayerWhoTriggered)
	if PlayerWhoTriggered == LocalPlayer then
		StartSequence()
	end
end)

-- Initial refresh
RefreshConfigsList()

-- Cleanup on close
game:BindToClose(function()
	StopFly()
	if VisualFolder then VisualFolder:Destroy() end
end)

-- Track flying state for stop button
RunService.Heartbeat:Connect(function()
	if IsFlying then
		StopFlyBtn.Visible = true
	end
end)

print("MoonHub v2.0 loaded! 🌙")
print("New feature: 🛫 Auto Fly & Set positions from configs!")
