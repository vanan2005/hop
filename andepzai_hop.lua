-- Andepzai Hop
-- Standalone helper for Blox Fruits:
--   * Auto Get Yama: farms Elite Hunters until 30, then pulls Sealed Katana.
--   * Auto Get Tushita: gets Holy Torch, lights the five torches and kills Longma.
--   * Auto Pull Lever: enters the Temple flow and fires the Temple of Time lever.
--   * Server hop: optional fallback when the current server has no target.
--
-- The three jobs are intentionally independent from the main Andepzai hub.
-- Enable only the job you want to run at a time.

local genv=(type(getgenv)=="function" and getgenv()) or _G
if type(genv.__ADZ_HOP_DESTROY)=="function" then
    pcall(genv.__ADZ_HOP_DESTROY)
end

local Players=game:GetService("Players")
local LP=Players.LocalPlayer
if not LP then
    pcall(function()
        Players:GetPropertyChangedSignal("LocalPlayer"):Wait()
    end)
    LP=Players.LocalPlayer
end
if not LP then return end
local RS=game:GetService("ReplicatedStorage")
local WS=game:GetService("Workspace")
local HttpService=game:GetService("HttpService")
local TeleportService=game:GetService("TeleportService")
local TweenService=game:GetService("TweenService")
local RunService=game:GetService("RunService")
local UIS=game:GetService("UserInputService")
local StarterGui=game:GetService("StarterGui")

local alive=true
local cfg={
    Yama=false,Tushita=false,Lever=false,
    AutoHop=false,AutoEventHop=false,
    AvoidVisited=true,HopSource="Auto",EventTarget="Any Event",
    SortMode="Lowest Players",MinPlayers=0,MaxPlayers=12,
    FeedMaxAge=600,RefreshPages=3,AutoInterval=30,
}
local workers={}
local controls={}
local lastHopAt=-math.huge
local lastStatusAt=0
local statusText="Ready"
local statusLabel
local jobStatusLabel
local hopping=false
local renderServerList

local EVENT_DEFS={
    {Key="ripindra",Label="Rip Indra"},
    {Key="doughking",Label="Dough King"},
    {Key="fullmoon",Label="Full Moon"},
    {Key="nearfullmoon",Label="Near Full Moon"},
    {Key="mirage",Label="Mirage Island"},
    {Key="elites",Label="Elite Hunter"},
    {Key="kitsune",Label="Kitsune Island"},
    {Key="prehistoric",Label="Prehistoric Island"},
    {Key="factory",Label="Factory"},
    {Key="fourhours",Label="Four Hours"},
    {Key="pirate",Label="Pirate Raid"},
    {Key="legendarysword",Label="Legendary Sword"},
    {Key="fruit",Label="Fruit"},
}

local eventByLabel={}
for _,definition in ipairs(EVENT_DEFS) do eventByLabel[definition.Label]=definition end

local hopState={
    Servers={},Selected=nil,LastRefresh=0,LastFeed=0,
    LastError=nil,PageCount=0,Busy=false,Monitor=nil,
    CurrentSource="Auto",CurrentTarget="Any Event",
}
local feedCache={}
local serverListFrame
local serverListStatus
local currentServerLabel
local eventTabBar
local renderEventTabs
local eventTabButtons={}
local activeEventTab="Rip Indra"
local redraw
local sourceControl
local eventControl
local sortControl
local maxPlayersControl
local minPlayersControl

local firePrompt=(type(fireproximityprompt)=="function" and fireproximityprompt) or genv.fireproximityprompt
local fireClick=(type(fireclickdetector)=="function" and fireclickdetector) or genv.fireclickdetector
local fireTouch=(type(firetouchinterest)=="function" and firetouchinterest) or genv.firetouchinterest
local requestFn=genv.request or genv.http_request or genv.httpRequest
if type(requestFn)~="function" and type(request)=="function" then requestFn=request end
if type(requestFn)~="function" and type(http_request)=="function" then requestFn=http_request end
if type(requestFn)~="function" and type(syn)=="table" and type(syn.request)=="function" then
    requestFn=syn.request
end

local function aliveNow()
    return alive and LP and LP.Parent ~= nil
end

local function setStatus(text)
    statusText=tostring(text or "")
    if statusLabel and statusLabel.Parent then
        statusLabel.Text="Status: "..statusText
    end
end

local function notify(title,text)
    pcall(function()
        StarterGui:SetCore("SendNotification",{
            Title=tostring(title or "Andepzai Hop"),
            Text=tostring(text or ""),
            Duration=4,
        })
    end)
end

local function getCommF()
    local remotes=RS:FindFirstChild("Remotes")
    local remote=remotes and remotes:FindFirstChild("CommF_")
    return remote
end

local function invoke(...)
    local remote=getCommF()
    if not remote then return nil end
    local args={...}
    local ok,result=pcall(function()
        return remote:InvokeServer(table.unpack(args))
    end)
    return ok and result or nil
end

local function body()
    local character=LP.Character
    local humanoid=character and character:FindFirstChildOfClass("Humanoid")
    local root=character and character:FindFirstChild("HumanoidRootPart")
    return character,humanoid,root
end

local function objectPosition(object)
    if not object then return nil end
    if object:IsA("BasePart") then return object.Position end
    if object:IsA("Model") then
        local ok,pivot=pcall(object.GetPivot,object)
        if ok and pivot then return pivot.Position end
        local part=object.PrimaryPart or object:FindFirstChildWhichIsA("BasePart",true)
        return part and part.Position or nil
    end
    local part=object:FindFirstChildWhichIsA("BasePart",true)
    return part and part.Position or nil
end

local function descendants(root, predicate)
    if not root then return nil end
    for _,item in ipairs(root:GetDescendants()) do
        local ok,result=pcall(predicate,item)
        if ok and result then return item end
    end
    return nil
end

local function findNamed(name, root)
    root=root or WS:FindFirstChild("Map") or WS
    if root.Name==name then return root end
    return descendants(root,function(item) return item.Name==name end)
end

local function findEnemy(names)
    local enemies=WS:FindFirstChild("Enemies")
    if not enemies then return nil end
    local wanted={}
    for _,name in ipairs(names) do wanted[string.lower(name)]=true end
    for _,mob in ipairs(enemies:GetChildren()) do
        local hum=mob:FindFirstChildOfClass("Humanoid")
        local root=mob:FindFirstChild("HumanoidRootPart")
        if hum and root and hum.Health>0 and wanted[string.lower(mob.Name)] then
            return mob
        end
    end
    return nil
end

local itemCache={Value={},At=0}
local function getTool(name)
    local lower=string.lower(name)
    local character=LP.Character
    local backpack=LP:FindFirstChildOfClass("Backpack")
    for _,container in ipairs({character,backpack}) do
        if container then
            for _,item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") and string.lower(item.Name)==lower then return item end
            end
        end
    end
    return nil
end

local function inventoryHas(name)
    if getTool(name) then return true end
    local now=os.clock()
    local cacheKey=string.lower(name)
    if now-itemCache.At>5 then
        itemCache.At=now
        itemCache.Value={}
        local inventory=invoke("getInventory")
        if type(inventory)=="table" then
            for _,item in pairs(inventory) do
                if type(item)=="table" and item.Name then
                    itemCache.Value[string.lower(tostring(item.Name))]=true
                end
            end
        end
    end
    return itemCache.Value[cacheKey]==true
end

local function equipMelee()
    local character,humanoid=body()
    if not humanoid then return nil end
    local backpack=LP:FindFirstChildOfClass("Backpack")
    for _,container in ipairs({character,backpack}) do
        if container then
            for _,tool in ipairs(container:GetChildren()) do
                if tool:IsA("Tool") and (tool.ToolTip=="Melee" or tool:GetAttribute("WeaponType")=="Melee") then
                    if tool.Parent==backpack then pcall(humanoid.EquipTool,humanoid,tool) end
                    return tool
                end
            end
        end
    end
    return character and character:FindFirstChildOfClass("Tool")
end

local function equipToolByName(name)
    local character,humanoid=body()
    if not humanoid then return nil end
    local exact=getTool(name)
    if exact then
        local backpack=LP:FindFirstChildOfClass("Backpack")
        if exact.Parent==backpack then pcall(humanoid.EquipTool,humanoid,exact) end
        return exact
    end
    return nil
end

-- Same movement model used by the main hub: steer a BodyVelocity every
-- Heartbeat and only align the CFrame after the character is already within
-- the arrival radius.  This prevents item/target jobs from visibly snapping.
local flight={Token=0,BodyVelocity=nil,Root=nil,Owned=false}

local function releaseFlight()
    flight.Token=flight.Token+1
    local bv=flight.BodyVelocity
    local mainFly=genv.__AZ_FlyMove
    if bv then
        if type(mainFly)=="table" and type(mainFly.CharRelease)=="function" and not flight.Owned then
            pcall(mainFly.CharRelease,bv)
        else
            pcall(function()
                bv.Velocity=Vector3.zero
                bv:Destroy()
            end)
        end
    end
    flight.BodyVelocity=nil
    flight.Root=nil
    flight.Owned=false
end

local function acquireFlight(root)
    local mainFly=genv.__AZ_FlyMove
    if type(mainFly)=="table" and type(mainFly.CharAcquire)=="function" then
        local ok,bv=pcall(mainFly.CharAcquire,root,flight.BodyVelocity)
        if ok and bv then
            flight.Owned=false
            return bv
        end
    end
    local bv=root:FindFirstChild("ADZ_HopFloatForce")
    if bv and not bv:IsA("BodyVelocity") then
        pcall(bv.Destroy,bv)
        bv=nil
    end
    if not bv then
        bv=Instance.new("BodyVelocity")
        bv.Name="ADZ_HopFloatForce"
        bv.Parent=root
    end
    bv.MaxForce=Vector3.new(9e9,9e9,9e9)
    bv.P=1250
    bv.Velocity=Vector3.zero
    flight.Owned=true
    return bv
end

local function flyTo(targetCFrame,label)
    if not aliveNow() or typeof(targetCFrame)~="CFrame" then return false end
    local character,humanoid,root=body()
    if not character or not humanoid or not root or humanoid.Health<=0 or root.Anchored then return false end
    local distance=(root.Position-targetCFrame.Position).Magnitude
    if distance<=9 then return true end
    if label then statusText="Flying to "..label end

    releaseFlight()
    local token=flight.Token
    local bv=acquireFlight(root)
    flight.BodyVelocity=bv
    flight.Root=root
    local arrived=false
    local started=os.clock()
    local timeout=math.clamp(distance/110+3,5,24)
    while aliveNow() and token==flight.Token and root.Parent and os.clock()-started<timeout do
        local dt=RunService.Heartbeat:Wait()
        if token~=flight.Token then break end
        local currentCharacter,currentHumanoid,currentRoot=body()
        if currentCharacter~=character or currentRoot~=root or not currentHumanoid or currentHumanoid.Health<=0 or root.Anchored then
            break
        end
        local delta=targetCFrame.Position-root.Position
        local remaining=delta.Magnitude
        if remaining<=8 then
            arrived=true
            break
        end
        local speed=math.clamp(distance/2.5,140,350)
        local stepSpeed=math.min(speed,remaining/math.max(dt,1e-3))
        bv.Velocity=delta.Unit*stepSpeed
        root.AssemblyAngularVelocity=Vector3.zero
    end

    if arrived and aliveNow() and token==flight.Token and root.Parent then
        -- Main hub also performs this tiny final alignment after the flight;
        -- it is never used as the long-distance movement itself.
        root.CFrame=targetCFrame
        root.AssemblyLinearVelocity=Vector3.zero
        root.AssemblyAngularVelocity=Vector3.zero
    end
    if token==flight.Token then releaseFlight() end
    return arrived and aliveNow()
end

local function moveTo(position,label)
    if typeof(position)~="Vector3" then return false end
    return flyTo(CFrame.new(position),label)
end

local function triggerObject(object)
    if not object then return false end
    local prompt=object:IsA("ProximityPrompt") and object or descendants(object,function(item)
        return item:IsA("ProximityPrompt")
    end)
    if prompt and type(firePrompt)=="function" then
        local ok=pcall(firePrompt,prompt,1)
        if ok then return true end
    end
    local click=object:IsA("ClickDetector") and object or descendants(object,function(item)
        return item:IsA("ClickDetector")
    end)
    if click and type(fireClick)=="function" then
        local ok=pcall(fireClick,click)
        if ok then return true end
    end
    return false
end

local attackRemote,hitRemote
local function locateCombatRemotes()
    if attackRemote and hitRemote then return true end
    for _,item in ipairs(RS:GetDescendants()) do
        if item:IsA("RemoteEvent") then
            if item.Name=="RE/RegisterAttack" or item.Name=="RegisterAttack" then attackRemote=item end
            if item.Name=="RE/RegisterHit" or item.Name=="RegisterHit" then hitRemote=item end
        end
    end
    return attackRemote~=nil and hitRemote~=nil
end

local function attackMob(mob)
    if not mob then return false end
    local hum=mob:FindFirstChildOfClass("Humanoid")
    local targetRoot=mob:FindFirstChild("HumanoidRootPart")
    local head=mob:FindFirstChild("Head") or targetRoot
    if not hum or not targetRoot or hum.Health<=0 or not head then return false end
    local targetCFrame=CFrame.new(targetRoot.Position+Vector3.new(0,0,8),targetRoot.Position)
    if not flyTo(targetCFrame,"combat target") then return false end
    local _,_,root=body()
    if not root then return false end
    root.AssemblyLinearVelocity=Vector3.zero
    local tool=equipMelee()
    if tool then pcall(tool.Activate,tool) end
    if locateCombatRemotes() then
        pcall(function()
            attackRemote:FireServer(0)
            hitRemote:FireServer(head,{{mob,head}})
        end)
    end
    return true
end

local function httpGet(url)
    local requestError
    if type(requestFn)=="function" then
        local ok,response=pcall(requestFn,{Url=url,Method="GET",Headers={Accept="application/json"},Timeout=10})
        if ok and type(response)=="table" then
            local status=tonumber(response.StatusCode or response.Status or 200) or 200
            local body=response.Body or response.body
            if status>=200 and status<300 and type(body)=="string" and body~="" then
                return true,body
            end
            requestError="HTTP "..tostring(status)
        elseif not ok then
            requestError=tostring(response)
        end
    end
    if type(game.HttpGet)=="function" then
        local ok,result=pcall(function() return game:HttpGet(url) end)
        if ok and type(result)=="string" and result~="" then return true,result end
        if not ok then requestError=tostring(result) end
    end
    return false,requestError or "HTTP unavailable"
end

local function urlEncode(value)
    local text=tostring(value or "")
    return (text:gsub("([^%w%-%_%.~])",function(char)
        return string.format("%%%02X",string.byte(char))
    end))
end

local function parseUtc(value)
    if type(value)=="number" then
        if value>100000000000 then return value/1000 end
        return value
    end
    local text=tostring(value or "")
    local y,mo,d,h,mi,sec=text:match("^(%d%d%d%d)%-(%d%d)%-(%d%d)[T%s](%d%d):(%d%d):(%d%d)")
    if not y then return nil end
    y,mo,d,h,mi,sec=tonumber(y),tonumber(mo),tonumber(d),tonumber(h),tonumber(mi),tonumber(sec)
    if not y or not mo or not d or mo<1 or mo>12 or d<1 or d>31 then return nil end
    if mo<=2 then y=y-1 end
    local era=math.floor(y/400)
    local yoe=y-era*400
    local mp=(mo+9)%12
    local doy=math.floor((153*mp+2)/5)+d-1
    local doe=yoe*365+math.floor(yoe/4)-math.floor(yoe/100)+doy
    return (era*146097+doe-719468)*86400+h*3600+mi*60+sec
end

local function parsePlayers(value,fallbackMax)
    local current,maximum=tostring(value or ""):match("^(%d+)%s*/%s*(%d+)$")
    current,maximum=tonumber(current),tonumber(maximum)
    if not current then
        current=tonumber(value)
        maximum=tonumber(fallbackMax)
    end
    return current or 0,maximum or 12
end

local function visitedData()
    local visited=genv.__ADZ_HOP_VISITED
    if type(visited)~="table" then
        visited={}
        genv.__ADZ_HOP_VISITED=visited
    end
    local seen={}
    for key,value in pairs(visited) do
        if type(key)=="number" then
            if type(value)=="string" then seen[value]=true end
        elseif value==true then
            seen[tostring(key)]=true
        end
    end
    return visited,seen
end

local function rememberVisited(id)
    if type(id)~="string" or id=="" then return end
    local visited=visitedData()
    if not table.find(visited,id) then table.insert(visited,id) end
    while #visited>80 do table.remove(visited,1) end
end

local function normalizeServer(entry,source,eventName,age)
    if type(entry)~="table" then return nil end
    local id=entry.id or entry.jobId or entry.jobID or entry.JobId or entry.instanceId
    if type(id)~="string" or id=="" then return nil end
    local playing,maximum=parsePlayers(entry.players or entry.playing or entry.Playing,entry.maxPlayers or entry.max or entry.Max)
    local place=tonumber(entry.placeId or entry.PlaceId or game.PlaceId) or game.PlaceId
    return {
        Id=id,PlaceId=place,Players=playing,MaxPlayers=maximum,
        Age=tonumber(age) or 0,Source=source or "Public",Event=eventName,
        Detail=entry.eliteName or entry.detail or entry.name,
        Random=math.random(),
    }
end

local function usableServer(server,ignoreVisited,seen)
    if not server or type(server.Id)~="string" or server.Id==game.JobId then return false end
    if server.Players>=server.MaxPlayers then return false end
    if server.Players<(tonumber(cfg.MinPlayers) or 0) then return false end
    if server.Players>(tonumber(cfg.MaxPlayers) or 12) then return false end
    if not ignoreVisited and cfg.AvoidVisited and seen[server.Id] then return false end
    return true
end

local function decodeJson(raw)
    local ok,data=pcall(function() return HttpService:JSONDecode(raw) end)
    return ok and type(data)=="table" and data or nil
end

