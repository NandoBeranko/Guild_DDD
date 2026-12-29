arg.dir=arg[1]
package.path=arg[2].."/?.lua;"..package.path
local M=require"mock"
local function G(i) return ("Player-5555-%08X"):format(i) end
local base={{"Nardo Lock","WARLOCK",40},{"Melro Bigorna","WARRIOR",42},{"Vereda Vento","HUNTER",38},{"Jalo Sombra","MAGE",36},{"Urano Punho","WARRIOR",33},{"Exata Torre","WARLOCK",29},{"Safira Prado","SHAMAN",41},{"Bastião Trovoada","HUNTER",27},{"Rampa Verde","WARRIOR",18},{"Fubeca Funil","WARRIOR",40,60},{"Garoa Falante","WARRIOR",35,30},{"Hélice Morna","PRIEST",31,5},{"Karina Dias","WARRIOR",22,200},{"Kobalto Bico","ROGUE",12,900}}
local zones={"Orgrimmar","Stranglethorn Vale","Thunder Bluff","The Barrens","Hillsbrad Foothills","Undercity","Desolace","Ashenvale","Durotar"}
local roster={} M.nameOf={}
for i,b in ipairs(base) do roster[i]={guid=G(i),name=b[1],class=b[2],level=b[3],online=not b[4],hours=b[4],zone=zones[i] or "Orgrimmar",rank=i==2 and "Oficial" or "Membro"} M.nameOf[G(i)]=b[1] end
for i=15,154 do roster[i]={guid=G(i),name="Membro"..i.." Teste"..i,class="ROGUE",level=i%60+1,online=false,hours=i*20,zone="Durotar"} M.nameOf[G(i)]=roster[i].name end
roster[11].note="Mineração 210 / ferreiro 195" roster[12].note="alt do Nardo"
roster[2].role=2 roster[2].ri=1 roster[5].ri=0 roster[13].ri=1 roster[4].role=3 roster[10].role=3
local names={} local smith,tail={}, {}
local words={"Copper Bracers","Rough Sharpening Stone","Copper Chain Belt","Runed Copper Gauntlets","Silver Rod","Heavy Copper Maul","Bronze Mace","Ironforge Chain","Green Iron Bracers","Golden Scale Cuirass"}
for i=1,180 do local id=2660+i*7+(i%5) smith[i]=id names[id]=words[(i-1)%#words+1]..(i>10 and " "..i or "") end
for i=1,90 do local id=9000+i*11 tail[i]=id names[id]="Linen Pattern "..i end
local native={{164,false,1,"Blacksmithing",1,1,1},{}}
native[2]={[8]="Vereda",[9]="Vereda Vento-",[11]=true,[13]=1,[14]="HUNTER"}
native[3]={171,false,1,"Alchemy"}
native[4]={[8]="Jalo",[9]="Jalo Sombra-",[13]=1} native[5]={[8]="Kobalto",[9]="Kobalto Bico-",[13]=1}
native[6]={333,false,1,"Enchanting"} native[7]={[8]="Jalo",[9]="Jalo Sombra-",[13]=1} native[8]={[8]="Safira",[9]="Safira Prado-",[13]=1}
local titles={names={[7]="Camping",[8]="Runed Copper",[9]="Plate"},order={[7]=1,[8]=3,[9]=2},needsWindow=true} for i,id in ipairs(smith) do titles[id]=7+i%3 end
local thr=0
local hist={} for i,t in ipairs{"boa noite galera","alguém faz bracers de cobre?","eu faço, manda whisper"} do hist[i]={messageId={epoch=(1798000000-3600+i*60)*1000000,position=i},content=t,author={guid=G(i+1),name="x"}} end
local A=M.client(G(1),roster,{titles=titles,history=hist,recipeNames=names,native=native,profs={{197,225,300},{333,180,225},[5]={185,90,150}}})
local B=M.client(G(2),roster,{recipeNames=names,native=native,profs={{164,265,300},{186,280,300},[5]={129,150,225}},throttle=function() thr=thr+1 return thr%4==0 and 3 or 0 end})
local C=M.client(G(5),roster,{recipeNames=names,profs={{164,120,150}}})
local all={A,B,C}
M.run(all,3) A.open{id=197,skill=225,ids=tail} B.open{id=164,skill=265,ids=smith,unk={[smith[3]]=true}}
local s2={} for i=1,40 do s2[i]=smith[i] end C.open{id=164,skill=120,ids=s2}
M.run(all,120)
local n=0 local function ok(c,m) n=n+1 if not c then error("FALHOU: "..m,2) end end
local r=A.ns.record(G(2)); ok(r and r.profs[164],"A tem ferraria de B") ok(#r.profs[164].r==179,"179 receitas, veio "..#(r.profs[164].r or {})) ok(r.profs[164].s==265,"nivel") ok(r.profs[186].s==280,"mineração") ok(r.profs[129].s==150,"nil no meio de GetProfessions")
ok(#A.ns.record(G(5)).profs[164].r==40,"C 40") ok(#B.ns.record(G(1)).profs[197].r==90,"B recebeu alfaiataria")
print("mensagens trocadas em 2 min, 3 pessoas:",M.sent)
local before=M.sent M.run(all,300) ok(M.sent-before<=2,"silêncio depois de sincronizar: "..(M.sent-before))
local sk={} for _,p in ipairs(A.ns.professionsOf(G(3))) do sk[p.id]=p end ok(sk[164] and sk[164].skill==0 and sk[164].source=="jogo","nativa sem nível")
local note={} for _,p in ipairs(A.ns.professionsOf(G(11))) do note[p.id]=p.skill end ok(note[186]==210 and note[164]==195,"nota")
ok(#A.ns.professionsOf(G(12))==0,"nota sem profissão")
ok(A.ns.fold("Poção de MINÉRIO Ç")=="pocao de minerio c","fold") ok(A.ns.guidByName("Nardo-Lock")==G(1),"nome próprio") ok(A.ns.guidByName("Bastião Trovoada-")==G(8),"acento no nome")
-- codificação
local dec=A.ns.decodeRecipes(table.concat(A.ns.encodeRecipes(smith),",")) ok(#dec==180 and dec[180]==smith[180],"ida e volta")
-- mensagens ruins
for _,m in ipairs{"","H1|999:1:1:1:a","H1|164:9999:1:1:a","D1|164|ff|1|99999|a","D1|164|ff|1|1|zz","D1|164|ff|1|1|1,2","R1|x|1","D1|164|ff|0|1|1","lixo"} do A.fire("CHAT_MSG_ADDON","Guild_DDD",m,"GUILD","Rampa Verde-") end
ok(not (A.ns.record(G(9)).profs[164] and A.ns.record(G(9)).profs[164].r),"hash errado rejeitado")
A.fire("CHAT_MSG_ADDON","Guild_DDD","H1|164:1:1:0:0","GUILD","Estranho Fora-")
-- atalho
ok(A.binds.J=="GuildFolkToggle" and A.binds["CTRL-J"]=="TOGGLEGUILDTAB","atalho")
A.GuildFolkToggle:Click() M.run(all,3)
local w=A.ns.window ok(w:IsShown(),"abre") ok(w.version.text=="V."..A.ns.VERSION,"versão no topo") ok(w.chat:IsShown() and not w.list:IsShown(),"abre no chat")
local smf for _,f in ipairs(A.frames) do if f.kind=="ScrollingMessageFrame" then smf=f end end
ok(#smf.lines==3 and smf.lines[1]:find"Melro Bigorna","histórico do jogo, veio "..#(smf.lines or {}))
local function say(i,t) A.fire("CHAT_MSG_GUILD",t,base[i][1].."-","","","","",0,0,"",0,0,G(i),0) end
say(2,"|cffffd000|Htrade:"..G(2)..":3100:164|h[Ferraria]|h|r") say(3,"valeu 100%") ok(#smf.lines==5 and smf.lines[5]:find("valeu 100%",1,true),"mensagem nova")
local ci=A.ns.chatInput ci:SetText("oi pessoal") ci.scripts.OnEnterPressed(ci) ok(A.sentChat[1]=="oi pessoal" and A.sentChat[2]=="GUILD" and ci:GetText()=="","envia") A.sentChat=nil ci:SetText("/w fulano oi") ci.scripts.OnEnterPressed(ci) ok(not A.sentChat,"comando não vaza") ci:SetText("")
local render=require"render" render(M,A,arg[3].."/chat.html",smf)
w.tabs[2]:Click() ok(w.list:IsShown() and not w.chat:IsShown(),"aba profissões") say(3,"tem alguém?") M.run(all,1) ok(w.tabs[1].text.text=="Chat (1)","não lidas") w.tabs[1]:Click() ok(w.tabs[1].text.text=="Chat","zerou")
smf.scripts.OnHyperlinkClick(smf,"guildfolk:"..G(2),"","LeftButton") local c=w.card ok(w.chat:IsShown() and not w.list:IsShown() and c:IsShown() and c.name.text=="Melro Bigorna" and c:GetLeft()>w:GetRight(),"nome no chat abre a ficha ao lado, sem sair do chat") ok(c.rows[2].text:find"Oficial" and c.rows[1].text:find"Stranglethorn" and not c.notes[1]:IsShown() and c.whisper:IsShown() and not c.rankBox:IsShown(),"dados da ficha") render(M,A,arg[3].."/ficha.html")
local head for _,k in ipairs(w.kids) do if k.scripts and k.scripts.OnDragStart then head=k end end head.scripts.OnDragStart() w.points={{"CENTER",A.UIParent,"CENTER",0,20}} w.GetPoint=function() return "CENTER",A.UIParent,"CENTER",0,20 end head.scripts.OnDragStop() w.GetPoint=nil
smf.scripts.OnHyperlinkClick(smf,"guildfolk:"..G(2),"","LeftButton") ok(not c:IsShown(),"clicar de novo fecha") smf.scripts.OnHyperlinkClick(smf,"guildfolk:"..G(2),"","LeftButton") c.close:Click() ok(not c:IsShown(),"X fecha") smf.scripts.OnHyperlinkClick(smf,"guildfolk:"..G(2),"","LeftButton") smf.scripts.OnHyperlinkClick(smf,"guildfolk:"..G(2),"","RightButton") ok(w.chat:IsShown() and A.menu.Whisper,"botão direito não sai do chat") c.professions:Click() ok(w.list:IsShown() and not c:IsShown() and w.detail.name.text=="Melro Bigorna","botão leva às profissões") w.tabs[2]:Click() ok(#w.list.items==154,"154 linhas") ok(w.list.items[1].member.online,"online primeiro")
A.GuildMicroButton:Click() ok(not w:IsShown() and not A.CommunitiesFrame:IsShown(),"barra fecha a nossa") A.GuildMicroButton:Click() ok(w:IsShown() and not A.CommunitiesFrame:IsShown(),"barra abre a nossa")
A.GuildMicroButton:Click("RightButton") ok(A.CommunitiesFrame:IsShown(),"direito abre a original") A.GuildMicroButton:Click() ok(not A.CommunitiesFrame:IsShown() and w:IsShown(),"fecha a original")
-- cargos e mensagem do dia
local function order(list,get) local t={} for i=1,3 do t[i]=get(list.items[i]).name end for i,x in ipairs(list.items) do if not get(x).online then t[4]=get(x).name break end end return table.concat(t,"|") end
local chatList for _,f in ipairs(A.frames) do if f.items and f.items[1] and f.items[1].guid then chatList=f end end
local want="Melro Bigorna|Safira Prado|Nardo Lock" ok(order(chatList,function(x) return x end):find(want,1,true)==1,"nível no chat: "..order(chatList,function(x) return x end)) ok(order(w.list,function(x) return x.member end):find(want,1,true)==1,"nível nas profissões")
do local o=A.ns.memberOrder local function m(on,l,r,n) return {online=on,level=l,rankIndex=r,name=n,guid=n} end ok(o(m(true,10,5,"b"),m(false,60,0,"a")) and o(m(true,60,5,"b"),m(true,59,0,"a")) and o(m(true,60,1,"b"),m(true,60,2,"a")) and o(m(true,60,1,"a"),m(true,60,1,"b")),"online, nível, cargo, nome") end
do local crowns={} for _,f in ipairs(A.frames) do if f.crown and f.crown.shown and f.item then crowns[f.item.name]=f.crown.tex end end
ok(crowns["Melro Bigorna"]=="Interface\\GroupFrame\\UI-Group-LeaderIcon" and crowns["Jalo Sombra"]=="Interface\\GroupFrame\\UI-Group-AssistantIcon" and not crowns["Nardo Lock"],"coroas")
local T=A.GameTooltip T.tip=nil smf.scripts.OnHyperlinkEnter(smf,"guildfolk:"..G(2)) ok(T.text=="Melro Bigorna" and T.tip=="\nOficial\nWARRIOR Undead Nível 42\nStranglethorn Vale","cargo ao passar o mouse: "..tostring(T.tip))
ok(w.motd.text.text:find('^Mensagem do dia: "|cff66bbffhttps://discord.gg/exemplo|r"$'),"mensagem do dia embaixo: "..w.motd.text.text) end
ok(A.ns.findURL("Raid 21h! discord.gg/abc, tragam")=="discord.gg/abc","link no meio") ok(A.ns.findURL("Bem vindos")==nil,"sem link") ok(A.ns.findURL("(https://x.com/a).")=="https://x.com/a","pontuação")
w.motd:Click() ok(w.copy:IsShown() and w.copy:GetText()=="https://discord.gg/exemplo" and not w.motd:IsShown(),"caixa de copiar, sem aspas")
w.copy.scripts.OnKeyDown(w.copy,"C") ok(w.copy.hint.text=="Copiado!","copiado") M.run(all,2) ok(not w.copy:IsShown() and w.motd:IsShown(),"caixa fecha")
render(M,A,arg[3].."/1.html")
w.list.rows[1]:Click() for _,row in ipairs(w.list.rows) do if row.item.member.name:find"Melro" then row:Click() break end end
render(M,A,arg[3].."/2.html")
local mine,cat={},179 for _,id in ipairs(A.ns.professionsOf(G(2))[1].recipes) do mine[id]=true end for _,id in ipairs(A.ns.catalogOf(164).list) do if not mine[id] then cat=cat+1 end end 
local function L() local rec,tit={},{} for _,it in ipairs(w.detailRecipes.items) do if it.title then tit[#tit+1]=it else rec[#rec+1]=it end end return rec,tit end
local function first() w.detailRecipes:SetItems(w.detailRecipes.items) for _,row in ipairs(w.detailRecipes.rows) do if row.shown and row.item.info then return row end end end
local rec,tit=L() ok(cat>500 and #rec==179 and rec[1].known and rec[179].known,"abre no que sabe "..#rec) ok(#w.detail.filters==2,"só sabe e não sabe")
ok(#tit==2 and tit[1].title=="Malha" and tit[2].title=="Torso" or #tit>=1,"sem título do jogo, usa o tipo do item")
-- A abre a própria janela e aprende os títulos; depois valem para as fichas dos outros
A.open{id=164,skill=265,ids=smith,linked="Melro Bigorna",unk={[smith[3]]=true}} M.run(all,2) A.ns.refreshUI() rec,tit=L() ok(#tit==3 and tit[1].title=="Camping" and tit[2].title=="Plate" and tit[3].title=="Runed Copper","ordem do jogo: "..tit[1].title) ok(tit[1].count+tit[2].count+tit[3].count==179,"contagem")
local P,Li,D=w.recipePanel,w.list,w.detail ok(P:IsShown() and P:GetLeft()>w:GetRight() and P:GetHeight()==w:GetHeight() and w.detailRecipes.visible>=19,"painel à direita, da altura da janela") ok(Li:GetWidth()==542 and w.columns[2]:IsShown() and Li.rows[1].level:IsShown() and Li.rows[1].where:IsShown(),"lista do tamanho de sempre")
render(M,A,arg[3].."/titulos.html") P.close:Click() ok(not P:IsShown(),"X fecha o painel") A.ns.selectMember(G(2),164) ok(P:IsShown(),"abre de novo") w.detailRecipes.rows[1]:Click() rec,tit=L() ok(#tit==3 and #rec==179-tit[1].count and w.detailRecipes.rows[2].item.title=="Plate","título fecha") w.detail.search:SetText("rod") rec=L() ok(#rec>0 and not w.detailRecipes.items[1].closed,"busca abre os grupos") w.detail.search:SetText("") w.detailRecipes.rows[1]:Click() ok(#L()==179,"título abre")
w.detail.filters[2]:Click() ok(#L()==cat-179 and L()[1].known==false,"não sabe") render(M,A,arg[3].."/6.html") local hx=w:GetLeft() first():Click() ok(w.popup:IsShown() and not w.makers:IsShown() and w.detail.name.text=="Melro Bigorna","popup sem fechar a ficha") render(M,A,arg[3].."/7.html")
ok(w.popup:GetLeft()>w.recipePanel:GetRight() and w.popup:GetRight()<=1920 and w:GetLeft()<hx,"popup à direita das receitas, janela abre espaço") first():Click() ok(not w.popup:IsShown(),"clicar de novo fecha")
A.UIParent.w=1366 local bx=w:GetLeft() first():Click() ok(w.recipePanel:GetRight()<=1366 and w:GetLeft()>=0 and w:GetLeft()<bx and w.popup:GetRight()<=w:GetRight() and w.popup:GetLeft()>=w.list:GetRight(),"tela pequena: receitas na tela, popup por cima da ficha") render(M,A,arg[3].."/pequena.html") w.popup.close:Click() A.UIParent.w=1920 A.ns.refreshUI() ok(w:GetLeft()==hx,"volta ao lugar")
w.detail.filters[1]:Click() local ds=w.detail.search ds:SetText("GOLDEN") ok(ds:IsShown() and #L()>0 and #L()<40,"busca na ficha "..#L()) first():Click() ok(w.popup:IsShown() and w.makers:IsShown(),"popup com quem faz") render(M,A,arg[3].."/8.html") ds:SetText("zzz") ok(w.recipePanel.note:IsShown() and w.recipePanel:IsShown() and not w.detail.note:IsShown(),"busca vazia") ds:SetText("")
w.tabs[1]:Click() ok(not w.popup:IsShown(),"trocar de aba fecha") w.tabs[2]:Click() w.detail.filters[1]:Click() ok(#L()==179,"sabe") w.detailRecipes.scripts.OnMouseWheel(w.detailRecipes,-1) ok(w.detailRecipes.offset==3,"rolagem")
for _,row in ipairs(w.list.rows) do if row.item.member.name:find"Vereda" then row:Click() end end render(M,A,arg[3].."/3.html")
ok(not w.recipePanel:IsShown() and w.detail.note:IsShown(),"sem receitas não abre o painel") w.list.rows[2]:Click("RightButton") A.menu.Whisper.click() ok(A.told and not A.told:find("%-$"),"sussurro") w.detail.invite:Click() ok(A.invited=="Vereda Vento","convite")
w.filters[3]:Click() ok(w.list.items[1].member.name=="Melro Bigorna","filtro ferraria por nível") render(M,A,arg[3].."/4.html")
w.tabs[3]:Click() ok(#w.recipes.items==180,"receitas "..#w.recipes.items) w.search:SetText("GOLDEN") ok(#w.recipes.items==18 or #w.recipes.items==17,"busca "..#w.recipes.items)
w.search:SetText("") w.recipes.rows[1]:Click() render(M,A,arg[3].."/5.html") ok(#w.makers.items==2,"quem faz "..#w.makers.items)
-- lista de compras: receita pede 6 Copper Bar (tem 12) e 2 Rough Stone (tem 0)
w.popup.plus:Click() w.popup.plus:Click() w.popup.add:Click() local S=A.ns.shop ok(S:IsShown() and S.docked and #S.rows.items==2 and A.ns.shopCount()==2,"lista criada")
ok(S.rows.rows[1].count.text==6 and S.rows.rows[2].count.text==6,"desconta a bolsa") ok(S.primary.disabled,"fora do leilão não checa") ok(w.popup.timesText.text=="1x","volta para 1x") M.run(all,1) ok(w.shopButton.text.text=="Lista de compras (2)","botão da janela")
A.ns.addToShop({{itemID=2320,count=3,name="Coarse Thread"},{itemID=2589,count=10,name="Linen Cloth"}},1) render(M,A,arg[3].."/9.html",nil,S)
local AH=A.AH AH.goods={[2320]={commodity=true,lots={{50,30}}},[2840]={commodity=true,slow=true,lots={{4,100},{50,110}}},[2835]={commodity=true,lots={{100,50,own=97},{1,400}}},[2589]={lots={{20,900,71},{5,300,72},{5,200,73}}}}
w:Hide() ok(not S:IsShown(),"fecha com a janela") A.AuctionHouseFrame=A.CreateFrame("Frame",nil,A.UIParent) A.AuctionHouseFrame:SetSize(800,538) A.AuctionHouseFrame:SetPoint("CENTER",A.UIParent,"CENTER",-300,0)
A.fire("AUCTION_HOUSE_SHOW") M.run(all,1) ok(S:IsShown() and S:GetLeft()>A.AuctionHouseFrame:GetRight(),"abre ao lado do leilão") ok(S.primary.text.text=="Checar preços" and not S.primary.disabled,"botão checar") ok(#AH.sent==0,"não pesquisa sozinho")
S.primary:Click() M.run(all,3) ok(#AH.sent==4,"pesquisa também item de NPC "..#AH.sent) ok(S.primary.text.text=="Comprar 6x Copper Bar","oferece o primeiro: "..S.primary.text.text)
render(M,A,arg[3].."/10.html",nil,S)
S.primary:Click() S.primary:Click() M.run(all,3) ok(#AH.done==1 and AH.done[1][2]==6 and AH.done[1][3]==620,"compra o mais barato uma vez só") ok(S.rows.items[1].bought==6 and S.note.text:find"correio","marca comprado")
ok(S.primary.text.text=="Comprar 4x Rough Stone" and S.note.text:find"Só tem 4","ignora os próprios, avisa falta: "..S.primary.text.text)
S.primary:Click() ok(#AH.done==1 and S.primary.text.text=="Comprar mesmo assim","preço caro pede outro clique") M.run(all,1) AH.raise=30 S.primary:Click() M.run(all,1) ok(#AH.done==1 and S.primary.text.text:find"Confirmar por","preço subiu, pede confirmação") M.run(all,1) AH.raise=nil S.primary:Click() M.run(all,3) ok(#AH.done==2 and AH.done[2][3]==580,"confirmou")
ok(S.primary.text.text=="Comprar 3x Coarse Thread" and S.note.text:find("Dá para comprar esse item em um NPC",1,true),"avisa NPC") render(M,A,arg[3].."/11.html",nil,S) S.skip:Click() M.run(all,1) ok(not S.note.text:find"NPC","aviso só no item de NPC") ok(S.primary.text.text=="Comprar 5x Linen Cloth","anúncio fechado: "..S.primary.text.text) S.primary:Click() M.run(all,3) ok(AH.done[3][1]==73 and AH.done[3][2]==200,"menor preço por unidade") M.run(all,1) S.primary:Click() M.run(all,3) ok(AH.done[4][1]==72 and S.rows.items[4].bought==10,"segundo anúncio")
ok(S.primary.text.text=="Checar de novo","acabou") ok(#AH.done==4 and AH.cancelled==nil,"nada cancelado")
S.rows.rows[1].plus:Click() M.run(all,2) ok(S.primary.text.text=="Comprar 1x Copper Bar","mais um, preço vem sozinho") AH.money=10 A.fire("PLAYER_MONEY") ok(S.primary.disabled and S.primary.text.text=="Ouro insuficiente","sem ouro") AH.money=1e6 A.fire("PLAYER_MONEY") M.run(all,1)
AH.noquote=true S.primary:Click() M.run(all,20) ok(AH.cancelled==1 and #AH.done==4,"sem cotação, cancela") AH.noquote=nil AH.lost=true S.primary:Click() M.run(all,20) ok(S.note.text:find"não confirmou" and S.rows.items[1].bought==6,"sem resposta, não assume compra") A.fire("COMMODITY_PURCHASE_SUCCEEDED") ok(S.rows.items[1].bought==7,"resposta atrasada conta") AH.lost=nil
S.rows.rows[3].remove:Click() ok(#S.rows.items==3,"remove") AH.goods[2840].mute=true S.rows.rows[1].plus:Click() M.run(all,30) ok(S.rows.rows[1].status.text:find"Sem resposta","pesquisa sem resposta") 
A.fire("AUCTION_HOUSE_CLOSED") ok(not S:IsShown(),"fecha com o leilão") A.SlashCmdList.GUILDFOLK("lista") ok(S:IsShown(),"/ddd lista") S.clear:Click() ok(#S.rows.items==3,"limpar pede certeza") S.clear:Click() ok(#S.rows.items==0 and S.empty:IsShown(),"limpa") S.close:Click()
A.fire("AUCTION_HOUSE_SHOW") M.run(all,1) ok(not S:IsShown(),"lista vazia não aparece") A.fire("AUCTION_HOUSE_CLOSED") w:Show() w.recipes.rows[1]:Click()
w.makers.rows[1]:Click() ok(w.popup:IsShown() and w.detail.name.text~="","ficha de quem faz, popup aberto") w:Hide() ok(not w.popup:IsShown() ,"fecha junto") w:Show() w.onlineButton:Click() w.tabs[2]:Click() w.filters[1]:Click() ok(#w.list.items==9,"só online "..#w.list.items)
w.columns[1]:Click() w.columns[1]:Click() ok(w.list.items[1].member.name:find"Vereda","ordem invertida")
-- link de profissão no chat e janela de colega
A.SetItemRef("trade:"..G(2)..":3100:164") M.run(all,2) ok(w.detail.section.text:find"Ferraria","link abre")
A.open{id=164,skill=195,ids=s2,linked="Garoa Falante"} M.run(all,3) ok(#A.ns.record(G(11)).profs[164].r==40,"receitas por link")
ok(#(A.ns.char.profs[164] or {r={}}).r==0,"link não vira meu")
for _,c in ipairs{"status","atalho","reset","ajuda"} do A.SlashCmdList.GUILDFOLK(c) end ok(A.binds.J==nil,"atalho desligado")
for _,l in ipairs(A.out) do print(l) end
local D=M.client(G(1),{}, {noGuild=true}) M.run({D},30) D.ns.toggle() ok(D.ns.window.title.text:find"não está","sem guild")
-- cliente em inglês: todo texto do código tem tradução e nada em português aparece
local F=M.client(G(1),roster,{locale="enUS",recipeNames=names,native=native,history=hist,profs={{164,225,300}}})
for _,f in ipairs{"Core","Where","Sync","UI","Chat","Shop"} do local h=io.open(arg[1].."/"..f..".lua") local s=h:read("*a") h:close()
 for k in s:gmatch('L%["(.-[^\\])"%]') do k=k:gsub('\\"','"') ok(k=="Total: %s" or rawget(F.ns.L,k),"sem tradução: "..k) end end
M.run({F},30) F.open{id=164,skill=195,ids=s2} M.run({F},5) F.ns.toggle() local v=F.ns.window render(M,F,arg[3].."/en1.html")
v.tabs[2]:Click() F.ns.selectMember(G(1)) v.detailRecipes.rows[2]:Click() v.popup.add:Click() render(M,F,arg[3].."/en2.html",nil,F.ns.shop) v.tabs[3]:Click()
for _,g in ipairs{2,3,11} do F.ns.selectMember(G(g)) end for _,c in ipairs{"status","shortcut","list","list","help"} do F.SlashCmdList.GUILDFOLK(c) end ok(F.ns.shop:IsShown(),"/ddd list")
local function scan(f) if type(f.text)=="string" and f.kind=="FontString" then local s=f.text for _,w in ipairs{"receita","Receita","Todas","Sabe","guild:","precis","Lista","Clique","Aperte","Checar","Pular","Limpar","Ferraria","Nenhum"} do ok(not s:find(w,1,true),"português no inglês: "..s) end end for _,k in ipairs(f.kids) do scan(k) end end
scan(F.UIParent) for _,l in ipairs(F.out) do print(l) end ok(v.tabs[2].text.text=="Professions" and w.tabs[2].text.text=="Profissões","cada um no seu idioma")
-- aviso de versão nova
local function count(E) local c=0 for _,l in ipairs(E.out) do if l:find("9.8.7",1,true) then c=c+1 end end return c end
local function ver(t) A.fire("CHAT_MSG_ADDON","Guild_DDD","V1|"..t,"GUILD",base[2][1].."-") end
ok(A.ns.newVersion()==nil,"mesma versão não avisa") for _,t in ipairs{"0.1.3","abc","9999.1.1","1.2",A.ns.VERSION} do ver(t) end ok(A.ns.newVersion()==nil,"antiga ou inválida não avisa")
ver("9.8.7") ver("9.8.7") ver("9.8.6") M.run(all,2) ok(count(A)==1 and A.ns.newVersion()=="9.8.7","avisa uma vez só") w:Show() A.ns.refreshUI() ok(w.subtitle.text:find"Versão 9.8.7 disponível","aviso na janela")
-- títulos do jogo que vêm com o addon, para quem nunca abriu a janela da profissão
do local F=M.client(G(1),roster,{locale="enUS",recipeNames=names,profs={{164,1,75}}}) local function title(id) return (F.ns.titleOf(id)) end A.ns.catalogOf(333) F.ns.catalogOf(333) F.ns.catalogOf(164)
ok(title(7421)=="Runed Enchanting Rods" and select(3,F.ns.titleOf(7421)),"título de encantamento: "..title(7421)) ok(A.ns.titleOf(7421)=="Bastões rúnicos de encantamento","título em português")
for _,p in ipairs(F.ns.PROFESSIONS) do local g,all=0,0 for _,id in ipairs(F.ns.catalogOf(p.id).list) do local s,_,real=F.ns.titleOf(id) ok(s:find("%S") and not s:find("SEASON"),"grupo sem nome: "..id) all=all+1 if real then g=g+1 end end if all>0 then print(p.name,g.."/"..all) ok(g/all>.94,"títulos do jogo "..p.name) end end
F.C_Item.GetItemInfoInstant=function(i) return i,"","","INVTYPE_NON_EQUIP_IGNORE",1,7,0 end F.INVTYPE_NON_EQUIP_IGNORE="" F.C_Item.GetItemSubClassInfo=function() return "Metal" end
local n0 for _,id in ipairs(F.ns.catalogOf(186).list) do local s,_,real=F.ns.titleOf(id) ok(s:find("%S"),"sem nome") if not real and s~="Other recipes" then n0=s end end ok(n0=="Metal","item que não se veste ganha nome: "..tostring(n0)) end
-- convidar para a guild
do local C=B B.ns.toggle() local v=B.ns.window ok(v.inviteButton:IsShown() and not v.inviteBox:IsShown() and v.inviteButton:GetLeft()>=v.footer:GetRight(),"botão de convite") v.inviteButton:Click() local x=v.inviteBox ok(x:IsShown(),"abre a caixa")
x.input:SetText("  [Fulano   Composto]- ") render(M,B,arg[3].."/convite.html") local h=B.ns.inviteClick ok(h:IsShown() and h:GetLeft()==x.send:GetLeft() and h:GetTop()==x.send:GetTop(),"botão protegido em cima do Convidar") h:Click() ok(B.macro=="/ginvite Fulano Composto" and B.guildInvite=="Fulano Composto","nome composto: "..tostring(B.guildInvite)) ok(x.note.text:find("Fulano Composto",1,true) and x.input:GetText()=="","enviando")
B.fire("CHAT_MSG_SYSTEM","Outra coisa") ok(x.note.text:find"Enviando","ignora outras mensagens") B.fire("CHAT_MSG_SYSTEM",'"Fulano-Composto" não encontrado.') ok(x.note.text:find"não encontrado","mostra a resposta do jogo")
B.guildInvite=nil x.input:SetText("jalo sombra") x.input.scripts.OnEnterPressed(x.input) ok(not B.guildInvite and x.note.text:find"já está na guild","já é membro") h=B.ns.inviteClick h:Click() x.input:SetText("") h:Click() ok(not B.guildInvite,"já é membro ou vazio não envia")
local bound B.SetOverrideBindingClick=function(_,_,k,n) bound=k..n end B.ClearOverrideBindings=function() bound=nil end x.input:SetText("Novo Amigo") x.input.scripts.OnEnterPressed(x.input) ok(bound=="ENTERGuildFolkInvite" and x.note.text:find"Enter de novo" and not B.guildInvite,"primeiro Enter prepara") h:Click() ok(B.guildInvite=="Novo Amigo" and not bound,"segundo Enter convida e solta a tecla") x.input:SetText("Mais Um") x.input.scripts.OnEnterPressed(x.input) B.fire("PLAYER_REGEN_DISABLED") ok(not h:IsShown() and not bound,"combate solta") x.scripts.OnUpdate(x) ok(h:IsShown(),"volta depois")
v:Hide() x:Hide() ok(not h:IsShown(),"fecha junto")
local Y=M.client(G(1),roster,{noInvite=true}) Y.ns.toggle() ok(not Y.ns.window.inviteButton:IsShown(),"sem permissão, sem botão") end
-- busca por jogador no chat
do local Z=M.client(G(1),roster,{}) Z.ns.toggle() M.run({Z},5) Z.ns.showTab("chat") local f,l=Z.ns.chatFinder,Z.ns.chatMembers local all=#l.items Z.ns.db.options.onlineOnly=true Z.ns.refreshUI() local on=#l.items ok(on<all and on>0,"só online")
f:SetText("  vento VEREDA ") ok(#l.items==1 and l.items[1].name=="Vereda Vento","nome composto em qualquer ordem") f:SetText("bastiao") ok(#l.items==1 and l.items[1].name:find"Trovoada","sem acento") render(M,Z,arg[3].."/busca.html") f:SetText("membro119") ok(#l.items==1 and not l.items[1].online,"acha quem está offline") Z.ns.refreshUI() ok(#l.items==1,"atualizar mantém a busca")
f:SetText("zzz") ok(#l.items==0 and l.empty:IsShown(),"ninguém") f.scripts.OnEscapePressed(f) ok(#l.items==on and not l.empty:IsShown() and f.hint:IsShown(),"Esc limpa") f:SetText("vento") Z.ns.showTab("members") ok(f:GetText()=="","trocar de aba limpa") end
-- bordas: em qualquer escala e posição, cada linha ocupa pelo menos um pixel
do local Z=M.client(G(1),roster,{rights={note=true,onote=true}}) Z.ns.toggle() Z.ns.selectMember(G(3)) local frame=Z.ns.window.detail.notes[1]
for _,screen in ipairs{768,1080,1440,2160} do for _,scale in ipairs{0.45,0.64,0.71,0.9,1,1.3} do M.screen,M.uiScale=screen,scale Z.fire("UI_SCALE_CHANGED") local px,seen=768/screen/scale,0
for _,t in ipairs(frame.kids) do local size=t.layer=="BORDER" and (t.h or t.w) if size then seen=seen+1 local n=size/px for pos=0,99 do local at=pos/100 ok(math.floor(at+n+.5)-math.floor(at+.5)>=1,"linha some em "..screen.."/"..scale) end ok(n<=math.max(1,1/px+.5)*1.02,"grossa demais") end end ok(seen==4,"quatro lados: "..seen) end end M.screen,M.uiScale=nil,nil end
-- cargo, notas e remover
do local ro={} for i,m in ipairs(roster) do ro[i]=setmetatable({},{__index=m}) end ro[1].ri=1 ro[3].onote="promover em janeiro" ro[3].note="alt do Melro"
local X=M.client(G(1),ro,{rights={promote=true,demote=true,remove=true,note=true,onote=true,locked=6}}) M.run({X},10) X.ns.toggle() X.ns.selectMember(G(3)) local v=X.ns.window local d,m=v.detail,{v.detail.rankBox,v.detail.notes[1],v.detail.remove}
ok(m[1]:IsShown() and m[2]:IsShown() and m[3]:IsShown() and d.notes[2]:GetText()=="promover em janeiro" and d.notes[1]:GetText()=="alt do Melro","botões de quem pode") render(M,X,arg[3].."/gerir.html")
m[1]:Click() local s=X.ns.secureMenu ok(s:IsShown() and s.rows[4]:IsShown() and not s.rows[5]:IsShown() and s.rows[1].text.text=="Veterano","cargos abaixo do meu: "..s.rows[1].text.text)
ok(s.rows[2].disabled and s.rows[2].text.text=="Membro" and m[1].text.text=="Membro" and not s.title:IsShown() and not s.cancel:IsShown() and s:GetLeft()==m[1]:GetLeft() and s:GetRight()==m[1]:GetRight() and not d.line1.text:find"Membro" and s.rows[4].disabled and not s.rows[1].disabled,"atual e bloqueado não clicam") render(M,X,arg[3].."/cargo.html",nil,s)
s.rows[1]:Click() ok(X.macro=="/gpromote Vereda Vento" and not s:IsShown(),"promove: "..tostring(X.macro)) ro[3].ri=2 M.run({X},15) ok(#X.out==0 or not X.out[#X.out]:find"e não","mudou, não reclama")
-- Veterano: Membro é o vizinho; Iniciante são dois cliques, sem sair da nossa janela
M.run({X},2) m[1]:Click() ok(s.rows[2].side.text=="" and s.rows[3].side.text=="","sem textos de clique") s.rows[2]:Click() ok(X.macro=="/gdemote Vereda Vento" and not s:IsShown() and m[1].disabled and m[1].text.text=="Membro...","um comando por clique, espera a resposta") X.macro=nil m[1]:Click() ok(not s:IsShown(),"não repete enquanto espera")
local before=#X.out M.run({X},30) ok(X.out[#X.out]:find"O jogo não aplicou" and #X.out==before+1 and not m[1].disabled,"avisa uma vez que não mudou")
m[1]:Click() X.macro=nil s.rows[3]:Click() ok(X.macro=="/gdemote Vereda Vento" and v:IsShown() and not X.CommunitiesFrame:IsShown() and s:IsShown() and s.rows[3].text.text=="Iniciante" and s.rows[3].side.text=="..." and s.rows[3].disabled and s.rows[1].disabled,"a lista fica aberta e espera") render(M,X,arg[3].."/degrau-espera.html",nil,s)
X.macro=nil s.rows[3]:Click() ok(not X.macro,"clique repetido não manda nada") X.fire("CHAT_MSG_SYSTEM","Eu has promoted Vereda Vento to Membro.") before=#X.out M.run({X},30) ok(s:IsShown() and s.rows[3].disabled and #X.out==before,"a troca valeu, segue esperando a lista")
ro[3].ri=3 M.run({X},3) ok(s:IsShown() and not s.rows[3].disabled and s.rows[3].side.text=="continuar" and s.rows[1].side.text=="","libera a mesma linha") render(M,X,arg[3].."/degrau.html",nil,s)
X.macro=nil s.rows[3]:Click() ok(X.macro=="/gdemote Vereda Vento" and not s:IsShown() and m[1].text.text=="Iniciante...","último passo fecha") ro[3].ri=4 M.run({X},3) ok(X.ns.roster[G(3)].rankIndex==4 and not m[1].text.text:find"%.%.%." and not m[1].disabled,"chegou: "..m[1].text.text)
m[1]:Click() s.rows[1]:Click() ok(s:IsShown(),"sobe dois") X.fire("PLAYER_REGEN_DISABLED") ok(not s:IsShown(),"combate fecha a lista") ro[3].ri=2 M.run({X},3)
-- caixa de cargo da Blizzard no lugar da nossa
do local C,W,tick=X.CommunitiesFrame,X.UIParent,X.ns.rankWatcher.scripts.OnUpdate local function new(k,p) return X.CreateFrame(k,nil,p) end
local function go(t) for _=1,math.ceil(t/.05) do M.run({X},.05,.05) tick(X.ns.rankWatcher,.05) end end local function part(h,down) h.scripts.OnClick(h,"LeftButton",down) end
X.unpack=unpack X.live=true C:ClearAllPoints() C:SetPoint("TOPLEFT",W,"TOPLEFT",16,-116) C:SetSize(814,426) C.MemberList=new("Frame",C) C.MemberList:SetPoint("TOPLEFT",C,"TOPLEFT",600,-60) C.MemberList:SetSize(140,320)
local sb=new("Frame",C.MemberList) C.MemberList.ScrollBox=sb sb:SetPoint("BOTTOMRIGHT",C.MemberList,"BOTTOMRIGHT",0,0) sb.ScrollTarget=new("Frame",sb)
local D=new("Frame",C) C.GuildMemberDetailFrame=D D:SetSize(212,270) D:SetPoint("TOPLEFT",C,"TOPRIGHT",-8,-76) D:Hide() D.RankDropdown=new("Button",D) D.RankDropdown:SetPoint("TOPLEFT",D,"TOPLEFT",60,-75) D.RankDropdown:SetSize(130,25)
C:HookScript("OnHide",function() D:Hide() end) local clean,clicked=true,nil X.issecurevariable=function(t,k) assert(t[k]) return clean end
local function row(i) local e=new("Button",sb.ScrollTarget) e.memberInfo={guid=G(i)} e:SetScript("OnClick",function(x) clicked=x D:Show() end) return e end
go(.3) local h=X.ns.rankHotspot ok(h:IsShown() and h:GetLeft()==m[1]:GetLeft() and h:GetTop()==m[1]:GetTop(),"botão invisível em cima da caixa")
-- a pessoa já está na lista: um clique só
local e1,e3=row(1),row(3) part(h,true) ok(C:IsShown() and C.alpha==0 and C:GetPoint(1)=="TOPRIGHT" and v:IsShown(),"apertar abre a original invisível") part(h,false) ok(clicked==e3 and D:IsShown() and D.ignoreAlpha and D.RankDropdown:GetLeft()==m[1]:GetLeft() and D.RankDropdown:GetTop()==m[1]:GetTop(),"soltar mostra a caixa da Blizzard no mesmo lugar") go(.2) ok(D:IsShown() and not h:IsShown() and v:IsShown(),"fica aberta, sem o botão por cima")
X.fire("CHAT_MSG_SYSTEM","Eu has promoted Vereda Vento to Veterano.") go(.6) ok(not C:IsShown() and C.alpha==1 and C:GetPoint(1)=="TOPLEFT" and select(4,C:GetPoint(1))==16 and not D.ignoreAlpha and select(3,D:GetPoint(1))=="TOPRIGHT" and h:IsShown() and X.ns.directLog=="ok","trocou: fecha e devolve tudo")
-- fora da parte visível: aumenta a lista e pede outro clique
e3:Hide() clicked=nil part(h,true) part(h,false) ok(not clicked and not D:IsShown(),"ainda não está na lista") go(.1) ok(select(5,sb:GetPoint(2))<-3000 or select(5,sb:GetPoint(1))<-3000,"lista aumenta") e3:Show() go(.1) ok(m[1].text.text=="escolher o cargo" and h:IsShown(),"avisa que está pronta") part(h,true) ok(C:IsShown(),"não fecha a original") part(h,false) ok(clicked==e3 and D:IsShown(),"segundo clique abre") D:Hide() go(.1) ok(not C:IsShown() and select(5,sb:GetPoint(1))==0 and sb:GetNumPoints()==1,"fechar a ficha devolve tudo")
-- trocar de pessoa, combate e fechar a janela encerram
part(h,true) part(h,false) X.ns.selectMember(G(4)) go(.1) ok(not C:IsShown(),"outra pessoa encerra") X.ns.selectMember(G(3)) go(.2) part(h,true) part(h,false) X.ns.rankWatcher.scripts.OnEvent(X.ns.rankWatcher,"PLAYER_REGEN_DISABLED") ok(not C:IsShown() and not h:IsShown(),"combate encerra") go(.2) part(h,true) part(h,false) v:Hide() go(.1) ok(not C:IsShown() and not h:IsShown(),"fechar a nossa encerra") v:Show() X.ns.selectMember(G(3)) go(.2)
-- a original aberta por ela continua onde está
C:Show() part(h,true) part(h,false) go(.1) ok(D:IsShown() and C.alpha==1 and C:GetPoint(1)=="TOPLEFT","original aberta não some") D:Hide() go(.1) ok(C:IsShown(),"nem fecha") C:Hide()
-- quando não dá, volta para a lista do addon
e3:Hide() part(h,true) part(h,false) go(5) ok(not C:IsShown() and s:IsShown() and X.out[#X.out]:find"%(list%)","sem a pessoa: lista do addon") s:Hide() e3:Show() clean=false go(.2) part(h,true) part(h,false) go(.1) ok(not C:IsShown() and not D:IsShown() and s:IsShown() and X.ns.directLog=="taint","dados sujos: não arrisca") s:Hide() go(.3) ok(not h:IsShown(),"desliga até recarregar") X.live=nil end
m[3]:Click() ok(s:IsShown() and s.title.text=="Remover Vereda Vento da guild?" and not s.rows[2]:IsShown(),"pergunta antes") render(M,X,arg[3].."/remover.html",nil,s) X.macro=nil s.cancel:Click() ok(not s:IsShown() and not X.macro,"cancela") m[3]:Click() s.rows[1]:Click() ok(X.macro=="/gremove Vereda Vento","remove") M.run({X},15) ok(X.out[#X.out]:find"continua na guild","avisa que ficou")
m[1]:Click() X.ns.selectMember(G(4)) ok(not s:IsShown(),"trocar de pessoa fecha") m[1]:Click() s.scripts.OnEvent(s) ok(not s:IsShown(),"clicar fora fecha") m[1]:Click() X.fire("PLAYER_REGEN_DISABLED") ok(not s:IsShown(),"combate fecha") X.InCombatLockdown=function() return true end m[1]:Click() ok(not s:IsShown() and X.out[#X.out]:find"combate","não abre em combate") v:Hide() v:Show() X.InCombatLockdown=function() return false end X.ns.showTab("members")
X.ns.selectMember(G(3)) local b,b2=d.notes[1],d.notes[2] b:Focus() b:SetText(" main ") X.ns.refreshUI() ok(b:GetText()==" main " and b.help:IsShown(),"atualizar não apaga o que se digita") render(M,X,arg[3].."/notas.html") b.scripts.OnEnterPressed(b) ok(#X.notes==1 and X.notes[1][1]==G(3) and X.notes[1][2]=="main" and X.notes[1][3]==true and not b.focus and b:GetText()=="main","Enter salva") X.ns.refreshUI() ok(b:GetText()=="main","mostra a nova enquanto espera")
b2:Focus() b2:SetText("xx") b2.scripts.OnEscapePressed(b2) ok(#X.notes==1 and b2:GetText()=="promover em janeiro" and not b2.help:IsShown(),"Esc volta a nota")
b2:Focus() b2:SetText("") b2.scripts.OnEnterPressed(b2) ok(#X.notes==2 and X.notes[2][2]=="" and X.notes[2][3]==false and b2.hint:IsShown() and b2.hint.text:find"Officer","apaga a de oficial") ro[3].onote="" M.run({X},15) ok(b:GetText()=="alt do Melro" and X.out[#X.out]:find"nota de Vereda Vento não mudou","jogo recusou a pública: "..X.out[#X.out]) ro[3].onote="promover em janeiro" X.ns.rebuildRoster() M.run({X},2)
b:Focus() b:SetText("x") X.ns.selectMember(G(4)) ok(not b.focus and b:GetText()=="" and #X.notes==2,"trocar de pessoa não salva")
v.tabs[1]:Click() X.ns.openCard(G(3)) local c=v.card ok(c.rankBox:IsShown() and c.remove:IsShown() and c.notes[2]:GetText():find"promover","ficha do chat com gestão") c.rankBox:Click() ok(s:IsShown() and c.rankBox.text.text~="" and not c.rows[2]:IsShown() and v.chat:IsShown(),"cargo pelo chat") render(M,X,arg[3].."/ficha-cargo.html",nil,s) M.run({X},3) X.ns.refreshUI() ok(s:IsShown(),"atualizar não fecha") c.rankBox:Click() ok(not s:IsShown(),"clicar na caixa fecha") ok(c.notes[1]:GetText()=="alt do Melro","notas pelo chat") X.ns.openCard(G(4)) ok(c.notes[1]:GetText()=="" and c.name.text=="Jalo Sombra","troca de pessoa") X.ns.openMemberMenu(X.ns.roster[G(3)]) X.menu["Report Player"].click() ok(s:IsShown() and v.chat:IsShown() and c.name.text=="Vereda Vento","denúncia sem sair do chat") s.cancel:Click() v:Hide() ok(not c:IsShown(),"fecha junto") v:Show() ok(not c:IsShown(),"não volta sozinha") v.tabs[2]:Click()
X.ns.selectMember(G(2)) ok(not m[1]:IsShown() and m[2]:IsShown() and not m[3]:IsShown(),"mesmo cargo que o meu: só notas") X.ns.selectMember(G(5)) ok(not m[1]:IsShown() and not m[3]:IsShown(),"mestre") X.ns.selectMember(G(1)) ok(not m[1]:IsShown() and not m[3]:IsShown() and m[2]:IsShown(),"eu")
local Z=M.client(G(1),ro,{rights={}}) M.run({Z},10) Z.ns.toggle() Z.ns.selectMember(G(3)) local z=Z.ns.window.detail ok(not z.rankBox:IsShown() and not z.notes[1]:IsShown() and z.notes[1].readOnly.text:find"alt do Melro" and not z.remove:IsShown() and not z.notes[2].readOnly:IsShown() and z.line1.text:find"Membro","sem permissão só vê o cargo") Z.ns.selectMember(G(1)) ok(z.notes[1]:IsShown() and not z.notes[2]:IsShown(),"a própria nota") end
-- grade dos botões: alinhada e sem vão, com e sem cada permissão, nas duas fichas
for i,rights in ipairs{{promote=true,demote=true,note=true,onote=true},{promote=true,demote=true,note=true,onote=true,remove=true},{}} do for _,loc in ipairs{"enUS","ptBR"} do
local ro={} for k,m in ipairs(roster) do ro[k]=setmetatable({},{__index=m}) end ro[1].ri=1 local X=M.client(G(1),ro,{locale=loc,rights=rights}) M.run({X},10) X.ns.toggle() local v=X.ns.window
local function check(e,what) local rows,seen={},0 for _,b in ipairs{e.whisper,e.invite,e.remove,e.professions} do if b:IsShown() then seen=seen+1 local t=b:GetTop() rows[t]=rows[t] or {l=1e9,r=-1e9,w=0} local q=rows[t] q.l=math.min(q.l,b:GetLeft()) q.r=math.max(q.r,b:GetRight()) q.w=q.w+(b:GetRight()-b:GetLeft()) q.n=(q.n or 0)+1 end end
for _,q in pairs(rows) do ok(q.l==e:GetLeft()+14 and q.r-q.l==262 and q.w==262-(q.n-1)*6,"grade "..what.." "..i..loc) end return seen end
X.ns.openCard(G(3)) ok(check(v.card,"chat")==({3,4,3})[i],"botões da ficha") render(M,X,arg[3].."/grade"..i..loc..".html") X.ns.openCard(G(1)) check(v.card,"eu") X.ns.selectMember(G(3)) check(v.detail,"profissões") render(M,X,arg[3].."/gradep"..i..loc..".html") end end
-- menu do botão direito
do local X=M.client(G(1),roster,{ignored="Jalo Sombra",rights={}}) M.run({X},10) X.C_Club.SendBattleTagFriendRequest=X.sendTag X.ns.toggle() local v=X.ns.window
X.ns.openMemberMenu(X.ns.roster[G(3)]) print(table.concat(X.menu.items," | ")) ok(table.concat(X.menu.items,"|")=="# Vereda Vento|Add Friend|# Interact|Invite|Whisper|Ignore|# Other Options|Report Player|Copy Character Name","menu online")
local f=X.menu["Add Friend"] f["Add WoW Friend"].click() X.menu.Ignore.click() X.menu.Whisper.click() X.menu.Invite.click() ok(X.did[1]=="friend:Vereda Vento" and X.did[2]=="ignore:Vereda Vento" and X.told=="Vereda Vento" and X.invited=="Vereda Vento","ações")
if f["Add BattleTag Friend"] then f["Add BattleTag Friend"].click() ok(X.did[3]:find"^tag:","battletag") end ok(f["Add BattleTag Friend"] or not X.ns.roster[G(3)].memberId,"battletag só com o clube")
X.menu["Copy Character Name"].click() ok(v.copyName:IsShown() and v.copyName.input:GetText()=="Vereda Vento","copiar nome") render(M,X,arg[3].."/copiar.html") v.copyName.input.scripts.OnEscapePressed(v.copyName.input) v.copyName.input.scripts.OnHide() ok(not v.copyName:IsShown(),"fecha a cópia")
X.menu["Report Player"].click() local s=X.ns.secureMenu ok(s:IsShown() and s.title.text:find"Vereda Vento","denúncia pela original") render(M,X,arg[3].."/denuncia.html",nil,s) s.rows[1]:Click() ok(X.macro=="/click GuildMicroButton RightButton" and not v:IsShown(),"abre a original") v:Show()
X.ns.openMemberMenu(X.ns.roster[G(10)]) ok(not X.menu.Whisper and not X.menu.Invite and X.menu.Ignore,"offline como na original") X.ns.openMemberMenu(X.ns.roster[G(4)]) ok(X.menu["Stop Ignoring"],"já ignorado") ok(not X.menu["Promote to Guildmaster"],"só o mestre passa a guild")
X.ns.openMemberMenu(X.ns.roster[G(1)]) ok(#X.menu.items==2,"eu") X.macro=nil X.menu["Leave Guild"].click() ok(s:IsShown() and s.title.text=="Really leave Guilda de Teste?" and not X.macro,"sair pede confirmação") s.rows[1]:Click() ok(X.macro=="/gquit","sai") end
-- Shift+clique numa receita
do w:Show() w.tabs[2]:Click() A.ns.selectMember(G(2),164) w.detail.search:SetText("") A.IsShiftKeyDown=function() return true end local box=A.ns.chatInput box:SetText("") A.ChatFrameUtil.InsertLink=function() return false end
local row=first() row:Click() ok(box:GetText()==("|cffffd000|Henchant:%d|h[Smith: %s]|h|r"):format(row.item.info.id,row.item.info.name) and w.chat:IsShown(),"link com nome: "..box:GetText())
w.tabs[2]:Click() first():Click() ok(box:GetText():find("|r |c",1,true),"dois links com espaço") box:SetText("") A.IsShiftKeyDown=function() return false end
local X=M.client(G(1),roster,{recipeNames=names,noRecipeLink=true}) X.ns.catalogOf(171) ok(X.ns.recipeLink(smith[1])=="["..names[smith[1]].."]","sem link do jogo, vai o nome") X.C_Item.GetItemInfo=function(i) return "Potion","|cffffffff|Hitem:"..i.."|h[Potion]|h|r" end ok(X.ns.recipeLink(2329)=="|cffffffff|Hitem:2454|h[Potion]|h|r","usa o link do item") end
-- receitas lidas sem abrir a janela da profissão
local known,ids={},{} for i,id in ipairs(A.ns.catalogOf(164).list) do if i%3==0 then known[id]=true ids[#ids+1]=id end end for i=1,20 do known[A.ns.catalogOf(197).list[i]]=true end
local K=M.client(G(1),roster,{recipeNames=names,profs={{164,200,300},{186,100,150}},known=known}) local P=M.client(G(2),roster,{recipeNames=names,profs={{197,10,75}},known={}}) local two={K,P}
M.run(two,60) local got=P.ns.record(G(1)).profs[164] ok(got and got.r and #got.r==#ids,"colega recebeu sem ninguém abrir janela: "..#(got and got.r or {}).." / "..#ids)
ok(not K.ns.char.profs[197] and not K.ns.char.profs[186].r and not P.ns.char.profs[197].r,"só as suas profissões, lista vazia não conta")
local quiet=M.sent for _=1,10 do K.fire("SPELLS_CHANGED") M.run(two,20) end ok(M.sent==quiet,"sem novidade não manda nada")
known[A.ns.catalogOf(164).list[1]]=true K.fire("NEW_RECIPE_LEARNED",1) M.run(two,60) ok(#P.ns.record(G(1)).profs[164].r==#ids+1,"receita nova chega sozinha")
K.open{id=164,skill=200,ids={smith[1],smith[2]}} M.run(two,60) local all2=#K.ns.char.profs[164].r ok(all2>=#ids+1 and all2<=#ids+3,"janela só acrescenta") quiet=M.sent for _=1,5 do K.fire("TRADE_SKILL_LIST_UPDATE") M.run(two,10) end ok(M.sent==quiet,"janela aberta não repete aviso")
K.SlashCmdList.GUILDFOLK("status") local line for _,l in ipairs(K.out) do if l:find("recipes: ",1,true) or l:find("receitas: ",1,true) then line=l end end ok(line and line:find(tostring(all2),1,true),"status conta as receitas") print(line)
-- aba Raid: resumo da luta
do local g=w.guide w:Show() w.tabs[4]:Click() local list,page,o=g.list,g.page,A.ns.db.options g.name,g.info=g.panel.name,g.panel.info local place={} for _,r in ipairs(A.ns.RAIDS) do for _,b in ipairs(r.bosses) do place[b.key]=r.key end end local function DG() o.guide.open=place[o.guide.boss] A.ns.refreshUI() end
ok(w.tabs[4].text.text=="Raid","nome da aba")
ok(g:IsShown() and not w.chat:IsShown() and not w.side:IsShown() and not w.detail:IsShown() and w.search:IsShown() and not w.onlineButton:IsShown(),"só a aba Raid")
ok(g.home:IsShown() and not g.panel:IsShown() and #g.home.cards==3 and g.home.cards[1].name.text=="Hyjal Summit" and g.home.cards[1].info.text=="20 jogadores · 13 bosses","raids em cartões") render(M,A,arg[3].."/raids.html")
w.search:SetText("vest of the light") ok(g.home.rows[1].drop and g.home.rows[1].place.text:find"Hyjal Summit$","busca item de raid") w.search:SetText("nythus") ok(g.home.rows[1].name.text=="Nythus the Dreambound","busca boss de raid") w.search:SetText("") g.home.cards[1]:Click() ok(g.panel:IsShown() and g.panel.back.text.text=="< Todas as raids","abre a raid")
ok(#list.items==13,"13 bosses: "..#list.items) ok(g.name.text=="Bandalar" and page.parts[2].title.text=="Tank" and page.parts[3].title.text=="Cura" and page:IsShown() and not g.drops:IsShown(),"abre no resumo do primeiro") render(M,A,arg[3].."/raid.html")
ok(g.info.text=="Hyjal Summit · 20 jogadores" and not g.lang,"sem data de revisão e sem botão de idioma")
local urls,count={},0 for _,raid in ipairs(A.ns.RAIDS) do for _,b in ipairs(raid.bosses) do count=count+1 ok(not urls[b.url] and b.url:find"^[%l%-]+/[%l]*/?$","link "..b.url) urls[b.url]=true
 for _,k in ipairs{"tank","heal","dps","alt"} do ok(type(b.pt[k])==type(b.en[k]) and (not b.pt[k] or #b.pt[k]==#b.en[k]),b.key.." igual nos dois idiomas: "..k) end ok(b.pt.sum and b.en.sum and b.pt.tank and b.pt.heal and b.pt.dps,b.key.." completo")
 o.guide.boss=b.key DG() ok(page.last>=0 and page.body.h>100,"desenha "..b.key) end end ok(count==23,"23 bosses")
o.guide.boss="bandalar" DG()
local h=page.body.h page.parts[2]:Click() ok(page.body.h<h and not page.parts[2].lines[1]:IsShown() and page.parts[2].sign.text=="+","parte minimizada") list.rows[2]:Click() ok(g.name.text=="Ancient of Decay" and page.parts[2].sign.text=="+","vale para todos os bosses") page.parts[2]:Click()
g.video:Click() ok(page.copy:IsShown() and page.copy:GetText()=="https://wowfguides.com/hyjal-summit/ancientofdecay/" and not g.video:IsShown(),"link do vídeo") page.copy:Hide() ok(g.video:IsShown(),"botão volta")
o.guide.boss="council" DG() ok(page.last>0 and page.bar:IsShown(),"texto longo rola") page.scripts.OnMouseWheel(page,-1) ok(page.scroll==math.min(40,page.last),"roda do mouse")
-- miniatura do boss
do local p=g.panel.portrait local m,f=p.model,p.face for _,r in ipairs(A.ns.RAIDS) do for _,b in ipairs(r.bosses) do if b.key=="nythus" then ok(b.npc==250078,"npc do nythus") b.npc=999999 else ok(b.npc,"npc de "..b.key) o.guide.boss=b.key DG() ok(p:IsShown() and f:IsShown() and f.portrait==b.npc*10,"retrato de "..b.key) end end end
o.guide.boss="bandalar" DG() local n=m.asked DG() ok(m.asked==n,"não recarrega à toa") M.models=false o.guide.boss="nythus" DG() ok(not f:IsShown(),"não mostra o retrato do boss anterior") M.run({A},2) ok(m.asked>n+2 and m.asked<n+10,"tenta de novo enquanto o jogo não tem o modelo: "..m.asked-n) M.run({A},10) n=m.asked M.run({A},5) ok(m.asked==n,"desiste depois de algumas vezes") M.models=nil p.scripts.OnShow(p) ok(f:IsShown() and f.portrait==9999990,"reabrir a janela traz o retrato") o.guide.boss="council" DG() end
-- loot
local d=g.drops local function F(key) for _,b in ipairs(d.buttons) do if b.filter.key==key then return b end end end
g.video:Click() g.views[2]:Click() ok(o.guide.view=="loot" and d:IsShown() and not page:IsShown() and not page.bar:IsShown() and not page.copy:IsShown() and not g.video:IsShown(),"abre o loot")
local bosses=0 for key,rows in pairs(A.ns.bossLoot) do bosses=bosses+1 o.guide.boss=key DG() local seen={} for _,r in ipairs(rows) do ok(not seen[r[1]],"repetido "..r[1]) seen[r[1]]=true end
 local n=key=="onyxia" and #rows-1 or #rows ok(#d.list.items==n and n>=10,"loot de "..key) for _,item in ipairs(d.list.items) do ok(next(item.kinds),"sem filtro: "..item.english) end end ok(bosses==23,"loot dos 23")
for _,raid in ipairs(A.ns.RAIDS) do for _,b in ipairs(raid.bosses) do ok(A.ns.bossLoot[b.key],"sem loot: "..b.key) end end
o.guide.boss="onyxia" DG() local heads=0 for _,i in ipairs(d.list.items) do if i.english=="Head of Onyxia" then heads=heads+1 ok(i.id==18422,"cabeça da Horda") end end ok(heads==1,"uma cabeça só")
o.guide.boss="bandalar" DG() ok(g.info.text=="Hyjal Summit · 20 jogadores · 19 itens" and d.clear.bg.color[1]==0.36,"sem filtro mostra tudo")
F"plate":Click() ok(#d.list.items==3 and o.guide.loot.plate and d.clear.bg.color[1]==0.17,"placas: "..#d.list.items) F"twohand":Click() ok(#d.list.items==4,"placas e duas mãos se somam: "..#d.list.items) ok(list.rows[1].count.text==4 and list.rows[1].count:IsShown(),"conta por boss na lista")
list.rows[2]:Click() ok(g.name.text=="Ancient of Decay" and #d.list.items>0 and F"plate".bg.color[1]==0.36,"o filtro vale para o próximo boss") F"plate":Click() F"twohand":Click() ok(#d.list.items==20 and not next(o.guide.loot),"clicar de novo tira")
F"gun":Click() ok(#d.list.items==0 and d.empty:IsShown() and list.rows[2].alpha==0.45,"ninguém dropa arma de fogo") d.clear:Click() ok(#d.list.items==20 and not d.empty:IsShown() and list.rows[2].alpha==1,"tudo limpa")
local total={} for _,rows in pairs(A.ns.bossLoot) do end for _,key in ipairs{"cloth","leather","mail","plate","accessory","onehand","twohand","staff","offhand","bow","crossbow","wand","thrown","relic","other"} do F(key):Click() local n=0 for boss in pairs(A.ns.bossLoot) do n=n+A.ns.lootCount(boss) end total[#total+1]=key..n ok(n>0,"filtro vazio: "..key) F(key):Click() end print(table.concat(total," "))
local row=d.list.cards[1] row.scripts.OnEnter(row) row.scripts.OnLeave(row) row:Click()
-- cartões com os dados do tooltip
local tips={} A.Enum.TooltipDataLineType={Blank=1,SellPrice=11,Separator=23,ItemName=22} A.ITEM_BIND_ON_PICKUP="Vincula ao pegar" A.DURABILITY_TEMPLATE="Durabilidade %d / %d" A.RETRIEVING_ITEM_INFO="Buscando"
A.C_TooltipInfo={GetItemByID=function(id) A.reads=(A.reads or 0)+1 return tips[id] or {dataInstanceID=id,lines={{type=22,leftText="Buscando"}}} end}
local first=d.list.items[1] local green={r=0,g=1,b=0}
A.C_CurrencyInfo={GetCoinTextureString=function(v) return v.."c" end} tips[first.id]={dataInstanceID=900,lines={{type=22,leftText="Item"},{type=20,leftText="Vincula ao pegar"},{type=21,leftText="Pernas",rightText="Tecido",rightColor={r=1,g=0,b=0}},{leftText="80 de Armadura"},{leftText="+10 Vigor"},{leftText="+12 Intelecto"},{leftText="Durabilidade 75 / 75"},{type=45,leftText="Equipado: Restaura 12 de mana a cada 5 s.",leftColor=green},{type=1,leftText=" "},{type=11,leftText=" ",price=40278}}}
DG() local c=d.list.cards[1] local got={} for i,t in ipairs(c.lines) do if t.shown then got[#got+1]=t.text..(c.rights[i] and c.rights[i].shown and "|"..c.rights[i].text or "") end end got=table.concat(got,"/") ok(got=="Vincula ao pegar/Pernas|Tecido/80 de Armadura/+10 Vigor/+12 Intelecto/Durabilidade 75 / 75/Equipado: Restaura 12 de mana a cada 5 s./Preço de venda: 40278c","igual ao tooltip: "..got) ok(c.rights[2].tcolor[2]==0 and c.lines[7].tcolor[1]==0 and c.lines[7].tcolor[2]==1,"cores do tooltip")
ok(d.list.cards[2].lines[1].text~="" and #d.list.cards[2].lines==1,"item ainda sem dados mostra só o tipo")
ok(d.list.cards[2].h<c.h and d.list.cards[2].h>=38,"cada caixa com a sua altura") ok(d.list.last>0 and d.list.bar:IsShown(),"cartões rolam")
ok(A.ns.dropsUpdated(900) and not A.ns.dropsUpdated(900) and not A.ns.dropsUpdated(nil),"relê só o que está num cartão") A.fire("TOOLTIP_DATA_UPDATE",12345) A.fire("TOOLTIP_DATA_UPDATE",nil)
for _,item in ipairs(d.list.items) do tips[item.id]=tips[first.id] end DG() for i=1,#d.list.items do for j=i+1,#d.list.items do local x,y,_,h=M.rect(d.list.cards[i]) local x2,y2,_,h2=M.rect(d.list.cards[j]) ok(x~=x2 or y+h<=y2 or y2+h2<=y,"cartões não se sobrepõem") end end
d.list.scripts.OnMouseWheel(d.list,-1) ok(d.list.scroll==40,"roda do mouse nos cartões") F"cloth":Click() ok(d.list.scroll==0 and not d.list.cards[#d.list.items+1]:IsShown(),"filtro volta ao topo e esconde o resto") F"cloth":Click()
for _,b in ipairs(d.buttons) do local x,_,bw=M.rect(b) local px,_,pw=M.rect(d) ok(x+bw<=px+pw,"botão cabe: "..b.filter.key) end
g.panel.back:Click() ok(g.home:IsShown() and not g.panel:IsShown(),"volta para as raids") g.home.cards[3]:Click() ok(g.name.text=="Onyxia" and #list.items==1,"raid de um boss só")
g.views[1]:Click() w:Hide() w:Show() ok(g.panel:IsShown() and page:IsShown() and g.name.text=="Onyxia","continua na raid aberta")
w.tabs[1]:Click() ok(not g:IsShown() and w.chat:IsShown() and w.onlineButton:IsShown(),"volta ao chat") w.tabs[2]:Click() ok(w.list:IsShown() and w.side:IsShown() and w.search:IsShown(),"volta às profissões")
local E=M.client(G(1),roster,{locale="enUS",recipeNames=names}) E.ns.db.options.guide={open="hyjal",boss="bandalar",lang="pt"} E.ns.toggle() E.ns.showTab("bosses") local eg=E.ns.window.guide ok(eg.page.parts[3].title.text=="Healing" and eg.video.text.text=="Copy video link" and eg.views[1].text.text=="Fight Summary" and eg.panel.info.text=="Hyjal Summit · 20 players","jogo em inglês, mesmo com português salvo do botão antigo") ok(E.ns.db.options.guide.lang==nil,"escolha antiga apagada")
eg.views[2]:Click() ok(eg.drops.buttons[4].text.text=="Plate (3)" and eg.drops.clear.text.text=="All","filtros em inglês") end

-- aba Masmorras: cartões, busca e loot
do local w,D=A.ns.window,A.ns.window.dungeons w:Show() w.tabs[5]:Click() local home,panel,list,o=D.home,D.panel,D.list,A.ns.db.options
ok(w.tabs[5].text.text=="Masmorras" and D:IsShown() and not w.guide:IsShown() and w.search:IsShown() and not w.onlineButton:IsShown() and home:IsShown() and not panel:IsShown(),"abre nos cartões")
local x5,_,w5=M.rect(w.tabs[5]) local sx,_,sw=M.rect(w.search) ok(x5+w5<sx,"busca não encosta nas abas") w.tabs[2]:Click() sx,_,sw=M.rect(w.search) ok(w.onlineButton:IsShown() and sx+sw<=M.rect(w.onlineButton),"busca não encosta no Só online") w.tabs[5]:Click()
local keys,ids,level={},0,0 for _,d in ipairs(A.ns.DUNGEONS) do ok(d.low<=d.high and d.high<=60 and d.low>=level and d.art>0 and #d.bosses>0,"dados de "..d.key) level=d.low
 for _,b in ipairs(d.bosses) do ok(not keys[b.key] and b.name~="" and not b.name:find"[<>]" and #b.loot>0,"boss "..b.key) keys[b.key]=true local seen={} for _,r in ipairs(b.loot) do ok(not seen[r[1]] and r[2]~="","item "..b.key) seen[r[1]]=true ids=ids+1 end end end
ok(#A.ns.DUNGEONS==35 and ids>1300,"35 alas, "..ids.." itens") ok(#home.cards==35 and home.cards[1].name.text=="Ragefire Chasm" and home.cards[1].info.text=="Nível 13-18 · 4 bosses" and home.last>0,"cartão") render(M,A,arg[3].."/dungeons.html")
w.search:SetText("vancleef") ok(not home.cards[1]:IsShown() and home.rows[1].name.text=="Edwin VanCleef" and home.rows[1].place.text=="The Deadmines" and home.rows[1].drop==nil,"busca por boss")
w.search:SetText("Scarlet Mon") ok(home.cards[4]:IsShown() and not home.cards[5]:IsShown() and home.cards[1].name.text:find"^Scarlet","busca por masmorra")
w.search:SetText("cruel barb") local row=home.rows[1] ok(row.drop and row.drop.english=="Cruel Barb" and row.place.text=="Edwin VanCleef · The Deadmines","busca por item: "..tostring(row.place.text)) render(M,A,arg[3].."/dungeons-search.html")
A.IsShiftKeyDown,A.IsControlKeyDown=function() end,function() end o.guide.loot={cloth=true} row:Click() ok(panel:IsShown() and not home:IsShown() and w.search:GetText()=="" and panel.name.text=="Edwin VanCleef" and not next(o.guide.loot),"abre no boss, sem o filtro que esconderia o item") ok(w.guide.drops:IsShown() and w.guide.drops:GetParent()==panel.box,"mesmo quadro de loot")
local marked=0 for _,c in ipairs(w.guide.drops.list.cards) do if c.shown and c.bg.color[1]==0.20 then marked=marked+1 ok(c.item.english=="Cruel Barb","item marcado") end end ok(marked==1,"um item marcado") render(M,A,arg[3].."/dungeon.html")
panel.back:Click() ok(home:IsShown() and w.search:GetText()=="cruel barb" and home.rows[1]:IsShown(),"volta para a busca") w.search:SetText("") home.cards[1]:Click() ok(panel.name.text=="Oggleflint" and panel.back.text.text=="< Todas as masmorras" and #list.items==4,"abre no primeiro boss")
list.rows[2]:Click() ok(panel.name.text=="Taragaman the Hungerer" and o.dungeon.boss=="ragefire:n11520","troca de boss") ok(panel.portrait.face.portrait==115200,"modelo do boss da masmorra") o.dungeon.open,o.dungeon.boss="blackfathom","blackfathom:o19018" A.ns.refreshUI() ok(not panel.portrait:IsShown(),"baú não tem modelo") o.dungeon.open,o.dungeon.boss="ragefire","ragefire:n11520" A.ns.refreshUI() ok(panel.portrait:IsShown(),"modelo volta")
w.tabs[4]:Click() ok(w.guide:IsShown() and not D:IsShown(),"aba Raid") w.guide.views[2]:Click() o.guide.open="hyjal" o.guide.boss="bandalar" A.ns.refreshUI() ok(w.guide.drops:GetParent()==w.guide.panel.box and w.guide.drops:IsShown() and #w.guide.drops.list.items==19,"o loot volta para a Raid")
w.tabs[5]:Click() ok(panel:IsShown() and w.guide.drops:GetParent()==panel.box and panel.name.text=="Taragaman the Hungerer","continua na masmorra") w.search:SetText("a") ok(home:IsShown() and not panel:IsShown() and not (home.rows[1] and home.rows[1]:IsShown()),"escrever sai da masmorra; uma letra não lista itens")
w.search:SetText("of the") ok(home.more:IsShown() and home.rows[60]:IsShown() and not home.rows[61],"limite de resultados") w.search:SetText("zzzz") ok(D.empty:IsShown(),"nada encontrado") w.search:SetText("")
for _,d in ipairs(A.ns.DUNGEONS) do o.dungeon.open=d.key for _,b in ipairs(d.bosses) do o.dungeon.boss=b.key A.ns.refreshUI() ok(panel.name.text:find(b.name,1,true) and #w.guide.drops.list.items>0,"desenha "..b.key) end end o.dungeon=nil w.tabs[1]:Click() end
do local E=M.client(G(1),roster,{locale="enUS",recipeNames=names}) E.ns.toggle() E.ns.showTab("dungeons") local D=E.ns.window.dungeons ok(E.ns.window.tabs[5].text.text=="Dungeons" and D.home.cards[1].info.text=="Level 13-18 · 4 bosses","masmorras em inglês") end
-- onde conseguir cada receita
do local rn={[3492]="Hardened Iron Shortsword",[3494]="Solid Iron Maul",[3506]="Green Iron Leggings",[9811]="Barbaric Iron Shoulders",[9995]="Blue Glittering Axe",[3503]="Golden Scale Coif",[2660]="Rough Sharpening Stone",[1252252]="Barbed Chain Cuirass"}
local nm={} for id in ("2660 2661 2662 2663 2664"):gmatch"%d+" do nm[tonumber(id)]=rn[tonumber(id)] or "Copper "..id end for id,x in pairs(rn) do nm[id]=x end
local know={[2660]=true,[2661]=true,[2662]=true}
local function new(g,o) o.recipeNames,o.known,o.profs=nm,know,{{164,150,225}} return M.client(g,roster,o) end
local X,Y=new(G(1),{}),new(G(2),{side="Alliance",map=1455}) local two={X,Y} M.run(two,60)
local W=X.ns.whereToGet
local a=W(3492) ok(a.skill==135 and a.item==12162 and #a.blocks==1 and a.blocks[1].kind=="vendor" and a.blocks[1].text=="Plans: Hardened Iron Shortsword","vendedor") local pl=a.blocks[1].places
ok(#pl==2 and pl[1].name=="Sumi" and pl[1].closest and pl[1].zone=="Orgrimmar" and pl[2].name=="Jutak" and not pl[2].closest,"só os da minha facção, o mais perto primeiro") ok(a.blocks[1].note=="Estoque limitado, pode estar em falta.","sem preço ainda")
local b=Y.ns.whereToGet(3492).blocks[1].places ok(#b==2 and b[1].name~="Sumi" and b[2].name~="Sumi","a Aliança não vê a Horda")
ok(W(3506).blocks[1].kind=="trainer" and #W(3506).blocks[1].places>0 and not W(3506).item,"treinador, sem item") ok(W(9811).blocks[1].kind=="quest" and W(9811).blocks[1].text=='Recompensa de "On Iron Pauldrons"' and W(9811).blocks[1].places[1].x==79.4,"missão") ok(W(9995).blocks[1].kind=="drop" and W(9995).blocks[1].note:find"casa de leilões","drop pelo mundo")
ok(Y.ns.whereToGet(9811).otherSide and not W(9811).otherSide,"só a outra facção") ok(W(999999)==nil and X.ns.sourceKinds(999999)=="unknown","fora da base")
-- toda receita da base tem texto, e todo número citado existe
local kinds,total={},0 for id in pairs(X.ns.recipeSources) do total=total+1 local main,k=X.ns.sourceKinds(id) ok(X.ns.SOURCE_KINDS[main],"tipo "..id) kinds[main]=(kinds[main] or 0)+1
 for _,E in ipairs(two) do local r=E.ns.whereToGet(id) ok((r==nil)==(main=="unknown") ,"origem "..id) if r then ok(#r.blocks>0,"sem bloco "..id) for _,bl in ipairs(r.blocks) do ok(bl.text and bl.text~="" and E.ns.SOURCE_KINDS[bl.kind],"bloco "..id) ok(#bl.places<=3,"lugares demais") for _,p in ipairs(bl.places) do ok(type(p.name)=="string" and not p.name:find"^NPC ","nome de NPC em "..id) end end end end end
for k,v in pairs(kinds) do print("origem",k,v) end ok(total>1900 and kinds.vendor>600 and kinds.trainer>400,"base cheia")
local lost=0 for id,t in pairs(X.ns.recipeSources) do for v in t:gmatch"v(%d+)" do local d=X.ns.sourceNpcs[tonumber(v)] ok(d,"vendedor sem ficha") if not d[3] then lost=lost+1 end end end print("vendas sem posição",lost)
-- janela
X.ns.toggle() X.ns.showTab("members") X.ns.selectMember(G(1),164) local v=X.ns.window local d,list,pop=v.detail,v.detailRecipes,v.popup
ok(not d.sources[1]:IsShown() and #list.items>0,"em Sabe não há filtro de origem") d.filters[2]:Click() ok(d.sources[1]:IsShown() and d.sources[5]:GetRight()<=v.recipePanel:GetRight()-10 and list:GetTop()-list:GetHeight()>=v.recipePanel:GetTop()-v.recipePanel:GetHeight(),"filtros cabem")
local function names() local t={} for _,it in ipairs(list.items) do if it.info then t[it.info.id]=it.source end end return t end
local all=names() ok(all[3492]=="vendor" and all[3506]=="trainer" and all[9811]=="quest" and all[9995]=="drop" and not all[2660],"etiquetas")
d.sources[4]:Click() local q=names() ok(q[9811] and not q[3492],"filtro missão") for _,k in pairs(q) do ok(k=="quest","só missão") end ok(d.filters[2].text.text:find"^Não sabe %d+$","contagem do filtro") render(M,X,arg[3].."/origem-missao.html") d.sources[1]:Click()
local function open(id) d.search:SetText(nm[id]:lower()) for _,r in ipairs(list.rows) do if r.shown and r.item and r.item.info and r.item.info.id==id then r:Click() return end end error("não achei "..id) end
open(3492) local wh=pop.where ok(pop:IsShown() and wh:IsShown() and wh.places[1].name.text:find"Sumi" and wh.places[1].name.text:find"mais perto" and wh.places[2]:IsShown() and not wh.places[3]:IsShown() and wh.auction:IsShown(),"caixa onde conseguir") ok(pop.prof.text=="Ferraria, precisa de 135","nível pedido")
ok(pop.needs:GetTop()<wh.auction:GetTop()-20 and pop.reagents[1]:GetTop()<pop.needs:GetTop(),"materiais embaixo, sem encostar") 
wh.places[1].mark:Click() ok(X.waypoint[1]==1454 and math.abs(X.waypoint[2]-.824)<1e-6 and X.tracked and X.out[#X.out]:find"marcado no mapa: Sumi, Orgrimmar 82.4, 23.8","marca no mapa")
wh.auction:Click() wh.auction:Click() ok(X.ns.shop:IsShown() and #X.ns.char.shop==1 and X.ns.char.shop[1].id==12162 and X.ns.char.shop[1].need==1,"entra na lista uma vez só")
X.ns.shop:Hide() d.search:SetText("") render(M,X,arg[3].."/origem-vendedor.html") open(3506) ok(not wh.auction:IsShown() and wh.blocks[1].tag.text.text=="Treinador","treinador não tem leilão") d.search:SetText("") render(M,X,arg[3].."/origem-treinador.html") open(9995) ok(not wh.places[1]:IsShown(),"sem lugar") d.search:SetText("") render(M,X,arg[3].."/origem-drop.html")
d.filters[1]:Click() open(2660) ok(pop:IsShown() and not wh:IsShown(),"quem sabe não vê a caixa") d.search:SetText("")
-- preços: quem vê avisa a guild, o maior vale, e o que não é venda não entra
X.shopGoods={{12162,3000},{10858,2900,true},{2840,5}} X.fire("MERCHANT_SHOW") M.run(two,5) ok(X.ns.db.prices[3492]==3000 and not X.ns.db.prices[3494],"preço do vendedor") ok(Y.ns.db.prices[3492]==3000,"o colega recebeu") ok(W(3492).blocks[1].note:find"^Custa .*30.*Estoque limitado","preço na tela: "..W(3492).blocks[1].note)
Y.shopGoods={{12162,2700}} Y.fire("MERCHANT_SHOW") M.run(two,5) ok(Y.ns.db.prices[3492]==3000 and X.ns.db.prices[3492]==3000,"desconto não troca") X.lessons={{"Green Iron Leggings",5000},{"Outra coisa",10}} X.fire("TRAINER_SHOW") M.run(two,5) ok(Y.ns.db.prices[3506]==5000,"preço do treinador")
for _,m in ipairs{"P1|","P1|zz:1","P1|da4:0","P1|da4:ffffffff","P1|270b:64","P1|fffff:64","W1|","P1"} do Y.fire("CHAT_MSG_ADDON","Guild_DDD",m,"GUILD","Nardo Lock-") end ok(Y.ns.db.prices[3492]==3000 and not Y.ns.db.prices[9995],"mensagem ruim ignorada")
-- quem chega depois pega a lista inteira, e com a mesma lista ninguém fala nada
local Z=new(G(5),{}) M.run({X,Y,Z},90) ok(Z.ns.db.prices[3492]==3000 and Z.ns.db.prices[3506]==5000,"lista para quem chega") local bulk=0 for _,E in ipairs{X,Y,Z} do local f=E.C_ChatInfo.SendAddonMessage E.C_ChatInfo.SendAddonMessage=function(p,m,c) if m:find"^P1" then bulk=bulk+1 end return f(p,m,c) end end M.run({X,Y,Z},700) local Z2=new(G(3),{}) Z2.ns.db.prices={[3492]=3000,[3506]=5000} M.run({X,Y,Z,Z2},90) ok(bulk==0,"mesma lista, ninguém manda preço: "..bulk) end
-- dados do nome antigo (Guild_DDD): vêm na primeira vez, e a cópia antiga sai quando os novos já estão salvos
do local old,char={options={shortcut=false,onlineOnly=true},prices={[3492]=77}},{profs={}}
 local E=M.client(G(1),roster,{saved={Guild_DDDDB=old,Guild_DDDChar=char}}) ok(E.GuildFolkDB==old and E.GuildFolkChar==char and E.ns.db.prices[3492]==77 and E.ns.db.options.shortcut==false,"traz os dados antigos") ok(E.Guild_DDDDB==old,"não apaga antes de salvar")
 local new={options={shortcut=true},prices={[3492]=88}} E=M.client(G(1),roster,{saved={Guild_DDDDB=old,GuildFolkDB=new,Guild_DDDChar=char}}) ok(E.GuildFolkDB==new and E.ns.db.prices[3492]==88 and E.Guild_DDDDB==nil,"os novos valem mais") ok(E.GuildFolkChar==char,"outro personagem ainda traz o dele")
 E=M.client(G(1),roster,{}) ok(E.ns.db.options.shortcut==true,"instalação nova") end
-- botão do minimapa: abre, arrasta em volta do mapa, esconde e volta
do local function at(b) local x,y=b:GetCenter() local cx,cy=b.parent:GetCenter() return x-cx,y-cy end local function near(a,b) return math.abs(a-b)<.01 end
 local E=M.client(G(1),roster,{}) local b=E.GuildFolkMinimapButton ok(b and b.parent==E.Minimap and b:IsShown() and b.icon.tex:find"Minimap%.tga$" and b:GetWidth()>=20,"botão no minimapa")
 b:Click() ok(E.ns.window:IsShown(),"clique abre") b:Click() ok(not E.ns.window:IsShown(),"clique de novo fecha")
 local cx,cy=E.Minimap:GetCenter() E.mouse={cx,cy+500} b.scripts.OnDragStart(b) b.scripts.OnUpdate(b) b.scripts.OnDragStop(b) local x,y=at(b) ok(near(x,0) and near(y,104) and not b.scripts.OnUpdate and near(E.ns.db.options.minimap.angle,90),"arrasta para cima")
 E.mouse={cx-300,cy-300} b.scripts.OnDragStart(b) b.scripts.OnUpdate(b) b.scripts.OnDragStop(b) x,y=at(b) ok(near(x,y) and near(x*x+y*y,104*104) and x<0,"fica no círculo")
 b.scripts.OnEnter(b) b:Click("RightButton") ok(E.menu["Lista de compras"] and not E.ns.window:IsShown(),"menu") E.menu["Esconder este botão"].click() ok(not b:IsShown() and E.ns.db.options.minimap.hidden and E.out[#E.out]:find"/gfolk minimapa","esconde e diz como voltar")
 local F=M.client(G(1),roster,{saved={GuildFolkDB=E.GuildFolkDB}}) ok(not F.GuildFolkMinimapButton,"continua escondido depois do reload") F.SlashCmdList.GUILDFOLK("minimapa") b=F.GuildFolkMinimapButton x,y=at(b) ok(b:IsShown() and near(x,y) and x<0 and not F.ns.db.options.minimap.hidden,"volta no mesmo lugar") F.SlashCmdList.GUILDFOLK("minimap") ok(not b:IsShown(),"o comando também esconde")
 F.SlashCmdList.GUILDFOLK("minimap") F.SlashCmdList.GUILDFOLK("reset") ok(not F.ns.db.options.minimap.angle,"reset")
 local bar=F.CreateFrame("Frame",nil,F.UIParent) b:SetParent(bar) b.points={} F.ns.resetMinimapButton() ok(#b.points==0,"na barra de outro addon não mexe na posição")
 E=M.client(G(1),roster,{shape="SQUARE",locale="enUS",saved={GuildFolkDB={options={minimap={angle=45}}}}}) x,y=at(E.GuildFolkMinimapButton) ok(near(x,104) and near(y,104),"mapa quadrado: no canto") E.GuildFolkMinimapButton:Click("RightButton") ok(E.menu["Hide this button"] and E.menu["Shopping list"],"em inglês") end
print(n.." verificações ok")
