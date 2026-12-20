-- Cosmetic reactions run on the match clock, separately from ball physics.
local V=require("vb.effects")
local Arena={}
Arena.__index=Arena
local tracer="particles/items_fx/dagon.vpcf"
local function valid(e) return e and not e:IsNull() end
function Arena.precache(ctx)
 PrecacheResource("model","models/vb/official.vmdl",ctx)
 PrecacheResource("particle",tracer,ctx)
end
function Arena.new() return setmetatable({},Arena) end

function Arena:seats()
 self.fans={}
 for _,e in ipairs(Entities:FindAllByClassname("prop_dynamic")) do
  local id=tonumber((e:GetName() or ""):match("^vb_fan_(%d+)$"))
  if id then
   local p=e:GetAbsOrigin()
   self.fans[#self.fans+1]={entity=e,pos=p,delay=.00010*math.abs(p.x)+(id%7)*.016,
    height=39+(id%5)*5,period=.37+(id%4)*.022}
  end
 end
end

-- Aim, flash and recoil only. No attacks or damage orders go to heroes.
local function aim(shot,fire)
 local pos=shot.target:GetAbsOrigin()
 local target=Vector(pos.x,pos.y,pos.z+85)
 local o=shot.ref:GetAbsOrigin()
 local dx,dy=target.x-o.x,target.y-o.y
 local distance=math.max(1,math.sqrt(dx*dx+dy*dy))
 local yaw=math.deg(math.atan2(dy,dx))
 shot.ref:SetAngles(0,yaw,0)
 shot.yaw=yaw
 if not fire then return end
 local muzzle=Vector(o.x+(132*dx+11*dy)/distance,o.y+(132*dy-11*dx)/distance,o.z+94)
 local beam=ParticleManager:CreateParticle(tracer,PATTACH_WORLDORIGIN,nil)
 ParticleManager:SetParticleControl(beam,0,muzzle)
 ParticleManager:SetParticleControl(beam,1,target)
 ParticleManager:SetParticleControl(beam,2,Vector(450,0,0))
 ParticleManager:ReleaseParticleIndex(beam)
 V.particle("flash",muzzle)
 V.particle("impact",target)
 EmitSoundOn("Volleyball.RefereeShot",shot.ref)
 shot.ref:SetAngles(-6,yaw,0)
 shot.fired=true
end

function Arena:celebrate(now,side,offender)
 if not self.fans then self:seats() end
 self.start,self.side,self.nextFrame=now,side,now
 self.lastShot=nil
 EmitGlobalSound("Volleyball.Cheer")
 if offender and not offender.off and valid(offender.unit) then
  local ref=Entities:FindByName(nil,"vb_referee")
  if valid(ref) then
   self.shot={ref=ref,target=offender.unit}
   aim(self.shot,false)
  end
 end
end

function Arena:update(now)
 if not self.start or now<self.nextFrame then return end
 self.nextFrame=now+.045
 local t=now-self.start
 local shot=self.shot
 if shot then
  if not valid(shot.ref) or not valid(shot.target) or t>=.68 then
   if valid(shot.ref) then shot.ref:SetAngles(0,90,0) end
   self.shot=nil
  elseif not shot.fired then
   aim(shot,t>=.12)
   if shot.fired then self.lastShot=shot.target:GetPlayerOwnerID() end
  elseif t>=.24 and not shot.settled then
   shot.ref:SetAngles(0,shot.yaw,0)
   shot.settled=true
  end
 end
 -- A staggered double jump ripples out from the net. The scoring end
 -- jumps higher. Each fan returns to its cached, exact seat position.
 local running=false
 for _,f in ipairs(self.fans) do
  local age=(t-f.delay)/f.period
  if age<2 then
   running=true
   if age>=0 and valid(f.entity) then
    local u=age%1
    local height=f.height*(age<1 and 1 or .64)*(f.pos.x*self.side>0 and 1 or .55)
    f.entity:SetAbsOrigin(Vector(f.pos.x,f.pos.y,f.pos.z+4*u*(1-u)*height))
    f.moving=true
   end
  elseif f.moving then
   if valid(f.entity) then f.entity:SetAbsOrigin(f.pos) end
   f.moving=nil
  end
 end
 if not running and not self.shot then self.start=nil end
end
return Arena
