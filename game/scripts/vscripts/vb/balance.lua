-- Distances in Hammer units, times in game seconds. z is relative to the deck.
local B = {
 dt=1/120, floor=128, radius=26, gravity=1420, maxSpeed=3950,
 courtX=1536,courtY=768,outerX=1920,outerY=1056,body=32,
 net=199.3*2.071249485, span=218.3*3.2445325851, thickness=3.2445325851,
 antenna=198*3.2445325851, pole=251.5*3.2445325851,
 netLoss=.34,tapeLoss=.46, friction=.8, spin=.72,
 draft=35,roleLimits={CORE=3,SUPPORT=2},serve=8,setPause=7, camera=2350,
 floorRestitution=.32,bounceSpeed=380,bounceCarry=.22,
 credits=1200,income=115,slots=4, maxTouches=3,sets={25,25,15},
 reach=178,low=28,receiveZ=161,buffer=.105, hysteresis=10, qcd=.42, ecd=.85,
 attack=1720, minArc=1.69, passArc=2.06, pass=1500, spike=2860,
 diveReach=127,diveZ=112,divePower=.75,diveError=.085,diveRecovery=.55,
 blockTime=.31,blockDepth=46,blockOffset=68,blockLow=62,blockLock=.10,
 super=3620,superTime=.18,superFall=.59,rebound=1.28,
 drumPower=1.14,drumSpeed=1.16,shardSpeed=1.24,shadowSpeed=1.18,
 slowPower=.70, superWeak=.83,superDrum=1.07, speedCap=705,
 forceSpeed=1540,harpoonSpeed=2050,trapLife=6,trapRadius=243,vision=325,
 split=.145,reveal=1, roster={}, items={}
}
-- name, role specialty, run, power, spike, reach XY, jump, hang, steer,
-- receive XY, pass factor, dive distance, dive speed, recovery, block height,
-- block half-width, block control, jump CD, action CD factor, gesture rate
local function hero(id,name,tip,speed,power,spike,hit,jump,hang,air,save,pass,dive,rush,recover,height,width,control,cd,tempo,rate)
 B.roster[id]={id=id,name=name,role=power>1 and "CORE" or "SUPPORT",tip=tip,
  speed=speed,power=power,spike=spike,hit=hit,jump=jump,hang=hang,air=air,
  save=save,pass=pass,dive=dive,rush=rush,recover=recover,height=height,
  width=width,control=control,cd=cd,tempo=tempo,rate=rate}
end
hero("invoker","Invoker","Placement and hang time / slow approach",448,1.10,1.02,182,505,1.07,.72,194,1.03,420,1450,.56,179,93,.83,2.1,1,1.38)
hero("nevermore","Shadow Fiend","Hardest hit / long recovery",445,1.22,1.13,180,484,.94,.64,166,.91,380,1470,.66,176,101,.8,2.25,1.12,1.25)
hero("antimage","Anti-Mage","Fast approach / narrow hands",521,1.04,1.01,157,490,.92,.89,181,.95,456,1630,.48,163,76,.78,1.7,.9,1.65)
hero("marci","Marci","Quick spike / short reach",494,1.14,1.11,150,524,.9,.81,172,.93,450,1570,.5,171,87,.9,1.83,.92,1.62)
hero("elder_titan","Elder Titan","Wide wall / slow rotation",411,1.18,1.06,208,456,1.04,.59,189,.94,350,1370,.7,223,142,.99,2.3,1.16,1.18)
hero("monkey_king","Monkey King","Highest contact / long jump cooldown",468,1.09,1.05,201,550,1.12,.76,174,.96,407,1500,.57,190,99,.85,2.42,1.04,1.43)
hero("shadow_shaman","Shadow Shaman","Precision sets / short stride",441,.91,.89,162,454,1,.71,259,1.25,535,1720,.36,179,104,.87,2.0,.83,1.45)
hero("ringmaster","Ringmaster","Tall hands and reach / slower dive",463,.97,.94,189,467,1.05,.68,248,1.15,507,1690,.43,215,119,.96,2.2,.92,1.31)
hero("dazzle","Dazzle","Quick recovery / low power",487,.88,.85,154,440,.91,.81,239,1.21,567,1840,.29,166,84,.81,1.84,.76,1.55)
hero("techies","Techies","Longest dive / lowest block",454,.95,.9,159,426,.93,.69,272,1.10,635,1960,.46,148,114,.77,2.13,.97,1.48)
local function item(key,name,icon,cost,cd,target,range,duration,tip)
 B.items[key]={key=key,name=name,icon=icon,cost=cost,cd=cd,target=target,range=range,duration=duration,tip=tip}
end
item("scepter","Aghanim's Scepter","ultimate_scepter",3150,36,"Enemy court",400,0,"Within 400 XY of ball. Pursue, strike and descend. Saves rebound 28% faster.")
item("shard","Aghanim's Shard","aghanims_shard",1950,16,"Passive",0,3,"Dig an enemy spike to purge movement penalties and give allies +24% speed.")
item("blink","Blink Dagger","blink",1750,13,"Point",480,0,"Instant reposition on your side. Excess distance is trimmed.")
item("shadow","Shadow Blade","invis_sword",1600,17,"Self",0,5,"Invisible and +18% speed until a volleyball action.")
item("force","Force Staff","force_staff",1450,12,"Hero",900,0,"Push a grounded player 355 along facing. Aim at yourself to self-cast.")
item("halberd","Heaven's Halberd","heavens_halberd",1850,19,"Enemy",1480,3.8,"Reduce attack and spike power 30%, Super Strike 17%.")
item("drum","Drum of Endurance","ancient_janggo",2100,24,"Team",0,4,"Allies gain 16% speed, 14% power and 7% Super Strike speed. Refreshes.")
item("harpoon","Harpoon","harpoon",1550,11,"Ball",825,0,"Rush toward predicted ball position. Follow up manually.")
item("essence","Essence Destieler","dust",1500,18,"Area",1820,3.5,"First enemy within 243 in 6s suffers tunnel vision.")
item("manta","Manta Style","manta",2500,21,"Passive",0,0,"Two decoy flights on contact. Reveal 1s before landing. Short flights skip.")
B.force=355
return B
