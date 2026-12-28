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

local function patchValues(mode)
    local bp = player.PlayerGui:FindFirstChild("Backpack")
    if bp then
        local handler = bp:FindFirstChild("BackpackHandlerClient")
        local modules = handler and handler:FindFirstChild("Modules")
        local cfgMod = modules and modules:FindFirstChild("Configuration")
        local res = tryRequire(cfgMod)
        if type(res) == "table" then
            if mode == "Equip" or mode == "Both" then
                findAndSet(res, "NumberKeyUnequipGraceAfterEquipSeconds", 0)
            end
            if mode == "Unequip" or mode == "Both" then
                findAndSet(res, "NumberKeyUnequipGraceAfterEnableSeconds", 0)
            end
        end
    end

    if bp then
        for _, d in ipairs(bp:GetDescendants()) do
            if d:IsA("ValueBase") then
                if (mode == "Equip" or mode == "Both") and d.Name == "NumberKeyUnequipGraceAfterEquipSeconds" then
                    pcall(function() d.Value = 0 end)
                end
                if (mode == "Unequip" or mode == "Both") and d.Name == "NumberKeyUnequipGraceAfterEnableSeconds" then
                    pcall(function() d.Value = 0 end)
                end
            end
        end
    end
end

local function patchWeapons(mode)
    local ccc = player.PlayerScripts:FindFirstChild("ClientCombatController")
    if not ccc then return end
    local weapons = ccc:FindFirstChild("Modules") and ccc.Modules:FindFirstChild("Weapons")
    local combatMod = weapons and weapons:FindFirstChild("Combat")
    if not combatMod then return end
    local ok, combat = pcall(require, combatMod)
    if not ok or not combat then return end

    task.spawn(function()
        local tries = 0
        while (not combat.context or not combat.CurrentWeapons) and tries < 80 do
            task.wait(0.25)
            tries += 1
        end

        local count = 0
        local function modify(data)
            if type(data) ~= "table" then return end
            if mode == "Equip" or mode == "Both" then
                if data.EquipTime ~= nil then
                    data.EquipTime = 0
                    count += 1
                end
            end
            if mode == "Unequip" or mode == "Both" then
                if data.UnequipTime ~= nil then
                    data.UnequipTime = 0
                    count += 1
                end
                if data.DequipTime ~= nil then
                    data.DequipTime = 0
                    count += 1
                end
            end
        end

        if combat.context and combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName then
            for _, data in pairs(combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName) do
                modify(data)
            end
        end
        if combat.CurrentWeapons then
            for _, weapon in pairs(combat.CurrentWeapons) do
                modify(weapon.Data)
            end
        end
        print("[InstantEquip] Modified (" .. mode .. "):", count)
    end)
end

local function start(mode)
    mode = mode or "Both"
    patchValues(mode)
    patchWeapons(mode)
end

local function stop() end

return {
    Start = start,
    Stop = stop,
}
