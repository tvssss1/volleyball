local C=require("vb.balance")
local V={}
local base="particles/"
local trailPath=base.."vb/super.vpcf"
local paths={burst=base.."basic_explosion/basic_explosion.vpcf",flash=base.."basic_projectile/basic_projectile_explosion_flash.vpcf",
 spark=base.."basic_trail/basic_trail.vpcf",impact=base.."basic_projectile/basic_projectile_explosion.vpcf"}
local ringPath=base.."ui_mouseactions/range_display.vpcf"
local tunnelPath=base.."units/heroes/hero_bex/bex_madness_screenfx_vignette.vpcf"
local sounds={attack="Hero_Tiny.Toss.Impact",serve="Hero_Tiny.Toss.Impact",spike="Hero_EarthShaker.Totem.Attack",
 receive="DOTA_Item.Buckler.Activate",block="DOTA_Item.LinkensSphere.Activate",dive="DOTA_Item.ForceStaff.Activate",
 scepter="Hero_EarthShaker.EchoSlam",blink="DOTA_Item.BlinkDagger.Activate",force="DOTA_Item.ForceStaff.Activate",
 drum="DOTA_Item.DoE.Activate",halberd="DOTA_Item.HeavensHalberd.Activate",shadow="DOTA_Item.InvisibilitySword.Activate",
 harpoon="DOTA_Item.Harpoon.Cast",essence="DOTA_Item.DustOfAppearance.Activate",shard="DOTA_Item.DiffusalBlade.Activate"}
local contactFX={attack="spark",serve="spark",spike="impact",receive="flash",dive="spark",block="burst",scepter="burst"}
function V.precache(ctx)
 PrecacheResource("particle",trailPath,ctx)
 PrecacheResource("particle",ringPath,ctx)
 PrecacheResource("particle",tunnelPath,ctx)
 for _,path in pairs(paths) do PrecacheResource("particle",path,ctx) end
 for _,path in ipairs({"game_sounds_custom","game_sounds_items","game_sounds_heroes/game_sounds_tiny","game_sounds_heroes/game_sounds_earthshaker"}) do
  PrecacheResource("soundfile","soundevents/"..path..".vsndevts",ctx)
 end
 PrecacheResource("model","models/vb/ball.vmdl",ctx)
end
function V.particle(name,pos)
 local i=ParticleManager:CreateParticle(paths[name],PATTACH_WORLDORIGIN,nil)
 ParticleManager:SetParticleControl(i,0,pos)
 ParticleManager:ReleaseParticleIndex(i)
end
function V.prop(name,x,y,z)
 return SpawnEntityFromTableSynchronous("prop_dynamic",{model="models/vb/"..name..".vmdl",origin=Vector(x,y,z),solid="0"})
end
local function clearParticle(index)
 ParticleManager:DestroyParticle(index,true)
 ParticleManager:ReleaseParticleIndex(index)
end

-- World-space cues use the same particle for real and decoy flights.
local P=require("vb.physics")
function V.markers(g)
 local m=g.m
 local live=m.phase=="live"
 local rings=g.rings or {}
 g.rings=rings
 local n=0
 local function ring(pos,radius)
  n=n+1
  local index=rings[n]
  if not index then
   index=ParticleManager:CreateParticle(ringPath,PATTACH_WORLDORIGIN,nil)
   rings[n]=index
  end
  ParticleManager:SetParticleControl(index,0,Vector(pos.x,pos.y,C.floor+3))
  ParticleManager:SetParticleControl(index,1,Vector(radius,0,0))
 end
 local function flight(b)
  ring(b,C.radius)
  if live then ring(P.at(b,P.lifetime(b)),48) end
 end
 flight(m.ball)
 for _,fake in ipairs(m.fakes) do flight(fake) end
 for _,trap in ipairs(m.traps) do ring(trap,C.trapRadius) end
 for i=#rings,n+1,-1 do clearParticle(rings[i]) rings[i]=nil end
end

