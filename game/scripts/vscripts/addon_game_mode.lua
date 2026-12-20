local C=require("vb.balance")
local P=require("vb.physics")
local Match=require("vb.match")
local V=require("vb.effects")
local Arena=require("vb.arena")
local Abilities=require("vb.native_abilities")
local Shop=require("vb.native_items")
require("vb.link_modifiers")

function Precache(ctx)
 if GetMapName()~="volleyball" then return end
 V.precache(ctx)
 Arena.precache(ctx)
 PrecacheUnitByNameSync("npc_volleyball_ball",ctx)
 for key in pairs(C.roster) do PrecacheUnitByNameSync("npc_dota_hero_"..key,ctx) end
end
local function vec(p) return Vector(p.x,p.y,C.floor+(p.z or 0)) end
local function valid(u) return u and not u:IsNull() end
local function navigate(p,x,y)
 local pos=Vector(x,y,C.floor)
 return GridNav:IsTraversable(pos) and not GridNav:IsBlocked(pos)
end
CAddonTemplateGameMode=CAddonTemplateGameMode or class({})
local G=CAddonTemplateGameMode

-- Volleyball points occupy the native team kill counters. No hero has to die.
function G:score()
 local mode=GameRules:GetGameModeEntity()
 local points=self.m.points
 mode:SetTopBarTeamValue(2,points[2])
 mode:SetTopBarTeamValue(3,points[3])
 mode:SetCustomRadiantScore(points[2])
 mode:SetCustomDireScore(points[3])
end

function G:event(kind,p,k,offender)
 local m=self.m
 if kind=="contact" or kind=="serve" or kind=="point" then V.possession(m) end
 if kind=="place" and valid(p.unit) then
  p.unit:Stop()
  p.unit:SetAbsOrigin(vec(p))
  p.unit:SetForwardVector(Vector(-p.side,0,0))
  return
 elseif kind=="point" then
  -- Keep the exact impact visible for this frame even if later physics
  -- steps in the same frame have already started the rebound.
  self.impact=vec(m.ball)
  if valid(self.ball) then self.ball:SetAbsOrigin(self.impact) end
  self:score()
  Shop.point(m)
  local team=p==2 and "Radiant" or "Dire"
  local result=(m.phase=="set" or m.phase=="won") and " wins the set" or " scores"
  GameRules:SendCustomMessage(team..result.." ("..k.."). Sets "..m.sets[2].." - "..m.sets[3],0,0)
 elseif kind=="serve" then
  self.impact=nil
  self:score()
  ShowCustomHeaderMessage("#vb_serve",p.id,C.serve,math.min(C.serve,3))
 elseif C.items[kind] and valid(p.unit) then
  p.unit:AddNewModifier(p.unit,nil,"modifier_vb_"..kind,{duration=C.items[kind].duration})
 end
 V.event(self,kind,p,k)
 if kind=="point" and self.arena then self.arena:celebrate(m.time,m.sides[p],offender) end
end

function G:orders(o)
 if o.issuer_player_id_const==-1 then return true end
 local m=self.m
 local p=m.players[o.issuer_player_id_const]
 local shop=Shop.order(m,p,o)
 if shop~=nil then return shop end
 if not p or not p.h or p.off or not valid(p.unit) then return false end
 if Abilities.order(p,o) then return true end
 if not m:canMove(p) or m:busy(p) then return false end
 local n=o.order_type
 if n==DOTA_UNIT_ORDER_CAST_POSITION or n==DOTA_UNIT_ORDER_CAST_NO_TARGET or n==DOTA_UNIT_ORDER_CAST_TARGET then
  local a=EntIndexToHScript(o.entindex_ability)
  return m.phase=="live" and valid(a) and a:IsItem() and a:GetCaster()==p.unit and C.items[a:GetAbilityName():match("^item_vb_(.+)$")]~=nil
 end
 if n==DOTA_UNIT_ORDER_MOVE_TO_POSITION then
  o.position_x=p.side*P.clamp(o.position_x*p.side,C.body,C.outerX-C.body)
  o.position_y=P.clamp(o.position_y,C.body-C.outerY,C.outerY-C.body)
  return true
 end
 return n==DOTA_UNIT_ORDER_STOP or n==DOTA_UNIT_ORDER_HOLD_POSITION
