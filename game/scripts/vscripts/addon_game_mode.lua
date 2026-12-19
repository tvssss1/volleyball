-- Generated from template

if CAddonTemplateGameMode == nil then
	CAddonTemplateGameMode = class({})
end

function Precache( context )
	--[[
		Precache things we know we'll use.  Possible file types include (but not limited to):
			PrecacheResource( "model", "*.vmdl", context )
			PrecacheResource( "soundfile", "*.vsndevts", context )
			PrecacheResource( "particle", "*.vpcf", context )
			PrecacheResource( "particle_folder", "particles/folder", context )
	]]
end

-- The existing court is 8192 x 4096 Hammer units. Keep its geometry intact.
local CAMERA_DISTANCE = 5000
local HERO_SCALE_FACTOR = 3.0

local function SizePlayerHero(hero)
    if not hero or hero:IsNull() or not hero:IsRealHero() or hero:IsIllusion()
        or hero:GetPlayerOwnerID() < 0 then return end

    -- Remember the native scale so respawns and script reloads never compound it.
    hero.volleyballBaseScale = hero.volleyballBaseScale or hero:GetModelScale()
    hero.volleyballBaseBar = hero.volleyballBaseBar or hero:GetBaseHealthBarOffset()
    hero:SetModelScale(hero.volleyballBaseScale * HERO_SCALE_FACTOR)
    hero:SetHealthBarOffsetOverride(math.floor(hero.volleyballBaseBar * HERO_SCALE_FACTOR + 0.5))
end

function CAddonTemplateGameMode:OnVolleyballSpawn(event)
    if not event.entindex then return end
    local unit = EntIndexToHScript(event.entindex)
    if unit and not unit:IsNull() and unit:IsHero() then SizePlayerHero(unit) end
end

function CAddonTemplateGameMode:ConfigureVolleyballView()
    if GetMapName() ~= "volleyball" then return end
    local mode = GameRules:GetGameModeEntity()
    mode:SetCameraDistanceOverride(CAMERA_DISTANCE)
    if not self.volleyballSpawnListener then
        self.volleyballSpawnListener = ListenToGameEvent(
            "npc_spawned", Dynamic_Wrap(CAddonTemplateGameMode, "OnVolleyballSpawn"), self)
    end
    for _, hero in pairs(HeroList:GetAllHeroes()) do
        SizePlayerHero(hero)
    end
    print("[Volleyball] Camera distance", mode:GetCameraDistanceOverride(), "hero factor", HERO_SCALE_FACTOR)
end

-- Create the game mode when we activate
function Activate()
	GameRules.AddonTemplate = CAddonTemplateGameMode()
	GameRules.AddonTemplate:InitGameMode()
end

function CAddonTemplateGameMode:InitGameMode()
	self:ConfigureVolleyballView()
	GameRules:GetGameModeEntity():SetThink( "OnThink", self, "GlobalThink", 2 )
end

-- Evaluate the state of the game
function CAddonTemplateGameMode:OnThink()
	if GameRules:State_Get() == DOTA_GAMERULES_STATE_GAME_IN_PROGRESS then
		--print( "Template addon script is running." )
	elseif GameRules:State_Get() >= DOTA_GAMERULES_STATE_POST_GAME then
		return nil
	end
	return 1
end
-- Refresh an already-running tools match after script_reload.
if IsServer() and GameRules and GameRules.AddonTemplate then
    GameRules.AddonTemplate:ConfigureVolleyballView()
end
