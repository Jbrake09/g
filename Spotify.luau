local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")

local CONFIG = {
    UserID = "1024755481752899604",
    ShowPrints = false,
}

local State = {
    CurrentSong = "",
    IsFetching = false,
    CurrentSound = nil,
    SongStartTime = 0,
    IsPlaying = false,
    NormalVolume = 3,
    DuckedVolume = 0.1,
    CurrentSpeakerPart = nil,
    MainLoop = nil,
    SpeakerLoop = nil,
    DuckLoop = nil,
}

local function printMsg(msg)
    if CONFIG.ShowPrints then print(msg) end
end

local function getRequestFunc()
    local env = getfenv()
    if env.syn and env.syn.request then return env.syn.request end
    if env.http_request then return env.http_request end
    if env.request then return env.request end
    return nil
end

local function getNearestSpeaker()
    local speakers = CollectionService:GetTagged("FacilitySpeakers")
    local char = Players.LocalPlayer.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hrp or #speakers == 0 then return nil end
    local nearest, shortestDist = nil, math.huge
    for _, spk in ipairs(speakers) do
        local spkPart = nil
        if spk:IsA("BasePart") then spkPart = spk
        elseif spk:IsA("Model") then
            spkPart = spk.PrimaryPart or spk:FindFirstChild("SpeakerHandle") or spk:FindFirstChildWhichIsA("BasePart")
        end
        if spkPart and spkPart:IsA("BasePart") and spkPart.Parent ~= nil then
            local dist = (hrp.Position - spkPart.Position).Magnitude
            if dist < shortestDist then
                shortestDist = dist
                nearest = spkPart
            end
        end
    end
    return nearest
end

local function stopAudio()
    if State.CurrentSound then
        State.CurrentSound:Stop()
        State.CurrentSound:Destroy()
        State.CurrentSound = nil
    end
    if State.CurrentSpeakerPart and State.CurrentSpeakerPart.Parent ~= nil then
        for _, child in ipairs(State.CurrentSpeakerPart:GetChildren()) do
            if child:IsA("AudioEmitter") or child:IsA("Wire") then child:Destroy() end
        end
    end
    State.CurrentSpeakerPart = nil
    State.IsPlaying = false
end

local function playLocalFile(fileName, startTimeSeconds)
    local success, assetId = pcall(function() return getcustomasset(fileName) end)
    if not success or not assetId then return end
    stopAudio()
    local sound = Instance.new("Sound")
    sound.Name = "CustomSpotifySpeaker"
    sound.SoundId = assetId
    sound.Volume = State.NormalVolume
    sound.RollOffMaxDistance = 150
    sound.RollOffMinDistance = 10
    local initialSpeaker = getNearestSpeaker()
    if initialSpeaker then
        sound.Parent = initialSpeaker
        State.CurrentSpeakerPart = initialSpeaker
        local emitter = Instance.new("AudioEmitter"); emitter.Parent = initialSpeaker
        local wire = Instance.new("Wire"); wire.SourceInstance = sound; wire.TargetInstance = emitter; wire.Parent = sound
    else
        sound.Parent = workspace
    end
    State.CurrentSound = sound
    State.IsPlaying = true
    task.spawn(function()
        local timeout = 0
        while not sound.IsLoaded and timeout < 15 do task.wait(1); timeout += 1 end
        if sound.IsLoaded then
            sound.TimePosition = startTimeSeconds
            sound:Play()
            State.SongStartTime = tick() - startTimeSeconds
            printMsg("[Spotify] PLAYING at " .. math.floor(startTimeSeconds) .. "s")
        end
    end)
end

local function downloadSong(songName, artist)
    local searchUrl = "https://www.youtube.com/results?search_query=" .. HttpService:UrlEncode(songName .. " " .. artist)
    local searchResponse = game:HttpGet(searchUrl)
    local videoId = string.match(searchResponse, 'watch%?v=([%w_-]+)')
    if not videoId then return nil end
    local cacheFileName = "BSZCache/" .. videoId .. ".wav"
    if isfile(cacheFileName) then return cacheFileName end
    local videoUrl = "https://www.youtube.com/watch?v=" .. videoId
    local reqFunc = getRequestFunc()
    if not reqFunc then return nil end
    local postBody = HttpService:JSONEncode({ url = videoUrl, format = "mp3", quality = 192, authorized = true })
    local postSuccess, postRes = pcall(function()
        return reqFunc({ Url = "https://jailbreak.wtf/api/download", Method = "POST", Headers = { ["Content-Type"] = "application/json" }, Body = postBody })
    end)
    if not postSuccess or (postRes.StatusCode ~= 202 and postRes.StatusCode ~= 200) then return nil end
    local jobData = HttpService:JSONDecode(postRes.Body)
    local filePath = nil
    if jobData.state == "ready" and jobData.file then
        filePath = jobData.file
    elseif jobData.state == "processing" and jobData.status then
        local statusUrl = "https://jailbreak.wtf" .. jobData.status
        for i = 1, 60 do
            task.wait(1)
            local pollSuccess, pollRes = pcall(function() return reqFunc({ Url = statusUrl, Method = "GET" }) end)
            if not pollSuccess then break end
            if pollRes.StatusCode == 202 then
                -- continue
            elseif pollRes.StatusCode == 200 then
                local pollData = HttpService:JSONDecode(pollRes.Body)
                if pollData.state == "ready" and pollData.file then
                    filePath = pollData.file
                    break
                end
            else break end
        end
    end
    if not filePath then return nil end
    local fileSuccess, fileRes = pcall(function()
        return reqFunc({ Url = "https://jailbreak.wtf" .. filePath, Method = "GET" })
    end)
    if fileSuccess and fileRes.Body and #fileRes.Body > 10000 then
        writefile(cacheFileName, fileRes.Body)
        return cacheFileName
    end
    return nil
