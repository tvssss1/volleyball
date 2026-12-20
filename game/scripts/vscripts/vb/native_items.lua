local C=require("vb.balance")
local Shop={}
local byID,byName={},{}
for key in pairs(C.items) do byName["item_vb_"..key]=key end

function Shop.init(mode)
 -- The court has no base shops. Make the native shop reach both halves.
 GameRules:SetUseUniversalShopMode(true)
 mode:SetRecommendedItemsDisabled(true)
 local shop=SpawnDOTAShopTriggerRadiusApproximate(Vector(0,0,C.floor),2500)
 if shop then shop:SetShopType(DOTA_SHOP_HOME) end
 GameRules:SetWhiteListEnabled(true)
 local definitions=LoadKeyValues("scripts/npc/npc_items_custom.txt")
 for name in pairs(byName) do
  GameRules:AddItemToWhiteList(name)
  byID[tonumber(definitions[name].ID)]=name
 end
end

-- Native purchases handle the price, gold deduction and item creation. Keep
-- the original cap of four distinct items, movable between active slots.
function Shop.order(m,p,o)
 local n=o.order_type
 if n~=DOTA_UNIT_ORDER_PURCHASE_ITEM and n~=DOTA_UNIT_ORDER_MOVE_ITEM then return nil end
 if not p or not p.h or p.off or not p.unit or p.unit:IsNull() or m.phase=="won" then return false end
 if n==DOTA_UNIT_ORDER_MOVE_ITEM then
  return o.entindex_target>=0 and o.entindex_target<=5
 end
 local name=byID[o.entindex_ability]
 if not name then return false end
 local count=0
 for slot=0,14 do
  local item=p.unit:GetItemInSlot(slot)
  if item then
   local owned=item:GetAbilityName()
   if owned==name then return false end
   if byName[owned] then count=count+1 end
  end
 end
 return count<C.slots
end

function Shop.point(m)
 for _,p in ipairs(m.order) do
  PlayerResource:ModifyGold(p.id,C.income,true,DOTA_ModifyGold_Unspecified)
 end
end

-- p.cd is still the simulation clock, including for automatic Shard and
-- Manta procs. Only items in the six active inventory slots can trigger.
function Shop.sync(m,p)
 local equipped={}
 for slot=0,5 do
  local item=p.unit:GetItemInSlot(slot)
  local key=item and byName[item:GetAbilityName()]
  if key then
   equipped[key]=item
   p.cd[key]=p.cd[key] or 0
   if C.items[key].target=="Passive" then
    local remaining=p.cd[key]-m.time
    if remaining>0 and item:IsCooldownReady() then item:StartCooldown(remaining) end
   else
    local enabled=m.phase=="live" and not p.jump and not m:busy(p)
    if item:IsActivated()~=enabled then item:SetActivated(enabled) end
   end
  end
 end
 for key in pairs(C.items) do
  if not equipped[key] then p.cd[key]=nil end
 end
end

local function context(item,u)
 local m=GameRules.AddonTemplate.m
 local caster=item:GetCaster()
 local p=m.players[caster:GetPlayerOwnerID()]
 local key=byName[item:GetAbilityName()]
 if not p or p.unit~=caster or p.off or not key then return end
 local v=u and m.players[u:GetPlayerOwnerID()]
 return m,p,key,v and v.unit==u and v.id or nil
end
local function filter(item,pos,u)
 if not IsServer() then return UF_SUCCESS end
 local m,p,key,target=context(item,u)
 if m and not m:itemError(p,key,pos,target) then return UF_SUCCESS end
 return UF_FAIL_CUSTOM
end
local function cast(item)
 if not IsServer() then return end
 local m,p,key,target=context(item,item:GetCursorTarget())
 local pos=item:GetCursorPosition()
 if not m or m:item(p,key,{x=pos.x,y=pos.y},target) then item:EndCooldown() end
end
local function failed() return "#vb_unavailable" end
local function active()
 local ability=class({})
 ability.OnSpellStart=cast
 ability.CastFilterResult=filter
 ability.CastFilterResultLocation=filter
 ability.CastFilterResultTarget=function(item,u)
  if not IsServer() then return UF_SUCCESS end
  local result=UnitFilter(u,item:GetAbilityTargetTeam(),item:GetAbilityTargetType(),
   item:GetAbilityTargetFlags(),item:GetCaster():GetTeamNumber())
  if result~=UF_SUCCESS then return result end
  return filter(item,nil,u)
 end
 ability.GetCustomCastError=failed
 ability.GetCustomCastErrorLocation=failed
 ability.GetCustomCastErrorTarget=failed
 return ability
end

item_vb_scepter=active()
item_vb_blink=active()
item_vb_shadow=active()
item_vb_force=active()
item_vb_halberd=active()
item_vb_drum=active()
item_vb_harpoon=active()
item_vb_essence=active()
function item_vb_essence:GetAOERadius() return C.trapRadius end
item_vb_shard=class({})
item_vb_manta=class({})

return Shop
