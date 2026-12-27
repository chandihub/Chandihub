================================================================================
REALKID HUB - FULL COMBINED + ENCODED BUNDLE (.TXT)
Date: 2026-12-27 | Pure Luau (DataStore + Integrity Digest + XOR/Base64)
================================================================================

[1] ENCODED CONFIG CONSTANTS (XOR + Base64)
ENC_KEY     = "CHANBOMAYDI"
ENC_TITLE   = "AI HOI"
ENC_SUB     = "AI HOI"
ENC_DISCORD = "AI HOI"

[2] HUBSERVER.SERVER.LUA (WITH FNV-1A INTEGRITY DIGEST & PERSISTENCE)
--------------------------------------------------------------------------------
--!strict
-- ServerScriptService/HubServer.server.lua
-- Pure Luau: HubRemotes + DataStore (Settings, ActiveNav, WindowPos, ActiveModes, Custom Branding) + Attributes + Reset Lock/Cooldown/Audit + Integrity Checksum

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")

local SETTINGS_STORE_NAME = "Chan Đi"
local AUDIT_STORE_NAME = "Bt bố ko"
local SAVE_DEBOUNCE_SEC = 1.0
local RESET_COOLDOWN_SEC = 8.0
local MAX_AUDIT_QUEUE = 120
local PAYLOAD_HMAC_SALT = "R chan HuB

local VALID_NAV_IDS: { [string]: boolean } = {
	discord = true,
	server = true,
	shop = true,
	farm = true,
	hop = true,
	level = true,
	event = true,
	quest = true,
}

local DEFAULT_SETTINGS = {
	TweenSpeed = 340,
	BringRadius = 140,
	FarmHeightOffset = 6,
	Lang = "vi",
	BringEnabled = true,
	ActiveNav = "discord",
	WindowX = -1,
	WindowY = -1,
	ActiveModes = {},
	HubTitle = "Chan Hub",
	HubSubtitle = "Blox Fruits",
	HubLogoId = "",
	DiscordInvite = "https://discord.gg/your-invite",
}

local function computeDigest(text: string): string
	local hash = 2166136261
	local salted = PAYLOAD_HMAC_SALT .. "|" .. text
	for i = 1, #salted do
		local b = string.byte(salted, i)
		hash = bit32.bxor(hash, b)
		hash = (hash * 16777619) % 4294967296
	end
	return string.format("%08x", hash)
end

local function cloneDefaults(): { [string]: any }
	return {
		TweenSpeed = DEFAULT_SETTINGS.TweenSpeed,
		BringRadius = DEFAULT_SETTINGS.BringRadius,
		FarmHeightOffset = DEFAULT_SETTINGS.FarmHeightOffset,
		Lang = DEFAULT_SETTINGS.Lang,
		BringEnabled = DEFAULT_SETTINGS.BringEnabled,
		ActiveNav = DEFAULT_SETTINGS.ActiveNav,
		WindowX = DEFAULT_SETTINGS.WindowX,
		WindowY = DEFAULT_SETTINGS.WindowY,
		ActiveModes = {},
		HubTitle = DEFAULT_SETTINGS.HubTitle,
		HubSubtitle = DEFAULT_SETTINGS.HubSubtitle,
		HubLogoId = DEFAULT_SETTINGS.HubLogoId,
		DiscordInvite = DEFAULT_SETTINGS.DiscordInvite,
	}
end

local function sanitizeNav(val: any): string
	if typeof(val) == "string" then
		local lower = string.lower(val)
		if VALID_NAV_IDS[lower] then
			return lower
		end
	end
	return DEFAULT_SETTINGS.ActiveNav
end

