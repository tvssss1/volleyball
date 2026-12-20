-- Loaded only by the Tools controller. Use actual bot players for the native HUD.
local C=require("vb.balance")
local P=require("vb.physics")
local B={size=3}
local pool={
 [2]={"dazzle","marci","antimage","ringmaster","invoker","elder_titan"},
 [3]={"nevermore","shadow_shaman","monkey_king","techies","elder_titan","antimage"}
}

-- Wait for the human picks, then fill only vacant slots. Each team gets a
-- support unless the human players already filled the team themselves.
function B.fill(g)
 local m=g.m
 if not IsInToolsMode() or g.filled or #m.order==0 then return end
 local used={}
 for _,p in ipairs(m.order) do
  if not p.h then return end
  used[p.h.id]=true
  p.bot=g.botIDs[p.id] or PlayerResource:IsFakeClient(p.id)
 end
 g.filled=true
 g.fillAttempts=(g.fillAttempts or 0)+1
 for team=2,3 do
  local lineup=m:team(team)
  local taken,supports={},0
  for _,p in ipairs(lineup) do
   taken[p.h.id]=true
   if p.h.role=="SUPPORT" then supports=supports+1 end
  end
  for slot=#lineup+1,B.size do
   local pick
   for _,key in ipairs(pool[team]) do
    local support=C.roster[key].role=="SUPPORT"
    local needSupport=slot==B.size and supports==0
    if not taken[key] and (not needSupport or support) and (not support or supports<2) then
     pick=pick or key
     if not used[key] then pick=key break end
    end
   end
   local name="npc_dota_hero_"..pick
   local u=GameRules:AddBotPlayerWithEntityScript(name,"VB "..C.roster[pick].name,team,"",true)
   if not u or u:IsNull() then
    print("[VB] Could not add bot",team,name)
    if g.fillAttempts<3 then g.filled=false end
    break
   end
   taken[pick],used[pick]=true,true
   if C.roster[pick].role=="SUPPORT" then supports=supports+1 end
   local id=u:GetPlayerOwnerID()
   g.botIDs[id]=true
   print("[VB] Added bot",id,team,name)
  end
 end
 g:syncRoster()
end

local function active(p)
 return p.h and not p.off and p.unit and not p.unit:IsNull()
end

-- Keep real movement orders sparse. Travel time, jumps, dashes and cooldowns
-- all use the same hero stats and physics as a human player's.
local function move(m,p,q)
 if m:busy(p) or m.time<(p.nextMove or 0) then return end
 if P.dist(p,q)<30 then
  if p.destination then p.unit:Stop() p.destination=nil end
  return
 end
 if p.destination and P.dist(p.destination,q)<42 and m.time<p.retryMove then return end
 p.destination={x=q.x,y=q.y}
 p.nextMove,p.retryMove=m.time+.12,m.time+.55
 p.unit:MoveToPosition(Vector(q.x,q.y,C.floor))
end

local function attackTarget(p,serve)
 local depth=serve and math.random(710,1230) or math.random(570,1390)
 return {x=-p.side*depth,y=math.random(-590,590)}
end

local function setterTarget(m,p)
 local best,score
 local favorHuman=math.random()<.65
 for _,a in ipairs(m.order) do
  if a~=p and a.team==p.team and active(a) and not m:busy(a) then
   -- Offer the tester a set when they are in position for a return.
   local cost=math.abs(a.x)
   if not a.bot then cost=cost+(favorHuman and -650 or 1100) end
   if not best or cost<score then best,score=a,cost end
  end
 end
 if not best then return attackTarget(p) end
 local x=best.bot and P.clamp(math.abs(best.x)-365,155,340) or P.clamp(math.abs(best.x),175,1260)
 return {x=p.side*x,y=P.clamp(best.y,-550,550)}
end

