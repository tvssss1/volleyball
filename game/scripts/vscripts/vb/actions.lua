local C=require("vb.balance")
local P=require("vb.physics")
local abs,min,max=math.abs,math.min,math.max
local function velocity(b) return {b.vx,b.vy,b.vz} end
local function integrate(b,t)
 local q=P.at(b,t)
 b.x,b.y,b.z,b.vz=q.x,q.y,q.z,b.vz-C.gravity*t
 b.spin=(b.spin+t*math.sqrt(b.vx^2+b.vy^2)*C.spin/C.radius*57.296)%360
end
return function(M)
function M:busy(p) return p.motion or p.buffer or self.time<(p.lock or 0) end
function M:move(p,x,y,blink)
 if not self:canMove(p) then return false end
 x=p.side*P.clamp(x*p.side,C.body,C.outerX-C.body)
 y=P.clamp(y,C.body-C.outerY,C.outerY-C.body)
 if not self.navigate(p,x,y,blink) then return false end
 p.x,p.y=x,y
 return true
end
function M:fault(p)
 if self.inServe and p.team==self.server then return "Service fault" end
 if self.owner==p.team then
  if self.touches>=C.maxTouches then return "Fourth touch" end
  if self.last.id==p.id and self.last.kind~="block" then return "Double touch" end
 end
end
function M:mode(p,k)
 if k=="w" then return "jump" end
 if k=="q" then return p.jump and "spike" or "attack" end
 if p.jump then return "block" end
 if p.buffer then return "receive" end
 if p.motion and p.motion.kind=="dive" then return "dive" end
 p.near=self.ball and P.dist(self.ball,p)<=p.h.save+(p.near and C.hysteresis or 0)
 return p.near and "receive" or "dive"
end
function M:allowed(p,k)
 if not p.h or self:busy(p) or (p.cd[k] or 0)>self.time then return false end
 if self.phase=="serve" then return p==self.serving and k=="q" end
 if self.phase~="live" or (p.jump and (k=="w" or p.used)) then return false end
 local kind=self:mode(p,k)
 if kind=="jump" or kind=="block" or kind=="dive" then return true end
 if self.last and self.last.time==self.time then return false end
 local b=self.ball
 if b.x*p.side<0 or b.z<=C.radius then return false end
 if kind=="receive" then
  return b.z<=C.receiveZ or (b.vz<0 and P.at(b,C.buffer).z<=C.receiveZ)
 end
 return P.dist(b,p)<=p.h.hit and b.z<=p.z+C.reach and b.z>=p.z+C.low
end
function M:contact(p,kind,a)
 if self.phase~="live" or self.ball.z<=C.radius then return end
 local b,last=self.ball,self.last
 local serve=kind=="serve"
 local block=kind=="block"
 if block then
  if self.inServe then
   P.deflect(b,p)
   return self:deferPoint(5-p.team,"Blocked serve",p)
  end
  self.touches,self.blockLock=0,self.time+C.blockLock
 elseif not serve then
  if b.x*p.side<0 then return end
  local reason=self:fault(p)
  if reason then return self:deferPoint(5-p.team,reason,p) end
  self.inServe=false
  self.touches=self.owner==p.team and self.touches+1 or 1
 else self.touches=1 end
 self.owner=p.team
 local incoming=velocity(b)
 if block then P.deflect(b,p) p.block=nil
 else P.shot(b,a,kind,p.h,self:power(p,kind=="scepter"),last and last.kind=="scepter" and last.team~=p.team) end
 self.last={id=p.id,team=p.team,kind=kind,time=self.time,rally=self.rally,
  incoming=incoming,outgoing=velocity(b),item=p.lastItem,super=kind=="scepter",
  ability=block and "e" or ((kind=="dive" or kind=="receive") and "e" or (kind=="scepter" and "scepter" or "q"))}
 self:passives(p,kind,last)
 self.emit("contact",p,kind)
