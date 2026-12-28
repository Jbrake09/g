local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")
local localPlayer = Players.LocalPlayer
local Camera = workspace.CurrentCamera

local CONFIG = {
    MaxDistance = 1000,
    AimPart = "Head",
    Enabled = false,
}

local Corporation = {
    ["Specialized Response Squad"] = true,
    ["Facility Security"] = true,
    ["Facility Intelligence"] = true,
    ["Facility Administration"] = true,
    ["Facility Director"] = true,
}
local Hostile = { ["Patient"] = true, ["Hostile Forces"] = true }
local Neutral = { ["Zeta Labs"] = true, ["Medical Staff"] = true, ["Technical Staff"] = true }

-- FIXED: Instance:HasTag does not exist. Use CollectionService:HasTag.
local function hasTag(inst, tag)
    if not inst then return false end
    local ok, res = pcall(function()
        return CollectionService:HasTag(inst, tag)
    end)
    return ok and res == true
end

local function isMutant(player)
    local c = player.Character
    return c and c:GetAttribute("IsMutant") == true
end

local function isValidTarget(player)
    if player == localPlayer or not player.Character then return false end
    if isMutant(player) then return true end
    if hasTag(player.Character, "Protected") then return false end
    if hasTag(player.Character, "GlobalTraitor") then return true end

    local lt = localPlayer.Team and localPlayer.Team.Name
    local tt = player.Team and player.Team.Name
    if not lt or not tt then return false end

    if Corporation[lt] then
        if Hostile[tt] then return true end
        if Neutral[tt] then
            if (tt == "Medical Staff" or tt == "Technical Staff") and hasTag(player.Character, "Traitor") then
                return true
            end
            if tt == "Zeta Labs" then
                local c = player.Character
                local bp = player:FindFirstChild("Backpack")
                for _, cont in ipairs({ c, bp }) do
                    if cont then
                        for _, tool in ipairs(cont:GetChildren()) do
                            if tool:IsA("Tool") and tool:GetAttribute("IsWeapon") == true then
                                return true
                            end
                        end
                    end
                end
            end
        end
    end

    if Hostile[lt] then
        if Corporation[tt] or Neutral[tt] then return true end
    end

    if Neutral[lt] then
        if Hostile[tt] or Corporation[tt] then return true end
    end

    return false
end

local function isPartIgnored(part)
    return hasTag(part, "WeaponIgnore")
end

local function isVisible(targetPart)
    local char = localPlayer.Character
    if not char then return true end
    local rp = RaycastParams.new()
    rp.FilterDescendantsInstances = { char, Camera }
    rp.FilterType = Enum.RaycastFilterType.Exclude
    local dir = targetPart.Position - Camera.CFrame.Position
    local r = workspace:Raycast(Camera.CFrame.Position, dir, rp)
    if not r then return true end
    if isPartIgnored(r.Instance) then return true end
    return r.Instance:IsDescendantOf(targetPart.Parent)
end

local function getNearestTarget(cameraPos)
    local best, bestDist = nil, math.huge
    local mousePos = UserInputService:GetMouseLocation()
    for _, plr in ipairs(Players:GetPlayers()) do
        if isValidTarget(plr) then
            local part = plr.Character:FindFirstChild(CONFIG.AimPart) or plr.Character:FindFirstChild("Head")
            if part and not isPartIgnored(part) then
                local worldDist = (part.Position - cameraPos).Magnitude
                if worldDist <= CONFIG.MaxDistance then
                    local screenPos, onScreen = Camera:WorldToViewportPoint(part.Position)
                    if onScreen and isVisible(part) then
                        local d = (Vector2.new(screenPos.X, screenPos.Y) - mousePos).Magnitude
                        if d < bestDist then
                            bestDist = d
                            best = part
                        end
                    end
                end
            end
        end
    end
    return best
end

local AA = nil
local origAdjust = nil

local function start()
    if AA then return end
    local m = localPlayer:FindFirstChildOfClass("PlayerScripts")
    for _, n in ipairs({"ClientCombatController", "Modules", "AddOns", "AimAssist"}) do
        m = m and m:FindFirstChild(n)
    end
    if not m then
        warn("[SilentAim] AimAssist module not found")
        return
    end
    local ok, r = pcall(require, m)
    if not ok or not r or type(r.AdjustShotDirection) ~= "function" then
        warn("[SilentAim] AimAssist module invalid")
        return
    end
    AA = r
    origAdjust = AA.AdjustShotDirection
    CONFIG.Enabled = true
    AA.AdjustShotDirection = function(cameraPos, lookDir, muzzlePos)
        if not CONFIG.Enabled then return origAdjust(cameraPos, lookDir, muzzlePos) end
        local t = getNearestTarget(cameraPos)
        if t then return (t.Position - cameraPos).Unit end
        return origAdjust(cameraPos, lookDir, muzzlePos)
    end
end

local function stop()
    CONFIG.Enabled = false
    if AA and origAdjust then
        AA.AdjustShotDirection = origAdjust
    end
    AA = nil
    origAdjust = nil
end

local function set(key, value)
    if CONFIG[key] ~= nil then
        CONFIG[key] = value
    end
end

return {
    Start = start,
    Stop = stop,
    Set = set,
    Config = CONFIG,
}