-- Select one receiver per flight. Reserve nearby balls for a human teammate.
local function plan(m,b,fall)
 local drop=P.at(b,fall)
 if not P.inside(drop) then return end
 local point=P.at(b,math.max(0,fall-.065))
 local best,cost
 for _,p in ipairs(m.order) do
  if active(p) and p.side*drop.x>0 and not m:fault(p) and not m:busy(p) then
   local d=P.dist(p,point)
   if not p.bot and d<p.h.save+100 then return end
   local eta=(d-p.h.save)/m:speed(p)
   if p.bot and (not best or eta<cost) then best,cost=p,eta end
  end
 end
 if not best then return end
 local p=best
 local own=m.owner==p.team
 local plan={player=p,point=point,aim=attackTarget(p)}
 if not own and (m.inServe or math.random()<.66) then
  plan.pass=true
  plan.aim=setterTarget(m,p)
 elseif own and p.h.jump>=455 and not p.jump and (p.cd.w or 0)<=m.time then
  -- Intercept a set on the descending arc at the apex of our jump.
  local disc=b.vz*b.vz+2*C.gravity*(b.z-p.h.jump-105)
  if disc>0 then
   local hit=(b.vz+math.sqrt(disc))/C.gravity
   local q=P.at(b,hit)
   if hit>p.h.hang*.5 and q.x*p.side>0 and q.x*p.side<355 and
    P.dist(p,q)<m:speed(p)*(hit-.14)+p.h.hit then
    plan.jump=m.time+hit-p.h.hang*.5
    plan.point=q
   end
  end
 end
 return plan
end

local function play(m,job,fall)
 local p=job.player
 if not active(p) or m:busy(p) or m:fault(p) then return end
 move(m,p,job.point)
 if job.jump and m.time>=job.jump then
  job.jump=nil
  m:cast(p,"w",job.aim)
 end
 local b=m.ball
 if b.vz>=0 or p.side*b.x<0 then return end
 if p.jump then
  if p.z>350 and m:allowed(p,"q") then m:cast(p,"q",job.aim) end
  return
 end
 -- Don't beat a human teammate to the ball as they move into range.
 for _,a in ipairs(m.order) do
  if a.team==p.team and not a.bot and active(a) and not m:fault(a) and
   P.dist(a,b)<a.h.save and not m:busy(a) then return end
 end
 if not job.pass and m:allowed(p,"q") then
  m:cast(p,"q",job.aim)
 elseif (job.pass or b.z<=C.receiveZ) and m:mode(p,"e")=="receive" and m:allowed(p,"e") then
  m:cast(p,"e",job.aim)
 elseif fall<.34 and m:mode(p,"e")=="dive" then
  local d=P.dist(p,job.point)
  if d>p.h.save+m:speed(p)*fall and d<p.h.dive+C.diveReach and
   d/p.h.rush>=fall-.055 then m:cast(p,"e",job.aim) end
 end
end

local homes={{950,-350},{350,0},{950,350}}
local function positionTeam(m,assigned)
 local slots={[2]=0,[3]=0}
 for _,p in ipairs(m.order) do
  slots[p.team]=slots[p.team]+1
  if p.bot and active(p) and p~=assigned and m:canMove(p) then
   local home=homes[slots[p.team]] or homes[2]
   move(m,p,{x=p.side*home[1],y=home[2]})
  end
 end
end
function B.tick(g)
 local m=g.m
 if m.phase=="rebound" or m.phase=="set" then positionTeam(m) return end
 if m.phase=="serve" then
  positionTeam(m)
  local p=m.serving
  if p.bot and active(p) and m.time>=m.untilTime-C.serve+1.25 then
   m:cast(p,"q",attackTarget(p,true))
  end
  return
 end
 if m.phase~="live" or m.time<(g.nextDecision or 0) then return end
 g.nextDecision=m.time+.025
 local b=m.ball
 local fall=P.lifetime(b)
 if g.flight~=m.last or g.vx~=b.vx or g.decoys~=#m.fakes then
  g.flight,g.vx,g.decoys=m.last,b.vx,#m.fakes
  g.react=m.time+.12
  g.job=nil
  -- Wait for decoys to disappear rather than tracking the real ball.
  if #m.fakes==0 then g.job=plan(m,b,fall) end
 end
 if m.time<g.react then return end
 local job=g.job
 positionTeam(m,job and job.player)
 if job then play(m,job,fall) end
end
return B