end
function M:dash(p,kind,a,range,speed)
 local dx,dy,d=P.dir(p,a)
 d=min(d,range)
 p.motion={kind=kind,x=p.x,y=p.y,dx=dx*d,dy=dy*d,start=self.time,duration=max(C.dt,d/speed)}
end
function M:cast(p,k,a)
 if k~="q" and k~="w" and k~="e" then return "Invalid action" end
 if not self:allowed(p,k) then return "Unavailable or out of reach" end
 local kind=self:mode(p,k)
 local h,b=p.h,self.ball
 p.buff.shadow=nil
 p.cd[k]=self.time+(k=="w" and h.cd or (k=="e" and C.ecd or C.qcd)*h.tempo)
 if self.phase=="serve" then
  self.phase="live"
  self:contact(p,"serve",a)
 elseif kind=="receive" and b.z>C.receiveZ then
  p.buffer={aim=a,last=self.last,expires=self.time+C.buffer+C.dt}
 elseif kind=="jump" then p.jump=self.time p.used=nil
 elseif kind=="block" then p.block=self.time+C.blockTime p.used=kind
 elseif kind=="dive" then
  local fall=P.lifetime(b)
  local goal=P.at(b,fall)
  for t=C.dt,min(fall,h.dive/h.rush),C.dt do
   local q=P.at(b,t)
   if q.z<=C.diveZ and P.dist(p,q)<=t*h.rush+C.diveReach then goal=q break end
  end
  self:dash(p,kind,goal,h.dive,h.rush)
  p.motion.aim=a
 else
  if p.jump then p.used=kind end
  self:contact(p,kind,a)
 end
 self.emit("action",p,kind)
end
function M:advance(p)
 p.prev={x=p.x,y=p.y,z=p.z}
 if p.off then p.block,p.buffer=nil,nil end
 if p.buffer then
  local q=p.buffer
  if self.time>=q.expires or self.last~=q.last then p.buffer=nil
  elseif self.ball.z<=C.receiveZ then
   p.buffer=nil
   if self.ball.x*p.side>=0 and P.dist(self.ball,p)<=p.h.save+C.hysteresis then
    self:contact(p,"receive",q.aim)
   end
  end
 end
 if p.jump then
  local u=(self.time-p.jump)/p.h.hang
  p.z=max(0,4*u*(1-u)*p.h.jump)
  if u>=1 then p.jump,p.used,p.block=nil,nil,nil end
 end
 if p.block and self.time>=p.block then p.block=nil end
 local m=p.motion
 if not m then return end
 local u=min(1,(self.time-m.start)/m.duration)
 if m.kind=="fall" then
  p.z=m.z*(1-u*u)
  if u==1 then p.motion=nil end
 elseif m.kind=="scepter" then
  local b=self.ball
  local q=P.at(b,min(P.lifetime(b),m.duration*(1-u)))
  self:move(p,m.x+(q.x-m.x)*u*u,m.y+(q.y-m.y)*u*u)
  p.z=max(0,q.z-109)*u*u
  if u==1 or self.last~=m.last then
   p.motion={kind="fall",z=p.z,start=self.time,duration=C.superFall}
   if self.last==m.last and not p.off and P.dist(p,b)<=p.h.hit and abs(p.z+109-b.z)<C.reach and p.side*b.x>=0 then
    self:contact(p,"scepter",m.aim)
   elseif self.last==m.last then self.emit("miss",p) end
  end
 else
  if not self:move(p,m.x+u*m.dx,m.y+u*m.dy) then u=1 end
  if u==1 then
   if m.kind=="dive" then p.lock=self.time+p.h.recover else p.motion=nil end
  end
 end
end
-- The deck ends at the arena boundary. Keep an out ball over the deck
-- without cancelling its vertical motion or its travel along the edge.
local function contain(b)
 if abs(b.x)>C.outerX then b.x,b.vx=P.clamp(b.x,-C.outerX,C.outerX),0 end
 if abs(b.y)>C.outerY then b.y,b.vy=P.clamp(b.y,-C.outerY,C.outerY),0 end
