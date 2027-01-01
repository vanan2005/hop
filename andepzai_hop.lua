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
local function buildUI()
 local U=UDim2.new
 local tween=game:GetService("TweenService")
 local gold,ink,pale,muted=rgb(255,211,74),rgb(19,23,32),rgb(242,245,251),rgb(166,180,201)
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
 local panel=round(box(screen,U(.5,0,.5,0),px(420,470),rgb(255,255,255),.09),21)
 panel.AnchorPoint=Vector2.new(.5,.5)
 make("UIGradient",panel,{Rotation=48,Color=ColorSequence.new(rgb(36,45,64),rgb(9,12,20))})
 make("UIStroke",panel,{Thickness=1,Color=muted,Transparency=.62})
 local scale=make("UIScale",panel,{Scale=1})
 local function control(parent,label,pos,size,fn,icon,accent)
  local o=round(make("TextButton",parent,{Text=label,Position=pos,Size=size,Font=Enum.Font.GothamMedium,TextSize=14,TextWrapped=true,TextColor3=accent and ink or pale,BackgroundColor3=accent and gold or rgb(52,63,84),BackgroundTransparency=accent and 0 or .32,BorderSizePixel=0,AutoButtonColor=false}),11)
  if icon then
   local g=glyph(o,icon,accent and ink or gold)
   if label=="" then g.Position=U(.5,-10,.5,-10)
   else
    make("UIPadding",o,{PaddingLeft=UDim.new(0,30),PaddingRight=UDim.new(0,4)})
    g.Position=U(0,-21,.5,-10)
   end
  end
  local stroke=make("UIStroke",o,{ApplyStrokeMode=Enum.ApplyStrokeMode.Border,Color=gold,Transparency=1,Thickness=1.4})
  local function press(down)
   ease(stroke,.14,{Transparency=down and .1 or 1})
   ease(o,.16,{BackgroundColor3=down and (accent and rgb(255,236,161) or rgb(83,93,110)) or (accent and gold or rgb(52,63,84))})
  end
  o.MouseButton1Down:Connect(function() press(true) end)
  o.MouseButton1Up:Connect(function() press(false) end)
  o.MouseLeave:Connect(function() press(false) end)
  o.Activated:Connect(function() press(false) fn() end)
  return o
 end
 local badge
 local function open()
  badge.Visible=false panel.Visible=true
  panel.Position=U(.5,0,.5,24)
  ease(panel,.32,{Position=U(.5,0,.5,0)})
 end
 badge=control(screen,"ADZ",px(9,9),px(46,46),open)
 local mark=title(panel,"ADZ",px(17,6),px(54,38),21,gold)
 title(panel,"ANDEPZAI",px(73,7),px(140,36),15)
 control(panel,"",U(1,-94,0,7),px(38,36),function() panel.Visible=false badge.Visible=true end,"hide")
 control(panel,"",U(1,-49,0,7),px(38,36),function() screen:Destroy() end,"close")
 local status=title(panel,"Chọn sự kiện rồi nhấn Làm mới",U(0,18,1,-47),U(1,-36,0,43),13,muted)
 status.TextWrapped=true
 round(box(panel,U(0,16,1,-49),U(1,-32,0,1),muted,.73),1)
 local hop,quest
 local tabs={}
 local bar=round(box(panel,px(14,93),U(.5,-18,0,3),gold),3)
 local function page(n)
  local obj=box(panel,px(14,106),U(1,-28,1,-164),ink,1)
  tabs[n]=control(panel,"",U((n-1)*.5,n==1 and 14 or 4,0,51),U(.5,-18,0,38),function()
   hop.Visible=n==1 quest.Visible=n==2
   obj.Position=px(14+(n==1 and -9 or 9),106)
   ease(obj,.22,{Position=px(14,106)})
   ease(bar,.23,{Position=U((n-1)*.5,n==1 and 14 or 4,0,93)})
   for i,b in ipairs(tabs) do ease(b,.18,{TextColor3=i==n and gold or muted}) end
  end)
  obj.Visible=n==1
  return obj
 end
 hop=page(1) quest=page(2)
 for n,b in ipairs(tabs) do
  b.Text=n==1 and "Máy chủ" or "Nhiệm vụ"
  b.TextColor3=n==1 and gold or muted
  glyph(b,n==1 and "hop" or "task",gold)
 end
 local filters=box(hop,px(0,0),U(1,0,0,96),ink,1)
 local list=make("ScrollingFrame",hop,{BackgroundTransparency=1,BorderSizePixel=0,ScrollBarThickness=3,ScrollBarImageColor3=gold,AutomaticCanvasSize=Enum.AutomaticSize.Y,CanvasSize=px(0,0)})
 make("UIListLayout",list,{Padding=UDim.new(0,6),SortOrder=Enum.SortOrder.LayoutOrder})
 local empty=title(hop,"Chưa có máy chủ",px(0,0),U(1,0,0,36),14,muted)
 empty.TextXAlignment=Enum.TextXAlignment.Center
 local function update() empty.Visible=not list:FindFirstChildWhichIsA("TextButton") end
 list.ChildAdded:Connect(update) list.ChildRemoved:Connect(update)
 local gear=box(quest,px(0,0),U(1,0,0,44),ink,1)
 local grid=box(quest,px(0,52),U(1,0,1,-104),ink,1)
 local layout=make("UIGridLayout",grid,{CellPadding=px(8,8),SortOrder=Enum.SortOrder.LayoutOrder})
 local function resize()
  local v=screen.AbsoluteSize
  local wide=v.X>v.Y*1.15
  local w,h=wide and 610 or 420,wide and 358 or 470
  panel.Size=px(w,h)
  scale.Scale=math.min(1.12,(v.X-16)/w,(v.Y-12)/h)
  local left=wide and 249 or 0
  local top=wide and 0 or 104
  filters.Size=wide and px(238,194) or U(1,0,0,96)
  list.Position=px(left,top) list.Size=U(1,-left,1,-top)
  empty.Position=px(left,top+12) empty.Size=U(1,-left,0,36)
  layout.CellSize=wide and U(1/3,-6,.5,-4) or U(.5,-4,1/3,-6)
  for _,b in ipairs(filters:GetChildren()) do
   local i=b.LayoutOrder-1
   b.Size=wide and U(1,0,0,42) or U(.5,-4,0,44)
   b.Position=wide and px(0,i*49) or U(i%2*.5,i%2*4,0,math.floor(i/2)*52)
  end
 end
 screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
 open()
 return {control=control,status=status,badge=badge,mark=mark,filters=filters,gear=gear,quest=quest,list=list,grid=grid,resize=resize}
