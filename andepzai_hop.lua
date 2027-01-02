-- Andepzai Hop | QuantumOnyx + RealKid | mobile UI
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
-- RealKid query names copied from the supplied 09_RealKidHop.lua artifact.
-- The endpoint returns an encrypted REALKID_ token, not a Roblox JobId.
-- The resolver is intentionally not guessed: the supplied artifact's decryptor is
-- obfuscated/incomplete, so a valid UUID must come from a verified resolver.
local realKidTargets={
 ripindra={"Rip_Indra","rip_indra","rip_indra True Form"},
 doughking={"Dough King"},
 elites={"Diablo","Deandre","Urban"},
 fullmoon={"Full Moon 5/5"},
 nearfullmoon={"Near Full Moon"},
 mirage={"Mirage Island","MysticIsland"},
 kitsune={"Kitsune Island","KitsuneIsland"},
 prehistoric={"Prehistoric Island","PrehistoricIsland"},
 factory={"Core","Factory Core"},
 fourhours={"Server 4 Hours"},
 pirate={"Pirate Raid"},
 legendarysword={"Shizu","Oroshi","Saishi"},
 fruit={"AllFruits"},
}

-- Provenance: values below are copied from this repository's main file and the supplied
-- RealKid/Teddy references. They are kept here so a changed place or endpoint is visible.
local GAME_CONFIG={
 placeIds={
  Sea2={4442272183,79091703265657},
  Sea3={7449423635,100117331123089},
 },
 endpoints={
  Quantum="https://api.quantumonyx.cc/api/logs/",
  RealKid="https://realkidapi.online/api.php",
  Roblox="https://games.roblox.com/v1/games/",
 },
 -- Teddy/RealKid use Roblox's in-game server browser remote for UUID joins.
 serverBrowser={
  RemoteName="__ServerBrowser",
  MaxPublicPages=6,
  MaxRows=2000,
  PageDelay=.35,
  RetryMax=3,
 },
 realKid={
  TokenPrefix="REALKID_",
  TokenLength=94,
  ResolverGlobal="RealKidDecryptHopToken",
 },
 -- QuantumOnyx codec constants copied from the public QuantumOnyx hop implementation:
 -- https://github.com/susbleguys-hue/trb-scripts/blob/main/bloxfruits/quantumonyx.lua
 codecs={
  QuantumAlphabet="kQ9mZ2xW7nR4vB1jY6tF3hD8pL5cG0sA",
  QuantumKey="QnTmOnyX",
 },
 scriptUrl="https://raw.githubusercontent.com/vanan2005/hop/main/andepzai_hop.lua",
 locations={
  Arowe=Vector3.new(-1988.877,124.841,-70.867),
  Alchemist=Vector3.new(-2774.856,71.664,-3568.65),
 },
}

local function isPlaceIn(list,id)
 for _,known in ipairs(list) do
  if known==id then return true end
 end
 return false
end

local function currentSea()
 local id=game.PlaceId
 if isPlaceIn(GAME_CONFIG.placeIds.Sea2,id) then return "Sea2" end
 if isPlaceIn(GAME_CONFIG.placeIds.Sea3,id) then return "Sea3" end
 return "Unknown"
end

local function configuredScriptUrl()
 local env=type(getgenv)=="function" and getgenv() or nil
 if type(env)=="table" and type(env.ADZHopScriptUrl)=="string" and #env.ADZHopScriptUrl>0 then
  return env.ADZHopScriptUrl
 end
 return GAME_CONFIG.scriptUrl
end
local function valid(id)
 if type(id)~="string" or #id~=36 then return false end
 local a,b,c,d,e=id:match("^(%x+)%-(%x+)%-(%x+)%-(%x+)%-(%x+)$")
 return a~=nil and #a==8 and #b==4 and #c==4 and #d==4 and #e==12
end
local function directId(record)
 for _,key in ipairs({"jobId","JobId","jobID","job_id","uuid","UUID","serverId","ServerId","id","Id"}) do
  local value=record[key]
  if valid(value) then return value:lower() end
 end
end
local function validRealKidToken(id)
 return type(id)=="string" and #id==GAME_CONFIG.realKid.TokenLength and id:match("^REALKID_[A-Za-z0-9_-]+$")~=nil
