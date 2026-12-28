local Players = game:GetService("Players")
local player = Players.LocalPlayer

local CONFIG = {
    InstantEquip = true,
    InstantUnequip = true,
}

local combatRef = nil
local origFireFunc = nil
local patchedValues = false
local patchedAttributes = false

local function tryRequire(inst)
    if not inst then return nil end
    local ok, res = pcall(require, inst)
    if not ok then return nil end
    return res
end

local function findAndSet(root, key, value)
    if type(root) ~= "table" then return end
    for k, v in pairs(root) do
        if k == key and type(v) == "number" then
            rawset(root, k, value)
        elseif type(v) == "table" and v ~= root then
            findAndSet(v, key, value)
        end
    end
end

local function patchBackpackOnce()
    if patchedValues then return end
    patchedValues = true
    local bp = player.PlayerGui:FindFirstChild("Backpack")
    if not bp then return end
    local handler = bp:FindFirstChild("BackpackHandlerClient")
    local modules = handler and handler:FindFirstChild("Modules")
    local cfg = modules and modules:FindFirstChild("Configuration")
    local res = tryRequire(cfg)
    if type(res) == "table" then
        if CONFIG.InstantEquip then
            findAndSet(res, "NumberKeyUnequipGraceAfterEquipSeconds", 0)
        end
        if CONFIG.InstantUnequip then
            findAndSet(res, "NumberKeyUnequipGraceAfterEnableSeconds", 0)
        end
    end
end

local function patchAttributesOnce()
    if patchedAttributes then return end
    patchedAttributes = true
    local bp = player.PlayerGui:FindFirstChild("Backpack")
    if not bp then return end
    for _, d in ipairs(bp:GetDescendants()) do
        if d:IsA("ValueBase") then
            if CONFIG.InstantEquip and d.Name == "NumberKeyUnequipGraceAfterEquipSeconds" then
                pcall(function() d.Value = 0 end)
            end
            if CONFIG.InstantUnequip and d.Name == "NumberKeyUnequipGraceAfterEnableSeconds" then
                pcall(function() d.Value = 0 end)
            end
        end
        if d:IsA("Instance") then
            pcall(function()
                if CONFIG.InstantEquip and d:GetAttribute("NumberKeyUnequipGraceAfterEquipSeconds") ~= nil then
                    d:SetAttribute("NumberKeyUnequipGraceAfterEquipSeconds", 0)
                end
                if CONFIG.InstantUnequip and d:GetAttribute("NumberKeyUnequipGraceAfterEnableSeconds") ~= nil then
                    d:SetAttribute("NumberKeyUnequipGraceAfterEnableSeconds", 0)
                end
            end)
        end
    end
end

local function patchWeaponData(combat)
    if not combat then return end
    local function patchTable(data)
        if type(data) ~= "table" then return end
        if CONFIG.InstantEquip and data.EquipTime ~= nil then
            data.EquipTime = 0
        end
        if CONFIG.InstantUnequip then
            if data.UnequipTime ~= nil then data.UnequipTime = 0 end
            if data.DequipTime ~= nil then data.DequipTime = 0 end
        end
    end
    if combat.context and combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName then
        for _, data in pairs(combat.context.CachedStaticWeaponModuleDataPerWeaponModuleName) do
            patchTable(data)
        end
    end
    if combat.CurrentWeapons then
        for _, weapon in pairs(combat.CurrentWeapons) do
            if type(weapon) == "table" then
                patchTable(weapon.Data)
                patchTable(weapon)
            end
        end
    end
    if combat._context then
        patchTable(combat._context)
    end
end

local function getCombat()
    if combatRef then return combatRef end
    local ccc = player.PlayerScripts:FindFirstChild("ClientCombatController")
    local modules = ccc and ccc:FindFirstChild("Modules")
    local weapons = modules and modules:FindFirstChild("Weapons")
    local combatMod = weapons and weapons:FindFirstChild("Combat")
    if not combatMod then return nil end
    local ok, combat = pcall(require, combatMod)
    if ok and type(combat) == "table" then
        combatRef = combat
        return combat
    end
    return nil
end

local function hookCurrentWeapon()
    local combat = getCombat()
    if not combat then return end
    if origFireFunc then return end

    local mt = getmetatable(combat)
    if type(mt) == "table" and type(combat.__index) == "table" then
    end

    if combat.CurrentWeapon ~= nil then
        patchWeaponData(combat)
    end
end

local function start(mode)
    if mode == "Equip" then
        CONFIG.InstantEquip = true
        CONFIG.InstantUnequip = false
    elseif mode == "Unequip" then
        CONFIG.InstantEquip = false
        CONFIG.InstantUnequip = true
    else
        CONFIG.InstantEquip = true
        CONFIG.InstantUnequip = true
    end

    patchedValues = false
    patchedAttributes = false

    patchBackpackOnce()
    patchAttributesOnce()

    local combat = getCombat()
    if combat then
        patchWeaponData(combat)
    end

    task.spawn(function()
        local tries = 0
        while not combat and tries < 80 do
            task.wait(0.25)
            tries += 1
            combat = getCombat()
        end
        if combat then
            patchWeaponData(combat)
            print("[InstantEquip] Patched (" .. mode .. ")")
        end
    end)
end

local function stop()
    CONFIG.InstantEquip = false
    CONFIG.InstantUnequip = false
end

local function set(key, value)
    if CONFIG[key] ~= nil then CONFIG[key] = value end
end

return {
    Start = start,
    Stop = stop,
    Set = set,
    Config = CONFIG,
}