local function fetchPublicServers(ignoreVisited)
    local _,seen=visitedData()
    local result,unique={},{}
    local cursor=nil
    local pages=math.clamp(tonumber(cfg.RefreshPages) or 3,1,10)
    for page=1,pages do
        local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
        if cursor and cursor~="" then url=url.."&cursor="..urlEncode(cursor) end
        local ok,raw=httpGet(url)
        if not ok then return result,"Public server list unavailable" end
        local parsed=decodeJson(raw)
        if not parsed or type(parsed.data)~="table" then return result,"Invalid public server response" end
        for _,entry in ipairs(parsed.data) do
            local server=normalizeServer(entry,"Public",nil,0)
            if server and not unique[server.Id] then
                unique[server.Id]=true
                if usableServer(server,ignoreVisited,seen) then result[#result+1]=server end
            end
        end
        cursor=parsed.nextPageCursor
        if type(cursor)~="string" or cursor=="" then break end
    end
    return result,nil
end

local function eventEntries(payload,key)
    if type(payload)~="table" then return {} end
    if type(payload[key])=="table" then return payload[key] end
    if type(payload.data)=="table" then
        if type(payload.data[key])=="table" then return payload.data[key] end
        if #payload.data>0 then return payload.data end
    end
    if #payload>0 then return payload end
    return {}
end

local function fetchQuantum(def,ignoreVisited)
    local cached=feedCache[def.Key]
    if cached and os.clock()-cached.At<15 and cached.IgnoreVisited==ignoreVisited then
        return cached.List,cached.Error
    end
    local _,seen=visitedData()
    local ok,raw=httpGet("https://api.quantumonyx.cc/api/logs/"..def.Key)
    if not ok then
        feedCache[def.Key]={At=os.clock(),IgnoreVisited=ignoreVisited,List={},Error="Quantum feed unavailable"}
        return {},"Quantum feed unavailable"
    end
    local payload=decodeJson(raw)
    if not payload then
        feedCache[def.Key]={At=os.clock(),IgnoreVisited=ignoreVisited,List={},Error="Quantum feed JSON invalid"}
        return {},"Quantum feed JSON invalid"
    end
    local now=os.time()
    local newest,result={},{}
    for _,entry in ipairs(eventEntries(payload,def.Key)) do
        local id=entry.jobId or entry.jobID or entry.JobId or entry.id
        local place=tonumber(entry.placeId or entry.PlaceId or game.PlaceId)
        local stamp=parseUtc(entry.timestamp or entry.time or entry.createdAt)
        local age=stamp and math.max(0,now-stamp) or 0
        local server=normalizeServer({
            id=id,placeId=place,players=entry.players or entry.playing,
            maxPlayers=entry.maxPlayers or entry.max,
            eliteName=entry.eliteName or entry.detail,
        },"Quantum",def.Label,age)
        if server and (not place or place==game.PlaceId) and age<=cfg.FeedMaxAge and usableServer(server,ignoreVisited,seen) then
            local old=newest[server.Id]
            if not old or server.Age<old.Age then newest[server.Id]=server end
        end
    end
    for _,server in pairs(newest) do result[#result+1]=server end
    table.sort(result,function(a,b)
        if a.Age~=b.Age then return a.Age<b.Age end
        return a.Players<b.Players
    end)
    feedCache[def.Key]={At=os.clock(),IgnoreVisited=ignoreVisited,List=result,Error=(#result==0 and "No fresh server in feed" or nil)}
    return result,feedCache[def.Key].Error
end

local function collectServers(sourceOverride,targetOverride,ignoreVisited)
    local source=sourceOverride or cfg.HopSource
    local target=targetOverride or cfg.EventTarget
    if source=="Auto" then
        source=(target and target~="Any Event") and "Quantum Events" or "Public Servers"
    end
    local result,unique,errors={}, {}, {}
    if source=="Public Servers" then
        local list,err=fetchPublicServers(ignoreVisited)
        for _,server in ipairs(list) do unique[server.Id]=server end
        if err then errors[#errors+1]=err end
    else
        local definitions={}
        if target and target~="Any Event" and eventByLabel[target] then
            definitions={eventByLabel[target]}
        else
            definitions=EVENT_DEFS
        end
        for _,definition in ipairs(definitions) do
            local list,err=fetchQuantum(definition,ignoreVisited)
            for _,server in ipairs(list) do
                local old=unique[server.Id]
                if not old or server.Age<old.Age then unique[server.Id]=server end
            end
            if err and err~="No fresh server in feed" then errors[#errors+1]=definition.Label..": "..err end
        end
    end
    for _,server in pairs(unique) do result[#result+1]=server end
    local mode=cfg.SortMode
    table.sort(result,function(a,b)
        if mode=="Newest Event" then
            if a.Age~=b.Age then return a.Age<b.Age end
        elseif mode=="Random" then
            return a.Random<b.Random
        else
            if a.Players~=b.Players then return a.Players<b.Players end
        end
        return a.Id<b.Id
    end)
    return result,#errors>0 and table.concat(errors," | ") or nil,source
end

local function refreshServers(reason,force,ignoreVisited,sourceOverride,targetOverride)
    if hopState.Busy and not force then return false,"busy" end
    hopState.Busy=true
    setStatus("Refreshing server list"..(reason and (" • "..reason) or ""))
    local ok,list,err,source=pcall(collectServers,sourceOverride,targetOverride,ignoreVisited==true)
    hopState.Busy=false
    if not ok then
        hopState.Servers={};hopState.LastError=tostring(list)
        setStatus("Hop scan error: "..tostring(list))
        if renderServerList then renderServerList() end
        return false,hopState.LastError
    end
    hopState.Servers=list or {}
    hopState.LastRefresh=os.clock()
    hopState.LastError=err
    hopState.CurrentSource=source or cfg.HopSource
    hopState.CurrentTarget=targetOverride or cfg.EventTarget
    if renderServerList then renderServerList() end
    if #hopState.Servers>0 then
        setStatus(#hopState.Servers.." server found • "..tostring(source))
    else
        setStatus(err or "No server matches the current filter")
    end
    return #hopState.Servers>0,err
end

-- Blox Fruits exposes an in-game server browser RemoteFunction.  The main
-- Andepzai hub uses that route first; it handles a fresh JobId more reliably
-- than calling TeleportService directly.  Keep TeleportService as a fallback
-- for executors/games where the remote is missing or rejects the request.
local function joinServerInstance(placeId,jobId)
    if type(jobId)~="string" or jobId=="" then
        return false,"invalid JobId"
    end
    placeId=tonumber(placeId) or game.PlaceId
    local browser=RS:FindFirstChild("__ServerBrowser")
    local browserError
    if not browser then
        local ok,found=pcall(function()
            return RS:WaitForChild("__ServerBrowser",3)
        end)
        if ok then browser=found end
    end
    if browser and browser:IsA("RemoteFunction") then
        local ok,result=pcall(function()
            return browser:InvokeServer("teleport",jobId)
        end)
        if ok and result~=false then
            return true,"__ServerBrowser"
        end
        if ok then
            browserError="server browser rejected the JobId"
        else
            browserError=tostring(result)
        end
    end
    local ok,err=pcall(function()
        TeleportService:TeleportToPlaceInstance(placeId,jobId,LP)
    end)
    if ok then return true,"TeleportService" end
    return false,err or browserError
end

local function teleportToServer(server,reason,force)
    if hopping then return false,"teleport already running" end
    if not server or type(server.Id)~="string" then return false,"no server selected" end
    if server.Id==game.JobId then return false,"already in this server" end
    if not force and os.clock()-lastHopAt<15 then
        setStatus("Hop cooldown: "..math.ceil(15-(os.clock()-lastHopAt)).."s")
        return false,"cooldown"
    end
    lastHopAt=os.clock()
    hopping=true
    hopState.Selected=server
    rememberVisited(game.JobId)
    setStatus("Teleporting • "..tostring(server.Players).." players"..(reason and (" • "..reason) or ""))
    local queue=genv.queue_on_teleport or genv.queueonteleport or genv.queue_on_tp
    local resumeUrl=genv.__ADZ_HOP_SCRIPT_URL
    if type(queue)=="function" and type(resumeUrl)=="string" and resumeUrl~="" then
        pcall(queue,"loadstring(game:HttpGet("..string.format("%q",resumeUrl).."))()")
    end
    local place=tonumber(server.PlaceId) or game.PlaceId
    local ok,methodOrError=joinServerInstance(place,server.Id)
    hopping=false
    if not ok then
        setStatus("Join failed: "..tostring(methodOrError))
        return false,methodOrError
    end
    setStatus("Joining via "..tostring(methodOrError))
    return true
end

local function serverHop(reason,force)
    if hopping then return false end
    if not force and not (cfg.AutoHop or cfg.AutoEventHop) then return false end
    if not force and os.clock()-lastHopAt<15 then return false end
    local source=cfg.HopSource
    local target=cfg.EventTarget
    local needsRefresh=(os.clock()-hopState.LastRefresh>8)
        or hopState.CurrentSource==nil
        or hopState.CurrentSource~=((source=="Auto" and target~="Any Event") and "Quantum Events" or source)
        or hopState.CurrentTarget~=target
    if needsRefresh or #hopState.Servers==0 then
        local found=refreshServers(reason or "auto",true,false)
        if not found and source=="Auto" and target~="Any Event" then
            found=refreshServers("public fallback",true,false,"Public Servers","Any Event")
        end
        if not found then return false end
    end
    local targetServer=hopState.Servers[1]
    if not targetServer then setStatus("No available server");return false end
    return teleportToServer(targetServer,reason or "hop",force)
end

local function rejoinCurrent()
    if hopping then return false end
    hopping=true
    setStatus("Rejoining current server")
    local ok,err=pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId,game.JobId,LP) end)
    hopping=false
    if not ok then setStatus("Rejoin failed: "..tostring(err)) end
    return ok
end

local function startHopMonitor()
    if hopState.Monitor then return end
    hopState.Monitor=task.spawn(function()
        while aliveNow() do
            if cfg.AutoEventHop then
                if cfg.EventTarget=="Any Event" then
                    setStatus("Choose one event for Auto Event Hop")
                else
                    serverHop("event: "..tostring(cfg.EventTarget),false)
                end
            end
            local interval=math.clamp(tonumber(cfg.AutoInterval) or 30,10,300)
            task.wait(interval)
        end
        hopState.Monitor=nil
    end)
end

local function stopHopMonitor()
    if hopState.Monitor and type(task.cancel)=="function" then
        pcall(task.cancel,hopState.Monitor)
    end
    hopState.Monitor=nil
end

local function stopFeature(key)
    cfg[key]=false
end

local function runYama()
    if inventoryHas("Yama") then
        statusText="Yama already owned"
        stopFeature("Yama")
        return
    end
    local progress=tonumber(invoke("EliteHunter","Progress")) or 0
    if progress<30 then
        statusText="Elite Hunter progress: "..progress.."/30"
        invoke("EliteHunter")
        local mob=findEnemy({"Deandre","Diablo","Urban"})
        if mob then
            local root=mob:FindFirstChild("HumanoidRootPart")
            if root then moveTo(root.Position+Vector3.new(0,0,8),"Elite Hunter") end
            attackMob(mob)
        elseif cfg.AutoHop then
            serverHop("Elite Hunter not found",false)
        end
        return
    end
    local katana=findNamed("SealedKatana")
    if not katana then
        statusText="30/30 • finding Sealed Katana"
        moveTo(Vector3.new(5251.9,17.2,453.6),"Waterfall")
        return
    end
    local position=objectPosition(katana)
    if position then moveTo(position+Vector3.new(0,3,0),"Sealed Katana") end
    if triggerObject(katana) then
        statusText="Pulled Sealed Katana"
        task.wait(1)
    else
        statusText="Sealed Katana prompt unavailable"
    end
end

local function getTushitaProgress()
    local result=invoke("TushitaProgress")
    return type(result)=="table" and result or nil
end

local function touchHolyTorch()
    local waterfall=findNamed("Waterfall")
    if not waterfall then
        moveTo(Vector3.new(5713.5,38.4,255.2),"Holy Torch waterfall")
        return
    end
    local hitbox=descendants(waterfall,function(item)
        return item.Name=="Hitbox" and item:IsA("BasePart")
    end)
    local _,_,root=body()
    if hitbox and root then
        moveTo(hitbox.Position+Vector3.new(0,2,0),"Holy Torch")
        if type(fireTouch)=="function" then
            pcall(fireTouch,root,hitbox,0)
            pcall(fireTouch,root,hitbox,1)
        end
    end
end

local function runTushita()
    if inventoryHas("Tushita") then
        statusText="Tushita already owned"
        stopFeature("Tushita")
        return
    end
    local progress=getTushitaProgress()
    if not progress then
        statusText="Waiting for Tushita progress"
        return
    end
    if progress.OpenedDoor then
        local longma=findEnemy({"Longma"})
        if longma then
            local root=longma:FindFirstChild("HumanoidRootPart")
            if root then moveTo(root.Position+Vector3.new(0,0,8),"Longma") end
            attackMob(longma)
        else
            statusText="Tushita door open • waiting for Longma"
            if cfg.AutoHop then serverHop("Longma not found",false) end
        end
        return
    end
    if inventoryHas("Holy Torch") then
        equipToolByName("Holy Torch")
        local torches=progress.Torches or {}
        for index=1,5 do
            if not torches[index] then
                statusText="Lighting Tushita torch "..index.."/5"
                invoke("TushitaProgress","Torch",index)
                task.wait(.35)
            end
        end
        return
    end
    local indra=findEnemy({"rip_indra True Form"})
    if indra then
        statusText="Rip Indra found • getting Holy Torch"
        touchHolyTorch()
    else
        statusText="Waiting for rip_indra True Form"
        if cfg.AutoHop then serverHop("Rip Indra not found",false) end
    end
end

local function findTempleLever()
    local map=WS:FindFirstChild("Map")
    local temple=map and (map:FindFirstChild("Temple of Time") or map:FindFirstChild("TempleOfTime"))
    if temple then
        return descendants(temple,function(item)
            return item.Name=="Lever" or item.Name=="LeverPrompt"
        end)
    end
    return nil
end

local function runLever()
    local progress=invoke("RaceV4Progress","Check")
    if progress==1 then
        statusText="Starting Temple progress"
        invoke("RaceV4Progress","Begin")
        return
    elseif progress==2 then
        statusText="Teleporting to Temple of Time"
        invoke("RaceV4Progress","Teleport")
        task.wait(2)
    elseif progress==3 then
        statusText="Continuing Temple progress"
        invoke("RaceV4Progress","Continue")
        task.wait(1)
    end
    local lever=findTempleLever()
    if not lever then
        statusText="Temple lever not loaded"
        if cfg.AutoHop then serverHop("Temple lever not found",false) end
        return
    end
    local position=objectPosition(lever)
    if position then moveTo(position+Vector3.new(0,2,0),"Temple lever") end
    if triggerObject(lever) then
        statusText="Temple lever pulled"
        stopFeature("Lever")
        task.wait(2)
    else
        statusText="Temple lever prompt unavailable"
    end
end

local runners={Yama=runYama,Tushita=runTushita,Lever=runLever}
local function startWorker(key)
    if workers[key] or not runners[key] then return end
    workers[key]=task.spawn(function()
        while aliveNow() and cfg[key] do
            local ok,err=pcall(runners[key])
            if not ok then
                statusText=key.." error: "..tostring(err)
                task.wait(1)
            else
                task.wait(.35)
            end
            if statusLabel and statusLabel.Parent then
                statusLabel.Text="Status: "..tostring(statusText)
            end
            if jobStatusLabel and jobStatusLabel.Parent then
                jobStatusLabel.Text="Job: "..key.." • "..tostring(statusText)
            end
        end
        workers[key]=nil
        if jobStatusLabel and jobStatusLabel.Parent and not (workers.Yama or workers.Tushita or workers.Lever) then
            jobStatusLabel.Text="Job: idle"
        end
    end)
end

local function stopWorker(key)
    cfg[key]=false
    releaseFlight()
    local thread=workers[key]
    if thread and type(task.cancel)=="function" then pcall(task.cancel,thread) end
    workers[key]=nil
end

local function stopAllAutomation()
    for _,key in ipairs({"Yama","Tushita","Lever"}) do
        stopWorker(key)
    end
    cfg.AutoHop=false
    cfg.AutoEventHop=false
    stopHopMonitor()
    if jobStatusLabel and jobStatusLabel.Parent then
        jobStatusLabel.Text="Job: idle • all automation stopped"
    end
    setStatus("All automation stopped")
    if redraw then redraw() end
end

-- Minimal custom UI: no external UI library is required.
-- The first compact UI is kept below as a reference for older configs.  The
-- full UI is appended after it and is the only one executed.
if false then
if false then
local gui=Instance.new("ScreenGui")
gui.Name="AndepzaiHop"
gui.ResetOnSpawn=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
local parent=game:GetService("CoreGui")
local parentOk=pcall(function() gui.Parent=parent end)
if not parentOk or not gui.Parent then
    gui.Parent=LP:WaitForChild("PlayerGui")
end

local function make(class,properties,parentObject)
    local object=Instance.new(class)
    for key,value in pairs(properties or {}) do object[key]=value end
    object.Parent=parentObject
    return object
end

local function round(object,radius)
    make("UICorner",{CornerRadius=UDim.new(0,radius or 10)},object)
end

-- Same clean Andepzai "A" mark used by the original hub launcher.  It is
-- drawn with small frames so the hop script does not need to ship a second
-- image file or depend on getcustomasset.
local function makeAndepzaiLogo(parent,position,size,color)
    local holder=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,Position=position,Size=UDim2.fromOffset(size,size)},parent)
    local scale=size/24
    local function bar(x,y,w,h,angle)
        local piece=make("Frame",{BackgroundColor3=color,BorderSizePixel=0,Position=UDim2.fromOffset(x*scale,y*scale),Size=UDim2.fromOffset(w*scale,h*scale),Rotation=angle or 0},holder)
        round(piece,99)
        return piece
    end
    local function line(x,y,x2,y2,thickness)
        local dx,dy=x2-x,y2-y
        local length=math.sqrt(dx*dx+dy*dy)
        return bar((x+x2-length)/2,(y+y2-(thickness or 2))/2,length,thickness or 2,math.deg(math.atan2(dy,dx)))
    end
    line(5,20,12,3,2.6)
    line(12,3,19,20,2.6)
    bar(8,14,8,2.4)
    return holder
end

local panel=make("Frame",{
    Name="Main",Size=UDim2.fromOffset(390,430),Position=UDim2.new(.5,-195,.5,-215),
    BackgroundColor3=Color3.fromRGB(17,19,25),BorderSizePixel=0,
},gui)
round(panel,16)
make("UIStroke",{Color=Color3.fromRGB(65,70,86),Transparency=.25,Thickness=1},panel)

local header=make("Frame",{Size=UDim2.new(1,0,0,62),BackgroundColor3=Color3.fromRGB(26,29,39),BorderSizePixel=0},panel)
round(header,16)
make("Frame",{Size=UDim2.new(1,0,0,18),Position=UDim2.new(0,0,1,-18),BackgroundColor3=Color3.fromRGB(26,29,39),BorderSizePixel=0},header)
local icon=make("TextLabel",{Text="⚔",Font=Enum.Font.GothamBold,TextSize=28,TextColor3=Color3.fromRGB(255,170,60),BackgroundTransparency=1,Size=UDim2.fromOffset(48,48),Position=UDim2.fromOffset(10,7)},header)
local title=make("TextLabel",{Text="Andepzai Hop",Font=Enum.Font.GothamBold,TextSize=18,TextColor3=Color3.fromRGB(245,247,252),BackgroundTransparency=1,Position=UDim2.fromOffset(58,8),Size=UDim2.new(1,-110,0,25),TextXAlignment=Enum.TextXAlignment.Left},header)
local subtitle=make("TextLabel",{Text="Yama • Tushita • Temple Lever",Font=Enum.Font.Gotham,TextSize=11,TextColor3=Color3.fromRGB(155,160,175),BackgroundTransparency=1,Position=UDim2.fromOffset(60,34),Size=UDim2.new(1,-120,0,18),TextXAlignment=Enum.TextXAlignment.Left},header)
local close=make("TextButton",{Text="×",Font=Enum.Font.GothamBold,TextSize=24,TextColor3=Color3.fromRGB(220,225,235),BackgroundTransparency=1,Size=UDim2.fromOffset(42,42),Position=UDim2.new(1,-48,0,8),AutoButtonColor=false},header)

statusLabel=make("TextLabel",{Text="Status: Ready",Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=Color3.fromRGB(180,190,205),BackgroundColor3=Color3.fromRGB(30,33,43),Position=UDim2.fromOffset(14,72),Size=UDim2.new(1,-28,0,34),TextXAlignment=Enum.TextXAlignment.Left},panel)
round(statusLabel,9)
make("UIPadding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,8)},statusLabel)

local function setStatus(text)
    statusText=tostring(text or "")
    if statusLabel and statusLabel.Parent then statusLabel.Text="Status: "..statusText end
end

local function redraw()
    for key,control in pairs(controls) do
        local on=cfg[key]==true
        control.Button.Text=on and "ON" or "OFF"
        control.Button.BackgroundColor3=on and Color3.fromRGB(38,157,105) or Color3.fromRGB(54,59,72)
    end
end

local rowY=116
local function addToggle(key,label,description)
    local row=make("Frame",{Size=UDim2.new(1,-28,0,52),Position=UDim2.fromOffset(14,rowY),BackgroundColor3=Color3.fromRGB(25,28,37),BorderSizePixel=0},panel)
    round(row,10)
    local labelObject=make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=13,TextColor3=Color3.fromRGB(239,242,248),BackgroundTransparency=1,Position=UDim2.fromOffset(12,5),Size=UDim2.new(1,-105,0,20),TextXAlignment=Enum.TextXAlignment.Left},row)
    make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(145,151,166),BackgroundTransparency=1,Position=UDim2.fromOffset(12,27),Size=UDim2.new(1,-105,0,18),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},row)
    local button=make("TextButton",{Text="OFF",Font=Enum.Font.GothamBold,TextSize=11,TextColor3=Color3.fromRGB(245,248,252),BackgroundColor3=Color3.fromRGB(54,59,72),BorderSizePixel=0,Position=UDim2.new(1,-79,.5,-15),Size=UDim2.fromOffset(64,30),AutoButtonColor=false},row)
    round(button,9)
    controls[key]={Button=button}
    button.Activated:Connect(function()
        local value=not cfg[key]
        if value and (key=="Yama" or key=="Tushita" or key=="Lever") then
            for _,other in ipairs({"Yama","Tushita","Lever"}) do
                if other~=key then stopWorker(other) end
            end
        end
        cfg[key]=value
        if value then startWorker(key) else stopWorker(key) end
        redraw()
    end)
    rowY=rowY+59
end

addToggle("Yama","Auto Get Yama","Farm Elite Hunters 0/30, then pull Sealed Katana")
addToggle("Tushita","Auto Get Tushita","Holy Torch, five torches and Longma")
addToggle("Lever","Auto Pull Lever [V4]","Temple of Time lever when the door is ready")
addToggle("AutoHop","Auto Hop when waiting","Change server if target NPC or lever is missing")

local hopButton=make("TextButton",{Text="HOP SERVER NOW",Font=Enum.Font.GothamBold,TextSize=12,TextColor3=Color3.fromRGB(250,250,255),BackgroundColor3=Color3.fromRGB(81,75,160),BorderSizePixel=0,Position=UDim2.fromOffset(14,rowY+5),Size=UDim2.new(1,-28,0,38),AutoButtonColor=false},panel)
round(hopButton,10)
hopButton.Activated:Connect(function() serverHop("manual",true) end)
local hint=make("TextLabel",{Text="Use one Yama/Tushita/Lever job at a time. Auto Hop is off by default.",Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(145,151,166),BackgroundTransparency=1,Position=UDim2.fromOffset(14,rowY+48),Size=UDim2.new(1,-28,0,20),TextXAlignment=Enum.TextXAlignment.Center},panel)

local dragging=false
local dragStart,frameStart
header.InputBegan:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        dragging=true;dragStart=input.Position;frameStart=panel.Position
    end
end)
header.InputEnded:Connect(function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end
end)
UIS.InputChanged:Connect(function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local delta=input.Position-dragStart
        panel.Position=UDim2.new(frameStart.X.Scale,frameStart.X.Offset+delta.X,frameStart.Y.Scale,frameStart.Y.Offset+delta.Y)
    end
end)