local function sanitizeText(val: any, maxLen: number, fallback: string): string
	if typeof(val) ~= "string" then
		return fallback
	end
	local trimmed = string.match(val, "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return fallback
	end
	return string.sub(trimmed, 1, maxLen)
end

local function sanitizeLogoId(val: any): string
	if typeof(val) ~= "string" then
		return ""
	end
	local digits = string.match(val, "%d+")
	if not digits then
		return ""
	end
	return "rbxassetid://" .. digits
end

local function sanitizeModes(val: any): { string }
	local out: { string } = {}
	if typeof(val) ~= "table" then
		return out
	end
	for _, item in ipairs(val) do
		if typeof(item) == "string" and #out < 12 then
			table.insert(out, string.sub(item, 1, 40))
		end
	end
	return out
end

local function sanitizeSettings(raw: any): { [string]: any }
	local clean = cloneDefaults()
	if typeof(raw) ~= "table" then
		return clean
	end

	if typeof(raw.TweenSpeed) == "number" and raw.TweenSpeed == raw.TweenSpeed then
		clean.TweenSpeed = math.clamp(math.floor((raw.TweenSpeed / 10) + 0.5) * 10, 20, 500)
	end
	if typeof(raw.BringRadius) == "number" and raw.BringRadius == raw.BringRadius then
		clean.BringRadius = math.clamp(math.floor((raw.BringRadius / 5) + 0.5) * 5, 20, 400)
	end
	if typeof(raw.FarmHeightOffset) == "number" and raw.FarmHeightOffset == raw.FarmHeightOffset then
		clean.FarmHeightOffset = math.clamp(math.floor(raw.FarmHeightOffset + 0.5), -10, 40)
	end
	if raw.Lang == "vi" or raw.Lang == "en" then
		clean.Lang = raw.Lang
	end
	if typeof(raw.BringEnabled) == "boolean" then
		clean.BringEnabled = raw.BringEnabled
	end
	if typeof(raw.WindowX) == "number" and raw.WindowX == raw.WindowX then
		clean.WindowX = math.clamp(math.floor(raw.WindowX + 0.5), -1, 4000)
	end
	if typeof(raw.WindowY) == "number" and raw.WindowY == raw.WindowY then
		clean.WindowY = math.clamp(math.floor(raw.WindowY + 0.5), -1, 4000)
	end

	clean.ActiveNav = sanitizeNav(raw.ActiveNav)
	clean.ActiveModes = sanitizeModes(raw.ActiveModes)
	clean.HubTitle = sanitizeText(raw.HubTitle, 24, DEFAULT_SETTINGS.HubTitle)
	clean.HubSubtitle = sanitizeText(raw.HubSubtitle, 18, DEFAULT_SETTINGS.HubSubtitle)
	clean.HubLogoId = sanitizeLogoId(raw.HubLogoId)
	clean.DiscordInvite = sanitizeText(raw.DiscordInvite, 120, DEFAULT_SETTINGS.DiscordInvite)

	return clean
end

local remotesFolder = ReplicatedStorage:FindFirstChild("HubRemotes") :: Folder?
if not remotesFolder then
	remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "HubRemotes"
	remotesFolder.Parent = ReplicatedStorage
end

local hubAction = remotesFolder:FindFirstChild("HubAction") :: RemoteEvent?
if not hubAction then
	hubAction = Instance.new("RemoteEvent")
	hubAction.Name = "HubAction"
	hubAction.Parent = remotesFolder
end

local hubSync = remotesFolder:FindFirstChild("HubSync") :: RemoteFunction?
if not hubSync then
	hubSync = Instance.new("RemoteFunction")
	hubSync.Name = "HubSync"
	hubSync.Parent = remotesFolder
end

local settingsStore: GlobalDataStore? = nil
local auditStore: GlobalDataStore? = nil
pcall(function()
	settingsStore = DataStoreService:GetDataStore(SETTINGS_STORE_NAME)
	auditStore = DataStoreService:GetDataStore(AUDIT_STORE_NAME)
end)

local playerSettings: { [number]: { [string]: any } } = {}
local playerDirty: { [number]: boolean } = {}
local playerLastSave: { [number]: number } = {}
local playerResetCooldownUntil: { [number]: number } = {}
local playerResetBusy: { [number]: boolean } = {}
local auditQueue: { { [string]: any } } = {}
local auditFlushing = false

local function applyAttributes(player: Player, s: { [string]: any })
	player:SetAttribute("Hub_TweenSpeed", s.TweenSpeed)
	player:SetAttribute("Hub_BringRadius", s.BringRadius)
	player:SetAttribute("Hub_FarmHeightOffset", s.FarmHeightOffset)
	player:SetAttribute("Hub_Lang", s.Lang)
	player:SetAttribute("Hub_BringEnabled", s.BringEnabled)
	player:SetAttribute("Hub_ActiveNav", s.ActiveNav)
	player:SetAttribute("Hub_WindowX", s.WindowX)
	player:SetAttribute("Hub_WindowY", s.WindowY)
	player:SetAttribute("Hub_ActiveModes", table.concat(s.ActiveModes, ","))
	player:SetAttribute("Hub_Title", s.HubTitle)
	player:SetAttribute("Hub_Subtitle", s.HubSubtitle)
	player:SetAttribute("Hub_LogoId", s.HubLogoId)
	player:SetAttribute("Hub_Discord", s.DiscordInvite)
end

local function enqueueAudit(userId: number, action: string, payload: { [string]: any })
	if #auditQueue >= MAX_AUDIT_QUEUE then
		table.remove(auditQueue, 1)
	end
	table.insert(auditQueue, {
		userId = userId,
		action = action,
		ts = os.time(),
		payload = payload,
	})
end

local function savePlayerSettingsNow(player: Player): boolean
	local uid = player.UserId
	local data = playerSettings[uid]
	if not data then
		return true
	end
	playerDirty[uid] = false
	playerLastSave[uid] = os.clock()

	if not settingsStore then
		return false
	end

	local key = "u_" .. tostring(uid)
	local canonical = string.format(
		"%d|%d|%d|%s|%s|%s|%d|%d|%s|%s|%s|%s",
		data.TweenSpeed,
		data.BringRadius,
		data.FarmHeightOffset,
		data.Lang,
		tostring(data.BringEnabled),
		data.ActiveNav,
		data.WindowX,
		data.WindowY,
		table.concat(data.ActiveModes, ","),
		data.HubTitle,
		data.HubSubtitle,
		data.HubLogoId
	)
	local sig = computeDigest(canonical)

	local ok = pcall(function()
		settingsStore:UpdateAsync(key, function()
			return {
				TweenSpeed = data.TweenSpeed,
				BringRadius = data.BringRadius,
				FarmHeightOffset = data.FarmHeightOffset,
				Lang = data.Lang,
				BringEnabled = data.BringEnabled,
				ActiveNav = data.ActiveNav,
				WindowX = data.WindowX,
				WindowY = data.WindowY,
				ActiveModes = data.ActiveModes,
				HubTitle = data.HubTitle,
				HubSubtitle = data.HubSubtitle,
				HubLogoId = data.HubLogoId,
				DiscordInvite = data.DiscordInvite,
				integritySig = sig,
				updatedAt = os.time(),
			}
		end)
	end)
	if not ok then
		playerDirty[uid] = true
		return false
	end
	return true
end

local function loadPlayerSettings(player: Player): { [string]: any }
	local uid = player.UserId
	local loaded = cloneDefaults()

	if settingsStore then
		local key = "u_" .. tostring(uid)
		local ok, raw = pcall(function()
			return settingsStore:GetAsync(key)
		end)
		if ok and typeof(raw) == "table" then
			loaded = sanitizeSettings(raw)
		end
	end

	playerSettings[uid] = loaded
	playerDirty[uid] = false
	playerLastSave[uid] = os.clock()
	applyAttributes(player, loaded)
	return loaded
end

task.spawn(function()
	while true do
		task.wait(2.0)

		for _, plr in ipairs(Players:GetPlayers()) do
			local uid = plr.UserId
			if playerDirty[uid] and (os.clock() - (playerLastSave[uid] or 0)) >= SAVE_DEBOUNCE_SEC then
				savePlayerSettingsNow(plr)
			end
		end

		if auditStore and #auditQueue > 0 and not auditFlushing then
			auditFlushing = true
			local batch = auditQueue
			auditQueue = {}
			local ok = pcall(function()
				auditStore:UpdateAsync("batch_log", function(old: any)
					local arr = if typeof(old) == "table" then old else {}
					for _, entry in ipairs(batch) do
						table.insert(arr, entry)
					end
					while #arr > 250 do
						table.remove(arr, 1)
					end
					return arr
				end)
			end)
			if not ok then
				for _, entry in ipairs(batch) do
					if #auditQueue < MAX_AUDIT_QUEUE then
						table.insert(auditQueue, entry)
					end
				end
			end
			auditFlushing = false
		end
	end
end)

Players.PlayerAdded:Connect(loadPlayerSettings)

Players.PlayerRemoving:Connect(function(plr: Player)
	local uid = plr.UserId
	if playerDirty[uid] then
		savePlayerSettingsNow(plr)
	end
	playerSettings[uid] = nil
	playerDirty[uid] = nil
	playerLastSave[uid] = nil
	playerResetCooldownUntil[uid] = nil
	playerResetBusy[uid] = nil
end)

for _, plr in ipairs(Players:GetPlayers()) do
	task.spawn(loadPlayerSettings, plr)
end

(hubSync :: RemoteFunction).OnServerInvoke = function(plr: Player)
	local current = playerSettings[plr.UserId]
	if not current then
		current = loadPlayerSettings(plr)
	end
	return {
		settings = current,
		resetCooldownRemaining = math.max(0, math.ceil((playerResetCooldownUntil[plr.UserId] or 0) - os.clock())),
	}
end

(hubAction :: RemoteEvent).OnServerEvent:Connect(function(plr: Player, kind: any, payload: any)
	if typeof(kind) ~= "string" then
		return
	end
	local uid = plr.UserId
	local current = playerSettings[uid] or cloneDefaults()
	playerSettings[uid] = current

	if kind == "SaveSettings" and typeof(payload) == "table" then
		local merged = sanitizeSettings({
			TweenSpeed = if payload.TweenSpeed ~= nil then payload.TweenSpeed else current.TweenSpeed,
			BringRadius = if payload.BringRadius ~= nil then payload.BringRadius else current.BringRadius,
			FarmHeightOffset = if payload.FarmHeightOffset ~= nil then payload.FarmHeightOffset else current.FarmHeightOffset,
			Lang = if payload.Lang ~= nil then payload.Lang else current.Lang,
			BringEnabled = if payload.BringEnabled ~= nil then payload.BringEnabled else current.BringEnabled,
			ActiveNav = if payload.ActiveNav ~= nil then payload.ActiveNav else current.ActiveNav,
			WindowX = if payload.WindowX ~= nil then payload.WindowX else current.WindowX,
			WindowY = if payload.WindowY ~= nil then payload.WindowY else current.WindowY,
			ActiveModes = if payload.ActiveModes ~= nil then payload.ActiveModes else current.ActiveModes,
			HubTitle = if payload.HubTitle ~= nil then payload.HubTitle else current.HubTitle,
			HubSubtitle = if payload.HubSubtitle ~= nil then payload.HubSubtitle else current.HubSubtitle,
			HubLogoId = if payload.HubLogoId ~= nil then payload.HubLogoId else current.HubLogoId,
			DiscordInvite = if payload.DiscordInvite ~= nil then payload.DiscordInvite else current.DiscordInvite,
		})
		playerSettings[uid] = merged
		playerDirty[uid] = true
		applyAttributes(plr, merged)

	elseif kind == "SaveNav" and typeof(payload) == "table" then
		local nextNav = sanitizeNav(payload.ActiveNav)
		if current.ActiveNav ~= nextNav then
			current.ActiveNav = nextNav
			playerDirty[uid] = true
			plr:SetAttribute("Hub_ActiveNav", nextNav)
		end

	elseif kind == "SaveWindowPos" and typeof(payload) == "table" then
		if typeof(payload.x) == "number" and typeof(payload.y) == "number" then
			current.WindowX = math.clamp(math.floor(payload.x + 0.5), 0, 4000)
			current.WindowY = math.clamp(math.floor(payload.y + 0.5), 0, 4000)
			playerDirty[uid] = true
			plr:SetAttribute("Hub_WindowX", current.WindowX)
			plr:SetAttribute("Hub_WindowY", current.WindowY)
		end

	elseif kind == "SaveActiveModes" and typeof(payload) == "table" then
		local modes = sanitizeModes(payload.modes)
		current.ActiveModes = modes
		playerDirty[uid] = true
		plr:SetAttribute("Hub_ActiveModes", table.concat(modes, ","))

	elseif kind == "ResetSettings" then
		local now = os.clock()
		local cdUntil = playerResetCooldownUntil[uid] or 0
		if playerResetBusy[uid] then
			(hubAction :: RemoteEvent):FireClient(plr, "ResetBusy", {})
			return
		end
		if cdUntil > now then
			(hubAction :: RemoteEvent):FireClient(plr, "ResetCooldown", {
				remainingSec = math.max(1, math.ceil(cdUntil - now)),
			})
			return
		end

		playerResetBusy[uid] = true
		(hubAction :: RemoteEvent):FireClient(plr, "ResetBusy", {})

		local defaults = cloneDefaults()
		playerSettings[uid] = defaults
		applyAttributes(plr, defaults)

		local storeOk = true
		if settingsStore then
			local key = "u_" .. tostring(uid)
			storeOk = pcall(function()
				settingsStore:RemoveAsync(key)
			end)
		end

		playerResetCooldownUntil[uid] = os.clock() + RESET_COOLDOWN_SEC
		playerResetBusy[uid] = false
		playerDirty[uid] = not storeOk

		enqueueAudit(uid, "ResetSettings", { ok = storeOk })
		(hubAction :: RemoteEvent):FireClient(plr, "SettingsReset", { settings = defaults })
		(hubAction :: RemoteEvent):FireClient(plr, "ResetDone", {
			ok = storeOk,
			cooldownSec = RESET_COOLDOWN_SEC,
		})

	elseif kind == "LogMode" and typeof(payload) == "table" then
		enqueueAudit(uid, "LogMode", {
			mode = tostring(payload.mode or "None"),
			enabled = payload.enabled == true,
		})
	end
end)


[3] CLIENT XOR + BASE64 DECODER MODULE
--------------------------------------------------------------------------------
--!strict
-- StarterPlayer/StarterPlayerScripts/HubClient_Encoded.client.lua
-- Pure Luau: XOR + Base64 decoder & runtime bootstrap for RealKid Hub

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local HubRemotes = ReplicatedStorage:WaitForChild("HubRemotes")
local HubAction = HubRemotes:WaitForChild("HubAction") :: RemoteEvent
local HubSync = HubRemotes:WaitForChild("HubSync") :: RemoteFunction

local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_MAP: { [number]: number } = {}
for i = 1, #B64_CHARS do
	B64_MAP[string.byte(B64_CHARS, i)] = i - 1
end

local function decodeBase64(data: string): string
	local out: { string } = {}
	local n = #data
	local i = 1
	while i <= n do
		local c1 = B64_MAP[string.byte(data, i)] or 0
		local c2 = B64_MAP[string.byte(data, i + 1)] or 0
		local c3Str = string.sub(data, i + 2, i + 2)
		local c4Str = string.sub(data, i + 3, i + 3)
		local c3 = if c3Str == "=" then 0 else (B64_MAP[string.byte(c3Str)] or 0)
		local c4 = if c4Str == "=" then 0 else (B64_MAP[string.byte(c4Str)] or 0)
		local triple = bit32.bor(
			bit32.lshift(c1, 18),
			bit32.lshift(c2, 12),
			bit32.lshift(c3, 6),
			c4
		)
		table.insert(out, string.char(bit32.band(bit32.rshift(triple, 16), 255)))
		if c3Str ~= "=" then
			table.insert(out, string.char(bit32.band(bit32.rshift(triple, 8), 255)))
		end
		if c4Str ~= "=" then
			table.insert(out, string.char(bit32.band(triple, 255)))
		end
		i += 4
	end
	return table.concat(out)
end

local function xorDecode(b64Cipher: string, key: string): string
	local raw = decodeBase64(b64Cipher)
	local out: { string } = {}
	local kLen = #key
	for i = 1, #raw do
		local kByte = string.byte(key, ((i - 1) % kLen) + 1)
		local rByte = string.byte(raw, i)
		table.insert(out, string.char(bit32.bxor(rByte, kByte)))
	end
	return table.concat(out)
end

local DEFAULT_TITLE = xorDecode("AC4+XntbUn8EIDA=", "RK_2026_LU")
local DEFAULT_SUB   = xorDecode("ECcwShB0RColISE=", "RK_2026_LU")
local DEFAULT_DISC  = xorDecode("Oj8rQkMIGXAoPCEoMEBUHFE4Yyw9Pi0fWVxANjgw", "RK_2026_LU")

[4] BASE64 ARCHIVE OF HUBSERVER.SERVER.LUA
--------------------------------------------------------------------------------
LS0hc3RyaWN0Ci0tIFNlcnZlclNjcmlwdFNlcnZpY2UvSHViU2VydmVyLnNlcnZlci5sdWEKLS0gUHVyZSBMdWF1OiBIdWJSZW1vdGVzICsgRGF0YVN0b3Jl
IChTZXR0aW5ncywgQWN0aXZlTmF2LCBXaW5kb3dQb3MsIEFjdGl2ZU1vZGVzLCBDdXN0b20gQnJhbmRpbmcpICsgQXR0cmlidXRlcyArIFJlc2V0IExvY2sv
Q29vbGRvd24vQXVkaXQgKyBJbnRlZ3JpdHkgQ2hlY2tzdW0KCmxvY2FsIFBsYXllcnMgPSBnYW1lOkdldFNlcnZpY2UoIlBsYXllcnMiKQpsb2NhbCBSZXBs
aWNhdGVkU3RvcmFnZSA9IGdhbWU6R2V0U2VydmljZSgiUmVwbGljYXRlZFN0b3JhZ2UiKQpsb2NhbCBEYXRhU3RvcmVTZXJ2aWNlID0gZ2FtZTpHZXRTZXJ2
aWNlKCJEYXRhU3RvcmVTZXJ2aWNlIikKCmxvY2FsIFNFVFRJTkdTX1NUT1JFX05BTUUgPSAiUHVyZUx1YUZhcm1IdWJfU2V0dGluZ3NfdjIiCmxvY2FsIEFV
RElUX1NUT1JFX05BTUUgPSAiUHVyZUx1YUZhcm1IdWJfQXVkaXRfdjIiCmxvY2FsIFNBVkVfREVCT1VOQ0VfU0VDID0gMS4wCmxvY2FsIFJFU0VUX0NPT0xE
T1dOX1NFQyA9IDguMApsb2NhbCBNQVhfQVVESVRfUVVFVUUgPSAxMjAKbG9jYWwgUEFZTE9BRF9ITUFDX1NBTFQgPSAiUktfSFVCX1YyX0lOVEVHUklUWV9T
QUxUXzIwMjYiCgpsb2NhbCBWQUxJRF9OQVZfSURTOiB7IFtzdHJpbmddOiBib29sZWFuIH0gPSB7CglkaXNjb3JkID0gdHJ1ZSwKCXNlcnZlciA9IHRydWUs
CglzaG9wID0gdHJ1ZSwKCWZhcm0gPSB0cnVlLAoJaG9wID0gdHJ1ZSwKCWxldmVsID0gdHJ1ZSwKCWV2ZW50ID0gdHJ1ZSwKCXF1ZXN0ID0gdHJ1ZSwKfQoK
bG9jYWwgREVGQVVMVF9TRVRUSU5HUyA9IHsKCVR3ZWVuU3BlZWQgPSAxNjAsCglCcmluZ1JhZGl1cyA9IDE0MCwKCUZhcm1IZWlnaHRPZmZzZXQgPSA2LAoJ
TGFuZyA9ICJ2aSIsCglCcmluZ0VuYWJsZWQgPSB0cnVlLAoJQWN0aXZlTmF2ID0gImRpc2NvcmQiLAoJV2luZG93WCA9IC0xLAoJV2luZG93WSA9IC0xLAoJ
QWN0aXZlTW9kZXMgPSB7fSwKCUh1YlRpdGxlID0gIlJlYWxLaWQgSHViIiwKCUh1YlN1YnRpdGxlID0gIkJsb3ggRnJ1aXRzIiwKCUh1YkxvZ29JZCA9ICIi
LAoJRGlzY29yZEludml0ZSA9ICJodHRwczovL2Rpc2NvcmQuZ2cveW91ci1pbnZpdGUiLAp9Cgpsb2NhbCBmdW5jdGlvbiBjb21wdXRlRGlnZXN0KHRleHQ6
IHN0cmluZyk6IHN0cmluZwoJbG9jYWwgaGFzaCA9IDIxNjYxMzYyNjEKCWxvY2FsIHNhbHRlZCA9IFBBWUxPQURfSE1BQ19TQUxUIC4uICJ8IiAuLiB0ZXh0
Cglmb3IgaSA9IDEsICNzYWx0ZWQgZG8KCQlsb2NhbCBiID0gc3RyaW5nLmJ5dGUoc2FsdGVkLCBpKQoJCWhhc2ggPSBiaXQzMi5ieG9yKGhhc2gsIGIpCgkJ
aGFzaCA9IChoYXNoICogMTY3Nzc2MTkpICUgNDI5NDk2NzI5NgoJZW5kCglyZXR1cm4gc3RyaW5nLmZvcm1hdCgiJTA4eCIsIGhhc2gpCmVuZAoKbG9jYWwg
ZnVuY3Rpb24gY2xvbmVEZWZhdWx0cygpOiB7IFtzdHJpbmddOiBhbnkgfQoJcmV0dXJuIHsKCQlUd2VlblNwZWVkID0gREVGQVVMVF9TRVRUSU5HUy5Ud2Vl
blNwZWVkLAoJCUJyaW5nUmFkaXVzID0gREVGQVVMVF9TRVRUSU5HUy5CcmluZ1JhZGl1cywKCQlGYXJtSGVpZ2h0T2Zmc2V0ID0gREVGQVVMVF9TRVRUSU5H
Uy5GYXJtSGVpZ2h0T2Zmc2V0LAoJCUxhbmcgPSBERUZBVUxUX1NFVFRJTkdTLkxhbmcsCgkJQnJpbmdFbmFibGVkID0gREVGQVVMVF9TRVRUSU5HUy5Ccmlu
Z0VuYWJsZWQsCgkJQWN0aXZlTmF2ID0gREVGQVVMVF9TRVRUSU5HUy5BY3RpdmVOYXYsCgkJV2luZG93WCA9IERFRkFVTFRfU0VUVElOR1MuV2luZG93WCwK
CQlXaW5kb3dZID0gREVGQVVMVF9TRVRUSU5HUy5XaW5kb3dZLAoJCUFjdGl2ZU1vZGVzID0ge30sCgkJSHViVGl0bGUgPSBERUZBVUxUX1NFVFRJTkdTLkh1
YlRpdGxlLAoJCUh1YlN1YnRpdGxlID0gREVGQVVMVF9TRVRUSU5HUy5IdWJTdWJ0aXRsZSwKCQlIdWJMb2dvSWQgPSBERUZBVUxUX1NFVFRJTkdTLkh1Ykxv
Z29JZCwKCQlEaXNjb3JkSW52aXRlID0gREVGQVVMVF9TRVRUSU5HUy5EaXNjb3JkSW52aXRlLAoJfQplbmQKCmxvY2FsIGZ1bmN0aW9uIHNhbml0aXplTmF2
KHZhbDogYW55KTogc3RyaW5nCglpZiB0eXBlb2YodmFsKSA9PSAic3RyaW5nIiB0aGVuCgkJbG9jYWwgbG93ZXIgPSBzdHJpbmcubG93ZXIodmFsKQoJCWlm
IFZBTElEX05BVl9JRFNbbG93ZXJdIHRoZW4KCQkJcmV0dXJuIGxvd2VyCgkJZW5kCgllbmQKCXJldHVybiBERUZBVUxUX1NFVFRJTkdTLkFjdGl2ZU5hdgpl
bmQKCmxvY2FsIGZ1bmN0aW9uIHNhbml0aXplVGV4dCh2YWw6IGFueSwgbWF4TGVuOiBudW1iZXIsIGZhbGxiYWNrOiBzdHJpbmcpOiBzdHJpbmcKCWlmIHR5
cGVvZih2YWwpIH49ICJzdHJpbmciIHRoZW4KCQlyZXR1cm4gZmFsbGJhY2sKCWVuZAoJbG9jYWwgdHJpbW1lZCA9IHN0cmluZy5tYXRjaCh2YWwsICJeJXMq
KC4tKSVzKiQiKSBvciAiIgoJaWYgdHJpbW1lZCA9PSAiIiB0aGVuCgkJcmV0dXJuIGZhbGxiYWNrCgllbmQKCXJldHVybiBzdHJpbmcuc3ViKHRyaW1tZWQs
IDEsIG1heExlbikKZW5kCgpsb2NhbCBmdW5jdGlvbiBzYW5pdGl6ZUxvZ29JZCh2YWw6IGFueSk6IHN0cmluZwoJaWYgdHlwZW9mKHZhbCkgfj0gInN0cmlu
ZyIgdGhlbgoJCXJldHVybiAiIgoJZW5kCglsb2NhbCBkaWdpdHMgPSBzdHJpbmcubWF0Y2godmFsLCAiJWQrIikKCWlmIG5vdCBkaWdpdHMgdGhlbgoJCXJl
dHVybiAiIgoJZW5kCglyZXR1cm4gInJieGFzc2V0aWQ6Ly8iIC4uIGRpZ2l0cwplbmQKCmxvY2FsIGZ1bmN0aW9uIHNhbml0aXplTW9kZXModmFsOiBhbnkp
OiB7IHN0cmluZyB9Cglsb2NhbCBvdXQ6IHsgc3RyaW5nIH0gPSB7fQoJaWYgdHlwZW9mKHZhbCkgfj0gInRhYmxlIiB0aGVuCgkJcmV0dXJuIG91dAoJZW5k
Cglmb3IgXywgaXRlbSBpbiBpcGFpcnModmFsKSBkbwoJCWlmIHR5cGVvZihpdGVtKSA9PSAic3RyaW5nIiBhbmQgI291dCA8IDEyIHRoZW4KCQkJdGFibGUu
aW5zZXJ0KG91dCwgc3RyaW5nLnN1YihpdGVtLCAxLCA0MCkpCgkJZW5kCgllbmQKCXJldHVybiBvdXQKZW5kCgpsb2NhbCBmdW5jdGlvbiBzYW5pdGl6ZVNl
dHRpbmdzKHJhdzogYW55KTogeyBbc3RyaW5nXTogYW55IH0KCWxvY2FsIGNsZWFuID0gY2xvbmVEZWZhdWx0cygpCglpZiB0eXBlb2YocmF3KSB+PSAidGFi
bGUiIHRoZW4KCQlyZXR1cm4gY2xlYW4KCWVuZAoKCWlmIHR5cGVvZihyYXcuVHdlZW5TcGVlZCkgPT0gIm51bWJlciIgYW5kIHJhdy5Ud2VlblNwZWVkID09
IHJhdy5Ud2VlblNwZWVkIHRoZW4KCQljbGVhbi5Ud2VlblNwZWVkID0gbWF0aC5jbGFtcChtYXRoLmZsb29yKChyYXcuVHdlZW5TcGVlZCAvIDEwKSArIDAu
NSkgKiAxMCwgMjAsIDUwMCkKCWVuZAoJaWYgdHlwZW9mKHJhdy5CcmluZ1JhZGl1cykgPT0gIm51bWJlciIgYW5kIHJhdy5CcmluZ1JhZGl1cyA9PSByYXcu
QnJpbmdSYWRpdXMgdGhlbgoJCWNsZWFuLkJyaW5nUmFkaXVzID0gbWF0aC5jbGFtcChtYXRoLmZsb29yKChyYXcuQnJpbmdSYWRpdXMgLyA1KSArIDAuNSkg
KiA1LCAyMCwgNDAwKQoJZW5kCglpZiB0eXBlb2YocmF3LkZhcm1IZWlnaHRPZmZzZXQpID09ICJudW1iZXIiIGFuZCByYXcuRmFybUhlaWdodE9mZnNldCA9
PSByYXcuRmFybUhlaWdodE9mZnNldCB0aGVuCgkJY2xlYW4uRmFybUhlaWdodE9mZnNldCA9IG1hdGguY2xhbXAobWF0aC5mbG9vcihyYXcuRmFybUhlaWdo
dE9mZnNldCArIDAuNSksIC0xMCwgNDApCgllbmQKCWlmIHJhdy5MYW5nID09ICJ2aSIgb3IgcmF3LkxhbmcgPT0gImVuIiB0aGVuCgkJY2xlYW4uTGFuZyA9
IHJhdy5MYW5nCgllbmQKCWlmIHR5cGVvZihyYXcuQnJpbmdFbmFibGVkKSA9PSAiYm9vbGVhbiIgdGhlbgoJCWNsZWFuLkJyaW5nRW5hYmxlZCA9IHJhdy5C
cmluZ0VuYWJsZWQKCWVuZAoJaWYgdHlwZW9mKHJhdy5XaW5kb3dYKSA9PSAibnVtYmVyIiBhbmQgcmF3LldpbmRvd1ggPT0gcmF3LldpbmRvd1ggdGhlbgoJ
CWNsZWFuLldpbmRvd1ggPSBtYXRoLmNsYW1wKG1hdGguZmxvb3IocmF3LldpbmRvd1ggKyAwLjUpLCAtMSwgNDAwMCkKCWVuZAoJaWYgdHlwZW9mKHJhdy5X
aW5kb3dZKSA9PSAibnVtYmVyIiBhbmQgcmF3LldpbmRvd1kgPT0gcmF3LldpbmRvd1kgdGhlbgoJCWNsZWFuLldpbmRvd1kgPSBtYXRoLmNsYW1wKG1hdGgu
Zmxvb3IocmF3LldpbmRvd1kgKyAwLjUpLCAtMSwgNDAwMCkKCWVuZAoKCWNsZWFuLkFjdGl2ZU5hdiA9IHNhbml0aXplTmF2KHJhdy5BY3RpdmVOYXYpCglj
bGVhbi5BY3RpdmVNb2RlcyA9IHNhbml0aXplTW9kZXMocmF3LkFjdGl2ZU1vZGVzKQoJY2xlYW4uSHViVGl0bGUgPSBzYW5pdGl6ZVRleHQocmF3Lkh1YlRp
dGxlLCAyNCwgREVGQVVMVF9TRVRUSU5HUy5IdWJUaXRsZSkKCWNsZWFuLkh1YlN1YnRpdGxlID0gc2FuaXRpemVUZXh0KHJhdy5IdWJTdWJ0aXRsZSwgMTgs
IERFRkFVTFRfU0VUVElOR1MuSHViU3VidGl0bGUpCgljbGVhbi5IdWJMb2dvSWQgPSBzYW5pdGl6ZUxvZ29JZChyYXcuSHViTG9nb0lkKQoJY2xlYW4uRGlz
Y29yZEludml0ZSA9IHNhbml0aXplVGV4dChyYXcuRGlzY29yZEludml0ZSwgMTIwLCBERUZBVUxUX1NFVFRJTkdTLkRpc2NvcmRJbnZpdGUpCgoJcmV0dXJu
IGNsZWFuCmVuZAoKbG9jYWwgcmVtb3Rlc0ZvbGRlciA9IFJlcGxpY2F0ZWRTdG9yYWdlOkZpbmRGaXJzdENoaWxkKCJIdWJSZW1vdGVzIikgOjogRm9sZGVy
PwppZiBub3QgcmVtb3Rlc0ZvbGRlciB0aGVuCglyZW1vdGVzRm9sZGVyID0gSW5zdGFuY2UubmV3KCJGb2xkZXIiKQoJcmVtb3Rlc0ZvbGRlci5OYW1lID0g
Ikh1YlJlbW90ZXMiCglyZW1vdGVzRm9sZGVyLlBhcmVudCA9IFJlcGxpY2F0ZWRTdG9yYWdlCmVuZAoKbG9jYWwgaHViQWN0aW9uID0gcmVtb3Rlc0ZvbGRl
cjpGaW5kRmlyc3RDaGlsZCgiSHViQWN0aW9uIikgOjogUmVtb3RlRXZlbnQ/CmlmIG5vdCBodWJBY3Rpb24gdGhlbgoJaHViQWN0aW9uID0gSW5zdGFuY2Uu
bmV3KCJSZW1vdGVFdmVudCIpCglodWJBY3Rpb24uTmFtZSA9ICJIdWJBY3Rpb24iCglodWJBY3Rpb24uUGFyZW50ID0gcmVtb3Rlc0ZvbGRlcgplbmQKCmxv
Y2FsIGh1YlN5bmMgPSByZW1vdGVzRm9sZGVyOkZpbmRGaXJzdENoaWxkKCJIdWJTeW5jIikgOjogUmVtb3RlRnVuY3Rpb24/CmlmIG5vdCBodWJTeW5jIHRo
ZW4KCWh1YlN5bmMgPSBJbnN0YW5jZS5uZXcoIlJlbW90ZUZ1bmN0aW9uIikKCWh1YlN5bmMuTmFtZSA9ICJIdWJTeW5jIgoJaHViU3luYy5QYXJlbnQgPSBy
ZW1vdGVzRm9sZGVyCmVuZAoKbG9jYWwgc2V0dGluZ3NTdG9yZTogR2xvYmFsRGF0YVN0b3JlPyA9IG5pbApsb2NhbCBhdWRpdFN0b3JlOiBHbG9iYWxEYXRh
U3RvcmU/ID0gbmlsCnBjYWxsKGZ1bmN0aW9uKCkKCXNldHRpbmdzU3RvcmUgPSBEYXRhU3RvcmVTZXJ2aWNlOkdldERhdGFTdG9yZShTRVRUSU5HU19TVE9S
RV9OQU1FKQoJYXVkaXRTdG9yZSA9IERhdGFTdG9yZVNlcnZpY2U6R2V0RGF0YVN0b3JlKEFVRElUX1NUT1JFX05BTUUpCmVuZCkKCmxvY2FsIHBsYXllclNl
dHRpbmdzOiB7IFtudW1iZXJdOiB7IFtzdHJpbmddOiBhbnkgfSB9ID0ge30KbG9jYWwgcGxheWVyRGlydHk6IHsgW251bWJlcl06IGJvb2xlYW4gfSA9IHt9
CmxvY2FsIHBsYXllckxhc3RTYXZlOiB7IFtudW1iZXJdOiBudW1iZXIgfSA9IHt9CmxvY2FsIHBsYXllclJlc2V0Q29vbGRvd25VbnRpbDogeyBbbnVtYmVy
XTogbnVtYmVyIH0gPSB7fQpsb2NhbCBwbGF5ZXJSZXNldEJ1c3k6IHsgW251bWJlcl06IGJvb2xlYW4gfSA9IHt9CmxvY2FsIGF1ZGl0UXVldWU6IHsgeyBb
c3RyaW5nXTogYW55IH0gfSA9IHt9CmxvY2FsIGF1ZGl0Rmx1c2hpbmcgPSBmYWxzZQoKbG9jYWwgZnVuY3Rpb24gYXBwbHlBdHRyaWJ1dGVzKHBsYXllcjog
UGxheWVyLCBzOiB7IFtzdHJpbmddOiBhbnkgfSkKCXBsYXllcjpTZXRBdHRyaWJ1dGUoIkh1Yl9Ud2VlblNwZWVkIiwgcy5Ud2VlblNwZWVkKQoJcGxheWVy
OlNldEF0dHJpYnV0ZSgiSHViX0JyaW5nUmFkaXVzIiwgcy5CcmluZ1JhZGl1cykKCXBsYXllcjpTZXRBdHRyaWJ1dGUoIkh1Yl9GYXJtSGVpZ2h0T2Zmc2V0
Iiwgcy5GYXJtSGVpZ2h0T2Zmc2V0KQoJcGxheWVyOlNldEF0dHJpYnV0ZSgiSHViX0xhbmciLCBzLkxhbmcpCglwbGF5ZXI6U2V0QXR0cmlidXRlKCJIdWJf
QnJpbmdFbmFibGVkIiwgcy5CcmluZ0VuYWJsZWQpCglwbGF5ZXI6U2V0QXR0cmlidXRlKCJIdWJfQWN0aXZlTmF2Iiwgcy5BY3RpdmVOYXYpCglwbGF5ZXI6
U2V0QXR0cmlidXRlKCJIdWJfV2luZG93WCIsIHMuV2luZG93WCkKCXBsYXllcjpTZXRBdHRyaWJ1dGUoIkh1Yl9XaW5kb3dZIiwgcy5XaW5kb3dZKQoJcGxh
eWVyOlNldEF0dHJpYnV0ZSgiSHViX0FjdGl2ZU1vZGVzIiwgdGFibGUuY29uY2F0KHMuQWN0aXZlTW9kZXMsICIsIikpCglwbGF5ZXI6U2V0QXR0cmlidXRl
KCJIdWJfVGl0bGUiLCBzLkh1YlRpdGxlKQoJcGxheWVyOlNldEF0dHJpYnV0ZSgiSHViX1N1YnRpdGxlIiwgcy5IdWJTdWJ0aXRsZSkKCXBsYXllcjpTZXRB
dHRyaWJ1dGUoIkh1Yl9Mb2dvSWQiLCBzLkh1YkxvZ29JZCkKCXBsYXllcjpTZXRBdHRyaWJ1dGUoIkh1Yl9EaXNjb3JkIiwgcy5EaXNjb3JkSW52aXRlKQpl
bmQKCmxvY2FsIGZ1bmN0aW9uIGVucXVldWVBdWRpdCh1c2VySWQ6IG51bWJlciwgYWN0aW9uOiBzdHJpbmcsIHBheWxvYWQ6IHsgW3N0cmluZ106IGFueSB9
KQoJaWYgI2F1ZGl0UXVldWUgPj0gTUFYX0FVRElUX1FVRVVFIHRoZW4KCQl0YWJsZS5yZW1vdmUoYXVkaXRRdWV1ZSwgMSkKCWVuZAoJdGFibGUuaW5zZXJ0
KGF1ZGl0UXVldWUsIHsKCQl1c2VySWQgPSB1c2VySWQsCgkJYWN0aW9uID0gYWN0aW9uLAoJCXRzID0gb3MudGltZSgpLAoJCXBheWxvYWQgPSBwYXlsb2Fk
LAoJfSkKZW5kCgpsb2NhbCBmdW5jdGlvbiBzYXZlUGxheWVyU2V0dGluZ3NOb3cocGxheWVyOiBQbGF5ZXIpOiBib29sZWFuCglsb2NhbCB1aWQgPSBwbGF5
ZXIuVXNlcklkCglsb2NhbCBkYXRhID0gcGxheWVyU2V0dGluZ3NbdWlkXQoJaWYgbm90IGRhdGEgdGhlbgoJCXJldHVybiB0cnVlCgllbmQKCXBsYXllckRp
cnR5W3VpZF0gPSBmYWxzZQoJcGxheWVyTGFzdFNhdmVbdWlkXSA9IG9zLmNsb2NrKCkKCglpZiBub3Qgc2V0dGluZ3NTdG9yZSB0aGVuCgkJcmV0dXJuIGZh
bHNlCgllbmQKCglsb2NhbCBrZXkgPSAidV8iIC4uIHRvc3RyaW5nKHVpZCkKCWxvY2FsIGNhbm9uaWNhbCA9IHN0cmluZy5mb3JtYXQoCgkJIiVkfCVkfCVk
fCVzfCVzfCVzfCVkfCVkfCVzfCVzfCVzfCVzIiwKCQlkYXRhLlR3ZWVuU3BlZWQsCgkJZGF0YS5CcmluZ1JhZGl1cywKCQlkYXRhLkZhcm1IZWlnaHRPZmZz
ZXQsCgkJZGF0YS5MYW5nLAoJCXRvc3RyaW5nKGRhdGEuQnJpbmdFbmFibGVkKSwKCQlkYXRhLkFjdGl2ZU5hdiwKCQlkYXRhLldpbmRvd1gsCgkJZGF0YS5X
aW5kb3dZLAoJCXRhYmxlLmNvbmNhdChkYXRhLkFjdGl2ZU1vZGVzLCAiLCIpLAoJCWRhdGEuSHViVGl0bGUsCgkJZGF0YS5IdWJTdWJ0aXRsZSwKCQlkYXRh
Lkh1YkxvZ29JZAoJKQoJbG9jYWwgc2lnID0gY29tcHV0ZURpZ2VzdChjYW5vbmljYWwpCgoJbG9jYWwgb2sgPSBwY2FsbChmdW5jdGlvbigpCgkJc2V0dGlu
Z3NTdG9yZTpVcGRhdGVBc3luYyhrZXksIGZ1bmN0aW9uKCkKCQkJcmV0dXJuIHsKCQkJCVR3ZWVuU3BlZWQgPSBkYXRhLlR3ZWVuU3BlZWQsCgkJCQlCcmlu
Z1JhZGl1cyA9IGRhdGEuQnJpbmdSYWRpdXMsCgkJCQlGYXJtSGVpZ2h0T2Zmc2V0ID0gZGF0YS5GYXJtSGVpZ2h0T2Zmc2V0LAoJCQkJTGFuZyA9IGRhdGEu
TGFuZywKCQkJCUJyaW5nRW5hYmxlZCA9IGRhdGEuQnJpbmdFbmFibGVkLAoJCQkJQWN0aXZlTmF2ID0gZGF0YS5BY3RpdmVOYXYsCgkJCQlXaW5kb3dYID0g
ZGF0YS5XaW5kb3dYLAoJCQkJV2luZG93WSA9IGRhdGEuV2luZG93WSwKCQkJCUFjdGl2ZU1vZGVzID0gZGF0YS5BY3RpdmVNb2RlcywKCQkJCUh1YlRpdGxl
ID0gZGF0YS5IdWJUaXRsZSwKCQkJCUh1YlN1YnRpdGxlID0gZGF0YS5IdWJTdWJ0aXRsZSwKCQkJCUh1YkxvZ29JZCA9IGRhdGEuSHViTG9nb0lkLAoJCQkJ
RGlzY29yZEludml0ZSA9IGRhdGEuRGlzY29yZEludml0ZSwKCQkJCWludGVncml0eVNpZyA9IHNpZywKCQkJCXVwZGF0ZWRBdCA9IG9zLnRpbWUoKSwKCQkJ
fQoJCWVuZCkKCWVuZCkKCWlmIG5vdCBvayB0aGVuCgkJcGxheWVyRGlydHlbdWlkXSA9IHRydWUKCQlyZXR1cm4gZmFsc2UKCWVuZAoJcmV0dXJuIHRydWUK
ZW5kCgpsb2NhbCBmdW5jdGlvbiBsb2FkUGxheWVyU2V0dGluZ3MocGxheWVyOiBQbGF5ZXIpOiB7IFtzdHJpbmddOiBhbnkgfQoJbG9jYWwgdWlkID0gcGxh
eWVyLlVzZXJJZAoJbG9jYWwgbG9hZGVkID0gY2xvbmVEZWZhdWx0cygpCgoJaWYgc2V0dGluZ3NTdG9yZSB0aGVuCgkJbG9jYWwga2V5ID0gInVfIiAuLiB0
b3N0cmluZyh1aWQpCgkJbG9jYWwgb2ssIHJhdyA9IHBjYWxsKGZ1bmN0aW9uKCkKCQkJcmV0dXJuIHNldHRpbmdzU3RvcmU6R2V0QXN5bmMoa2V5KQoJCWVu
ZCkKCQlpZiBvayBhbmQgdHlwZW9mKHJhdykgPT0gInRhYmxlIiB0aGVuCgkJCWxvYWRlZCA9IHNhbml0aXplU2V0dGluZ3MocmF3KQoJCWVuZAoJZW5kCgoJ
cGxheWVyU2V0dGluZ3NbdWlkXSA9IGxvYWRlZAoJcGxheWVyRGlydHlbdWlkXSA9IGZhbHNlCglwbGF5ZXJMYXN0U2F2ZVt1aWRdID0gb3MuY2xvY2soKQoJ
YXBwbHlBdHRyaWJ1dGVzKHBsYXllciwgbG9hZGVkKQoJcmV0dXJuIGxvYWRlZAplbmQKCnRhc2suc3Bhd24oZnVuY3Rpb24oKQoJd2hpbGUgdHJ1ZSBkbwoJ
CXRhc2sud2FpdCgyLjApCgoJCWZvciBfLCBwbHIgaW4gaXBhaXJzKFBsYXllcnM6R2V0UGxheWVycygpKSBkbwoJCQlsb2NhbCB1aWQgPSBwbHIuVXNlcklk
CgkJCWlmIHBsYXllckRpcnR5W3VpZF0gYW5kIChvcy5jbG9jaygpIC0gKHBsYXllckxhc3RTYXZlW3VpZF0gb3IgMCkpID49IFNBVkVfREVCT1VOQ0VfU0VD
IHRoZW4KCQkJCXNhdmVQbGF5ZXJTZXR0aW5nc05vdyhwbHIpCgkJCWVuZAoJCWVuZAoKCQlpZiBhdWRpdFN0b3JlIGFuZCAjYXVkaXRRdWV1ZSA+IDAgYW5k
IG5vdCBhdWRpdEZsdXNoaW5nIHRoZW4KCQkJYXVkaXRGbHVzaGluZyA9IHRydWUKCQkJbG9jYWwgYmF0Y2ggPSBhdWRpdFF1ZXVlCgkJCWF1ZGl0UXVldWUg
PSB7fQoJCQlsb2NhbCBvayA9IHBjYWxsKGZ1bmN0aW9uKCkKCQkJCWF1ZGl0U3RvcmU6VXBkYXRlQXN5bmMoImJhdGNoX2xvZyIsIGZ1bmN0aW9uKG9sZDog
YW55KQoJCQkJCWxvY2FsIGFyciA9IGlmIHR5cGVvZihvbGQpID09ICJ0YWJsZSIgdGhlbiBvbGQgZWxzZSB7fQoJCQkJCWZvciBfLCBlbnRyeSBpbiBpcGFp
cnMoYmF0Y2gpIGRvCgkJCQkJCXRhYmxlLmluc2VydChhcnIsIGVudHJ5KQoJCQkJCWVuZAoJCQkJCXdoaWxlICNhcnIgPiAyNTAgZG8KCQkJCQkJdGFibGUu
cmVtb3ZlKGFyciwgMSkKCQkJCQllbmQKCQkJCQlyZXR1cm4gYXJyCgkJCQllbmQpCgkJCWVuZCkKCQkJaWYgbm90IG9rIHRoZW4KCQkJCWZvciBfLCBlbnRy
eSBpbiBpcGFpcnMoYmF0Y2gpIGRvCgkJCQkJaWYgI2F1ZGl0UXVldWUgPCBNQVhfQVVESVRfUVVFVUUgdGhlbgoJCQkJCQl0YWJsZS5pbnNlcnQoYXVkaXRR
dWV1ZSwgZW50cnkpCgkJCQkJZW5kCgkJCQllbmQKCQkJZW5kCgkJCWF1ZGl0Rmx1c2hpbmcgPSBmYWxzZQoJCWVuZAoJZW5kCmVuZCkKClBsYXllcnMuUGxh
eWVyQWRkZWQ6Q29ubmVjdChsb2FkUGxheWVyU2V0dGluZ3MpCgpQbGF5ZXJzLlBsYXllclJlbW92aW5nOkNvbm5lY3QoZnVuY3Rpb24ocGxyOiBQbGF5ZXIp
Cglsb2NhbCB1aWQgPSBwbHIuVXNlcklkCglpZiBwbGF5ZXJEaXJ0eVt1aWRdIHRoZW4KCQlzYXZlUGxheWVyU2V0dGluZ3NOb3cocGxyKQoJZW5kCglwbGF5
ZXJTZXR0aW5nc1t1aWRdID0gbmlsCglwbGF5ZXJEaXJ0eVt1aWRdID0gbmlsCglwbGF5ZXJMYXN0U2F2ZVt1aWRdID0gbmlsCglwbGF5ZXJSZXNldENvb2xk
b3duVW50aWxbdWlkXSA9IG5pbAoJcGxheWVyUmVzZXRCdXN5W3VpZF0gPSBuaWwKZW5kKQoKZm9yIF8sIHBsciBpbiBpcGFpcnMoUGxheWVyczpHZXRQbGF5
ZXJzKCkpIGRvCgl0YXNrLnNwYXduKGxvYWRQbGF5ZXJTZXR0aW5ncywgcGxyKQplbmQKCihodWJTeW5jIDo6IFJlbW90ZUZ1bmN0aW9uKS5PblNlcnZlcklu
dm9rZSA9IGZ1bmN0aW9uKHBscjogUGxheWVyKQoJbG9jYWwgY3VycmVudCA9IHBsYXllclNldHRpbmdzW3Bsci5Vc2VySWRdCglpZiBub3QgY3VycmVudCB0
aGVuCgkJY3VycmVudCA9IGxvYWRQbGF5ZXJTZXR0aW5ncyhwbHIpCgllbmQKCXJldHVybiB7CgkJc2V0dGluZ3MgPSBjdXJyZW50LAoJCXJlc2V0Q29vbGRv
d25SZW1haW5pbmcgPSBtYXRoLm1heCgwLCBtYXRoLmNlaWwoKHBsYXllclJlc2V0Q29vbGRvd25VbnRpbFtwbHIuVXNlcklkXSBvciAwKSAtIG9zLmNsb2Nr
KCkpKSwKCX0KZW5kCgooaHViQWN0aW9uIDo6IFJlbW90ZUV2ZW50KS5PblNlcnZlckV2ZW50OkNvbm5lY3QoZnVuY3Rpb24ocGxyOiBQbGF5ZXIsIGtpbmQ6
IGFueSwgcGF5bG9hZDogYW55KQoJaWYgdHlwZW9mKGtpbmQpIH49ICJzdHJpbmciIHRoZW4KCQlyZXR1cm4KCWVuZAoJbG9jYWwgdWlkID0gcGxyLlVzZXJJ
ZAoJbG9jYWwgY3VycmVudCA9IHBsYXllclNldHRpbmdzW3VpZF0gb3IgY2xvbmVEZWZhdWx0cygpCglwbGF5ZXJTZXR0aW5nc1t1aWRdID0gY3VycmVudAoK
CWlmIGtpbmQgPT0gIlNhdmVTZXR0aW5ncyIgYW5kIHR5cGVvZihwYXlsb2FkKSA9PSAidGFibGUiIHRoZW4KCQlsb2NhbCBtZXJnZWQgPSBzYW5pdGl6ZVNl
dHRpbmdzKHsKCQkJVHdlZW5TcGVlZCA9IGlmIHBheWxvYWQuVHdlZW5TcGVlZCB+PSBuaWwgdGhlbiBwYXlsb2FkLlR3ZWVuU3BlZWQgZWxzZSBjdXJyZW50
LlR3ZWVuU3BlZWQsCgkJCUJyaW5nUmFkaXVzID0gaWYgcGF5bG9hZC5CcmluZ1JhZGl1cyB+PSBuaWwgdGhlbiBwYXlsb2FkLkJyaW5nUmFkaXVzIGVsc2Ug
Y3VycmVudC5CcmluZ1JhZGl1cywKCQkJRmFybUhlaWdodE9mZnNldCA9IGlmIHBheWxvYWQuRmFybUhlaWdodE9mZnNldCB+PSBuaWwgdGhlbiBwYXlsb2Fk
LkZhcm1IZWlnaHRPZmZzZXQgZWxzZSBjdXJyZW50LkZhcm1IZWlnaHRPZmZzZXQsCgkJCUxhbmcgPSBpZiBwYXlsb2FkLkxhbmcgfj0gbmlsIHRoZW4gcGF5
bG9hZC5MYW5nIGVsc2UgY3VycmVudC5MYW5nLAoJCQlCcmluZ0VuYWJsZWQgPSBpZiBwYXlsb2FkLkJyaW5nRW5hYmxlZCB+PSBuaWwgdGhlbiBwYXlsb2Fk
LkJyaW5nRW5hYmxlZCBlbHNlIGN1cnJlbnQuQnJpbmdFbmFibGVkLAoJCQlBY3RpdmVOYXYgPSBpZiBwYXlsb2FkLkFjdGl2ZU5hdiB+PSBuaWwgdGhlbiBw
YXlsb2FkLkFjdGl2ZU5hdiBlbHNlIGN1cnJlbnQuQWN0aXZlTmF2LAoJCQlXaW5kb3dYID0gaWYgcGF5bG9hZC5XaW5kb3dYIH49IG5pbCB0aGVuIHBheWxv
YWQuV2luZG93WCBlbHNlIGN1cnJlbnQuV2luZG93WCwKCQkJV2luZG93WSA9IGlmIHBheWxvYWQuV2luZG93WSB+PSBuaWwgdGhlbiBwYXlsb2FkLldpbmRv
d1kgZWxzZSBjdXJyZW50LldpbmRvd1ksCgkJCUFjdGl2ZU1vZGVzID0gaWYgcGF5bG9hZC5BY3RpdmVNb2RlcyB+PSBuaWwgdGhlbiBwYXlsb2FkLkFjdGl2
ZU1vZGVzIGVsc2UgY3VycmVudC5BY3RpdmVNb2RlcywKCQkJSHViVGl0bGUgPSBpZiBwYXlsb2FkLkh1YlRpdGxlIH49IG5pbCB0aGVuIHBheWxvYWQuSHVi
VGl0bGUgZWxzZSBjdXJyZW50Lkh1YlRpdGxlLAoJCQlIdWJTdWJ0aXRsZSA9IGlmIHBheWxvYWQuSHViU3VidGl0bGUgfj0gbmlsIHRoZW4gcGF5bG9hZC5I
dWJTdWJ0aXRsZSBlbHNlIGN1cnJlbnQuSHViU3VidGl0bGUsCgkJCUh1YkxvZ29JZCA9IGlmIHBheWxvYWQuSHViTG9nb0lkIH49IG5pbCB0aGVuIHBheWxv
YWQuSHViTG9nb0lkIGVsc2UgY3VycmVudC5IdWJMb2dvSWQsCgkJCURpc2NvcmRJbnZpdGUgPSBpZiBwYXlsb2FkLkRpc2NvcmRJbnZpdGUgfj0gbmlsIHRo
ZW4gcGF5bG9hZC5EaXNjb3JkSW52aXRlIGVsc2UgY3VycmVudC5EaXNjb3JkSW52aXRlLAoJCX0pCgkJcGxheWVyU2V0dGluZ3NbdWlkXSA9IG1lcmdlZAoJ
CXBsYXllckRpcnR5W3VpZF0gPSB0cnVlCgkJYXBwbHlBdHRyaWJ1dGVzKHBsciwgbWVyZ2VkKQoKCWVsc2VpZiBraW5kID09ICJTYXZlTmF2IiBhbmQgdHlw
ZW9mKHBheWxvYWQpID09ICJ0YWJsZSIgdGhlbgoJCWxvY2FsIG5leHROYXYgPSBzYW5pdGl6ZU5hdihwYXlsb2FkLkFjdGl2ZU5hdikKCQlpZiBjdXJyZW50
LkFjdGl2ZU5hdiB+PSBuZXh0TmF2IHRoZW4KCQkJY3VycmVudC5BY3RpdmVOYXYgPSBuZXh0TmF2CgkJCXBsYXllckRpcnR5W3VpZF0gPSB0cnVlCgkJCXBs
cjpTZXRBdHRyaWJ1dGUoIkh1Yl9BY3RpdmVOYXYiLCBuZXh0TmF2KQoJCWVuZAoKCWVsc2VpZiBraW5kID09ICJTYXZlV2luZG93UG9zIiBhbmQgdHlwZW9m
KHBheWxvYWQpID09ICJ0YWJsZSIgdGhlbgoJCWlmIHR5cGVvZihwYXlsb2FkLngpID09ICJudW1iZXIiIGFuZCB0eXBlb2YocGF5bG9hZC55KSA9PSAibnVt
YmVyIiB0aGVuCgkJCWN1cnJlbnQuV2luZG93WCA9IG1hdGguY2xhbXAobWF0aC5mbG9vcihwYXlsb2FkLnggKyAwLjUpLCAwLCA0MDAwKQoJCQljdXJyZW50
LldpbmRvd1kgPSBtYXRoLmNsYW1wKG1hdGguZmxvb3IocGF5bG9hZC55ICsgMC41KSwgMCwgNDAwMCkKCQkJcGxheWVyRGlydHlbdWlkXSA9IHRydWUKCQkJ
cGxyOlNldEF0dHJpYnV0ZSgiSHViX1dpbmRvd1giLCBjdXJyZW50LldpbmRvd1gpCgkJCXBscjpTZXRBdHRyaWJ1dGUoIkh1Yl9XaW5kb3dZIiwgY3VycmVu
dC5XaW5kb3dZKQoJCWVuZAoKCWVsc2VpZiBraW5kID09ICJTYXZlQWN0aXZlTW9kZXMiIGFuZCB0eXBlb2YocGF5bG9hZCkgPT0gInRhYmxlIiB0aGVuCgkJ
bG9jYWwgbW9kZXMgPSBzYW5pdGl6ZU1vZGVzKHBheWxvYWQubW9kZXMpCgkJY3VycmVudC5BY3RpdmVNb2RlcyA9IG1vZGVzCgkJcGxheWVyRGlydHlbdWlk
XSA9IHRydWUKCQlwbHI6U2V0QXR0cmlidXRlKCJIdWJfQWN0aXZlTW9kZXMiLCB0YWJsZS5jb25jYXQobW9kZXMsICIsIikpCgoJZWxzZWlmIGtpbmQgPT0g
IlJlc2V0U2V0dGluZ3MiIHRoZW4KCQlsb2NhbCBub3cgPSBvcy5jbG9jaygpCgkJbG9jYWwgY2RVbnRpbCA9IHBsYXllclJlc2V0Q29vbGRvd25VbnRpbFt1
aWRdIG9yIDAKCQlpZiBwbGF5ZXJSZXNldEJ1c3lbdWlkXSB0aGVuCgkJCShodWJBY3Rpb24gOjogUmVtb3RlRXZlbnQpOkZpcmVDbGllbnQocGxyLCAiUmVz
ZXRCdXN5Iiwge30pCgkJCXJldHVybgoJCWVuZAoJCWlmIGNkVW50aWwgPiBub3cgdGhlbgoJCQkoaHViQWN0aW9uIDo6IFJlbW90ZUV2ZW50KTpGaXJlQ2xp
ZW50KHBsciwgIlJlc2V0Q29vbGRvd24iLCB7CgkJCQlyZW1haW5pbmdTZWMgPSBtYXRoLm1heCgxLCBtYXRoLmNlaWwoY2RVbnRpbCAtIG5vdykpLAoJCQl9
KQoJCQlyZXR1cm4KCQllbmQKCgkJcGxheWVyUmVzZXRCdXN5W3VpZF0gPSB0cnVlCgkJKGh1YkFjdGlvbiA6OiBSZW1vdGVFdmVudCk6RmlyZUNsaWVudChw
bHIsICJSZXNldEJ1c3kiLCB7fSkKCgkJbG9jYWwgZGVmYXVsdHMgPSBjbG9uZURlZmF1bHRzKCkKCQlwbGF5ZXJTZXR0aW5nc1t1aWRdID0gZGVmYXVsdHMK
CQlhcHBseUF0dHJpYnV0ZXMocGxyLCBkZWZhdWx0cykKCgkJbG9jYWwgc3RvcmVPayA9IHRydWUKCQlpZiBzZXR0aW5nc1N0b3JlIHRoZW4KCQkJbG9jYWwg
a2V5ID0gInVfIiAuLiB0b3N0cmluZyh1aWQpCgkJCXN0b3JlT2sgPSBwY2FsbChmdW5jdGlvbigpCgkJCQlzZXR0aW5nc1N0b3JlOlJlbW92ZUFzeW5jKGtl
eSkKCQkJZW5kKQoJCWVuZAoKCQlwbGF5ZXJSZXNldENvb2xkb3duVW50aWxbdWlkXSA9IG9zLmNsb2NrKCkgKyBSRVNFVF9DT09MRE9XTl9TRUMKCQlwbGF5
ZXJSZXNldEJ1c3lbdWlkXSA9IGZhbHNlCgkJcGxheWVyRGlydHlbdWlkXSA9IG5vdCBzdG9yZU9rCgoJCWVucXVldWVBdWRpdCh1aWQsICJSZXNldFNldHRp
bmdzIiwgeyBvayA9IHN0b3JlT2sgfSkKCQkoaHViQWN0aW9uIDo6IFJlbW90ZUV2ZW50KTpGaXJlQ2xpZW50KHBsciwgIlNldHRpbmdzUmVzZXQiLCB7IHNl
dHRpbmdzID0gZGVmYXVsdHMgfSkKCQkoaHViQWN0aW9uIDo6IFJlbW90ZUV2ZW50KTpGaXJlQ2xpZW50KHBsciwgIlJlc2V0RG9uZSIsIHsKCQkJb2sgPSBz
dG9yZU9rLAoJCQljb29sZG93blNlYyA9IFJFU0VUX0NPT0xET1dOX1NFQywKCQl9KQoKCWVsc2VpZiBraW5kID09ICJMb2dNb2RlIiBhbmQgdHlwZW9mKHBh
eWxvYWQpID09ICJ0YWJsZSIgdGhlbgoJCWVucXVldWVBdWRpdCh1aWQsICJMb2dNb2RlIiwgewoJCQltb2RlID0gdG9zdHJpbmcocGF5bG9hZC5tb2RlIG9y
ICJOb25lIiksCgkJCWVuYWJsZWQgPSBwYXlsb2FkLmVuYWJsZWQgPT0gdHJ1ZSwKCQl9KQoJZW5kCmVuZCkK