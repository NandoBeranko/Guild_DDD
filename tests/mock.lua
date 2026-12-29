-- simulador mínimo do cliente: widgets com âncoras, relógio, canal de addon
local M = {}
local format=string.format
string.format=function(f,...) local a={...} if f:find('%%%d%$') then return (f:gsub('%%(%d)%$%a',function(n) return tostring(a[tonumber(n)]) end)) end return format(f,...) end
local function rect(f, seen)
  if f.root then return 0,0,f.w,f.h end
  if f.all then return rect(f.all) end
  local L,R,T,B,cx,cy
  for _,p in ipairs(f.points) do
    local pt,rel,rp,x,y=p[1],p[2],p[3],p[4],p[5]
    local rx,ry,rw,rh=rect(rel)
    local ax = rp:find("LEFT") and rx or rp:find("RIGHT") and rx+rw or rx+rw/2
    local ay = rp:find("TOP") and ry or rp:find("BOTTOM") and ry+rh or ry+rh/2
    ax,ay=ax+x,ay-y
    if pt:find("LEFT") then L=ax elseif pt:find("RIGHT") then R=ax else cx=ax end
    if pt:find("TOP") then T=ay elseif pt:find("BOTTOM") then B=ay else cy=ay end
  end
  local w = (L and R) and R-L or f.w or f.autoW or 0
  local h = (T and B) and B-T or f.h or f.autoH or 14
  local x = L or (R and R-w) or (cx and cx-w/2) or 0
  local y = T or (B and B-h) or (cy and cy-h/2) or 0
  return x,y,w,h
