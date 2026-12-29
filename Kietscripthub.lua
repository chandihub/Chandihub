-- KIET LAG ICU ICU
-- Branding overlay. The remote interface itself is hosted externally and is not modified here.
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local player = Players.LocalPlayer

local GUI_NAME = "KietLagIcuIcuBrand"
local IMAGE_ID = "rbxassetid://70746913905854"

pcall(function()
    local old = CoreGui:FindFirstChild(GUI_NAME)
    if old then old:Destroy() end
end)

local screen = Instance.new("ScreenGui")
screen.Name = GUI_NAME
screen.ResetOnSpawn = false
screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling

local ok = pcall(function()
    screen.Parent = CoreGui
end)
if not ok then
    screen.Parent = player:WaitForChild("PlayerGui")
end

local panel = Instance.new("Frame")
panel.Name = "BrandPanel"
panel.Size = UDim2.fromOffset(245, 76)
panel.Position = UDim2.new(0, 14, 0, 14)
panel.BackgroundColor3 = Color3.fromRGB(24, 24, 30)
panel.BorderSizePixel = 0
panel.Parent = screen

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 12)
corner.Parent = panel

local avatar = Instance.new("ImageLabel")
avatar.Name = "Avatar"
avatar.Size = UDim2.fromOffset(56, 56)
avatar.Position = UDim2.fromOffset(10, 10)
avatar.BackgroundTransparency = 1
avatar.Image = IMAGE_ID
avatar.ScaleType = Enum.ScaleType.Crop
avatar.Parent = panel

local avatarCorner = Instance.new("UICorner")
avatarCorner.CornerRadius = UDim.new(0, 10)
avatarCorner.Parent = avatar

local title = Instance.new("TextLabel")
title.Name = "Title"
title.BackgroundTransparency = 1
title.Position = UDim2.fromOffset(76, 10)
title.Size = UDim2.new(1, -86, 0, 34)
title.Font = Enum.Font.GothamBold
title.Text = "KIỆT LAG ICU ICU"
title.TextColor3 = Color3.fromRGB(255, 255, 255)
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local subtitle = Instance.new("TextLabel")
subtitle.Name = "Subtitle"
subtitle.BackgroundTransparency = 1
subtitle.Position = UDim2.fromOffset(76, 42)
subtitle.Size = UDim2.new(1, -86, 0, 20)
subtitle.Font = Enum.Font.Gotham
subtitle.Text = "Script interface"
subtitle.TextColor3 = Color3.fromRGB(180, 180, 190)
subtitle.TextSize = 11
subtitle.TextXAlignment = Enum.TextXAlignment.Left
subtitle.Parent = panel

-- Load the same external script selected by the original main.lua.
local url
if game.PlaceId == 107778070777162 or game.PlaceId == 80978566387592 then
    url = "https://raw.githubusercontent.com/realkidhub/Games/refs/heads/main/RealKidEgg.lua"
elseif game.GameId == 10200395747 then
    url = "https://raw.githubusercontent.com/realkidhub/Games/refs/heads/main/GaG2.lua"
else
    url = "https://raw.githubusercontent.com/realkidhub/Games/refs/heads/main/BloxFruits.lua"
end

local success, err = pcall(function()
    loadstring(game:HttpGet(url))()
end)

if not success then
    warn("[KIỆT LAG ICU ICU] Không tải được script: " .. tostring(err))
end
