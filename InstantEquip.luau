local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local EQUIP_KEYS = {
    "EquipTime",
    "EquipDelay",
    "EquipDelaySeconds",
    "EquipDuration",
    "EquipGrace",
    "EquipCooldown",
    "EquipCooldownSeconds",
    "EquipGraceSeconds",
    "NumberKeyUnequipGraceAfterEquipSeconds",
}

local UNEQUIP_KEYS = {
    "UnequipTime",
    "DequipTime",
    "UnequipDelay",
    "UnequipDelaySeconds",
    "UnequipDuration",
    "UnequipGrace",
    "UnequipCooldown",
    "UnequipCooldownSeconds",
    "UnequipGraceSeconds",
    "DequipDelay",
    "DequipDuration",
    "DequipGrace",
    "DequipCooldown",
    "NumberKeyUnequipGraceAfterEnableSeconds",
}

local mode = "Both" -- "Equip" | "Unequip" | "Both"
local running = false
local heartbeatConn = nil
local valueConns = {}

local function tryRequire(inst)
    if not inst then return nil end
    local ok, res = pcall(require, inst)
    if not ok then return nil end
    return res
end

local function keysForCurrentMode()
    if mode == "Equip" then return EQUIP_KEYS end
    if mode == "Unequip" then return UNEQUIP_KEYS end
    local both = {}
    for _, k in ipairs(EQUIP_KEYS) do table.insert(both, k) end
    for _, k in ipairs(UNEQUIP_KEYS) do table.insert(both, k) end
    return both
end

local function patchTable(root, keys, visited)
    if type(root) ~= "table" then return 0 end
    visited = visited or {}
    if visited[root] then return 0 end
    visited[root] = true

    local count = 0
    for k, v in pairs(root) do
        for _, targetKey in ipairs(keys) do
            if k == targetKey and type(v) == "number" then
                if rawget(root, k) ~= 0 then
                    rawset(root, k, 0)
                    count += 1
                end
                break
            end
        end
        if type(v) == "table" and v ~= root then
            count += patchTable(v, keys, visited)
        end
    end
    return count
end

local function patchValueObjects(keys)
    local count = 0
    local containers = {
        player.PlayerGui,
        player.PlayerScripts,
    }
    for _, root in ipairs(containers) do
        if root then
            for _, d in ipairs(root:GetDescendants()) do
                if d:IsA("ValueBase") then
                    for _, key in ipairs(keys) do
                        if d.Name == key and type(d.Value) == "number" and d.Value ~= 0 then
                            pcall(function() d.Value = 0 end)
                            count += 1
                            break
                        end
                    end
                end
                if d:IsA("Instance") then
                    pcall(function()
                        for _, key in ipairs(keys) do
                            local attr = d:GetAttribute(key)
                            if type(attr) == "number" and attr ~= 0 then
                                d:SetAttribute(key, 0)
                                count += 1
                                break
                            end
                        end
                    end)
                end
            end
        end
    end
    return count
end

local function getCombat()
    local ccc = player.PlayerScripts:FindFirstChild("ClientCombatController")
    local modules = ccc and ccc:FindFirstChild("Modules")
    local weapons = modules and modules:FindFirstChild("Weapons")
    local combatMod = weapons and weapons:FindFirstChild("Combat")
    if not combatMod then return nil end
    local ok, combat = pcall(require, combatMod)
    if not ok or type(combat) ~= "table" then return nil end
    return combat
end

local function patchCombatOnce(combat, keys)
    local total = 0
    if combat.context and type(combat.context) == "table" then
        total += patchTable(combat.context, keys)
    end
    if combat.CachedStaticWeaponModuleDataPerWeaponModuleName then
        total += patchTable(combat.CachedStaticWeaponModuleDataPerWeaponModuleName, keys)
    end
    if combat.CurrentWeapons then
        for _, weapon in pairs(combat.CurrentWeapons) do
            if type(weapon) == "table" then
                if weapon.Data then total += patchTable(weapon.Data, keys) end
                total += patchTable(weapon, keys)
            end
        end
    end
    if combat._context and type(combat._context) == "table" then
        total += patchTable(combat._context, keys)
    end
    return total
end

local function patchBackpackConfig(keys)
    local count = 0
    local bp = player.PlayerGui:FindFirstChild("Backpack")
    if not bp then return 0 end
    local handler = bp:FindFirstChild("BackpackHandlerClient")
    local modules = handler and handler:FindFirstChild("Modules")
    if not modules then return 0 end
    for _, child in ipairs(modules:GetChildren()) do
        local res = tryRequire(child)
        if type(res) == "table" then
            count += patchTable(res, keys)
        end
    end
    return count
end

local function start(newMode)
    mode = newMode or mode or "Both"
    if running then
        -- restart with new mode
        if heartbeatConn then
            heartbeatConn:Disconnect()
            heartbeatConn = nil
        end
        running = false
    end
    running = true

    local keys = keysForCurrentMode()

    local initial = 0
    initial += patchBackpackConfig(keys)
    initial += patchValueObjects(keys)

    local combat = getCombat()
    if combat then
        initial += patchCombatOnce(combat, keys)
    end

    print("[InstantEquip] Initial patch (" .. mode .. "):", initial)

    heartbeatConn = RunService.Heartbeat:Connect(function()
        if not running then return end
        local currentKeys = keysForCurrentMode()

        local c = combat or getCombat()
        if c then
            patchCombatOnce(c, currentKeys)
        end
    end)

    task.spawn(function()
        local tries = 0
        while not combat and tries < 80 do
            task.wait(0.25)
            tries += 1
            combat = getCombat()
        end
        if combat then
            patchCombatOnce(combat, keys)
            print("[InstantEquip] Combat module found and patched (" .. mode .. ").")
        else
            warn("[InstantEquip] Combat module not found.")
        end
    end)
end

local function stop()
    running = false
    if heartbeatConn then
        heartbeatConn:Disconnect()
        heartbeatConn = nil
    end
end

local function set(key, value)
    if key == "Mode" then
        mode = value
    end
end

return {
    Start = start,
    Stop = stop,
    Set = set,
    Mode = function() return mode end,
}
