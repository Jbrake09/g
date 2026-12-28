local ReplicatedStorage = game:GetService("ReplicatedStorage")

local oldNamecall = nil
local FallDamageRemote = nil

local function start()
    if oldNamecall then return end
    FallDamageRemote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("FallDamage")
    oldNamecall = hookmetamethod(game, "__namecall", function(self, ...)
        local method = getnamecallmethod()
        if self == FallDamageRemote and method == "FireServer" then
            return nil
        end
        return oldNamecall(self, ...)
    end)
end

local function stop()
    if oldNamecall then
        hookmetamethod(game, "__namecall", oldNamecall)
        oldNamecall = nil
    end
    FallDamageRemote = nil
end

return {
    Start = start,
    Stop = stop,
}
