for _,name in ipairs({"ball","athlete","serve","touches","shadow","drum","shard","halberd","essence"}) do
 LinkLuaModifier("modifier_vb_"..name,"vb/modifiers.lua",LUA_MODIFIER_MOTION_NONE)
end
