local Players = game:GetService("Players")
local player = Players.LocalPlayer

local function tryRequire(inst)
    if not inst then return nil end
    local ok, res = pcall(require, inst)
    if not ok then return nil end
    return res
end

local function findAndSet(root, key, value)
    if type(root) ~= "table" then return end
    for k, v in pairs(root) do
        if k == key then
            rawset(root, k, value)
        elseif type(v) == "table" and v ~= root then
            findAndSet(v, key, value)
        end
    end
end

local function start()
    local bp = player.PlayerGui:FindFirstChild("Backpack")
    if bp then
        local handler = bp:FindFirstChild("BackpackHandlerClient")
        local modules = handler and handler:FindFirstChild("Modules")
        local cfgMod = modules and modules:FindFirstChild("Configuration")
        local res = tryRequire(cfgMod)
        if type(res) == "table" then
            findAndSet(res, "NumberKeyUnequipGraceAfterEquipSeconds", 0)
            findAndSet(res, "NumberKeyUnequipGraceAfterEnableSeconds", 0)
        end
    end

    local ccc = player.PlayerScripts:WaitForChild("ClientCombatController")
    local combatMod = ccc.Modules.Weapons:WaitForChild("Combat")
    local ok, combat = pcall(require, combatMod)
    if not ok or not combat then
        warn("[InstantEquip] Combat require failed")
        return
    end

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
        print("[InstantEquip] Modified:", count)
    end)
end

local function stop() end

return {
    Start = start,
    Stop = stop,
}