end

function G:equip(p,u,conflict)
 local m=self.m
 if conflict then
  -- Native pick rules cannot express per-team role caps or mirrored picks.
  m:pick(p,"random")
  GameRules:SendCustomMessage(conflict..". "..PlayerResource:GetPlayerName(p.id).." gets "..p.h.name.." (3 cores, 2 supports per team).",0,0)
 end
 local name="npc_dota_hero_"..p.h.id
 if u:GetUnitName()~=name then
  u=PlayerResource:ReplaceHeroWithNoTransfer(p.id,name,PlayerResource:GetGold(p.id),0)
  if not valid(u) then return end
 end
 p.unit=u
 u:SetAttackCapability(DOTA_UNIT_CAP_NO_ATTACK)
 u:SetAbilityPoints(0)
 Abilities.equip(p)
 p.mod=u:AddNewModifier(u,nil,"modifier_vb_athlete",{})
 p.mod:SetMovement(m:speed(p),true)
 if m.phase~="waiting" then self:event("place",p) end
 print("[VB] Athlete",p.id,name)
end

function G:syncRoster()
 local m=self.m
 local pending={}
 for id=0,DOTA_MAX_TEAM_PLAYERS-1 do
  if PlayerResource:IsValidPlayerID(id) then
   local p=m.players[id] or m:add(id,PlayerResource:GetTeam(id))
   if p then
    if self.botIDs and self.botIDs[id] then p.bot=true end
    local state=PlayerResource:GetConnectionState(id)
    local wasOff=p.off
    p.off=state==DOTA_CONNECTION_STATE_DISCONNECTED or state==DOTA_CONNECTION_STATE_ABANDONED
    local u=PlayerResource:GetSelectedHeroEntity(id)
    if valid(u) and (u~=p.unit or wasOff and not p.off) then
     if u~=p.unit then
      -- Reserve valid native choices first so a conflict cannot steal a teammate's hero.
      local key=u:GetUnitName():gsub("^npc_dota_hero_","")
      local conflict=not p.h and m:pick(p,key)
      pending[#pending+1]={player=p,unit=u,conflict=conflict}
     end
     if not p.bot then PlayerResource:SetCameraTarget(id,self.camera) end
    elseif not valid(u) and p.off and not p.h then
     m:pick(p,"random")
    end
   end
  end
 end
 for _,entry in ipairs(pending) do self:equip(entry.player,entry.unit,entry.conflict) end
end
function G:readHeroes()
 for _,p in ipairs(self.m.order) do
  if valid(p.unit) and p.h then
   local u=p.unit
   local pos,f=u:GetAbsOrigin(),u:GetForwardVector()
   p.fx,p.fy=f.x,f.y
   if self.m:canMove(p) and not p.motion and not p.forced then
    p.x=p.side*P.clamp(pos.x*p.side,C.body,C.outerX-C.body)
    p.y=P.clamp(pos.y,C.body-C.outerY,C.outerY-C.body)
   end
   p.forced=nil
  end
 end
end
function G:visuals()
 local m=self.m
 for _,p in ipairs(m.order) do
  local u=p.unit
  if valid(u) and p.mod and not p.mod:IsNull() then
   if p.h then
    p.mod:SetMovement(m:speed(p),not m:canMove(p) or not not m:busy(p))
    local height=math.floor(p.z+.5)
    if p.mod:GetStackCount()~=height then p.mod:SetStackCount(height) end
    if P.dist(u:GetAbsOrigin(),p)>.1 and m.phase~="waiting" then
     u:SetAbsOrigin(Vector(p.x,p.y,C.floor))
    end
    if p.block then u:SetForwardVector(Vector(-p.side,0,0)) end
    Abilities.sync(m,p)
    Shop.sync(m,p)
    V.buffs(m,p)
    local blind=m:active(p,"essence")
    if p.blind~=blind then
     u:SetDayTimeVisionRange(blind and C.vision or 2000)
     u:SetNightTimeVisionRange(blind and C.vision or 2000)
     p.blind=blind
    end
   end
  end
 end
 if not m.ball then return end
 V.markers(self)
 if not valid(self.ball) then
  self.ball=Entities:FindByName(nil,"volleyball_ball")
  if not valid(self.ball) then
   self.ball=CreateUnitByName("npc_volleyball_ball",vec(m.ball),false,nil,nil,DOTA_TEAM_NEUTRALS)
   self.ball:SetEntityName("volleyball_ball")
   self.ball:AddNewModifier(self.ball,nil,"modifier_vb_ball",{})
  end
 end
 for i=0,2 do
  local b=i==0 and m.ball or m.fakes[i]
  local entity=i==0 and self.ball or self.props[i]
  if b then
   if not valid(entity) then entity=V.prop("ball",b.x,b.y,C.floor+b.z) self.props[i]=entity end
   entity:SetAbsOrigin(i==0 and self.impact or vec(b))
   entity:SetAngles(b.spin,b.spin*.57,b.spin*.31)
  elseif valid(entity) then UTIL_Remove(entity) self.props[i]=nil end
 end
 self.impact=nil
end
function G:think()
 local state=GameRules:State_Get()
 if state>=DOTA_GAMERULES_STATE_POST_GAME then return nil end
 if GameRules:IsGamePaused() or state<DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then return .03 end
 local now=GameRules:GetGameTime()
 local m=self.m
 self.acc=self.acc+math.min(.25,now-(self.previous or now))
 self.previous=now
 if m.time>=self.check then
  self:syncRoster()
  if self.bots and not self.filled then self.bots.fill(self) end
  self.check=m.time+.4
 end
 self:readHeroes()
 while self.acc>=C.dt do self.acc=self.acc-C.dt m:step() end
 if self.bots then self.bots.tick(self) end
 if self.arena then self.arena:update(m.time) end
 self:visuals()
 return .01
end
-- Lock selections through Dota so the native player row and timeout still work.
-- During pregame, heroes have names but may not have spawned units yet.
function G:selectHero(event)
 if GameRules:State_Get()~=DOTA_GAMERULES_STATE_HERO_SELECTION then return end
 local id,name=event.PlayerID,event.hero
 local h=type(name)=="string" and C.roster[name:match("^npc_dota_hero_(%w[%w_]*)$")]
 if not h or not id or not PlayerResource:IsValidPlayerID(id) then return end
 local team=PlayerResource:GetTeam(id)
 if (team~=2 and team~=3) or PlayerResource:HasSelectedHero(id) then return end
 local count=0
 for other=0,DOTA_MAX_TEAM_PLAYERS-1 do
  if PlayerResource:IsValidPlayerID(other) and PlayerResource:GetTeam(other)==team then
   local picked=PlayerResource:GetSelectedHeroName(other) or ""
   if picked==name then return end
   local teammate=C.roster[picked:match("^npc_dota_hero_(.+)$")]
   if teammate and teammate.role==h.role then count=count+1 end
  end
 end
 local player=PlayerResource:GetPlayer(id)
 if player and count<C.roleLimits[h.role] then player:SetSelectedHero(name) end
end

function G:InitGameMode()
 local mode=GameRules:GetGameModeEntity()
 self.m=Match.new(function(...) self:event(...) end,navigate)
 self.arena=Arena.new()
 self.acc,self.check,self.props=0,0,{}
 local teamSize=5
 if IsInToolsMode() then
  self.bots=require("vb.tools_bots")
  self.botIDs={}
  teamSize=self.bots.size
  mode:SetBotThinkingEnabled(false)
 end
 GameRules:SetCustomGameTeamMaxPlayers(2,teamSize)
 GameRules:SetCustomGameTeamMaxPlayers(3,teamSize)
 GameRules:SetSameHeroSelectionEnabled(true)
 GameRules:SetHeroSelectionTime(C.draft)
 GameRules:SetHeroSelectPenaltyTime(0)
 for key in pairs(C.roster) do GameRules:AddHeroToWhitelist("npc_dota_hero_"..key) end
 GameRules:SetHideBlacklistedHeroes(true)
 GameRules:SetStrategyTime(0)
 GameRules:SetShowcaseTime(0)
 GameRules:SetPreGameTime(0)
 GameRules:SetGoldPerTick(0)
 GameRules:SetStartingGold(C.credits)
 GameRules:SetCustomGameSetupAutoLaunchDelay(IsInToolsMode() and 1 or 15)
 mode:SetTopBarTeamValuesOverride(true)
 mode:SetTopBarTeamValuesVisible(true)
 self:score()
 mode:SetFogOfWarDisabled(true)
 mode:SetCameraDistanceOverride(C.camera)
 mode:SetFreeCourierModeEnabled(false)
 mode:SetAnnouncerDisabled(true)
 mode:SetModifyExperienceFilter(function() return false end,self)
 mode:SetExecuteOrderFilter(Dynamic_Wrap(G,"orders"),self)
 Shop.init(mode)
 self.camera=SpawnEntityFromTableSynchronous("info_target",{origin=Vector(0,-40,C.floor),spawnflags="1"})
 mode:SetContextThink("Volleyball",function() return self:think() end,0)
 CustomGameEventManager:RegisterListener("vb_select_hero",function(_,event) self:selectHero(event) end)
 if IsInToolsMode() then
  Convars:RegisterCommand("vb_test_point",function()
   local m=self.m
   if m:deferPoint(2,"Tools") then assert(not m:deferPoint(2,"Duplicate")) end
  end,"Test single scoring",0)
  Convars:RegisterCommand("vb_status",function()
   local m=self.m
   print("[VB]",m.phase,#m.order,m.rally,m.time,m.points[2],m.points[3])
   local a=self.arena
   if a and a.fans then
    print("[VB] seats",#a.fans,"cheering",a.start~=nil,"last call",m.reason,"shot at",a.lastShot or "none")
   end
   if valid(self.ball) then print("[VB] ball",self.ball:GetAbsOrigin(),"clearance",m.ball.z-C.radius) end
   for _,p in ipairs(m.order) do
    if valid(p.unit) then print("[VB] player",p.id,p.team,p.bot and "bot" or "human",p.unit:GetUnitName(),p.unit:HasModifier("modifier_vb_athlete"),p.unit:GetAbsOrigin(),p.z) end
   end
  end,"Print match and entity state",0)
  Convars:RegisterCommand("vb_serve",function(_,id)
   local m=self.m
   local p=m.players[tonumber(id) or 0]
   if not p or not p.h or p.off or m.phase=="won" or m.phase=="set" then return end
   for i,a in ipairs(m:team(p.team)) do
    if a==p then m.server=p.team m.rotation[p.team]=i break end
   end
   m.traps,m.fakes={},{}
   V.trail(self,nil)
   m:serve()
  end,"Restart the rally with a chosen player serving (default player 0)",0)
  Convars:RegisterCommand("vb_smoke",function()
   local m=self.m
   if not m.order[1] or not m.order[1].h or m.phase=="won" then return end
   local p=m.order[1]
   m.server=p.team
   m.rotation[p.team]=1
   m:serve()
   p.cd.q,p.cd.w,p.cd.e=0,0,0
   local a={x=-1250*p.side,y=50}
   assert(not m:cast(p,"q",a))
   assert(not m:cast(p,"w",a))
   local start=m.time
   mode:SetContextThink("VB_Smoke",function()
    if m.time-start<.40 then return .02 end
    if m.phase=="live" and p.jump and not p.used then
     print("[VB] Apex",p.z,p.mod and p.mod:GetStackCount(),self.ball:GetAbsOrigin(),m:mode(p,"e"))
     m:cast(p,"e",a)
    end
    return nil
   end,.3)
  end,"Tools test of serve, jump, block and scoring",0)
 end
 print("[VB] Controller ready")
end
function Activate()
 if GetMapName()~="volleyball" then return end
 GameRules.AddonTemplate=G()
 GameRules.AddonTemplate:InitGameMode()
end
