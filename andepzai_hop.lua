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
local RS=game:GetService("ReplicatedStorage")
local WS=game:GetService("Workspace")
local HttpService=game:GetService("HttpService")
local TeleportService=game:GetService("TeleportService")
local TweenService=game:GetService("TweenService")
local UIS=game:GetService("UserInputService")
local StarterGui=game:GetService("StarterGui")

local alive=true
local cfg={Yama=false,Tushita=false,Lever=false,AutoHop=false}
local workers={}
local controls={}
local lastHopAt=-math.huge
local lastStatusAt=0
local statusText="Ready"
local statusLabel
local hopping=false

local firePrompt=(type(fireproximityprompt)=="function" and fireproximityprompt) or genv.fireproximityprompt
local fireClick=(type(fireclickdetector)=="function" and fireclickdetector) or genv.fireclickdetector
local fireTouch=(type(firetouchinterest)=="function" and firetouchinterest) or genv.firetouchinterest
local requestFn=genv.request or genv.http_request or genv.httpRequest
if type(requestFn)~="function" and type(syn)=="table" and type(syn.request)=="function" then
    requestFn=syn.request
end

local function aliveNow()
    return alive and LP and LP.Parent ~= nil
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

local function moveTo(position, label)
    if not aliveNow() or typeof(position)~="Vector3" then return false end
    local _,_,root=body()
    if not root then return false end
    local distance=(root.Position-position).Magnitude
    if distance<=9 then return true end
    if label then statusText="Moving to "..label end
    local duration=math.clamp(distance/260,.15,3.5)
    local ok,tween=pcall(function()
        return TweenService:Create(root,TweenInfo.new(duration,Enum.EasingStyle.Linear),{CFrame=CFrame.new(position)})
    end)
    if ok and tween then
        tween:Play()
        local started=os.clock()
        while aliveNow() and root.Parent and os.clock()-started<duration+.8 do
            if (root.Position-position).Magnitude<=10 then break end
            task.wait(.08)
        end
        pcall(tween.Cancel,tween)
    else
        pcall(function() root.CFrame=CFrame.new(position) end)
    end
    return aliveNow()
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
    local _,_,root=body()
    if not root then return false end
    pcall(function()
        root.CFrame=CFrame.new(targetRoot.Position+Vector3.new(0,0,8),targetRoot.Position)
        root.AssemblyLinearVelocity=Vector3.zero
    end)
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
    if type(requestFn)=="function" then
        local ok,response=pcall(requestFn,{Url=url,Method="GET"})
        if ok and type(response)=="table" then
            local status=tonumber(response.StatusCode or response.Status or 200) or 200
            if status>=200 and status<300 then return true,tostring(response.Body or response.body or "") end
        end
    end
    if type(game.HttpGet)=="function" then
        local ok,result=pcall(function() return game:HttpGet(url) end)
        if ok and type(result)=="string" then return true,result end
    end
    return false,"HTTP unavailable"
end

local function serverHop(reason,force)
    if hopping then return false end
    if not force and not cfg.AutoHop then return false end
    if os.clock()-lastHopAt<15 then return false end
    lastHopAt=os.clock()
    hopping=true
    statusText="Finding a new server"..(reason and (" • "..reason) or "")
    local url="https://games.roblox.com/v1/games/"..tostring(game.PlaceId).."/servers/Public?sortOrder=Asc&excludeFullGames=true&limit=100"
    local ok,raw=httpGet(url)
    if not ok then hopping=false;statusText="Server list unavailable";return false end
    local decoded,parsed=pcall(function() return HttpService:JSONDecode(raw) end)
    if not decoded or type(parsed)~="table" or type(parsed.data)~="table" then
        hopping=false;statusText="Invalid server list";return false
    end
    local visited=genv.__ADZ_HOP_VISITED
    if type(visited)~="table" then visited={};genv.__ADZ_HOP_VISITED=visited end
    local seen={}
    for _,id in ipairs(visited) do seen[id]=true end
    local candidates={}
    for _,server in ipairs(parsed.data) do
        local id=server.id
        local playing=tonumber(server.playing) or 0
        local maximum=tonumber(server.maxPlayers) or 12
        if type(id)=="string" and id~=game.JobId and playing<maximum and not seen[id] then
            candidates[#candidates+1]={Id=id,Players=playing}
        end
    end
    table.sort(candidates,function(a,b) return a.Players<b.Players end)
    local target=candidates[1]
    if not target then
        table.clear(seen)
        for _,server in ipairs(parsed.data) do
            local id=server.id
            local playing=tonumber(server.playing) or 0
            local maximum=tonumber(server.maxPlayers) or 12
            if type(id)=="string" and id~=game.JobId and playing<maximum then
                target={Id=id,Players=playing};break
            end
        end
    end
    if not target then hopping=false;statusText="No available server";return false end
    table.insert(visited,game.JobId)
    while #visited>12 do table.remove(visited,1) end
    statusText="Teleporting to "..tostring(target.Players).." players"
    local tpOk=pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId,target.Id,LP) end)
    hopping=false
    return tpOk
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
        end
        workers[key]=nil
    end)
end

local function stopWorker(key)
    cfg[key]=false
    local thread=workers[key]
    if thread and type(task.cancel)=="function" then pcall(task.cancel,thread) end
    workers[key]=nil
end

-- Minimal custom UI: no external UI library is required.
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