local function destroy()
    if not alive then return end
    alive=false
    for key in pairs(cfg) do cfg[key]=false end
    for key,thread in pairs(workers) do
        if type(task.cancel)=="function" then pcall(task.cancel,thread) end
        workers[key]=nil
    end
    if gui then pcall(gui.Destroy,gui) end
    if genv.__ADZ_HOP_DESTROY==destroy then genv.__ADZ_HOP_DESTROY=nil end
end

close.Activated:Connect(destroy)
genv.__ADZ_HOP_DESTROY=destroy
genv.__ADZ_HOP_CONFIG=cfg
redraw()
setStatus("Ready • enable a job")

end

-- Full server-hop interface.  It uses the same small custom UI style, but
-- adds a public-server browser, filters, visited-server memory, rejoin,
-- QuantumOnyx event feeds and an independent event-hop monitor.
local function formatAge(seconds)
    seconds=math.max(0,math.floor(tonumber(seconds) or 0))
    if seconds<60 then return seconds.."s" end
    if seconds<3600 then return math.floor(seconds/60).."m" end
    return math.floor(seconds/3600).."h"
end

local function manualRefresh()
    task.spawn(function() refreshServers("manual",true,false) end)
end

local function manualHopSelected()
    task.spawn(function()
        if not hopState.Selected then
            local found=refreshServers("select",true,false)
            if not found then return end
            hopState.Selected=hopState.Servers[1]
        end
        teleportToServer(hopState.Selected,"selected",true)
    end)
end

local function manualRandomHop()
    task.spawn(function()
        local found=refreshServers("random",true,false)
        if not found then return end
        local index=math.random(1,#hopState.Servers)
        hopState.Selected=hopState.Servers[index]
        if renderServerList then renderServerList() end
        teleportToServer(hopState.Selected,"random",true)
    end)
end

local function manualEventHop()
    task.spawn(function()
        if cfg.EventTarget=="Any Event" then
            setStatus("Select one event before using Event Hop")
            return
        end
        local oldSource=cfg.HopSource
        cfg.HopSource="Quantum Events"
        local found=refreshServers("event: "..cfg.EventTarget,true,false)
        if found then
            hopState.Selected=hopState.Servers[1]
            if renderServerList then renderServerList() end
            teleportToServer(hopState.Selected,cfg.EventTarget,true)
        end
        cfg.HopSource=oldSource
    end)
end

local function invalidateServerList()
    hopState.Servers={}
    hopState.Selected=nil
    hopState.LastRefresh=0
    if renderServerList then renderServerList() end
end

local function chooseEventTab(label,refresh)
    if not eventByLabel[label] then return end
    activeEventTab=label
    cfg.EventTarget=label
    cfg.HopSource="Quantum Events"
    hopState.CurrentTarget=label
    invalidateServerList()
    if renderEventTabs then renderEventTabs() end
    if redraw then redraw() end
    if refresh then
        task.spawn(function() refreshServers("tab: "..label,true,false) end)
    end
end

local function resetNewServers()
    chooseEventTab(activeEventTab,false)
    genv.__ADZ_HOP_VISITED={}
    table.clear(feedCache)
    invalidateServerList()
    setStatus("Reset • loading new "..activeEventTab.." servers")
    task.spawn(function() refreshServers("reset / new",true,false) end)
end

local function resetHopFilters()
    cfg.HopSource="Auto"
    cfg.EventTarget="Any Event"
    cfg.SortMode="Lowest Players"
    cfg.FeedMaxAge=600
    cfg.AutoInterval=30
    cfg.RefreshPages=3
    cfg.AvoidVisited=true
    cfg.MinPlayers=0
    cfg.MaxPlayers=12
    activeEventTab="Rip Indra"
    invalidateServerList()
    if renderEventTabs then renderEventTabs() end
    if redraw then redraw() end
    setStatus("Filters reset to default")
end

local gui=Instance.new("ScreenGui")
gui.Name="AndepzaiHopFull"
gui.ResetOnSpawn=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
local coreGui=game:GetService("CoreGui")
local attached=pcall(function() gui.Parent=coreGui end)
if not attached or not gui.Parent then gui.Parent=LP:WaitForChild("PlayerGui") end

local function make(class,properties,parentObject)
    local object=Instance.new(class)
    for key,value in pairs(properties or {}) do object[key]=value end
    object.Parent=parentObject
    return object
end

local function round(object,radius)
    make("UICorner",{CornerRadius=UDim.new(0,radius or 10)},object)
end

-- Same clean Andepzai "A" mark used by the original hub launcher.  It is
-- drawn with small frames so the hop script does not need a second image file
-- or depend on getcustomasset.
local function makeAndepzaiLogo(parent,position,size,color)
    local holder=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,Position=position,Size=UDim2.fromOffset(size,size)},parent)
    local scale=size/24
    local function bar(x,y,w,h,angle)
        local piece=make("Frame",{BackgroundColor3=color,BorderSizePixel=0,Position=UDim2.fromOffset(x*scale,y*scale),Size=UDim2.fromOffset(w*scale,h*scale),Rotation=angle or 0},holder)
        round(piece,99)
        return piece
    end
    local function line(x,y,x2,y2,thickness)
        local dx,dy=x2-x,y2-y
        local length=math.sqrt(dx*dx+dy*dy)
        return bar((x+x2-length)/2,(y+y2-(thickness or 2))/2,length,thickness or 2,math.deg(math.atan2(dy,dx)))
    end
    line(5,20,12,3,2.6)
    line(12,3,19,20,2.6)
    bar(8,14,8,2.4)
    return holder
end

local uiConnections={}
local function connect(signal,callback)
    local connection=signal:Connect(callback)
    uiConnections[#uiConnections+1]=connection
    return connection
end

local panel=make("Frame",{
    Name="Main",Size=UDim2.fromOffset(520,650),Position=UDim2.new(.5,-260,.5,-325),
    BackgroundColor3=Color3.fromRGB(16,18,24),BorderSizePixel=0,
},gui)
round(panel,16)
make("UIStroke",{Color=Color3.fromRGB(83,88,108),Transparency=.2,Thickness=1},panel)

local header=make("Frame",{Size=UDim2.new(1,0,0,62),BackgroundColor3=Color3.fromRGB(27,30,41),BorderSizePixel=0},panel)
round(header,16)
make("Frame",{Size=UDim2.new(1,0,0,18),Position=UDim2.new(0,0,1,-18),BackgroundColor3=Color3.fromRGB(27,30,41),BorderSizePixel=0},header)
makeAndepzaiLogo(header,UDim2.fromOffset(14,13),36,Color3.fromRGB(255,174,63))
make("TextLabel",{Text="Andepzai Hop",Font=Enum.Font.GothamBold,TextSize=18,TextColor3=Color3.fromRGB(245,247,252),BackgroundTransparency=1,Position=UDim2.fromOffset(58,8),Size=UDim2.new(1,-125,0,25),TextXAlignment=Enum.TextXAlignment.Left},header)
make("TextLabel",{Text="FULL SERVER BROWSER  •  EVENT FEED  •  AUTO HOP",Font=Enum.Font.GothamMedium,TextSize=9,TextColor3=Color3.fromRGB(155,160,178),BackgroundTransparency=1,Position=UDim2.fromOffset(60,35),Size=UDim2.new(1,-120,0,16),TextXAlignment=Enum.TextXAlignment.Left},header)
local close=make("TextButton",{Text="×",Font=Enum.Font.GothamBold,TextSize=24,TextColor3=Color3.fromRGB(224,228,238),BackgroundTransparency=1,Size=UDim2.fromOffset(42,42),Position=UDim2.new(1,-48,0,8),AutoButtonColor=false},header)

statusLabel=make("TextLabel",{Text="Status: Ready",Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=Color3.fromRGB(187,195,211),BackgroundColor3=Color3.fromRGB(29,32,43),Position=UDim2.fromOffset(14,72),Size=UDim2.new(1,-28,0,32),TextXAlignment=Enum.TextXAlignment.Left},panel)
round(statusLabel,9)
make("UIPadding",{PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,8)},statusLabel)

currentServerLabel=make("TextLabel",{Text="Server: loading...",Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(143,150,168),BackgroundTransparency=1,Position=UDim2.fromOffset(16,108),Size=UDim2.new(1,-32,0,20),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},panel)

eventTabBar=make("ScrollingFrame",{
    Name="EventTabs",Position=UDim2.fromOffset(14,132),Size=UDim2.new(1,-28,0,31),
    BackgroundColor3=Color3.fromRGB(22,25,34),BorderSizePixel=0,CanvasSize=UDim2.fromOffset(0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.X,ScrollingDirection=Enum.ScrollingDirection.X,
    ScrollBarThickness=3,ScrollBarImageColor3=Color3.fromRGB(91,98,120),
},panel)
round(eventTabBar,8)
make("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,3),PaddingBottom=UDim.new(0,3)},eventTabBar)
make("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,4),SortOrder=Enum.SortOrder.LayoutOrder},eventTabBar)
renderEventTabs=function()
    if not eventTabBar or not eventTabBar.Parent then return end
    for _,child in ipairs(eventTabBar:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    table.clear(eventTabButtons)
    for index,definition in ipairs(EVENT_DEFS) do
        local selected=activeEventTab==definition.Label
        local width=math.max(74,#definition.Label*5+18)
        local button=make("TextButton",{
            Text=definition.Label,Font=Enum.Font.GothamBold,TextSize=9,
            TextColor3=selected and Color3.fromRGB(255,205,111) or Color3.fromRGB(198,205,220),
            BackgroundColor3=selected and Color3.fromRGB(65,57,52) or Color3.fromRGB(39,43,56),
            BorderSizePixel=0,AutoButtonColor=false,Size=UDim2.fromOffset(width,25),LayoutOrder=index,
            TextTruncate=Enum.TextTruncate.AtEnd,
        },eventTabBar)
        round(button,6)
        eventTabButtons[definition.Label]=button
        connect(button.Activated,function() chooseEventTab(definition.Label,true) end)
    end
end

local content=make("ScrollingFrame",{
    Name="Content",Position=UDim2.fromOffset(14,171),Size=UDim2.new(1,-28,1,-185),
    BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(0,0,0,0),
    AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=5,ScrollBarImageColor3=Color3.fromRGB(88,94,116),
},panel)
local contentLayout=make("UIListLayout",{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder},content)

local sectionOrder=0
local function addSection(name,description)
    sectionOrder=sectionOrder+1
    local frame=make("Frame",{Size=UDim2.new(1,-8,0,0),AutomaticSize=Enum.AutomaticSize.Y,BackgroundColor3=Color3.fromRGB(23,26,35),BorderSizePixel=0,LayoutOrder=sectionOrder},content)
    round(frame,11)
    make("UIPadding",{PaddingTop=UDim.new(0,9),PaddingBottom=UDim.new(0,9),PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,9)},frame)
    make("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},frame)
    make("TextLabel",{Text=name,Font=Enum.Font.GothamBold,TextSize=13,TextColor3=Color3.fromRGB(241,244,250),BackgroundTransparency=1,Size=UDim2.new(1,0,0,20),TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=1},frame)
    if description and description~="" then
        make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(144,151,168),BackgroundTransparency=1,Size=UDim2.new(1,0,0,17),TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,LayoutOrder=2},frame)
    end
    return frame
end

local function addActionRow(parent,items)
    local row=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,34),LayoutOrder=100+sectionOrder},parent)
    local gap=6
    local width=(1-(#items-1)*gap/330)/#items
    for index,item in ipairs(items) do
        local button=make("TextButton",{
            Text=item[1],Font=Enum.Font.GothamBold,TextSize=10,TextColor3=Color3.fromRGB(246,248,253),
            BackgroundColor3=item[3] or Color3.fromRGB(67,73,94),BorderSizePixel=0,AutoButtonColor=false,
            Position=UDim2.new((index-1)/#items,((index-1)*gap)-((index-1)*gap/#items),0,0),
            Size=UDim2.new(1/#items,-gap+gap/#items,1,0),
        },row)
        round(button,8)
        connect(button.Activated,item[2])
    end
    return row
end

local function addInfo(parent,text)
    return make("TextLabel",{Text=text,Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(151,158,176),BackgroundColor3=Color3.fromRGB(29,32,43),BorderSizePixel=0,Size=UDim2.new(1,0,0,30),TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,LayoutOrder=50},parent)
end

redraw=function()
    for key,control in pairs(controls) do
        if control.Kind=="Toggle" and control.Button and control.Button.Parent then
            local on=cfg[key]==true
            control.Button.Text=on and "ON" or "OFF"
            control.Button.BackgroundColor3=on and Color3.fromRGB(39,158,105) or Color3.fromRGB(55,61,77)
        elseif control.Kind=="Cycle" and control.Button and control.Button.Parent then
            local value=cfg[key]
            local shown=control.Formatter and control.Formatter(value) or tostring(value)
            control.Button.Text=control.Prefix..shown
        elseif control.Kind=="Stepper" and control.ValueLabel and control.ValueLabel.Parent then
            control.ValueLabel.Text=tostring(cfg[key])
        end
    end
end

local function addToggle(parent,key,label,description)
    local row=make("Frame",{BackgroundColor3=Color3.fromRGB(29,32,43),BorderSizePixel=0,Size=UDim2.new(1,0,0,48),LayoutOrder=10},parent)
    round(row,8)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=Color3.fromRGB(239,242,248),BackgroundTransparency=1,Position=UDim2.fromOffset(10,4),Size=UDim2.new(1,-100,0,19),TextXAlignment=Enum.TextXAlignment.Left},row)
    make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=9,TextColor3=Color3.fromRGB(145,151,167),BackgroundTransparency=1,Position=UDim2.fromOffset(10,25),Size=UDim2.new(1,-100,0,16),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},row)
    local button=make("TextButton",{Text="OFF",Font=Enum.Font.GothamBold,TextSize=10,TextColor3=Color3.fromRGB(247,250,254),BackgroundColor3=Color3.fromRGB(55,61,77),BorderSizePixel=0,Position=UDim2.new(1,-72,.5,-14),Size=UDim2.fromOffset(58,28),AutoButtonColor=false},row)
    round(button,8)
    controls[key]={Kind="Toggle",Button=button}
    connect(button.Activated,function()
        local value=not cfg[key]
        if value and (key=="Yama" or key=="Tushita" or key=="Lever") then
            for _,other in ipairs({"Yama","Tushita","Lever"}) do
                if other~=key then stopWorker(other) end
            end
        end
        cfg[key]=value
        if key=="AutoEventHop" then startHopMonitor() end
        if key=="Yama" or key=="Tushita" or key=="Lever" then
            if value then startWorker(key) else stopWorker(key) end
        end
        if key=="AvoidVisited" then invalidateServerList() end
        redraw()
    end)
