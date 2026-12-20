local C=require("vb.balance")
local P=require("vb.physics")
local A={}
local keys={vb_attack="q",vb_spike="q",vb_jump="w",vb_receive="e",vb_dive="e",vb_block="e"}
local names={"vb_attack","vb_jump","vb_receive","vb_spike","vb_block","vb_dive"}

-- Each native button targets through Dota. The match still decides whether
-- contact is legal, where the shot travels and when the slot can be used again.
local function playerFor(a)
 local game=GameRules.AddonTemplate
 local m=game and game.m
 local u=a:GetCaster()
 local p=m and m.players[u:GetPlayerOwnerID()]
 local key=keys[a:GetAbilityName()]
 if p and p.unit==u and not p.off and p.h and p.buttons and p.buttons[key]==a then
  return m,p,key
 end
end

local function cooldown(a)
 local u=a:GetCaster()
 local h=u and C.roster[u:GetUnitName():gsub("^npc_dota_hero_","")]
 local key=keys[a:GetAbilityName()]
 if key=="w" then return h and h.cd or 2 end
 return (key=="q" and C.qcd or C.ecd)*(h and h.tempo or 1)
end

local function filter(a)
 if not IsServer() then return UF_SUCCESS end
 local m,p,key=playerFor(a)
 if m and m:allowed(p,key) then return UF_SUCCESS end
 return UF_FAIL_CUSTOM
end
local function failed() return "#vb_unavailable" end
local function cast(a)
 local m,p,key=playerFor(a)
 if not m then a:EndCooldown() return end
 local aim=a:GetCursorPosition()
 if m:cast(p,key,{x=aim.x,y=aim.y}) then a:EndCooldown() end
end

local function action()
 local ability=class({})
 ability.GetCooldown=cooldown
 ability.CastFilterResult=filter
 ability.CastFilterResultLocation=filter
 ability.GetCustomCastError=failed
 ability.GetCustomCastErrorLocation=failed
 ability.OnSpellStart=cast
 return ability
end
vb_attack=action()
vb_jump=action()
vb_receive=action()
vb_spike=action()
vb_block=action()
vb_dive=action()

function A.equip(p)
 local u=p.unit
 local abilities={}
 for i=0,u:GetAbilityCount()-1 do
  local a=u:GetAbilityByIndex(i)
  if a and not keys[a:GetAbilityName()] then
   a:SetActivated(false)
   a:SetHidden(true)
  end
 end
 for i,name in ipairs(names) do
  local a=u:FindAbilityByName(name) or u:AddAbility(name)
  local old=u:GetAbilityByIndex(i-1)
  if old and old~=a then u:SwapAbilities(old:GetAbilityName(),name,false,false) end
  a:SetLevel(1)
  a:SetHidden(i>3)
  a:SetActivated(false)
  abilities[name]=a
 end
 p.spells=abilities
 p.buttons={q=abilities.vb_attack,w=abilities.vb_jump,e=abilities.vb_receive}
 p.spellCD={}
end

function A.order(p,o)
 if not p or not p.buttons or p.off then return false end
 if o.order_type~=DOTA_UNIT_ORDER_CAST_POSITION and o.order_type~=DOTA_UNIT_ORDER_CAST_NO_TARGET then return false end
 for _,a in pairs(p.buttons) do
  if a:entindex()==o.entindex_ability then return true end
 end
 return false
end

local function show(p,key,name)
 local old,new=p.buttons[key],p.spells[name]
 if old==new then return end
 p.unit:SwapAbilities(old:GetAbilityName(),name,false,true)
 old:SetHidden(true)
 new:SetHidden(false)
 p.buttons[key]=new
 p.spellCD[key]=nil
end

function A.sync(m,p)
 if not p.buttons or not p.h then return end
 local defense=m:mode(p,"e")
 -- A defensive icon must not identify the real flight among Manta decoys.
 if not p.jump and m.owner~=p.team and #m.fakes>0 then
  for _,fake in ipairs(m.fakes) do
   if P.dist(p,fake)<=p.h.save then defense="receive" break end
  end
 end
 show(p,"q","vb_"..m:mode(p,"q"))
 show(p,"e","vb_"..defense)
 for key,a in pairs(p.buttons) do
  -- Keep point targeting available while approaching the ball. Validate
  -- reach on release, so a player can line up a shot before contact.
  local enabled=not p.off and not m:busy(p) and
   ((m.phase=="serve" and p==m.serving and key=="q") or
   (m.phase=="live" and not (p.jump and (key=="w" or p.used))))
  if a:IsActivated()~=enabled then a:SetActivated(enabled) end
  local expires=p.cd[key] or 0
  if p.spellCD[key]~=expires then
   p.spellCD[key]=expires
   a:EndCooldown()
   if expires>m.time then a:StartCooldown(expires-m.time) end
  end
 end
end
return A