end

local function start()
    if State.MainLoop then return end
    if not isfolder("BSZCache") then makefolder("BSZCache") end

    State.MainLoop = task.spawn(function()
        while true do
            task.wait(0.5)
            if State.IsFetching then continue end
            State.IsFetching = true
            local url = "https://api.lanyard.rest/v1/users/" .. CONFIG.UserID .. "?nocache=" .. tostring(math.random(1, 1000000))
            local ok, res = pcall(function() return game:HttpGet(url) end)
            if ok then
                local okJ, data = pcall(function() return HttpService:JSONDecode(res) end)
                if okJ and data and data.data then
                    local spotify = data.data.spotify
                    local listening = data.data.listening_to_spotify
                    if not listening or not spotify then
                        if State.CurrentSong ~= "" then
                            State.CurrentSong = ""
                            stopAudio()
                        end
                    else
                        local songName = spotify.song
                        local artist = spotify.artist
                        if songName and songName ~= State.CurrentSong then
                            State.CurrentSong = songName
                            local spottedPositionSeconds = 0
                            if spotify.timestamps and spotify.timestamps.start then
                                spottedPositionSeconds = (os.time() * 1000 - spotify.timestamps.start) / 1000
                                if spottedPositionSeconds < 0 then spottedPositionSeconds = 0 end
                            end
                            task.spawn(function()
                                local file = downloadSong(songName, artist)
                                if file then playLocalFile(file, spottedPositionSeconds) end
                            end)
                        end
                    end
                end
            end
            State.IsFetching = false
        end
    end)

    State.SpeakerLoop = task.spawn(function()
        while true do
            task.wait(1)
            if State.CurrentSound and State.IsPlaying then
                local newSpeaker = getNearestSpeaker()
                if newSpeaker and State.CurrentSpeakerPart ~= newSpeaker and newSpeaker.Parent ~= nil then
                    if State.CurrentSpeakerPart and State.CurrentSpeakerPart.Parent ~= nil then
                        for _, child in ipairs(State.CurrentSpeakerPart:GetChildren()) do
                            if child:IsA("AudioEmitter") or child:IsA("Wire") then child:Destroy() end
                        end
                    end
                    State.CurrentSpeakerPart = newSpeaker
                    State.CurrentSound.Parent = newSpeaker
                    local emitter = Instance.new("AudioEmitter"); emitter.Parent = newSpeaker
                    local wire = Instance.new("Wire"); wire.SourceInstance = State.CurrentSound; wire.TargetInstance = emitter; wire.Parent = State.CurrentSound
                end
            end
        end
    end)

    State.DuckLoop = task.spawn(function()
        while true do
            task.wait(0.5)
            if State.CurrentSound then
                local audioFolder = workspace:FindFirstChild("Facility")
                local speakersAudio = audioFolder and audioFolder:FindFirstChild("Audios")
                local facilityAudio = speakersAudio and speakersAudio:FindFirstChild("facility_speakers_audio")
                local audioPlayers = facilityAudio and facilityAudio:FindFirstChild("audio_players")
                local isGamePlaying = false
                if audioPlayers then
                    for _, child in ipairs(audioPlayers:GetChildren()) do
                        if child:IsA("AudioPlayer") and child.IsPlaying then
                            isGamePlaying = true
                            break
                        end
                    end
                end
                if isGamePlaying then
                    if State.CurrentSound.Volume ~= State.DuckedVolume then State.CurrentSound.Volume = State.DuckedVolume end
                else
                    if State.CurrentSound.Volume ~= State.NormalVolume then State.CurrentSound.Volume = State.NormalVolume end
                end
            end
        end
    end)
end

local function stop()
    if State.MainLoop then task.cancel(State.MainLoop); State.MainLoop = nil end
    if State.SpeakerLoop then task.cancel(State.SpeakerLoop); State.SpeakerLoop = nil end
    if State.DuckLoop then task.cancel(State.DuckLoop); State.DuckLoop = nil end
    stopAudio()
    State.CurrentSong = ""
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