end

local function addCycle(parent,key,label,values,formatter)
    local row=make("Frame",{BackgroundColor3=Color3.fromRGB(29,32,43),BorderSizePixel=0,Size=UDim2.new(1,0,0,42),LayoutOrder=20},parent)
    round(row,8)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=11,TextColor3=Color3.fromRGB(239,242,248),BackgroundTransparency=1,Position=UDim2.fromOffset(10,0),Size=UDim2.new(.45,0,1,0),TextXAlignment=Enum.TextXAlignment.Left},row)
    local button=make("TextButton",{Text="",Font=Enum.Font.GothamBold,TextSize=10,TextColor3=Color3.fromRGB(235,239,248),BackgroundColor3=Color3.fromRGB(57,64,83),BorderSizePixel=0,Position=UDim2.new(.46,0,0,6),Size=UDim2.new(.54,-10,0,30),AutoButtonColor=false},row)
    round(button,8)
    controls[key]={Kind="Cycle",Button=button,Prefix=label..": ",Values=values,Formatter=formatter}
    local function setValue(value)
        cfg[key]=value
        if key=="EventTarget" then
            hopState.CurrentTarget=value
            if eventByLabel[value] then
                activeEventTab=value
                cfg.HopSource="Quantum Events"
                if renderEventTabs then renderEventTabs() end
            end
        end
        invalidateServerList()
        redraw()
    end
    connect(button.Activated,function()
        local current=cfg[key]
        local index=1
        for i,value in ipairs(values) do if tostring(value)==tostring(current) then index=i;break end end
        index=index%#values+1
        setValue(values[index])
    end)
    return controls[key]
end

local function addStepper(parent,key,label,minValue,maxValue,step)
    local row=make("Frame",{BackgroundColor3=Color3.fromRGB(29,32,43),BorderSizePixel=0,Size=UDim2.new(1,0,0,42),LayoutOrder=21},parent)
    round(row,8)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=11,TextColor3=Color3.fromRGB(239,242,248),BackgroundTransparency=1,Position=UDim2.fromOffset(10,0),Size=UDim2.new(.45,0,1,0),TextXAlignment=Enum.TextXAlignment.Left},row)
    local minus=make("TextButton",{Text="−",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=Color3.fromRGB(238,242,249),BackgroundColor3=Color3.fromRGB(57,64,83),BorderSizePixel=0,Position=UDim2.new(.48,0,0,6),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},row)
    local valueLabel=make("TextLabel",{Text=tostring(cfg[key]),Font=Enum.Font.GothamBold,TextSize=11,TextColor3=Color3.fromRGB(246,248,253),BackgroundTransparency=1,Position=UDim2.new(.48,36,0,0),Size=UDim2.new(.24,0,1,0),TextXAlignment=Enum.TextXAlignment.Center},row)
    local plus=make("TextButton",{Text="+",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=Color3.fromRGB(238,242,249),BackgroundColor3=Color3.fromRGB(57,64,83),BorderSizePixel=0,Position=UDim2.new(1,-40,0,6),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},row)
    round(minus,8);round(plus,8)
    controls[key]={Kind="Stepper",ValueLabel=valueLabel}
    local function change(amount)
        cfg[key]=math.clamp((tonumber(cfg[key]) or minValue)+amount,minValue,maxValue)
        if key=="MinPlayers" then cfg.MaxPlayers=math.max(cfg.MaxPlayers,cfg.MinPlayers) end
        if key=="MaxPlayers" then cfg.MinPlayers=math.min(cfg.MinPlayers,cfg.MaxPlayers) end
        invalidateServerList()
        redraw()
    end
    connect(minus.Activated,function() change(-step) end)
    connect(plus.Activated,function() change(step) end)
end

local jobs=addSection("Automation jobs","The original Yama, Tushita and Temple helpers remain independent from hopping.")
addToggle(jobs,"Yama","Auto Get Yama","Elite Hunters 0/30, then pull Sealed Katana")
addToggle(jobs,"Tushita","Auto Get Tushita","Holy Torch, five torches and Longma")
addToggle(jobs,"Lever","Auto Pull Lever [V4]","Temple of Time lever when the door is ready")
addToggle(jobs,"AutoHop","Auto Hop when waiting","Hop when the selected job cannot find its target")
addToggle(jobs,"AutoEventHop","Auto Hop to event feed","Poll one QuantumOnyx event and hop to its newest server")

local sourceSection=addSection("Hop source and filters","Cycle a control to change it.  Public servers are fetched with pagination; event servers are filtered by age and player count.")
sourceControl=addCycle(sourceSection,"HopSource","Source",{"Auto","Public Servers","Quantum Events"})
eventControl=addCycle(sourceSection,"EventTarget","Target",(function()
    local values={"Any Event"}
    for _,definition in ipairs(EVENT_DEFS) do values[#values+1]=definition.Label end
    return values
end)())
sortControl=addCycle(sourceSection,"SortMode","Sort",{"Lowest Players","Newest Event","Random"})
addCycle(sourceSection,"FeedMaxAge","Feed age",{60,300,600,900,1800},function(value) return formatAge(value) end)
addCycle(sourceSection,"AutoInterval","Auto interval",{15,30,60,120},function(value) return tostring(value).."s" end)
addCycle(sourceSection,"RefreshPages","Public pages",{1,3,5,10},function(value) return tostring(value).." page(s)" end)
addToggle(sourceSection,"AvoidVisited","Avoid visited servers","Keep a short JobId history and skip those servers")
addStepper(sourceSection,"MinPlayers","Minimum players",0,11,1)
addStepper(sourceSection,"MaxPlayers","Maximum players",1,12,1)

local actionSection=addSection("Hop controls","Choose a tab, press Reset for new servers, or click any server row to join it immediately.")
addActionRow(actionSection,{
    {"RESET • SERVER NEW",resetNewServers,Color3.fromRGB(67,91,139)},
    {"HOP SELECTED",manualHopSelected,Color3.fromRGB(78,75,151)},
    {"RANDOM HOP",manualRandomHop,Color3.fromRGB(117,73,130)},
})
addActionRow(actionSection,{
    {"EVENT HOP",manualEventHop,Color3.fromRGB(46,126,111)},
    {"REJOIN",rejoinCurrent,Color3.fromRGB(92,87,106)},
    {"CLEAR VISITED",function()
        genv.__ADZ_HOP_VISITED={}
        table.clear(feedCache)
        setStatus("Visited server history cleared")
        if renderServerList then renderServerList() end
    end,Color3.fromRGB(111,76,83)},
})

local listSection=addSection("Server browser","Click a server row and it will automatically teleport you into that server.")
serverListStatus=make("TextLabel",{Text="No list loaded",Font=Enum.Font.Gotham,TextSize=10,TextColor3=Color3.fromRGB(150,157,174),BackgroundTransparency=1,Size=UDim2.new(1,0,0,18),TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=1},listSection)
serverListFrame=make("ScrollingFrame",{Name="Servers",BackgroundColor3=Color3.fromRGB(18,21,29),BorderSizePixel=0,Size=UDim2.new(1,0,0,184),CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=Color3.fromRGB(88,94,116),LayoutOrder=2},listSection)
round(serverListFrame,8)
make("UIPadding",{PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)},serverListFrame)
make("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},serverListFrame)

renderServerList=function()
    if not serverListFrame or not serverListFrame.Parent then return end
    for _,child in ipairs(serverListFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local list=hopState.Servers or {}
    if serverListStatus and serverListStatus.Parent then
        serverListStatus.Text=(#list>0 and (#list.." server(s) • ") or "No server • ")..(hopState.LastError or "ready")
    end
    for index,server in ipairs(list) do
        if index>40 then break end
        local selected=hopState.Selected and hopState.Selected.Id==server.Id
        local detail=server.Event and (" • "..server.Event.." "..formatAge(server.Age)) or " • public"
        local text=string.format("%02d  %d/%d  %s%s",index,server.Players,server.MaxPlayers,selected and "✓ " or "",detail)
        local row=make("TextButton",{Text=text,Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=selected and Color3.fromRGB(255,206,110) or Color3.fromRGB(221,226,238),BackgroundColor3=selected and Color3.fromRGB(49,52,70) or Color3.fromRGB(28,32,42),BorderSizePixel=0,Size=UDim2.new(1,-10,0,29),AutoButtonColor=false,TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=index},serverListFrame)
        round(row,7)
        make("UIPadding",{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,5)},row)
        connect(row.Activated,function()
            hopState.Selected=server
            setStatus("Joining "..server.Players.." players"..(server.Event and (" • "..server.Event) or ""))
            renderServerList()
            task.spawn(function()
                teleportToServer(server,"clicked server",true)
            end)
        end)
    end
end

local feedSection=addSection("QuantumOnyx feed","Uses the 13 endpoints supplied by you.  It never joins a stale or full entry and falls back to Roblox public servers in Auto mode.")
local feedInfo=addInfo(feedSection,"Feed check: not run")
addActionRow(feedSection,{
    {"CHECK ALL FEEDS",function()
        task.spawn(function()
            setStatus("Checking QuantumOnyx feeds")
            local parts={}
            table.clear(feedCache)
            for _,definition in ipairs(EVENT_DEFS) do
                local list,err=fetchQuantum(definition,false)
                parts[#parts+1]=definition.Label.." "..#list
                if err and err~="No fresh server in feed" then parts[#parts]=parts[#parts].." !" end
            end
            local summary=table.concat(parts,"  •  ")
            feedInfo.Text=summary
            setStatus("Feed check complete")
        end)
    end,Color3.fromRGB(42,123,106)},
    {"HOP EVENT",manualEventHop,Color3.fromRGB(78,75,151)},
})

local sessionSection=addSection("Session and cleanup","Useful actions for the current Roblox server.")
local sessionInfo=addInfo(sessionSection,"JobId: "..string.sub(tostring(game.JobId),1,18).."...")
addActionRow(sessionSection,{
    {"COPY JOB ID",function()
        local setter=genv.setclipboard or setclipboard
        if type(setter)=="function" then pcall(setter,game.JobId);setStatus("JobId copied") else setStatus("Clipboard unavailable") end
    end,Color3.fromRGB(65,83,117)},
    {"COPY SERVER LIST",function()
        local setter=genv.setclipboard or setclipboard
        if type(setter)=="function" then
            local lines={}
            for _,server in ipairs(hopState.Servers or {}) do lines[#lines+1]=server.Id end
            pcall(setter,table.concat(lines,"\n"));setStatus(#lines.." JobId(s) copied")
        else setStatus("Clipboard unavailable") end
    end,Color3.fromRGB(65,83,117)},
})
addActionRow(sessionSection,{
    {"DESTROY HUB",function()
        if type(genv.__ADZ_HOP_DESTROY)=="function" then genv.__ADZ_HOP_DESTROY() end
    end,Color3.fromRGB(111,67,78)},
})

local dragging=false
local dragStart,frameStart
connect(header.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        dragging=true;dragStart=input.Position;frameStart=panel.Position
    end
end)
connect(header.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end
end)
connect(UIS.InputChanged,function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local delta=input.Position-dragStart
        panel.Position=UDim2.new(frameStart.X.Scale,frameStart.X.Offset+delta.X,frameStart.Y.Scale,frameStart.Y.Offset+delta.Y)
    end
end)

local function updateCurrentServer()
    if not currentServerLabel or not currentServerLabel.Parent then return end
    local count=#Players:GetPlayers()
    local maximum=tonumber(Players.MaxPlayers) or 12
    currentServerLabel.Text=string.format("Server: %d/%d players  •  JobId %s  •  visited %d",count,maximum,string.sub(tostring(game.JobId),1,8),#(genv.__ADZ_HOP_VISITED or {}))
end

local function destroyFull()
    if not alive then return end
    alive=false
    for key in pairs(cfg) do cfg[key]=false end
    for key,thread in pairs(workers) do
        if type(task.cancel)=="function" then pcall(task.cancel,thread) end
        workers[key]=nil
    end
    if hopState.Monitor and type(task.cancel)=="function" then pcall(task.cancel,hopState.Monitor) end
    hopState.Monitor=nil
    for _,connection in ipairs(uiConnections) do pcall(connection.Disconnect,connection) end
    table.clear(uiConnections)
    if gui then pcall(gui.Destroy,gui) end
    if genv.__ADZ_HOP_DESTROY==destroyFull then genv.__ADZ_HOP_DESTROY=nil end
end

connect(close.Activated,destroyFull)
genv.__ADZ_HOP_DESTROY=destroyFull
genv.__ADZ_HOP_CONFIG=cfg
redraw()
renderEventTabs()
renderServerList()
updateCurrentServer()
startHopMonitor()
task.spawn(function()
    while aliveNow() do
        updateCurrentServer()
        task.wait(2)
    end
end)
setStatus("Ready • refresh a server list")

end

if false then
-- Khanhly-style presentation layer.  The hop logic above stays unchanged;
-- this block only reorganizes the controls into the rounded window, icon
-- header and bottom tab layout requested for the new interface.
local gui=Instance.new("ScreenGui")
gui.Name="AndepzaiHopKhanhly"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=true
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
local coreGui=game:GetService("CoreGui")
local attached=pcall(function() gui.Parent=coreGui end)
if not attached or not gui.Parent then gui.Parent=LP:WaitForChild("PlayerGui") end

local rgb=Color3.fromRGB
local C={
    base=rgb(15,15,18),card=rgb(25,25,30),track=rgb(38,38,45),pill=rgb(52,52,60),
    accent=rgb(226,196,140),cream=rgb(244,228,192),white=rgb(244,244,247),
    muted=rgb(150,152,165),line=rgb(66,67,78),green=rgb(96,205,157),red=rgb(240,112,116),
    black=rgb(10,10,13),blue=rgb(74,100,156),purple=rgb(100,77,151),teal=rgb(53,133,116),
}

local function make(class,properties,parentObject)
    local object=Instance.new(class)
    for key,value in pairs(properties or {}) do object[key]=value end
    if parentObject then object.Parent=parentObject end
    return object
end

local function round(object,radius)
    return make("UICorner",{CornerRadius=typeof(radius)=="UDim" and radius or UDim.new(0,radius or 10)},object)
end

local function outline(object,color,transparency,thickness)
    return make("UIStroke",{Color=color or C.line,Transparency=transparency or .5,Thickness=thickness or 1},object)
end

-- Draw the Andepzai A mark locally, so the interface keeps its icon without
-- requiring an image asset or a custom-loader API.
local function makeAndepzaiLogo(parent,position,size,color)
    local holder=make("Frame",{BackgroundTransparency=1,BorderSizePixel=0,Position=position,Size=UDim2.fromOffset(size,size)},parent)
    local scale=size/24
    local function bar(x,y,w,h,angle)
        local piece=make("Frame",{BackgroundColor3=color,BorderSizePixel=0,Position=UDim2.fromOffset(x*scale,y*scale),Size=UDim2.fromOffset(w*scale,h*scale),Rotation=angle or 0},holder)
        round(piece,99)
        return piece
    end
    local function line(x,y,x2,y2,thickness)
        local dx,dy=x2-x,y2-y
        local length=math.sqrt(dx*dx+dy*dy)
        return bar((x+x2-length)/2,(y+y2-(thickness or 2))/2,length,thickness or 2,math.deg(math.atan2(dy,dx)))
    end
    line(5,20,12,3,2.6)
    line(12,3,19,20,2.6)
    bar(8,14,8,2.4)
    return holder
end

local uiConnections={}
local function connect(signal,callback)
    local connection=signal:Connect(callback)
    uiConnections[#uiConnections+1]=connection
    return connection
end

local screen=make("Frame",{Name="Screen",Size=UDim2.fromScale(1,1),BackgroundTransparency=1},gui)
local stage=make("Frame",{Name="KhanhlyStage",Size=UDim2.fromOffset(640,520),Position=UDim2.fromScale(.5,.5),AnchorPoint=Vector2.new(.5,.5),BackgroundTransparency=1},screen)
local stageScale=make("UIScale",{Scale=1},stage)
local panel=make("Frame",{Name="Main",Size=UDim2.fromScale(1,1),BackgroundColor3=C.base,BorderSizePixel=0},stage)
round(panel,18)
outline(panel,C.cream,.72,1.2)
make("UIGradient",{Rotation=90,Color=ColorSequence.new(C.base,C.card)},panel)

local header=make("Frame",{Name="Header",Size=UDim2.new(1,0,0,72),BackgroundColor3=rgb(22,22,27),BorderSizePixel=0},panel)
round(header,18)
make("Frame",{Size=UDim2.new(1,0,0,18),Position=UDim2.new(0,0,1,-18),BackgroundColor3=rgb(22,22,27),BorderSizePixel=0},header)
for index,color in ipairs({rgb(48,209,88),rgb(255,83,81),rgb(255,202,40)}) do
    local dot=make("Frame",{Name="Dot"..index,Position=UDim2.fromOffset(16+(index-1)*16,16),Size=UDim2.fromOffset(10,10),BackgroundColor3=color,BorderSizePixel=0},header)
    round(dot,99)
end
makeAndepzaiLogo(header,UDim2.fromOffset(72,14),40,C.accent)
make("TextLabel",{Text="Andepzai Hop",Font=Enum.Font.GothamBold,TextSize=20,TextColor3=C.white,BackgroundTransparency=1,Position=UDim2.fromOffset(124,10),Size=UDim2.new(1,-250,0,27),TextXAlignment=Enum.TextXAlignment.Left},header)
make("TextLabel",{Text="SERVER BROWSER  •  EVENT FEED  •  AUTO HOP",Font=Enum.Font.GothamMedium,TextSize=9,TextColor3=C.muted,BackgroundTransparency=1,Position=UDim2.fromOffset(126,38),Size=UDim2.new(1,-250,0,16),TextXAlignment=Enum.TextXAlignment.Left},header)
local hideButton=make("TextButton",{Name="Hide",Text="−",Font=Enum.Font.GothamBold,TextSize=20,TextColor3=C.accent,BackgroundColor3=C.track,BackgroundTransparency=.2,BorderSizePixel=0,Position=UDim2.new(1,-91,0,15),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},header)
round(hideButton,15)
outline(hideButton,C.accent,.65,1)
local close=make("TextButton",{Name="Close",Text="×",Font=Enum.Font.GothamBold,TextSize=20,TextColor3=C.red,BackgroundColor3=C.track,BackgroundTransparency=.2,BorderSizePixel=0,Position=UDim2.new(1,-51,0,15),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},header)
round(close,15)
outline(close,C.red,.6,1)

statusLabel=make("TextLabel",{Text="Status: Ready",Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=C.white,BackgroundColor3=C.card,BorderSizePixel=0,Position=UDim2.fromOffset(16,82),Size=UDim2.new(1,-32,0,32),TextXAlignment=Enum.TextXAlignment.Left},panel)
round(statusLabel,12)
outline(statusLabel,C.line,.58,1)
make("UIPadding",{PaddingLeft=UDim.new(0,13),PaddingRight=UDim.new(0,10)},statusLabel)
currentServerLabel=make("TextLabel",{Text="Server: loading...",Font=Enum.Font.Gotham,TextSize=10,TextColor3=C.muted,BackgroundTransparency=1,Position=UDim2.fromOffset(18,117),Size=UDim2.new(1,-36,0,17),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},panel)

local pageHost=make("Frame",{Name="Pages",Position=UDim2.fromOffset(12,137),Size=UDim2.new(1,-24,1,-204),BackgroundTransparency=1,ClipsDescendants=true},panel)
local pages={}
local function makePage(name)
    local page=make("ScrollingFrame",{Name=name,Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,ScrollBarImageColor3=C.muted,ScrollingDirection=Enum.ScrollingDirection.Y},pageHost)
    make("UIPadding",{PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,4),PaddingTop=UDim.new(0,2),PaddingBottom=UDim.new(0,6)},page)
    make("UIListLayout",{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder},page)
    pages[#pages+1]=page
    return page
end

local function addSection(parent,name,description)
    local frame=make("Frame",{BackgroundColor3=rgb(23,23,28),BorderSizePixel=0,Size=UDim2.new(1,-8,0,0),AutomaticSize=Enum.AutomaticSize.Y,LayoutOrder=1},parent)
    round(frame,14)
    outline(frame,C.line,.62,1)
    make("UIPadding",{PaddingTop=UDim.new(0,10),PaddingBottom=UDim.new(0,10),PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)},frame)
    make("UIListLayout",{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder},frame)
    make("TextLabel",{Text=name,Font=Enum.Font.GothamBold,TextSize=14,TextColor3=C.white,BackgroundTransparency=1,Size=UDim2.new(1,0,0,21),TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=1},frame)
    if description and description~="" then
        make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=10,TextColor3=C.muted,BackgroundTransparency=1,Size=UDim2.new(1,0,0,17),TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,LayoutOrder=2},frame)
    end
    return frame
end

local function addInfo(parent,value)
    local label=make("TextLabel",{Text=value,Font=Enum.Font.Gotham,TextSize=10,TextColor3=rgb(184,184,196),BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,32),TextXAlignment=Enum.TextXAlignment.Left,TextWrapped=true,LayoutOrder=50},parent)
    round(label,9)
    make("UIPadding",{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,7)},label)
    return label
end

local function addActionRow(parent,items)
    local row=make("Frame",{BackgroundTransparency=1,Size=UDim2.new(1,0,0,35),LayoutOrder=80},parent)
    local count=#items
    local gap=6
    for index,item in ipairs(items) do
        local button=make("TextButton",{Text=item[1],Font=Enum.Font.GothamBold,TextSize=10,TextColor3=C.white,BackgroundColor3=item[3] or C.pill,BorderSizePixel=0,AutoButtonColor=false,Position=UDim2.new((index-1)/count,(index-1)*gap/count,0,0),Size=UDim2.new(1/count,-gap*(count-1)/count,1,0)},row)
        round(button,10)
        connect(button.Activated,item[2])
    end
    return row
end

redraw=function()
    for key,control in pairs(controls) do
        if control.Kind=="Toggle" and control.Button and control.Button.Parent then
            local on=cfg[key]==true
            control.Button.Text=on and "ON" or "OFF"
            control.Button.BackgroundColor3=on and C.green or C.pill
            control.Button.TextColor3=on and C.black or C.white
        elseif control.Kind=="Cycle" and control.Button and control.Button.Parent then
            local value=cfg[key]
            local shown=control.Formatter and control.Formatter(value) or tostring(value)
            control.Button.Text=control.Prefix..shown
        elseif control.Kind=="Stepper" and control.ValueLabel and control.ValueLabel.Parent then
            control.ValueLabel.Text=tostring(cfg[key])
        end
    end
end

local function addToggle(parent,key,label,description)
    local row=make("Frame",{BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,48),LayoutOrder=10},parent)
    round(row,10)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=12,TextColor3=C.white,BackgroundTransparency=1,Position=UDim2.fromOffset(10,4),Size=UDim2.new(1,-105,0,19),TextXAlignment=Enum.TextXAlignment.Left},row)
    make("TextLabel",{Text=description,Font=Enum.Font.Gotham,TextSize=9,TextColor3=C.muted,BackgroundTransparency=1,Position=UDim2.fromOffset(10,25),Size=UDim2.new(1,-105,0,16),TextXAlignment=Enum.TextXAlignment.Left,TextTruncate=Enum.TextTruncate.AtEnd},row)
    local button=make("TextButton",{Text="OFF",Font=Enum.Font.GothamBold,TextSize=10,TextColor3=C.white,BackgroundColor3=C.pill,BorderSizePixel=0,Position=UDim2.new(1,-70,.5,-14),Size=UDim2.fromOffset(58,28),AutoButtonColor=false},row)
    round(button,9)
    controls[key]={Kind="Toggle",Button=button}
    connect(button.Activated,function()
        local value=not cfg[key]
        if value and (key=="Yama" or key=="Tushita" or key=="Lever") then
            for _,other in ipairs({"Yama","Tushita","Lever"}) do
                if other~=key then stopWorker(other) end
            end
        end
        cfg[key]=value
        if key=="AutoEventHop" then startHopMonitor() end
        if key=="Yama" or key=="Tushita" or key=="Lever" then
            if value then startWorker(key) else stopWorker(key) end
        end
        if key=="AvoidVisited" then invalidateServerList() end
        redraw()
    end)
