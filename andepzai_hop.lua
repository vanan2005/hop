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
-- Aliases from 09_RealKidHop.lua. A missing target leaves Quantum available.
local aliases={
 ripindra={"Rip_Indra","rip_indra","rip_indra True Form"}, doughking={"Dough King"},
 elites={"Diablo","Deandre","Urban"},fullmoon={"Full Moon 5/5"},nearfullmoon={"Near Full Moon"},
 mirage={"Mirage Island","MysticIsland"}, kitsune={"Kitsune Island","KitsuneIsland"},
 prehistoric={"Prehistoric Island","PrehistoricIsland"},factory={"Core","Factory Core"},
 fourhours={"Server 4 Hours"},pirate={"Pirate Raid"},legendarysword={"Shizu","Oroshi","Saishi"},fruit={"AllFruits"}
}
local function valid(id)
 return type(id)=="string" and #id==36 and id:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x+$")~=nil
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
 local id=e.jobId or e.JobId or e.jobID or e.id
 if not valid(id) or id:lower()==current:lower() or tonumber(e.placeId or e.PlaceId or place)~=place then return end
 local t=stamp(e.updated_at or e.createdAt or e.timestamp or e.time)
 if t and (now-t>600 or t>now+30) then return end
 local p=e.player_count or e.players or e.playing
 local a,b=tostring(p):match("^(%d+)%s*/%s*(%d+)$")
 local count,cap=tonumber(a or p),tonumber(b or e.maxPlayers or e.max)
 if count and (count<0 or count%1~=0 or (cap and count>=cap)) then return end
 return {id=id:lower(),t=t,count=count,source=source}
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
local preferences={speed=1,size=1,glass=.19}
local prefsFile="ADZ_Hop_UI_v2.json"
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
 local gold,ink,pale,muted=rgb(255,201,74),rgb(19,23,32),rgb(242,245,251),rgb(166,180,201)
 local function ease(o,t,props)
  tween:Create(o,TweenInfo.new(t,Enum.EasingStyle.Quart,Enum.EasingDirection.Out),props):Play()
 end
 local function round(o,n)
  make("UICorner",o,{CornerRadius=UDim.new(0,n)})
  return o
 end
 local function box(parent,pos,size,color,alpha)
  return make("Frame",parent,{Position=pos,Size=size,BorderSizePixel=0,BackgroundColor3=color or ink,BackgroundTransparency=alpha or 0})
 end
 local function title(parent,s,pos,size,n,color)
  return make("TextLabel",parent,{Position=pos,Size=size,Text=s,TextSize=n,TextColor3=color or pale,Font=Enum.Font.GothamBold,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1})
 end
 -- Each glyph is a set of strokes on a 20-unit grid.
 local paths={
  hop={{2,5,17,5},{13,1,17,5},{13,9,17,5},{18,15,3,15},{7,11,3,15},{7,19,3,15}},
  task={{3,3,17,3},{17,3,17,17},{17,17,3,17},{3,17,3,3},{6,10,9,13},{9,13,14,7}},
  close={{4,4,16,16},{4,16,16,4}},hide={{3,12,17,12}},
  blade={{3,17,16,4},{3,11,9,17},{9,8,17,2},{17,2,14,10},{14,10,9,14}},
  boss={{2,4,5,9},{18,4,15,9},{5,9,15,9},{5,9,6,16},{6,16,14,16},{14,16,15,9},{9,12,11,12}},
  refresh={{3,9,7,4},{7,4,16,4},{16,4,13,1},{17,11,13,16},{13,16,4,16},{4,16,7,19}},
  play={{5,3,16,10},{16,10,5,17},{5,17,5,3}},
  event={{2,10,10,2},{10,2,18,10},{18,10,10,18},{10,18,2,10}},
  source={{3,16,3,12},{9,16,9,8},{15,16,15,3}},
  auto={{9,2,4,11},{4,11,15,9},{15,9,10,18}},
  lever={{2,17,18,17},{7,16,13,4},{11,3,15,5}},
  race={{3,15,10,9},{10,9,17,15},{3,9,10,3},{10,3,17,9}},
  music={{6,15,6,5},{6,5,16,2},{16,2,16,13},{2,16,6,15},{12,14,16,13}},
  dual={{2,2,17,17},{3,17,18,2},{2,12,8,18},{12,18,18,12}},
  torch={{8,18,12,18},{10,18,10,11},{6,11,14,11},{6,11,5,6},{5,6,11,1},{11,1,15,7},{15,7,14,11}}
 }
 paths.server={{2,3,18,3},{18,3,18,8},{18,8,2,8},{2,8,2,3},{2,12,18,12},{18,12,18,17},{18,17,2,17},{2,17,2,12},{5,5,5,6},{5,14,5,15}}
 paths.search={{4,4,8,2},{8,2,13,4},{13,4,15,9},{15,9,13,13},{13,13,8,15},{8,15,4,13},{4,13,2,8},{2,8,4,4},{13,13,18,18}}
 paths.list={{2,4,3,4},{7,4,18,4},{2,10,3,10},{7,10,18,10},{2,16,3,16},{7,16,18,16}}
 paths.bell={{3,15,17,15},{3,15,5,11},{5,11,5,6},{5,6,8,3},{8,3,12,3},{12,3,15,6},{15,6,15,11},{15,11,17,15},{9,18,11,18}}
 paths.swords=paths.dual
 paths.settings={{7,2,13,2},{13,2,18,9},{18,9,14,17},{14,17,6,17},{6,17,2,9},{2,9,7,2},{7,10,10,7},{10,7,13,10},{13,10,10,13},{10,13,7,10}}
 local function glyph(parent,name,color)
  local base=box(parent,U(0,11,.5,-10),px(20,20),ink,1)
  for _,l in ipairs(paths[name]) do
   local x,y,a,b=table.unpack(l)
   local line=round(box(base,px((x+a)/2,(y+b)/2),px(math.sqrt((a-x)^2+(b-y)^2)+1,2),color),2)
   line.AnchorPoint=Vector2.new(.5,.5)
   line.Rotation=math.deg(math.atan2(b-y,a-x))
  end
  return base
 end
 local shell=round(box(screen,px(0,0),px(1,1),rgb(255,255,255),preferences.glass),21)
 shell.Visible=false
 make("UIGradient",shell,{Rotation=58,Color=ColorSequence.new(rgb(25,30,41),rgb(9,12,18))})
 local rim=make("UIStroke",shell,{Thickness=1.2,Color=pale,Transparency=.57})
 make("UIGradient",rim,{Rotation=37,Color=ColorSequence.new(rgb(243,246,255),rgb(68,77,98))})
 local light=round(box(shell,px(0,0),U(1,0,1,0),rgb(229,241,255),.87),21)
 make("UIGradient",light,{Rotation=64,Color=ColorSequence.new(rgb(166,208,255),rgb(253,248,242)),Transparency=NumberSequence.new(0,1)})
 pcall(function()
  local blur=Instance.new("UIBlur")
  blur.Strength=Enum.UIBlurStrength.Medium
  blur.Enabled=true blur.Parent=shell
 end)
 local shine=round(box(shell,px(0,0),U(1,0,1,0),rgb(255,217,155),.93),21)
 make("UIGradient",shine,{Rotation=124,Transparency=NumberSequence.new(0,1)})

 local scale=make("UIScale",shell,{Scale=1})
 local panel=make("CanvasGroup",shell,{Size=U(1,0,1,0),BackgroundTransparency=1,GroupTransparency=1,ZIndex=2})
 local function control(parent,label,pos,size,fn,icon,accent)
  local o=round(make("TextButton",parent,{Text=label,Position=pos,Size=size,Font=Enum.Font.GothamMedium,TextSize=14,TextWrapped=true,TextColor3=accent and ink or pale,BackgroundColor3=accent and gold or rgb(43,50,65),BackgroundTransparency=accent and 0 or .32,BorderSizePixel=0,AutoButtonColor=false}),11)
  if icon then
   local g=glyph(o,icon,accent and ink or gold)
   if label=="" and (icon=="hide" or icon=="close") then g.Position=U(.5,-10,.5,-10)
   else
    make("UIPadding",o,{PaddingLeft=UDim.new(0,43),PaddingRight=UDim.new(0,11)})
    g.Position=U(0,-31,.5,-10)
    o.TextXAlignment=Enum.TextXAlignment.Left
   end
  end
  local stroke=make("UIStroke",o,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=gold,Transparency=1,Thickness=1.4})
  local function press(down)
   ease(stroke,.14,{Transparency=down and .1 or 1})
   ease(o,.16,{BackgroundColor3=down and (accent and rgb(255,236,161) or rgb(83,93,110)) or (accent and gold or rgb(43,50,65))})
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
 local rail=round(box(panel,px(8,8),U(0,154,1,-16),rgb(9,13,23),.18),16)
 title(rail,"ANDEPZAI",px(48,3),px(103,21),15)
 title(rail,"HOP   /   ADZ",px(49,23),px(103,15),10,gold)
 local lights=box(panel,U(0,23,1,-35),px(65,16),ink,1)
 for i,c in ipairs({rgb(48,209,88),rgb(255,83,81),rgb(255,202,40)}) do
  local dot=round(box(lights,px((i-1)*20,2),px(12,12),c),6)
  make("UIStroke",dot,{Color=c,Transparency=.8,Thickness=2})
  round(box(dot,px(3,2),px(5,2),pale,.55),1)
 end
 local strip=round(box(panel,U(1,-100,0,9),px(88,40),rgb(220,232,255),.91),20)
 for i,k in ipairs({"hide","close"}) do
  local action=i==1 and fold or function() screen:Destroy() end
  local b=control(strip,"",px(3+(i-1)*44,1),px(38,38),action,k)
  b.BackgroundTransparency=1
 end
 local section=title(panel,"",px(178,6),px(245,28),18)
 local sub=title(panel,"",px(178,33),px(396,17),12,muted)
 local status=title(panel,"Chọn sự kiện để xem máy chủ",U(0,180,1,-46),U(1,-195,0,41),13,muted)
 status.TextWrapped=true
 local line=box(panel,U(0,178,1,-48),U(1,-196,0,1),muted,.78)
 local function pane(p) return box(p,px(0,0),U(1,0,1,0),ink,1) end
 local names={"Server","Auto Hop","Farm","Hop thủ công","Thông báo","Cài đặt"}
 local subtitles={"Phiên hiện tại và nguồn dữ liệu","Chọn sự kiện và tìm máy chủ","Trang bị, boss và vật phẩm","Vào máy chủ bằng Job ID","Nhật ký phiên hiện tại","Máy chủ và giao diện"}
 local hints={"Thông tin máy chủ hiện tại",status.Text,"Chọn vũ khí trước khi bắt đầu","Chỉ nhập Job ID của cùng bản đồ","Chỉ lưu trong phiên này","Thay đổi tự áp dụng"}
 local captions={}
 local tabs,pages,last,wide={}, {},2,true
 local nav=box(panel,px(15,63),px(140,270),ink,1)
 local bar=round(box(nav,px(0,0),px(3,36),gold),2)
 bar.ZIndex=3
 local symbols={"server","search","swords","list","bell","settings"}
 local icons={}
 local function showPage(n)
  hints[last]=status.Text last=n status.Text=hints[n]
  section.Text=names[n] sub.Text=subtitles[n]
  for i,b in ipairs(tabs) do
   pages[i].Visible=i==n
   captions[i].TextColor3=i==n and gold or muted
   b.BackgroundTransparency=i==n and .15 or 1
  end
  local x,y=wide and 178 or 14,wide and 65 or 110
  pages[n].Position=px(x+8,y)
  ease(pages[n],.22,{Position=px(x,y)})
  ease(bar,.2,{Position=wide and px(0,4+(n-1)*45) or U((n-1)/6,4,0,42)})
 end
 for i,s in ipairs(names) do
  local n=i
  local b=control(nav,"",px(0,0),px(140,41),function() showPage(n) end)
  local icon=glyph(b,symbols[i],gold)
  icons[i]=icon
  local asset=({[2]="10734943674",[3]="10734975692"})[i]
  if asset then
   local img=make("ImageLabel",icon,{BackgroundTransparency=1,Size=U(1,0,1,0),Image="rbxassetid://"..asset,ImageColor3=gold})
   local function sync()
    for _,o in ipairs(icon:GetChildren()) do if o:IsA("Frame") then o.Visible=not img.IsLoaded end end
   end
   img:GetPropertyChangedSignal("IsLoaded"):Connect(sync) sync()
  end
  captions[i]=title(b,s,px(40,0),U(1,-42,1,0),14)
  tabs[i]=b pages[i]=pane(panel)
 end
 local server,hop,farm,manual,log,setup=table.unpack(pages)
 local settings,appearance=pane(setup),pane(setup)
 local info,network=pane(server),pane(server)
 local jobBox,shortcuts=pane(manual),pane(manual)
 local gear,battle=pane(farm),pane(farm)
 local function farmView(items)
  gear.Visible=not items battle.Visible=not items
 end
 local goals=pane(farm)
 local quest=farm
 local function scroll(parent)
  local o=make("ScrollingFrame",parent,{Active=true,ScrollingEnabled=true,BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=5,ScrollBarImageColor3=gold,AutomaticCanvasSize=Enum.AutomaticSize.None,CanvasSize=px(0,0),Size=U(1,0,1,0),ScrollingDirection=Enum.ScrollingDirection.Y})
  make("UIListLayout",o,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
  return o
 end
 local filters,results=pane(hop),round(box(hop,px(0,0),px(1,1),rgb(10,15,24),.18),14)
 local heading=title(results,"Máy chủ phù hợp",px(14,5),U(1,-28,0,28),15)
 local list=scroll(results)
 list.Position=px(10,39) list.Size=U(1,-20,1,-49)
 local empty=title(results,"Chọn sự kiện để tải danh sách hoặc chọn nhanh bên dưới.",px(16,44),U(1,-32,1,-55),14,muted)
 empty.TextWrapped=true
 empty.TextYAlignment=Enum.TextYAlignment.Top
 local detail=round(box(quest,px(0,0),px(1,1),rgb(10,15,24),.16),14)
 local function switchFarm(toItems)
  farmView(toItems)
  detail.Visible=toItems goals.Visible=toItems
 end
 switchFarm(false)
 local history=scroll(log)
 local records={}
 status:GetPropertyChangedSignal("Text"):Connect(function()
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
 local itemTitle=title(detail,"",px(14,7),U(1,-28,0,26),17,gold)
 local steps=title(detail,"",px(14,36),U(1,-28,1,-94),14,pale)
 steps.TextWrapped=true steps.TextYAlignment=Enum.TextYAlignment.Top steps.Font=Enum.Font.GothamMedium
 local overlay=round(box(panel,px(7,6),U(1,-14,1,-12),rgb(16,20,27),0),16)
 overlay.ZIndex=8 overlay.Active=true overlay.Visible=false
 local caption=title(overlay,"",px(58,6),U(1,-118,0,38),17)
 local query=round(make("TextBox",overlay,{Position=px(14,48),Size=U(1,-28,0,41),PlaceholderText="Tìm theo tên…",Text="",ClearTextOnFocus=false,TextSize=15,Font=Enum.Font.GothamMedium,BackgroundColor3=rgb(34,40,52),TextColor3=pale,PlaceholderColor3=muted,BorderSizePixel=0}),10)
 local options=scroll(overlay)
 options.Position=px(14,99) options.Size=U(1,-28,1,-159)
 local page,count,items,selected,callback=1,0,{},0,nil
 local indicator=title(overlay,"",U(.5,-64,1,-52),px(128,40),14,muted)
 indicator.TextXAlignment=Enum.TextXAlignment.Center
 local function dismiss()
  overlay.Visible=false
  callback=nil
  if query:IsFocused() then query:ReleaseFocus() end
 end
 control(overlay,"",U(1,-51,0,5),px(40,38),dismiss,"close")
 local touch,startPoint,blockUntil=nil,nil,0
 local function render()
  for _,b in ipairs(options:GetChildren()) do if b:IsA("TextButton") then b:Destroy() end end
  local find=query.Text:lower():match("^%s*(.-)%s*$")
  local matches={}
  for i,s in ipairs(items) do if s:lower():find(find,1,true) then matches[#matches+1]=i end end
  count=math.max(1,math.ceil(#matches/4))
  page=math.max(1,math.min(page,count))
  indicator.Text=#matches==0 and "Không tìm thấy" or page.." / "..count
  local rows=0
  for j=(page-1)*4+1,math.min(page*4,#matches) do
   local id=matches[j]
   local btn=control(options,items[id],px(0,0),U(1,-9,0,44),function()
    if os.clock()<blockUntil or (touch and math.abs(touch.Position.Y-startPoint.Y)>25) then return end
    local pick=callback
    if not pick then return end
    dismiss()
    pick(id)
   end,nil,id==selected)
   rows=rows+1 btn.LayoutOrder=rows
  end
  options.CanvasSize=px(0,rows*50)
  options.CanvasPosition=Vector2.zero
 end
 local function turn(delta)
  if page+delta>=1 and page+delta<=count then page=page+delta render() end
 end
 control(overlay,"‹  Trước",U(0,14,1,-52),px(108,41),function()turn(-1)end)
 control(overlay,"Sau  ›",U(1,-122,1,-52),px(108,41),function()turn(1)end)
 local inputService=game:GetService("UserInputService")
 local began=inputService.InputBegan:Connect(function(input)
  if not overlay.Visible or input.UserInputType~=Enum.UserInputType.Touch then return end
  local point,origin,size=input.Position,options.AbsolutePosition,options.AbsoluteSize
  if point.X>=origin.X and point.X<=origin.X+size.X and point.Y>=origin.Y and point.Y<=origin.Y+size.Y then
   touch=input startPoint=point
  end
 end)
 local ended=inputService.InputEnded:Connect(function(input)
  if touch~=input then return end
  touch=nil
  if not overlay.Visible then return end
  local dx,dy=input.Position.X-startPoint.X,input.Position.Y-startPoint.Y
  if math.abs(dy)>34 and math.abs(dy)>math.abs(dx) then
   blockUntil=os.clock()+.18
   turn(dy<0 and 1 or -1)
  end
 end)
 screen.Destroying:Connect(function() began:Disconnect() ended:Disconnect() end)
 query:GetPropertyChangedSignal("Text"):Connect(function()
  if callback then page=1 render() end
 end)
 local function choose(name,labels,current,onPick)
  touch=nil blockUntil=0 callback=nil query.Text=""
  caption.Text=name items=labels selected=current or 0 callback=onPick
  page=math.max(1,math.ceil(selected/4))
  render()
  overlay.Visible=true overlay.Position=px(7,17)
  ease(overlay,.2,{Position=px(7,6)})
 end
 local function resize()
  local v=screen.AbsoluteSize
  wide=v.X>v.Y*1.15
  local w,h=wide and 754 or 420,wide and 386 or 686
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
  lights.Position=wide and U(0,26,1,-39) or U(0,14,1,-33)
  line.Position=U(0,wide and 178 or 14,1,-48)
  line.Size=U(1,wide and -196 or -28,0,1)
  status.Position=U(0,wide and 180 or 84,1,-46)
  status.Size=U(1,wide and -195 or -98,0,41)
  nav.Position=wide and px(15,60) or px(9,55)
  nav.Size=wide and px(140,270) or U(1,-18,0,46)
  bar.Size=wide and px(3,35) or U(1/6,-8,0,3)
  for i,b in ipairs(tabs) do
   b.Position=wide and px(0,(i-1)*45) or U((i-1)/6,0,0,0)
   b.Size=wide and px(140,41) or U(1/6,-2,0,41)
   captions[i].TextSize=wide and 14 or 10
   captions[i].Text=wide and names[i] or ({"Server","Auto","Farm","Thủ công","Tin","Cài đặt"})[i]
   icons[i].Position=wide and U(0,11,.5,-10) or U(.5,-10,0,1)
   captions[i].Position=px(wide and 40 or 0,wide and 0 or 20)
   captions[i].Size=U(1,wide and -42 or 0,1,wide and 0 or -20)
   captions[i].TextXAlignment=wide and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center

   pages[i].Size=wide and U(1,-194,1,-123) or U(1,-28,1,-164)
  end
  for i,left in ipairs({filters,goals,info,gear,settings,jobBox}) do
   local right=({results,detail,network,battle,appearance,shortcuts})[i]
   local width=i<=2 and 241 or 265
   left.Size=wide and U(0,width,1,0) or U(1,0,0,251)
   right.Position=wide and px(width+13,0) or px(0,259)
   right.Size=wide and U(1,-width-13,1,0) or U(1,0,1,-259)
  end
  showPage(last)
 end
 screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 resize()
 return {switchFarm=switchFarm,network=network,shortcuts=shortcuts,info=info,jobBox=jobBox,battle=battle,goals=goals,fold=fold,showPage=showPage,appearance=appearance,fallback=fallback,badge=badge,status=status,control=control,filters=filters,list=list,empty=empty,heading=heading,gear=gear,detail=detail,settings=settings,choose=choose,title=title,steps=steps,itemTitle=itemTitle,resize=resize}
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
local seen={}
local function clear()
 ui.empty.Visible=true ui.heading.Text="Máy chủ phù hợp"
 for _,v in ipairs(list:GetChildren()) do if v:IsA("TextButton") then v:Destroy() end end
 list.CanvasPosition=Vector2.zero list.CanvasSize=px(0,0)
end
local running=false
local join
local function failed(row,reason)
 if pending~=row or not screen.Parent then return end
 pending=nil
 status.Text=reason
 local nextRow=row.nextRow
 local rev=row.rev
 if nextRow and auto and rev==revision then
  task.delay(2,function()
   if screen.Parent and not pending and not running and auto and revision==rev then join(nextRow) end
  end)
 end
end
join=function(row)
 if running then status.Text="Dừng nhiệm vụ trước" return end
 if pending or not screen.Parent then return end
 if row.t and os.time()-row.t>600 then status.Text="Đã cũ. Nhấn Làm mới." return end
 if reload and not queued and type(queue)=="function" then
  local code=string.format([=[if not game:IsLoaded() then game.Loaded:Wait() end
_G.ADZHopOnce={%d,%d,%s}
loadstring(game:HttpGet("https://raw.githubusercontent.com/vanan2005/hop/main/andepzai_hop.lua"))()]=],index,mode,tostring(low))
  local ok,res=pcall(queue,code)
  if not ok or res==false then reload=false status.Text="Không xếp được lệnh tải lại" return end
  queued=true
 end
 pending=row
 status.Text="Đang vào "..row.id:sub(1,8)
 seen[row.id]=true
 task.delay(15,function() failed(row,"Chưa xác nhận chuyển máy") end)
 local ok,err=pcall(function() tp:TeleportToPlaceInstance(game.PlaceId,row.id,me) end)
 if not ok then failed(row,tostring(err):sub(1,65)) end
end
local failure=tp.TeleportInitFailed:Connect(function(p,result)
 if p==me and pending then failed(pending,"Vào thất bại: "..result.Name) end
end)
screen.Destroying:Connect(function() revision=revision+1 auto=false failure:Disconnect() end)
local function read(url,key)
 local req=request or http_request or (syn and syn.request)
 local raw
 if req then
  local r=req({Url=url,Method="GET",Timeout=10})
  if not r or tonumber(r.StatusCode or 200)~=200 then error("HTTP") end
  raw=r.Body
 else raw=game:HttpGet(url) end
 assert(type(raw)=="string" and #raw<4000000)
 local d=http:JSONDecode(raw)
 assert(type(d)=="table" and not d.error)
 d=d.data or d
 d=d[key] or d.servers or d
 assert(type(d)=="table" and (not next(d) or d[1]))
 return d
end
local function collect(tasks,rev,report)
 local done,errors,closed,byId=0,0,false,{}
 local pools={Q={},RK={},Public={}}
 for _,job in ipairs(tasks) do table.insert(pools[job.src],job) end
 local function worker(pool)
  while not closed and revision==rev do
   local job=table.remove(pool)
   if not job then return end
   local ok,data=pcall(read,job.url,job.key)
   if closed or revision~=rev then return end
   if ok then
    local now=os.time()
    for j=1,math.min(#data,2000) do
     local good,r=pcall(normalize,data[j],game.PlaceId,game.JobId,now,job.src)
     if good and r then
      local old=byId[r.id]
      if not old or first(r,old) then
       r.label=job.label
       byId[r.id]=r
      end
      if old and old.source~=job.src then byId[r.id].source="Q+RK" end
     end
    end
   else errors=errors+1 end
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
 return rows,errors,#tasks-done
end
local function requests(index,mode)
 local urls={}
 local function add(src,url,d)
  urls[#urls+1]={src=src,url=url,key=d.Key,label=d.Label}
 end
 if mode==4 then
  add("Public","https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100",{Key="public",Label="Public"})
 else
  for i,d in ipairs(EVENT_DEFS) do
   if index==0 or index==i then
    if mode<=2 then add("Q","https://api.quantumonyx.cc/api/logs/"..d.Key,d) end
    if mode==1 or mode==3 then
     for _,name in ipairs(aliases[d.Key]) do
      add("RK","https://realkidapi.online/api.php?placeId="..game.PlaceId.."&target="..http:UrlEncode(name),d)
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
 local ok,rows,errors,late=pcall(function()
  return collect(requests(index,mode),rev,function(n,total)
   status.Text="Đang tải "..n.."/"..total.." • "..modes[mode]
  end)
 end)
 if revision~=rev then return end
 busy=false
 if not ok then ui.empty.Text="Không tải được danh sách" status.Text="Lỗi tải: "..tostring(rows):sub(1,55) return end
 if low then table.sort(rows,function(a,b)
  if a.count~=b.count then return (a.count or math.huge)<(b.count or math.huge) end
  return first(a,b)
 end) end
 ui.heading.Text="Máy chủ phù hợp  /  "..#rows
 ui.empty.Visible=#rows==0
 ui.empty.Text=(errors+late>0 and "Một số nguồn chưa phản hồi. Thử đổi nguồn hoặc tải lại." or "Chưa tìm thấy máy chủ phù hợp. Hãy chọn sự kiện khác.")
 local summary=#rows.." máy chủ • "..errors.." lỗi • "..late.." quá hạn"
 status.Text=summary
 list.CanvasSize=px(0,math.min(#rows,80)*63)
 for n=1,math.min(#rows,80) do
  local r=rows[n]
  local age=r.t and math.max(0,math.floor(os.time()-r.t)).."s" or "?"
  local b=control(list,"Vào  ›",px(0,0),U(1,-6,0,57),function() join(r) end)
  b.LayoutOrder=n b.TextXAlignment=Enum.TextXAlignment.Right b.TextColor3=rgb(255,201,74)
  make("UIPadding",b,{PaddingRight=UDim.new(0,12)})
  ui.title(b,r.label,px(12,6),U(1,-75,0,21),14)
  ui.title(b,(r.count or "?").." người   ·   "..age.."   ·   "..r.id:sub(1,8),px(12,29),U(1,-72,0,20),12,rgb(183,198,219))
 end
 if trigger and auto then
  local chain,last,count=nil,nil,0
  for _,r in ipairs(rows) do
   if not seen[r.id] and (r.t or mode==4) then
    local candidate={id=r.id,t=r.t,rev=rev}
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
 return control(p,s,px(0,y),U(1,0,0,43),fn,icon,accent)
end
local interval,nextPoll=30,0
local function save()
 local ok=pcall(function()
  writefile(prefsFile,http:JSONEncode({speed=preferences.speed,size=preferences.size,glass=preferences.glass,interval=interval,low=low,index=index,mode=mode}))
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
local event,source,toggle
local function reset()
 revision=revision+1 busy=false auto=false toggle.Text="Auto Hop • Tắt" clear()
 status.Text="Chọn Tải lại để cập nhật"
 ui.empty.Text="Chọn sự kiện hoặc tải lại danh sách."
end
local labels={"Tất cả 13 sự kiện"}
for i,d in ipairs(EVENT_DEFS) do labels[i+1]=d.Label end
local function draw()
 event.Text=mode==4 and "Máy chủ công khai" or labels[index+1]
 source.Text=providers[mode]
end
local quick=make("Frame",ui.empty,{Size=U(1,0,0,130),Position=px(0,55),BackgroundTransparency=1})
for i,id in ipairs({3,5,6}) do
 local key=id
 control(quick,labels[key+1],px(0,(i-1)*44),U(1,0,0,39),function()
  if running or pending or busy then return end
  reset() index=key mode=1 draw() save() refresh(false)
 end,"event")
end
label(ui.filters,"SỰ KIỆN CẦN TÌM",0)
event=field(ui.filters,"",23,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 ui.choose("Chọn sự kiện",labels,index+1,function(i)
  reset() index=i-1 if mode==4 then mode=1 end draw() save() refresh(false)
 end)
end,"event")
label(ui.network,"NGUỒN DỮ LIỆU",0)
source=field(ui.network,"",24,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 ui.choose("Chọn nguồn dữ liệu",providers,mode,function(i)
  reset() mode=i draw() save() refresh(false)
 end)
end,"source")
field(ui.filters,"Tải lại danh sách",151,function() refresh(false) end,"refresh",true)
toggle=field(ui.filters,"Auto Hop • Tắt",204,function()
 if running or pending then status.Text="Đang thực hiện tác vụ khác" return end
 if busy and not auto then status.Text="Chờ tải xong rồi bật Auto Hop" return end
 if auto then revision=revision+1 busy=false end
 auto=not auto toggle.Text=auto and "Dừng Auto Hop" or "Auto Hop • Tắt"
 if auto then refresh(true) nextPoll=os.clock()+interval else status.Text="Đã dừng Auto Hop" end
end,"auto")
draw()
local sortButton,periodButton,reloadButton
label(ui.filters,"ƯU TIÊN MÁY CHỦ",73)
local sorts={"Mới nhất trước","Ít người nhất trước"}
sortButton=field(ui.filters,sorts[low and 2 or 1],96,function()
 ui.choose("Thứ tự máy chủ",sorts,low and 2 or 1,function(i)
  low=i==2 sortButton.Text=sorts[i] save() if not running then revision=revision+1 busy=false refresh(false) end
 end)
end,"source")
label(ui.settings,"DỮ LIỆU MÁY CHỦ",0)
field(ui.settings,"Nguồn và phiên",22,function() ui.showPage(1) end,"server")
label(ui.settings,"CHU KỲ AUTO HOP",72)
periodButton=field(ui.settings,interval.." giây",94,function()
 ui.choose("Tần suất quét",{"30 giây","60 giây","120 giây"},interval==30 and 1 or interval==60 and 2 or 3,function(i)
  interval=({30,60,120})[i] nextPoll=os.clock()+interval periodButton.Text=interval.." giây" status.Text=save() and "Đã lưu chu kỳ" or "Đã áp dụng trong phiên"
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
   status.Text=ok and "Đã lưu giao diện" or "Đã áp dụng cho phiên này"
  end)
 end,icon)
end
label(ui.appearance,"GIAO DIỆN",0)
preference("size","Kích thước",22,{.8,.9,1},{"80%","90%","100%"},"event")
preference("glass","Nền kính",75,{.06,.19,.32},{"Đậm","Vừa","Trong"},"source")
preference("speed","Chuyển động",128,{.65,1,1.3},{"Nhanh","Vừa","Chậm"},"auto")
field(ui.appearance,"Thu gọn về logo",181,ui.fold,"hide")
local function note(p,text,y,h)
 local t=ui.title(p,text,px(4,y),U(1,-8,0,h),13,rgb(190,202,219))
 t.TextWrapped=true t.Font=Enum.Font.GothamMedium
 return t
end
note(ui.network,"Chọn một hoặc cả hai nguồn sự kiện. Server công khai sử dụng danh sách của Roblox.",73,74)
field(ui.network,"Mở Auto Hop",156,function() ui.showPage(2) end,"search",true)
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
note(ui.info,"Mở danh sách công khai để chọn máy chủ.",199,44)
label(ui.jobBox,"HOP THỦ CÔNG",0)
local entry=make("TextBox",ui.jobBox,{Position=px(0,24),Size=U(1,0,0,69),PlaceholderText="Dán Job ID vào đây",ClearTextOnFocus=false,Text="",TextWrapped=true,TextSize=14,Font=Enum.Font.GothamMedium,BackgroundColor3=rgb(13,19,31),TextColor3=rgb(239,243,252),BorderSizePixel=0})
make("UICorner",entry,{CornerRadius=UDim.new(0,12)})
field(ui.jobBox,"Vào máy chủ",105,function()
 local id=entry.Text:match("^%s*(.-)%s*$"):lower()
 if not valid(id) then status.Text="Job ID không hợp lệ" return end
 if id==game.JobId:lower() then status.Text="Bạn đang ở máy chủ này" return end
 if running or pending then status.Text="Đang có tác vụ khác" return end
 reset() join({id=id})
end,"play",true)
note(ui.jobBox,"Dùng Job ID của server cùng Sea. Auto Hop sẽ dừng khi bạn vào thủ công.",156,73)
label(ui.battle,"BOSS GẦN NHÂN VẬT",0)
note(ui.battle,"Dùng vũ khí đã chọn trong phạm vi 12 stud. Chế độ này dừng khi bạn bắt đầu nhiệm vụ.",24,72)
field(ui.battle,"Tìm Rip Indra",108,function()
 if not running and not pending then reset() mode=1 index=1 draw() save() ui.showPage(2) refresh(false) end
end,"event")
field(ui.battle,"Tìm Dough King",162,function()
 if not running and not pending then reset() mode=1 index=2 draw() save() ui.showPage(2) refresh(false) end
end,"event")
local selected,weaponButton,combatButton
local enabled=false
local bosses={["rip_indra"]=true,["rip_indra True Form"]=true,["Dough King"]=true,Longma=true,Urban=true,Deandre=true,Diablo=true,["Factory Core"]=true,Core=true}
local function tools()
 local names={}
 local found={}
 for _,folder in pairs({me.Character,me:FindFirstChildOfClass("Backpack")}) do
  for _,item in ipairs(folder:GetChildren()) do
   if item:IsA("Tool") and not found[item.Name] then
    found[item.Name]=item
    names[#names+1]=item.Name
   end
  end
 end
 table.sort(names)
 return names,found
end
field(ui.gear,"Vật phẩm và nhiệm vụ  ›",207,function() ui.switchFarm(true) end,"task",true)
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
end,"boss")
local function tickBoss()
 local char=me.Character
 local root=char and char:FindFirstChild("HumanoidRootPart")
 local h=char and char:FindFirstChildOfClass("Humanoid")
 local enemies=workspace:FindFirstChild("Enemies")
 local tool=char and char:FindFirstChild(selected)
 if not root or not h or h.Health<=0 or not enemies or pending then combatButton.Text="Đợi boss" return end
 if not tool or not tool:IsA("Tool") then combatButton.Text="Trang bị "..selected return end
 for _,mob in ipairs(enemies:GetChildren()) do
  if bosses[mob.Name] then
   local part=mob:FindFirstChild("HumanoidRootPart")
   local life=mob:FindFirstChildOfClass("Humanoid")
   if part and life and life.Health>0 and (root.Position-part.Position).Magnitude<=12 then
    combatButton.Text=mob.Name
    if tool.Enabled then tool:Activate() end
    return
   end
  end
 end
 combatButton.Text="Đợi boss"
end
task.spawn(function()
 while screen.Parent do
  if enabled and not pcall(tickBoss) then enabled=false combatButton.Text="Boss: lỗi" end
  task.wait(.4)
 end
end)

-- Quest names and checks: andepzai_hop.lua, 01_RealKidHub, 09_RealKidHop,
-- Banana hub and the 650739-byte Lua in the supplied archive. Build unknown.
local jobs={"V2 → V3","Gạt cần","Yama","Tushita","CDK","Soul Guitar"}
local choice,epoch=1,0
local start
local sea2=game.PlaceId==4442272183 or game.PlaceId==79091703265657
local sea3=game.PlaceId==7449423635 or game.PlaceId==100117331123089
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
  local result=game:GetService("ReplicatedStorage").Remotes.CommF_:InvokeServer(...)
  check()
  return result
 end
 local function once(key,delay,...)
  if due(key,delay) then call(...) end
 end
 local function held(name)
  local bag=me:FindFirstChildOfClass("Backpack")
  return me.Character:FindFirstChild(name) or (bag and bag:FindFirstChild(name))
 end
 local function has(name) return inventory[name] or held(name) end
 local function equip(name)
  local item=name and held(name)
  if not item or not item:IsA("Tool") then return end
  if item.Parent~=me.Character then me.Character.Humanoid:EquipTool(item) end
  return item
 end
 local function near(pos,range)
  local c=me.Character
  if (c.HumanoidRootPart.Position-pos).Magnitude<=range then return true end
  c.Humanoid:MoveTo(pos)
  return false
 end
 local function fight(names,avoid)
  local enemies=workspace:FindFirstChild("Enemies")
  if not enemies then return "Đợi tải quái" end
  local best,dist=nil,math.huge
  for _,m in ipairs(enemies:GetChildren()) do
   local h=m:FindFirstChildOfClass("Humanoid")
   local p=m:FindFirstChild("HumanoidRootPart")
   if p and h and h.Health>0 and (type(names)=="function" and names(m) or type(names)=="table" and names[m.Name]) then
    local d=(p.Position-me.Character.HumanoidRootPart.Position).Magnitude
    if d<dist then best,dist=m,d end
   end
  end
  if not best then return nil end
  if not near(best.HumanoidRootPart.Position,avoid and 3 or 8) then return "Đang tới "..best.Name end
  if avoid then return "Đang nhận sát thương từ "..best.Name end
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
   p:InputHoldBegin()
   task.wait(p.HoldDuration+.1)
   p:InputHoldEnd()
   check()
  elseif click and type(fireclickdetector)=="function" then fireclickdetector(click)
  else return "Cần tương tác tay: "..label end
  return "Đã tương tác "..label,true
 end
 local function travel(key)
  once(key,25,key)
  return "Đợi chuyển Sea • mở lại script khi tới"
 end
 local function race()
  local v3=tonumber(call("Wenlocktoad","1"))
  if v3==-2 then return true end
  if not sea2 then
   if sea3 and (v3==0 or v3==1 or v3==2 or v3==-1) then return false,travel("TravelDressrosa") end
   return false,"Chưa xác nhận V3 • cần kiểm tra tại Sea 2"
  end
  local v2=tonumber(call("Alchemist","1"))
  if v2==0 then once("v2",8,"Alchemist","2") return false,"Nhận nhiệm vụ V2" end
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
  if v3==0 then once("v3",8,"Wenlocktoad","2") return false,"Nhận nhiệm vụ V3" end
  if v3==1 or v3==2 then
   if v3==2 then once("submit3",12,"Wenlocktoad","3") return false,"Đang nộp nhiệm vụ V3" end
   local raceName=me.Data.Race.Value
   if raceName=="Human" then return false,fight({Diamond=true,Jeremy=true,Fajita=true}) or "Tìm Diamond, Jeremy, Fajita" end
   if raceName=="Mink" then
    local chest=workspace:FindFirstChild("Chest1") or workspace:FindFirstChild("Chest2") or workspace:FindFirstChild("Chest3")
    if chest and chest:IsA("BasePart") then near(chest.Position,1) return false,"Đang tới rương" end
   end
   return false,"Cần hoàn thành thử thách V3: "..raceName
  end
  return false,"Chưa nhận được nhiệm vụ V3 • "..tostring(v3)
 end
 local function lever()
  local stage=tonumber(call("RaceV4Progress","Check"))
  local action=({[1]="Begin",[2]="Teleport",[3]="Continue"})[stage]
  if action then once(action,8,"RaceV4Progress",action) return "Temple • "..action end
  local map=workspace.Map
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
  local enemies=workspace.Enemies
  if not (enemies:FindFirstChild("rip_indra") or enemies:FindFirstChild("rip_indra True Form")) then return "Đợi Rip Indra" end
  local w=workspace.Map:FindFirstChild("Waterfall",true)
  local box=w and w:FindFirstChild("Hitbox",true)
  near(box and box.Position or Vector3.new(5713.5,38.4,255.2),1)
  return "Đến thác lấy Holy Torch"
 end
 local function cdk()
  if not has("Yama") then return yama() end
  if not has("Tushita") then return tushita() end
  for _,name in ipairs({"Yama","Tushita"}) do
   local item=inventory[name]
   if item and tonumber(item.Mastery) and tonumber(item.Mastery)<350 then return name.." • cần luyện đủ 350 mastery" end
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
    if workspace.Map:FindFirstChild("HellDimension") then return fight({["Reborn Skeleton"]=true,["Living Zombie"]=true,["Demonic Soul"]=true,["Posessed Mummy"]=true}) or "Thắp đuốc Hell Dimension" end
    return fight({["Soul Reaper"]=true},true) or "Cần triệu hồi Soul Reaper"
   end
  elseif stage==-3 then
   local ports={Vector3.new(-4602.51,16.45,-2881),Vector3.new(-9530.76,7.25,-8375.51),Vector3.new(4001.19,10.09,-2654.86)}
   local k=steps.port or 1
   if near(ports[k],5) then
    for _,npc in ipairs(workspace.NPCs:GetChildren()) do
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
  local castle=workspace.Map:FindFirstChild("Haunted Castle")
  if not castle then return "Cần tới Haunted Castle" end
  if p.Swamp==false then return fight({["Living Zombie"]=true}) or "Đầm lầy • cần hạ đồng thời sáu zombie" end
  if p.Gravestones==false then
   for i=7,1,-1 do
    local side=(i==1 or i==2 or i==4) and "Right" or "Left"
    local part=castle["Placard"..i][side]
    if tostring(part.Indicator.BrickColor)~="Pearl" then return interact(part,"Bia "..i.." "..side) end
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
   for i=1,10 do
    local segment=castle.Tablet["Segment"..i]
    local angle=mapping[i] and castle.Trophies.Quest["Trophy"..mapping[i]].Handle.Rotation.Z or 0
    if math.abs((segment.Line.Rotation.Z-angle+180)%360-180)>1 then return interact(segment,"Bảng "..i) end
   end
   return "Đợi xác nhận bảng"
  end
  if p.Pipes==false then
   local order={3,4,4,4,6,6,6,8,10,10,10}
   local k=steps.pipe or 1
   if not order[k] then return "Kiểm tra màu sàn • mẫu ban đầu có thể khác" end
   local msg,hit=interact(castle["Lab Puzzle"].ColorFloor.Model["Part"..order[k]],"Sàn "..k.."/11")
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
  if not sea3 then
   if sea2 then return travel("TravelZou") end
   return "Cần Sea 2 hoặc Sea 3"
  end
  if job==2 then return lever() end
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
local picker,related
local function paint()
 picker.Text=jobs[choice]
 ui.itemTitle.Text=jobs[choice]
 ui.steps.Text=descriptions[choice]
 related.Text="Tìm server • "..labels[hints[choice]+1]
end
label(ui.goals,"VẬT PHẨM / NHIỆM VỤ",0)
field(ui.goals,"Đổi vũ khí",85,function() ui.switchFarm(false) end,"blade")
label(ui.goals,"SỰ KIỆN LIÊN QUAN",153)
picker=field(ui.goals,"",22,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 ui.choose("Chọn mục tiêu",jobs,choice,function(i) choice=i paint() status.Text="Đã chọn "..jobs[i] end)
end,"task")
related=field(ui.goals,"",178,function()
 if running then status.Text="Dừng nhiệm vụ trước" return end
 reset() index=hints[choice] mode=1 draw() save() ui.showPage(2) refresh(false)
end,"hop")
paint()
start=control(ui.detail,"Bắt đầu nhiệm vụ",U(0,12,1,-52),U(1,-24,0,42),function()
 if running then stopJob("Đã dừng") return end
 if pending then return end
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