end
local function quantumDecode(value)
 if type(value)~="string" or #value==0 then return end
 local stripped=value:gsub("^%.",""):gsub("%.$","")
 local kept={}
 local count=0
 for i=1,#stripped do
  count=count+1
  if count%5~=0 then kept[#kept+1]=stripped:sub(i,i) end
 end
 local filtered=table.concat(kept)
 if #filtered<2 or #filtered%2~=0 then return end
 local alphabet=GAME_CONFIG.codecs.QuantumAlphabet
 local key=GAME_CONFIG.codecs.QuantumKey
 local output={}
 local pair=1
 for i=1,#filtered,2 do
  local left=alphabet:find(filtered:sub(i,i),1,true)
  local right=alphabet:find(filtered:sub(i+1,i+1),1,true)
  if not left or not right then return end
  local function decodePart(value,offset)
   return (value-1-key:byte((offset-1)%#key+1)-offset)%32
  end
  local low=decodePart(left,pair)
  local high=decodePart(right,pair+100)
  output[#output+1]=string.char(low+high*32)
  pair=pair+1
 end
 return table.concat(output)
end
local function validQuantumToken(id)
 return type(id)=="string" and #id>=16 and id:match("^QO40[A-Za-z0-9_.-]+$")~=nil
end
local function stamp(v)
 local t=tonumber(v)
 if t then return t>1e11 and t/1000 or t end
 if type(v)=="string" then
  local ok,d=pcall(function() return DateTime.fromIsoDate(v).UnixTimestamp end)
  if ok then return d end
 end
end
local function normalize(e,place,current,now,source)
 if type(e)~="table" then return end
 local raw=directId(e) or e.jobId or e.JobId or e.jobID or e.job_id or e.uuid or e.UUID or e.id or e.Id or e.serverId or e.ServerId
 if raw==nil then return end
 local id=tostring(raw)
 local realKidToken=source=="RK" and validRealKidToken(id)
 local quantumToken=source=="Q" and validQuantumToken(id)
 local opaqueToken=realKidToken or quantumToken
 local decodedQuantum=quantumToken and quantumDecode(id) or nil
 if not opaqueToken and not valid(id) then return end
 if not opaqueToken and id:lower()==current:lower() then return end
 if tonumber(e.placeId or e.PlaceId or e.place_id or place)~=place then return end
 local t=stamp(e.updated_at or e.updatedAt or e.createdAt or e.timestamp or e.time)
 if t and (now-t>600 or t>now+30) then return end
 local p=e.player_count or e.playerCount or e.players or e.playing or e.Count or e.count
 local a,b
 if type(p)=="string" then a,b=p:match("^(%d+)%s*/%s*(%d+)$") end
 local count,cap=tonumber(a or p),tonumber(b or e.maxPlayers or e.max_players or e.max or e.MaxPlayers)
 if count and (count<0 or count%1~=0 or (cap and (cap<1 or count>=cap))) then return end
 local ping=tonumber(e.ping or e.Ping or e.latency)
 if ping and (ping<0 or ping>5000) then ping=nil end
 local canonical=opaqueToken and id or id:lower()
 local transport=realKidToken and "RealKidToken" or quantumToken and (decodedQuantum and "ServerBrowser" or "QuantumToken") or source=="Public" and "ServerBrowser" or "TeleportService"
 if source=="Q" and decodedQuantum and valid(decodedQuantum) then transport="ServerBrowser" end
 return {
  id=canonical,
  rawId=id,
  token=opaqueToken and id or nil,
  joinId=opaqueToken and (decodedQuantum and decodedQuantum or nil) or canonical,
  transport=transport,
  t=t,
  count=count,
  cap=cap,
  ping=ping,
  source=source,
  name=type(e.name)=="string" and e.name or nil,
 }
end
local function first(a,b)
 if a.t~=b.t then return (a.t or 0)>(b.t or 0) end
 if a.count~=b.count then return (a.count or math.huge)<(b.count or math.huge) end
 return a.id<b.id
end
-- UI
local players=game:GetService("Players")
local me=players.LocalPlayer
local http=game:GetService("HttpService")
local tp=game:GetService("TeleportService")
local gui=me:WaitForChild("PlayerGui")
local old=gui:FindFirstChild("ADZEvents")
if old then old:Destroy() end
local hopHistory={}

local function getCommF()
 local replicated=game:GetService("ReplicatedStorage")
 local remotes=replicated:FindFirstChild("Remotes")
 local comm=remotes and remotes:FindFirstChild("CommF_")
 if comm and comm:IsA("RemoteFunction") then return comm end
end

local function getServerBrowser()
 local replicated=game:GetService("ReplicatedStorage")
 local browser=replicated:FindFirstChild(GAME_CONFIG.serverBrowser.RemoteName)
 if browser and browser:IsA("RemoteFunction") then return browser end
end

local function waitForServerBrowser(timeout)
 local browser=getServerBrowser()
 if browser then return browser end
 local replicated=game:GetService("ReplicatedStorage")
 local ok,found=pcall(function()
  return replicated:WaitForChild(GAME_CONFIG.serverBrowser.RemoteName,timeout or 1)
 end)
 if ok and found and found:IsA("RemoteFunction") then return found end
end

local function invokeServerBrowser(target)
 if type(target)~="string" or #target==0 or #target>256 then return false,"Mã máy chủ không hợp lệ" end
 local browser=waitForServerBrowser(2)
 if not browser then return false,"Thiếu ReplicatedStorage."..GAME_CONFIG.serverBrowser.RemoteName end
 local ok,result=pcall(function() return browser:InvokeServer("teleport",target) end)
 if not ok then return false,tostring(result) end
 if result==false then return false,"__ServerBrowser từ chối máy chủ" end
 return true,result
end

local function invokeCommF(target)
 if type(target)~="string" or #target==0 or #target>256 then return false,"Token không hợp lệ" end
 local comm=getCommF()
 if not comm then return false,"Thiếu ReplicatedStorage.Remotes.CommF_" end
 local ok,result=pcall(function() return comm:InvokeServer("teleport",target) end)
 if not ok then return false,tostring(result) end
 if result==false then return false,"CommF_ từ chối token" end
 return true,result
end

local function resolveRealKidJobId(token)
 if not validRealKidToken(token) then return nil,"Token RealKid không hợp lệ" end
 local env=type(getgenv)=="function" and getgenv() or nil
 local resolver=type(env)=="table" and env[GAME_CONFIG.realKid.ResolverGlobal] or nil
 if type(resolver)~="function" then
  return nil,"Thiếu bộ giải mã RealKid: "..GAME_CONFIG.realKid.ResolverGlobal
 end
 local ok,value=pcall(resolver,token)
 if not ok then return nil,"Giải mã RealKid lỗi: "..tostring(value):sub(1,72) end
 if type(value)=="table" then value=value.jobId or value.JobId or value.uuid or value.UUID end
 if not valid(value) then return nil,"RealKid không trả về UUID hợp lệ" end
 return value:lower()
end

local function characterState()
 local character=me.Character
 local root=character and character:FindFirstChild("HumanoidRootPart")
 local humanoid=character and character:FindFirstChildOfClass("Humanoid")
 if not root or not humanoid or humanoid.Health<=0 then return end
 return character,root,humanoid
end

local function make(kind,parent,props)
 local o=Instance.new(kind)
 for k,v in pairs(props) do o[k]=v end
 o.Parent=parent
 return o
end
local px=UDim2.fromOffset
local rgb=Color3.fromRGB
local screen=make("ScreenGui",gui,{Name="ADZEvents",ResetOnSpawn=false,DisplayOrder=70})
screen.ZIndexBehavior=Enum.ZIndexBehavior.Sibling
local preferences={speed=1,size=1,glass=.06}
local prefsFile="ADZ_Hop_UI_v4.json"
pcall(function()
 local v=http:JSONDecode(readfile(prefsFile))
 for k,value in pairs(preferences) do
  if type(v[k])=="number" and v[k]==v[k] then
   local lo,hi=.65,1.3
   if k=="size" then lo,hi=.8,1 elseif k=="glass" then lo,hi=.06,.32 end
   preferences[k]=math.clamp(v[k],lo,hi)
  end
 end
 if type(v)=="table" then preferences.saved=v end
end)
local function buildUI()
 local U=UDim2.new
 local tween=game:GetService("TweenService")
 local gold,ink,pale,muted=rgb(255,201,74),rgb(25,25,25),rgb(255,255,255),rgb(175,175,175)
 local primary,iconTint=rgb(88,101,242),rgb(232,233,235)
 local function ease(o,t,props)
  tween:Create(o,TweenInfo.new(t*preferences.speed,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),props):Play()
 end
 local function round(o,n)
  make("UICorner",o,{CornerRadius=UDim.new(0,n)})
  return o
 end
 local function box(parent,pos,size,color,alpha)
  return make("Frame",parent,{Position=pos,Size=size,BorderSizePixel=0,BackgroundColor3=color or ink,BackgroundTransparency=alpha or 0})
 end
 local function title(parent,s,pos,size,n,color)
  return make("TextLabel",parent,{Position=pos,Size=size,Text=s,TextSize=n,TextColor3=color or pale,Font=Enum.Font.BuilderSansBold,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1})
 end
 -- Icon paths use a 22-unit grid.
 local art={
  moon={{14,2,8,3,4,7,3,12,6,17,11,20,17,18,20,14,14,15,9,11,9,6,14,2}},
  island={{2,18,20,18},{10,18,12,9,9,6,5,6,3,9},{12,9,16,5,20,7},{12,9,14,3,10,2},{12,9,17,9,19,12}},
  factory={{3,19,3,4,6,4,7,12,13,8,13,12,19,8,19,19,3,19},{7,15,8,15},{13,15,15,15}},
  clock={{11,2,17,4,20,11,17,17,11,20,5,17,2,11,5,5,11,2},{11,6,11,11,15,13}},
  fruit={{11,8,7,6,3,9,4,15,8,20,11,19,14,20,18,15,19,9,15,6,11,8,12,4,16,2}},

  server={{3,3,19,3,19,9,3,9,3,3},{3,13,19,13,19,19,3,19,3,13},{6,6,8,6},{6,16,8,16}},
  search={{15,9,14,5,10,3,6,4,3,8,4,12,8,15,12,14,15,11,15,9},{13,13,20,20}},
  item={{3,7,11,3,19,7,19,16,11,20,3,16,3,7,11,11,19,7},{11,11,11,20},{7,5,15,9}},
  boss={{3,6,7,11,11,4,15,11,19,6,17,16,5,16,3,6},{6,19,16,19}},
  blade={{3,19,8,14},{4,11,11,18},{6,13,15,4,19,3,18,7,9,16}},
  torch={{8,20,14,14,17,7,16,3,12,5,4,13},{4,17,11,10}},
  dual={{3,3,7,4,18,15},{3,3,4,7,15,18},{19,3,15,4,12,7},{19,3,18,7,15,10},{8,13,3,18},{4,12,10,18},{12,18,18,12}},
  music={{9,16,9,5,19,3,19,14},{9,9,19,7},{9,16,7,19,3,19,3,16,6,14,9,15},{19,14,17,17,14,17,14,14,17,12,19,13}},
  race={{4,17,11,10,18,17},{4,10,11,3,18,10}},
  lever={{3,19,5,15,17,15,19,19,3,19},{11,15,15,7},{13,5,15,2,19,4,17,8,13,5}},
  task={{3,6,3,19,19,19,19,5,15,5},{7,3,15,3,15,7,7,7,7,3},{3,5,7,5},{7,12,10,15,15,10}},
  manual={{3,5,5,5},{9,5,19,5},{3,11,5,11},{9,11,19,11},{3,17,5,17},{9,17,19,17}},
  more={{3,4,9,4,9,10,3,10,3,4},{13,4,19,4,19,10,13,10,13,4},{3,14,9,14,9,20,3,20,3,14},{13,17,19,17},{16,14,16,20}},
  settings={{3,6,19,6},{7,3,7,9},{3,16,19,16},{15,13,15,19}},
  refresh={{4,10,6,5,12,3,18,7,18,3},{18,7,13,7},{18,12,16,17,10,19,4,15,4,19},{4,15,9,15}},
  hop={{3,6,19,6,15,2},{19,6,15,10},{19,16,3,16,7,12},{3,16,7,20}},
  event={{3,9,7,4,15,4,19,9,11,19,3,9,19,9},{7,4,11,19,15,4}},
  source={{4,18,4,14},{11,18,11,9},{18,18,18,4}},
  hide={{4,11,18,11}},close={{5,5,17,17},{5,17,17,5}},play={{6,3,19,11,6,19,6,3}},
  auto={{13,2,4,13,10,13,9,20,18,9,12,9,13,2}}
 }
 art.swords=art.dual art.list=art.manual
 local function glyph(parent,name,color)
  local g=box(parent,U(0,0,.5,-11),px(22,22),ink,1)
  g.ZIndex=parent.ZIndex+1
  for _,path in ipairs(art[name] or art.event) do
   for i=1,#path-2,2 do
    local x,y,u,v=path[i],path[i+1],path[i+2],path[i+3]
    local length=math.sqrt((u-x)^2+(v-y)^2)
    local line=box(g,U((x+u)/44,0,(y+v)/44,0),U(length/22,1,0,2),color)
    line.AnchorPoint=Vector2.new(.5,.5)
    line.Rotation=math.deg(math.atan2(v-y,u-x))
    line.ZIndex=g.ZIndex+1
   end
  end
  return g
 end
 local function tintIcon(icon,color)
  for _,line in ipairs(icon:GetChildren()) do line.BackgroundColor3=color end
 end
 local shell=round(box(screen,px(0,0),px(1,1),rgb(255,255,255),preferences.glass),8)
 shell.Visible=false
 shell.ClipsDescendants=true
 make("UIGradient",shell,{Rotation=45,Color=ColorSequence.new({
  ColorSequenceKeypoint.new(0,rgb(25,25,25)),ColorSequenceKeypoint.new(.5,rgb(33,33,33)),ColorSequenceKeypoint.new(1,rgb(25,25,25))})})
 make("UIStroke",shell,{Thickness=1,Color=rgb(60,60,60),Transparency=.16})
 local scale=make("UIScale",shell,{Scale=1})
 local panel=make("CanvasGroup",shell,{Size=U(1,0,1,0),BackgroundTransparency=1,GroupTransparency=1,ZIndex=2,ClipsDescendants=true})
 local function control(parent,label,pos,size,fn,icon,accent)
  local normal=accent and primary or rgb(28,28,30)
  local pressed=accent and rgb(61,67,135) or rgb(34,34,34)
  local textColor=pale
  local o=round(make("TextButton",parent,{Text=label,TextTransparency=1,Position=pos,Size=size,Font=Enum.Font.BuilderSansMedium,TextSize=14,TextWrapped=false,TextTruncate=Enum.TextTruncate.AtEnd,TextColor3=textColor,TextYAlignment=Enum.TextYAlignment.Center,BackgroundColor3=normal,BackgroundTransparency=accent and 0 or .015,BorderSizePixel=0,AutoButtonColor=false}),6)
  local display=make("TextLabel",o,{Name="ADZControlLabel",Position=icon and px(38,0) or px(12,0),Size=icon and U(1,-48,1,0) or U(1,-24,1,0),Text=label,TextSize=14,TextColor3=textColor,Font=Enum.Font.BuilderSansMedium,TextWrapped=false,TextTruncate=Enum.TextTruncate.AtEnd,TextXAlignment=Enum.TextXAlignment.Left,TextYAlignment=Enum.TextYAlignment.Center,BackgroundTransparency=1,Visible=label~="",ZIndex=o.ZIndex+1})
  o:GetPropertyChangedSignal("Text"):Connect(function()
   display.Text=o.Text
   display.Visible=o.Text~=""
  end)
  if icon then
   local g=glyph(o,icon,iconTint)
   g.Position=(icon=="hide" or icon=="close") and U(.5,-9,.5,-9) or U(0,11,.5,-9)
   g.Size=px(18,18)
  end
  if accent then display.Font=Enum.Font.BuilderSansBold end
  local rest=label=="" and 1 or .15
  local pivot=make("UIScale",o,{Scale=1})
  local stroke=make("UIStroke",o,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=accent and primary or rgb(42,42,42),Transparency=rest,Thickness=1})
  local function press(down)
   ease(pivot,down and .08 or .16,{Scale=down and .974 or 1})
   ease(stroke,.14,{Transparency=down and 0 or rest,Color=down and rgb(82,82,92) or (accent and primary or rgb(42,42,42))})
   if label~="" then ease(o,.16,{BackgroundColor3=down and pressed or normal}) end
  end
  o.MouseButton1Down:Connect(function() press(true) end)
  o.MouseButton1Up:Connect(function() press(false) end)
  o.MouseLeave:Connect(function() press(false) end)
  o.Activated:Connect(function() press(false) fn() end)
  return o
 end
 local home=U(0,40,.42,0)
 local dock,fullSize,zoom=home,px(40,40),1
 local phase,serial,activeTween="idle",0,nil
 local badge
 local function snap(opened)
  serial=serial+1
  if activeTween then activeTween:Cancel() activeTween=nil end
  phase=opened and "open" or "idle"
  shell.Visible=opened
  panel.GroupTransparency=opened and 0 or 1
  scale.Scale=opened and zoom or zoom*.08
  badge.Position=opened and dock or home
  badge.Size=opened and fullSize or px(52,52)
 end
 local function animate(target,duration,goal,callback)
  local id=serial
  local tw=tween:Create(target,TweenInfo.new(duration*preferences.speed,Enum.EasingStyle.Quart,Enum.EasingDirection.InOut),goal)
  activeTween=tw
  tw.Completed:Once(function(result)
   if id~=serial or not screen.Parent or result~=Enum.PlaybackState.Completed then return end
   activeTween=nil
   callback()
  end)
  tw:Play()
 end
 local function fold()
  if phase~="open" then return end
  phase="closing"
  animate(panel,.15,{GroupTransparency=1},function()
   animate(scale,.29,{Scale=zoom*.08},function()
    shell.Visible=false
    animate(badge,.39,{Position=home,Size=px(52,52)},function() snap(false) end)
   end)
  end)
 end
 local function open()
  if phase=="open" then fold() return end
  if phase~="idle" then return end
  phase="flying"
  animate(badge,.42,{Position=dock,Size=fullSize},function()
   phase="opening"
   shell.Visible=true
   animate(scale,.34,{Scale=zoom},function()
    animate(panel,.18,{GroupTransparency=0},function() snap(true) end)
   end)
  end)
 end
 badge=control(screen,"",home,px(52,52),open)
 badge.Name="ADZ_Logo"
 badge.AnchorPoint=Vector2.new(.5,.5)
 badge.ZIndex=50
 badge.BackgroundTransparency=0
 badge.BackgroundColor3=rgb(4,7,14)
 make("UIStroke",badge,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Thickness=1.2,Color=gold,Transparency=.2})
 local fallback=box(badge,px(0,0),U(1,0,1,0),rgb(4,7,14),0)
 round(fallback,11)
 local runs="0b20030c1d070d0e030d190c0e0d050e16100f0c070f1511100b09101610110a15112105120a0512100b121e08130a05131109131c0a140a05141208141f07150a05151208151e07160a05161307161d07170a05171505171c07180a05181505181b07190a0519130e1a0a051a120e1a22041b0a051b11151c0a051c10161d0b051d12141e0c031e12131f0d021f1212201206201b07211205211a01211c03221203221a01231202241201"
 for i=1,#runs,6 do
  local y,x,len=tonumber(runs:sub(i,i+1),16),tonumber(runs:sub(i+2,i+3),16),tonumber(runs:sub(i+4,i+5),16)
  box(fallback,U(x/48,0,y/48,0),U(len/48,0,1/48,.25),rgb(255,225,0))
 end
 screen.Destroying:Connect(function()
  serial=serial+1
  if activeTween then activeTween:Cancel() end
 end)
 local rail=round(box(panel,px(8,8),U(0,154,1,-16),rgb(23,23,24),.02),7)
 local brand=round(box(rail,px(11,10),px(31,31),rgb(4,7,14),0),10)
 local brandText=title(brand,"ADZ",px(0,0),U(1,0,1,0),9,gold)
 brandText.TextXAlignment=Enum.TextXAlignment.Center brandText.TextYAlignment=Enum.TextYAlignment.Center
 make("UIStroke",brand,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=gold,Transparency=.18,Thickness=1})
 title(rail,"ANDEPZAI",px(48,3),px(103,21),15)
 title(rail,"HOP   /   ADZ",px(49,23),px(103,15),10,gold)
 local lights=box(panel,U(0,23,1,-35),px(65,16),ink,1)
 for i,c in ipairs({rgb(48,209,88),rgb(255,83,81),rgb(255,202,40)}) do
  local dot=round(box(lights,px((i-1)*20,2),px(12,12),c),6)
  make("UIStroke",dot,{Color=c,Transparency=.8,Thickness=2})
  round(box(dot,px(3,2),px(5,2),pale,.55),1)
 end
 local strip=round(box(panel,U(1,-61,0,10),px(44,40),rgb(220,232,255),.93),12)
 local minimize=control(strip,"",px(0,0),px(44,40),fold,"hide")
 minimize.BackgroundTransparency=1
 local section=title(panel,"",px(178,6),px(245,28),18)
 local sub=title(panel,"",px(178,33),px(396,17),12,muted)
 local function chip(parent,text,pos,size,color)
  local frame=round(box(parent,pos,size,color,.88),10)
  make("UIStroke",frame,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=color,Transparency=.42,Thickness=1})
  local label=title(frame,text,px(9,0),U(1,-18,1,0),10,color)
  label.TextXAlignment=Enum.TextXAlignment.Center
  return frame,label
 end
 local seaChip,seaLabel=chip(panel,"SEA "..currentSea(),U(1,-286,0,18),px(83,26),iconTint)
 local jobChip,jobLabel=chip(panel,"JOB "..game.JobId:sub(1,8),U(1,-196,0,18),px(122,26),muted)
 local liveChip,liveLabel=chip(panel,"● LIVE",px(396,56),px(74,22),rgb(91,220,133))
 local status=title(panel,"Chọn sự kiện để xem máy chủ",U(0,180,1,-46),U(1,-195,0,41),13,muted)
 status.TextWrapped=true
 local line=box(panel,U(0,178,1,-48),U(1,-196,0,1),muted,.78)
 local function pane(p) return box(p,px(0,0),U(1,0,1,0),ink,1) end
 local names={"Máy chủ","Auto Hop","Kho đồ","Boss","Lấy vật phẩm","Hop thủ công","Tiện ích","Cài đặt"}
 local subtitles={"Phiên hiện tại và nguồn dữ liệu","Chọn sự kiện và tìm máy chủ","Kho đồ và trang bị đang dùng","Boss gần nhân vật","Nhiệm vụ và vật phẩm cần lấy","Vào máy chủ bằng Job ID","Thao tác nhanh và nhật ký","Máy chủ và giao diện"}
 local hints={"Thông tin máy chủ hiện tại",status.Text,"Chọn trang bị hoặc tải kho đồ","Chọn boss và bán kính 12 stud","Chọn nhiệm vụ để xem hướng dẫn","Chỉ nhập Job ID của cùng bản đồ","Thao tác nhanh và nhật ký phiên","Thay đổi tự áp dụng"}
 local captions={}
 local tabs,pages,last,wide={}, {},2,true
 local mobileColumns=4
 local mobileRows=math.ceil(#names/mobileColumns)
 local nav=box(panel,px(15,63),px(140,270),ink,1)
 local bar=round(box(nav,px(0,0),px(4,13),primary),2)
 bar.ZIndex=3
 local symbols={"server","search","item","boss","task","manual","more","settings"}
 local icons={}
 local clearHistoryButton
 local function showPage(n)
  hints[last]=status.Text last=n status.Text=hints[n]
  if clearHistoryButton then clearHistoryButton.Visible=n==7 end
  section.Text=names[n] sub.Text=subtitles[n]
  for i,b in ipairs(tabs) do
   pages[i].Visible=i==n
   captions[i].TextColor3=i==n and pale or muted
   captions[i].Font=i==n and Enum.Font.BuilderSansBold or Enum.Font.BuilderSansMedium
   b.BackgroundColor3=i==n and rgb(40,40,43) or rgb(28,28,30)
   b.BackgroundTransparency=i==n and .05 or 1
  tintIcon(icons[i],i==n and iconTint or muted)
  end
  local x,y=wide and 178 or 14,wide and 64 or 154
  pages[n].Position=px(x+8,y)
  ease(pages[n],.22,{Position=px(x,y)})
  local mobileColumn=(n-1)%mobileColumns
  local mobileRow=math.floor((n-1)/mobileColumns)
  bar.Size=wide and px(4,4) or px(5,3)
  ease(bar,.45,{Size=wide and px(4,13) or px(22,3),Position=wide and px(1,14+(n-1)*45) or U((mobileColumn+.5)/mobileColumns,-11,0,mobileRow*45+41)})
 end
 for i,s in ipairs(names) do
  local n=i
  local b=control(nav,"",px(0,0),px(140,41),function() showPage(n) end)
  local icon=glyph(b,symbols[i],gold)
  icons[i]=icon
  captions[i]=title(b,s,px(40,0),U(1,-42,1,0),14)
  tabs[i]=b pages[i]=pane(panel)
 end
 local server,hop,item,bossPage,questPage,manual,more,setup=table.unpack(pages)
 local settings,appearance=pane(setup),pane(setup)
 local info,network=pane(server),pane(server)
 local jobBox,shortcuts=pane(manual),pane(manual)
 local gear=pane(item)
 local battle=pane(bossPage)
 local goals=pane(questPage)
 local detail=pane(questPage)
 local function switchFarm(toItems)
  showPage(toItems and 3 or 5)
 end
 local function scroll(parent)
  local o=make("ScrollingFrame",parent,{Active=true,ScrollingEnabled=true,BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=rgb(1,76,105),AutomaticCanvasSize=Enum.AutomaticSize.None,CanvasSize=px(0,0),Size=U(1,0,1,0),ScrollingDirection=Enum.ScrollingDirection.Y})
  make("UIListLayout",o,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
  return o
 end
 local itemInventory=round(box(item,px(0,0),px(1,1),rgb(22,22,23),.04),7)
 local inventoryTitle=title(itemInventory,"KHO VẬT PHẨM",px(14,8),U(1,-28,0,25),15,pale)
 local inventoryStatus=title(itemInventory,"Chưa tải kho đồ",px(14,33),U(1,-28,0,19),11,muted)
 local inventoryList=scroll(itemInventory)
 inventoryList.Position=px(10,59) inventoryList.Size=U(1,-20,1,-69)
 local bossInfo=round(box(bossPage,px(0,0),px(1,1),rgb(22,22,23),.04),7)
 local bossInfoTitle=title(bossInfo,"BOSS GẦN NHÂN VẬT",px(14,8),U(1,-28,0,25),15,pale)
 local bossStatus=title(bossInfo,"Chưa bật săn boss",px(14,35),U(1,-28,0,20),12,muted)
 bossStatus.TextWrapped=true
 local bossInfoText=title(bossInfo,"Phạm vi mục tiêu: 12 stud\n\nChọn vũ khí ở tab Vật phẩm, chọn boss bên trái, rồi bật chế độ săn. Trạng thái và lỗi runtime sẽ hiện ở thanh trạng thái phía trên.",px(14,70),U(1,-28,1,-84),13,pale)
 bossInfoText.TextWrapped=true bossInfoText.TextYAlignment=Enum.TextYAlignment.Top
 local moreActions=round(box(more,px(0,0),px(1,1),rgb(22,22,23),.04),7)
 local moreList=scroll(moreActions)
 moreList.Position=px(10,10) moreList.Size=U(1,-20,1,-20)
 local historyCard=round(box(more,px(0,0),px(1,1),rgb(22,22,23),.04),7)
 local historyTitle=title(historyCard,"NHẬT KÝ PHIÊN",px(14,8),U(1,-140,0,25),12,pale)
 local history=scroll(historyCard)
 history.Position=px(10,40) history.Size=U(1,-20,1,-50)
 local function serverRow(parent,number,nameText,metaText,fn)
  local row=round(box(parent,px(0,0),U(1,-6,0,70),rgb(30,30,32),.01),7)
  row.Name="ADZServerRow"
  local edge=make("UIStroke",row,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=rgb(60,60,60),Transparency=.52,Thickness=1})
  local marker=round(box(row,px(10,12),px(32,32),rgb(23,23,24),.02),10)
  make("UIStroke",marker,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=primary,Transparency=.28,Thickness=1})
  local numberText=title(marker,string.format("%02d",number),px(0,0),U(1,0,1,0),11,iconTint)
  numberText.TextXAlignment=Enum.TextXAlignment.Center numberText.TextYAlignment=Enum.TextYAlignment.Center
  local name=title(row,nameText or "Máy chủ",px(53,10),U(1,-145,0,21),14,pale)
  name.TextTruncate=Enum.TextTruncate.AtEnd
  local meta=title(row,metaText or "",px(53,35),U(1,-145,0,18),11,rgb(165,181,205))
  meta.TextTruncate=Enum.TextTruncate.AtEnd
  local joinButton=control(row,"Chọn",U(1,-88,0.5,-18),px(76,36),fn,nil,true)
  local actionLabel=joinButton:FindFirstChild("ADZControlLabel")
  actionLabel.TextXAlignment=Enum.TextXAlignment.Center
  actionLabel.Size=U(1,-8,1,0) actionLabel.Position=px(4,0)
  actionLabel.TextSize=13
  local function fitRow()
   local compact=row.AbsoluteSize.X<340
   marker.Visible=not compact
   name.Position=px(compact and 7 or 53,10)
   meta.Position=px(compact and 7 or 53,35)
   name.Size=U(1,compact and -91 or -145,0,21)
   meta.Size=U(1,compact and -91 or -145,0,18)
   name.TextSize=compact and 12 or 14
   joinButton.Size=px(compact and 68 or 76,36)
   joinButton.Position=U(1,compact and -74 or -88,.5,-18)
  end
  row:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitRow)
  fitRow()
  local function highlight()
   local active=joinButton.Text=="Đã chọn"
   ease(edge,.16,{Color=active and primary or rgb(60,60,60),Transparency=active and .05 or .52})
   ease(marker,.16,{BackgroundColor3=active and rgb(61,67,135) or rgb(23,23,24)})
   ease(row,.16,{BackgroundColor3=active and rgb(40,43,69) or rgb(30,30,32)})
  end
  joinButton:GetPropertyChangedSignal("Text"):Connect(highlight)
  row.MouseEnter:Connect(function()
   ease(edge,.14,{Transparency=.12,Color=primary})
   ease(row,.14,{BackgroundColor3=rgb(36,36,39)})
  end)
  row.MouseLeave:Connect(function()
   if joinButton.Text=="Đã chọn" then highlight() return end
   ease(edge,.14,{Transparency=.52,Color=rgb(60,60,60)})
   ease(row,.14,{BackgroundColor3=rgb(30,30,32)})
  end)
  return row,joinButton
 end
 local filters,results=pane(hop),round(box(hop,px(0,0),px(1,1),rgb(22,22,23),.04),7)
 local eventList=scroll(filters)
 eventList.Position=px(6,50)
 eventList.Size=U(1,-12,1,-58)
 eventList.ScrollBarThickness=3
 local searchBox=round(box(filters,px(6,6),U(1,-12,0,38),rgb(34,34,36)),6)
 local searchIcon=glyph(searchBox,"search",muted)
 searchIcon.Position=U(0,9,.5,-8) searchIcon.Size=px(16,16)
 local eventQuery=make("TextBox",searchBox,{Text="",PlaceholderText="Tìm sự kiện",ClearTextOnFocus=false,Position=px(31,0),Size=U(1,-64,1,0),BackgroundTransparency=1,TextXAlignment=Enum.TextXAlignment.Left,TextSize=14,Font=Enum.Font.BuilderSansMedium,TextColor3=pale,PlaceholderColor3=muted})
 local erase=control(searchBox,"",U(1,-32,0,2),px(31,34),function() eventQuery.Text="" eventQuery:ReleaseFocus() end,"close")
 erase.BackgroundTransparency=1 erase.Visible=false
 local noEvent=title(filters,"Không tìm thấy",px(9,60),U(1,-18,0,35),13,muted)
 noEvent.Visible=false
 local actions=box(hop,U(0,0,1,-46),U(1,0,0,46),ink,1)
 local actionLayout=make("UIListLayout",actions,{FillDirection=Enum.FillDirection.Horizontal,Padding=UDim.new(0,8),SortOrder=Enum.SortOrder.LayoutOrder})

 local heading=title(results,"Máy chủ phù hợp",px(14,5),U(1,-28,0,28),15)
 local list=scroll(results)
 list.Position=px(10,39) list.Size=U(1,-20,1,-49)
 local empty=title(results,"Chạm vào sự kiện ở cột trái để tìm máy chủ.",px(16,44),U(1,-32,1,-55),14,muted)
 empty.TextWrapped=true
 empty.Position=U(0,14,.5,12)
 empty.Size=U(1,-28,0,70)
 empty.TextSize=13
 empty.TextXAlignment=Enum.TextXAlignment.Center
 empty.TextYAlignment=Enum.TextYAlignment.Top
 local medallion=round(box(empty,U(.5,-28,0,-69),px(56,56),rgb(38,40,62)),28)
 make("UIStroke",medallion,{Color=primary,Transparency=.7,Thickness=1})
 local lens=glyph(medallion,"search",iconTint)
 lens.Size=px(26,26) lens.Position=px(15,15)
 for _,card in ipairs({filters,results,info,network,jobBox,shortcuts,gear,battle,goals,detail,itemInventory,bossInfo,moreActions,historyCard,settings,appearance}) do
  if card~=results then
   card.BackgroundColor3=rgb(22,22,23)
   card.BackgroundTransparency=.015
   make("UICorner",card,{CornerRadius=UDim.new(0,7)})
  end
  make("UIStroke",card,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=rgb(65,65,65),Transparency=.76,Thickness=1})
 end
 goals.Visible=true
 detail.Visible=true
 local records={}
 local suppressHistory=false
 local function clearVisibleHistory()
  for i=#records,1,-1 do records[i]=nil end
  for id in pairs(hopHistory) do hopHistory[id]=nil end
  for _,row in ipairs(history:GetChildren()) do if row:IsA("TextLabel") then row:Destroy() end end
  history.CanvasSize=px(0,0)
  suppressHistory=true
  status.Text="Đã xóa nhật ký hiển thị"
  suppressHistory=false
 end
 clearHistoryButton=control(historyCard,"Xóa lịch sử",U(1,-122,0,5),px(118,31),clearVisibleHistory,"refresh")
 clearHistoryButton.Visible=false
 status:GetPropertyChangedSignal("Text"):Connect(function()
  if suppressHistory then return end
  local msg=status.Text
  if msg=="" or msg:find("Đang tải ",1,true) or msg==records[1] then return end
  table.insert(records,1,msg)
  if #records>30 then table.remove(records) end
  for _,row in ipairs(history:GetChildren()) do if row:IsA("TextLabel") then row:Destroy() end end
  for i,text in ipairs(records) do
   local line=title(history,text,px(0,0),U(1,-12,0,39),13,i==1 and gold or muted)
   line.LayoutOrder=i line.TextWrapped=true
  end
  history.CanvasSize=px(0,#records*45)
 end)
 local catalog=scroll(goals)
 catalog.Position=px(7,33) catalog.Size=U(1,-14,1,-90)
 catalog.CanvasSize=px(0,294)
 local owned=title(detail,"",px(14,34),U(1,-28,0,20),12,muted)
 owned.TextTruncate=Enum.TextTruncate.AtEnd
 local guide=scroll(detail)
 guide.Position=px(12,59) guide.Size=U(1,-24,1,-166)
 guide.AutomaticCanvasSize=Enum.AutomaticSize.Y
 local itemTitle=title(detail,"",px(14,7),U(1,-28,0,26),17,pale)
 local steps=title(guide,"",px(0,0),U(1,-13,0,0),14,pale)
 steps.AutomaticSize=Enum.AutomaticSize.Y
 steps.TextWrapped=true steps.TextYAlignment=Enum.TextYAlignment.Top steps.Font=Enum.Font.BuilderSansMedium
 local overlay=round(box(panel,px(7,6),U(1,-14,1,-12),rgb(28,28,28),0),16)
 overlay.ZIndex=8 overlay.Active=true overlay.Visible=false
 local caption=title(overlay,"",px(58,6),U(1,-118,0,38),17)
 local query=round(make("TextBox",overlay,{Position=px(14,48),Size=U(1,-28,0,41),PlaceholderText="Tìm theo tên…",Text="",ClearTextOnFocus=false,TextSize=15,Font=Enum.Font.BuilderSansMedium,BackgroundColor3=rgb(38,38,38),TextColor3=pale,PlaceholderColor3=muted,BorderSizePixel=0}),10)
 local options=scroll(overlay)
 options.Position=px(14,99) options.Size=U(1,-28,1,-159)
 local items,selected,callback={},0,nil
 local indicator=title(overlay,"",U(0,18,1,-50),U(1,-154,0,38),14,muted)
 local function dismiss()
  callback=nil
  overlay.Visible=false
  if query:IsFocused() then query:ReleaseFocus() end
 end
 control(overlay,"",U(1,-51,0,5),px(40,38),dismiss,"close")
 local accents={}
 for base,letters in pairs({
  a="áàảãạăắằẳẵặâấầẩẫậÁÀẢÃẠĂẮẰẲẴẶÂẤẦẨẪẬ",
  e="éèẻẽẹêếềểễệÉÈẺẼẸÊẾỀỂỄỆ",i="íìỉĩịÍÌỈĨỊ",
  o="óòỏõọôốồổỗộơớờởỡợÓÒỎÕỌÔỐỒỔỖỘƠỚỜỞỠỢ",
  u="úùủũụưứừửữựÚÙỦŨỤƯỨỪỬỮỰ",y="ýỳỷỹỵÝỲỶỸỴ",d="đĐ"
 }) do
  for letter in letters:gmatch(utf8.charpattern) do accents[letter]=base end
 end
 local function normalizeSearch(value)
  local plain=value:lower():gsub(utf8.charpattern,accents)
  return (plain:gsub("%s+",""))
 end
 local function render()
  for _,row in ipairs(options:GetChildren()) do
   if row:IsA("TextButton") then row:Destroy() end
  end
  local term=normalizeSearch(query.Text)
  local rows=0
  for i,name in ipairs(items) do
   if normalizeSearch(name):find(term,1,true) then
    local id=i
    local btn=control(options,name,px(0,0),U(1,-12,0,50),function()
     local pick=callback
     if not pick then return end
     dismiss()
     pick(id)
    end,id==selected and "task" or "event",id==selected)
    rows=rows+1
    btn.LayoutOrder=rows
   end
  end
  indicator.Text=rows==0 and "Không tìm thấy" or rows.." / "..#items.." lựa chọn"
  options.CanvasSize=px(0,rows*56)
  options.CanvasPosition=Vector2.zero
 end
 control(overlay,"Xóa tìm kiếm",U(1,-142,1,-53),px(128,41),function()
  query.Text=""
  if query:IsFocused() then query:ReleaseFocus() end
 end)
 query:GetPropertyChangedSignal("Text"):Connect(function()
  if callback then render() end
 end)
 local function choose(name,labels,current,onPick)
  callback=nil query.Text=""
  caption.Text=name items=labels selected=current or 0 callback=onPick
  render()
  overlay.Visible=true overlay.Position=px(7,17)
  ease(overlay,.2,{Position=px(7,6)})
 end
 local function resize()
  local v=screen.AbsoluteSize
  wide=v.X>v.Y*1.15
  local w,h=wide and 864 or 430,wide and 464 or 746
  shell.Size=px(w,h)
  zoom=preferences.size*math.max(.1,math.min(1.14,(v.X-18)/w,(v.Y-12)/h))
  shell.AnchorPoint=Vector2.new(32/w,25/h)
  dock=U(.5,(32-w/2)*zoom,.5,(25-h/2)*zoom)
  shell.Position=dock
  shell.BackgroundTransparency=preferences.glass
  fullSize=px(39*zoom,39*zoom)
  snap(phase=="open" or phase=="flying" or phase=="opening")
  rail.Size=wide and U(0,154,1,-16) or px(154,44)
  section.Visible=wide sub.Visible=wide
  seaChip.Visible=wide jobChip.Visible=wide liveChip.Visible=false
  lights.Position=wide and U(0,26,1,-39) or U(0,14,1,-33)
  line.Position=U(0,wide and 178 or 14,1,-48)
  line.Size=U(1,wide and -196 or -28,0,1)
  status.Visible=true
  line.Visible=true
  status.Position=U(0,wide and 180 or 84,1,-46)
  status.Size=U(1,wide and -195 or -98,0,41)
  nav.Position=wide and px(15,60) or px(9,55)
  nav.Size=wide and px(140,#names*45) or U(1,-18,0,mobileRows*45)
  bar.Size=wide and px(4,13) or px(22,3)
  for i,b in ipairs(tabs) do
   local mobileColumn=(i-1)%mobileColumns
   local mobileRow=math.floor((i-1)/mobileColumns)
   b.Position=wide and px(0,(i-1)*45) or U(mobileColumn/mobileColumns,0,0,mobileRow*45)
   b.Size=wide and px(140,41) or U(1/mobileColumns,-2,0,41)
   captions[i].TextSize=wide and 14 or 12
   captions[i].Text=wide and names[i] or ({"Máy chủ","Auto Hop","Kho đồ","Boss","Lấy đồ","Thủ công","Tiện ích","Cài đặt"})[i]
   icons[i].Position=wide and U(0,11,.5,-10) or U(.5,-10,0,1)
   captions[i].Position=px(wide and 40 or 0,wide and 0 or 20)
   captions[i].Size=U(1,wide and -42 or 0,1,wide and 0 or -20)
   captions[i].TextXAlignment=wide and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center

   pages[i].Size=wide and U(1,-194,1,-108) or U(1,-28,1,-205)
  end
  local function layoutPair(left,right,width)
   left.Position=px(0,0)
   left.Size=wide and U(0,width,1,0) or U(1,0,0,251)
   right.Position=wide and px(width+13,0) or px(0,259)
   right.Size=wide and U(1,-width-13,1,0) or U(1,0,1,-259)
  end
  local leftWidth=wide and 215 or 165
  filters.Size=U(0,leftWidth,1,-56)
  results.Position=px(leftWidth+9,0)
  results.Size=U(1,-leftWidth-9,1,-56)
  heading.TextSize=wide and 15 or 13
  layoutPair(info,network,241)
  layoutPair(gear,itemInventory,241)
  layoutPair(battle,bossInfo,241)
  layoutPair(goals,detail,267)
  layoutPair(jobBox,shortcuts,241)
  layoutPair(moreActions,historyCard,241)
  layoutPair(settings,appearance,241)
  clearHistoryButton.Visible=last==7
  showPage(last)
 end
 screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
  return {eventQuery=eventQuery,erase=erase,noEvent=noEvent,normalizeSearch=normalizeSearch,glyph=glyph,round=round,guide=guide,catalog=catalog,owned=owned,actions=actions,eventList=eventList,switchFarm=switchFarm,network=network,shortcuts=shortcuts,info=info,jobBox=jobBox,battle=battle,goals=goals,fold=fold,showPage=showPage,appearance=appearance,fallback=fallback,badge=badge,status=status,control=control,serverRow=serverRow,filters=filters,list=list,empty=empty,heading=heading,gear=gear,detail=detail,settings=settings,choose=choose,title=title,steps=steps,itemTitle=itemTitle,resize=resize,inventoryList=inventoryList,inventoryStatus=inventoryStatus,bossStatus=bossStatus,moreList=moreList,clearHistory=clearVisibleHistory}
end
local ui=buildUI()
local control,status,badge,list=ui.control,ui.status,ui.badge,ui.list
pcall(function()
 local file="adz_events_1000383129.png"
 local bytes="89504e470d0a1a0a0000000d4948445200000080000000800803000000f4e091f9000000206348524d00007a26000080840000fa00000080e8000075300000ea6000003a98000017709cba513c00000066504c5445ffffff01030d01040e11111018180c3b380b6c640aa99a08c1af084a450b302d0c635c0b988b09cab808ebd507fde405dac6070f100c27260b524c0b8d820ae4ce07d1be06857a0ab7a709f4dd07c0b00a1f1e0a413d0a5c550b746b0a9f910a7e740ab0a109379bc1570000000174524e530040e6d86600000001624b47440088051d480000000774494d4507ea0c1f0c2b298b59a4ed000003874944415478daeddb6bb3aa201406e022d4bc804a99d1aeb4ffff270fde316d8be9923d7358dfaa19df07244047773b53a64cfdd5daaf5c7ad3671a60e2950970f16a04d8fc690174fe94003eff77c116f9bf09b6c9ff2cd82aff9360bbfc0f02dd802df34705ba01dbe68f087403b6ce1f080c403760fbfc37810118800118800118c08ac745079d006cd9ced18505a04f3f1c3c3f20340cc3c8820478c1d8e163763a1f93b02ec2e000ee65d040c4dcf41af150aadb0f1000f9452ba37bdbeb8f183f9d7e78590e0601c4292d0f1fd5c30c670176c2d10aa6ff0bf301386b9a5a09d8f5cacee187cad707b06b77f8426011c29efc13e085d606dc897cfcc4454e643d68b815003d927e407262969b0c8313424100f6a0adc7d88bdebea224f03d9b4300d0ab8ae0af1642fa7f001e39b625863e2320a7a00150376f861d61b72efc95bbb89c8c9da657a000166a0404d780e87c62484cc68f8048e7090cb04729ef03523143b969b112d09b930003b858076a410b10538e478b01f860cc81ee81022066642e8f010160816d1563c0013f0525a0ea03f2d301509976c8a47f453a75c82580b20f083eb680eacb40ca3fc7a0807d7cee8d81faab6e5248a7f39701441c6916a7bced94363f9f1c00df0268bb1b3af8bd1e4072fe53257f2940b4591a03485a97a95afe97a7a0dd8dc5aed403485aabb8ad96bf700c1cba3190f6f2a96afeb25380b3f0d24d44be9c5f03a777a54b7a80898f1de0f1d67e84c5d29041ce845e31fc5a0049e4f623b12a5e28e46a58ec464319d0157d7a76b321005c0bdc2a6208e0f9b3eb0c3880b8382aba780810f9701b927dde9c823b0db37237fc0ee0696fe3ba36a05e6aa8e5d33466638028ed6d9c57bf30a9161b6eb9e28fe68df6402f9ffb93479c09a8961b6e157b8f51405fa3b01ecc0594826a2de80392cb10902accc7b3017bb123af27221940eef2556b550afba1afee0fa03c2901f220bcb2fe75b3b84a094e2af9dfdd21b1bd374086f7cc47ad805f821386588e5b01ea9d029ac7c5a7bc12f0cbd955b835b30850550d38263e2a3ff15408c8acf46580fa1404d5ada2e2b2c8dfe379e92bf440d444b2ebdcb6af033837630dc55fa42f0650954b0f380055df7ac200546f884301b0d2cd6840c03a650006600006600006b0d32cd819c01f03687fa6543f40fb73c5fa01da9f2dd7ff78bf7e80f6372cf4bf63a2ff2d1bfdef19e97fd30a98a0100f49508c8722cc880730cc4d3765ea3faa7fc20091fc88928dff0000002574455874646174653a63726561746500323032362d31322d33315431323a34323a35312b30303a303035a439820000002574455874646174653a6d6f6469667900323032362d31322d33315431323a34323a35312b30303a303044f9813e0000002874455874646174653a74696d657374616d7000323032362d31322d33315431323a34333a34302b30303a303096f3c0f50000000049454e44ae426082"
 writefile(file,(bytes:gsub("..",function(pair) return string.char(tonumber(pair,16)) end)))
 local loader=getcustomasset or getsynasset
 local img=make("ImageLabel",badge,{Image=loader(file),Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=false,Visible=true})
 local function show() ui.fallback.Visible=not img.IsLoaded end
 img:GetPropertyChangedSignal("IsLoaded"):Connect(show) show()
end)
local index,mode,revision,auto,busy,pending=0,1,0,false,false,nil
local providers={"QuantumOnyx + RealKid","QuantumOnyx","RealKid","Roblox công khai"}
local modes={"Tất cả nguồn","Nguồn 1","Nguồn 2","Server công khai"}
local reload,queued,low=false,false,false
local queue=queue_on_teleport or (syn and syn.queue_on_teleport)
local state=_G.ADZHopOnce
_G.ADZHopOnce=nil
if type(state)=="table" and type(state[1])=="number" and state[1]%1==0 and state[1]>=0 and state[1]<=#EVENT_DEFS and modes[state[2]] then
 index,mode,low=state[1],state[2],state[3]==true
else state=nil end
local seen=hopHistory
local latestRows={}
local join
local chosen,marked
local enterSelected=control(list.Parent,"Vào máy chủ đã chọn",UDim2.new(0,10,1,-50),UDim2.new(1,-20,0,41),function()
 if chosen then join(chosen) end
end,"play",true)
enterSelected.Visible=false
local function clear()
 chosen=nil marked=nil enterSelected.Visible=false
 list.Size=UDim2.new(1,-20,1,-49)
 list.CanvasPosition=Vector2.new(0,0)
 ui.empty.Visible=true ui.heading.Text="Máy chủ phù hợp"
 for _,v in ipairs(list:GetChildren()) do if v:IsA("TextButton") or v.Name=="ADZServerRow" then v:Destroy() end end
 list.CanvasPosition=Vector2.zero list.CanvasSize=px(0,0)
 latestRows={}
end
local running=false
local function failed(row,reason)
 if pending~=row or not screen.Parent then return end
 pending=nil
 queued=false
 status.Text=reason
 local nextRow=row.nextRow
 local rev=row.rev
 if nextRow and auto and rev==revision then
  task.delay(2,function()
   if screen.Parent and not pending and not running and auto and revision==rev then join(nextRow) end
  end)
 end
end
local function queueReload()
 if not reload or queued then return true end
 if type(queue)~="function" then
  status.Text="Thiếu queue_on_teleport • vẫn tiếp tục hop"
  return true
 end
 local code=string.format([=[if not game:IsLoaded() then game.Loaded:Wait() end
_G.ADZHopOnce={%d,%d,%s}
loadstring(game:HttpGet(%q))()]=],index,mode,tostring(low),configuredScriptUrl())
 local ok,result=pcall(queue,code)
 if not ok or result==false then
  reload=false
  status.Text="Không xếp được lệnh tải lại"
  return false
 end
 queued=true
 return true
end
join=function(row)
 if running then status.Text="Dừng nhiệm vụ trước" return end
 if pending or not screen.Parent then return end
 if type(row)~="table" then status.Text="Job ID không hợp lệ" return end
 if row.t and os.time()-row.t>600 then status.Text="Đã cũ. Nhấn Làm mới." return end
 local target=row.joinId or directId(row)
 if row.token then
  if row.source=="RK" or row.transport=="RealKidToken" then
   local resolved,resolveError=resolveRealKidJobId(row.token)
   if not resolved then
    status.Text=resolveError.." • không gửi token thẳng"
    return
   end
   target=resolved
  elseif not valid(target) then
   status.Text="Quantum token chưa giải mã thành UUID"
   return
  end
 end
 if not target or not valid(target) then status.Text="Job ID không hợp lệ" return end
 if target:lower()==game.JobId:lower() then status.Text="Bạn đang ở máy chủ này" return end
 if not queueReload() then return end
 pending=row
 local provider=row.source=="RK" and "RealKid" or row.source=="Q" and "QuantumOnyx" or "Roblox"
 status.Text="Đang chuyển server bằng __ServerBrowser • "..provider.." • "..target:sub(1,8)
 seen[row.id]=true
 task.delay(15,function() failed(row,provider.." không xác nhận chuyển máy") end)
 local browserOk,browserError=invokeServerBrowser(target)
 if browserOk then
  status.Text="Đã gửi UUID qua __ServerBrowser • "..provider
  return
 end
 local fallbackOk,fallbackError=pcall(function() tp:TeleportToPlaceInstance(game.PlaceId,target,me) end)
 if fallbackOk then
  status.Text="Đã gửi UUID qua TeleportService • "..provider
  return
 end
 failed(row,(provider.." join thất bại: "..tostring(browserError).." / TeleportService: "..tostring(fallbackError)):sub(1,125))
end
local function rejoin()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 local ok,err
 ok,err=invokeServerBrowser(game.JobId)
 if not ok then
  local fallbackOk,fallbackError=pcall(function() tp:Teleport(game.PlaceId,me) end)
  if fallbackOk then ok=true else err=tostring(err).." / TeleportService: "..tostring(fallbackError) end
 end
 status.Text=ok and "Đang rejoin máy chủ hiện tại" or "Rejoin thất bại: "..tostring(err):sub(1,55)
end
local failure=tp.TeleportInitFailed:Connect(function(p,result)
 if p==me and pending then failed(pending,"Vào thất bại: "..tostring(result and result.Name or result)) end
end)
screen.Destroying:Connect(function() revision=revision+1 auto=false failure:Disconnect() end)
local function requestJson(url)
 assert(type(url)=="string" and #url<2048,"URL không hợp lệ")
 local req=request or http_request or (syn and syn.request)
 local last="HTTP request thất bại"
 for attempt=1,GAME_CONFIG.serverBrowser.RetryMax do
  local raw,statusCode
  if type(req)=="function" then
   local ok,response=pcall(req,{Url=url,Method="GET",Timeout=10,Headers={Accept="application/json",["User-Agent"]="AndepzaiHop/5"}})
   if ok and type(response)=="table" then
    statusCode=tonumber(response.StatusCode or response.status_code or response.Status or 200)
    raw=response.Body or response.body
   else
    last="HTTP request thất bại"
   end
  else
   local ok,response=pcall(function() return game:HttpGet(url) end)
   if ok then raw=response statusCode=200 else last="HttpGet thất bại: "..tostring(response) end
  end
  if type(statusCode)=="number" and statusCode>=200 and statusCode<300 and type(raw)=="string" and #raw>0 and #raw<4000000 then
   local decodedOk,decoded=pcall(function() return http:JSONDecode(raw) end)
   if decodedOk and type(decoded)=="table" and not decoded.error then return decoded end
   last="JSON không hợp lệ"
   break
  end
  if type(statusCode)=="number" then last="HTTP "..tostring(statusCode) end
  local retryable=last=="HTTP request thất bại" or last=="HttpGet thất bại" or (type(statusCode)=="number" and (statusCode==429 or statusCode>=500))
  if not retryable or attempt>=GAME_CONFIG.serverBrowser.RetryMax then break end
  task.wait(math.min(2^(attempt-1),3))
 end
 error(last,0)
end

local function serverList(value)
 if type(value)~="table" then return nil end
 if value.jobId or value.JobId or value.jobID or value.id or value.Id then return {value} end
 if #value>0 then return value end
 local rows={}
 for key,row in pairs(value) do
  if type(row)=="table" then
   local copy={}
   for field,item in pairs(row) do copy[field]=item end
   if not (copy.jobId or copy.JobId or copy.jobID or copy.id or copy.Id) then copy.jobId=key end
   rows[#rows+1]=copy
  end
 end
 return rows
end

local function unwrapServers(decoded,key)
 local candidates={}
 if key and type(decoded)=="table" and decoded[key]~=nil then candidates[#candidates+1]=decoded[key] end
 if type(decoded)=="table" then
  for _,field in ipairs({"data","servers","results","result","items"}) do
   if decoded[field]~=nil then candidates[#candidates+1]=decoded[field] end
  end
  candidates[#candidates+1]=decoded
 end
 for _,candidate in ipairs(candidates) do
  local rows=serverList(candidate)
  if rows then return rows end
 end
 return nil
end

local function read(url,key)
 local decoded=requestJson(url)
 local data=unwrapServers(decoded,key)
 assert(type(data)=="table","Dữ liệu server không phải danh sách")
 return data
end

local function readPublic(url)
 local rows={}
 local cursor=nil
 for page=1,GAME_CONFIG.serverBrowser.MaxPublicPages do
  local pageUrl=url
  if cursor and cursor~="" then pageUrl=pageUrl.."&cursor="..http:UrlEncode(cursor) end
  local decoded=requestJson(pageUrl)
  local data=serverList(decoded.data or decoded) or {}
  for i=1,math.min(#data,100) do
   if type(data[i])=="table" and data[i].id and data[i].id~=game.JobId then rows[#rows+1]=data[i] end
   if #rows>=GAME_CONFIG.serverBrowser.MaxRows then return rows end
  end
  cursor=decoded.nextPageCursor
  if type(cursor)~="string" or cursor=="" then break end
  task.wait(GAME_CONFIG.serverBrowser.PageDelay)
 end
 return rows
end
local function collect(tasks,rev,report)
 local done,errors,closed,byId=0,0,false,{}
 local failures,accepted,rejected={},0,0
 local pools={Q={},RK={},Public={}}
 for _,job in ipairs(tasks) do table.insert(pools[job.src],job) end
 local function worker(pool)
  while not closed and revision==rev do
   local job=table.remove(pool)
   if not job then return end
   local ok,data=pcall(function()
    if job.src=="Public" then return readPublic(job.url) end
    return read(job.url,job.key)
   end)
   if closed or revision~=rev then return end
   if ok and type(data)=="table" then
    local now=os.time()
    for j=1,math.min(#data,2000) do
     local good,r=pcall(normalize,data[j],game.PlaceId,game.JobId,now,job.src)
     if good and r then
      accepted=accepted+1
      local old=byId[r.id]
      if not old or first(r,old) then
       r.label=job.label
       r.query=job.query
       byId[r.id]=r
      end
      if old and old.source~=job.src then byId[r.id].source="Q+RK" end
      else
       rejected=rejected+1
     end
    end
   else
    errors=errors+1
    if #failures<6 then failures[#failures+1]=job.src.." / "..job.label..": "..tostring(data):sub(1,90) end
   end
   done=done+1
   if #pool>0 then task.wait(.2) end
  end
 end
 local deadline=os.clock()+(#tasks>4 and 24 or 12)
 for _,pool in pairs(pools) do
  for n=1,math.min(2,#pool) do task.spawn(worker,pool) end
 end
 while revision==rev and done<#tasks and os.clock()<deadline do
  report(done,#tasks)
  task.wait(.1)
 end
 closed=true
 local rows={}
 for _,r in pairs(byId) do
  if not r.t or os.time()-r.t<=600 then rows[#rows+1]=r end
 end
 table.sort(rows,first)
 return rows,errors,#tasks-done,failures,accepted,rejected
end
local function requests(index,mode)
 local urls={}
 local function add(src,url,d,query)
  urls[#urls+1]={src=src,url=url,key=d.Key,label=d.Label,query=query}
 end
 if mode==4 then
  add("Public",GAME_CONFIG.endpoints.Roblox..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100",{Key="public",Label="Teddy server browser"})
 else
  for i,d in ipairs(EVENT_DEFS) do
   if index==0 or index==i then
    if mode<=2 then add("Q",GAME_CONFIG.endpoints.Quantum..d.Key,d) end
    if mode==1 or mode==3 then
     for _,name in ipairs(realKidTargets[d.Key] or {}) do
      add("RK",GAME_CONFIG.endpoints.RealKid.."?placeId="..game.PlaceId.."&target="..http:UrlEncode(name),d,name)
     end
    end
   end
  end
 end
 return urls
end
local U=UDim2.new
local function refresh(trigger)
 if running then status.Text="Dừng nhiệm vụ trước" return end

 if busy or pending or not screen.Parent then return end
 busy=true
 ui.empty.Text="Đang tìm máy chủ…"
 local rev=revision
 clear()
 local ok,rows,errors,late,failures,accepted,rejected=pcall(function()
  return collect(requests(index,mode),rev,function(n,total)
   status.Text="Đang tải "..n.."/"..total.." • "..modes[mode]
  end)
 end)
 if revision~=rev then busy=false return end
 busy=false
 if not ok then ui.empty.Text="Không tải được danh sách" status.Text="Lỗi tải: "..tostring(rows):sub(1,55) return end
 if low then table.sort(rows,function(a,b)
  if a.count~=b.count then return (a.count or math.huge)<(b.count or math.huge) end
  if a.ping~=b.ping then return (a.ping or math.huge)<(b.ping or math.huge) end
  return first(a,b)
 end) end
 local env=type(getgenv)=="function" and getgenv() or nil
 local hasCallback=type(env)=="table" and type(env[GAME_CONFIG.realKid.ResolverGlobal])=="function"
 local ready,missing={},0
 for _,r in ipairs(rows) do
  if (valid(r.joinId) and r.joinId:lower()~=game.JobId:lower()) or (hasCallback and r.transport=="RealKidToken") then
   ready[#ready+1]=r
  elseif not valid(r.joinId) then
   missing=missing+1
  end
 end
 rows=ready
 latestRows=rows
 ui.heading.Text="Máy chủ  /  "..#rows
 ui.empty.Visible=#rows==0
 ui.empty.Text=(errors+late>0 and "Một số nguồn chưa phản hồi. Thử đổi nguồn hoặc tải lại." or "Chưa tìm thấy máy chủ phù hợp. Hãy chọn sự kiện khác.")
 local summary=#rows.." máy chủ • "..errors.." lỗi • "..late.." quá hạn • "..(accepted or 0).." nhận / "..(rejected or 0).." bỏ"
 if failures and failures[1] then summary=summary.." • "..failures[1] end
 if missing>0 then
  summary=#rows.." máy chủ • "..missing.." mục thiếu UUID"
  if #rows==0 then
   ui.empty.Text="Thiếu UUID cho "..missing.." kết quả. Chưa thể chuyển máy."
   status.Text=summary
   return
  end
 end
 status.Text=summary
 list.CanvasSize=px(0,math.min(#rows,80)*76)
 for n=1,math.min(#rows,80) do
  local r=rows[n]
  local age=r.t and math.max(0,math.floor(os.time()-r.t)).."s" or "?"
  local kind=r.source=="RK" and "RealKid" or r.source=="Q" and "QuantumOnyx" or r.source=="Q+RK" and "Quantum + RealKid" or r.transport=="ServerBrowser" and "Teddy server browser" or "Roblox UUID"
  local meta=(r.count or "?").." người   ·   "..(r.ping and r.ping.."ms" or "ping ?").."   ·   "..age.."   ·   "..kind
  local row,button
  row,button=ui.serverRow(list,n,r.name or r.label,meta,function()
   if pending or busy or latestRows[n]~=r then return end
   if marked then marked.Text="Chọn" end
   chosen=r marked=button button.Text="Đã chọn" button.ADZControlLabel.TextSize=12
   list.Size=U(1,-20,1,-96)
   enterSelected.Text="Vào máy chủ  •  #"..n
   enterSelected.Visible=true
  end)
  row.LayoutOrder=n
 end
 if trigger=="random" or trigger=="least" or trigger=="target" then
  local candidates={}
  for _,r in ipairs(rows) do
   if not seen[r.id] then candidates[#candidates+1]=r end
  end
  if trigger=="least" then
   table.sort(candidates,function(a,b)
    if a.count~=b.count then return (a.count or math.huge)<(b.count or math.huge) end
    if a.ping~=b.ping then return (a.ping or math.huge)<(b.ping or math.huge) end
    return first(a,b)
   end)
  elseif trigger=="random" then
   for i=#candidates,2,-1 do
    local j=math.random(i)
    candidates[i],candidates[j]=candidates[j],candidates[i]
   end
  end
  if candidates[1] then join(candidates[1]) return end
  status.Text="Không có server mới cho mục tiêu đã chọn"
  return
 end
 if trigger and auto then
  local chain,last,count=nil,nil,0
  for _,r in ipairs(rows) do
   if not seen[r.id] and (r.t or mode==4) then
    local candidate={id=r.id,rawId=r.rawId,token=r.token,joinId=r.joinId,transport=r.transport,t=r.t,count=r.count,ping=r.ping,source=r.source,label=r.label,rev=rev}
    if last then last.nextRow=candidate else chain=candidate end
    last=candidate
    count=count+1
    if count==3 then break end
   end
  end
  if chain then join(chain) return end
  status.Text="Chưa có máy phù hợp • "..errors.." lỗi • "..late.." quá hạn"
 end
end
local function label(p,s,y)
 return ui.title(p,s,px(3,y),U(1,-6,0,20),12,rgb(174,191,213))
end
local function field(p,s,y,fn,icon,accent)
 local b=control(p,s,px(0,y),U(1,0,0,43),fn,icon,accent)
 if p==ui.actions then
  b.LayoutOrder=y
  b.Size=y==0 and U(.36,-6,0,45) or y==49 and U(.28,-5,0,45) or U(.36,-5,0,45)
  b.ADZControlLabel.TextXAlignment=Enum.TextXAlignment.Center
  if y==98 then b.ADZControlLabel.TextSize=11 end
  if y==0 then b.ADZControlLabel.Size=U(1,-8,1,0) b.ADZControlLabel.Position=px(4,0) end
 end
 if s=="Auto Hop • Tắt" or s=="Tự tải lại script • Tắt" then
  local pad=b:FindFirstChild("ADZControlLabel")
  if pad then pad.Size=U(1,icon and -108 or -62,1,0) pad.TextSize=12 end
  local track=make("Frame",b,{Position=U(1,-45,.5,-9),Size=px(35,18),BorderSizePixel=0,BackgroundColor3=rgb(45,45,45)})
  local dot=make("Frame",track,{Position=px(3,3),Size=px(12,12),BackgroundColor3=rgb(175,175,185),BorderSizePixel=0})
  for _,v in ipairs({track,dot}) do make("UICorner",v,{CornerRadius=UDim.new(1,0)}) end
  b:GetPropertyChangedSignal("Text"):Connect(function()
   local on=b.Text=="Dừng Auto Hop" or b.Text:find("Bật",1,true)~=nil
   local tween=game:GetService("TweenService")
   tween:Create(track,TweenInfo.new(.25),{BackgroundColor3=on and rgb(61,67,135) or rgb(45,45,45)}):Play()
   tween:Create(dot,TweenInfo.new(.25),{Position=px(on and 20 or 3,3),BackgroundColor3=on and rgb(139,148,255) or rgb(175,175,185)}):Play()
  end)
 end
 return b
end
local interval,nextPoll=30,0
local function save()
 local ok=pcall(function()
  local encoded=http:JSONEncode({speed=preferences.speed,size=preferences.size,glass=preferences.glass,interval=interval,low=low,index=index,mode=mode})
  writefile(prefsFile,encoded)
  assert(readfile(prefsFile)==encoded)
 end)
 return ok
end
if not state and preferences.saved then
 local v=preferences.saved
 if type(v.index)=="number" and v.index%1==0 and v.index>=0 and v.index<=#EVENT_DEFS then index=v.index end
 if modes[v.mode] then mode=v.mode end
 low=v.low==true
end
if preferences.saved and (preferences.saved.interval==60 or preferences.saved.interval==120) then interval=preferences.saved.interval end
local eventButtons,source,toggle={},nil,nil
local eventIcons={"more","boss","boss","moon","moon","island","swords","event","island","factory","clock","server","blade","fruit"}
local function reset()
 revision=revision+1 busy=false auto=false toggle.Text="Auto Hop • Tắt" clear()
 queued=false
 status.Text="Chọn Tải lại để cập nhật"
 ui.empty.Text="Chọn sự kiện hoặc tải lại danh sách."
end
local labels={"Tất cả 13 sự kiện"}
for i,d in ipairs(EVENT_DEFS) do labels[i+1]=d.Label end
local function draw()
 for i,b in ipairs(eventButtons) do
  local active=mode~=4 and i==index+1
  b.BackgroundTransparency=active and .08 or .87
  b.ADZControlLabel.TextColor3=active and rgb(255,255,255) or rgb(200,200,200)
  b.SelectedBar.Visible=active
  b.ADZControlLabel.Font=active and Enum.Font.BuilderSansBold or Enum.Font.BuilderSansMedium
 end
 source.Text="Nguồn: "..providers[mode]
end
for i,text in ipairs(labels) do
 local key=i-1
 local b=control(ui.eventList,key==0 and "Tất cả sự kiện" or text,px(0,0),U(1,-7,0,44),function()
  if running or pending then status.Text="Đang có tác vụ khác" return end
  if ui.eventQuery:IsFocused() then ui.eventQuery:ReleaseFocus() end
  if busy and index==key and mode~=4 then return end
  reset()
  index=key
  if mode==4 then mode=1 end
  draw() save() refresh(false)
 end)
 b.LayoutOrder=i
 local caption=b:FindFirstChild("ADZControlLabel")
 caption.TextSize=12
 caption.Position=px(32,0)
 caption.Size=U(1,-34,1,0)
 caption.TextWrapped=true
 local pic=ui.glyph(b,eventIcons[i],rgb(211,211,221))
 pic.Position=U(0,9,.5,-9) pic.Size=px(18,18)
 local marker=make("Frame",b,{Name="SelectedBar",Position=U(0,2,.5,-7),Size=px(4,14),BackgroundColor3=rgb(88,101,242),BorderSizePixel=0,Visible=false})
 make("UICorner",marker,{CornerRadius=UDim.new(0,2)})
 eventButtons[i]=b
end
ui.eventList.CanvasSize=px(0,#labels*50-6)
ui.eventQuery:GetPropertyChangedSignal("Text"):Connect(function()
 local q=ui.normalizeSearch(ui.eventQuery.Text)
 local count=0
 for i,b in ipairs(eventButtons) do
  local words=labels[i].." "..(i==1 and "all" or EVENT_DEFS[i-1].Key)
  b.Visible=ui.normalizeSearch(words):find(q,1,true)~=nil
  if b.Visible then count=count+1 end
 end
 ui.erase.Visible=ui.eventQuery.Text~=""
 ui.noEvent.Visible=count==0
 ui.eventList.CanvasSize=px(0,math.max(0,count*50-6))
 ui.eventList.CanvasPosition=Vector2.zero
end)
if index>2 and mode~=4 then ui.eventList.CanvasPosition=Vector2.new(0,(index-2)*50) end
label(ui.network,"NGUỒN DỮ LIỆU",0)
source=field(ui.network,"",24,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 ui.choose("Chọn nguồn dữ liệu",providers,mode,function(i)
  reset() mode=i draw() save() refresh(false)
 end)
end,"source")
field(ui.actions,"Tải lại",49,function() refresh(false) end,"refresh",true)
toggle=field(ui.actions,"Auto Hop • Tắt",98,function()
 if running or pending then status.Text="Đang thực hiện tác vụ khác" return end
 if busy and not auto then status.Text="Chờ tải xong rồi bật Auto Hop" return end
 if auto then revision=revision+1 busy=false end
 auto=not auto toggle.Text=auto and "Dừng Auto Hop" or "Auto Hop • Tắt"
 if auto then refresh(true) nextPoll=os.clock()+interval else status.Text="Đã dừng Auto Hop" end
end)
draw()
local moreOrder=0
local function moreButton(text,fn,icon,accent)
 moreOrder=moreOrder+1
 local button=control(ui.moreList,text,px(0,0),U(1,-12,0,43),fn,icon,accent)
 button.LayoutOrder=moreOrder
 return button
end
moreButton("Tải lại danh sách server",function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() ui.showPage(2) refresh(false)
end,"refresh",true)
moreButton("Hop ngẫu nhiên",function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() mode=4 low=false draw() save() ui.showPage(2) refresh("random")
end,"hop",true)
moreButton("Server ít người nhất",function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() mode=4 low=true draw() save() ui.showPage(2) refresh("least")
end,"server")
moreButton("Sao chép Job ID",function()
 local ok=pcall(function() setclipboard(game.JobId) end)
 status.Text=ok and "Đã sao chép Job ID" or "Không hỗ trợ sao chép"
end,"list")
moreButton("Rejoin máy chủ hiện tại",rejoin,"refresh")
moreButton("Xóa nhật ký phiên",ui.clearHistory,"bell")
moreButton("Mở giao diện cài đặt",function() ui.showPage(8) end,"settings")
ui.moreList.CanvasSize=px(0,moreOrder*49)
local sortButton,periodButton,reloadButton

local sorts={"Mới nhất","Ít người nhất"}
sortButton=field(ui.actions,sorts[low and 2 or 1],0,function()
 ui.choose("Thứ tự máy chủ",sorts,low and 2 or 1,function(i)
  low=i==2 sortButton.Text=sorts[i] save() if not running then revision=revision+1 busy=false refresh(false) end
 end)
end)
sortButton.ADZControlLabel.TextSize=12
label(ui.settings,"DỮ LIỆU MÁY CHỦ",0)
field(ui.settings,"Nguồn và phiên",22,function() ui.showPage(1) end,"server")
label(ui.settings,"CHU KỲ AUTO HOP",72)
periodButton=field(ui.settings,interval.." giây",94,function()
 ui.choose("Tần suất quét",{"30 giây","60 giây","120 giây"},interval==30 and 1 or interval==60 and 2 or 3,function(i)
  interval=({30,60,120})[i] nextPoll=os.clock()+interval periodButton.Text=interval.." giây" status.Text=save() and "Đã lưu chu kỳ" or "Đã áp dụng • chưa xác minh lưu"
 end)
end,"refresh")
label(ui.settings,"SAU KHI ĐỔI MÁY CHỦ",145)
reloadButton=field(ui.settings,"Tự tải lại script • Tắt",167,function()
 if queued then status.Text="Đã xếp lệnh tải lại cho lần chuyển tới" return end
 if type(queue)~="function" then status.Text="Thiếu queue_on_teleport • mở lại thủ công" return end
 reload=not reload
 reloadButton.Text=reload and "Tự tải lại script • Bật" or "Tự tải lại script • Tắt"
 status.Text=reload and "Tải lại từ GitHub sau khi hop • Auto Hop sẽ dừng" or "Đã tắt tự tải lại"
end,"hop")
label(ui.settings,"Giữ bộ lọc cho lần chuyển tiếp theo.",219)
field(ui.settings,"Lưu cấu hình ngay",250,function()
 status.Text=save() and "Đã lưu cấu hình" or "Đã áp dụng • chưa xác minh lưu"
end,"task",true)
local function preference(key,name,y,values,names,icon)
 local function current()
  for i,n in ipairs(values) do if n==preferences[key] then return i end end
  return 2
 end
 local button
 button=field(ui.appearance,name.." • "..names[current()],y,function()
  ui.choose(name,names,current(),function(i)
   preferences[key]=values[i]
   button.Text=name.." • "..names[i]
   ui.resize()
   local ok=save()
   status.Text=ok and "Đã lưu giao diện" or "Đã áp dụng • chưa xác minh lưu"
  end)
 end,icon)
end
label(ui.appearance,"GIAO DIỆN",0)
preference("size","Kích thước",22,{.8,.9,1},{"80%","90%","100%"},"event")
preference("glass","Nền kính",75,{.06,.19,.32},{"Đậm","Vừa","Trong"},"source")
preference("speed","Chuyển động",128,{.65,1,1.3},{"Nhanh","Vừa","Chậm"},"auto")
field(ui.appearance,"Thu gọn về logo",181,ui.fold,"hide")
field(ui.appearance,"Khôi phục giao diện mặc định",235,function()
 preferences.speed,preferences.size,preferences.glass=1,1,.06
 ui.resize()
 status.Text=save() and "Đã khôi phục giao diện" or "Đã áp dụng • chưa xác minh lưu"
end,"refresh")
local function note(p,text,y,h)
 local t=ui.title(p,text,px(4,y),U(1,-8,0,h),13,rgb(190,202,219))
 t.TextWrapped=true t.Font=Enum.Font.BuilderSansMedium
 return t
end
note(ui.network,"QuantumOnyx quét đủ 13 event endpoint; RealKid dùng query riêng theo bảng target của RealKid Hop. Server công khai dùng danh sách Roblox và ưu tiên ReplicatedStorage.__ServerBrowser như Teddy.",73,74)
field(ui.network,"Mở Auto Hop",156,function() ui.showPage(2) end,"search",true)
field(ui.network,"Hop mục tiêu ngay",203,function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() refresh("target")
end,"hop",true)
label(ui.shortcuts,"TRUY CẬP NHANH",0)
field(ui.shortcuts,"Sao chép Job ID",24,function()
 local ok=pcall(function() setclipboard(game.JobId) end)
 status.Text=ok and "Đã sao chép" or "Không hỗ trợ sao chép"
end,"list")
field(ui.shortcuts,"Server ít người",80,function()
 if running or pending then return end
 reset() mode=4 low=true sortButton.Text=sorts[2] draw() save() ui.showPage(2) refresh(false)
end,"server")
field(ui.shortcuts,"Chọn sự kiện",136,function() ui.showPage(2) end,"search")
field(ui.shortcuts,"Chọn server từ kết quả",192,function()
 if #latestRows==0 then status.Text="Chưa có kết quả server để chọn" return end
 local snapshot=latestRows
 local choices={}
 for _,row in ipairs(latestRows) do
  choices[#choices+1]=tostring(row.label or "Server").." • "..tostring(row.count or "?").." người • "..row.id:sub(1,8)
 end
 ui.choose("Kết quả server",choices,1,function(i)
  local row=latestRows==snapshot and snapshot[i]
  if not row then status.Text="Kết quả server đã thay đổi" return end
  reset() join(row)
 end)
end,"list")
label(ui.info,"MÁY CHỦ HIỆN TẠI",0)
note(ui.info,"Place ID   "..tostring(game.PlaceId).."\n"..tostring(game.JobId),22,64)
field(ui.info,"Sao chép Job ID",94,function()
 local ok=pcall(function() setclipboard(game.JobId) end)
 status.Text=ok and "Đã sao chép Job ID" or "Không hỗ trợ sao chép"
end,"source")
field(ui.info,"Tìm server ít người",149,function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() mode=4 low=true sortButton.Text=sorts[2] draw() save() ui.showPage(2) refresh(false)
end,"hop")
field(ui.info,"Rejoin server",204,rejoin,"refresh")
label(ui.jobBox,"HOP THỦ CÔNG",0)
local entry=make("TextBox",ui.jobBox,{Position=px(0,24),Size=U(1,0,0,69),PlaceholderText="Dán Job ID vào đây",ClearTextOnFocus=false,Text="",TextWrapped=true,TextSize=14,Font=Enum.Font.BuilderSansMedium,BackgroundColor3=rgb(32,32,34),TextColor3=rgb(239,243,252),BorderSizePixel=0})
make("UICorner",entry,{CornerRadius=UDim.new(0,12)})
field(ui.jobBox,"Vào máy chủ",105,function()
 local id=entry.Text:match("^%s*(.-)%s*$"):lower()
 if not valid(id) then status.Text="Job ID không hợp lệ" return end
 if id==game.JobId:lower() then status.Text="Bạn đang ở máy chủ này" return end
 if running or pending then status.Text="Đang có tác vụ khác" return end
  reset() join({id=id,joinId=id,transport="ServerBrowser"})
end,"play",true)
field(ui.jobBox,"Hop ngẫu nhiên",153,function()
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() mode=4 low=false draw() save() refresh("random")
end,"hop",true)
note(ui.jobBox,"Dùng Job ID của server cùng Sea. Auto Hop sẽ dừng khi bạn vào thủ công.",204,44)
label(ui.battle,"BOSS GẦN NHÂN VẬT",0)
note(ui.battle,"Dùng vũ khí đã chọn trong phạm vi 12 stud. Chế độ này dừng khi bạn bắt đầu nhiệm vụ.",24,72)
local selectedBoss="Tất cả"
local bossNames={"Tất cả","Rip Indra","Dough King","Longma","Urban","Deandre","Diablo","Factory Core","Core"}
local bossButton
bossButton=field(ui.battle,"Chọn boss: Tất cả",108,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 ui.choose("Chọn boss",bossNames,table.find(bossNames,selectedBoss),function(i)
  selectedBoss=bossNames[i]
  bossButton.Text="Chọn boss: "..selectedBoss
  status.Text="Đã chọn "..selectedBoss
 end)
end,"boss")
field(ui.battle,"Tìm boss đã chọn",162,function()
 if not running and not pending then
  reset() mode=1
  index=(selectedBoss=="Rip Indra" and 1) or (selectedBoss=="Dough King" and 2) or 0
  draw() save() ui.showPage(2) refresh(false)
 end
end,"event")
field(ui.battle,"Mở Lấy vật phẩm",216,function() ui.showPage(5) end,"task")
local selected,weaponButton,combatButton
local enabled=false
local bosses={["rip_indra"]=true,["rip_indra True Form"]=true,["Dough King"]=true,Longma=true,Urban=true,Deandre=true,Diablo=true,["Factory Core"]=true,Core=true}
local function tools()
 local names={}
 local found={}
 for _,folder in pairs({me.Character,me:FindFirstChildOfClass("Backpack")}) do
  if folder then
   for _,item in ipairs(folder:GetChildren()) do
    if item:IsA("Tool") and not found[item.Name] then
     found[item.Name]=item
     names[#names+1]=item.Name
    end
   end
  end
 end
 table.sort(names)
 return names,found
end
local inventoryNonce=0
local inventorySnapshot,redrawItems
local round=ui.round
local gold,pale=rgb(186,193,255),rgb(255,255,255)
local function renderInventory(items)
 for _,child in ipairs(ui.inventoryList:GetChildren()) do
  if child:IsA("Frame") then child:Destroy() end
 end
 local rows={}
 if type(items)=="table" then
  for _,item in pairs(items) do
   if type(item)=="table" and type(item.Name)=="string" and #item.Name>0 and #item.Name<=128 then
    rows[#rows+1]=item
   end
  end
 end
 table.sort(rows,function(a,b) return a.Name:lower()<b.Name:lower() end)
 for i,item in ipairs(rows) do
  local row=round(make("Frame",ui.inventoryList,{Size=U(1,-6,0,52),BackgroundColor3=rgb(30,30,32),BackgroundTransparency=.01,BorderSizePixel=0,LayoutOrder=i}),10)
  make("UIStroke",row,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=rgb(60,60,60),Transparency=.58,Thickness=1})
  local mark=round(make("Frame",row,{Position=px(10,10),Size=px(30,30),BackgroundColor3=rgb(23,23,24),BorderSizePixel=0}),9)
  local icon=ui.glyph(mark,item.Type=="Sword" and "blade" or "item",gold)
  icon.Position=px(4,4)
  local name=ui.title(row,item.Name,px(50,7),U(1,-64,0,19),13,pale)
  name.TextTruncate=Enum.TextTruncate.AtEnd
  local meta={}
  local itemType=item.Type or item.type or item.ItemType
  local count=item.Count or item.count
  local mastery=item.Mastery or item.MasteryLevel
  if itemType then meta[#meta+1]=tostring(itemType) end
  if count then meta[#meta+1]="x"..tostring(count) end
  if mastery then meta[#meta+1]="Mastery "..tostring(mastery) end
  local detail=ui.title(row,#meta>0 and table.concat(meta," • ") or "Đã có trong kho",px(50,29),U(1,-64,0,16),11,rgb(165,181,205))
  detail.TextTruncate=Enum.TextTruncate.AtEnd
 end
 ui.inventoryStatus.Text=#rows==0 and "Không đọc được vật phẩm hoặc kho đang trống" or (#rows.." vật phẩm đã đọc từ getInventory")
 ui.inventoryList.CanvasSize=px(0,#rows*58)
end
local function loadInventory()
 inventorySnapshot=nil
 if redrawItems then redrawItems() end
 inventoryNonce=inventoryNonce+1
 local token=inventoryNonce
 ui.inventoryStatus.Text="Đang đọc kho đồ…"
 local comm=getCommF()
 if not comm then ui.inventoryStatus.Text="Thiếu ReplicatedStorage.Remotes.CommF_" return end
 local ok,result=pcall(function() return comm:InvokeServer("getInventory") end)
 if token~=inventoryNonce then return end
 if not ok then ui.inventoryStatus.Text="getInventory thất bại: "..tostring(result):sub(1,70) return end
 if type(result)~="table" then ui.inventoryStatus.Text="getInventory trả về dữ liệu không hợp lệ" return end
 inventorySnapshot={}
 for _,v in pairs(result) do
  if type(v)=="table" and type(v.Name)=="string" then inventorySnapshot[v.Name]=v end
 end
 renderInventory(result)
 if redrawItems then redrawItems() end
end
field(ui.gear,"Tải lại kho vật phẩm",207,loadInventory,"refresh",true)
task.spawn(function()
 task.wait(.5)
 if screen.Parent then loadInventory() end
end)
label(ui.gear,"VŨ KHÍ ĐANG DÙNG",0)
note(ui.gear,"Chọn một trang bị từ túi đồ hoặc nhân vật. Trang bị được dùng chung cho mục Vật phẩm.",77,67)
weaponButton=field(ui.gear,"Chọn vũ khí",24,function()
 local names,items=tools()
 if #names==0 then status.Text="Không tìm thấy vũ khí trong túi" return end
 ui.choose("Chọn trang bị",names,table.find(names,selected),function(i)
  local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
  local item=items[names[i]]
  if not h or h.Health<=0 or not item.Parent then status.Text="Cần chọn lại trang bị" return end
  selected=names[i] weaponButton.Text=selected h:EquipTool(item)
 end)
end,"blade")
combatButton=field(ui.gear,"Boss gần: tắt",150,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 if not enabled and not selected then status.Text="Chọn vũ khí trước" return end
 enabled=not enabled
 combatButton.Text=enabled and "Đợi boss" or "Boss gần: tắt"
 ui.bossStatus.Text=enabled and "Đang theo dõi "..selectedBoss or "Đã tắt săn boss"
end,"boss")
local function tickBoss()
 local char=me.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local h=char and char:FindFirstChildOfClass("Humanoid")
 local enemies=workspace:FindFirstChild("Enemies")
 if not root or not h or h.Health<=0 or not enemies or pending then combatButton.Text="Đợi boss" return end
 if not selected or selected=="" then combatButton.Text="Chọn vũ khí trước" return end
 local tool=char:FindFirstChild(selected)
 if not tool then
  local bag=me:FindFirstChildOfClass("Backpack")
  local stored=bag and bag:FindFirstChild(selected)
  if stored and stored:IsA("Tool") then h:EquipTool(stored) tool=stored end
 end
 if not tool or not tool:IsA("Tool") then combatButton.Text="Trang bị "..tostring(selected) return end
 local target,targetDistance=nil,math.huge
 for _,mob in ipairs(enemies:GetChildren()) do
  if bosses[mob.Name] and (selectedBoss=="Tất cả" or selectedBoss==mob.Name or (selectedBoss=="Rip Indra" and (mob.Name=="rip_indra" or mob.Name=="rip_indra True Form"))) then
   local part=mob:FindFirstChild("HumanoidRootPart")
   local life=mob:FindFirstChildOfClass("Humanoid")
   if part and life and life.Health>0 then
    local distance=(root.Position-part.Position).Magnitude
    if distance<targetDistance then target,targetDistance=mob,distance end
   end
  end
 end
 if not target then combatButton.Text="Đợi "..selectedBoss return end
 local part=target:FindFirstChild("HumanoidRootPart")
 if targetDistance>12 then
  h:MoveTo(part.Position+Vector3.new(0,8,0))
  combatButton.Text="Tới "..target.Name
  return
 end
 combatButton.Text=target.Name
 if tool.Enabled then tool:Activate() end
end
task.spawn(function()
 while screen.Parent do
  if enabled and not pcall(tickBoss) then enabled=false combatButton.Text="Boss: lỗi" end
  ui.bossStatus.Text=enabled and combatButton.Text or (combatButton.Text=="Boss: lỗi" and "Boss: lỗi" or "Đã tắt săn boss")
  task.wait(.4)
 end
end)

-- Quest names and checks: andepzai_hop.lua, 01_RealKidHub, 09_RealKidHop,
-- Banana hub and the 650739-byte Lua in the supplied archive. Remote behavior
-- remains runtime-checked because the supplied references target changing game data.
local jobs={"V2 → V3","Gạt cần","Yama","Tushita","CDK","Soul Guitar"}
local choice,epoch=3,0
local start
local function stopJob(msg)
 epoch=epoch+1
 running=false
 start.Text="Bắt đầu nhiệm vụ"
 status.Text=msg
 local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 if h then h:Move(Vector3.zero) end
end
local function worker(token,job)
 local timers,inventory,steps={},{},{}
 local function active()
  return running and token==epoch and screen.Parent and not pending
 end
 local function check()
  if not active() then error("Đã dừng",0) end
 end
 local function due(key,seconds)
  if timers[key] and os.clock()<timers[key] then return false end
  timers[key]=os.clock()+seconds
  return true
 end
 local function call(...)
  check()
  local comm=getCommF()
  if not comm then error("Thiếu ReplicatedStorage.Remotes.CommF_",0) end
  local args={...}
  local ok,result=pcall(function() return comm:InvokeServer(table.unpack(args)) end)
  if not ok then error("CommF_ thất bại: "..tostring(result),0) end
  check()
  return result
 end
 local function once(key,delay,...)
  if due(key,delay) then call(...) end
 end
 local function ensureSea(target)
  local sea=currentSea()
  if sea==target then return true end
  if target=="Sea2" then
   if due("travel-sea2",25) then call("TravelDressrosa") end
   return false,"Đang chuyển tới Sea 2"
  end
  if target=="Sea3" then
   if sea=="Sea2" then
    if due("travel-sea3",25) then call("TravelZou") end
    return false,"Đang chuyển tới Sea 3"
   end
   if sea=="Unknown" then
    if due("travel-sea2-first",25) then call("TravelDressrosa") end
    return false,"Đang qua Sea 2 trước khi tới Sea 3"
   end
  end
  return false,"Không xác định được Sea hiện tại"
 end
 local function held(name)
  local bag=me:FindFirstChildOfClass("Backpack")
  local character=me.Character
  return (character and character:FindFirstChild(name)) or (bag and bag:FindFirstChild(name))
 end
 local function has(name) return inventory[name] or held(name) end
 local function equip(name)
  local item=name and held(name)
  local character,root,humanoid=characterState()
  if not item or not item:IsA("Tool") or not humanoid then return end
  if item.Parent~=character then humanoid:EquipTool(item) end
  return item
 end
 local function near(pos,range)
  if typeof(pos)~="Vector3" then return false end
  local character,root,humanoid=characterState()
  if not character then return false end
  if (root.Position-pos).Magnitude<=range then return true end
  humanoid:MoveTo(pos)
  return false
 end
 local function fight(names,avoid)
  local enemies=workspace:FindFirstChild("Enemies")
  local character,root,humanoid=characterState()
  if not enemies or not character then return "Đợi nhân vật và quái tải xong" end
  local best,dist=nil,math.huge
  for _,m in ipairs(enemies:GetChildren()) do
   local h=m:FindFirstChildOfClass("Humanoid")
   local p=m:FindFirstChild("HumanoidRootPart")
   if p and h and h.Health>0 and (type(names)=="function" and names(m) or type(names)=="table" and names[m.Name]) then
    local d=(p.Position-root.Position).Magnitude
    if d<dist then best,dist=m,d end
   end
  end
  if not best then return nil end
  local approach=avoid and Vector3.new(0,18,0) or Vector3.new(0,8,0)
  if not near(best.HumanoidRootPart.Position+approach,avoid and 6 or 5) then return "Đang tới "..best.Name end
  local weapon=equip(selected)
  if not weapon then return "Chọn vũ khí đang có trong túi" end
  if weapon.Enabled then weapon:Activate() end
  return "Đang đánh "..best.Name
 end
 local function interact(obj,label)
  if not obj then return "Chưa thấy "..label end
  local p=obj:IsA("ProximityPrompt") and obj or obj:FindFirstChildWhichIsA("ProximityPrompt",true)
  local click=obj:IsA("ClickDetector") and obj or obj:FindFirstChildWhichIsA("ClickDetector",true)
  local part=(p or click or obj):FindFirstAncestorWhichIsA("BasePart") or (obj:IsA("BasePart") and obj) or obj:FindFirstChildWhichIsA("BasePart",true)
  if not part then return "Thiếu vị trí "..label end
  if not near(part.Position,math.min(5,p and p.MaxActivationDistance or 5)) then return "Tới "..label end
  if p and p.Enabled then
   if type(fireproximityprompt)=="function" then
    local ok=pcall(fireproximityprompt,p)
    if not ok then return "Không kích hoạt được "..label end
   else
    p:InputHoldBegin()
    task.wait(p.HoldDuration+.1)
    p:InputHoldEnd()
   end
   check()
  elseif click and type(fireclickdetector)=="function" then fireclickdetector(click)
  else return "Cần tương tác tay: "..label end
  return "Đã tương tác "..label,true
 end
 local function race()
  local inSea2,seaMessage=ensureSea("Sea2")
  if not inSea2 then return false,seaMessage end
  local v3=tonumber(call("Wenlocktoad","1"))
  if v3==-2 then return true end
  local v2=tonumber(call("Alchemist","1"))
  if v2==0 then
   if not near(GAME_CONFIG.locations.Alchemist,8) then return false,"Đang tới Alchemist" end
   once("v2",8,"Alchemist","2")
   return false,"Nhận nhiệm vụ V2"
  end
  if v2==1 then
   for i=1,2 do
    local f=workspace:FindFirstChild("Flower"..i)
    if not held("Flower "..i) and f and f.Transparency<1 then
     near(f.Position,1) return false,"Nhặt Flower "..i
    end
   end
   if not held("Flower 3") then return false,fight({["Swan Pirate"]=true}) or "Đợi Swan Pirate" end
   return false,"Đợi hoa đỏ hoặc xanh xuất hiện"
  end
  if v2==2 then once("submit2",12,"Alchemist","3") return false,"Đang nộp hoa V2" end
  if v2~=-2 then return false,"Chưa đủ điều kiện V2 • "..tostring(v2) end
  if v3==0 then
   if not near(GAME_CONFIG.locations.Arowe,8) then return false,"Đang tới Arowe" end
   once("v3",8,"Wenlocktoad","2")
   return false,"Nhận nhiệm vụ V3"
  end
  if v3==1 or v3==2 then
   if v3==2 then once("submit3",12,"Wenlocktoad","3") return false,"Đang nộp nhiệm vụ V3" end
   local raceName=me.Data.Race.Value
   if raceName=="Human" then return false,fight({Diamond=true,Jeremy=true,Fajita=true}) or "Tìm Diamond, Jeremy, Fajita" end
   if raceName=="Mink" then
    local chest=workspace:FindFirstChild("Chest1") or workspace:FindFirstChild("Chest2") or workspace:FindFirstChild("Chest3")
    if chest and chest:IsA("BasePart") then near(chest.Position,1) return false,"Đang tới rương" end
   end
   if raceName=="Fishman" then return false,fight({["Fishman Raider"]=true,["Fishman Captain"]=true}) or "Tìm Fishman Raider hoặc Fishman Captain" end
   if raceName=="Cyborg" then return false,"Cyborg V3 cần trái vật lý • chọn trái trong túi rồi xác nhận lại" end
   if raceName=="Skypiea" or raceName=="Ghoul" then return false,"Tộc "..raceName.." cần bước tương tác người chơi • chưa có dữ liệu an toàn để tự động hóa" end
   return false,"Cần hoàn thành thử thách V3: "..raceName
  end
  return false,"Chưa nhận được nhiệm vụ V3 • "..tostring(v3)
 end
 local function lever()
  local stage=tonumber(call("RaceV4Progress","Check"))
  local action=({[1]="Begin",[2]="Teleport",[3]="Continue"})[stage]
  if action then once(action,8,"RaceV4Progress",action) return "Temple • "..action end
  local map=workspace:FindFirstChild("Map")
  if not map then return "Đang chờ Map tải xong" end
  local temple=map:FindFirstChild("Temple of Time") or map:FindFirstChild("TempleOfTime")
  if not temple then return "Chưa tải Temple of Time • kiểm tra Blue Gear" end
  local msg,hit=interact(temple:FindFirstChild("LeverPrompt",true) or temple:FindFirstChild("Lever",true),"cần gạt")
  if hit then stopJob("Đã tương tác • kiểm tra cần trong game") end
  return msg
 end
 local function yama()
  local n=tonumber(call("EliteHunter","Progress"))
  if not n then return "Không đọc được EliteHunter" end
  if n>=30 then
   local katana=workspace:FindFirstChild("SealedKatana",true)
   if not katana then near(Vector3.new(5251.9,17.2,453.6),5) return "Tới thác Yama" end
   return interact(katana,"Sealed Katana")
  end
  once("elite",15,"EliteHunter")
  return n.."/30 • "..(fight({Diablo=true,Deandre=true,Urban=true}) or "Đợi Elite Hunter")
 end
 local function tushita()
  local p=call("TushitaProgress")
  if type(p)~="table" then return "Không đọc được TushitaProgress" end
  if p.OpenedDoor then return fight({Longma=true}) or "Đợi Longma" end
  if equip("Holy Torch") then
   if type(p.Torches)~="table" then return "Thiếu trạng thái đuốc" end
   for i=1,5 do
    if not p.Torches[i] then call("TushitaProgress","Torch",i) return "Thắp đuốc "..i.."/5" end
   end
   return "Đợi cửa Longma mở"
  end
  local enemies=workspace:FindFirstChild("Enemies")
  if not enemies then return "Đang chờ Enemies tải xong" end
  if not (enemies:FindFirstChild("rip_indra") or enemies:FindFirstChild("rip_indra True Form")) then return "Đợi Rip Indra" end
  local map=workspace:FindFirstChild("Map")
  if not map then return "Đang chờ Map tải xong" end
  local w=map:FindFirstChild("Waterfall",true)
  local box=w and w:FindFirstChild("Hitbox",true)
  near(box and box.Position or Vector3.new(5713.5,38.4,255.2),1)
  return "Đến thác lấy Holy Torch"
 end
 local function cdk()
  if not has("Yama") then return yama() end
  if not has("Tushita") then return tushita() end
  for _,name in ipairs({"Yama","Tushita"}) do
   local item=inventory[name]
   local mastery=item and tonumber(item.Mastery or item.MasteryLevel)
   if mastery and mastery<350 then return name.." • cần luyện đủ 350 mastery" end
  end
  local p=call("CDKQuest","Progress")
  if type(p)~="table" then return "Không đọc được CDKQuest" end
  local good,evil=tonumber(p.Good),tonumber(p.Evil)
  if not good or not evil then return "Thiếu Good/Evil" end
  if good==3 and evil==3 then
   return fight({["Cursed Skeleton Boss"]=true}) or (function() once("boss",15,"CDKQuest","StartTrial","Boss") return "Đợi Cursed Skeleton Boss" end)()
  end
  local side=(good<0 or evil==3) and "Good" or "Evil"
  local stage=side=="Good" and good or evil
  if p.Finished==nil then once("door",15,"CDKQuest","OpenDoor") return "Kiểm tra cửa CDK" end
  if stage>=0 then once("trial",10,"CDKQuest","StartTrial",side) return "Bắt đầu "..side end
  if side=="Evil" then
   if stage==-3 then return fight({["Forest Pirate"]=true},true) or "Tìm Forest Pirate" end
   if stage==-4 then return fight(function(m) return m:FindFirstChild("HazeESP") end) or "Tìm quái có HazeESP" end
   if stage==-5 then
   local map=workspace:FindFirstChild("Map")
   if map and map:FindFirstChild("HellDimension") then return fight({["Reborn Skeleton"]=true,["Living Zombie"]=true,["Demonic Soul"]=true,["Posessed Mummy"]=true}) or "Thắp đuốc Hell Dimension" end
    return fight({["Soul Reaper"]=true},true) or "Cần triệu hồi Soul Reaper"
   end
  elseif stage==-3 then
   local ports={Vector3.new(-4602.51,16.45,-2881),Vector3.new(-9530.76,7.25,-8375.51),Vector3.new(4001.19,10.09,-2654.86)}
   local k=steps.port or 1
   if near(ports[k],5) then
    local npcs=workspace:FindFirstChild("NPCs")
    if not npcs then return "Đang chờ NPCs tải xong" end
    for _,npc in ipairs(npcs:GetChildren()) do
     if npc.Name=="Luxury Boat Dealer" and (npc:GetPivot().Position-ports[k]).Magnitude<35 then
      call("CDKQuest","BoatQuest",npc,"Check") call("CDKQuest","BoatQuest",npc)
      steps.port=k%3+1 break
     end
    end
   end
   return "Luxury Boat Dealer "..k.."/3"
  elseif stage==-4 then return "Đợi Pirate Raid tại Castle on the Sea"
  elseif stage==-5 then return fight({["Cake Queen"]=true}) or "Kiểm tra Heaven Dimension và đuốc" end
  return "CDK "..side.." • "..stage
 end
 local function guitar()
  local p=call("GuitarPuzzleProgress","Check")
  if p==nil then
   if near(Vector3.new(-8655.0166,141.3167,6160.0225),6) and due("pray",20) then
    call("gravestoneEvent",2) call("gravestoneEvent",2,true)
   end
   return "Đến bia mộ • cần Full Moon"
  end
  if type(p)~="table" then return "Không đọc được GuitarPuzzleProgress" end
  local map=workspace:FindFirstChild("Map")
  local castle=map and map:FindFirstChild("Haunted Castle")
  if not castle then return "Cần tới Haunted Castle" end
  if p.Swamp==false then return fight({["Living Zombie"]=true}) or "Đầm lầy • cần hạ đồng thời sáu zombie" end
  if p.Gravestones==false then
   for i=7,1,-1 do
    local side=(i==1 or i==2 or i==4) and "Right" or "Left"
    local placard=castle:FindFirstChild("Placard"..i)
    local part=placard and placard:FindFirstChild(side)
    local indicator=part and part:FindFirstChild("Indicator")
    if not part or not indicator then return "Thiếu dữ liệu bia mộ "..i end
    if tostring(indicator.BrickColor)~="Pearl" then return interact(part,"Bia "..i.." "..side) end
   end
   return "Đợi xác nhận bia mộ"
  end
  if p.Ghost==false then
   once("ghost",8,"GuitarPuzzleProgress","Ghost")
   once("ghost2",8,"GuitarPuzzleProgress","Ghost",true)
   return "Gặp Ghost"
  end
  if p.Trophies==false then
   local mapping={[1]=1,[3]=2,[4]=3,[7]=4,[10]=5}
   local tablet=castle:FindFirstChild("Tablet")
   local trophyRoot=castle:FindFirstChild("Trophies")
   local quest=trophyRoot and trophyRoot:FindFirstChild("Quest")
   if not tablet or not quest then return "Thiếu dữ liệu bảng hoặc trophy" end
   for i=1,10 do
    local segment=tablet:FindFirstChild("Segment"..i)
    local trophy=mapping[i] and quest:FindFirstChild("Trophy"..mapping[i])
    local handle=trophy and trophy:FindFirstChild("Handle")
    local line=segment and segment:FindFirstChild("Line")
    if not segment or not line then return "Thiếu dữ liệu bảng "..i end
    local angle=handle and handle.Rotation.Z or 0
    if math.abs((line.Rotation.Z-angle+180)%360-180)>1 then return interact(segment,"Bảng "..i) end
   end
   return "Đợi xác nhận bảng"
  end
  if p.Pipes==false then
   local order={3,4,4,4,6,6,6,8,10,10,10}
   local k=steps.pipe or 1
   if not order[k] then return "Kiểm tra màu sàn • mẫu ban đầu có thể khác" end
   local lab=castle:FindFirstChild("Lab Puzzle")
   local colorFloor=lab and lab:FindFirstChild("ColorFloor")
   local model=colorFloor and colorFloor:FindFirstChild("Model")
   local part=model and model:FindFirstChild("Part"..order[k])
   if not part then return "Thiếu dữ liệu sàn "..k.."/11" end
   local msg,hit=interact(part,"Sàn "..k.."/11")
   if hit then steps.pipe=k+1 end
   return msg
  end
  if p.Swamp and p.Gravestones and p.Ghost and p.Trophies and p.Pipes then
   if due("buy",20) then call("soulGuitarBuy",true) call("soulGuitarBuy") end
   return "Đợi Guitar • kiểm tra nguyên liệu"
  end
  return "Thiếu dữ liệu câu đố"
 end
 local function tick()
  local c=me.Character
  if not c or not c:FindFirstChild("HumanoidRootPart") or not c:FindFirstChild("Humanoid") or c.Humanoid.Health<=0 then return "Đợi hồi sinh" end
  if job<=2 then
   local ready,msg=race()
   if not ready then return msg end
   if job==1 then stopJob("Đã xác nhận V3") return end
  end
  if job==2 then
   local inSea3,seaMessage=ensureSea("Sea3")
   if not inSea3 then return seaMessage end
   return lever()
  end
  local inSea3,seaMessage=ensureSea("Sea3")
  if not inSea3 then return seaMessage end
  if due("inventory",6) then
   local items=call("getInventory")
   if type(items)~="table" then timers.inventory=nil return "Chưa đọc được kho đồ" end
   inventory={}
   for _,item in pairs(items) do
    if type(item)=="table" and item.Name then inventory[item.Name]=item end
   end
  end
  local target=({[3]="Yama",[4]="Tushita",[5]="Cursed Dual Katana",[6]="Soul Guitar"})[job]
  if has(target) or (job==6 and has("Skull Guitar")) then stopJob("Đã có "..target) return end
  return ({[3]=yama,[4]=tushita,[5]=cdk,[6]=guitar})[job]()
 end
 while active() do
  local ok,msg=pcall(tick)
  if not active() then return end
  if not ok then stopJob("Lỗi "..jobs[job].." • "..tostring(msg):sub(-63)) return end
  status.Text=msg or jobs[job]
  task.wait(job<=2 and 3 or 1.2)
 end
end
local descriptions={
 "Sea 2   •   Nâng tộc\n\n1. Nhận nhiệm vụ Alchemist và nhặt ba hoa.\n2. Nộp hoa, gặp Wenlocktoad.\n3. Hoàn thành thử thách riêng của tộc.\nMột số tộc cần thao tác tay.",
 "Sea 3   •   Temple of Time\n\n1. Kiểm tra V3 và tiến độ đền.\n2. Chuẩn bị Blue Gear trên đảo Mirage.\n3. Tìm và tương tác với cần gạt.\nKiểm tra lại kết quả trong đền.",
 "Sea 3   •   Kiếm Yama\n\n1. Chọn vũ khí và nhận Elite Hunter.\n2. Săn Diablo, Deandre hoặc Urban đến 30 lượt.\n3. Đến thác nước, rút Sealed Katana.",
 "Sea 3   •   Kiếm Tushita\n\n1. Tìm máy chủ có Rip Indra.\n2. Lấy Holy Torch và thắp 5 đuốc.\n3. Qua cửa, hạ Longma và kiểm tra kho.",
 "Sea 3   •   Cursed Dual Katana\n\n1. Lấy Yama và Tushita, luyện mỗi kiếm lên 350 mastery.\n2. Làm thử thách Good và Evil.\n3. Hạ Cursed Skeleton Boss.\nMột số thử thách cần thao tác tay.",
 "Sea 3   •   Soul Guitar / Skull Guitar\n\n1. Cầu nguyện vào đêm trăng tròn.\n2. Hạ đồng thời 6 zombie, giải bia mộ.\n3. Gặp Ghost, chỉnh bảng và màu sàn.\n4. Kiểm tra vật liệu trước khi chế tạo."
}
local hints={0,5,6,1,11,3}
local related
do
 local entries={}
 local icons={"race","lever","blade","torch","dual","music"}
 local names={"Nâng tộc V2 → V3","Gạt cần đền thời gian","Yama","Tushita","Cursed Dual Katana","Soul Guitar"}
 local function paint()
  for i,button in pairs(entries) do
   button.BackgroundTransparency=i==choice and .02 or .57
   button.ADZControlLabel.TextColor3=i==choice and pale or rgb(185,185,185)
   button.FocusMark.Visible=i==choice
  end
  ui.itemTitle.Text=names[choice]
  ui.steps.Text=descriptions[choice]
  local v=inventorySnapshot and (inventorySnapshot[names[choice]] or (choice==6 and inventorySnapshot["Skull Guitar"]))
  local line=choice<3 and "Tiến độ kiểm tra khi bắt đầu" or not inventorySnapshot and "Kho chưa xác nhận" or v and "Đã có trong kho" or "Không thấy trong kho vừa tải"
  if v and (v.Mastery or v.MasteryLevel) then line=line.."  •  Mastery "..tostring(v.Mastery or v.MasteryLevel) end
  ui.owned.Text=line
  related.Text=choice==5 and "Kiểm tra Yama và Tushita" or choice==1 and "Xem máy chủ" or "Tìm  •  "..labels[hints[choice]+1]
 end
 redrawItems=paint
 label(ui.goals,"   LẤY VẬT PHẨM   /   NHIỆM VỤ",5)
 related=control(ui.detail,"",U(0,12,1,-100),U(1,-24,0,41),function()
  if running or pending then status.Text="Đang có tác vụ khác" return end
  if choice==5 then
   loadInventory()
   if choice~=5 then return end
   if not inventorySnapshot then status.Text=ui.inventoryStatus.Text return end
   local function info(name)
    local v=inventorySnapshot[name]
    return name.." • "..(v and ("Mastery "..tostring(v.Mastery or v.MasteryLevel or "?")) or "Không thấy trong kho")
   end
   ui.steps.Text=info("Yama").."\n"..info("Tushita").."\n\n"..descriptions[5]
   ui.guide.CanvasPosition=Vector2.zero
   return
  end
  ui.eventQuery.Text=""
  reset() index=hints[choice] mode=1 draw() save() ui.showPage(2) refresh(false)
 end,"search")
 for order,id in ipairs({3,4,5,6,1,2}) do
  local key=id
  local b=control(ui.catalog,names[key],px(0,0),U(1,-10,0,44),function()
   if running then status.Text="Dừng nhiệm vụ trước khi đổi mục" return end
   choice=key paint() ui.guide.CanvasPosition=Vector2.zero status.Text=names[key]
  end,icons[key])
  b.LayoutOrder=order
  make("Frame",b,{Name="FocusMark",Position=U(1,-6,.5,-11),Size=px(4,16),BorderSizePixel=0,BackgroundColor3=rgb(88,101,242)})
  entries[key]=b
 end
 control(ui.goals,"Vũ khí",U(0,6,1,-49),U(.5,-9,0,43),function() ui.switchFarm(true) end,"blade")
 control(ui.goals,"Đọc kho",U(.5,3,1,-49),U(.5,-9,0,43),function()
  loadInventory() status.Text=ui.inventoryStatus.Text
 end,"refresh")
 paint()
end
local function preflight()
 if not getCommF() then
  status.Text="Thiếu ReplicatedStorage.Remotes.CommF_"
  return false
 end
 if not characterState() then
  status.Text="Đợi nhân vật hồi sinh rồi thử lại"
  return false
 end
 if choice~=2 and not selected then
  status.Text="Chọn vũ khí trước khi bắt đầu nhiệm vụ"
  return false
 end
 return true
end
start=control(ui.detail,"Bắt đầu nhiệm vụ",U(0,12,1,-52),U(1,-24,0,42),function()
 if running then stopJob("Đã dừng") return end
 if pending then return end
 if not preflight() then return end
 reset()
 enabled=false combatButton.Text="Boss gần: tắt"
 running=true epoch=epoch+1 start.Text="Dừng"
 status.Text="Kiểm tra "..jobs[choice]
 task.spawn(worker,epoch,choice)
end,"play",true)

if state then task.spawn(refresh,false) end
while screen.Parent do
 task.wait(1)
 if not auto or busy then nextPoll=os.clock()+interval
 elseif os.clock()>=nextPoll then refresh(true) nextPoll=os.clock()+interval end
end
