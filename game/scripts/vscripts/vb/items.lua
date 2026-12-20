local C=require("vb.balance")
local P=require("vb.physics")
return function(M)
function M:active(p,key) return (p.buff[key] or 0)>self.time end
function M:buff(p,key)
 p.buff[key]=self.time+C.items[key].duration
 self.emit(key,p)
end
function M:speed(p)
 local speed=p.h.speed*(p.jump and p.h.air or 1)
 for _,key in ipairs({"shadow","shard","drum"}) do
  if self:active(p,key) then speed=speed*C[key.."Speed"] end
 end
 return math.min(C.speedCap,speed)
end
function M:power(p,super)
 return (self:active(p,"drum") and (super and C.superDrum or C.drumPower) or 1)*
  (self:active(p,"halberd") and (super and C.superWeak or C.slowPower) or 1)
end
function M:zones()
 for i=#self.traps,1,-1 do
  local z=self.traps[i]
  local remove=self.time>=z.expires
  if not remove then
   for _,p in ipairs(self.order) do
    if not p.off and p.team~=z.team and not self:active(p,"essence") and P.dist(p,z)<=C.trapRadius then
     self:buff(p,"essence") remove=true break
    end
   end
  end
  if remove then table.remove(self.traps,i) end
 end
end
function M:passives(p,kind,last)
 local b=self.ball
 self.fakes={}
 if (p.cd.shard or math.huge)<=self.time and (kind=="receive" or kind=="dive") and
  last and last.kind=="spike" and p.team~=last.team then
  p.cd.shard=self.time+C.items.shard.cd
  for _,a in ipairs(self:team(p.team)) do
   if a.motion and a.motion.enemyPush then a.motion=nil end
   self:buff(a,"shard")
  end
 end
 if (p.cd.manta or math.huge)<=self.time then
  local life=P.lifetime(b)-C.reveal
  if life<=0 then return end
  p.cd.manta=self.time+C.items.manta.cd
  for _,s in ipairs({-1,1}) do
   local c,d=math.cos(C.split),s*math.sin(C.split)
   self.fakes[#self.fakes+1]={x=b.x,y=b.y,z=b.z,vx=b.vx*c-b.vy*d,vy=b.vy*c+b.vx*d,
    vz=b.vz*(1+s*.035),spin=b.spin,expires=self.time+life}
  end
 end
end
function M:itemError(p,key,a,target)
 local i=C.items[key]
 local b=self.ball
 if self.phase~="live" or not i or i.target=="Passive" or not p.cd[key] or p.cd[key]>self.time
  or self:busy(p) or p.jump then return "Item unavailable" end
 local v=self.players[target]
 if key=="force" or key=="halberd" then
  if not v or v.off or (v.team~=p.team and self:active(v,"shadow")) or P.dist(v,p)>i.range then return "Select a visible hero in range" end
  if key=="force" and (v.jump or self:busy(v)) then return "Target committed" end
  if key=="halberd" and v.team==p.team then return "Enemies only" end
 elseif key=="scepter" then
  if not P.inside(a) or a.x*p.side>=0 then return "Aim inside the opposing court" end
  if P.dist(p,b)>i.range or b.x*p.side<0 or self:fault(p) then return "Need a legal touch within 400" end
 elseif key=="harpoon" and P.dist(p,b)>i.range then return "Ball out of range"
 elseif key=="essence" and (P.dist(p,a)>i.range or math.abs(a.x)>C.outerX or math.abs(a.y)>C.outerY) then
  return "Area out of range"
 end
end
function M:item(p,key,a,target)
 local err=self:itemError(p,key,a,target)
 if err then return err end
 local i,b=C.items[key],self.ball
 if key=="force" or key=="halberd" then
  local v=self.players[target]
  if key=="force" then
   self:dash(v,key,{x=v.x+(v.fx or -v.side)*C.force,y=v.y+(v.fy or 0)*C.force},C.force,C.forceSpeed)
   v.motion.enemyPush=v.team~=p.team
  else
   self:buff(v,key)
  end
 elseif key=="scepter" then
  p.motion={kind=key,start=self.time,duration=C.superTime,x=p.x,y=p.y,aim=a,last=self.last}
  p.buff.shadow=nil
 elseif key=="blink" then
  local dx,dy,d=P.dir(p,a)
  if not self:move(p,p.x+dx*math.min(d,i.range),p.y+dy*math.min(d,i.range),true) then return "Blocked" end
  p.forced=true
 elseif key=="harpoon" then
  self:dash(p,key,P.at(b,math.min(P.lifetime(b),P.dist(p,b)/C.harpoonSpeed)),i.range,C.harpoonSpeed)
 elseif key=="drum" then
  for _,q in ipairs(self:team(p.team)) do self:buff(q,key) end
 elseif key=="shadow" then self:buff(p,key)
 elseif key=="essence" then
  table.insert(self.traps,{x=a.x,y=a.y,team=p.team,expires=self.time+C.trapLife})
  self:zones()
 end
 p.cd[key]=self.time+i.cd
 p.lastItem={key=key,time=self.time}
 self.emit("item",p,key)
end
end
