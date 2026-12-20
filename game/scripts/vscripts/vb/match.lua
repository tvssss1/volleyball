local C=require("vb.balance")
local P=require("vb.physics")
local M={}
M.__index=M
function M.new(effect,navigate)
 return setmetatable({time=0,phase="waiting",untilTime=0,players={},order={},rally=0,
  server=2,rotation={[2]=1,[3]=1},points={[2]=0,[3]=0},sets={[2]=0,[3]=0},
  sides={[2]=-1,[3]=1},traps={},fakes={},touches=0,emit=effect or function() end,
  navigate=navigate or function() return true end},M)
end
function M:add(id,team)
 if self.players[id] or not self.sides[team] or #self:team(team)>=5 then return end
 local p={id=id,team=team,side=self.sides[team],cd={},buff={},x=0,y=0,z=0}
 self.players[id]=p
 table.insert(self.order,p)
 table.sort(self.order,function(a,b) return a.id<b.id end)
 return p
end
function M:team(t)
 local list={}
 for _,p in ipairs(self.order) do if p.team==t then list[#list+1]=p end end
 return list
end
function M:pick(p,key)
 if p.h then return "Pick locked" end
 local available={}
 local taken,slots={},{}
 for role,limit in pairs(C.roleLimits) do slots[role]=limit end
 for _,v in ipairs(self:team(p.team)) do
  if v.h then taken[v.h.id]=true slots[v.h.role]=slots[v.h.role]-1 end
 end
 for id,h in pairs(C.roster) do
  if not taken[id] and slots[h.role]>0 then available[#available+1]=id end
 end
 if key=="random" and #available>0 then key=available[math.random(#available)] end
 if not C.roster[key] then return "Unknown hero" end
 if taken[key] then return "Already picked" end
 if slots[C.roster[key].role]<=0 then return "Role full" end
 p.h=C.roster[key]
end
function M:reset(p)
 p.jump,p.used,p.block,p.motion,p.near,p.prev=nil,nil,nil,nil,nil,nil
 p.lock,p.z,p.buff,p.lastItem,p.buffer=0,0,{},nil,nil
end
function M:canMove(p)
 if self.phase=="ready" or self.phase=="serve" then return p~=self.serving end
 return self.phase~="waiting" and self.phase~="won"
end
function M:chooseServer()
 local lineup=self:team(self.server)
 if #lineup==0 then self.server=5-self.server lineup=self:team(self.server) end
 local idx=(self.rotation[self.server]-1)%math.max(1,#lineup)+1
 for i=1,#lineup do
  local q=lineup[(idx+i-2)%#lineup+1]
  self.serving=q
  if not q.off then break end
 end
end
function M:placeServer()
 local p=self.serving
 p.x,p.y=1510*p.side,0
 p.destination=nil
 self.emit("place",p)
end
function M:placeTeams()
 for _,t in ipairs({2,3}) do
  local k=0
  for _,p in ipairs(self:team(t)) do
   self:reset(p)
   p.side=self.sides[t]
   if p==self.serving then self:placeServer()
   else
    k=k+1
    p.x,p.y=({330,330,980,980,1250})[k]*p.side,({-320,320,-415,415,0})[k]
    self.emit("place",p)
   end
  end
 end
end
function M:serve()
 local previous=self.phase
 self.rally=self.rally+1
 self.pendingPoint=nil
 self.phase,self.untilTime="serve",self.time+C.serve
 self.last,self.owner,self.touches,self.crossed,self.blockLock=nil,nil,0,false,0
 self.inServe=true
 self:chooseServer()
 if previous=="rebound" or previous=="ready" then self:placeServer()
 else self:placeTeams() end
 local s=self.serving
 self.ball={x=s.x-67*s.side,y=s.y,z=121,vx=0,vy=0,vz=0,spin=0}
 self.emit("serve",s)
end
-- Faults settle who wins, but gravity keeps running until the ball lands.
function M:deferPoint(t,reason,offender)
 if self.phase~="live" and self.phase~="serve" then return false end
 self.pendingPoint={team=t,reason=reason,offender=offender}
 self.phase="falling"
 self.fakes={}
 return true
end
local function award(self,t,reason,offender)
 self.phase="rebound"
 self.points[t]=self.points[t]+1
 self.reason=reason
 if self.server~=t then
  self.rotation[t]=self.rotation[t]%math.max(1,#self:team(t))+1
 end
 self.server=t
 self.traps,self.fakes={},{}
 for _,p in ipairs(self.order) do self:reset(p) end
 local goal=C.sets[self.sets[2]+self.sets[3]+1]
 if self.points[t]>=goal and self.points[t]-self.points[5-t]>=2 then
  self.sets[t]=self.sets[t]+1
  self.phase,self.untilTime="set",self.time+C.setPause
  if self.sets[t]==2 then self.phase="won" end
 end
 self.emit("point",t,reason,offender)
 return true
end
function M:land()
 local b=self.ball
 if (self.phase~="live" and self.phase~="falling") or b.z>C.radius then return false end
 b.z=C.radius
 b.vz=math.min(C.bounceSpeed,math.max(0,-b.vz)*C.floorRestitution)
 b.vx,b.vy=b.vx*C.bounceCarry,b.vy*C.bounceCarry
 local pending=self.pendingPoint
 self.pendingPoint=nil
 if pending then return award(self,pending.team,pending.reason,pending.offender) end
 local last=self.last and self.last.team or self.server
 if self.inServe and not self.crossed then return award(self,5-self.server,"Service fault",self.serving) end
 if not P.inside(b) or b.x==0 then return award(self,5-last,"Out") end
 return award(self,b.x*self.sides[2]>0 and 3 or 2,"Floor")
end
function M:step()
 self.time=self.time+C.dt
 if self.phase=="waiting" then
  local all=#self.order>0
  for _,p in ipairs(self.order) do
   if not p.h then all=false end
  end
  if all then
   self.phase,self.untilTime="ready",self.time+2
   self:chooseServer()
   self:placeTeams()
  end
 elseif self.phase=="live" or self.phase=="falling" then
  for _,p in ipairs(self.order) do self:advance(p) end
  if self.phase=="live" then self:zones() end
  self:flight(C.dt)
 elseif self.phase=="serve" then
  if self.time>=self.untilTime then self:deferPoint(5-self.server,"Service clock",self.serving) end
 elseif self.phase=="rebound" or self.phase=="set" or self.phase=="won" then
  if not self:rebound(C.dt) then return end
  if self.phase=="won" then
   if not self.finished then self.finished=true self.emit("winner",self.server) end
   return
  end
  if self.phase=="set" then
   if self.time<self.untilTime then return end
   self.points={[2]=0,[3]=0}
   self.sides[2],self.sides[3]=self.sides[3],self.sides[2]
  end
  self:serve()
 elseif self.phase=="ready" and self.time>=self.untilTime then
  self:serve()
 end
end
require("vb.actions")(M)
require("vb.items")(M)
return M