end

local function addCycle(parent,key,label,values,formatter)
    local row=make("Frame",{BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,42),LayoutOrder=20},parent)
    round(row,10)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=11,TextColor3=C.white,BackgroundTransparency=1,Position=UDim2.fromOffset(10,0),Size=UDim2.new(.43,0,1,0),TextXAlignment=Enum.TextXAlignment.Left},row)
    local button=make("TextButton",{Text="",Font=Enum.Font.GothamBold,TextSize=10,TextColor3=C.cream,BackgroundColor3=C.pill,BorderSizePixel=0,Position=UDim2.new(.45,0,0,6),Size=UDim2.new(.55,-10,0,30),AutoButtonColor=false,TextTruncate=Enum.TextTruncate.AtEnd},row)
    round(button,9)
    controls[key]={Kind="Cycle",Button=button,Prefix=label..": ",Values=values,Formatter=formatter}
    local function setValue(value)
        cfg[key]=value
        if key=="EventTarget" then
            hopState.CurrentTarget=value
            if eventByLabel[value] then
                activeEventTab=value
                cfg.HopSource="Quantum Events"
                if renderEventTabs then renderEventTabs() end
            end
        end
        invalidateServerList()
        redraw()
    end
    connect(button.Activated,function()
        local current=cfg[key]
        local index=1
        for i,value in ipairs(values) do if tostring(value)==tostring(current) then index=i break end end
        index=index%#values+1
        setValue(values[index])
    end)
    return controls[key]
end

local function addStepper(parent,key,label,minValue,maxValue,step)
    local row=make("Frame",{BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,42),LayoutOrder=21},parent)
    round(row,10)
    make("TextLabel",{Text=label,Font=Enum.Font.GothamMedium,TextSize=11,TextColor3=C.white,BackgroundTransparency=1,Position=UDim2.fromOffset(10,0),Size=UDim2.new(.45,0,1,0),TextXAlignment=Enum.TextXAlignment.Left},row)
    local minus=make("TextButton",{Text="−",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=C.white,BackgroundColor3=C.pill,BorderSizePixel=0,Position=UDim2.new(.49,0,0,6),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},row)
    local valueLabel=make("TextLabel",{Text=tostring(cfg[key]),Font=Enum.Font.GothamBold,TextSize=11,TextColor3=C.cream,BackgroundTransparency=1,Position=UDim2.new(.49,36,0,0),Size=UDim2.new(.22,0,1,0),TextXAlignment=Enum.TextXAlignment.Center},row)
    local plus=make("TextButton",{Text="+",Font=Enum.Font.GothamBold,TextSize=16,TextColor3=C.white,BackgroundColor3=C.pill,BorderSizePixel=0,Position=UDim2.new(1,-40,0,6),Size=UDim2.fromOffset(30,30),AutoButtonColor=false},row)
    round(minus,9);round(plus,9)
    controls[key]={Kind="Stepper",ValueLabel=valueLabel}
    local function change(amount)
        cfg[key]=math.clamp((tonumber(cfg[key]) or minValue)+amount,minValue,maxValue)
        if key=="MinPlayers" then cfg.MaxPlayers=math.max(cfg.MaxPlayers,cfg.MinPlayers) end
        if key=="MaxPlayers" then cfg.MinPlayers=math.min(cfg.MinPlayers,cfg.MaxPlayers) end
        invalidateServerList()
        redraw()
    end
    connect(minus.Activated,function() change(-step) end)
    connect(plus.Activated,function() change(step) end)
end

local serverPage=makePage("Server")
local eventsPage=makePage("Events")
local jobsPage=makePage("Jobs")
local settingsPage=makePage("Settings")
for index,page in ipairs(pages) do page.Visible=index==1 end

local actionSection=addSection(serverPage,"Hop controls","Choose a source, reset to get a fresh list, or click a server row to join it.")
addActionRow(actionSection,{
    {"SERVER NEW",resetNewServers,C.blue},
    {"SELECTED",manualHopSelected,C.purple},
    {"RANDOM",manualRandomHop,rgb(117,73,130)},
})
addActionRow(actionSection,{
    {"EVENT HOP",manualEventHop,C.teal},
    {"REJOIN",rejoinCurrent,rgb(92,87,106)},
    {"CLEAR",function()
        genv.__ADZ_HOP_VISITED={}
        table.clear(feedCache)
        setStatus("Visited server history cleared")
        if renderServerList then renderServerList() end
    end,rgb(111,76,83)},
})

local listSection=addSection(serverPage,"Server browser","Click a row to join immediately. New servers are filtered by player count and visited history.")
serverListStatus=make("TextLabel",{Text="No list loaded",Font=Enum.Font.Gotham,TextSize=10,TextColor3=C.muted,BackgroundTransparency=1,Size=UDim2.new(1,0,0,18),TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=1},listSection)
serverListFrame=make("ScrollingFrame",{Name="Servers",BackgroundColor3=rgb(18,18,22),BorderSizePixel=0,Size=UDim2.new(1,0,0,170),CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=C.muted,LayoutOrder=2},listSection)
round(serverListFrame,10)
make("UIPadding",{PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)},serverListFrame)
make("UIListLayout",{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},serverListFrame)

