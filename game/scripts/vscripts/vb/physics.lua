local C=require("vb.balance")
local P={}
local abs,min,max,sqrt=math.abs,math.min,math.max,math.sqrt
function P.clamp(x,l,h) return max(l,min(h,x)) end
function P.dist(a,b) return sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
function P.dir(a,b)
 local d=max(.00001,P.dist(a,b))
 return (b.x-a.x)/d,(b.y-a.y)/d,d
end
function P.inside(a) return abs(a.x)<=C.courtX and abs(a.y)<=C.courtY end
function P.lifetime(b)
 return (b.vz+sqrt(max(0,b.vz^2+2*C.gravity*(b.z-C.radius))))/C.gravity
end
function P.at(b,t)
 return {x=b.x+t*b.vx,y=b.y+t*b.vy,z=b.z+t*b.vz-.5*C.gravity*t*t}
end
function P.limit(b)
 local scale=min(1,C.maxSpeed/max(1,sqrt(b.vx^2+b.vy^2+b.vz^2)))
 b.vx,b.vy,b.vz=b.vx*scale,b.vy*scale,b.vz*scale
end
function P.shot(b,target,kind,h,power,superIn)
 local dx,dy,d=P.dir(b,target)
 local t,range
 if kind=="spike" or kind=="scepter" then
  local speed=kind=="scepter" and C.super or C.spike*h.spike*P.clamp(b.z/520,.58,1)
  t=max(.105,d/(speed*power),sqrt(2*(b.z-C.radius)/C.gravity)*.32)
  -- A shallow angle must still leave the hand downward.
  t=min(t,sqrt(2*max(1,b.z-C.radius)/C.gravity)*.97)
  range=speed*power*t
 elseif kind=="receive" or kind=="dive" then
  t=C.passArc
  range=C.pass*h.pass*(kind=="dive" and C.divePower or 1)
  local errorAngle=(kind=="dive" and C.diveError or 0)+(superIn and .14 or 0)
  local a=math.sin(b.x*.08+b.y*.09+b.vx)*errorAngle/h.pass
  dx,dy=dx*math.cos(a)-dy*math.sin(a),dy*math.cos(a)+dx*math.sin(a)
 else
  range=C.attack*h.power*power
  -- Power also changes short flight timing. Keep enough loft for serves.
  t=max(C.minArc/(h.power*power)^.20,min(d/range,2.25))
  range=range*t
 end
 local v=min(d,range)/max(.001,t)
 b.vx,b.vy,b.vz=dx*v,dy*v,(C.radius-b.z)/t+.5*C.gravity*t
 if superIn and (kind=="receive" or kind=="dive") then
  b.vx,b.vy,b.vz=b.vx*C.rebound,b.vy*C.rebound,b.vz*1.08
 end
 P.limit(b)
end

-- Sweep the centre against expanded boxes. Relative motion includes a moving blocker.
local function sweep(a,b,x,y,z,w,d,h)
 local enter,leave=0,1
 local function slab(p,v,r)
  if abs(v)<1e-8 then return abs(p)<=r end
  local l,u=(-r-p)/v,(r-p)/v
  enter,leave=max(enter,min(l,u)),min(leave,max(l,u))
  return enter<=leave
 end
 if slab(a.x-x,b.x-a.x,w) and slab(a.y-y,b.y-a.y,d) and slab(a.z-z,b.z-a.z,h) then return enter end
end
local R=C.radius
function P.block(a,b,p)
 local old=p.prev or p
 local h=p.h
 local function localPos(v,q)
  return {x=(v.x-q.x)*p.side+C.blockOffset,y=v.y-q.y,z=v.z-q.z}
 end
 return sweep(localPos(a,old),localPos(b,p),0,0,(C.blockLow+h.height)/2,
  C.blockDepth+R,h.width+R,(h.height-C.blockLow)/2+R)
end
function P.deflect(b,p)
 local edge=P.clamp((b.y-p.y)/(p.h.width+R),-1,1)
 local high=P.clamp((b.z-p.z-C.blockLow)/(p.h.height-C.blockLow),0,1)
 local quality=p.h.control*(1-edge^2)*(.7+.3*high)
 local speed=sqrt(b.vx^2+b.vy^2+b.vz^2)
 local normal=abs(b.vx)
 b.vx=-p.side*normal*(1.12*quality-.27)
 b.vy=b.vy*.42+normal*edge*.48
 b.vz=b.vz*.24+speed*(.33-.96*quality)
 -- Even grazing contacts dissipate energy.
 local factor=min(1,.79*speed/max(1,sqrt(b.vx^2+b.vy^2+b.vz^2)))
 b.vx,b.vy,b.vz=b.vx*factor,b.vy*factor,b.vz*factor
 P.limit(b)
end
function P.net(a,b)
 local best,kind
 local function test(t,k) if t and (not best or t<best) then best,kind=t,k end end
 for _,s in ipairs({-1,1}) do
  test(sweep(a,b,0,s*C.pole,215.9,13.2+R,13.2+R,215.9+R),"post")
  test(sweep(a,b,0,s*C.antenna,453,2.4+R,2.4+R,41+R),"antenna")
 end
 test(sweep(a,b,0,0,C.net*.5,C.thickness+R,C.span+R,C.net*.5),"net")
 -- Rounded upper tape, swept in XZ.
 local x,z=a.x,a.z-C.net
 local u,w=b.x-x,b.z-a.z
 local aa,bb,cc=u*u+w*w,x*u+z*w,x*x+z*z-(R+C.thickness)^2
 local disc=bb*bb-aa*cc
 if aa>0 and bb<0 and disc>=0 then
  local t=max(0,(-bb-sqrt(disc))/aa)
  if t<=1 and z+w*t>=0 and abs(a.y+(b.y-a.y)*t)<=C.span+R then test(t,"tape") end
 end
 return best,kind
end
function P.bounce(b,kind,hitterSide)
 if kind=="tape" then
  local x,z=b.x/(C.thickness+R),(b.z-C.net)/(C.thickness+R)
  local v=(1+C.tapeLoss)*(b.vx*x+b.vz*z)
  b.vx,b.vz=(b.vx-v*x)*.91,(b.vz-v*z)*.91
  b.x,b.z=b.x+x*.1,b.z+z*.1
  -- Break a resting contact at the crown instead of bouncing in place.
  -- A perfectly balanced ball rolls back toward the last hitter.
  local threshold=C.gravity*C.dt
  if abs(b.vx)<threshold and abs(b.vz)<threshold then
   local side=b.x==0 and (hitterSide or 1) or (b.x<0 and -1 or 1)
   b.vx=side*threshold
  end
 else
  local s=b.x<0 and -1 or 1
  b.x=s*(R+C.thickness+.12)
  b.vx,b.vz=s*abs(b.vx)*C.netLoss,b.vz*C.friction
 end
 b.vy=b.vy*C.friction
end
return P
