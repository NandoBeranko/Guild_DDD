local function esc(s) return (tostring(s):gsub("&","&amp;"):gsub("<","&lt;")) end
local fonts={GameFontNormalLarge={16,"#ffd100"},GameFontNormal={12,"#ffd100"},GameFontNormalSmall={10,"#ffd100"},GameFontHighlight={12,"#fff"},GameFontHighlightSmall={10,"#fff"},GameFontDisable={12,"#808080"},GameFontDisableSmall={10,"#808080"}}
return function(M,E,path,smf,extra)
 local o={"<meta charset=utf-8><body style='margin:0;background:#3b2a22;font-family:Liberation Sans'>"}
 local win=E.ns.window local wx,wy=M.rect(win)
 local function walk(f)
  if not f.shown then return end
  -- a área de rolagem corta o que passa dela
  local clip=f.kind=="ScrollFrame" if clip then local x,y,w,h=M.rect(f) o[#o+1]=("<div style='position:absolute;overflow:hidden;left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx'><div style='position:absolute;left:%.1fpx;top:%.1fpx'>"):format(x-wx+10,y-wy+10,w,h,wx-x-10,wy-y-10) end
  local dim=f.kind=="Button" and f.alpha and f.alpha<1 if dim then o[#o+1]=("<div style='opacity:%s'>"):format(f.alpha) end
  if f.kind=="Texture" and f.layer~="HIGHLIGHT" then local x,y,w,h=M.rect(f)
   local st=("position:absolute;left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;opacity:%s;"):format(x-wx+10,y-wy+10,w,h,f.alpha or 1)
   if f.color then local c=f.color o[#o+1]=("<div style='%sbackground:rgba(%d,%d,%d,%s)'></div>"):format(st,c[1]*255,c[2]*255,c[3]*255,c[4])
   elseif f.tex then local n=tostring(f.tex):gsub("%D","") o[#o+1]=("<div data-tex='%s' style='%sbackground:hsl(%d,45%%,42%%);border:1px solid #000;box-sizing:border-box'></div>"):format(esc(f.tex),st,(tonumber(n) or 0)*47%360) end
  elseif f.kind=="FontString" and f.text and f.text~="" then local ft=fonts[f.font] or error(f.font) local x,y,w,h=M.rect(f)
   local c=f.tcolor and ("rgb(%d,%d,%d)"):format(f.tcolor[1]*255,f.tcolor[2]*255,f.tcolor[3]*255) or ft[2]
   local tr="" if not f.w then local p=f.points[1][1] if p=="CENTER" then tr="transform:translateX(-50%);" x=x+0 end end
   if not f.wrap or f.points[1][1]=="CENTER" then else tr="" end
   o[#o+1]=("<div style='position:absolute;left:%.1fpx;top:%.1fpx;%s%scolor:%s;font-size:%dpx;line-height:14px;text-align:%s;%s'>%s</div>"):format(x-wx+10,y-wy+10,f.w and ("width:"..f.w.."px;") or "",tr,c,ft[1]+1,f.justify or "left",f.wrap and "" or "white-space:nowrap;overflow:hidden;text-overflow:ellipsis;",(esc(f.text):gsub("|c%x%x(%x%x%x%x%x%x)","<span style='color:#%1'>"):gsub("|r","</span>")))
  end
  if f.kind=="EditBox" and f.text and f.text~="" then local x,y,w,h=M.rect(f) o[#o+1]=("<div style='position:absolute;z-index:1;left:%.1fpx;top:%.1fpx;color:#fff;font-size:11px;line-height:%.1fpx'>%s</div>"):format(x-wx+18,y-wy+10,h,esc(f.text)) end
  local order={} for i,k in ipairs(f.kids) do order[i]={k,(k.kind=="Texture" and ({BACKGROUND=0,BORDER=1,ARTWORK=2})[k.layer] or k.kind=="FontString" and 3 or 4)*1000+i} end
  table.sort(order,function(a,b) return a[2]<b[2] end) for _,k in ipairs(order) do walk(k[1]) end if dim then o[#o+1]="</div>" end if clip then o[#o+1]="</div></div>" end
  if f==smf then local x,y,w=M.rect(f) local t={} for _,l in ipairs(f.lines) do t[#t+1]=esc(l):gsub("|c%x%x(%x%x%x%x%x%x)","<span style='color:#%1'>"):gsub("|r","</span>"):gsub("|H.-|h",""):gsub("|h","") end o[#o+1]=("<div style='position:absolute;left:%dpx;top:%dpx;width:%dpx;color:#40ff40;font-size:14px;line-height:18px'>%s</div>"):format(x-wx+10,y-wy+10,w,table.concat(t,"<br>")) end
 end walk(win) if extra then walk(extra) end local h=io.open(path,"w") h:write(table.concat(o)) h:close() end