end
-- The rally has already scored. This single low arc cannot trigger another
-- contact, fault, or point, even when it reaches the net or arena edge.
function M:rebound(dt)
 local b=self.ball
 if b.z==C.radius and b.vz==0 then return true end
 local fall=P.lifetime(b)
 local side=b.x<0 and -1 or 1
 integrate(b,min(dt,fall))
 contain(b)
 if abs(b.y)<=C.span+C.radius and b.x*side<C.radius+C.thickness and b.vx*side<0 then
  P.bounce(b,"net")
 end
 if fall>dt then return false end
 b.z,b.vx,b.vy,b.vz=C.radius,0,0,0
 return true
end
function M:flight(dt)
 local b=self.ball
 if not b or (self.phase~="live" and self.phase~="falling") then return end
 local fall=P.lifetime(b)
 local segment=min(dt,fall)
 if self.phase=="falling" then
  integrate(b,segment)
  contain(b)
  if fall<=dt then b.z=C.radius self:land() end
  return
 end
 for i=#self.fakes,1,-1 do
  local f=self.fakes[i]
  if self.time>=f.expires then table.remove(self.fakes,i) else integrate(f,dt) end
 end
 local dest=P.at(b,segment)
 local t,kind=P.net(b,dest)
 local who
 local function earlier(r,k,p)
  if r and (not t or r<t) and (r<1 or fall>dt) then t,kind,who=r,k,p end
 end
 for _,p in ipairs(self.order) do
  if not p.off and p.block and self.time>=self.blockLock and self.owner~=p.team and b.vx*p.side>0 then
   local r=P.block(b,dest,p)
   if r and ((b.x+b.vx*segment*r)*p.side>=0 or (b.z>C.net and self.last.kind~="receive" and self.last.kind~="dive")) then
    earlier(r,"block",p)
   end
  end
  if not p.off and p.motion and p.motion.kind=="dive" then
   local old=p.prev or p
   local x,y=b.x-old.x,b.y-old.y
   local dx,dy=dest.x-p.x-x,dest.y-p.y-y
   local r=P.clamp(-(x*dx+y*dy)/max(.000001,dx*dx+dy*dy),0,1)
   local q=P.at(b,r*segment)
   if q.z>C.diveZ and dest.z<=C.diveZ then
    r=(b.z-C.diveZ)/(b.z-dest.z) q=P.at(b,r*segment)
   end
   if q.x*p.side>=0 and q.z<=C.diveZ+.02 and (x+r*dx)^2+(y+r*dy)^2<=C.diveReach^2 then
    earlier(r,"dive",p)
   end
  end
 end
 local old,oldY=b.x,b.y
 integrate(b,segment*(t or 1))
 if old*b.x<=0 and old~=b.x then
  local crossingY=oldY+(b.y-oldY)*(-old/(b.x-old))
  if abs(crossingY)>C.span then self:deferPoint(5-self.last.team,"Outside net",self.players[self.last.id]) end
  self.crossed=true
 end
 if abs(b.x)>C.outerX or abs(b.y)>C.outerY then
  self:deferPoint(5-self.last.team,"Out")
  contain(b)
 end
 if b.z<=C.radius or (fall<=dt and (not t or t==1)) then b.z=C.radius self:land() return end
 if self.phase=="falling" then return end
 if who then
  local aim=who.motion and who.motion.aim
  if kind=="dive" then who.motion=nil who.lock=self.time+who.h.recover*C.diveRecovery end
  self:contact(who,kind,aim)
 elseif kind then
  if kind=="post" or kind=="antenna" then
   b.vx,b.vy,b.vz=-b.vx*C.netLoss,b.vy*C.friction,b.vz*C.friction
   self:deferPoint(5-self.last.team,kind,self.players[self.last.id])
   return
  end
  self.fakes={}
  P.bounce(b,kind,self.sides[self.owner])
  self.emit("net")
 end
 for _,p in ipairs(self.order) do
  if p.motion and p.motion.kind=="dive" and p.lock>self.time then p.motion=nil end
 end
end
end