end
local ui=buildUI()
local control,status,badge,list=ui.control,ui.status,ui.badge,ui.list
pcall(function()
 local file="adz_events_1000383129.png"
 local bytes="89504e470d0a1a0a0000000d4948445200000080000000800803000000f4e091f9000000206348524d00007a26000080840000fa00000080e8000075300000ea6000003a98000017709cba513c00000066504c5445ffffff01030d01040e11111018180c3b380b6c640aa99a08c1af084a450b302d0c635c0b988b09cab808ebd507fde405dac6070f100c27260b524c0b8d820ae4ce07d1be06857a0ab7a709f4dd07c0b00a1f1e0a413d0a5c550b746b0a9f910a7e740ab0a109379bc1570000000174524e530040e6d86600000001624b47440088051d480000000774494d4507ea0c1f0c2b298b59a4ed000003874944415478daeddb6bb3aa201406e022d4bc804a99d1aeb4ffff270fde316d8be9923d7358dfaa19df07244047773b53a64cfdd5daaf5c7ad3671a60e2950970f16a04d8fc690174fe94003eff77c116f9bf09b6c9ff2cd82aff9360bbfc0f02dd802df34705ba01dbe68f087403b6ce1f080c403760fbfc37810118800118800118c08ac745079d006cd9ced18505a04f3f1c3c3f20340cc3c8820478c1d8e163763a1f93b02ec2e000ee65d040c4dcf41af150aadb0f1000f9452ba37bdbeb8f183f9d7e78590e0601c4292d0f1fd5c30c670176c2d10aa6ff0bf301386b9a5a09d8f5cacee187cad707b06b77f8426011c29efc13e085d606dc897cfcc4454e643d68b815003d927e407262969b0c8313424100f6a0adc7d88bdebea224f03d9b4300d0ab8ae0af1642fa7f001e39b625863e2320a7a00150376f861d61b72efc95bbb89c8c9da657a000166a0404d780e87c62484cc68f8048e7090cb04729ef03523143b969b112d09b930003b858076a410b10538e478b01f860cc81ee81022066642e8f010160816d1563c0013f0525a0ea03f2d301509976c8a47f453a75c82580b20f083eb680eacb40ca3fc7a0807d7cee8d81faab6e5248a7f39701441c6916a7bced94363f9f1c00df0268bb1b3af8bd1e4072fe53257f2940b4591a03485a97a95afe97a7a0dd8dc5aed403485aabb8ad96bf700c1cba3190f6f2a96afeb25380b3f0d24d44be9c5f03a777a54b7a80898f1de0f1d67e84c5d29041ce845e31fc5a0049e4f623b12a5e28e46a58ec464319d0157d7a76b321005c0bdc2a6208e0f9b3eb0c3880b8382aba780810f9701b927dde9c823b0db37237fc0ee0696fe3ba36a05e6aa8e5d33466638028ed6d9c57bf30a9161b6eb9e28fe68df6402f9ffb93479c09a8961b6e157b8f51405fa3b01ecc0594826a2de80392cb10902accc7b3017bb123af27221940eef2556b550afba1afee0fa03c2901f220bcb2fe75b3b84a094e2af9dfdd21b1bd374086f7cc47ad805f821386588e5b01ea9d029ac7c5a7bc12f0cbd955b835b30850550d38263e2a3ff15408c8acf46580fa1404d5ada2e2b2c8dfe379e92bf440d444b2ebdcb6af033837630dc55fa42f0650954b0f380055df7ac200546f884301b0d2cd6840c03a650006600006600006b0d32cd819c01f03687fa6543f40fb73c5fa01da9f2dd7ff78bf7e80f6372cf4bf63a2ff2d1bfdef19e97fd30a98a0100f49508c8722cc880730cc4d3765ea3faa7fc20091fc88928dff0000002574455874646174653a63726561746500323032362d31322d33315431323a34323a35312b30303a303035a439820000002574455874646174653a6d6f6469667900323032362d31322d33315431323a34323a35312b30303a303044f9813e0000002874455874646174653a74696d657374616d7000323032362d31322d33315431323a34333a34302b30303a303096f3c0f50000000049454e44ae426082"
 writefile(file,(bytes:gsub("..",function(pair) return string.char(tonumber(pair,16)) end)))
 local img=make("ImageLabel",badge,{Image=getcustomasset(file),Size=UDim2.fromScale(1,1),BackgroundTransparency=1,Active=false})
 local logo=img:Clone()
 logo.Size=px(36,36) logo.Position=px(16,7) logo.Parent=ui.mark.Parent
 local function show() ui.mark.Visible=not logo.IsLoaded end
 logo:GetPropertyChangedSignal("IsLoaded"):Connect(show) show()
end)
local index,mode,revision,auto,busy,pending=0,1,0,false,false,nil
local modes={"Cả hai","Quantum","RealKid","Public"}
local seen={}
local function clear()
 for _,v in ipairs(list:GetChildren()) do if v:IsA("TextButton") then v:Destroy() end end
 list.CanvasPosition=Vector2.zero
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
local function refresh(trigger)
 if running then status.Text="Dừng nhiệm vụ trước" return end

 if busy or pending or not screen.Parent then return end
 busy=true
 local rev=revision
 clear()
 local ok,rows,errors,late=pcall(function()
  return collect(requests(index,mode),rev,function(n,total)
   status.Text="Đang tải "..n.."/"..total.." • "..modes[mode]
  end)
 end)
 if revision~=rev then return end
 busy=false
 if not ok then status.Text="Lỗi tải: "..tostring(rows):sub(1,55) return end
 local summary=#rows.." máy chủ • "..errors.." lỗi • "..late.." quá hạn"
 status.Text=summary
 for n=1,math.min(#rows,80) do
  local r=rows[n]
  local age=r.t and math.max(0,math.floor(os.time()-r.t)).."s" or "?"
  control(list,r.source.." • "..r.label.." • "..age.." • "..(r.count or "?").." người\n"..r.id:sub(1,8).."   ›",px(0,0),UDim2.new(1,-6,0,46),function() join(r) end).LayoutOrder=n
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
local toggle
local function reset()
 revision=revision+1 busy=false auto=false toggle.Text="Auto: tắt" clear() status.Text="Nhấn Làm mới"
end
local event,source
event=control(ui.filters,(index==0 and "Tất cả 13" or EVENT_DEFS[index].Label).."  ›",px(9,52),UDim2.new(.59,-12,0,37),function()

 if running then status.Text="Dừng nhiệm vụ trước" return end
 if mode==4 then return end
 index=(index+1)%(#EVENT_DEFS+1) event.Text=(index==0 and "Tất cả 13" or EVENT_DEFS[index].Label).."  ›" reset()
end,"event")
event.LayoutOrder=1
source=control(ui.filters,modes[mode].."  ›",UDim2.new(.59,3,0,52),UDim2.new(.41,-12,0,37),function()

 if running then status.Text="Dừng nhiệm vụ trước" return end
 mode=mode%4+1 source.Text=modes[mode].."  ›" event.Text=mode==4 and "Máy chủ bất kỳ" or (index==0 and "Tất cả 13" or EVENT_DEFS[index].Label).."  ›" reset()
end,"source")
source.LayoutOrder=2
local refreshButton=control(ui.filters,"Làm mới",px(9,95),UDim2.new(.5,-12,0,37),function() refresh(false) end,"refresh",true)
refreshButton.LayoutOrder=3
toggle=control(ui.filters,"Auto: tắt",UDim2.new(.5,3,0,95),UDim2.new(.5,-12,0,37),function()

 if running then status.Text="Dừng nhiệm vụ trước" return end
 if auto then revision=revision+1 busy=false end
 auto=not auto toggle.Text=auto and "Auto: 30s" or "Auto: tắt"
 if auto then refresh(true) end
end,"auto")
toggle.LayoutOrder=4
-- Local Tool activation only. Range and cooldown are UI defaults.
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
weaponButton=control(ui.gear,"Chọn vũ khí ›",px(0,0),UDim2.new(.5,-4,0,44),function()
 local names,items=tools()
 if #names==0 then weaponButton.Text="Không có vũ khí" return end
 selected=names[((table.find(names,selected) or 0)%#names)+1]
 weaponButton.Text=selected
 local h=me.Character and me.Character:FindFirstChildOfClass("Humanoid")
 if h and h.Health>0 then h:EquipTool(items[selected]) end
end,"blade")
combatButton=control(ui.gear,"Boss gần: tắt",UDim2.new(.5,4,0,0),UDim2.new(.5,-4,0,44),function()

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
 start.Text="Bắt đầu"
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
local cards={}
local function paint()
 for n,b in ipairs(cards) do
  b.TextColor3=n==choice and Color3.fromRGB(255,211,74) or Color3.fromRGB(235,240,249)
  b.BackgroundTransparency=n==choice and .03 or .52
  b.Text=(n==choice and "• " or "")..jobs[n]
 end
end
for i,label in ipairs(jobs) do
 local n=i
 local card=control(ui.grid,label,px(0,0),px(1,1),function()
  if running then status.Text="Dừng nhiệm vụ hiện tại trước" return end
  choice=n paint()
  status.Text="Đã chọn "..jobs[n]
 end,({"race","lever","blade","torch","dual","music"})[i])
 card.LayoutOrder=n
 cards[n]=card
end
paint()
ui.resize()
start=control(ui.quest,"Bắt đầu",UDim2.new(0,0,1,-44),UDim2.new(1,0,0,44),function()
 if running then stopJob("Đã dừng") return end
 if pending then return end
 reset()
 enabled=false combatButton.Text="Boss gần: tắt"
 running=true epoch=epoch+1 start.Text="Dừng"
 status.Text="Kiểm tra "..jobs[choice]
 task.spawn(worker,epoch,choice)
end,"play",true)

while screen.Parent do task.wait(30) if auto then refresh(true) end end
