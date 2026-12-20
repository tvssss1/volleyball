modifier_vb_ball=class({})
function modifier_vb_ball:IsHidden() return true end
function modifier_vb_ball:IsPurgable() return false end
function modifier_vb_ball:CheckState()
 -- The simulation supplies the full ball height, without a flying unit's hover offset.
 return {
  [MODIFIER_STATE_INVULNERABLE]=true,[MODIFIER_STATE_UNSELECTABLE]=true,
  [MODIFIER_STATE_NO_HEALTH_BAR]=true,[MODIFIER_STATE_NOT_ON_MINIMAP]=true,
  [MODIFIER_STATE_NO_UNIT_COLLISION]=true,[MODIFIER_STATE_DISARMED]=true,
  [MODIFIER_STATE_ATTACK_IMMUNE]=true,[MODIFIER_STATE_MAGIC_IMMUNE]=true,
  [MODIFIER_STATE_NO_TEAM_MOVE_TO]=true,
  [MODIFIER_STATE_COMMAND_RESTRICTED]=true
 }
end

modifier_vb_athlete=class({})
function modifier_vb_athlete:IsHidden() return true end
function modifier_vb_athlete:IsPurgable() return false end
-- Native stat panels run on the client. Replicate changes in speed and
-- movement restrictions separately from the height stack used for jumps.
function modifier_vb_athlete:OnCreated()
 if IsServer() then self:SetHasCustomTransmitterData(true) end
end
function modifier_vb_athlete:AddCustomTransmitterData()
 return {speed=self.speed or 450,frozen=self.frozen and 1 or 0}
end
function modifier_vb_athlete:HandleCustomTransmitterData(data)
 self.speed,self.frozen=data.speed,data.frozen==1
end
function modifier_vb_athlete:SetMovement(speed,frozen)
 if self.speed==speed and self.frozen==frozen then return end
 self.speed,self.frozen=speed,frozen
 self:SendBuffRefreshToClients()
end
function modifier_vb_athlete:CheckState()
 return {[MODIFIER_STATE_INVULNERABLE]=true,[MODIFIER_STATE_DISARMED]=true,
  [MODIFIER_STATE_NO_UNIT_COLLISION]=true,
  [MODIFIER_STATE_ROOTED]=self.frozen or false}
end
function modifier_vb_athlete:DeclareFunctions()
 return {MODIFIER_PROPERTY_VISUAL_Z_DELTA,MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE,
 MODIFIER_PROPERTY_MOVESPEED_ABSOLUTE_MAX}
end
function modifier_vb_athlete:GetVisualZDelta() return self:GetStackCount() end
function modifier_vb_athlete:GetModifierMoveSpeed_Absolute() return self.speed or 450 end
function modifier_vb_athlete:GetModifierMoveSpeed_AbsoluteMax() return 705 end

modifier_vb_shadow=class({})
function modifier_vb_shadow:GetTexture() return "item_invis_sword" end
function modifier_vb_shadow:IsPurgable() return false end
function modifier_vb_shadow:CheckState() return {[MODIFIER_STATE_INVISIBLE]=true} end
function modifier_vb_shadow:DeclareFunctions() return {MODIFIER_PROPERTY_INVISIBILITY_LEVEL} end
function modifier_vb_shadow:GetModifierInvisibilityLevel() return 1 end


-- These display the simulation's remaining buff time on Dota's modifier bar.
local function timed(icon,debuff)
 local buff=class({})
 function buff:GetTexture() return "item_"..icon end
 function buff:IsPurgable() return false end
 function buff:IsDebuff() return debuff end
 return buff
end
modifier_vb_drum=timed("ancient_janggo",false)
modifier_vb_shard=timed("aghanims_shard",false)
modifier_vb_halberd=timed("heavens_halberd",true)
modifier_vb_essence=timed("dust",true)


modifier_vb_serve=class({})
function modifier_vb_serve:IsPurgable() return false end
function modifier_vb_serve:GetTexture() return "vb_attack" end

modifier_vb_touches=class({})
function modifier_vb_touches:IsPurgable() return false end
function modifier_vb_touches:GetTexture() return "vb_receive" end