-- Use the native buff strip for the serving player's timer and team touch count.
function V.possession(m)
 for _,p in ipairs(m.order) do
  local u=p.unit
  if u and not u:IsNull() then
   if m.phase=="serve" and p==m.serving then
    u:AddNewModifier(u,nil,"modifier_vb_serve",{duration=C.serve})
   else
    u:RemoveModifierByName("modifier_vb_serve")
   end
   if m.phase=="live" and p.team==m.owner and m.touches>0 then
    local count=u:FindModifierByName("modifier_vb_touches") or u:AddNewModifier(u,nil,"modifier_vb_touches",{})
    count:SetStackCount(m.touches)
   else
    u:RemoveModifierByName("modifier_vb_touches")
   end
  end
 end
end

local buffs={"shadow","shard","drum","halberd","essence"}
function V.buffs(m,p)
 local u=p.unit
 for _,key in ipairs(buffs) do
  local name="modifier_vb_"..key
  if not m:active(p,key) and u:HasModifier(name) then
   u:RemoveModifierByName(name)
   if key=="shadow" then V.particle("flash",u:GetAbsOrigin()) end
  end
 end
 if m:active(p,"essence") then
  local player=PlayerResource:GetPlayer(p.id)
  if not p.tunnel and player then
   p.tunnel=ParticleManager:CreateParticleForPlayer(tunnelPath,PATTACH_ABSORIGIN_FOLLOW,u,player)
  end
 elseif p.tunnel then
  clearParticle(p.tunnel)
  p.tunnel=nil
 end
end

local activities={invoker=2,nevermore=1,antimage=1,marci=2,elder_titan=1,monkey_king=1,shadow_shaman=2,ringmaster=1,dazzle=2,techies=1}
function V.trail(g,unit)
 if g.trail then
  ParticleManager:DestroyParticle(g.trail,false)
  ParticleManager:ReleaseParticleIndex(g.trail)
  g.trail=nil
 end
 if unit then g.trail=ParticleManager:CreateParticle(trailPath,PATTACH_ABSORIGIN_FOLLOW,unit) end
end
function V.event(g,event,p,k)
 if event=="contact" or event=="point" or event=="net" or event=="miss" then
  V.trail(g,k=="scepter" and g.ball or nil)
 end
 if event=="point" then
  local ref=Entities:FindByName(nil,"vb_referee")
  if ref then EmitSoundOn("Volleyball.RefereeWhistle",ref) else EmitGlobalSound("Volleyball.RefereeWhistle") end
  print("[VB] point",p,k,g.m.points[2],g.m.points[3])
 elseif event=="winner" then
  GameRules:SetGameWinner(p)
 elseif event=="net" then
  EmitSoundOn("DOTA_Item.LinkensSphere.Activate",g.ball)
  V.particle("spark",g.ball:GetAbsOrigin())
 elseif p and p.unit and not p.unit:IsNull() then
  local u=p.unit
  if event=="contact" then
   local b=g.m.ball
   local pos=Vector(b.x,b.y,b.z+C.floor)
   EmitSoundOn(sounds[k],g.ball)
   V.particle(contactFX[k],pos)
   if k=="scepter" then
    V.particle("flash",pos)
    V.particle("impact",pos)
    ScreenShake(pos,4,50,.17,1600,0,true)
   end
   local act=(k=="receive" or k=="dive") and ACT_DOTA_CAST_ABILITY_1 or ACT_DOTA_ATTACK
   u:StartGestureWithPlaybackRate(act,p.h.rate*(k=="spike" and 1.38 or 1))
  elseif event=="action" and (k=="block" or k=="jump" or k=="dive") then
   local act=activities[p.h.id]==1 and ACT_DOTA_CAST_ABILITY_1 or ACT_DOTA_CAST_ABILITY_2
   u:StartGestureWithPlaybackRate(k=="jump" and ACT_DOTA_FLAIL or act,p.h.rate)
   if k=="dive" then V.particle("spark",u:GetAbsOrigin()) end
  elseif event=="item" then
   if k=="scepter" then V.trail(g,u) end
   EmitSoundOn(sounds[k] or "DOTA_Item.BlinkDagger.Activate",u)
   V.particle(k=="scepter" and "burst" or "flash",u:GetAbsOrigin())
  elseif sounds[event] then
   V.particle("spark",u:GetAbsOrigin())
   if event=="shard" then EmitSoundOn(sounds[event],u) end
  end
 end
end
return V