end
M.rect=rect
local W={}; W.__index=W
M.frames={}
local function new(kind,parent) local f=setmetatable({kind=kind,parent=parent,points={},shown=true,kids={},scripts={},_lv=0},W)
 if parent then parent.kids[#parent.kids+1]=f end return f end
function W:SetSize(w,h) self.w,self.h=w,h end
function W:GetWidth() return select(3,rect(self)) end function W:GetHeight() return select(4,rect(self)) end
function W:SetWidth(w) self.w=w end function W:SetHeight(h) self.h=h end
function W:SetPoint(p,rel,rp,x,y) assert(type(rel)=="table" and type(rp)=="string" and x and y,"SetPoint: "..tostring(p)) self.points[#self.points+1]={p,rel,rp,x,y} end
function W:GetPoint(i) return unpack(self.points[i or 1] or {}) end function W:GetNumPoints() return #self.points end function W:GetEffectiveScale() return M.uiScale or 1 end function W:GetChildren() return unpack(self.kids) end function W:SetIgnoreParentAlpha(v) self.ignoreAlpha=v end function W:IsEnabled() return not self.disabled end
function W:SetAllPoints(r) self.all=r end function W:ClearAllPoints() self.points={} end
function W:Show() local was=self:IsShown() self.shown=true if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
function W:Hide() local was=self.shown self.shown=false if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
function W:SetShown(v) if v then self:Show() else self:Hide() end end
function W:IsShown() return self.shown end
function W:GetParent() return self.parent end
function W:SetParent(p) for i,k in ipairs(self.parent.kids) do if k==self then table.remove(self.parent.kids,i) break end end self.parent=p p.kids[#p.kids+1]=self end
function W:SetTexCoord(l,r,t,b) assert(l>=0 and r<=1 and l<r and t>=0 and b<=1 and t<b) end
function W:CreateTexture(_,layer) local t=new("Texture",self) t.layer=layer return t end
function W:CreateFontString(_,layer,font) local t=new("FontString",self) t.font=font t.layer=layer return t end
function W:IsVisible() local f=self while f do if not f.shown then return false end f=f.parent end return true end
function W:SetCreature(id) assert(self.kind=="PlayerModel" and id>0) self.creature=id self.asked=(self.asked or 0)+1 end function W:ClearModel() self.creature=nil end
function W:GetModelFileID() return self.creature and M.models~=false and 1 or nil end function W:GetDisplayInfo() return (self.creature or 0)*10 end
function W:SetColorTexture(r,g,b,a) self.color={r,g,b,a or 1} end
function W:SetTexture(t) assert(t~=nil or true) self.tex=t end
function W:SetText(t) self.text=t if self.scripts and self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function W:GetText() return self.text or "" end
function W:SetTextColor(r,g,b) assert(r and g and b) self.tcolor={r,g,b} end
function W:SetScript(n,fn) self.scripts[n]=fn end
function W:SetMinMaxValues(a,b) self.min,self.max=a,b end function W:GetMinMaxValues() return self.min,self.max end
function W:SetValue(v) local o=self.val self.val=v if o~=v and self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function W:SetJustifyH(j) self.justify=j end function W:SetAlpha(a) self.alpha=a end
function W:SetWordWrap(w) self.wrap=w end
function W:SetEnabled(v) self.disabled=not v end
function W:GetScale() return self.scale or 1 end
function W:GetLeft() return (rect(self)) end function W:GetRight() local x,_,w=rect(self) return x+w end
function W:GetTop() assert(self.kind~="Button" or #self.points>0,"sem posição") local _,y=rect(self) local root=self while root.parent do root=root.parent end return root.h-y end
function W:GetCenter() local x,y,w,h=rect(self) local root=self while root.parent do root=root.parent end return x+w/2,root.h-y-h/2 end
function W:SetHighlightTexture(t) self.highlight=t end
function W:GetFrameLevel() return self._lv end
function W:NumLines() return 1 end
function W:AddLine(t) assert(type(t)=="string") self.tip=(self.tip or "").."\n"..t end
function W:GetStringWidth() return math.min(#self:GetText()*6.5,self.w or 1e9) end
function W:GetStringHeight() return 14*math.max(1,math.ceil(#self:GetText()*6.5/(self.w or 1e9))) end
function W:SetThumbTexture(t) self.thumb=t t.points={} t:SetPoint("TOP",self,"TOP",0,0) end
for _,n in ipairs{"SetFrameStrata","SetToplevel","SetClampedToScreen","SetMovable","EnableMouse","SetScale","RegisterForDrag","StartMoving","StopMovingOrSizing","SetOrientation","SetValueStep","EnableMouseWheel","RegisterForClicks","SetFontObject","SetTextInsets","SetAutoFocus","SetMaxLetters","SetFrameLevel","SetPassThroughButtons","SetJustifyV","SetOwner","SetRecipeResultItem","SetItemByID","SetSpellByID","SetFocus","HighlightText","SetFading","SetMaxLines","SetIndentedWordWrap","SetHyperlinksEnabled","SetMaxBytes","SetHyperlink","ScrollToBottom","ScrollByAmount"} do W[n]=function() end end
function W:RegisterEvent(e) self.events=self.events or {} self.events[e]=true end
function W:SetAttribute(k,v) assert(self.secure,"não é seguro") self.attr=self.attr or {} self.attr[k]=v end
function W:IsMouseOver() return self.over end
function W:SetScrollChild(c) self.child=c c:SetPoint("TOPLEFT",self,"TOPLEFT",0,0) end function W:SetVerticalScroll(v) assert(v>=0) self.scroll=v end function W:GetVerticalScroll() return self.scroll or 0 end
function W:ClearFocus() if self.focus then self.focus=nil if self.scripts.OnEditFocusLost then self.scripts.OnEditFocusLost(self) end end end
function W:Focus() self.focus=true self.scripts.OnEditFocusGained(self) end
function W:HasFocus() return self.focus end
function W:Insert(t) self:SetText(self:GetText()..t) end
function W:AtBottom() return true end
function W:Clear() self.lines={} end
function W:AddMessage(t) assert(type(t)=="string") self.lines=self.lines or {} self.lines[#self.lines+1]=t end
function W:HookScript(n,fn) local o=self.scripts[n] self.scripts[n]=function(...) if o then o(...) end fn(...) end end
function W:Click(b) if self.disabled then return end self.scripts.OnClick(self,b or "LeftButton") end

M.clock=1000; M.wire={}
-- cria um cliente isolado
function M.client(guid, roster, opts)
  local E=setmetatable({},{__index=function(_,k) return nil end})
  for _,k in ipairs{"string","table","math","pairs","ipairs","type","tostring","tonumber","select","unpack","pcall","assert","error","next","setmetatable","print","rawget"} do E[k]=_G[k] end
  E._G=E; E.date=os.date E.ChatFontNormal={} E.DEFAULT_CHAT_FRAME={} E.Enum={ClubStreamType={Guild=1},ClubRoleIdentifier={Owner=1,Leader=2,Moderator=3,Member=4}} E.COMMUNITY_MEMBER_CHARACTER_INFO_FORMAT=opts.locale=="enUS" and "Level %d %s %s" or "%3$s %2$s Nível %1$d" E.INVTYPE_CHEST="Torso" E.C_CreatureInfo={GetRaceInfo=function() return {raceName="Undead"} end}; E.out={}
  E.print=function(t) E.out[#E.out+1]=t if opts.verbose then print(t) end end
  local frames,timers={}, {}
  E.GetPhysicalScreenSize=function() return 1920,M.screen or 768 end E.UIParent=new("Frame") E.UIParent.root=true E.UIParent.w,E.UIParent.h=1920,1080
  E.CreateFrame=function(k,n,p,t) local f=new(k,p) frames[#frames+1]=f if t then assert(t=="SecureActionButtonTemplate") f.secure=true assert((p==E.UIParent or p.parent==E.UIParent) and p~=E.GuildFolkWindow,"botão protegido dentro da janela") f.scripts.OnClick=function(b,btn,down) down=down or false if b.scripts.PreClick then b.scripts.PreClick(b,btn,down) end local a=b.attr if a and a.useOnKeyDown==down then if a.type=="macro" then E.macro=a.macrotext E.guildInvite=a.macrotext:match("^/ginvite (.+)$") or E.guildInvite if E.live and a.macrotext:find"GuildMicroButton" then E.GuildMicroButton:Click("RightButton") end elseif a.type=="click" then a.clickbutton:Click("LeftButton") end end b.scripts.PostClick(b,btn,down) end end if n then E[n]=f end return f end
  E.GameTooltip=new("Frame",E.UIParent)
  E.Minimap=new("Minimap",E.UIParent) E.Minimap:SetSize(198,198) E.Minimap:SetPoint("TOPRIGHT",E.UIParent,"TOPRIGHT",-20,-40) E.GetMinimapShape=function() return opts.shape end E.GetCursorPosition=function() return E.mouse[1],E.mouse[2] end
  E.GetLocale=function() return opts.locale or "ptBR" end E.GetTime=function() return M.clock end E.time=function() return 1798000000+M.clock end
  E.SetPortraitTextureFromCreatureDisplayID=function(t,id) assert(id>0) t.portrait=id end
  E.C_Timer={After=function(s,fn) timers[#timers+1]={at=M.clock+s,fn=fn} end}
  E.tinsert=table.insert E.UISpecialFrames={} E.SlashCmdList={}
  E.IsInGuild=function() return not opts.noGuild end
  E.GetGuildInfo=function() if not opts.noGuild then return "Guilda de Teste","Membro",3 end end
  E.UnitGUID=function() return guid end E.InCombatLockdown=function() return false end
  E.IsControlKeyDown=function() return true end E.IsShiftKeyDown=function() return false end E.IsModifiedClick=function() return false end
  E.GetBuildInfo=function() return "1.60.1","71619","",16001 end
  E.GetNumGuildMembers=function() return opts.noGuild and 0 or #roster end
  E.GetGuildRosterInfo=function(i) local m=roster[i] return m.name.."-",m.rank or "Membro",m.ri or 3,m.level,m.class,m.zone,m.note or "",m.onote or "",m.online,0,m.class,0,0,false,false,0,m.guid end
  E.GetGuildRosterLastOnline=function(i) local h=roster[i].hours or 0 return 0,0,math.floor(h/24),h%24 end
  E.C_GuildInfo={CanSpeakInGuildChat=function() return true end,GuildRoster=function() end,GetMOTD=function() return opts.motd or '"https://discord.gg/exemplo"' end,QueryGuildMemberRecipes=function() end}
  local R=opts.rights or {} E.CanGuildPromote=function() return R.promote end E.CanGuildDemote=function() return R.demote end E.CanGuildRemove=function() return R.remove end E.CanEditPublicNote=function() return R.note end
  E.C_GuildInfo.CanViewOfficerNote=function() return R.onote end E.C_GuildInfo.CanEditOfficerNote=function() return R.onote end E.C_GuildInfo.IsGuildRankAssignmentAllowed=function(_,o) return o~=R.locked end E.C_GuildInfo.SetNote=function(g,t,p) E.notes=E.notes or {} E.notes[#E.notes+1]={g,t,p} end
  E.GuildControlGetNumRanks=function() return 6 end E.GuildControlGetRankName=function(o) return ({"Mestre","Oficial","Veterano","Membro","Iniciante","Calouro"})[o] end E.strtrim=function(t) return (t:gsub("^%s+",""):gsub("%s+$","")) end
  for k,v in pairs{GUILD_NOTE_EDITLABEL="Click here to set a Public Note.",GUILD_OFFICERNOTE_EDITLABEL="Click here to set an Officer's Note.",ADD_FRIEND="Add Friend",SEND_BATTLETAG_REQUEST="Add BattleTag Friend",ADD_CHARACTER_FRIEND="Add WoW Friend",WHISPER="Whisper",PARTY_INVITE="Invite",SUGGEST_INVITE="Suggest Invite",REQUEST_INVITE="Request to Join Group",IGNORE="Ignore",IGNORE_REMOVE="Stop Ignoring",GUILD_LEAVE="Leave Guild",GUILD_PROMOTE="Promote to Guildmaster",CONFIRM_GUILD_LEAVE="Really leave %s?",CONFIRM_GUILD_PROMOTE="Really promote %s to Guildmaster?",REPORT_CLUB_MEMBER="Report Player",COPY_CHARACTER_NAME="Copy Character Name",UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_INTERACT="Interact",UNIT_FRAME_DROPDOWN_SUBSECTION_TITLE_OTHER="Other Options"} do E[k]=v end
  local function desc() local d={items={}} function d:CreateTitle(t) assert(t) self.items[#self.items+1]="# "..t end function d:CreateDivider() end function d:CreateButton(t,f) assert(t) local b=desc() b.click=f b.on=true b.SetEnabled=function(_,v) assert(type(v)=="boolean") b.on=v end self.items[#self.items+1]=t self[t]=b return b end return d end
  E.MenuUtil={CreateContextMenu=function(o,g) E.menu=desc() g(o,E.menu) end} E.BNFeaturesEnabledAndConnected=function() return true end E.BNGetInfo=function() return 1,"x#1" end E.IsGuildLeader=function() return R.leader end
  E.did={} local function log(n) return function(...) E.did[#E.did+1]=n..":"..table.concat({...},",") end end E.C_FriendList={IsLegacyFriendSystemEnabled=function() return true end,GetFriendInfo=function() end,AddFriend=log"friend",AddOrDelIgnore=log"ignore",IsOnIgnoredList=function(n) return n==opts.ignored end}
  E.sendTag=log"tag"
  E.CanGuildInvite=function() return not opts.noInvite end E.C_GuildInfo.Invite=function() error("convite direto é recusado pelo jogo") end E.C_PartyInfo={InviteUnit=function(n) E.invited=n end}
  E.ChatFrameUtil={SendTell=function(n) E.told=n end,InsertLink=function(l) E.linked=l end}
  E.GetBindingKey=function() return "J" end E.GetBindingAction=function(k) return k=="SHIFT-J" and "TOGGLEENCOUNTERJOURNAL" or "" end
  E.binds={} E.SetOverrideBindingClick=function(_,_,k,b) E.binds[k]=b end E.SetOverrideBinding=function(_,_,k,c) E.binds[k]=c end E.ClearOverrideBindings=function() E.binds={} end
  E.GuildMicroButton=new("Button",E.UIParent) E.CommunitiesFrame=new("Frame",E.UIParent) E.CommunitiesFrame:Hide() E.HideUIPanel=function(f) f:Hide() end E.GuildMicroButton:SetScript("OnClick",function() E.CommunitiesFrame:SetShown(not E.CommunitiesFrame:IsShown()) end)
  E.SetItemRef=function() end E.hooksecurefunc=function(n,f) local o=E[n] E[n]=function(...) o(...) f(...) end end
  local cls={SHAMAN={0,.44,.87},WARRIOR={.78,.61,.43},HUNTER={.67,.83,.45},WARLOCK={.53,.53,.93},MAGE={.25,.78,.92},DRUID={1,.49,.04},PRIEST={1,1,1},ROGUE={1,.96,.41}}
  E.RAID_CLASS_COLORS={} for k,v in pairs(cls) do E.RAID_CLASS_COLORS[k]={r=v[1],g=v[2],b=v[3]} end
  local names=opts.recipeNames or {}
  E.C_Spell={GetSpellName=function(i) return names[i] end,GetSpellTexture=function(i) return i end,RequestLoadSpellData=function() end}
  if opts.known then E.C_SpellBook={IsSpellKnown=function(i) return opts.known[i] or false end} end
  E.C_Item={GetItemNameByID=function(i) return opts.itemNames and opts.itemNames[i] or ({[2840]="Copper Bar",[2835]="Rough Stone",[2589]="Linen Cloth",[12162]="Plans: Hardened Iron Shortsword",[7992]="Plans: Blue Glittering Axe"})[i] end,RequestLoadItemDataByID=function() end,GetItemInfoInstant=function(i) return i,"","",i%2==0 and "INVTYPE_CHEST" or "",i,4,2 end,GetItemSubClassInfo=function(c,s) return opts.kinds and opts.kinds[c] and opts.kinds[c][s] or "Malha" end,GetItemIconByID=function(i) return i end,GetItemCount=function(i) return i==2840 and 12 or 0 end}
  E.GetProfessions=function() local o=opts.profs or {} return o[1] and 1,o[2] and 2,nil,o[4] and 4,o[5] and 5 end
  E.GetProfessionInfo=function(i) local p=opts.profs[i] return "x",1,p[2],p[3],1,0,p[1] end
  local open
  E.C_TradeSkillUI={GetTradeSkillTexture=function(i) return "p"..i end,IsTradeSkillReady=function() return true end,
   GetAllRecipeIDs=function() return open and open.ids end,GetRecipeInfo=function(i) return {name=names[i],learned=not(open and open.unk and open.unk[i]),icon=i,categoryID=opts.titles and (open or not opts.titles.needsWindow) and opts.titles[i] or 0,hyperlink="|cffffd000|Henchant:"..i.."|h["..(open and names[i] or "").."]|h|r"} end,
   GetRecipeLink=function(i) return names[i] and not opts.noRecipeLink and "|cffffd000|Henchant:"..i.."|h[Smith: "..names[i].."]|h|r" or "|Henchant:"..i.."|h[]|h" end,
   GetCategoryInfo=function(c) return opts.titles and {name=opts.titles.names[c],uiOrder=opts.titles.order[c]} end,
   GetBaseProfessionInfo=function() return {professionID=open and open.id or 0,skillLevel=open and open.skill or 0,maxSkillLevel=300} end,
   IsTradeSkillLinked=function() return open and open.linked~=nil or false, open and open.linked end,IsTradeSkillGuildMember=function() return open and open.member or false end,
   IsGuildTradeSkillsEnabled=function() return true end,
   GetRecipeSchematic=function(i) return {outputItemID=1,reagentSlotSchematics={{reagents={{itemID=2840}},quantityRequired=6,required=true},{reagents={{itemID=2835}},quantityRequired=2,required=true}}} end}
  E.GetNumGuildTradeSkill=function() return opts.native and #opts.native or 0 end
  E.GetGuildTradeSkillInfo=function(i) return unpack(opts.native[i],1,14) end
  E.ExpandGuildTradeSkillHeader=function() end E.QueryGuildRecipes=function() end
  E.C_ChatInfo={RegisterAddonMessagePrefix=function() end,SendAddonMessage=function(p,m,c) assert(#m<=255) M.wire[#M.wire+1]={guid=guid,p=p,m=m,c=c} return opts.throttle and opts.throttle() or 0 end}
  E.C_ChatInfo.SendChatMessage=function(t,c) E.sentChat={t,c} end
  E.C_Club={GetGuildClubId=function() return "c1" end,GetClubMembers=function() local t={} for i=1,#roster do t[i]=i end return t end,GetMemberInfo=function(_,i) return {guid=roster[i].guid,role=roster[i].role or 4,race=5} end,GetStreams=function() return {{streamType=2,streamId="o"},{streamType=1,streamId="g"}} end,
   GetMessageRanges=function() return opts.history and {{newestMessageId={epoch=1,position=1},oldestMessageId={epoch=1,position=1}}} or {} end,RequestMoreMessagesBefore=function() E.asked=true end,
   GetMessagesBefore=function() return opts.history end}
  -- casa de leilões: AH.goods[item]={commodity,lots}, respostas chegam depois de 0,2 s
  local AH={sent={},goods={},money=1e6,done={}} E.AH=AH
  E.Enum.AuctionHouseSortOrder={Price=0,Buyout=4} E.GetMoney=function() return AH.money end
  local function later(ev,...) local a={...} E.C_Timer.After(0.2,function() E.fire(ev,unpack(a)) end) end
  E.C_AuctionHouse={MakeItemKey=function(i) return {itemID=i} end,
   GetItemKeyInfo=function(k) local g=AH.goods[k.itemID] if g.slow then g.slow=nil later("ITEM_KEY_ITEM_INFO_RECEIVED",k.itemID) return nil end return {isCommodity=g.commodity} end,
   IsThrottledMessageSystemReady=function() return true end,
   SendSearchQuery=function(k,s,o) AH.sent[#AH.sent+1]=k.itemID local g=AH.goods[k.itemID] if g.mute then return end later(g.commodity and "COMMODITY_SEARCH_RESULTS_UPDATED" or "ITEM_SEARCH_RESULTS_UPDATED",g.commodity and k.itemID or k) end,
   GetNumCommoditySearchResults=function(i) return #AH.goods[i].lots end,GetCommoditySearchResultInfo=function(i,n) local l=AH.goods[i].lots[n] return {quantity=l[1],unitPrice=l[2],numOwnerItems=l.own or 0} end,
   HasFullCommoditySearchResults=function() return true end,RequestMoreCommoditySearchResults=function() end,
   GetNumItemSearchResults=function(k) return #AH.goods[k.itemID].lots end,GetItemSearchResultInfo=function(k,n) local l=AH.goods[k.itemID].lots[n] return {quantity=l[1],buyoutAmount=l[2],auctionID=l[3]} end,
   StartCommoditiesPurchase=function(i,n) AH.start={i,n} if AH.noquote then return end local need,c=n,0 for _,l in ipairs(AH.goods[i].lots) do local t=math.min(need,l[1]-(l.own or 0)) c=c+t*l[2] need=need-t end c=c+(AH.raise or 0) AH.quote=c later("COMMODITY_PRICE_UPDATED",c/n,c) end,
   ConfirmCommoditiesPurchase=function(i,n) assert(AH.start[1]==i and AH.start[2]==n) AH.done[#AH.done+1]={i,n,AH.quote} if AH.lost then return end AH.money=AH.money-AH.quote local g=n for _,l in ipairs(AH.goods[i].lots) do local t=math.min(g,l[1]-(l.own or 0)) l[1]=l[1]-t g=g-t end later("COMMODITY_PURCHASE_SUCCEEDED") end,
   PlaceBid=function(a,c) AH.done[#AH.done+1]={a,c} for _,g in pairs(AH.goods) do for n,l in ipairs(g.lots) do if l[3]==a then table.remove(g.lots,n) end end end later("AUCTION_HOUSE_PURCHASE_COMPLETED",a) end,
   CancelCommoditiesPurchase=function() AH.cancelled=(AH.cancelled or 0)+1 end}
  E.issecretvalue=function() return false end
  -- mapas: cada um vira um quadrado de 1000 no mundo; Kalimdor é o continente 1, o resto é o 0
  local zone={[1454]="Orgrimmar",[1434]="Stranglethorn Vale",[1413]="The Barrens",[1455]="Ironforge",[1443]="Desolace",[1418]="Badlands"}
  E.UnitFactionGroup=function() return opts.side or "Horde" end E.CreateVector2D=function(x,y) return {x=x,y=y} end E.UiMapPoint={CreateFromCoordinates=function(m,x,y) return {m,x,y} end}
  E.C_Map={GetMapInfo=function(m) return {name=zone[m] or "Zona "..m} end,GetBestMapForUnit=function() return opts.map or 1454 end,GetPlayerMapPosition=function() return {x=.5,y=.5} end,
   GetWorldPosFromMapPos=function(m,p) assert(p.x<=1 and p.y<=1) return (m==1454 or m==1413 or m==1443) and 1 or 0,{x=m*1000+p.x*1000,y=p.y*1000} end,CanSetUserWaypointOnMap=function(m) return m~=1455 end,SetUserWaypoint=function(p) E.waypoint=p return true end}
  E.C_SuperTrack={SetSuperTrackedUserWaypoint=function(v) E.tracked=v end}
  E.C_QuestLog={GetTitleForQuestID=function() end,RequestLoadQuestByID=function() end}
  E.shopGoods={} E.GetMerchantNumItems=function() return #E.shopGoods end E.GetMerchantItemID=function(i) return E.shopGoods[i][1] end E.C_MerchantFrame={GetItemInfo=function(i) return {price=E.shopGoods[i][2],hasExtendedCost=E.shopGoods[i][3] or false} end}
  E.lessons={} E.IsTradeskillTrainer=function() return true end E.GetNumTrainerServices=function() return #E.lessons end E.GetTrainerServiceInfo=function(i) return E.lessons[i][1],"available" end E.GetTrainerServiceCost=function(i) return E.lessons[i][2] end
  E.guid=guid E.frames=frames E.timers=timers
  local ns={} E.ns=ns
  for _,f in ipairs{"Locale.lua","Catalog.lua","Sources.lua","Core.lua","Where.lua","Sync.lua","UI.lua","Minimap.lua","Chat.lua","Shop.lua","Rank.lua","Bosses.lua","Loot.lua","Dungeons.lua","Drops.lua","Guide.lua","Journal.lua"} do local c=assert(loadfile(arg.dir.."/"..f)) setfenv(c,E) c("GuildFolk",ns) end
  function E.fire(ev,...) for _,f in ipairs(frames) do if f.events and f.events[ev] then f.scripts.OnEvent(f,ev,...) end end end
  function E.open(t) open=t E.fire("TRADE_SKILL_SHOW") end
  for k,v in pairs(opts.saved or {}) do E[k]=v end
  E.fire("ADDON_LOADED","GuildFolk") E.fire("PLAYER_LOGIN")
  return E
end
function M.run(clients,secs,step)
  local stop=M.clock+secs
  while M.clock<stop do M.clock=M.clock+(step or .1)
    for _,c in ipairs(clients) do local due={} for i=#c.timers,1,-1 do if c.timers[i].at<=M.clock then due[#due+1]=table.remove(c.timers,i) end end for i=#due,1,-1 do due[i].fn() end end
    local w=M.wire M.wire={} M.sent=(M.sent or 0)+#w
    for _,x in ipairs(w) do for _,c in ipairs(clients) do c.fire("CHAT_MSG_ADDON",x.p,x.m,x.c,M.nameOf[x.guid].."-","",0,0,"",0) end end
  end
end
return M