renderServerList=function()
    if not serverListFrame or not serverListFrame.Parent then return end
    for _,child in ipairs(serverListFrame:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    local list=hopState.Servers or {}
    if serverListStatus and serverListStatus.Parent then
        serverListStatus.Text=(#list>0 and (#list.." server(s) • ") or "No server • ")..(hopState.LastError or "ready")
    end
    for index,server in ipairs(list) do
        if index>40 then break end
        local selected=hopState.Selected and hopState.Selected.Id==server.Id
        local detail=server.Event and (" • "..server.Event.." "..formatAge(server.Age)) or " • public"
        local shortId=string.sub(tostring(server.Id or ""),1,8)
        local label=string.format("%02d  %d/%d  %s%s  [%s]",index,server.Players,server.MaxPlayers,selected and "✓ " or "",detail,shortId)
        local row=make("TextButton",{Text=label,Font=Enum.Font.GothamMedium,TextSize=10,TextColor3=selected and C.accent or C.white,BackgroundColor3=selected and rgb(49,49,56) or rgb(28,28,34),BorderSizePixel=0,Size=UDim2.new(1,-10,0,29),AutoButtonColor=false,TextXAlignment=Enum.TextXAlignment.Left,LayoutOrder=index},serverListFrame)
        round(row,8)
        make("UIPadding",{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,5)},row)
        connect(row.Activated,function()
            hopState.Selected=server
            setStatus("Joining "..server.Players.." players"..(server.Event and (" • "..server.Event) or ""))
            renderServerList()
            task.spawn(function() teleportToServer(server,"clicked server",true) end)
        end)
    end
end

local eventSection=addSection(eventsPage,"Event targets","The 13 QuantumOnyx tabs you supplied. Select one to refresh its newest servers.")
eventTabBar=make("ScrollingFrame",{Name="EventTabs",BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,84),CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.X,ScrollingDirection=Enum.ScrollingDirection.X,ScrollBarThickness=3,ScrollBarImageColor3=C.muted,LayoutOrder=3},eventSection)
round(eventTabBar,10)
make("UIPadding",{PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5),PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5)},eventTabBar)
make("UIListLayout",{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder},eventTabBar)
renderEventTabs=function()
    if not eventTabBar or not eventTabBar.Parent then return end
    for _,child in ipairs(eventTabBar:GetChildren()) do
        if child:IsA("TextButton") then child:Destroy() end
    end
    table.clear(eventTabButtons)
    for index,definition in ipairs(EVENT_DEFS) do
        local selected=activeEventTab==definition.Label
        local width=math.max(82,#definition.Label*5+22)
        local button=make("TextButton",{Text=definition.Label,Font=Enum.Font.GothamBold,TextSize=9,TextColor3=selected and C.accent or C.white,BackgroundColor3=selected and rgb(65,57,52) or rgb(45,45,54),BorderSizePixel=0,AutoButtonColor=false,Size=UDim2.fromOffset(width,27),LayoutOrder=index,TextTruncate=Enum.TextTruncate.AtEnd},eventTabBar)
        round(button,8)
        eventTabButtons[definition.Label]=button
        connect(button.Activated,function() chooseEventTab(definition.Label,true) end)
    end
end
local feedSection=addSection(eventsPage,"QuantumOnyx feed","Uses all 13 API endpoints and rejects stale or full entries before joining.")
local feedInfo=addInfo(feedSection,"Feed check: not run")
addActionRow(feedSection,{
    {"CHECK ALL",function()
        task.spawn(function()
            setStatus("Checking QuantumOnyx feeds")
            local parts={}
            table.clear(feedCache)
            for _,definition in ipairs(EVENT_DEFS) do
                local list,err=fetchQuantum(definition,false)
                parts[#parts+1]=definition.Label.." "..#list
                if err and err~="No fresh server in feed" then parts[#parts]=parts[#parts].." !" end
            end
            feedInfo.Text=table.concat(parts,"  •  ")
            setStatus("Feed check complete")
        end)
    end,C.teal},
    {"HOP EVENT",manualEventHop,C.purple},
})
addInfo(feedSection,"After selecting an event, open the Server tab to view its server list. Clicking a row joins it automatically.")

local jobs=addSection(jobsPage,"Automation jobs","Yama, Tushita and Temple helpers are independent. Only one item job runs at a time.")
addToggle(jobs,"Yama","Auto Get Yama","Farm Elite Hunters 0/30, then pull Sealed Katana")
addToggle(jobs,"Tushita","Auto Get Tushita","Holy Torch, five torches and Longma")
addToggle(jobs,"Lever","Auto Pull Lever [V4]","Temple of Time lever when the door is ready")
addToggle(jobs,"AutoHop","Auto Hop when waiting","Hop when the selected job cannot find its target")
addToggle(jobs,"AutoEventHop","Auto Hop to event feed","Poll one QuantumOnyx event and hop to its newest server")

local sourceSection=addSection(settingsPage,"Hop source and filters","Tap a value to cycle it. Public servers use pagination; event servers are filtered by age and player count.")
sourceControl=addCycle(sourceSection,"HopSource","Source",{"Auto","Public Servers","Quantum Events"})
eventControl=addCycle(sourceSection,"EventTarget","Target",(function()
    local values={"Any Event"}
    for _,definition in ipairs(EVENT_DEFS) do values[#values+1]=definition.Label end
    return values
end)())
sortControl=addCycle(sourceSection,"SortMode","Sort",{"Lowest Players","Newest Event","Random"})
addCycle(sourceSection,"FeedMaxAge","Feed age",{60,300,600,900,1800},function(value) return formatAge(value) end)
addCycle(sourceSection,"AutoInterval","Auto interval",{15,30,60,120},function(value) return tostring(value).."s" end)
addCycle(sourceSection,"RefreshPages","Public pages",{1,3,5,10},function(value) return tostring(value).." page(s)" end)
addToggle(sourceSection,"AvoidVisited","Avoid visited servers","Keep a short JobId history and skip those servers")
addStepper(sourceSection,"MinPlayers","Minimum players",0,11,1)
addStepper(sourceSection,"MaxPlayers","Maximum players",1,12,1)

local sessionSection=addSection(settingsPage,"Session and cleanup","Utilities for the current Roblox server.")
local sessionInfo=addInfo(sessionSection,"JobId: "..string.sub(tostring(game.JobId),1,18).."...")
addActionRow(sessionSection,{
    {"COPY JOB ID",function()
        local setter=genv.setclipboard or setclipboard
        if type(setter)=="function" then pcall(setter,game.JobId);setStatus("JobId copied") else setStatus("Clipboard unavailable") end
    end,C.blue},
    {"COPY LIST",function()
        local setter=genv.setclipboard or setclipboard
        if type(setter)=="function" then
            local lines={}
            for _,server in ipairs(hopState.Servers or {}) do lines[#lines+1]=server.Id end
            pcall(setter,table.concat(lines,"\n"));setStatus(#lines.." JobId(s) copied")
        else setStatus("Clipboard unavailable") end
    end,C.blue},
})
addActionRow(sessionSection,{
    {"DESTROY HUB",function()
        if type(genv.__ADZ_HOP_DESTROY)=="function" then genv.__ADZ_HOP_DESTROY() end
    end,C.red},
})

local nav=make("Frame",{Name="BottomTabs",Position=UDim2.new(.5,-240,1,-65),Size=UDim2.fromOffset(480,54),BackgroundColor3=C.card,BorderSizePixel=0},panel)
round(nav,19)
outline(nav,C.line,.55,1)
local navRail=make("Frame",{Position=UDim2.fromOffset(5,5),Size=UDim2.new(1,-10,1,-10),BackgroundTransparency=1},nav)
local navTitles={"Server","Events","Jobs","Settings"}
local navIcons={"⌂","◇","⚔","⚙"}
local navButtons={}
local currentPage=1
local function tintNav()
    for i,button in ipairs(navButtons) do
        local selected=i==currentPage
        button.BackgroundColor3=selected and C.pill or C.card
        button.BackgroundTransparency=selected and .05 or 1
        button.TextColor3=selected and C.accent or C.muted
    end
end
local function selectPage(index)
    if not pages[index] or index==currentPage then return end
    pages[currentPage].Visible=false
    currentPage=index
    pages[currentPage].Visible=true
    tintNav()
end
for index,title in ipairs(navTitles) do
    local button=make("TextButton",{Text=navIcons[index].."\n"..title,Font=Enum.Font.GothamBold,TextSize=12,TextColor3=C.muted,BackgroundColor3=C.card,BackgroundTransparency=1,BorderSizePixel=0,AutoButtonColor=false,Position=UDim2.new((index-1)/#navTitles,0,0,0),Size=UDim2.new(1/#navTitles,0,1,0),TextYAlignment=Enum.TextYAlignment.Center},navRail)
    round(button,14)
    navButtons[index]=button
    connect(button.Activated,function() selectPage(index) end)
end
tintNav()

local dragging=false
local dragStart,frameStart
connect(header.InputBegan,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        dragging=true
        dragStart=input.Position
        frameStart=stage.Position
    end
end)
connect(header.InputEnded,function(input)
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then dragging=false end
end)
connect(UIS.InputChanged,function(input)
    if dragging and (input.UserInputType==Enum.UserInputType.MouseMovement or input.UserInputType==Enum.UserInputType.Touch) then
        local delta=input.Position-dragStart
        stage.Position=UDim2.new(frameStart.X.Scale,frameStart.X.Offset+delta.X,frameStart.Y.Scale,frameStart.Y.Offset+delta.Y)
    end
end)

local function resize()
    local size=screen.AbsoluteSize
    if size.X<1 or size.Y<1 then return end
    stageScale.Scale=math.clamp(math.min((size.X-18)/640,(size.Y-18)/520),.45,1.12)
end
connect(screen:GetPropertyChangedSignal("AbsoluteSize"),resize)
resize()

local dock=make("TextButton",{Name="Launcher",Text="",BackgroundColor3=C.black,BorderSizePixel=0,Position=UDim2.new(.5,-28,1,-72),Size=UDim2.fromOffset(56,56),AutoButtonColor=false,Visible=false},screen)
round(dock,28)
outline(dock,C.accent,.35,1.4)
makeAndepzaiLogo(dock,UDim2.fromOffset(11,11),34,C.accent)
local function showWindow()
    panel.Visible=true
    dock.Visible=false
end
local function hideWindow()
    panel.Visible=false
    dock.Visible=true
end

local function updateCurrentServer()
    if not currentServerLabel or not currentServerLabel.Parent then return end
    local count=#Players:GetPlayers()
    local maximum=tonumber(Players.MaxPlayers) or 12
    currentServerLabel.Text=string.format("Server: %d/%d players  •  JobId %s  •  visited %d",count,maximum,string.sub(tostring(game.JobId),1,8),#(genv.__ADZ_HOP_VISITED or {}))
end

local function destroyFull()
    if not alive then return end
    alive=false
    for key in pairs(cfg) do cfg[key]=false end
    for key,thread in pairs(workers) do
        if type(task.cancel)=="function" then pcall(task.cancel,thread) end
        workers[key]=nil
    end
    if hopState.Monitor and type(task.cancel)=="function" then pcall(task.cancel,hopState.Monitor) end
    hopState.Monitor=nil
    for _,connection in ipairs(uiConnections) do pcall(connection.Disconnect,connection) end
    table.clear(uiConnections)
    if gui then pcall(gui.Destroy,gui) end
    if genv.__ADZ_HOP_DESTROY==destroyFull then genv.__ADZ_HOP_DESTROY=nil end
end

connect(hideButton.Activated,hideWindow)
connect(dock.Activated,showWindow)
connect(close.Activated,destroyFull)
genv.__ADZ_HOP_DESTROY=destroyFull
genv.__ADZ_HOP_CONFIG=cfg
redraw()
renderEventTabs()
renderServerList()
updateCurrentServer()
startHopMonitor()
task.spawn(function()
    while aliveNow() do
        updateCurrentServer()
        task.wait(2)
    end
end)
setStatus("Ready • choose a tab or refresh servers")

end

-- These callbacks must stay outside the disabled legacy UI blocks.  The
-- active Khanhly shell below uses the same hop actions at build time.
local function formatAge(seconds)
    seconds=math.max(0,math.floor(tonumber(seconds) or 0))
    if seconds<60 then return seconds.."s" end
    if seconds<3600 then return math.floor(seconds/60).."m" end
    return math.floor(seconds/3600).."h"
end

local function manualRefresh()
    task.spawn(function() refreshServers("manual",true,false) end)
end

local function manualHopSelected()
    task.spawn(function()
        if not hopState.Selected then
            local found=refreshServers("select",true,false)
            if not found then return end
            hopState.Selected=hopState.Servers[1]
        end
        teleportToServer(hopState.Selected,"selected",true)
    end)
end

local function manualRandomHop()
    task.spawn(function()
        local found=refreshServers("random",true,false)
        if not found then return end
        local index=math.random(1,#hopState.Servers)
        hopState.Selected=hopState.Servers[index]
        if renderServerList then renderServerList() end
        teleportToServer(hopState.Selected,"random",true)
    end)
end

local function manualEventHop()
    task.spawn(function()
        if cfg.EventTarget=="Any Event" then
            setStatus("Select one event before using Event Hop")
            return
        end
        local oldSource=cfg.HopSource
        cfg.HopSource="Quantum Events"
        local found=refreshServers("event: "..cfg.EventTarget,true,false)
        if found then
            hopState.Selected=hopState.Servers[1]
            if renderServerList then renderServerList() end
            teleportToServer(hopState.Selected,cfg.EventTarget,true)
        end
        cfg.HopSource=oldSource
    end)
end

local function invalidateServerList()
    hopState.Servers={}
    hopState.Selected=nil
    hopState.LastRefresh=0
    if renderServerList then renderServerList() end
end

local function chooseEventTab(label,refresh)
    if not eventByLabel[label] then return end
    activeEventTab=label
    cfg.EventTarget=label
    cfg.HopSource="Quantum Events"
    hopState.CurrentTarget=label
    invalidateServerList()
    if renderEventTabs then renderEventTabs() end
    if redraw then redraw() end
    if refresh then task.spawn(function() refreshServers("tab: "..label,true,false) end) end
end

local function resetNewServers()
    chooseEventTab(activeEventTab,false)
    genv.__ADZ_HOP_VISITED={}
    table.clear(feedCache)
    invalidateServerList()
    setStatus("Reset • loading new "..activeEventTab.." servers")
    task.spawn(function() refreshServers("reset / new",true,false) end)
end

-- Complete Khanhly-style shell.  This is the active presentation layer; the
-- hop workers and QuantumOnyx API logic remain above this UI-only block.
do
local Hub={}
local dead=false
local connections={}
local running={}
local state="intro"
local current=1
local modal=false
local drag
local windowPosition=UDim2.fromScale(.5,.5)
local stopIntro
local cancelSwipe=function() end

local prefs={blur=true,reduced=false,transparency=8}
local gui=Instance.new("ScreenGui")
gui.Name="AndepzaiHopKhanhly"
gui.ResetOnSpawn=false
gui.IgnoreGuiInset=true
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
local coreGui=game:GetService("CoreGui")
local attached=pcall(function() gui.Parent=coreGui end)
if not attached or not gui.Parent then gui.Parent=LP:WaitForChild("PlayerGui") end

local rgb=Color3.fromRGB
local C={
    base=rgb(15,15,18),card=rgb(25,25,30),track=rgb(38,38,45),pill=rgb(52,52,60),
    accent=rgb(226,196,140),cream=rgb(244,228,192),white=rgb(244,244,247),
    muted=rgb(150,152,165),line=rgb(66,67,78),green=rgb(96,205,157),red=rgb(240,112,116),
    black=rgb(10,10,13),blue=rgb(74,100,156),purple=rgb(100,77,151),teal=rgb(53,133,116),
}
local logoAsset=""
do
    local configured=tostring(genv.__ADZ_HOP_ICON_ID or "")
    if configured~="" then
        logoAsset=configured:match("^rbxasset") and configured or ("rbxassetid://"..configured)
    end
    if logoAsset=="" then
        local loader=genv.getcustomasset
        if type(loader)~="function" and type(getcustomasset)=="function" then loader=getcustomasset end
        if type(loader)~="function" and type(syn)=="table" and type(syn.getcustomasset)=="function" then loader=syn.getcustomasset end
        if type(loader)=="function" then
            -- Prefer the exact ADZ image supplied for this build.  The small
            -- compatibility filename remains as a fallback for old folders.
            for _,fileName in ipairs({"1000382628.png","andepzai_hop_icon.png"}) do
                local ok,result=pcall(loader,fileName)
                if ok and type(result)=="string" and result~="" then logoAsset=result;break end
            end
        end
    end
end
local center=Vector2.new(.5,.5)
local full=UDim2.fromScale(1,1)
local middle=UDim2.fromScale(.5,.5)
local origin=UDim2.fromOffset(0,0)
local px=UDim2.fromOffset
local rel=UDim2.fromScale

local function create(class,parent,props)
    local object=Instance.new(class)
    for key,value in pairs(props or {}) do object[key]=value end
    if parent then object.Parent=parent end
    return object
end
local function watch(signal,callback)
    if dead or not signal or type(callback)~="function" then return nil end
    local ok,connection=pcall(function()
        return signal:Connect(function(...)
            local callbackOk,callbackError=pcall(callback,...)
            if not callbackOk and not dead then
                setStatus("UI callback error: "..tostring(callbackError))
            end
        end)
    end)
    if not ok or not connection then return nil end
    connections[#connections+1]=connection
    return connection
end
local function round(object,radius)
    return create("UICorner",object,{CornerRadius=typeof(radius)=="UDim" and radius or UDim.new(0,radius or 10)})
end
local function border(object,color,alpha,thickness)
    return create("UIStroke",object,{Color=color or C.line,Transparency=alpha or .5,Thickness=thickness or 1})
end
local function box(parent,name,pos,size,color,radius,z)
    local object=create("Frame",parent,{Name=name,Position=pos,Size=size,BorderSizePixel=0,BackgroundColor3=color or C.base,BackgroundTransparency=color and 0 or 1,ZIndex=z or 1})
    if radius then round(object,radius) end
    return object
end
local function text(parent,name,value,pos,size,color,fontSize,align,font)
    return create("TextLabel",parent,{Name=name,BackgroundTransparency=1,Position=pos,Size=size,Text=value,TextColor3=color or C.white,Font=font or Enum.Font.Gotham,TextSize=fontSize or 14,TextXAlignment=align or Enum.TextXAlignment.Center,TextTruncate=Enum.TextTruncate.AtEnd,ZIndex=2})
end
local function button(parent,name,pos,size,label,color,fontSize)
    return create("TextButton",parent,{Name=name,Position=pos,Size=size,BackgroundTransparency=1,BorderSizePixel=0,AutoButtonColor=false,Text=label or "",TextColor3=color or C.white,Font=Enum.Font.GothamBold,TextSize=fontSize or 15,ZIndex=3})
end
local function motion(t,style,direction)
    return TweenInfo.new(t,style or Enum.EasingStyle.Quart,direction or Enum.EasingDirection.Out)
end
local quick=motion(.15)
local slide=motion(.28,Enum.EasingStyle.Quint)
local function cancel(object)
    local tween=running[object]
    if tween then running[object]=nil;pcall(tween.Cancel,tween) end
end
local function animate(object,info,goal,finished)
    if dead or not object or not object.Parent then return end
    cancel(object)
    if prefs.reduced then
        for key,value in pairs(goal) do object[key]=value end
        if finished then finished() end
        return
    end
    local ok,tween=pcall(TweenService.Create,TweenService,object,info,goal)
    if not ok or not tween then
        for key,value in pairs(goal) do object[key]=value end
        if finished then finished() end
        return
    end
    running[object]=tween
    local function onCompleted(status)
        if running[object]~=tween then return end
        running[object]=nil
        if not dead and status==Enum.PlaybackState.Completed and finished then finished() end
    end
    local connected=pcall(function()
        tween.Completed:Once(onCompleted)
    end)
    if not connected then
        pcall(function()
            tween.Completed:Connect(onCompleted)
        end)
    end
    tween:Play()
end

local screen=box(gui,"Screen",origin,full)
local stage=box(screen,"Stage",UDim2.new(.5,0,1,60),px(640,560))
stage.AnchorPoint=center
local stageScale=create("UIScale",stage,{Scale=1})
local twin=box(stage,"Second circle",middle,px(38,38),C.black,40,3)
twin.AnchorPoint=center;twin.Visible=false
local main=box(stage,"Main",middle,px(28,28),C.black,nil,2)
main.AnchorPoint=center
local corners=round(main,UDim.new(.5,0))
local tint=box(main,"Glass tint",origin,full,C.base,18)
tint.Visible=false
local root=box(main,"Content",origin,full,nil,nil,2)
root.Visible=false
local dock=button(screen,"Launcher",UDim2.new(.5,-28,1,-62),px(56,56),"",C.accent,18)
round(dock,28);border(dock,C.accent,.35,1.4)

local function makeLogo(parent,pos,size,color,circleMask)
    local holder=box(parent,"ADZ logo",pos,px(size,size),nil,nil,4)
    holder.ClipsDescendants=true
    round(holder,circleMask and UDim.new(.5,0) or UDim.new(.22,0))
    if logoAsset~="" then
        create("ImageLabel",holder,{Name="ADZ image",Position=origin,Size=full,BackgroundTransparency=1,Image=logoAsset,ScaleType=circleMask and Enum.ScaleType.Crop or Enum.ScaleType.Fit,ZIndex=4})
        return holder
    end
    -- Text fallback is only for executors that cannot load local assets; it
    -- deliberately avoids the old standalone “A” glyph.
    local fallback=text(holder,"ADZ fallback","DZ",origin,full,color,math.max(10,math.floor(size*.34)),Enum.TextXAlignment.Center,Enum.Font.GothamBold)
    fallback.TextScaled=true
    return holder
end
makeLogo(dock,px(7,7),42,C.accent,true)

local nativeBlur,sceneBlur,blurAmount
do
    local ok,native=pcall(function()
        local object=Instance.new("UIBlur")
        object.Enabled=false
        object.Strength=Enum.UIBlurStrength.Medium
        object.Parent=tint
        return object
    end)
    if ok then nativeBlur=native end
    sceneBlur=create("BlurEffect",nil,{Name="AndepzaiHopBlur",Enabled=false,Size=0})
    blurAmount=create("NumberValue",tint,{Name="Blur amount",Value=0})
    local function renderBlur()
        if dead then return end
        local amount=math.clamp(blurAmount.Value,0,1)
        if nativeBlur then nativeBlur.Enabled=amount>0 and not prefs.reduced end
        if sceneBlur then sceneBlur.Size=16*amount;sceneBlur.Enabled=amount>0 and not nativeBlur end
    end
    watch(blurAmount.Changed,renderBlur)
end
local function setBlur(enabled,immediate)
    if dead then return end
    local target=enabled and 1 or 0
    if not prefs.blur then target=0 end
    if immediate or prefs.reduced then blurAmount.Value=target
    else animate(blurAmount,motion(.22,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),{Value=target}) end
    if target>0 and sceneBlur and not nativeBlur then
        sceneBlur.Parent=game:GetService("Lighting")
    elseif sceneBlur and target==0 then
        sceneBlur.Parent=nil
    end
end

local rim=border(main,C.cream,.3,1.2)
local header=box(root,"Header",px(16,8),UDim2.new(1,-32,0,44))
for index,color in ipairs({rgb(48,209,88),rgb(255,83,81),rgb(255,202,40)}) do
    local dot=box(header,"Dot"..index,px(4+(index-1)*17,16),px(11,11),color,6)
    border(dot,C.white,.82,1)
end
makeLogo(header,px(58,4),36,C.accent,false)
local heading=text(header,"Heading","Andepzai Hop",px(102,0),px(190,44),C.white,21,Enum.TextXAlignment.Left,Enum.Font.GothamBold)
local windowStrip=box(header,"Window controls",UDim2.new(1,-72,0,4),px(68,34),rgb(255,255,255),17)
windowStrip.BackgroundTransparency=.9
local function windowIcon(name,x,offset,color,edge,fallback)
    local icon=create("ImageButton",windowStrip,{Name=name,Image="rbxassetid://130092761204623",ImageRectSize=Vector2.new(32,32),ImageRectOffset=offset,ImageColor3=color,AnchorPoint=center,Position=px(x+12.5,16.5),Size=px(25,25),AutoButtonColor=false,BackgroundColor3=rgb(255,255,255),BackgroundTransparency=.94,BorderSizePixel=0,ZIndex=4})
    round(icon,UDim.new(.5,0));border(icon,edge,.55,1.4)
    local glyph=text(icon,"Fallback",fallback,origin,full,color,20,Enum.TextXAlignment.Center,Enum.Font.GothamBold)
    glyph.ZIndex=5
    local function updateGlyph() glyph.Visible=not icon.IsLoaded end
    watch(icon:GetPropertyChangedSignal("IsLoaded"),updateGlyph);updateGlyph()
    local press=create("UIScale",icon,{Scale=1})
    watch(icon.MouseEnter,function() animate(press,quick,{Scale=1.09}) end)
    watch(icon.MouseLeave,function() animate(press,quick,{Scale=1}) end)
    watch(icon.Activated,function() animate(press,quick,{Scale=1}) end)
    return icon
end
local hideButton=windowIcon("Hide",6.8,Vector2.new(448,992),C.accent,C.accent,"−")
local closeButton=windowIcon("Close",38.8,Vector2.new(320,384),C.red,C.red,"×")
local headerLine=box(root,"Header line",px(20,55),UDim2.new(1,-40,0,1),C.line)
headerLine.BackgroundTransparency=.45

local view=create("CanvasGroup",root,{Name="Pages",Position=px(5,60),Size=UDim2.new(1,-10,1,-132),BackgroundTransparency=1,GroupTransparency=0,ClipsDescendants=true})
local pages={}
local function makePage(name)
    local page=create("ScrollingFrame",view,{Name=name,Size=full,BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,ScrollBarImageColor3=C.muted,ScrollingDirection=Enum.ScrollingDirection.Y})
    page.Visible=#pages==0
    create("UIPadding",page,{PaddingLeft=UDim.new(0,8),PaddingRight=UDim.new(0,8),PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,10)})
    create("UIListLayout",page,{Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder})
    pages[#pages+1]=page
    return page
end
local function addSection(parent,title,description)
    local frame=box(parent,title,origin,UDim2.new(1,-4,0,0),C.card,16)
    frame.AutomaticSize=Enum.AutomaticSize.Y
    border(frame,C.line,.58,1)
    create("UIPadding",frame,{PaddingTop=UDim.new(0,10),PaddingBottom=UDim.new(0,10),PaddingLeft=UDim.new(0,10),PaddingRight=UDim.new(0,10)})
    create("UIListLayout",frame,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
    text(frame,"Title",title,origin,UDim2.new(1,0,0,21),C.white,14,Enum.TextXAlignment.Left,Enum.Font.GothamBold).LayoutOrder=1
    if description and description~="" then
        local desc=text(frame,"Description",description,origin,UDim2.new(1,0,0,17),C.muted,10,Enum.TextXAlignment.Left)
        desc.TextWrapped=true;desc.LayoutOrder=2
    end
    return frame
end
local function addInfo(parent,value)
    local label=text(parent,"Info",value,origin,UDim2.new(1,0,0,32),rgb(184,184,196),10,Enum.TextXAlignment.Left)
    label.BackgroundColor3=C.track;label.BackgroundTransparency=0;label.TextWrapped=true;label.LayoutOrder=50
    round(label,10);create("UIPadding",label,{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,7)})
    return label
end
local function addActionRow(parent,items)
    local row=box(parent,"Actions",origin,UDim2.new(1,0,0,35),nil,nil,2)
    row.LayoutOrder=80
    local count=#items;local gap=6
    for index,item in ipairs(items) do
        local action=button(row,"Action"..index,UDim2.new((index-1)/count,(index-1)*gap/count,0,0),UDim2.new(1/count,-gap*(count-1)/count,1,0),item[1],C.white,10)
        action.BackgroundColor3=item[3] or C.pill;action.BackgroundTransparency=0
        round(action,10)
        local callback=type(item[2])=="function" and item[2] or function()
            setStatus("Action unavailable")
        end
        watch(action.Activated,callback)
    end
    return row
end

redraw=function()
    for key,control in pairs(controls) do
        if control.Kind=="Toggle" and control.Button and control.Button.Parent then
            local on=cfg[key]==true
            control.Button.Text=on and "ON" or "OFF"
            control.Button.BackgroundColor3=on and C.green or C.pill
            control.Button.TextColor3=on and C.black or C.white
        elseif control.Kind=="Cycle" and control.Button and control.Button.Parent then
            local value=cfg[key]
            local shown=control.Formatter and control.Formatter(value) or tostring(value)
            control.Button.Text=control.Prefix..shown
        elseif control.Kind=="Stepper" and control.ValueLabel and control.ValueLabel.Parent then
            control.ValueLabel.Text=tostring(cfg[key])
        end
    end
end

local function addToggle(parent,key,label,description)
    local row=box(parent,key,origin,UDim2.new(1,0,0,48),C.track,10);row.LayoutOrder=10
    local title=text(row,"Label",label,px(10,4),UDim2.new(1,-105,0,19),C.white,12,Enum.TextXAlignment.Left,Enum.Font.GothamMedium)
    local desc=text(row,"Description",description,px(10,25),UDim2.new(1,-105,0,16),C.muted,9,Enum.TextXAlignment.Left)
    desc.TextTruncate=Enum.TextTruncate.AtEnd
    local toggle=button(row,"Toggle",UDim2.new(1,-70,.5,-14),px(58,28),"OFF",C.white,10)
    toggle.BackgroundColor3=C.pill;toggle.BackgroundTransparency=0;round(toggle,9)
    controls[key]={Kind="Toggle",Button=toggle}
    watch(toggle.Activated,function()
        local value=not cfg[key]
        if value and key=="AutoEventHop" and cfg.EventTarget=="Any Event" then
            setStatus("Select an event before enabling Auto Event Hop")
            return
        end
        if value and (key=="Yama" or key=="Tushita" or key=="Lever") then
            for _,other in ipairs({"Yama","Tushita","Lever"}) do if other~=key then stopWorker(other) end end
        end
        cfg[key]=value
        if key=="AutoEventHop" then
            if value then startHopMonitor() else stopHopMonitor() end
        end
        if key=="Yama" or key=="Tushita" or key=="Lever" then
            if value then startWorker(key) else stopWorker(key) end
        end
        if key=="Yama" or key=="Tushita" or key=="Lever" then
            if jobStatusLabel and jobStatusLabel.Parent then
                jobStatusLabel.Text=value and ("Job: "..label.." starting") or "Job: idle"
            end
        end
        setStatus(label..(value and " enabled" or " disabled"))
        if key=="AvoidVisited" then invalidateServerList() end
        redraw()
    end)
end
local function addCycle(parent,key,label,values,formatter)
    local row=box(parent,key,origin,UDim2.new(1,0,0,42),C.track,10);row.LayoutOrder=20
    text(row,"Label",label,px(10,0),UDim2.new(.43,0,1,0),C.white,11,Enum.TextXAlignment.Left,Enum.Font.GothamMedium)
    local cycle=button(row,"Cycle",UDim2.new(.45,0,0,6),UDim2.new(.55,-10,0,30),"",C.cream,10)
    cycle.BackgroundColor3=C.pill;cycle.BackgroundTransparency=0;cycle.TextTruncate=Enum.TextTruncate.AtEnd;round(cycle,9)
    controls[key]={Kind="Cycle",Button=cycle,Prefix=label..": ",Values=values,Formatter=formatter}
    local function setValue(value)
        cfg[key]=value
        if key=="EventTarget" then
            hopState.CurrentTarget=value
            if eventByLabel[value] then
                activeEventTab=value;cfg.HopSource="Quantum Events"
                if renderEventTabs then renderEventTabs() end
            end
        end
        invalidateServerList();setStatus(label..": "..tostring(formatter and formatter(value) or value));redraw()
    end
    watch(cycle.Activated,function()
        local index=1
        for i,value in ipairs(values) do if tostring(value)==tostring(cfg[key]) then index=i;break end end
        index=index%#values+1;setValue(values[index])
    end)
end
local function addStepper(parent,key,label,minValue,maxValue,step)
    local row=box(parent,key,origin,UDim2.new(1,0,0,42),C.track,10);row.LayoutOrder=21
    text(row,"Label",label,px(10,0),UDim2.new(.45,0,1,0),C.white,11,Enum.TextXAlignment.Left,Enum.Font.GothamMedium)
    local minus=button(row,"Minus",UDim2.new(.49,0,0,6),px(30,30),"−",C.white,16);minus.BackgroundColor3=C.pill;minus.BackgroundTransparency=0;round(minus,9)
    local valueLabel=text(row,"Value",tostring(cfg[key]),UDim2.new(.49,36,0,0),UDim2.new(.22,0,1,0),C.cream,11,Enum.TextXAlignment.Center,Enum.Font.GothamBold)
    local plus=button(row,"Plus",UDim2.new(1,-40,0,6),px(30,30),"+",C.white,16);plus.BackgroundColor3=C.pill;plus.BackgroundTransparency=0;round(plus,9)
    controls[key]={Kind="Stepper",ValueLabel=valueLabel}
    local function change(amount)
        cfg[key]=math.clamp((tonumber(cfg[key]) or minValue)+amount,minValue,maxValue)
        if key=="MinPlayers" then cfg.MaxPlayers=math.max(cfg.MaxPlayers,cfg.MinPlayers) end
        if key=="MaxPlayers" then cfg.MinPlayers=math.min(cfg.MinPlayers,cfg.MaxPlayers) end
        invalidateServerList();setStatus(label..": "..tostring(cfg[key]));redraw()
    end
    watch(minus.Activated,function() change(-step) end);watch(plus.Activated,function() change(step) end)
end

local serverPage=makePage("Server")
local eventsPage=makePage("Events")
local jobsPage=makePage("Jobs")
local settingsPage=makePage("Settings")

local statusSection=addSection(serverPage,"Current server","Live status and the current JobId.")
statusLabel=text(statusSection,"Status","Status: Ready",origin,UDim2.new(1,0,0,31),C.white,12,Enum.TextXAlignment.Left,Enum.Font.GothamMedium)
statusLabel.BackgroundColor3=C.track;statusLabel.BackgroundTransparency=0;statusLabel.LayoutOrder=3;round(statusLabel,10);create("UIPadding",statusLabel,{PaddingLeft=UDim.new(0,12)})
currentServerLabel=text(statusSection,"Current","Server: loading...",origin,UDim2.new(1,0,0,18),C.muted,10,Enum.TextXAlignment.Left);currentServerLabel.LayoutOrder=4

local actionSection=addSection(serverPage,"Hop controls","Reset for new servers, hop selected/random, rejoin or clear visited history.")
addActionRow(actionSection,{{"SERVER NEW",resetNewServers,C.blue},{"REFRESH",manualRefresh,C.teal},{"SELECTED",manualHopSelected,C.purple}})
addActionRow(actionSection,{{"RANDOM",manualRandomHop,rgb(117,73,130)},{"EVENT HOP",manualEventHop,C.teal},{"REJOIN",rejoinCurrent,rgb(92,87,106)}})
addActionRow(actionSection,{{"CLEAR",function()
    genv.__ADZ_HOP_VISITED={};table.clear(feedCache);invalidateServerList();setStatus("Visited history and server cache cleared")
end,rgb(111,76,83)},{"COPY ID",function()
    local setter=genv.setclipboard or setclipboard
    if type(setter)=="function" then pcall(setter,game.JobId);setStatus("Current JobId copied") else setStatus("Clipboard unavailable") end
end,C.blue},{"COPY LIST",function()
    local setter=genv.setclipboard or setclipboard
    if type(setter)=="function" then
        local lines={};for _,server in ipairs(hopState.Servers or {}) do lines[#lines+1]=server.Id end
        pcall(setter,table.concat(lines,"\n"));setStatus(#lines.." JobId(s) copied")
    else setStatus("Clipboard unavailable") end
end,C.blue}})

local listSection=addSection(serverPage,"Server browser","Click a server row to join it immediately.")
serverListStatus=text(listSection,"List status","No list loaded",origin,UDim2.new(1,0,0,18),C.muted,10,Enum.TextXAlignment.Left);serverListStatus.LayoutOrder=3
serverListFrame=create("ScrollingFrame",listSection,{Name="Servers",BackgroundColor3=rgb(18,18,22),BorderSizePixel=0,Size=UDim2.new(1,0,0,170),CanvasSize=UDim2.new(0,0,0,0),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=4,ScrollBarImageColor3=C.muted,LayoutOrder=4})
round(serverListFrame,10);create("UIPadding",serverListFrame,{PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5),PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5)});create("UIListLayout",serverListFrame,{Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
renderServerList=function()
    if not serverListFrame or not serverListFrame.Parent then return end
    for _,child in ipairs(serverListFrame:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
    local list=hopState.Servers or {}
    if serverListStatus and serverListStatus.Parent then serverListStatus.Text=(#list>0 and (#list.." server(s) • ") or "No server • ")..(hopState.LastError or "ready") end
    for index,server in ipairs(list) do
        if index>40 then break end
        local selected=hopState.Selected and hopState.Selected.Id==server.Id
        local detail=server.Event and (" • "..server.Event.." "..formatAge(server.Age)) or " • public"
        local label=string.format("%02d  %d/%d  %s%s",index,server.Players,server.MaxPlayers,selected and "✓ " or "",detail)
        local row=button(serverListFrame,"Server"..index,origin,UDim2.new(1,-10,0,29),label,selected and C.accent or C.white,10)
        row.BackgroundColor3=selected and rgb(49,49,56) or rgb(28,28,34);row.BackgroundTransparency=0;row.TextXAlignment=Enum.TextXAlignment.Left;row.LayoutOrder=index;round(row,8);create("UIPadding",row,{PaddingLeft=UDim.new(0,9),PaddingRight=UDim.new(0,5)})
        watch(row.Activated,function()
            hopState.Selected=server;setStatus("Joining "..server.Players.." players"..(server.Event and (" • "..server.Event) or ""));renderServerList();task.spawn(function() teleportToServer(server,"clicked server",true) end)
        end)
    end
end

local eventSection=addSection(eventsPage,"Event targets","All 13 QuantumOnyx tabs. Select one to refresh its newest servers.")
eventTabBar=create("ScrollingFrame",eventSection,{Name="EventTabs",BackgroundColor3=C.track,BorderSizePixel=0,Size=UDim2.new(1,0,0,84),CanvasSize=UDim2.fromOffset(0,0),AutomaticCanvasSize=Enum.AutomaticSize.X,ScrollingDirection=Enum.ScrollingDirection.X,ScrollBarThickness=3,ScrollBarImageColor3=C.muted,LayoutOrder=3})
round(eventTabBar,10);create("UIPadding",eventTabBar,{PaddingLeft=UDim.new(0,5),PaddingRight=UDim.new(0,5),PaddingTop=UDim.new(0,5),PaddingBottom=UDim.new(0,5)});create("UIListLayout",eventTabBar,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,5),SortOrder=Enum.SortOrder.LayoutOrder})
renderEventTabs=function()
    if not eventTabBar or not eventTabBar.Parent then return end
    for _,child in ipairs(eventTabBar:GetChildren()) do if child:IsA("TextButton") then child:Destroy() end end
    table.clear(eventTabButtons)
    for index,definition in ipairs(EVENT_DEFS) do
        local selected=activeEventTab==definition.Label
        local width=math.max(82,#definition.Label*5+22)
        local tab=button(eventTabBar,"Event"..index,origin,UDim2.fromOffset(width,27),definition.Label,selected and C.accent or C.white,9)
        tab.BackgroundColor3=selected and rgb(65,57,52) or rgb(45,45,54);tab.BackgroundTransparency=0;tab.LayoutOrder=index;round(tab,8)
        eventTabButtons[definition.Label]=tab;watch(tab.Activated,function() chooseEventTab(definition.Label,true) end)
    end
end
local feedSection=addSection(eventsPage,"QuantumOnyx feed","Checks the 13 endpoints and rejects stale or full entries before joining.")
local feedInfo=addInfo(feedSection,"Feed check: not run")
addActionRow(feedSection,{{"CHECK ALL",function()
    task.spawn(function()
        setStatus("Checking QuantumOnyx feeds");local parts={};table.clear(feedCache)
        for _,definition in ipairs(EVENT_DEFS) do local list,err=fetchQuantum(definition,false);parts[#parts+1]=definition.Label.." "..#list;if err and err~="No fresh server in feed" then parts[#parts]=parts[#parts].." !" end end
        feedInfo.Text=table.concat(parts,"  •  ");setStatus("Feed check complete • "..#EVENT_DEFS.." endpoints")
    end)
end,C.teal},{"CHECK SELECTED",function()
    local definition=eventByLabel[activeEventTab]
    if not definition then setStatus("Select an event first");return end
    task.spawn(function()
        setStatus("Checking "..definition.Label)
        feedCache[definition.Key]=nil
        local list,err=fetchQuantum(definition,false)
        feedInfo.Text=definition.Label..": "..#list.." server(s)"..(err and (" • "..err) or "")
        setStatus(definition.Label.." check complete")
    end)
end,C.blue},{"HOP EVENT",manualEventHop,C.purple}})
addInfo(feedSection,"After selecting an event, open Server to view its list. Clicking a row joins it automatically.")

local jobs=addSection(jobsPage,"Automation jobs","Yama, Tushita and Temple helpers remain independent from hopping.")
jobStatusLabel=addInfo(jobs,"Job: idle")
jobStatusLabel.LayoutOrder=5
addToggle(jobs,"Yama","Auto Get Yama","Elite Hunters 0/30, then pull Sealed Katana")
addToggle(jobs,"Tushita","Auto Get Tushita","Holy Torch, five torches and Longma")
addToggle(jobs,"Lever","Auto Pull Lever [V4]","Temple of Time lever when the door is ready")
addToggle(jobs,"AutoHop","Auto Hop when waiting","Hop when the selected job cannot find its target")
addToggle(jobs,"AutoEventHop","Auto Hop to event feed","Poll one QuantumOnyx event and hop to its newest server")
addActionRow(jobs,{{"STOP ALL JOBS",stopAllAutomation,C.red},{"REFRESH SERVER",manualRefresh,C.blue}})

local sourceSection=addSection(settingsPage,"Hop source and filters","Tap a value to cycle it. Public servers use pagination; event servers use age and player filters.")
sourceControl=addCycle(sourceSection,"HopSource","Source",{"Auto","Public Servers","Quantum Events"})
eventControl=addCycle(sourceSection,"EventTarget","Target",(function() local values={"Any Event"};for _,definition in ipairs(EVENT_DEFS) do values[#values+1]=definition.Label end;return values end)())
sortControl=addCycle(sourceSection,"SortMode","Sort",{"Lowest Players","Newest Event","Random"})
addCycle(sourceSection,"FeedMaxAge","Feed age",{60,300,600,900,1800},function(value) return formatAge(value) end)
addCycle(sourceSection,"AutoInterval","Auto interval",{15,30,60,120},function(value) return tostring(value).."s" end)
addCycle(sourceSection,"RefreshPages","Public pages",{1,3,5,10},function(value) return tostring(value).." page(s)" end)
addToggle(sourceSection,"AvoidVisited","Avoid visited servers","Keep a short JobId history and skip those servers")
addStepper(sourceSection,"MinPlayers","Minimum players",0,11,1);addStepper(sourceSection,"MaxPlayers","Maximum players",1,12,1)
local sessionSection=addSection(settingsPage,"Session and cleanup","Utilities for the current Roblox server.")
addInfo(sessionSection,"JobId: "..string.sub(tostring(game.JobId),1,18).."...")
addActionRow(sessionSection,{{"COPY JOB ID",function() local setter=genv.setclipboard or setclipboard;if type(setter)=="function" then pcall(setter,game.JobId);setStatus("JobId copied") else setStatus("Clipboard unavailable") end end,C.blue},{"COPY LIST",function() local setter=genv.setclipboard or setclipboard;if type(setter)=="function" then local lines={};for _,server in ipairs(hopState.Servers or {}) do lines[#lines+1]=server.Id end;pcall(setter,table.concat(lines,"\n"));setStatus(#lines.." JobId(s) copied") else setStatus("Clipboard unavailable") end end,C.blue}})
addActionRow(sessionSection,{{"RESET FILTERS",resetHopFilters,C.purple},{"DESTROY HUB",function() if type(genv.__ADZ_HOP_DESTROY)=="function" then genv.__ADZ_HOP_DESTROY() end end,C.red}})

local bar=box(root,"Bottom tabs",UDim2.new(.5,0,1,-16),px(480,58),C.card,20);bar.AnchorPoint=Vector2.new(.5,1);border(bar,C.line,.55,1)
local rail=box(bar,"Tab rail",px(5,5),UDim2.new(1,-10,1,-10));local titles={"Server","Events","Jobs","Settings"};local slot=rel(1/#titles,1);local indicator=box(rail,"Indicator",origin,slot);local lens=box(indicator,"Lens",middle,full,C.pill,17);lens.AnchorPoint=center;lens.BackgroundTransparency=.08;local lensBorder=border(lens,C.cream,.62,1.2)
local function stretchLens(held)
    local wide=held and not prefs.reduced
    animate(lens,motion(.23,Enum.EasingStyle.Back),{Size=wide and UDim2.new(1,10,1,6) or full,BackgroundTransparency=wide and .19 or .08})
    animate(lensBorder,quick,{Transparency=wide and .18 or .62})
end
local tabs,tabLabels,icons,tabScales={}, {}, {}, {}
local function tabIcon(parent,index)
    local icon=box(parent,"Icon",UDim2.new(.5,-9,0,3),px(18,18));local parts={}
    local function line(x,y,w,h,angle)
        local part=box(icon,"Icon stroke",px(x,y),px(w,h),C.muted,2);part.AnchorPoint=center;part.Rotation=angle or 0;parts[#parts+1]=part
    end
    if index==1 then for y=3,15,6 do line(2,y,3,3);line(12,y,12,2) end
    elseif index==2 then for x=4,14,10 do line(x,4,7,7);line(x,14,7,7) end
    elseif index==3 then line(5,6,10,2,42);line(5,12,10,2,-42);line(14,15,8,2)
    else for i=1,3 do local y=6*i-3;line(9,y,18,2);line(i==2 and 13 or 5,y,5,5) end end
    return parts
end
local function tabPosition(index) return rel((index-1)/#titles,0) end
local function tintTab(index,preview)
    local color=index==(preview or current) and C.accent or C.muted
    tabs[index].TextColor3=color;tabLabels[index].TextColor3=color
    for _,part in ipairs(icons[index]) do part.BackgroundColor3=color end
end
for index,title in ipairs(titles) do
    local tab=button(rail,"Tab"..index,tabPosition(index),slot,"",C.muted,12);tabs[index]=tab
    tabLabels[index]=text(tab,"Label",title,px(0,24),UDim2.new(1,0,0,18),C.muted,12,nil,Enum.Font.GothamBold)
    icons[index]=tabIcon(tab,index);tabScales[index]=create("UIScale",tab,{Scale=1});tintTab(index)
    watch(tab.MouseEnter,function() animate(tabScales[index],quick,{Scale=1.06}) end)
    watch(tab.MouseLeave,function() animate(tabScales[index],quick,{Scale=1}) end)
    watch(tab.InputBegan,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then stretchLens(true) end end)
    watch(tab.InputEnded,function(input) if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then stretchLens(false) end end)
    watch(tab.Activated,function() Hub.SelectTab(index) end)
end
local function setPage(index)
    if dead or not pages[index] or index==current then return end
    local previous=current
    local oldPage=pages[previous]
    local newPage=pages[index]
    current=index
    newPage.Visible=true
    newPage.Position=px(index>previous and 18 or -18,0)
    animate(oldPage,slide,{Position=px(index>previous and -18 or 18,0)},function() oldPage.Visible=false;oldPage.Position=origin end)
    animate(newPage,slide,{Position=origin})
    for i=1,#pages do tintTab(i) end
    animate(indicator,slide,{Position=tabPosition(index)})
    stretchLens(false)
end
function Hub.SelectTab(index) setPage(index) end

-- Match the reference UI's horizontal page movement: drag left/right on a
-- page to preview the neighbour, then commit only after a meaningful swipe.
local swipe
local mouseInput=Enum.UserInputType.MouseButton1
local touchInput=Enum.UserInputType.Touch
local function ownsSwipeInput(input,session)
    return input==session.input or (session.input.UserInputType==mouseInput and input.UserInputType==Enum.UserInputType.MouseMovement)
end
cancelSwipe=function()
    local session=swipe
    swipe=nil
    if not session or dead then return end
    if session.next and pages[session.next] then pages[session.next].Visible=false;pages[session.next].Position=origin end
    if pages[current] then pages[current].Position=origin end
    cancel(indicator);indicator.Position=tabPosition(current);stretchLens(false)
end
local function beginSwipe(input)
    if dead or drag or modal or state~="open" or swipe then return end
    if input.UserInputType~=mouseInput and input.UserInputType~=touchInput then return end
    swipe={input=input,x0=input.Position.X,y0=input.Position.Y,locked=false,shown=0,next=nil}
end
local function followSwipe(input)
    local session=swipe
    if not session or dead or not ownsSwipeInput(input,session) then return end
    local dx=input.Position.X-session.x0
    local dy=input.Position.Y-session.y0
    if not session.locked then
        if math.abs(dx)<10 and math.abs(dy)<10 then return end
        if math.abs(dx)<=math.abs(dy)*1.2 then swipe=nil;return end
        session.locked=true;stretchLens(true)
    end
    local nextIndex=dx<0 and current+1 or current-1
    if not pages[nextIndex] then
        pages[current].Position=px(math.clamp(dx*.25,-36,36),0)
        return
    end
    local width=math.max(1,view.AbsoluteSize.X)
    local shown=math.clamp(dx,-width,width)
    local progress=math.clamp(math.abs(shown)/width,0,1)
    session.next=nextIndex;session.shown=shown
    pages[current].Position=px(shown,0)
    pages[nextIndex].Visible=true
    pages[nextIndex].Position=px(shown+(dx<0 and width or -width),0)
    indicator.Position=rel((current-1+progress*(nextIndex-current))/#titles,0)
end
local function finishSwipe(aborted)
    local session=swipe
    swipe=nil
    if not session or dead or not session.locked then return end
    stretchLens(false)
    local width=math.max(1,view.AbsoluteSize.X)
    local nextIndex=session.next
    if nextIndex and not aborted and math.abs(session.shown)>width*.28 then
        setPage(nextIndex)
    else
        local oldPage=pages[current]
        animate(oldPage,slide,{Position=origin})
        if nextIndex and pages[nextIndex] then
            local neighbour=pages[nextIndex]
            animate(neighbour,slide,{Position=px(session.shown<0 and width or -width,0)},function() neighbour.Visible=false;neighbour.Position=origin end)
        end
        animate(indicator,slide,{Position=tabPosition(current)})
    end
end
watch(view.InputBegan,beginSwipe)
for _,page in ipairs(pages) do watch(page.InputBegan,beginSwipe) end
watch(UIS.InputChanged,followSwipe)
watch(UIS.InputEnded,function(input)
    if swipe and (input==swipe.input or (swipe.input.UserInputType==mouseInput and input.UserInputType==mouseInput)) then
        finishSwipe(input.UserInputState==Enum.UserInputState.Cancel)
    end
end)

local function constrainWindow(x,y)
    local size=screen.AbsoluteSize
    local sx=math.clamp(x,(640*stageScale.Scale/2+8)/math.max(size.X,1),1-(640*stageScale.Scale/2+8)/math.max(size.X,1))
    local sy=math.clamp(y,(560*stageScale.Scale/2+8)/math.max(size.Y,1),1-(560*stageScale.Scale/2+8)/math.max(size.Y,1))
    windowPosition=rel(sx,sy)
    if state=="open" then stage.Position=windowPosition end
end
local grip=button(header,"Drag window",origin,UDim2.new(1,-76,1,0),"",C.white,1)
grip.Selectable=false
watch(grip.InputBegan,function(input)
    if dead or modal or state~="open" then return end
    if input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch then
        drag={input=input,x=input.Position.X,y=input.Position.Y,sx=windowPosition.X.Scale,sy=windowPosition.Y.Scale}
    end
end)
watch(UIS.InputChanged,function(input)
    if not drag or dead then return end
    if input==drag.input or input.UserInputType==Enum.UserInputType.MouseMovement then
        local size=screen.AbsoluteSize
        constrainWindow(drag.sx+(input.Position.X-drag.x)/math.max(size.X,1),drag.sy+(input.Position.Y-drag.y)/math.max(size.Y,1))
    end
end)
watch(UIS.InputEnded,function(input) if drag and (input==drag.input or input.UserInputType==Enum.UserInputType.MouseButton1 or input.UserInputType==Enum.UserInputType.Touch) then drag=nil end end)

local function stopMotion(fade)
    if stopIntro then stopIntro() end
    for object in pairs(running) do cancel(object) end
    cancelSwipe();rim.Enabled=true
    if fade and root.Visible then
        setBlur(false)
        animate(view,motion(.12),{GroupTransparency=1},function() root.Visible=false end)
    else root.Visible=false end
end
local function reveal()
    state="open";root.Position=px(0,8);root.Visible=true;view.GroupTransparency=1;stage.Position=windowPosition
    main.BackgroundTransparency=prefs.transparency/100;tint.Visible=true;tint.BackgroundTransparency=prefs.transparency/100
    setBlur(true);animate(root,slide,{Position=origin});animate(view,motion(.22),{GroupTransparency=0})
end
local function expand()
    rim.Enabled=true
    animate(corners,motion(.38,Enum.EasingStyle.Quint),{CornerRadius=UDim.new(0,18)})
    animate(main,motion(.38,Enum.EasingStyle.Quint),{Size=full,Position=middle,BackgroundColor3=C.base,BackgroundTransparency=prefs.transparency/100},reveal)
end
local function intro()
    local fx=box(stage,"Intro",origin,full);local clock=create("NumberValue",fx,{Value=0})
    local pieces={}
    for index=1,14 do
        local part=box(fx,"Intro piece",middle,px(4,4),C.black,4);part.AnchorPoint=center;pieces[index]=part
    end
    local function draw(value)
        local angle=value*math.pi*2
        for index,part in ipairs(pieces) do
            local a=angle+(index/#pieces)*math.pi*2
            local radius=22-12*value
            part.Position=UDim2.new(.5,math.cos(a)*radius,.5,math.sin(a)*radius)
            part.Size=px(3+index/3,3+index/3)
        end
    end
    watch(clock.Changed,function() draw(clock.Value) end)
    stopIntro=function() cancel(clock);if fx then fx:Destroy() end;stopIntro=nil end
    animate(main,motion(.35,Enum.EasingStyle.Cubic),{Size=px(38,38)})
    animate(stage,motion(.43,Enum.EasingStyle.Cubic),{Position=middle},function()
        animate(clock,motion(.75,Enum.EasingStyle.Linear),{Value=1},function()
            stopIntro();twin.Visible=false;main.Position=middle;animate(main,motion(.18),{Size=px(210,54)},expand)
        end)
    end)
end
function Hub.Hide()
    if dead or modal or state=="hidden" or state=="hiding" then return end
    state="hiding";stopMotion(true);setBlur(false,true);tint.Visible=false
    animate(stage,motion(.32,Enum.EasingStyle.Cubic,Enum.EasingDirection.InOut),{Position=UDim2.new(.5,0,1,-62)})
    animate(corners,motion(.3),{CornerRadius=UDim.new(.5,0)})
    animate(main,motion(.3),{Size=px(56,56),Position=middle,BackgroundColor3=C.black,BackgroundTransparency=.1},function() state="hidden";dock.Visible=true end)
end
function Hub.Show()
    if dead or (state~="hidden" and state~="hiding") then return end
    dock.Visible=false;state="opening";local rise=motion(.28)
    animate(corners,rise,{CornerRadius=UDim.new(.5,0)});animate(main,rise,{Size=px(76,76),Position=middle});animate(stage,rise,{Position=windowPosition},expand)
end

local exitMask=box(main,"Exit confirmation",origin,full,C.black,18,25);exitMask.Visible=false;exitMask.BackgroundTransparency=.35
local popup=box(exitMask,"Popup",middle,px(320,178),C.card,16,26);popup.AnchorPoint=center;border(popup,C.white,.78,1)
text(popup,"Question","Tắt Andepzai Hop?",px(10,21),px(300,30),C.white,21,nil,Enum.Font.GothamBold)
local hint=text(popup,"Hint","Chạy lại script để mở lại giao diện.",px(16,57),px(288,34),C.muted,14);hint.TextWrapped=true
local no=button(popup,"No",px(16,115),px(136,44),"Không",C.white,16);no.BackgroundColor3=C.line;no.BackgroundTransparency=0;round(no,10)
local yes=button(popup,"Yes",px(168,115),px(136,44),"Tắt",C.white,16);yes.BackgroundColor3=rgb(196,48,59);yes.BackgroundTransparency=0;round(yes,10)
local function closePermanently()
    if dead then return end
    dead=true;alive=false
    releaseFlight()
    for key in pairs(cfg) do cfg[key]=false end
    for key,thread in pairs(workers) do if type(task.cancel)=="function" then pcall(task.cancel,thread) end;workers[key]=nil end
    if hopState.Monitor and type(task.cancel)=="function" then pcall(task.cancel,hopState.Monitor) end;hopState.Monitor=nil
    for _,connection in ipairs(connections) do pcall(connection.Disconnect,connection) end
    table.clear(connections)
    for object in pairs(running) do cancel(object) end
    if sceneBlur then sceneBlur:Destroy() end
    if gui then pcall(gui.Destroy,gui) end
    genv.__ADZ_HOP_DESTROY=nil
end
local function askClose()
    if dead or modal or state~="open" then return end
    modal=true;root.Interactable=false;exitMask.Visible=true;exitMask.BackgroundTransparency=1;popup.Position=UDim2.new(.5,0,.5,14)
    animate(exitMask,quick,{BackgroundTransparency=.38});animate(popup,slide,{Position=middle})
end
watch(no.Activated,function() modal=false;root.Interactable=true;exitMask.Visible=false end)
watch(yes.Activated,closePermanently)
watch(closeButton.Activated,askClose)
watch(hideButton.Activated,Hub.Hide)
watch(dock.Activated,Hub.Show)

local function resize()
    local size=screen.AbsoluteSize
    if size.X<1 or size.Y<1 then return end
    stageScale.Scale=math.clamp(math.min((size.X-20)/640,(size.Y-18)/560),.42,1.12)
    constrainWindow(windowPosition.X.Scale,windowPosition.Y.Scale)
end
watch(screen:GetPropertyChangedSignal("AbsoluteSize"),resize)
resize()

local function destroy()
    if dead then return end
    closePermanently()
    if genv.__ADZ_HOP_DESTROY==destroy then genv.__ADZ_HOP_DESTROY=nil end
end
genv.__ADZ_HOP_DESTROY=destroy
genv.__ADZ_HOP_CONFIG=cfg
pcall(redraw)
pcall(renderEventTabs)
pcall(renderServerList)
pcall(updateCurrentServer)
if cfg.AutoEventHop then pcall(startHopMonitor) end
task.spawn(function() while aliveNow() do updateCurrentServer();task.wait(2) end end)
windowPosition=UDim2.fromScale(.5,.5)
local introOk=pcall(intro)
if not introOk and not dead then
    for object in pairs(running) do cancel(object) end
    state="open"
    dock.Visible=false
    stage.Position=windowPosition
    main.Position=middle
    main.Size=full
    main.BackgroundTransparency=prefs.transparency/100
    tint.Visible=true
    tint.BackgroundTransparency=prefs.transparency/100
    root.Position=origin
    root.Visible=true
    view.GroupTransparency=0
    rim.Enabled=true
    setStatus("Ready • animation fallback")
end
end

