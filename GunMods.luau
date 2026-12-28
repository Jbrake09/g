local CONFIG = {
    InfiniteAmmo = true,
    NoSpread = true,
    NoRecoil = true,
    NumberBullets = 10,
    RPM = 0,
    AutoBurst = false,
    ZeroFireDelay = false,
}

local RunService = game:GetService("RunService")
local PlayerScripts = game.Players.LocalPlayer.PlayerScripts
local Combat = require(PlayerScripts:WaitForChild("ClientCombatController").Modules.Weapons.Combat)

local connection = nil

local function start()
    if connection then return end
    connection = RunService.Heartbeat:Connect(function()
        local gun = Combat.CurrentWeapon
        if not gun then return end

        if CONFIG.InfiniteAmmo and gun.Ammo and gun.ClipSize then
            gun.Ammo = gun.ClipSize
        end
        if CONFIG.NoSpread and gun.Data then
            gun.Data.SpreadRadius = 0
        end
        if CONFIG.NoRecoil and gun.Data then
            gun.Data.CamRecoilMin = Vector3.zero
            gun.Data.CamRecoilMax = Vector3.zero
        end
        if CONFIG.NumberBullets and CONFIG.NumberBullets > 0 and gun.CombatType == "Gun" then
            gun.NumberBullets = CONFIG.NumberBullets
        end
        if CONFIG.RPM and CONFIG.RPM > 0 then
            local d = 60 / CONFIG.RPM
            gun.FireDelaySeconds = d
            if gun.FireBurstDelaySeconds then gun.FireBurstDelaySeconds = d end
            if gun.FireBurstCooldownDelaySeconds then gun.FireBurstCooldownDelaySeconds = d end
        end
        if CONFIG.AutoBurst then
            local toolRef = gun.Tool or gun.Instance or gun.Object
            if toolRef and Combat._context and Combat._context.FireModes then
                Combat._context.FireModes[toolRef] = "Auto"
            end
        end
        if CONFIG.ZeroFireDelay then
            gun.FireDelaySeconds = 0
            if gun.FireBurstDelaySeconds then gun.FireBurstDelaySeconds = 0 end
            if gun.FireBurstCooldownDelaySeconds then gun.FireBurstCooldownDelaySeconds = 0 end
        end
    end)
end

local function stop()
    if connection then
        connection:Disconnect()
        connection = nil
    end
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
