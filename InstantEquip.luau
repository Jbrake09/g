local Players = game:GetService("Players")
local player = Players.LocalPlayer

local CONFIG = {
    Equip = true,
    Unequip = true,
}

local function applyEquip()
    if not CONFIG.Equip then return end
    local modules = player.PlayerScripts:WaitForChild("ClientCombatController"):WaitForChild("Modules")
    local combat = require(modules.Weapons.Combat)
    task.spawn(function()
        local tries = 0
        while (not combat.context or not combat.CurrentWeapons) and tries < 80 do
            task.wait(0.25)
            tries += 1
        end
        local count = 0
        local function instant(data)
            if type(data) == "table" and data.EquipTime ~= nil then
                data.EquipTime = nil
                count += 1
            end
        end
        if combat.context and combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName then
            for _, data in pairs(combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName) do
                instant(data)
            end
        end
        if combat.CurrentWeapons then
            for _, weapon in pairs(combat.CurrentWeapons) do
                instant(weapon.Data)
            end
        end
        print("[INSTANT EQUIP] Modified:", count)
    end)
end

local function applyUnequip()
    if not CONFIG.Unequip then return end
    local modules = player.PlayerGui:WaitForChild("Backpack"):WaitForChild("BackpackHandlerClient"):WaitForChild("Modules")
    local config = require(modules.Configuration)
    config.NumberKeyUnequipGraceAfterEquipSeconds = 0
    config.NumberKeyUnequipGraceAfterEnableSeconds = 0
    print("[INSTANT UNEQUIP] Applied")
end

local function start()
    applyUnequip()
    applyEquip()
end

local function stop()
    CONFIG.Equip = false
    CONFIG.Unequip = false
end

local function set(k, v)
    if CONFIG[k] ~= nil then CONFIG[k] = v end
end

return {
    Start = start,
    Stop = stop,
    Set = set,
    Config = CONFIG,
}
