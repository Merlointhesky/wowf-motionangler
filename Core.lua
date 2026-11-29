-- Core.lua for ForeverMotionAngler
-- Target Client: World of Warcraft Forever v1.60.x (Interface: 16001)

local addonName, FMA = ...
_G.ForeverMotionAngler = FMA

FMA.Version = "1.8.0"
FMA.Events = FMA.Events or {}

-- Runtime State
FMA.State = {
    hasPoleEquipped = false,
    poleItemID = nil,
    poleName = nil,
    poleBonus = 0,
    lastKnownMainHandID = nil,     -- Live tracker of last equipped non-pole Main-Hand weapon
    lastKnownOffHandID = nil,      -- Live tracker of last equipped Off-Hand weapon/shield
    isFishingModeActive = false,   -- True when override bindings + camera lock are engaged
    isUserEngaged = false,         -- True when the user initiated (or auto-engaged) Fishing Mode
    autoStartOnPoleEquip = false,  -- Set true when equipping a rod via Proximity Alert or HUD Quick-Equip
    pendingGearRestore = false,    -- Set true if combat lockdown blocked auto-reverting weapons/armor
    wasActiveBeforeCombat = false, -- True if combat interrupted an active Fishing Mode session
    isChannelingFishing = false,
    channelStartTime = 0,
    channelEndTime = 0,
    pendingBindingSync = false,
    forceShowHUD = false,
    sessionCasts = 0,
    sessionCatches = 0,
    catchLedger = {},              -- [itemName] = { name, icon, count, link }
    lastPoolAlertTime = 0,
    snoozePoolAlertUntil = 0,
    detectedPoolName = nil,
    lastAlertedPoolName = nil,
    playerMovedSinceLastAlert = true,
    continuousMoveTime = 0,
    lastAppliedLureBonus = nil,    -- Tracks bonus of the last lure applied to the rod
    lastAppliedLureName = nil,
    -- "Focus on Bobber" Camera Pan Animation State
    isBobberFocusActive = false,
    preCastCameraZoom = nil,
    bobberFocusZoomedAmount = 0,
    bobberFocusPendingStep = 0,
    bobberFocusRestoreUntil = 0,
}

----------------------------------------------------
-- Secret-Safe Value Helpers (WoW Forever 1.60.x / 16001)
----------------------------------------------------
function FMA.IsSecret(v)
    if v == nil then return false end
    local issecret = rawget(_G, "issecretvalue") or issecretvalue
    if issecret and issecret(v) then return true end
    local issectbl = rawget(_G, "issecrettable") or issecrettable
    if issectbl and issectbl(v) then return true end
    local canaccess = rawget(_G, "canaccessvalue") or canaccessvalue
    if canaccess and not canaccess(v) then return true end
    local ok = pcall(function() return v == "" end)
    if not ok then return true end
    return false
end

function FMA.SafeString(v)
    if v == nil or FMA.IsSecret(v) then return nil end
    local ok, res = pcall(function()
        if type(v) == "string" and v ~= "" then
            return v
        end
        return nil
    end)
    return ok and res or nil
end

function FMA.SafeNumber(v)
    if v == nil or FMA.IsSecret(v) then return nil end
    local ok, res = pcall(function()
        return tonumber(v)
    end)
    return ok and res or nil
end

function FMA:Print(msg)
    print("|cff00ccff[Forever Motion Angler]|r " .. tostring(msg))
end

function FMA:DebugPrint(msg)
    if self.db and self.db.debugMode then
        print("|cff88ccff[FMA Debug]|r " .. tostring(msg))
    end
end

----------------------------------------------------
-- Hidden Tooltip Scanner (For Fishing Enchants & Bonus Gear in Bags)
----------------------------------------------------
local scanTooltip = CreateFrame("GameTooltip", "FMACacheScanTooltip", UIParent, "GameTooltipTemplate")
scanTooltip:SetOwner(UIParent, "ANCHOR_NONE")

----------------------------------------------------
-- Centralized Event Frame
----------------------------------------------------
local eventFrame = CreateFrame("Frame", "ForeverMotionAnglerEventFrame")
eventFrame:SetScript("OnEvent", function(self, event, ...)
    if FMA.Events and FMA.Events[event] then
        FMA.Events[event](FMA, ...)
    end
end)

function FMA:RegisterEventSafe(event)
    pcall(function()
        eventFrame:RegisterEvent(event)
    end)
end

FMA:RegisterEventSafe("ADDON_LOADED")
FMA:RegisterEventSafe("PLAYER_LOGIN")
FMA:RegisterEventSafe("PLAYER_ENTERING_WORLD")
FMA:RegisterEventSafe("PLAYER_LOGOUT")
FMA:RegisterEventSafe("PLAYER_EQUIPMENT_CHANGED")
FMA:RegisterEventSafe("PLAYER_REGEN_DISABLED")
FMA:RegisterEventSafe("PLAYER_REGEN_ENABLED")
FMA:RegisterEventSafe("PLAYER_MOUNT_DISPLAY_CHANGED")
FMA:RegisterEventSafe("PLAYER_DEAD")
FMA:RegisterEventSafe("PLAYER_UNGHOST")
FMA:RegisterEventSafe("SPELLS_CHANGED")
FMA:RegisterEventSafe("SKILL_LINES_CHANGED")
FMA:RegisterEventSafe("CHAT_MSG_SKILL")
FMA:RegisterEventSafe("ZONE_CHANGED")
FMA:RegisterEventSafe("ZONE_CHANGED_INDOORS")
FMA:RegisterEventSafe("ZONE_CHANGED_NEW_AREA")
FMA:RegisterEventSafe("BAG_UPDATE_DELAYED")
FMA:RegisterEventSafe("UNIT_INVENTORY_CHANGED")
FMA:RegisterEventSafe("UNIT_AURA")
FMA:RegisterEventSafe("UNIT_SPELLCAST_CHANNEL_START")
FMA:RegisterEventSafe("UNIT_SPELLCAST_CHANNEL_STOP")
FMA:RegisterEventSafe("UNIT_SPELLCAST_CHANNEL_UPDATE")
FMA:RegisterEventSafe("LOOT_READY")
FMA:RegisterEventSafe("PLAYER_SOFT_INTERACT_CHANGED")
FMA:RegisterEventSafe("UPDATE_MOUSEOVER_UNIT")

----------------------------------------------------
-- Known Fishing Poles, Enchants, Gear, Lures, Pools & Zone Levels
----------------------------------------------------
FMA.FishingPolesList = {
    { itemID = 19970, bonus = 35, name = "Arcanite Fishing Pole" },
    { itemID = 44050, bonus = 30, name = "Mastercraft Kalu'ak Fishing Pole" },
    { itemID = 45991, bonus = 30, name = "Bone Fishing Pole" },
    { itemID = 45992, bonus = 30, name = "Jeweled Fishing Pole" },
    { itemID = 84661, bonus = 30, name = "Dragon Fishing Pole" },
    { itemID = 19022, bonus = 25, name = "Nat Pagle's Extreme Angler FC-5000" },
    { itemID = 45858, bonus = 25, name = "Nat's Lucky Fishing Pole" },
    { itemID = 6367,  bonus = 20, name = "Big Iron Fishing Pole" },
    { itemID = 25978, bonus = 20, name = "Seth's Graphite Fishing Pole" },
    { itemID = 46337, bonus = 20, name = "Staats' Fishing Pole" },
    { itemID = 6366,  bonus = 15, name = "Darkwood Fishing Pole" },
    { itemID = 84660, bonus = 10, name = "Pandaren Fishing Pole" },
    { itemID = 6365,  bonus = 5,  name = "Strong Fishing Pole" },
    { itemID = 12225, bonus = 3,  name = "Blump Family Fishing Pole" },
    { itemID = 6256,  bonus = 0,  name = "Fishing Pole" },
}

FMA.KnownFishingPoles = {}
for _, pole in ipairs(FMA.FishingPolesList) do
    FMA.KnownFishingPoles[pole.itemID] = pole.bonus
end

-- Known Permanent Fishing Enchant IDs in itemLink (|Hitem:itemID:enchantID:...|h)
FMA.KnownFishingEnchantIDs = {
    [846]  = 2, -- Enchant Gloves - Fishing (+2 Fishing)
    [2603] = 5, -- High Test Eternium Fishing Line (+5 Fishing)
    [3269] = 5, -- Enchant Gloves - Angler (+5 Fishing)
    [2657] = 5, -- Enchant Gloves - Fishing (+5 Fishing)
}

-- Known Intrinsic Fishing Bonus Armor Items (Hat / Boots)
FMA.KnownFishingArmorItems = {
    [19972] = { bonus = 5,  slot = 1,  name = "Lucky Fishing Hat" },
    [33820] = { bonus = 5,  slot = 1,  name = "Weather-Beaten Fishing Hat" },
    [19969] = { bonus = 5,  slot = 8,  name = "Nat Pagle's Extreme Anglin' Boots" },
    [50287] = { bonus = 15, slot = 8,  name = "Boots of the Bay" },
}

-- Maps equipLoc tokens to character inventory slot IDs (excluding weapons)
FMA.EquipLocToInvSlot = {
    ["INVTYPE_HEAD"]     = 1,  -- Head (Fishing Hats)
    ["INVTYPE_NECK"]     = 2,
    ["INVTYPE_SHOULDER"] = 3,
    ["INVTYPE_CHEST"]    = 5,
    ["INVTYPE_ROBE"]     = 5,
    ["INVTYPE_WAIST"]    = 6,
    ["INVTYPE_LEGS"]     = 7,
    ["INVTYPE_FEET"]     = 8,  -- Feet (Fishing Boots)
    ["INVTYPE_WRIST"]    = 9,
    ["INVTYPE_HAND"]     = 10, -- Hands (Gloves with +Fishing Enchant)
    ["INVTYPE_FINGER"]   = 11,
    ["INVTYPE_TRINKET"]  = 13,
    ["INVTYPE_CLOAK"]    = 15,
}

FMA.SlotLabels = {
    [1]  = "Head",
    [2]  = "Neck",
    [3]  = "Shoulder",
    [5]  = "Chest",
    [6]  = "Waist",
    [7]  = "Legs",
    [8]  = "Boots",
    [9]  = "Wrists",
    [10] = "Gloves",
    [11] = "Ring",
    [13] = "Trinket",
    [15] = "Cloak",
}

-- Ordered from strongest bonus to lowest
FMA.FishingLures = {
    { itemID = 6533,  bonus = 100, durationMin = 5,  name = "Aquadynamic Fish Attractor", icon = "Interface\\Icons\\INV_Misc_Food_26" },
    { itemID = 34861, bonus = 100, durationMin = 10, name = "Sharpened Fish Hook",        icon = "Interface\\Icons\\INV_Misc_Hook_01" },
    { itemID = 46006, bonus = 100, durationMin = 60, name = "Glow Worm",                  icon = "Interface\\Icons\\INV_Misc_MonsterTail_03" },
    { itemID = 7307,  bonus = 75,  durationMin = 10, name = "Flesh Eating Worm",          icon = "Interface\\Icons\\INV_Misc_MonsterTail_03" },
    { itemID = 6532,  bonus = 75,  durationMin = 10, name = "Bright Baubles",             icon = "Interface\\Icons\\INV_Misc_Gem_Variety_02" },
    { itemID = 6811,  bonus = 50,  durationMin = 10, name = "Aquadynamic Fish Lens",      icon = "Interface\\Icons\\INV_Misc_Spyglass_01" },
    { itemID = 6530,  bonus = 50,  durationMin = 10, name = "Nightcrawlers",              icon = "Interface\\Icons\\INV_Misc_MonsterTail_03" },
    { itemID = 6529,  bonus = 25,  durationMin = 10, name = "Shiny Bauble",               icon = "Interface\\Icons\\INV_Misc_Orb_03" },
}

-- Classic / Forever Clams & Bloated Fish that can be opened in 1 click
FMA.OpenableCatchItems = {
    5523,  -- Small Barnacled Clam
    5524,  -- Thick-shelled Clam
    7973,  -- Big-mouth Clam
    15874, -- Soft-shelled Clam
    24476, -- Jaggal Clam
    6292,  -- 10 Pound Mud Snapper (Bloated)
    6294,  -- 12 Pound Mud Snapper (Bloated)
    6363,  -- 15 Pound Mud Snapper (Bloated)
    6364,  -- 17 Pound Catfish (Bloated)
    13881, -- Bloated Redgill
    21164, -- Bloated Rockscale Cod
}

-- Classic / Forever Ranked Fishing Spell IDs (Highest to Lowest + Unified Fallback)
FMA.FishingSpellIDs = {
    18248,  -- Artisan Fishing (Max 300)
    7732,   -- Expert Fishing (Max 225)
    7731,   -- Journeyman Fishing (Max 150)
    7620,   -- Apprentice Fishing (Max 75)
    33095,  -- Master Fishing (Max 375)
    131474, -- Unified Fishing
}

-- Fishing Pool / School Skill Requirements Database (Classic & WoW Forever 1.60.x)
-- IMPORTANT: Patterns must be specific to actual Fishing Pools/Schools/Wreckage so mob names
-- (e.g. "Sunscale Screecher", "Deviate Creeper", "Silithid Swarm") are never misidentified as pools.
FMA.PoolSkillDatabase = {
    { pattern = "patch of elemental water", minSkill = 330, optimalSkill = 425, label = "Elemental Water (Lvl 55+)" },
    { pattern = "elemental water",          minSkill = 330, optimalSkill = 425, label = "Elemental Water (Lvl 55+)" },
    { pattern = "muddy churning water",     minSkill = 330, optimalSkill = 425, label = "Muddy Churning Water (ZG)" },
    { pattern = "stonescale eel swarm",     minSkill = 205, optimalSkill = 300, label = "Stonescale Eel Swarm (Lvl 45+)" },
    { pattern = "stonescale eel",           minSkill = 205, optimalSkill = 300, label = "Stonescale Eel Swarm (Lvl 45+)" },
    { pattern = "stonescale school",        minSkill = 205, optimalSkill = 300, label = "Stonescale Eel Swarm (Lvl 45+)" },
    { pattern = "mithril bound wreckage",   minSkill = 205, optimalSkill = 300, label = "Mithril Wreckage (Lvl 40+)" },
    { pattern = "mithril wreckage",         minSkill = 205, optimalSkill = 300, label = "Mithril Wreckage (Lvl 40+)" },
    { pattern = "bloodsail wreckage",       minSkill = 130, optimalSkill = 225, label = "Bloodsail Wreckage (Lvl 30+)" },
    { pattern = "waterlogged wreckage",     minSkill = 130, optimalSkill = 225, label = "Waterlogged Wreckage (Lvl 30+)" },
    { pattern = "floating wreckage",        minSkill = 130, optimalSkill = 225, label = "Floating Wreckage (Lvl 30+)" },
    { pattern = "schooner wreckage",        minSkill = 55,  optimalSkill = 150, label = "Schooner Wreckage (Lvl 20+)" },
    { pattern = "floating debris",          minSkill = 55,  optimalSkill = 150, label = "Floating Debris (Lvl 20+)" },
    { pattern = "oil spill",                minSkill = 55,  optimalSkill = 150, label = "Oil Spill (Lvl 20+)" },
    { pattern = "greater sagefish school",  minSkill = 130, optimalSkill = 225, label = "Greater Sagefish School (Lvl 30+)" },
    { pattern = "greater sagefish",         minSkill = 130, optimalSkill = 225, label = "Greater Sagefish School (Lvl 30+)" },
    { pattern = "sagefish school",          minSkill = 1,   optimalSkill = 75,  label = "Sagefish School (Lvl 10+)" },
    { pattern = "firefin snapper school",   minSkill = 55,  optimalSkill = 150, label = "Firefin Snapper School (Lvl 20+)" },
    { pattern = "firefin school",           minSkill = 55,  optimalSkill = 150, label = "Firefin Snapper School (Lvl 20+)" },
    { pattern = "firefin snapper",          minSkill = 55,  optimalSkill = 150, label = "Firefin Snapper School (Lvl 20+)" },
    { pattern = "oily blackmouth school",   minSkill = 1,   optimalSkill = 75,  label = "Oily Blackmouth School (Lvl 10+)" },
    { pattern = "blackmouth school",        minSkill = 1,   optimalSkill = 75,  label = "Oily Blackmouth School (Lvl 10+)" },
    { pattern = "oily blackmouth",          minSkill = 1,   optimalSkill = 75,  label = "Oily Blackmouth School (Lvl 10+)" },
    { pattern = "school of tastyfish",      minSkill = 130, optimalSkill = 225, label = "School of Tastyfish (STV)" },
    { pattern = "tastyfish school",         minSkill = 130, optimalSkill = 225, label = "School of Tastyfish (STV)" },
    { pattern = "school of deviate fish",   minSkill = 1,   optimalSkill = 75,  label = "School of Deviate Fish (Barrens)" },
    { pattern = "deviate fish school",      minSkill = 1,   optimalSkill = 75,  label = "School of Deviate Fish (Barrens)" },
    { pattern = "deviate school",           minSkill = 1,   optimalSkill = 75,  label = "School of Deviate Fish (Barrens)" },
    { pattern = "redgill school",           minSkill = 130, optimalSkill = 225, label = "Redgill School (Lvl 35+)" },
    { pattern = "nightfin snapper school",  minSkill = 205, optimalSkill = 300, label = "Nightfin School (Lvl 45+)" },
    { pattern = "nightfin school",          minSkill = 205, optimalSkill = 300, label = "Nightfin School (Lvl 45+)" },
    { pattern = "sunscale salmon school",   minSkill = 205, optimalSkill = 300, label = "Sunscale School (Lvl 45+)" },
    { pattern = "sunscale school",          minSkill = 205, optimalSkill = 300, label = "Sunscale School (Lvl 45+)" },
    { pattern = "school of sunscale",       minSkill = 205, optimalSkill = 300, label = "Sunscale School (Lvl 45+)" },
    { pattern = "salmon school",            minSkill = 205, optimalSkill = 300, label = "Salmon School (Lvl 45+)" },
    { pattern = "mightfish school",         minSkill = 205, optimalSkill = 300, label = "Mightfish School (Lvl 45+)" },
    { pattern = "yellowtail school",        minSkill = 205, optimalSkill = 300, label = "Spotted Yellowtail School (Lvl 45+)" },
    { pattern = "spotted yellowtail",       minSkill = 205, optimalSkill = 300, label = "Spotted Yellowtail School (Lvl 45+)" },
    { pattern = "winter squid",             minSkill = 205, optimalSkill = 300, label = "Winter Squid School (Lvl 45+)" },
    { pattern = "squid school",             minSkill = 205, optimalSkill = 300, label = "Squid School (Lvl 45+)" },
    { pattern = "summer bass",              minSkill = 205, optimalSkill = 300, label = "Summer Bass School (Lvl 45+)" },
    { pattern = "bass school",              minSkill = 130, optimalSkill = 225, label = "Bass School" },
    { pattern = "mithril head trout",       minSkill = 130, optimalSkill = 225, label = "Mithril Head Trout School (Lvl 30+)" },
    { pattern = "trout school",             minSkill = 130, optimalSkill = 225, label = "Trout School" },
    { pattern = "rockscale cod",            minSkill = 130, optimalSkill = 225, label = "Rockscale Cod School (Lvl 30+)" },
    { pattern = "cod school",               minSkill = 130, optimalSkill = 225, label = "Cod School" },
    { pattern = "snapper school",           minSkill = 55,  optimalSkill = 150, label = "Snapper School" },
    { pattern = "bluefish school",          minSkill = 205, optimalSkill = 300, label = "Bluefish School" },
    { pattern = "mudfish school",           minSkill = 205, optimalSkill = 300, label = "Mudfish School" },
    { pattern = "darter school",            minSkill = 205, optimalSkill = 300, label = "Darter School" },
    { pattern = "mixed school",             minSkill = 130, optimalSkill = 225, label = "Mixed Fish School" },
    { pattern = "Mixed Ocean School",       minSkill = 130, optimalSkill = 225, label = "Mixed Ocean School" },
    { pattern = "pure water",               minSkill = 330, optimalSkill = 425, label = "Pure Water" },
    { pattern = "flotsam",                  minSkill = 205, optimalSkill = 300, label = "Flotsam" },
    { pattern = "churning water",           minSkill = 205, optimalSkill = 300, label = "Churning Water" },
    { pattern = "strange pool",             minSkill = 330, optimalSkill = 425, label = "Strange Pool" },
    { pattern = "wreckage",                 minSkill = 130, optimalSkill = 225, label = "Floating Wreckage" },
    { pattern = "fish school",              minSkill = 1,   optimalSkill = 75,  label = "Fish School" },
    { pattern = "school of fish",           minSkill = 1,   optimalSkill = 75,  label = "Fish School" },
    { pattern = "school",                   minSkill = 1,   optimalSkill = 75,  label = "Fish School" },
    { pattern = "fish swarm",               minSkill = 55,  optimalSkill = 150, label = "Fish Swarm" },
    { pattern = "eel swarm",                minSkill = 205, optimalSkill = 300, label = "Eel Swarm" },
    { pattern = "fish pool",                minSkill = 1,   optimalSkill = 75,  label = "Fishing Pool" },
    { pattern = "fishing pool",             minSkill = 1,   optimalSkill = 75,  label = "Fishing Pool" },
    { pattern = "fishing hole",             minSkill = 1,   optimalSkill = 75,  label = "Fishing Hole" },
}

-- Zone & Subzone Open Water / River Fishing Skill Thresholds (Classic / WoW Forever 1.60.x)
FMA.ZoneSkillDatabase = {
    -- Starting & Capital Zones (Min 1 / Opt 20-75)
    ["Dun Morogh"]            = { minSkill = 1,   optimalSkill = 20 },
    ["Durotar"]               = { minSkill = 1,   optimalSkill = 20 },
    ["Elwynn Forest"]         = { minSkill = 1,   optimalSkill = 20 },
    ["Mulgore"]               = { minSkill = 1,   optimalSkill = 20 },
    ["Teldrassil"]            = { minSkill = 1,   optimalSkill = 20 },
    ["Tirisfal Glades"]       = { minSkill = 1,   optimalSkill = 20 },
    ["Crystal Lake"]          = { minSkill = 1,   optimalSkill = 20 },
    ["Stonebull Lake"]        = { minSkill = 1,   optimalSkill = 20 },
    ["Stormwind City"]        = { minSkill = 1,   optimalSkill = 75 },
    ["Orgrimmar"]             = { minSkill = 1,   optimalSkill = 75 },
    ["Ironforge"]             = { minSkill = 1,   optimalSkill = 75 },
    ["Thunder Bluff"]         = { minSkill = 1,   optimalSkill = 75 },
    ["Darnassus"]             = { minSkill = 1,   optimalSkill = 75 },
    ["Undercity"]             = { minSkill = 1,   optimalSkill = 75 },
    -- Tier 1 Zones & Rivers/Lakes (Min 1 / Opt 75)
    ["Darkshore"]             = { minSkill = 1,   optimalSkill = 75 },
    ["Loch Modan"]            = { minSkill = 1,   optimalSkill = 75 },
    ["The Loch"]              = { minSkill = 1,   optimalSkill = 75 },
    ["Silverpine Forest"]     = { minSkill = 1,   optimalSkill = 75 },
    ["The Barrens"]           = { minSkill = 1,   optimalSkill = 75 },
    ["Lushwater Oasis"]       = { minSkill = 1,   optimalSkill = 75 },
    ["The Forgotten Pools"]   = { minSkill = 1,   optimalSkill = 75 },
    ["Stagnant Oasis"]        = { minSkill = 1,   optimalSkill = 75 },
    ["Southfury River"]       = { minSkill = 1,   optimalSkill = 75 },
    ["Westfall"]              = { minSkill = 1,   optimalSkill = 75 },
    ["Blackwood Lake"]        = { minSkill = 1,   optimalSkill = 75 },
    ["Brightwater Lake"]      = { minSkill = 1,   optimalSkill = 75 },
    -- Tier 2 Zones & Rivers/Lakes (Min 55 / Opt 150)
    ["Ashenvale"]             = { minSkill = 55,  optimalSkill = 150 },
    ["Mystral Lake"]          = { minSkill = 55,  optimalSkill = 150 },
    ["Falfarren River"]       = { minSkill = 55,  optimalSkill = 150 },
    ["Duskwood"]              = { minSkill = 55,  optimalSkill = 150 },
    ["Hillsbrad Foothills"]   = { minSkill = 55,  optimalSkill = 150 },
    ["Lordamere Lake"]        = { minSkill = 55,  optimalSkill = 150 },
    ["Redridge Mountains"]    = { minSkill = 55,  optimalSkill = 150 },
    ["Lake Everstill"]        = { minSkill = 55,  optimalSkill = 150 },
    ["Stonetalon Mountains"]  = { minSkill = 55,  optimalSkill = 150 },
    ["Cragpool Lake"]         = { minSkill = 55,  optimalSkill = 150 },
    ["Wetlands"]              = { minSkill = 55,  optimalSkill = 150 },
    ["Wailing Caverns"]       = { minSkill = 1,   optimalSkill = 75 },
    ["Blackfathom Deeps"]     = { minSkill = 55,  optimalSkill = 150 },
    -- Tier 3 Zones & Rivers/Coves (Min 130 / Opt 225)
    ["Alterac Mountains"]     = { minSkill = 130, optimalSkill = 225 },
    ["Arathi Highlands"]      = { minSkill = 130, optimalSkill = 225 },
    ["Faldir's Cove"]         = { minSkill = 130, optimalSkill = 225 },
    ["Desolace"]              = { minSkill = 130, optimalSkill = 225 },
    ["Dustwallow Marsh"]      = { minSkill = 130, optimalSkill = 225 },
    ["Stranglethorn Vale"]    = { minSkill = 130, optimalSkill = 225 },
    ["Swamp of Sorrows"]      = { minSkill = 130, optimalSkill = 225 },
    ["Thousand Needles"]      = { minSkill = 130, optimalSkill = 225 },
    ["Scarlet Monastery"]     = { minSkill = 130, optimalSkill = 225 },
    -- Tier 4 Zones & Rivers/Lakes (Min 205 / Opt 300)
    ["Azshara"]               = { minSkill = 205, optimalSkill = 300 },
    ["Felwood"]               = { minSkill = 205, optimalSkill = 300 },
    ["Bloodvenom Falls"]      = { minSkill = 205, optimalSkill = 300 },
    ["Feralas"]               = { minSkill = 205, optimalSkill = 300 },
    ["Lower Wilds"]           = { minSkill = 205, optimalSkill = 300 },
    ["Moonglade"]             = { minSkill = 205, optimalSkill = 300 },
    ["Lake Elune'ara"]        = { minSkill = 205, optimalSkill = 300 },
    ["Tanaris"]               = { minSkill = 205, optimalSkill = 300 },
    ["Steamwheedle Port"]     = { minSkill = 205, optimalSkill = 300 },
    ["The Hinterlands"]       = { minSkill = 205, optimalSkill = 300 },
    ["Un'Goro Crater"]        = { minSkill = 205, optimalSkill = 300 },
    ["Western Plaguelands"]   = { minSkill = 205, optimalSkill = 300 },
    ["Darrowmere Lake"]       = { minSkill = 205, optimalSkill = 300 },
    ["Thondroril River"]      = { minSkill = 205, optimalSkill = 300 },
    ["Maraudon"]              = { minSkill = 205, optimalSkill = 300 },
    ["The Temple of Atal'Hakkar"] = { minSkill = 205, optimalSkill = 300 },
    -- Tier 5 High-End Zones & Rivers (Min 250-330 / Opt 350-425)
    ["Bay of Storms"]         = { minSkill = 330, optimalSkill = 425 },
    ["Scalebeard's Cave"]     = { minSkill = 330, optimalSkill = 425 },
    ["Jaguero Isle"]          = { minSkill = 205, optimalSkill = 300 },
    ["Verdantis River"]       = { minSkill = 250, optimalSkill = 350 },
    ["Lake Dumont"]           = { minSkill = 205, optimalSkill = 300 },
    ["Deadwind Pass"]         = { minSkill = 330, optimalSkill = 425 },
    ["Eastern Plaguelands"]   = { minSkill = 330, optimalSkill = 425 },
    ["Silithus"]              = { minSkill = 330, optimalSkill = 425 },
    ["Winterspring"]          = { minSkill = 330, optimalSkill = 425 },
    ["Lake Kel'Theril"]       = { minSkill = 330, optimalSkill = 425 },
    ["Frostfire Hot Springs"] = { minSkill = 330, optimalSkill = 425 },
    ["Zul'Gurub"]             = { minSkill = 330, optimalSkill = 425 },
    ["Stratholme"]            = { minSkill = 330, optimalSkill = 425 },
    ["Scholomance"]           = { minSkill = 330, optimalSkill = 425 },
}

----------------------------------------------------
-- SavedVariables Initialization
----------------------------------------------------
local DEFAULT_DB = {
    autoEngage = false,         -- User initiates Fishing Mode by default to lock camera view when ready
    autoLoot = true,            -- Auto-enable autoLootDefault while Fishing Mode is active
    soundBoost = true,          -- Boost splash SFX and lower music/ambience while Fishing Mode is active
    softTarget = true,          -- Auto-tune SoftTargetInteract CVars for no-aim Right-Click bobber reeling
    poolAlert = true,           -- Show Fishing Pool Proximity Alert popup when a pool is detected nearby
    poolTooltip = true,         -- Inject % Catch Success & Skill/Lure/Enchant breakdown into Pool mouseover tooltips
    focusOnBobber = true,       -- Slowly pan/zoom camera toward the bobber during a cast and reset on line retract
    revertGear = true,          -- Revert to previous Main-Hand / Off-Hand & armor on combat or stopping fishing
    equipFishingGear = true,    -- Automatically equip bag gear (Gloves, Hat, Boots) with Fishing Enchants/bonuses
    resumeAfterCombat = false,  -- Since we revert to combat gear on combat entry, wait for user after combat
    selectedLureID = nil,       -- User-chosen bait/lure itemID from the Bait Picker (nil = auto-pick best/recommended)
    minimapAngle = 2.45,        -- Radians around Minimap (ForeverAltManager style)
    debugMode = false,
    totalCatches = 0,
    savedGear = {
        mainHandID = nil,
        offHandID = nil,
        armorSlots = {},        -- [invSlot] = { itemID = number, itemLink = string }
    },
    hudPos = {
        point = "TOP",
        relativePoint = "TOP",
        x = 0,
        y = -95,
    },
}

function FMA:InitDB()
    if type(ForeverMotionAnglerDB) ~= "table" then
        ForeverMotionAnglerDB = {}
    end
    for k, v in pairs(DEFAULT_DB) do
        if ForeverMotionAnglerDB[k] == nil then
            if type(v) == "table" then
                ForeverMotionAnglerDB[k] = {}
                for subK, subV in pairs(v) do
                    ForeverMotionAnglerDB[k][subK] = subV
                end
            else
                ForeverMotionAnglerDB[k] = v
            end
        end
    end
    if type(ForeverMotionAnglerDB.savedGear) ~= "table" then
        ForeverMotionAnglerDB.savedGear = { mainHandID = nil, offHandID = nil, armorSlots = {} }
    end
    if type(ForeverMotionAnglerDB.savedGear.armorSlots) ~= "table" then
        ForeverMotionAnglerDB.savedGear.armorSlots = {}
    end
    self.db = ForeverMotionAnglerDB
end

----------------------------------------------------
-- Item, Bag, Tooltip Enchant Scanner & Lure Helpers
----------------------------------------------------
function FMA:GetItemNameSafe(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemNameByID then
        local ok, n = pcall(C_Item.GetItemNameByID, itemID)
        local safe = FMA.SafeString(ok and n or nil)
        if safe then return safe end
    end
    if GetItemInfo then
        local ok, n = pcall(GetItemInfo, itemID)
        local safe = FMA.SafeString(ok and n or nil)
        if safe then return safe end
    end
    return "Item #" .. tostring(itemID)
end

function FMA:GetItemIconSafe(itemID, fallbackIcon)
    if not itemID then return fallbackIcon end
    if C_Item and C_Item.GetItemIconByID then
        local ok, tex = pcall(C_Item.GetItemIconByID, itemID)
        if ok and tex then return tex end
    end
    if GetItemIcon then
        local ok, tex = pcall(GetItemIcon, itemID)
        if ok and tex then return tex end
    end
    return fallbackIcon or "Interface\\Icons\\INV_Misc_Orb_03"
end

function FMA:GetItemEquipLoc(itemID)
    itemID = FMA.SafeNumber(itemID)
    if not itemID then return nil end
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, equipLoc = pcall(C_Item.GetItemInfoInstant, itemID)
        local loc = FMA.SafeString(ok and equipLoc or nil)
        if loc then return loc end
    end
    if GetItemInfoInstant then
        local ok, _, _, _, equipLoc = pcall(GetItemInfoInstant, itemID)
        local loc = FMA.SafeString(ok and equipLoc or nil)
        if loc then return loc end
    end
    if GetItemInfo then
        local ok, _, _, _, _, _, _, _, equipLoc = pcall(GetItemInfo, itemID)
        local loc = FMA.SafeString(ok and equipLoc or nil)
        if loc then return loc end
    end
    return nil
end

function FMA:IsItemIDFishingPole(itemID)
    itemID = FMA.SafeNumber(itemID)
    if not itemID then return false end
    if self.KnownFishingPoles[itemID] ~= nil then
        return true
    end
    local weaponClassID = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
    local fishingPoleSubclassID = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Fishingpole) or 20
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, classID, subclassID = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok and classID == weaponClassID and subclassID == fishingPoleSubclassID then
            return true
        end
    elseif GetItemInfoInstant then
        local ok, _, _, _, _, _, classID, subclassID = pcall(GetItemInfoInstant, itemID)
        if ok and classID == weaponClassID and subclassID == fishingPoleSubclassID then
            return true
        end
    end
    return false
end

local function GetBagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then
        local ok, slots = pcall(C_Container.GetContainerNumSlots, bag)
        return (ok and FMA.SafeNumber(slots)) or 0
    elseif GetContainerNumSlots then
        local ok, slots = pcall(GetContainerNumSlots, bag)
        return (ok and FMA.SafeNumber(slots)) or 0
    end
    return 0
end

local function GetBagItemID(bag, slot)
    if C_Container and C_Container.GetContainerItemID then
        local ok, id = pcall(C_Container.GetContainerItemID, bag, slot)
        return ok and FMA.SafeNumber(id) or nil
    elseif GetContainerItemID then
        local ok, id = pcall(GetContainerItemID, bag, slot)
        return ok and FMA.SafeNumber(id) or nil
    end
    return nil
end

local function GetBagItemLink(bag, slot)
    if C_Container and C_Container.GetContainerItemLink then
        local ok, link = pcall(C_Container.GetContainerItemLink, bag, slot)
        return ok and FMA.SafeString(link) or nil
    elseif GetContainerItemLink then
        local ok, link = pcall(GetContainerItemLink, bag, slot)
        return ok and FMA.SafeString(link) or nil
    end
    return nil
end

local function GetBagSlotStackCount(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
        if ok and type(info) == "table" and FMA.SafeNumber(info.stackCount) then
            return FMA.SafeNumber(info.stackCount)
        end
    elseif GetContainerItemInfo then
        local ok, _, count = pcall(GetContainerItemInfo, bag, slot)
        if ok and FMA.SafeNumber(count) then
            return FMA.SafeNumber(count)
        end
    end
    return 1
end

function FMA:GetItemCountInBags(itemID)
    itemID = FMA.SafeNumber(itemID)
    if not itemID then return 0 end
    local total = 0
    for bag = 0, 4 do
        local numSlots = GetBagSlots(bag)
        for slot = 1, numSlots do
            if GetBagItemID(bag, slot) == itemID then
                total = total + GetBagSlotStackCount(bag, slot)
            end
        end
    end
    return total
end

----------------------------------------------------
-- Fishing Enchant & Gear Bonus Scanner (ItemLink + Tooltip Parser)
----------------------------------------------------
-- Parses tooltip lines for intrinsic equip bonuses, permanent enchants, AND temporary lures (e.g. "Nightcrawlers (+50 Fishing)")
local function ParseFishingBonusFromTooltip(isPole)
    local numLines = (scanTooltip.NumLines and scanTooltip:NumLines()) or 0
    local equipBonus = 0
    local enchantBonus = 0
    local tempLureBonus = 0

    for i = 2, math.min(numLines, 20) do
        local leftFS = _G["FMACacheScanTooltipTextLeft" .. i]
        if leftFS and leftFS.GetText then
            local ok, rawText = pcall(leftFS.GetText, leftFS)
            local line = FMA.SafeString(ok and rawText or nil)
            if line then
                local clean = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
                local lower = clean:lower()

                if not lower:find("requires fishing", 1, true) then
                    -- 1. Temporary Lure line on an equipped Fishing Pole (usually has duration in parentheses, e.g. "(9 min)" or "(45 sec)")
                    if isPole and (lower:find("%(%d+ min%)") or lower:find("%(%d+ sec%)")) then
                        local lureVal = lower:match("%+(%d+)")
                        if lureVal then
                            tempLureBonus = math.max(tempLureBonus, tonumber(lureVal) or 0)
                        end
                    else
                        -- 2. Intrinsic Equip bonus line: e.g. "Equip: Increased Fishing +20." or "Fishing skill increased by 5"
                        local eqVal = lower:match("increased fishing %+?(%d+)")
                            or lower:match("fishing skill increased by (%d+)")
                            or lower:match("increases fishing by (%d+)")
                        if eqVal then
                            equipBonus = math.max(equipBonus, tonumber(eqVal) or 0)
                        else
                            -- 3. Permanent Enchant line: e.g. "Fishing +2", "Fishing +5", "+5 Fishing"
                            local enchVal = lower:match("^%+?(%d+) fishing$")
                                or lower:match("^fishing %+?(%d+)$")
                                or lower:match("fishing %+(%d+)")
                                or lower:match("%+(%d+) fishing skill")
                            if enchVal then
                                enchantBonus = math.max(enchantBonus, tonumber(enchVal) or 0)
                            end
                        end
                    end
                end
            end
        end
    end

    return equipBonus + enchantBonus, enchantBonus, tempLureBonus
end

function FMA:GetItemLinkEnchantFishingBonus(itemLink)
    itemLink = FMA.SafeString(itemLink)
    if not itemLink then return 0 end
    local enchantID = tonumber(itemLink:match("item:%d+:(%d+)"))
    if enchantID and self.KnownFishingEnchantIDs[enchantID] then
        return self.KnownFishingEnchantIDs[enchantID]
    end
    return 0
end

function FMA:ScanBagSlotFishingBonus(bag, slot, itemID, itemLink)
    itemID = itemID or GetBagItemID(bag, slot)
    if not itemID then return 0, 0 end
    itemLink = itemLink or GetBagItemLink(bag, slot)

    local isPole = self:IsItemIDFishingPole(itemID)
    local linkEnchantBonus = self:GetItemLinkEnchantFishingBonus(itemLink)
    local knownArmor = self.KnownFishingArmorItems[itemID]
    local knownPoleBase = self.KnownFishingPoles[itemID] or 0

    local tooltipTotal, tooltipEnchant = 0, 0
    if scanTooltip and scanTooltip.SetBagItem then
        scanTooltip:ClearLines()
        local ok = pcall(scanTooltip.SetBagItem, scanTooltip, bag, slot)
        if ok then
            tooltipTotal, tooltipEnchant = ParseFishingBonusFromTooltip(isPole)
        end
    end

    local bestEnchant = math.max(linkEnchantBonus, tooltipEnchant)
    if isPole then
        local totalPole = math.max(knownPoleBase + bestEnchant, tooltipTotal)
        return totalPole, bestEnchant
    else
        local baseArmor = (knownArmor and knownArmor.bonus) or 0
        local totalArmor = math.max(baseArmor + bestEnchant, tooltipTotal)
        return totalArmor, bestEnchant
    end
end

function FMA:ScanEquippedSlotFishingBonus(invSlot)
    local itemID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", invSlot))
    if not itemID then return 0, 0, nil, nil, 0 end
    local itemLink = FMA.SafeString(GetInventoryItemLink and GetInventoryItemLink("player", invSlot))

    local isPole = self:IsItemIDFishingPole(itemID)
    local linkEnchantBonus = self:GetItemLinkEnchantFishingBonus(itemLink)
    local knownArmor = self.KnownFishingArmorItems[itemID]
    local knownPoleBase = self.KnownFishingPoles[itemID] or 0

    local tooltipTotal, tooltipEnchant, tempLureBonus = 0, 0, 0
    if scanTooltip and scanTooltip.SetInventoryItem then
        scanTooltip:ClearLines()
        local ok = pcall(scanTooltip.SetInventoryItem, scanTooltip, "player", invSlot)
        if ok then
            tooltipTotal, tooltipEnchant, tempLureBonus = ParseFishingBonusFromTooltip(isPole)
        end
    end

    local bestEnchant = math.max(linkEnchantBonus, tooltipEnchant)
    local totalBonus
    if isPole then
        totalBonus = math.max(knownPoleBase + bestEnchant, tooltipTotal)
    else
        local baseArmor = (knownArmor and knownArmor.bonus) or 0
        totalBonus = math.max(baseArmor + bestEnchant, tooltipTotal)
    end
    return totalBonus, bestEnchant, itemID, itemLink, tempLureBonus
end

-- Scans all bags (0..4) for armor/accessories (Gloves, Hat, Boots, etc.) that have Fishing enchants or bonuses!
function FMA:FindFishingEnchantedGearInBags()
    local bestBySlot = {}
    local totalUpgradeBonus = 0

    for bag = 0, 4 do
        local numSlots = GetBagSlots(bag)
        for slot = 1, numSlots do
            local itemID = GetBagItemID(bag, slot)
            if itemID and not self:IsItemIDFishingPole(itemID) then
                local equipLoc = self:GetItemEquipLoc(itemID)
                local invSlot = (equipLoc and self.EquipLocToInvSlot[equipLoc])
                    or (self.KnownFishingArmorItems[itemID] and self.KnownFishingArmorItems[itemID].slot)

                if invSlot then
                    local itemLink = GetBagItemLink(bag, slot)
                    local bonus, enchantBonus = self:ScanBagSlotFishingBonus(bag, slot, itemID, itemLink)
                    if bonus and bonus > 0 then
                        local prev = bestBySlot[invSlot]
                        if not prev or bonus > prev.bonus then
                            bestBySlot[invSlot] = {
                                invSlot = invSlot,
                                slotLabel = self.SlotLabels[invSlot] or ("Slot " .. invSlot),
                                bag = bag,
                                slot = slot,
                                itemID = itemID,
                                itemLink = itemLink,
                                name = self:GetItemNameSafe(itemID),
                                bonus = bonus,
                                enchantBonus = enchantBonus,
                            }
                        end
                    end
                end
            end
        end
    end

    local upgradesList = {}
    local activeEquippedBonus = 0
    local activeEquippedItems = {}

    for invSlot, slotLabel in pairs(self.SlotLabels) do
        local eqBonus, eqEnchant, eqID, eqLink = self:ScanEquippedSlotFishingBonus(invSlot)
        local bagItem = bestBySlot[invSlot]

        if eqBonus and eqBonus > 0 and eqID then
            table.insert(activeEquippedItems, {
                invSlot = invSlot,
                slotLabel = slotLabel,
                itemID = eqID,
                itemLink = eqLink,
                name = self:GetItemNameSafe(eqID),
                bonus = eqBonus,
                enchantBonus = eqEnchant,
            })
        end

        if bagItem and bagItem.bonus > (eqBonus or 0) then
            bagItem.upgradeGain = bagItem.bonus - (eqBonus or 0)
            totalUpgradeBonus = totalUpgradeBonus + bagItem.upgradeGain
            table.insert(upgradesList, bagItem)
            activeEquippedBonus = activeEquippedBonus + (eqBonus or 0)
        elseif eqBonus and eqBonus > 0 then
            activeEquippedBonus = activeEquippedBonus + eqBonus
        end
    end

    table.sort(upgradesList, function(a, b) return (a.invSlot or 0) < (b.invSlot or 0) end)
    table.sort(activeEquippedItems, function(a, b) return (a.invSlot or 0) < (b.invSlot or 0) end)
    return upgradesList, totalUpgradeBonus, activeEquippedBonus, bestBySlot, activeEquippedItems
end

function FMA:FindBestFishingPoleInBags()
    local bestPole = nil
    for bag = 0, 4 do
        local numSlots = GetBagSlots(bag)
        for slot = 1, numSlots do
            local id = GetBagItemID(bag, slot)
            if id and self:IsItemIDFishingPole(id) then
                local link = GetBagItemLink(bag, slot)
                local totalBonus, enchantBonus = self:ScanBagSlotFishingBonus(bag, slot, id, link)
                if not bestPole or totalBonus > bestPole.bonus then
                    bestPole = {
                        bag = bag,
                        slot = slot,
                        itemID = id,
                        itemLink = link,
                        bonus = totalBonus,
                        enchantBonus = enchantBonus,
                        name = self:GetItemNameSafe(id),
                    }
                end
            end
        end
    end
    return bestPole
end

function FMA:GetSpellNameByID(spellID)
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, spellID)
        name = FMA.SafeString(ok and name or nil)
        if name then return name end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
        if ok and type(info) == "table" then
            local name = FMA.SafeString(info.name)
            if name then return name end
        end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, spellID)
        name = FMA.SafeString(ok and name or nil)
        if name then return name end
    end
    return nil
end

function FMA:GetFishingSpellInfo()
    local resolvedName = nil
    local isLearned = false

    for _, spellID in ipairs(self.FishingSpellIDs) do
        local name = self:GetSpellNameByID(spellID)
        if name and not resolvedName then
            resolvedName = name
        end
        if IsSpellKnown and IsSpellKnown(spellID) then
            isLearned = true
            resolvedName = name or resolvedName
            break
        elseif IsPlayerSpell and IsPlayerSpell(spellID) then
            isLearned = true
            resolvedName = name or resolvedName
            break
        end
    end

    resolvedName = resolvedName or "Fishing"

    if not isLearned then
        if C_Spell and C_Spell.DoesSpellExist then
            local ok, exists = pcall(C_Spell.DoesSpellExist, resolvedName)
            if ok and exists then isLearned = true end
        end
        if not isLearned and GetSpellInfo then
            local ok, name = pcall(GetSpellInfo, resolvedName)
            if ok and FMA.SafeString(name) then isLearned = true end
        end
    end

    return resolvedName, isLearned
end

function FMA:IsFishingPoleEquipped()
    local mainHandSlot = INVSLOT_MAINHAND or 16
    local offHandSlot = INVSLOT_OFFHAND or 17
    local mhID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", mainHandSlot))
    local ohID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", offHandSlot))

    if not mhID then
        self.State.hasPoleEquipped = false
        self.State.poleItemID = nil
        self.State.poleName = nil
        self.State.poleBonus = 0
        return false, nil
    end

    local isPole = self:IsItemIDFishingPole(mhID)
    if not isPole then
        self.State.lastKnownMainHandID = mhID
        self.State.lastKnownOffHandID = ohID
        if self.db and self.db.savedGear then
            self.db.savedGear.mainHandID = mhID
            self.db.savedGear.offHandID = ohID
        end
    end

    self.State.hasPoleEquipped = isPole
    self.State.poleItemID = isPole and mhID or nil
    self.State.poleName = isPole and self:GetItemNameSafe(mhID) or nil
    if isPole then
        local totalPoleBonus = self:ScanEquippedSlotFishingBonus(mainHandSlot)
        self.State.poleBonus = totalPoleBonus or (self.KnownFishingPoles[mhID] or 0)
    else
        self.State.poleBonus = 0
    end
    return isPole, mhID
end

function FMA:GetActiveLureInfo()
    if not GetWeaponEnchantInfo then
        return false, 0, 0
    end
    local ok, hasMainHandEnchant, mainHandExpiration = pcall(GetWeaponEnchantInfo)
    if not ok or not hasMainHandEnchant then
        return false, 0, 0
    end
    local expMs = FMA.SafeNumber(mainHandExpiration) or 0
    local remainingSec = math.max(0, math.floor(expMs / 1000))
    if remainingSec <= 0 then
        return false, 0, 0
    end

    -- Determine the active lure bonus (from tooltip scan, skill modifier diff, or last selected lure)
    local mainHandSlot = INVSLOT_MAINHAND or 16
    local _, _, _, _, tooltipLureBonus = self:ScanEquippedSlotFishingBonus(mainHandSlot)
    local activeBonus = (tooltipLureBonus and tooltipLureBonus > 0 and tooltipLureBonus)
        or self.State.lastAppliedLureBonus

    if not activeBonus or activeBonus <= 0 then
        local selectedLure = self:GetSelectedOrBestLureInBags()
        activeBonus = (selectedLure and selectedLure.bonus) or 50
    end

    return true, remainingSec, activeBonus
end

----------------------------------------------------
-- Active Fishing Food / Drink Buff Scanner & Bag Food Scanner (WoW Forever 1.60.x)
----------------------------------------------------
local function ParseFishingBuffBonusFromText(text)
    local clean = FMA.SafeString(text)
    if not clean then return 0 end
    local ok, lower = pcall(function()
        return clean:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):lower()
    end)
    if not ok or not lower or not lower:find("fishing", 1, true) then
        return 0
    end
    if lower:find("requires fishing", 1, true) or lower:find("teaches you", 1, true) then
        return 0
    end

    local val = lower:match("fishing skill increased by (%d+)")
        or lower:match("fishing skill by (%d+)")
        or lower:match("increases fishing by (%d+)")
        or lower:match("increased fishing %+?(%d+)")
        or lower:match("fishing increased by (%d+)")
        or lower:match("fishing by (%d+)")
        or lower:match("%+(%d+) fishing")
        or lower:match("fishing %+(%d+)")
    return val and tonumber(val) or 0
end

function FMA:ScanActiveFishingBuffs()
    local totalBuffBonus = 0
    local activeBuffs = {}
    local now = GetTime and GetTime() or 0

    for i = 1, 40 do
        local buffName, buffIcon, expTime = nil, nil, nil
        if C_UnitAuras and C_UnitAuras.GetBuffDataByIndex then
            local ok, data = pcall(C_UnitAuras.GetBuffDataByIndex, "player", i)
            if ok and type(data) == "table" then
                buffName = FMA.SafeString(data.name)
                buffIcon = data.icon
                expTime = FMA.SafeNumber(data.expirationTime)
            end
        elseif UnitBuff then
            local ok, n, ic, _, _, _, et = pcall(UnitBuff, "player", i)
            if ok then
                buffName = FMA.SafeString(n)
                buffIcon = ic
                expTime = FMA.SafeNumber(et)
            end
        end

        if scanTooltip and scanTooltip.SetUnitBuff then
            scanTooltip:ClearLines()
            local ok = pcall(scanTooltip.SetUnitBuff, scanTooltip, "player", i)
            local numLines = ok and ((scanTooltip.NumLines and scanTooltip:NumLines()) or 0) or 0
            if numLines <= 0 and not buffName then
                break
            end

            local buffBonus = 0
            for lineIdx = 1, math.min(numLines, 6) do
                local leftFS = _G["FMACacheScanTooltipTextLeft" .. lineIdx]
                if leftFS and leftFS.GetText then
                    local okL, rawText = pcall(leftFS.GetText, leftFS)
                    local lineText = FMA.SafeString(okL and rawText or nil)
                    if lineText then
                        if lineIdx == 1 and not buffName then
                            buffName = lineText
                        end
                        local parsed = ParseFishingBuffBonusFromText(lineText)
                        if parsed > buffBonus then
                            buffBonus = parsed
                        end
                    end
                end
            end

            if buffBonus > 0 then
                totalBuffBonus = totalBuffBonus + buffBonus
                local remSec = (expTime and expTime > now) and math.floor(expTime - now) or 0
                table.insert(activeBuffs, {
                    name = buffName or "Food / Drink Buff",
                    icon = buffIcon or "Interface\\Icons\\INV_Misc_Food_64",
                    bonus = buffBonus,
                    remainingSec = remSec,
                })
            end
        elseif not buffName then
            break
        end
    end

    return totalBuffBonus, activeBuffs
end

function FMA:FindFishingFoodInBags()
    local knownLureIDs = {}
    for _, lure in ipairs(self.FishingLures) do
        knownLureIDs[lure.itemID] = true
    end

    local foodsByID = {}
    local foodList = {}

    for bag = 0, 4 do
        local numSlots = GetBagSlots(bag)
        for slot = 1, numSlots do
            local itemID = GetBagItemID(bag, slot)
            if itemID and not knownLureIDs[itemID] and not self:IsItemIDFishingPole(itemID) then
                local equipLoc = self:GetItemEquipLoc(itemID)
                -- Only inspect non-equippable consumables
                if not equipLoc or equipLoc == "" or equipLoc == "INVTYPE_NON_EQUIP" or equipLoc == "INVTYPE_NON_EQUIP_IGNORE" then
                    if not foodsByID[itemID] and scanTooltip and scanTooltip.SetBagItem then
                        scanTooltip:ClearLines()
                        local ok = pcall(scanTooltip.SetBagItem, scanTooltip, bag, slot)
                        local numLines = ok and ((scanTooltip.NumLines and scanTooltip:NumLines()) or 0) or 0
                        local foodBonus = 0
                        local isWeaponLure = false

                        for lineIdx = 2, math.min(numLines, 10) do
                            local leftFS = _G["FMACacheScanTooltipTextLeft" .. lineIdx]
                            if leftFS and leftFS.GetText then
                                local okL, rawText = pcall(leftFS.GetText, leftFS)
                                local lineText = FMA.SafeString(okL and rawText or nil)
                                if lineText then
                                    local lower = lineText:lower()
                                    if lower:find("fishing pole", 1, true) or lower:find("fishingbauble", 1, true) then
                                        isWeaponLure = true
                                    end
                                    local parsed = ParseFishingBuffBonusFromText(lineText)
                                    if parsed > foodBonus then
                                        foodBonus = parsed
                                    end
                                end
                            end
                        end

                        if foodBonus > 0 and not isWeaponLure then
                            local count = self:GetItemCountInBags(itemID)
                            local entry = {
                                itemID = itemID,
                                bonus = foodBonus,
                                name = self:GetItemNameSafe(itemID),
                                icon = self:GetItemIconSafe(itemID, "Interface\\Icons\\INV_Misc_Food_64"),
                                count = count,
                                isFood = true,
                            }
                            foodsByID[itemID] = entry
                            table.insert(foodList, entry)
                        end
                    end
                end
            end
        end
    end

    table.sort(foodList, function(a, b) return (a.bonus or 0) > (b.bonus or 0) end)
    return foodList
end

----------------------------------------------------
-- Multi-Bait / Lure Scanner & Selector
----------------------------------------------------
function FMA:FindAllLuresInBags()
    local available = {}
    for _, lure in ipairs(self.FishingLures) do
        local count = self:GetItemCountInBags(lure.itemID)
        if count and count > 0 then
            table.insert(available, {
                itemID = lure.itemID,
                bonus = lure.bonus,
                durationMin = lure.durationMin or 10,
                name = self:GetItemNameSafe(lure.itemID) or lure.name,
                icon = self:GetItemIconSafe(lure.itemID, lure.icon),
                count = count,
            })
        end
    end
    return available
end

function FMA:GetSelectedOrBestLureInBags()
    local allLures = self:FindAllLuresInBags()
    if #allLures == 0 then
        return nil, allLures
    end

    local preferredID = self.db and self.db.selectedLureID
    if preferredID then
        for _, lure in ipairs(allLures) do
            if lure.itemID == preferredID then
                return lure, allLures
            end
        end
    end

    return allLures[1], allLures
end

function FMA:FindBestLureInBags()
    local chosen = self:GetSelectedOrBestLureInBags()
    return chosen
end

function FMA:SetSelectedLure(itemID)
    if self.db then
        self.db.selectedLureID = itemID
    end
    for _, lure in ipairs(self.FishingLures) do
        if lure.itemID == itemID then
            self.State.lastAppliedLureBonus = lure.bonus
            self.State.lastAppliedLureName = self:GetItemNameSafe(itemID) or lure.name
            break
        end
    end
    if self.Secure and self.Secure.UpdateLureButton then
        self.Secure:UpdateLureButton()
    end
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA:FindOpenableCatchInBags()
    for _, itemID in ipairs(self.OpenableCatchItems) do
        local count = self:GetItemCountInBags(itemID)
        if count and count > 0 then
            return {
                itemID = itemID,
                name = self:GetItemNameSafe(itemID),
                count = count,
            }
        end
    end
    return nil
end

----------------------------------------------------
-- Player Fishing Skill, Catch % Calculator & Pool Tooltip Decorator
----------------------------------------------------
-- Computes the exact % chance to successfully catch a fish without getaways for a given effective skill
function FMA:CalculateCatchChancePercent(effectiveSkill, minSkill, optimalSkill)
    effectiveSkill = tonumber(effectiveSkill) or 0
    minSkill = tonumber(minSkill) or 1
    optimalSkill = tonumber(optimalSkill) or (minSkill + 95)

    if effectiveSkill < minSkill then
        return 0
    end
    if effectiveSkill >= optimalSkill then
        return 100
    end

    local span = math.max(1, optimalSkill - minSkill)
    -- At effectiveSkill == minSkill, base catch rate in Classic/Forever is ~10%, scaling up to 100% at optimalSkill
    local pct = 10 + ((effectiveSkill - minSkill) / span) * 90
    return math.min(99, math.max(5, math.floor(pct + 0.5)))
end

function FMA:GetPlayerFishingSkill()
    local fishingSpellName, isLearned = self:GetFishingSpellInfo()
    local baseSkill = 0
    local apiBonusSkill = 0
    local maxSkill = 0

    if GetNumSkillLines and GetSkillLineInfo then
        local ok, numLines = pcall(GetNumSkillLines)
        numLines = (ok and FMA.SafeNumber(numLines)) or 0
        for i = 1, numLines do
            local ok2, skillName, isHeader, _, skillRank, numTempPoints, skillModifier, skillMaxRank = pcall(GetSkillLineInfo, i)
            local sName = FMA.SafeString(ok2 and skillName or nil)
            if ok2 and not isHeader and sName and (sName == fishingSpellName or sName:lower() == "fishing") then
                baseSkill = FMA.SafeNumber(skillRank) or 0
                apiBonusSkill = (FMA.SafeNumber(skillModifier) or 0) + (FMA.SafeNumber(numTempPoints) or 0)
                maxSkill = FMA.SafeNumber(skillMaxRank) or 300
                isLearned = true
                break
            end
        end
    end

    if baseSkill == 0 and GetProfessions and GetProfessionInfo then
        local ok, _, _, _, fishingIdx = pcall(GetProfessions)
        if ok and fishingIdx then
            local ok2, _, _, rank, maxRank, _, _, _, mod = pcall(GetProfessionInfo, fishingIdx)
            if ok2 then
                baseSkill = FMA.SafeNumber(rank) or 0
                apiBonusSkill = FMA.SafeNumber(mod) or 0
                maxSkill = FMA.SafeNumber(maxRank) or 300
                isLearned = true
            end
        end
    end

    if baseSkill == 0 and isLearned then
        if IsSpellKnown then
            if IsSpellKnown(18248) then baseSkill = 225; maxSkill = 300
            elseif IsSpellKnown(7732) then baseSkill = 150; maxSkill = 225
            elseif IsSpellKnown(7731) then baseSkill = 75; maxSkill = 150
            elseif IsSpellKnown(7620) then baseSkill = 1; maxSkill = 75 end
        end
    end

    -- Calculate itemized currently equipped bonuses (Rod + Equipped Enchanted Armor + Active Lure + Active Food/Drink Buffs)
    local _, _, activeEqArmorBonus, _, activeEquippedArmorItems = self:FindFishingEnchantedGearInBags()
    local equippedRodBonus = self.State.hasPoleEquipped and (self.State.poleBonus or 0) or 0
    local hasLure, lureRemSec, activeLureBonus = self:GetActiveLureInfo()
    local activeLureVal = (self.State.hasPoleEquipped and hasLure) and (activeLureBonus or 0) or 0
    local scannedBuffBonus, activeFoodBuffs = self:ScanActiveFishingBuffs()

    local itemizedWithoutBuff = equippedRodBonus + (activeEqArmorBonus or 0) + activeLureVal
    local itemizedTotal = itemizedWithoutBuff + (scannedBuffBonus or 0)
    local bonusSkill = math.max(apiBonusSkill, itemizedTotal)

    local buffBonus = math.max(scannedBuffBonus or 0, bonusSkill - itemizedWithoutBuff)
    if hasLure and activeLureVal == 0 and buffBonus > (scannedBuffBonus or 0) then
        activeLureVal = buffBonus - (scannedBuffBonus or 0)
        buffBonus = scannedBuffBonus or 0
    end

    local effectiveSkill = baseSkill + bonusSkill
    return baseSkill, bonusSkill, effectiveSkill, maxSkill, isLearned, {
        rodBonus = equippedRodBonus,
        rodName = self.State.poleName,
        armorBonus = activeEqArmorBonus or 0,
        armorItems = activeEquippedArmorItems or {},
        hasLure = hasLure,
        lureRemainingSec = lureRemSec or 0,
        lureBonus = activeLureVal,
        lureName = self.State.lastAppliedLureName or "Active Lure",
        buffBonus = buffBonus,
        foodBuffs = activeFoodBuffs or {},
    }
end

function FMA:GetCurrentLocationInfo()
    local zone = FMA.SafeString(GetRealZoneText and GetRealZoneText()) or FMA.SafeString(GetZoneText and GetZoneText()) or "Unknown Zone"
    local subZone = FMA.SafeString(GetSubZoneText and GetSubZoneText())
    if subZone == "" or subZone == zone then
        subZone = nil
    end

    local locationDisplay = subZone and string.format("%s (%s)", zone, subZone) or zone
    local checkText = ((subZone or "") .. " " .. zone):lower()

    local waterType = "Open Water"
    if checkText:find("river", 1, true) or checkText:find("stream", 1, true) or checkText:find("falls", 1, true) or checkText:find("canal", 1, true) then
        waterType = "River"
    elseif checkText:find("lake", 1, true) or checkText:find("loch", 1, true) or checkText:find("pond", 1, true) or checkText:find("oasis", 1, true) or checkText:find("pool", 1, true) or checkText:find("springs", 1, true) then
        waterType = "Lake / Inland"
    elseif checkText:find("coast", 1, true) or checkText:find("shore", 1, true) or checkText:find("bay", 1, true) or checkText:find("cove", 1, true) or checkText:find("beach", 1, true) or checkText:find("port", 1, true) or checkText:find("harbor", 1, true) or checkText:find("dock", 1, true) or checkText:find("isle", 1, true) or checkText:find("strand", 1, true) then
        waterType = "Coastal Water"
    else
        waterType = "Open Water / River"
    end

    return zone, subZone, locationDisplay, waterType
end

function FMA:GetZoneFishingRequirements(poolName)
    local zone, subZone, locationDisplay, waterType = self:GetCurrentLocationInfo()

    local zoneReq = (subZone and self.ZoneSkillDatabase[subZone]) or (zone and self.ZoneSkillDatabase[zone])
    local poolReq = nil

    if poolName and poolName ~= "" then
        local lower = poolName:lower()
        for _, entry in ipairs(self.PoolSkillDatabase) do
            if lower:find(entry.pattern, 1, true) then
                poolReq = entry
                break
            end
        end
    end

    local minSkill = 1
    local optimalSkill = 75
    local contextName = poolName or locationDisplay

    if poolReq and zoneReq then
        minSkill = math.max(poolReq.minSkill, zoneReq.minSkill)
        optimalSkill = math.max(poolReq.optimalSkill, zoneReq.optimalSkill)
    elseif poolReq then
        minSkill = poolReq.minSkill
        optimalSkill = poolReq.optimalSkill
    elseif zoneReq then
        minSkill = zoneReq.minSkill
        optimalSkill = zoneReq.optimalSkill
    end

    return minSkill, optimalSkill, contextName, locationDisplay, waterType
end

-- Evaluates whether the player can fish the given pool (or current zone), including exact % catch chance!
function FMA:EvaluatePoolFishability(poolName)
    local baseSkill, currentBonus, currentEffective, _, isLearned, activeBreakdown = self:GetPlayerFishingSkill()
    local minSkill, optimalSkill, contextName, locationDisplay, waterType = self:GetZoneFishingRequirements(poolName)

    local bagPole = not self.State.hasPoleEquipped and self:FindBestFishingPoleInBags() or nil
    local poleBonus = self.State.hasPoleEquipped and (self.State.poleBonus or 0) or ((bagPole and bagPole.bonus) or 0)

    local bagGearUpgrades, bagGearGain, equippedGearBonus = self:FindFishingEnchantedGearInBags()
    local totalArmorBonus = (equippedGearBonus or 0) + ((self.db and self.db.equipFishingGear ~= false) and (bagGearGain or 0) or 0)
    local totalGearBonus = poleBonus + totalArmorBonus

    local hasLure, lureRemSec, activeLureBonus = self:GetActiveLureInfo()
    local currentCatchPct = isLearned and self:CalculateCatchChancePercent(currentEffective, minSkill, optimalSkill) or 0

    local skillWithPole
    if self.State.hasPoleEquipped then
        skillWithPole = currentEffective + ((self.db and self.db.equipFishingGear ~= false) and (bagGearGain or 0) or 0)
    else
        skillWithPole = baseSkill + totalGearBonus + (activeBreakdown.buffBonus or 0)
    end
    local readyCatchPct = isLearned and self:CalculateCatchChancePercent(skillWithPole, minSkill, optimalSkill) or 0

    local allLures = self:FindAllLuresInBags()
    local selectedLure = self:GetSelectedOrBestLureInBags()
    local bestBaitBonus = (allLures[1] and allLures[1].bonus) or 0

    local recommendedBaitForMin = nil
    local recommendedBaitForOpt = nil
    for i = #allLures, 1, -1 do
        local lure = allLures[i]
        if not recommendedBaitForMin and (baseSkill + totalGearBonus + lure.bonus) >= minSkill then
            recommendedBaitForMin = lure
        end
        if not recommendedBaitForOpt and (baseSkill + totalGearBonus + lure.bonus) >= optimalSkill then
            recommendedBaitForOpt = lure
        end
    end

    local status, colorHex, summaryText, detailText
    if not isLearned then
        status = "UNLEARNED"
        colorHex = "ff5555"
        summaryText = "|cffff55550% Catch — Fishing Skill Not Learned|r"
        detailText = "Visit a Fishing Trainer to learn Apprentice Fishing first."
    elseif skillWithPole >= optimalSkill then
        status = "OPTIMAL"
        colorHex = "00ff88"
        summaryText = string.format("|cff00ff88100%% Catch — Skill %d / Req %d (Opt %d)|r", skillWithPole, minSkill, optimalSkill)
        detailText = "Your current skill + applied effects meet the 100% no-getaway threshold."
    elseif skillWithPole >= minSkill then
        status = "FISHABLE"
        colorHex = "ffd100"
        if not hasLure and recommendedBaitForOpt then
            summaryText = string.format("|cffffd100%d%% Catch — Skill %d / Req %d (Apply +%d Bait -> 100%%)|r", readyCatchPct, skillWithPole, minSkill, recommendedBaitForOpt.bonus)
        elseif not hasLure and selectedLure then
            local boosted = baseSkill + totalGearBonus + selectedLure.bonus + (activeBreakdown.buffBonus or 0)
            local boostedPct = self:CalculateCatchChancePercent(boosted, minSkill, optimalSkill)
            summaryText = string.format("|cffffd100%d%% Catch — Skill %d / Req %d (+%d Bait -> %d%%)|r", readyCatchPct, skillWithPole, minSkill, selectedLure.bonus, boostedPct)
        else
            summaryText = string.format("|cffffd100%d%% Catch — Skill %d / Req %d (100%% at %d)|r", readyCatchPct, skillWithPole, minSkill, optimalSkill)
        end
        detailText = string.format("Meets minimum skill (%d) to cast (%d%% catch rate). Reaching %d gives 100%% catch.", minSkill, readyCatchPct, optimalSkill)
    elseif recommendedBaitForMin then
        status = "NEEDS_BAIT"
        colorHex = "ff9933"
        local boosted = baseSkill + totalGearBonus + recommendedBaitForMin.bonus + (activeBreakdown.buffBonus or 0)
        local boostedPct = self:CalculateCatchChancePercent(boosted, minSkill, optimalSkill)
        summaryText = string.format("|cffff99330%% Now (Needs Bait) — Use %s (+%d) -> %d%% Catch (Skill %d)|r", recommendedBaitForMin.name, recommendedBaitForMin.bonus, boostedPct, boosted)
        detailText = string.format("Your base + gear skill (%d) is below %d, but applying %s (+%d) gives a %d%% catch chance!", skillWithPole, minSkill, recommendedBaitForMin.name, recommendedBaitForMin.bonus, boostedPct)
    else
        status = "TOO_LOW"
        colorHex = "ff4444"
        local maxPossible = baseSkill + totalGearBonus + bestBaitBonus + (activeBreakdown.buffBonus or 0)
        if bestBaitBonus > 0 then
            summaryText = string.format("|cffff44440%% Catch (Skill Too Low) — Skill %d (Max %d w/ Bait) / Req %d|r", skillWithPole, maxPossible, minSkill)
        else
            summaryText = string.format("|cffff44440%% Catch (Skill Too Low) — Skill %d / Req %d|r", skillWithPole, minSkill)
        end
        detailText = string.format("Requires at least %d Fishing skill to cast here.", minSkill)
    end

    return {
        status = status,
        colorHex = colorHex,
        summaryText = summaryText,
        detailText = detailText,
        contextName = contextName,
        locationDisplay = locationDisplay,
        waterType = waterType,
        baseSkill = baseSkill,
        currentBonus = currentBonus,
        currentEffective = currentEffective,
        currentCatchPct = currentCatchPct,
        readyCatchPct = readyCatchPct,
        activeBreakdown = activeBreakdown,
        bagPole = bagPole,
        poleBonus = poleBonus,
        armorBonus = totalArmorBonus,
        totalGearBonus = totalGearBonus,
        bagGearUpgrades = bagGearUpgrades,
        skillWithPole = skillWithPole,
        minSkill = minSkill,
        optimalSkill = optimalSkill,
        recommendedBait = recommendedBaitForMin or recommendedBaitForOpt or selectedLure,
        selectedLure = selectedLure,
        allLures = allLures,
    }
end

-- Appends % Catch Success and itemized Fishing Skill + Lures + Enchants breakdown directly into GameTooltip
-- when the player hovers over a Fishing Pool / School in the 3D world or on the Minimap!
function FMA:DecoratePoolGameTooltip(poolName)
    if not self.db or self.db.poolTooltip == false then return end
    if not GameTooltip or not GameTooltip:IsShown() then return end

    -- Avoid adding lines twice to the exact same tooltip display
    local numLines = (GameTooltip.NumLines and GameTooltip:NumLines()) or 0
    for i = 1, numLines do
        local leftFS = _G["GameTooltipTextLeft" .. i]
        if leftFS and leftFS.GetText then
            local ok, t = pcall(leftFS.GetText, leftFS)
            local s = FMA.SafeString(ok and t or nil)
            if s and s:find("Catch Chance", 1, true) then
                return
            end
        end
    end

    local eval = self:EvaluatePoolFishability(poolName)
    local b = eval.activeBreakdown or {}

    local function FormatPctColor(pct)
        if pct >= 100 then
            return string.format("|cff00ff88%d%% (No Getaways)|r", pct)
        elseif pct >= 65 then
            return string.format("|cffaaff44%d%%|r", pct)
        elseif pct > 0 then
            return string.format("|cffffd100%d%%|r", pct)
        else
            return string.format("|cffff44440%% (Need %d Skill)|r", eval.minSkill)
        end
    end

    local function TipIcon(texPath, size)
        size = size or 13
        return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t ", tostring(texPath or "Interface\\Icons\\Trade_Fishing"), size, size)
    end

    GameTooltip:AddLine(" ")
    GameTooltip:AddDoubleLine(
        TipIcon("Interface\\Icons\\INV_Fishingpole_02", 14) .. "|cff00ccffForever Motion Angler|r",
        string.format("|cff88ccffPool Req: %d (100%% at %d)|r", eval.minSkill, eval.optimalSkill)
    )

    -- 1. Current Catch Chance (Right Now with Currently Equipped Gear + Active Lure/Buffs)
    if self.State.hasPoleEquipped then
        GameTooltip:AddDoubleLine(
            TipIcon("Interface\\Icons\\INV_Misc_Fish_02", 13) .. "Catch Chance (Current):",
            FormatPctColor(eval.currentCatchPct),
            0.85, 0.92, 1.0, 1, 1, 1
        )
    else
        GameTooltip:AddDoubleLine(
            TipIcon("Interface\\Icons\\INV_Misc_Fish_02", 13) .. "Catch Chance (No Rod):",
            "|cffff66660% (Equip Fishing Pole)|r",
            0.85, 0.92, 1.0, 1, 1, 1
        )
        if eval.bagPole then
            GameTooltip:AddDoubleLine(
                TipIcon("Interface\\Icons\\INV_Fishingpole_02", 13) .. "With Bag Rod & Gear:",
                string.format("%s |cffaaaaaa(Skill %d)|r", FormatPctColor(eval.readyCatchPct), eval.skillWithPole),
                0.75, 0.95, 0.85, 1, 1, 1
            )
        end
    end

    -- 2. Active Fishing Skill & Applied Effects Breakdown (Base + Rod + Enchants/Gear + Lure + Buffs)
    GameTooltip:AddDoubleLine(
        TipIcon("Interface\\Icons\\Trade_Fishing", 13) .. "Current Fishing Skill:",
        string.format("|cffffffff%d|r |cffaaaaaa(%d Base + %d Bonus)|r", eval.currentEffective, eval.baseSkill, eval.currentBonus),
        0.75, 0.85, 0.95, 1, 1, 1
    )

    if self.State.hasPoleEquipped then
        local rodTex = self:GetItemIconSafe(self.State.poleItemID, "Interface\\Icons\\INV_Fishingpole_02")
        GameTooltip:AddDoubleLine(
            "  " .. TipIcon(rodTex, 13) .. "Fishing Pole:",
            string.format("|cff55ff88%s (+%d)|r", tostring(b.rodName or "Fishing Pole"), b.rodBonus or 0),
            0.7, 0.8, 0.9, 1, 1, 1
        )
    elseif eval.bagPole then
        local rodTex = self:GetItemIconSafe(eval.bagPole.itemID, "Interface\\Icons\\INV_Fishingpole_02")
        GameTooltip:AddDoubleLine(
            "  " .. TipIcon(rodTex, 13) .. "Rod in Bag:",
            string.format("|cffffd100%s (+%d)|r", tostring(eval.bagPole.name), eval.bagPole.bonus or 0),
            0.7, 0.8, 0.9, 1, 1, 1
        )
    end

    if b.armorItems and #b.armorItems > 0 then
        for _, item in ipairs(b.armorItems) do
            local gTex = self:GetItemIconSafe(item.itemID, "Interface\\Icons\\INV_Gauntlets_05")
            GameTooltip:AddDoubleLine(
                string.format("  %s%s Enchant/Gear:", TipIcon(gTex, 13), item.slotLabel),
                string.format("|cff55ff88%s (+%d)|r", item.name, item.bonus),
                0.7, 0.8, 0.9, 1, 1, 1
            )
        end
    end

    if eval.bagGearUpgrades and #eval.bagGearUpgrades > 0 then
        for _, item in ipairs(eval.bagGearUpgrades) do
            local gTex = self:GetItemIconSafe(item.itemID, "Interface\\Icons\\INV_Gauntlets_05")
            GameTooltip:AddDoubleLine(
                string.format("  %s%s in Bag:", TipIcon(gTex, 13), item.slotLabel),
                string.format("|cffffd100%s (+%d)|r", item.name, item.bonus),
                0.7, 0.8, 0.9, 1, 1, 1
            )
        end
    end

    if b.hasLure then
        local remMin = math.floor((b.lureRemainingSec or 0) / 60)
        local remSec = (b.lureRemainingSec or 0) % 60
        GameTooltip:AddDoubleLine(
            "  " .. TipIcon("Interface\\Icons\\INV_Misc_Hook_01", 13) .. "Applied Lure:",
            string.format("|cff00ffcc+%d Fishing (%dm %02ds)|r", b.lureBonus or 0, remMin, remSec),
            0.7, 0.8, 0.9, 1, 1, 1
        )
    elseif eval.recommendedBait then
        local projectedWithBait = eval.baseSkill + eval.totalGearBonus + eval.recommendedBait.bonus + (b.buffBonus or 0)
        local projectedPct = self:CalculateCatchChancePercent(projectedWithBait, eval.minSkill, eval.optimalSkill)
        GameTooltip:AddDoubleLine(
            string.format("  %sWith %s (+%d):", TipIcon(eval.recommendedBait.icon, 13), eval.recommendedBait.name, eval.recommendedBait.bonus),
            string.format("%s |cffaaaaaa(Skill %d)|r", FormatPctColor(projectedPct), projectedWithBait),
            0.7, 0.8, 0.9, 1, 1, 1
        )
    else
        GameTooltip:AddDoubleLine(
            "  " .. TipIcon("Interface\\Icons\\INV_Misc_Hook_01", 13) .. "Applied Lure:",
            "|cff999999None Active|r",
            0.7, 0.8, 0.9, 1, 1, 1
        )
    end

    if b.foodBuffs and #b.foodBuffs > 0 then
        for _, fb in ipairs(b.foodBuffs) do
            local timeStr = (fb.remainingSec and fb.remainingSec > 0)
                and string.format(" (%dm %02ds)", math.floor(fb.remainingSec / 60), fb.remainingSec % 60)
                or ""
            GameTooltip:AddDoubleLine(
                string.format("  %s%s (Food/Buff):", TipIcon(fb.icon, 13), tostring(fb.name)),
                string.format("|cff55ff88+%d Fishing%s|r", fb.bonus or 0, timeStr),
                0.7, 0.8, 0.9, 1, 1, 1
            )
        end
    elseif (b.buffBonus or 0) > 0 then
        GameTooltip:AddDoubleLine(
            "  " .. TipIcon("Interface\\Icons\\INV_Misc_Food_64", 13) .. "Active Food / Buffs:",
            string.format("|cff55ff88+%d Fishing|r", b.buffBonus),
            0.7, 0.8, 0.9, 1, 1, 1
        )
    else
        local bagFoods = self:FindFishingFoodInBags()
        if bagFoods and #bagFoods > 0 then
            local bestFood = bagFoods[1]
            GameTooltip:AddDoubleLine(
                string.format("  %sFood in Bag (%s):", TipIcon(bestFood.icon, 13), bestFood.name),
                string.format("|cffffd100+%d Fishing (x%d)|r", bestFood.bonus, bestFood.count),
                0.7, 0.8, 0.9, 1, 1, 1
            )
        end
    end

    GameTooltip:Show()
end

----------------------------------------------------
-- Gear Snapshot & Auto-Revert (Weapons + Fishing-Enchanted Armor Slots)
----------------------------------------------------
function FMA:SnapshotCurrentWeapons()
    local mainHandSlot = INVSLOT_MAINHAND or 16
    local offHandSlot = INVSLOT_OFFHAND or 17
    local mhID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", mainHandSlot))
    local ohID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", offHandSlot))

    if mhID and not self:IsItemIDFishingPole(mhID) then
        self.State.lastKnownMainHandID = mhID
        self.State.lastKnownOffHandID = ohID
        if self.db then
            self.db.savedGear = self.db.savedGear or { armorSlots = {} }
            self.db.savedGear.mainHandID = mhID
            self.db.savedGear.offHandID = ohID
        end
        self:DebugPrint("Snapshotted combat gear: MH=" .. tostring(mhID) .. ", OH=" .. tostring(ohID))
        if self.Secure and self.Secure.UpdateRestoreGearButton then
            self.Secure:UpdateRestoreGearButton()
        end
        return true
    end
    return false
end

function FMA:GetSavedCombatWeapons()
    local mhID = (self.db and self.db.savedGear and self.db.savedGear.mainHandID) or self.State.lastKnownMainHandID
    local ohID = (self.db and self.db.savedGear and self.db.savedGear.offHandID) or self.State.lastKnownOffHandID
    if mhID and self:IsItemIDFishingPole(mhID) then
        mhID = nil
    end
    return mhID, ohID
end

function FMA:GetSavedCombatArmorSlots()
    if self.db and self.db.savedGear and type(self.db.savedGear.armorSlots) == "table" then
        return self.db.savedGear.armorSlots
    end
    return {}
end

local function EquipBagSlotToInvSlot(bag, slot, targetInvSlot)
    local pickupContainer = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem
    if pickupContainer and EquipCursorItem and ClearCursor then
        ClearCursor()
        local ok = pcall(pickupContainer, bag, slot)
        if ok and CursorHasItem and CursorHasItem() then
            local eqOk = pcall(EquipCursorItem, targetInvSlot)
            ClearCursor()
            if eqOk then return true end
        end
    end
    return false
end

local function EquipItemFromBagsToSlot(targetItemID, targetInvSlot, targetItemLink)
    if not targetItemID then return false end
    if targetItemLink then
        for bag = 0, 4 do
            local numSlots = GetBagSlots(bag)
            for slot = 1, numSlots do
                if GetBagItemID(bag, slot) == targetItemID and GetBagItemLink(bag, slot) == targetItemLink then
                    if EquipBagSlotToInvSlot(bag, slot, targetInvSlot) then
                        return true
                    end
                end
            end
        end
    end
    for bag = 0, 4 do
        local numSlots = GetBagSlots(bag)
        for slot = 1, numSlots do
            if GetBagItemID(bag, slot) == targetItemID then
                if EquipBagSlotToInvSlot(bag, slot, targetInvSlot) then
                    return true
                end
            end
        end
    end
    local equipFn = (C_Item and C_Item.EquipItemByName) or EquipItemByName
    if equipFn then
        local ok = pcall(equipFn, "item:" .. tostring(targetItemID), targetInvSlot)
        if not ok then
            ok = pcall(equipFn, targetItemID, targetInvSlot)
        end
        return ok
    end
    return false
end

function FMA:EquipFishingEnchantedArmor()
    if not self.db or self.db.equipFishingGear == false then
        return {}
    end
    if InCombatLockdown and InCombatLockdown() then
        return {}
    end

    local upgrades = self:FindFishingEnchantedGearInBags()
    if #upgrades == 0 then
        return {}
    end

    self.db.savedGear = self.db.savedGear or {}
    self.db.savedGear.armorSlots = self.db.savedGear.armorSlots or {}

    local equippedNames = {}
    for _, item in ipairs(upgrades) do
        local invSlot = item.invSlot
        local currentID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", invSlot))
        local currentLink = FMA.SafeString(GetInventoryItemLink and GetInventoryItemLink("player", invSlot))

        if currentID and not self.db.savedGear.armorSlots[invSlot] then
            self.db.savedGear.armorSlots[invSlot] = {
                itemID = currentID,
                itemLink = currentLink,
                name = self:GetItemNameSafe(currentID),
                slotLabel = item.slotLabel,
            }
        end

        if EquipBagSlotToInvSlot(item.bag, item.slot, invSlot) or EquipItemFromBagsToSlot(item.itemID, invSlot, item.itemLink) then
            table.insert(equippedNames, string.format("%s (+%d %s)", item.name, item.bonus, item.slotLabel))
        end
    end

    if self.Secure and self.Secure.UpdateRestoreGearButton then
        self.Secure:UpdateRestoreGearButton()
    end

    return equippedNames
end

function FMA:EquipPoleAndStartFishing(chosenLureID)
    if InCombatLockdown and InCombatLockdown() then
        self:Print("Cannot equip Fishing Gear while in combat.")
        return false
    end

    if chosenLureID then
        self:SetSelectedLure(chosenLureID)
    end

    local equippedArmorList = self:EquipFishingEnchantedArmor()

    if self.State.hasPoleEquipped then
        if #equippedArmorList > 0 then
            self:Print("Equipped fishing-enchanted gear: |cff55ff88" .. table.concat(equippedArmorList, ", ") .. "|r.")
        end
        self:StartFishingMode(false)
        return true
    end

    local bestPole = self:FindBestFishingPoleInBags()
    if not bestPole then
        self:Print("No Fishing Pole found in your bags!")
        return false
    end

    self:SnapshotCurrentWeapons()

    self.State.autoStartOnPoleEquip = true
    self.State.isUserEngaged = true

    local mainHandSlot = INVSLOT_MAINHAND or 16
    if bestPole.bag and bestPole.slot then
        if not EquipBagSlotToInvSlot(bestPole.bag, bestPole.slot, mainHandSlot) then
            EquipItemFromBagsToSlot(bestPole.itemID, mainHandSlot, bestPole.itemLink)
        end
    else
        EquipItemFromBagsToSlot(bestPole.itemID, mainHandSlot, bestPole.itemLink)
    end

    if #equippedArmorList > 0 then
        self:Print(string.format("Equipping |cff00ff96%s (+%d)|r + |cff55ff88%s|r and starting Fishing Mode...", bestPole.name, bestPole.bonus or 0, table.concat(equippedArmorList, ", ")))
    else
        self:Print(string.format("Equipping |cff00ff96%s (+%d)|r and starting Fishing Mode...", bestPole.name, bestPole.bonus or 0))
    end
    return true
end

function FMA:RestorePreviousGear(silent)
    if not self.db or not self.db.revertGear then
        return false
    end

    local mhID, ohID = self:GetSavedCombatWeapons()
    local savedArmor = self:GetSavedCombatArmorSlots()
    local hasSavedArmor = next(savedArmor) ~= nil

    if not self.State.hasPoleEquipped and not hasSavedArmor then
        self.State.pendingGearRestore = false
        return false
    end

    if not mhID and not ohID and not hasSavedArmor then
        return false
    end

    local inCombat = InCombatLockdown and InCombatLockdown()
    local mainHandSlot = INVSLOT_MAINHAND or 16
    local offHandSlot = INVSLOT_OFFHAND or 17

    local swappedAny = false
    if self.State.hasPoleEquipped then
        if mhID and self:GetItemCountInBags(mhID) > 0 then
            if EquipItemFromBagsToSlot(mhID, mainHandSlot) then
                swappedAny = true
            end
        end
        if ohID and self:GetItemCountInBags(ohID) > 0 then
            if EquipItemFromBagsToSlot(ohID, offHandSlot) then
                swappedAny = true
            end
        end
    end

    local restoredArmorCount = 0
    if hasSavedArmor then
        if inCombat then
            self.State.pendingGearRestore = true
        else
            for invSlot, data in pairs(savedArmor) do
                if data and data.itemID then
                    local currID = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", invSlot))
                    local currLink = FMA.SafeString(GetInventoryItemLink and GetInventoryItemLink("player", invSlot))
                    if currID ~= data.itemID or (data.itemLink and currLink ~= data.itemLink) then
                        if EquipItemFromBagsToSlot(data.itemID, invSlot, data.itemLink) then
                            swappedAny = true
                            restoredArmorCount = restoredArmorCount + 1
                        end
                    end
                    savedArmor[invSlot] = nil
                end
            end
        end
    end

    local currentMH = FMA.SafeNumber(GetInventoryItemID and GetInventoryItemID("player", mainHandSlot))
    if currentMH and self:IsItemIDFishingPole(currentMH) and inCombat then
        self.State.pendingGearRestore = true
        if not silent then
            self:Print("|cffff9900Combat started!|r Click the HUD button to swap weapons now, or gear will auto-restore when combat ends.")
        end
        return false
    end

    if not inCombat then
        self.State.pendingGearRestore = false
    end

    if swappedAny and not silent then
        local mhName = mhID and self:GetItemNameSafe(mhID) or nil
        local ohName = ohID and self:GetItemNameSafe(ohID) or nil
        local armorSuffix = (restoredArmorCount > 0) and string.format(" (+%d armor slot%s)", restoredArmorCount, restoredArmorCount == 1 and "" or "s") or ""
        if mhName and ohName then
            self:Print(string.format("Restored combat gear: |cffffd100%s|r + |cffffd100%s|r%s.", mhName, ohName, armorSuffix))
        elseif mhName then
            self:Print(string.format("Restored combat gear: |cffffd100%s|r%s.", mhName, armorSuffix))
        elseif restoredArmorCount > 0 then
            self:Print(string.format("Restored %d combat armor slot%s.", restoredArmorCount, restoredArmorCount == 1 and "" or "s"))
        end
    end
    return swappedAny
end

----------------------------------------------------
-- Movement & Camera Zoom Helpers
----------------------------------------------------
function FMA:GetSafeCameraZoom()
    if not GetCameraZoom then return nil end
    local ok, zoom = pcall(GetCameraZoom)
    return ok and FMA.SafeNumber(zoom) or nil
end

-- Tracks player movement so walking to a new fishing spot re-arms the Pool Proximity Alert
-- and clears any previous pool name from the old spot.
function FMA:CheckPlayerMovementState(elapsed)
    local moved = false
    if GetUnitSpeed then
        local ok, speed = pcall(GetUnitSpeed, "player")
        if ok and (FMA.SafeNumber(speed) or 0) > 0.05 then
            moved = true
        end
    end
    if moved then
        self.State.continuousMoveTime = (self.State.continuousMoveTime or 0) + (tonumber(elapsed) or 0.10)
        if self.State.continuousMoveTime >= 0.80 then
            self.State.playerMovedSinceLastAlert = true
            if not self.State.isChannelingFishing and self.State.detectedPoolName ~= nil then
                self.State.detectedPoolName = nil
                if self.HUD and self.HUD.Refresh then
                    self.HUD:Refresh()
                end
            end
        end
        return true
    else
        self.State.continuousMoveTime = 0
        return false
    end
end

----------------------------------------------------
-- "Focus on Bobber" Smooth Camera Pan & Instant Retract Reset
----------------------------------------------------
function FMA:StartBobberCameraFocus()
    if not self.db or self.db.focusOnBobber == false then
        self.State.isBobberFocusActive = false
        return
    end
    if not CameraZoomIn or not CameraZoomOut then
        return
    end

    local now = GetTime and GetTime() or 0
    local currentZoom = self:GetSafeCameraZoom()
    if not currentZoom then return end

    -- Preserve original pre-cast zoom if the player recasts rapidly before the previous cast finished restoring
    local wasPanningOrRestoring = self.State.isBobberFocusActive or (now < (self.State.bobberFocusRestoreUntil or 0))
    if not wasPanningOrRestoring or not self.State.preCastCameraZoom then
        self.State.preCastCameraZoom = currentZoom
        self.State.bobberFocusZoomedAmount = 0
    else
        -- Snap back to the baseline preCastCameraZoom right as the new cast starts so every cast pans freshly
        local diff = (self.State.preCastCameraZoom or currentZoom) - currentZoom
        if diff > 0.05 then
            pcall(CameraZoomOut, diff)
        end
        self.State.bobberFocusZoomedAmount = 0
    end

    if (self.State.preCastCameraZoom or 0) <= 4.2 then
        self.State.isBobberFocusActive = false
        return
    end

    self.State.isBobberFocusActive = true
    self.State.bobberFocusPendingStep = 0
    self.State.bobberFocusRestoreUntil = 0
end

function FMA:ResetBobberCameraFocus()
    local wasActive = self.State.isBobberFocusActive
    local targetZoom = self.State.preCastCameraZoom
    local zoomedAmount = self.State.bobberFocusZoomedAmount or 0

    self.State.isBobberFocusActive = false
    self.State.bobberFocusPendingStep = 0
    self.State.bobberFocusZoomedAmount = 0

    if not wasActive and not targetZoom and zoomedAmount <= 0 then
        return
    end

    if CameraZoomOut then
        local currentZoom = self:GetSafeCameraZoom()
        local restoreDelta = 0
        if targetZoom and currentZoom and targetZoom > currentZoom then
            restoreDelta = math.max(targetZoom - currentZoom, zoomedAmount)
        elseif zoomedAmount > 0 then
            restoreDelta = zoomedAmount
        end

        if restoreDelta > 0.02 then
            pcall(CameraZoomOut, restoreDelta)
            local now = GetTime and GetTime() or 0
            self.State.bobberFocusRestoreUntil = now + 0.35
        else
            self.State.preCastCameraZoom = nil
            self.State.bobberFocusRestoreUntil = 0
        end
    else
        self.State.preCastCameraZoom = nil
        self.State.bobberFocusRestoreUntil = 0
    end
end

function FMA:UpdateBobberCameraFocus(elapsed)
    local now = GetTime and GetTime() or 0

    -- 1. Post-retract convergence check: ensure WoW's camera spring settles back to the exact pre-cast distance
    if not self.State.isBobberFocusActive and (self.State.bobberFocusRestoreUntil or 0) > 0 then
        if now >= self.State.bobberFocusRestoreUntil then
            local currentZoom = self:GetSafeCameraZoom()
            local targetZoom = self.State.preCastCameraZoom
            if CameraZoomOut and currentZoom and targetZoom and (targetZoom - currentZoom) > 0.08 then
                pcall(CameraZoomOut, targetZoom - currentZoom)
            end
            self.State.bobberFocusRestoreUntil = 0
            self.State.preCastCameraZoom = nil
        end
        return
    end

    if not self.State.isBobberFocusActive then
        return
    end

    if not self.State.isChannelingFishing or not self.db or self.db.focusOnBobber == false then
        self:ResetBobberCameraFocus()
        return
    end

    -- Pause auto-panning if the player holds Shift + Mouse Drag to manually adjust camera
    if IsShiftKeyDown and IsShiftKeyDown() and IsMouseButtonDown and (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton")) then
        return
    end

    local startZoom = self.State.preCastCameraZoom
    if not startZoom or startZoom <= 4.2 then
        return
    end

    local startT = self.State.channelStartTime or now
    local endT = self.State.channelEndTime or (startT + 20)
    local castElapsed = now - startT

    -- Wait 0.45s for the rod swing & bobber splash landing before starting the slow glide toward the bobber
    local panDelay = 0.45
    if castElapsed <= panDelay then
        return
    end

    local panDuration = math.max(4.0, (endT - startT) - panDelay)
    local panProgress = math.min(1.0, math.max(0.0, (castElapsed - panDelay) / panDuration))

    -- Pan inward up to 48% of starting distance (capped at 7.0 yards, never closer than 4.2 yards)
    local minSafeZoom = 4.2
    local maxPanDistance = math.min(7.0, math.max(0, math.min(startZoom - minSafeZoom, startZoom * 0.48)))
    -- Smooth gentle ease curve over the duration of the cast
    local desiredZoomIn = maxPanDistance * (1.0 - math.pow(1.0 - panProgress, 1.35))

    local alreadyZoomed = self.State.bobberFocusZoomedAmount or 0
    local deltaNeeded = desiredZoomIn - alreadyZoomed
    if deltaNeeded <= 0 then
        return
    end

    self.State.bobberFocusPendingStep = (self.State.bobberFocusPendingStep or 0) + deltaNeeded
    -- Issue small 0.05 yd increments so WoW's internal camera interpolator produces a silky continuous glide
    local step = self.State.bobberFocusPendingStep
    if step >= 0.05 and CameraZoomIn then
        local currentZoom = self:GetSafeCameraZoom() or (startZoom - alreadyZoomed)
        if (currentZoom - step) >= minSafeZoom then
            pcall(CameraZoomIn, step)
            self.State.bobberFocusZoomedAmount = alreadyZoomed + step
            self.State.bobberFocusPendingStep = 0
        end
    end
end

eventFrame:SetScript("OnUpdate", function(self, elapsed)
    if FMA.State.isBobberFocusActive or (FMA.State.bobberFocusRestoreUntil or 0) > 0 then
        FMA:UpdateBobberCameraFocus(elapsed)
    end
end)

function FMA:RecordWorldPoolSighting(poolName)
    self.State.detectedPoolName = poolName or self.State.detectedPoolName
end

----------------------------------------------------
-- Fishing Pool Mouseover Tooltip Inspection & Proximity Alert
----------------------------------------------------
-- Strictly checks whether a unit token (e.g. "mouseover" or "softinteract") refers to a Creature/NPC/Player/Corpse.
-- Fishing Pools and Fishing Bobbers are 3D GameObjects, NEVER Creatures/Units!
-- CRITICAL for Interface 16001: Always check UnitExists(unitToken) FIRST. Functions like UnitHealthMax()
-- return secret values (secret 0) even when the unit token does NOT exist!
function FMA:IsUnitTokenCreature(unitToken)
    if not unitToken or not UnitExists then return false end
    local okEx, exists = pcall(UnitExists, unitToken)
    if not okEx or not exists or FMA.IsSecret(exists) then
        return false
    end

    if UnitGUID then
        local ok, guid = pcall(UnitGUID, unitToken)
        if ok and guid ~= nil then
            if FMA.IsSecret(guid) then
                return true
            end
            local sGuid = FMA.SafeString(guid)
            if sGuid then
                if sGuid:find("^GameObject%-") then
                    return false
                end
                if sGuid:find("^Creature%-") or sGuid:find("^Player%-") or sGuid:find("^Pet%-") or sGuid:find("^Vehicle%-") then
                    return true
                end
            end
        end
    end
    if UnitCreatureType then
        local ok, cType = pcall(UnitCreatureType, unitToken)
        if ok and (FMA.IsSecret(cType) or FMA.SafeString(cType) ~= nil) then
            return true
        end
    end
    if UnitIsDead then
        local ok, isDead = pcall(UnitIsDead, unitToken)
        if ok and (not FMA.IsSecret(isDead)) and isDead == true then
            return true
        end
    end
    if UnitCanAttack then
        local ok, canAtk = pcall(UnitCanAttack, "player", unitToken)
        if ok and (not FMA.IsSecret(canAtk)) and canAtk == true then
            return true
        end
    end
    return true
end

-- List of mob/NPC/corpse/item keywords that can share words with fish species (e.g. "Sunscale Screecher",
-- "Deviate Creeper", "Bloodsail Raider", "Silithid Swarm") and must NEVER be classified as a Fishing Pool.
local NON_POOL_MOB_OR_ITEM_KEYWORDS = {
    "screecher", "lashtail", "scytheclaw", "raptor", "ravager", "creeper", "stalker",
    "slayer", "lasher", "dreadfang", "viper", "venomwing", "shambler", "crocolisk",
    "coiler", "faerie", "stinglash", "guardian", "warrior", "myrmidon", "oracle",
    "murloc", "naga", "tideress", "siren", "sorceress", "raider", "mage", "deckhand",
    "swashbuckler", "buccaneer", "pirate", "warlock", "necromancy", "corpse",
    "skinnable", "level ", "bobber", "bloated", "recipe", "trunk", "chest", "crate",
    "silithid", "locust", "carrion", "plague", "beetle", "scarab", "wasp", "spider",
    "rat ", "bats", "bat ", "young ", "elder ", "giant ", "enraged ", "corrupted ",
}

local VALID_POOL_STRUCTURE_NOUNS = {
    "school", "wreckage", "floating debris", "oil spill", "flotsam",
    "elemental water", "churning water", "pure water", "fish pool",
    "fishing pool", "fishing hole", "strange pool",
}

local function MatchSingleFishingPoolLine(self, rawLine)
    local ok, stripped = pcall(function()
        -- Strip color codes (including |cn...:), inline texture tags (|T...|t), and inline atlas tags (|A...|a) used by Minimap pins
        local s = rawLine:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]+:", ""):gsub("|r", "")
        s = s:gsub("|T.-|t", ""):gsub("|A.-|a", "")
        return s:match("^%s*(.-)%s*$")
    end)
    if not ok or not stripped or stripped == "" then return nil end

    -- Real Fishing Pool names are short titles (never long tooltip description sentences or lines with colons/commas)
    if #stripped > 48 or stripped:find(",", 1, true) or stripped:find(":", 1, true) or stripped:find("%(", 1, true) then
        return nil
    end

    local lower = stripped:lower()
    -- Do not match the player's own Fishing Bobber, UI titles, or any known mob/NPC/corpse/item keywords
    if lower:find("proximity alert", 1, true) or lower:find("forever motion", 1, true) then
        return nil
    end
    for _, badWord in ipairs(NON_POOL_MOB_OR_ITEM_KEYWORDS) do
        if lower:find(badWord, 1, true) then
            return nil
        end
    end

    -- Require an explicit fishing pool / school / water structure noun in the title
    local hasPoolNoun = false
    for _, noun in ipairs(VALID_POOL_STRUCTURE_NOUNS) do
        if lower:find(noun, 1, true) then
            hasPoolNoun = true
            break
        end
    end
    -- "Swarm" is only valid when paired with an aquatic species (e.g. "Stonescale Eel Swarm"), never insect swarms
    if not hasPoolNoun and lower:find("swarm", 1, true) then
        if lower:find("eel", 1, true) or lower:find("fish", 1, true) or lower:find("stonescale", 1, true) or lower:find("mudfish", 1, true) or lower:find("salmon", 1, true) then
            hasPoolNoun = true
        end
    end
    if not hasPoolNoun then
        return nil
    end

    for _, entry in ipairs(self.PoolSkillDatabase) do
        if lower:find(entry.pattern:lower(), 1, true) then
            return stripped
        end
    end
    return stripped
end

function FMA:MatchesFishingPoolText(text)
    local clean = FMA.SafeString(text)
    if not clean then return nil end

    -- Minimap tooltips can pack multiple overlapping pin labels into a single FontString separated by newlines (\n)
    if clean:find("\n", 1, true) then
        for subLine in clean:gmatch("[^\r\n]+") do
            local matched = MatchSingleFishingPoolLine(self, subLine)
            if matched then
                return matched
            end
        end
        return nil
    end

    return MatchSingleFishingPoolLine(self, clean)
end

local function IsValidWorldOrMinimapTooltipOwner(owner)
    if not owner then return true end
    if owner == UIParent or owner == WorldFrame or owner == Minimap or owner == MinimapCluster then
        return true
    end
    -- Reject any tooltip owned by our own HUD / Alert / BaitMenu / MinimapButton frames
    local curr = owner
    for _ = 1, 6 do
        if not curr then break end
        if curr == Minimap or curr == MinimapCluster then
            return true
        end
        if curr.GetName then
            local ok, name = pcall(curr.GetName, curr)
            local sName = FMA.SafeString(ok and name or nil)
            if sName then
                if sName:find("^FMA_") or sName:find("^ForeverMotionAngler") then
                    return false
                end
            end
        end
        curr = curr.GetParent and curr:GetParent() or nil
    end
    return true
end

local function IsMinimapTooltipOwner(owner)
    local curr = owner
    for _ = 1, 5 do
        if not curr then break end
        if curr == Minimap or curr == MinimapCluster then
            return true
        end
        if curr.GetName then
            local ok, name = pcall(curr.GetName, curr)
            local sName = FMA.SafeString(ok and name or nil)
            if sName and sName:lower():find("minimap", 1, true) then
                return true
            end
        end
        curr = curr.GetParent and curr:GetParent() or nil
    end
    return false
end

function FMA:IsPoolTooltipAlreadyDecorated()
    if not GameTooltip or not GameTooltip:IsShown() then return false end
    local numLines = (GameTooltip.NumLines and GameTooltip:NumLines()) or 0
    for i = 1, numLines do
        local leftFS = _G["GameTooltipTextLeft" .. i]
        if leftFS and leftFS.GetText then
            local ok, t = pcall(leftFS.GetText, leftFS)
            local s = FMA.SafeString(ok and t or nil)
            if s and (s:find("Forever Motion Angler", 1, true) or s:find("Catch Chance", 1, true)) then
                return true
            end
        end
    end
    return false
end

-- Checks if GameTooltip is currently displaying a Unit, NPC, Mob Corpse, Item, Spell, or non-Fishing node
function FMA:IsTooltipShowingNonFishingEntity(numLines, isMinimap)
    if not GameTooltip then return true end

    -- 1. Check GetUnit (ignore empty string "", but catch actual unit strings or secret values in Interface 16001)
    if GameTooltip.GetUnit then
        local ok, uName, uToken = pcall(GameTooltip.GetUnit, GameTooltip)
        if ok then
            if FMA.IsSecret(uName) or FMA.IsSecret(uToken) then
                return true
            end
            if FMA.SafeString(uName) or FMA.SafeString(uToken) then
                return true
            end
        end
    end

    -- 2. For 3D world tooltips, check if a live or dead unit exists under the mouseover token
    if not isMinimap and self:IsUnitTokenCreature("mouseover") then
        return true
    end

    -- 3. Check GetItem and GetSpell (ignore empty string "", catch actual strings/IDs or secret values)
    if GameTooltip.GetItem then
        local ok, itemName, itemLink = pcall(GameTooltip.GetItem, GameTooltip)
        if ok then
            if FMA.IsSecret(itemName) or FMA.IsSecret(itemLink) then
                return true
            end
            if FMA.SafeString(itemName) or FMA.SafeString(itemLink) then
                return true
            end
        end
    end
    if GameTooltip.GetSpell then
        local ok, spellName, spellID = pcall(GameTooltip.GetSpell, GameTooltip)
        if ok then
            if FMA.IsSecret(spellName) or FMA.IsSecret(spellID) then
                return true
            end
            if FMA.SafeString(spellName) or FMA.SafeNumber(spellID) then
                return true
            end
        end
    end

    -- 4. Check modern TooltipDataProcessor data type if available
    if GameTooltip.GetTooltipData and Enum and Enum.TooltipDataType then
        local ok, data = pcall(GameTooltip.GetTooltipData, GameTooltip)
        if ok and type(data) == "table" and not FMA.IsSecret(data) then
            local okType, isNonFishingType = pcall(function()
                local dt = data.type
                if dt == nil or FMA.IsSecret(dt) then return false end
                local TDT = Enum.TooltipDataType
                return dt == TDT.Unit or dt == TDT.Corpse or dt == TDT.Item or dt == TDT.Spell
                    or dt == TDT.Macro or dt == TDT.UnitAura or dt == TDT.Mount or dt == TDT.CompanionPet
            end)
            if okType and isNonFishingType then
                return true
            end
        end
    end

    -- 5. For 3D world tooltips, inspect lines for unit/corpse/skinning/herbalism/mining signatures
    if not isMinimap then
        for i = 1, math.min(numLines or 0, 8) do
            local leftFS = _G["GameTooltipTextLeft" .. i]
            if leftFS and leftFS.GetText then
                local ok, rawText = pcall(leftFS.GetText, leftFS)
                if ok and rawText ~= nil then
                    if FMA.IsSecret(rawText) then
                        return true
                    end
                    local s = FMA.SafeString(rawText)
                    if s then
                        local clean = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]+:", ""):gsub("|r", ""):lower():match("^%s*(.-)%s*$") or ""
                        if clean:find("^level %d") or clean:find("^level %?%?")
                            or clean == "corpse" or clean:find("%(corpse%)")
                            or clean == "skinnable" or clean:find("requires skinning", 1, true)
                            or clean:find("requires herbalism", 1, true) or clean:find("requires mining", 1, true)
                            or clean == "tapped" or clean == "civilian" or clean == "pvp"
                            or (i >= 2 and (clean:find("beast", 1, true) or clean:find("humanoid", 1, true)
                                or clean:find("dragonkin", 1, true) or clean:find("undead", 1, true)
                                or clean:find("demon", 1, true) or clean:find("mechanical", 1, true)
                                or clean:find("critter", 1, true) or clean:find("giant", 1, true))) then
                            return true
                        end
                    end
                end
            end
        end
    end

    return false
end

function FMA:TryTriggerPoolProximityAlert(poolTitle)
    if not poolTitle or not self.db or not self.db.poolAlert then return end
    if self.State.isChannelingFishing then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return end

    local now = GetTime and GetTime() or 0
    if now < (self.State.snoozePoolAlertUntil or 0) then return end

    local alertShown = self.HUD and self.HUD.AlertFrame and self.HUD.AlertFrame:IsShown()
    if alertShown then
        if self.HUD.RefreshPoolAlertContents then
            self.HUD:RefreshPoolAlertContents()
        end
        return
    end

    -- If Fishing Mode is already active, still alert when the player moves to a new spot or sights a different pool!
    if self.State.isFishingModeActive then
        local isNewPoolOrSpot = self.State.playerMovedSinceLastAlert
            or (self.State.lastAlertedPoolName ~= poolTitle)
            or ((now - (self.State.lastPoolAlertTime or 0)) > 45.0)
        if not isNewPoolOrSpot then
            return
        end
    end

    if (now - (self.State.lastPoolAlertTime or 0)) < 1.5 and self.State.lastAlertedPoolName == poolTitle then
        return
    end

    local bagPole = self.State.hasPoleEquipped
        and { itemID = self.State.poleItemID, name = self.State.poleName, bonus = self.State.poleBonus }
        or self:FindBestFishingPoleInBags()
    self:TriggerPoolProximityAlert(poolTitle, bagPole)
end

function FMA:InspectTooltipForFishingPool()
    if not GameTooltip or not GameTooltip:IsShown() then return end

    -- Ignore tooltips that are fading out after the cursor has already left a 3D world object!
    if GameTooltip.GetAlpha then
        local okA, alpha = pcall(GameTooltip.GetAlpha, GameTooltip)
        if okA and (FMA.SafeNumber(alpha) or 1) < 0.98 then
            return
        end
    end

    -- Only inspect 3D World tooltips or Minimap tracking tooltips (never our own HUD button tooltips!)
    local owner = GameTooltip:GetOwner()
    if not IsValidWorldOrMinimapTooltipOwner(owner) then
        return
    end

    local numLines = (GameTooltip.NumLines and GameTooltip:NumLines()) or 0
    if numLines <= 0 then return end

    local isMinimap = IsMinimapTooltipOwner(owner)

    -- Strictly exclude Units, Mob Corpses, Items, Spells, and non-Fishing world nodes
    if self:IsTooltipShowingNonFishingEntity(numLines, isMinimap) then
        return
    end

    local alreadyDecorated = self:IsPoolTooltipAlreadyDecorated()
    if alreadyDecorated then
        local firstFS = _G["GameTooltipTextLeft1"]
        if firstFS and firstFS.GetText then
            local ok, rawText = pcall(firstFS.GetText, firstFS)
            local line1 = FMA.SafeString(ok and rawText or nil)
            if line1 and not line1:lower():find("fishing bobber", 1, true) then
                local matchedPool = self:MatchesFishingPoolText(line1)
                if matchedPool then
                    self:TryTriggerPoolProximityAlert(matchedPool)
                end
            end
        end
        return
    end

    local poolTitle = nil
    local hasFishingReq = false
    -- For 3D World GameObjects, the title is ALWAYS on Line 1; for Minimap tracking tooltips, pins can span multiple lines
    local maxTitleLines = isMinimap and math.min(numLines, 8) or 1

    for i = 1, math.min(numLines, 8) do
        local leftFS = _G["GameTooltipTextLeft" .. i]
        if leftFS and leftFS.GetText then
            local ok, rawText = pcall(leftFS.GetText, leftFS)
            local lineText = FMA.SafeString(ok and rawText or nil)
            if lineText then
                local lower = lineText:lower()
                if i == 1 and lower:find("fishing bobber", 1, true) then
                    return
                end
                if i <= maxTitleLines and not poolTitle then
                    local matched = self:MatchesFishingPoolText(lineText)
                    if matched then
                        poolTitle = matched
                    end
                end
                if lower:find("requires fishing", 1, true) then
                    hasFishingReq = true
                end
            end
        end
    end

    if hasFishingReq and not poolTitle then
        local firstFS = _G["GameTooltipTextLeft1"]
        if firstFS and firstFS.GetText then
            local ok, t = pcall(firstFS.GetText, firstFS)
            local rawFirst = FMA.SafeString(ok and t or nil)
            if rawFirst then
                local ok2, cleaned = pcall(function()
                    return rawFirst:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]+:", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", ""):match("^%s*(.-)%s*$")
                end)
                poolTitle = (ok2 and cleaned and cleaned ~= "" and cleaned) or rawFirst
            end
        end
    end

    if not poolTitle then
        return
    end

    -- 1. Record sighting & decorate GameTooltip!
    local changedPool = (self.State.detectedPoolName ~= poolTitle)
    self:RecordWorldPoolSighting(poolTitle)
    self:DecoratePoolGameTooltip(poolTitle)

    if changedPool and self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end

    -- 2. Trigger Proximity Alert Popup if out of combat and alert is enabled
    self:TryTriggerPoolProximityAlert(poolTitle)
end

function FMA:TriggerPoolProximityAlert(poolName, bagPole)
    local now = GetTime and GetTime() or 0
    self.State.lastPoolAlertTime = now
    self.State.detectedPoolName = poolName or "Fishing Pool"
    self.State.lastAlertedPoolName = self.State.detectedPoolName
    self.State.playerMovedSinceLastAlert = false

    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end

    if self.HUD and self.HUD.ShowPoolAlert then
        self.HUD:ShowPoolAlert(self.State.detectedPoolName, bagPole or self:FindBestFishingPoleInBags())
    end
end

function FMA:SnoozePoolAlert(seconds)
    local now = GetTime and GetTime() or 0
    self.State.snoozePoolAlertUntil = now + (seconds or 30)
    if self.HUD and self.HUD.HidePoolAlert then
        self.HUD:HidePoolAlert()
    end
end

----------------------------------------------------
-- State Controller (Evaluate & Transition)
----------------------------------------------------
function FMA:CanActivateBindings()
    if not self.State.hasPoleEquipped then
        return false, "NO_POLE"
    end
    if InCombatLockdown and InCombatLockdown() then
        return false, "COMBAT"
    end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then
        return false, "DEAD"
    end
    if IsMounted and IsMounted() then
        return false, "MOUNTED"
    end
    if not self.State.isUserEngaged then
        return false, "STANDBY"
    end
    return true, "ACTIVE"
end

function FMA:StartFishingMode(silent)
    if not self.State.hasPoleEquipped then
        local bagPole = self:FindBestFishingPoleInBags()
        if bagPole then
            return self:EquipPoleAndStartFishing()
        end
        if not silent then
            self:Print("Equip a Fishing Pole in your Main Hand (or place one in your bags) first!")
        end
        return false
    end

    local equippedArmorList = self:EquipFishingEnchantedArmor()
    if #equippedArmorList > 0 and not silent then
        self:Print("Equipped fishing-enchanted gear: |cff55ff88" .. table.concat(equippedArmorList, ", ") .. "|r.")
    end

    self.State.isUserEngaged = true
    if self.HUD and self.HUD.HidePoolAlert then
        self.HUD:HidePoolAlert()
    end
    self:EvaluateFishingState()
    if self.State.isFishingModeActive and not silent then
        self:Print("|cff00ff96Fishing Mode Engaged (Camera View Locked).|r Left-Click: Cast | Right-Click: Reel | Shift+Drag: Adjust Camera.")
    end
    return self.State.isFishingModeActive
end

function FMA:StopFishingMode(silent, skipGearRevert)
    local wasEngaged = self.State.isUserEngaged or self.State.isFishingModeActive
    self.State.isUserEngaged = false
    self.State.autoStartOnPoleEquip = false
    self.State.wasActiveBeforeCombat = false
    self.State.isChannelingFishing = false
    self:ResetBobberCameraFocus()

    if self.Secure and self.Secure.DisableBindings then
        self.Secure:DisableBindings()
    end

    local reverted = false
    if not skipGearRevert and (wasEngaged or self.State.hasPoleEquipped) and self.db and self.db.revertGear then
        reverted = self:RestorePreviousGear(silent)
    end

    self:EvaluateFishingState()
    if not silent and not reverted then
        self:Print("|cffffd100Fishing Mode Stopped (Camera View Unlocked).|r Normal mouse controls restored.")
    end
end

function FMA:ToggleFishingMode()
    if self.State.isUserEngaged then
        self:StopFishingMode(false)
    else
        self:StartFishingMode(false)
    end
end

function FMA:EvaluateFishingState()
    local hadPole = self.State.hasPoleEquipped
    local hasPole = self:IsFishingPoleEquipped()

    if not hasPole then
        self.State.isUserEngaged = false
        self.State.wasActiveBeforeCombat = false
        self.State.isChannelingFishing = false
        if self.Secure and self.Secure.DisableBindings then
            self.Secure:DisableBindings()
        end
    else
        if self.State.autoStartOnPoleEquip then
            self.State.autoStartOnPoleEquip = false
            self.State.isUserEngaged = true
        elseif not hadPole and self.db and self.db.autoEngage then
            self.State.isUserEngaged = true
        end

        if not hadPole and self.db and self.db.equipFishingGear ~= false and not (InCombatLockdown and InCombatLockdown()) then
            local equippedArmorList = self:EquipFishingEnchantedArmor()
            if #equippedArmorList > 0 then
                self:Print("Auto-equipped fishing-enchanted gear: |cff55ff88" .. table.concat(equippedArmorList, ", ") .. "|r.")
            end
        end

        local canActivate = self:CanActivateBindings()
        if canActivate then
            if self.HUD and self.HUD.HidePoolAlert then
                self.HUD:HidePoolAlert()
            end
            if self.Secure and self.Secure.EnableBindings then
                self.Secure:EnableBindings()
            end
        else
            if self.Secure and self.Secure.DisableBindings then
                self.Secure:DisableBindings()
            end
        end
    end

    if self.Secure then
        if self.Secure.UpdateLureButton then
            self.Secure:UpdateLureButton()
        end
        if self.Secure.UpdateRestoreGearButton then
            self.Secure:UpdateRestoreGearButton()
        end
    end

    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

----------------------------------------------------
-- Event Handlers
----------------------------------------------------
function FMA.Events:ADDON_LOADED(loadedName)
    if loadedName ~= addonName then return end
    self:InitDB()
    if self.Secure and self.Secure.Init then
        self.Secure:Init()
    end
    if self.HUD and self.HUD.Init then
        self.HUD:Init()
    end
end

function FMA.Events:PLAYER_LOGIN()
    if self.Secure and self.Secure.RestoreCVars then
        self.Secure:RestoreCVars()
    end
    self:EvaluateFishingState()

    if GameTooltip and not self.tooltipHooked then
        self.tooltipHooked = true

        -- 1. Hook Modern TooltipDataProcessor pipeline if available in Interface 16001
        if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall then
            pcall(function()
                local allTypes = TooltipDataProcessor.AllTypes or (Enum and Enum.TooltipDataType and Enum.TooltipDataType.Object)
                if allTypes then
                    TooltipDataProcessor.AddTooltipPostCall(allTypes, function(tooltip)
                        if tooltip == GameTooltip then
                            FMA:InspectTooltipForFishingPool()
                        end
                    end)
                end
            end)
        end

        -- 2. Hook OnShow & fast OnUpdate (0.05s) without caching line1:
        -- Note: WoW's C++ engine periodically refreshes 3D world GameObject tooltips in-place while the cursor
        -- hovers over water ripples, wiping custom lines without firing OnShow again. Checking IsPoolTooltipAlreadyDecorated()
        -- every 0.05s ensures our lines are immediately re-applied whenever the C++ engine refreshes the tooltip!
        GameTooltip:HookScript("OnShow", function()
            FMA:InspectTooltipForFishingPool()
        end)
        local tooltipAccum = 0
        GameTooltip:HookScript("OnUpdate", function(tip, elapsed)
            tooltipAccum = tooltipAccum + (elapsed or 0)
            if tooltipAccum >= 0.05 then
                tooltipAccum = 0
                if tip:IsShown() then
                    FMA:InspectTooltipForFishingPool()
                end
            end
        end)
    end
end

function FMA.Events:PLAYER_ENTERING_WORLD()
    self:EvaluateFishingState()
end

function FMA.Events:PLAYER_LOGOUT()
    self:ResetBobberCameraFocus()
    if self.Secure then
        if self.Secure.DisableBindings then
            self.Secure:DisableBindings()
        end
        if self.Secure.RestoreCVars then
            self.Secure:RestoreCVars()
        end
    end
end

function FMA.Events:PLAYER_EQUIPMENT_CHANGED(equipmentSlot)
    self:EvaluateFishingState()
end

function FMA.Events:PLAYER_REGEN_DISABLED()
    if self.State.isUserEngaged or self.State.isFishingModeActive then
        self.State.wasActiveBeforeCombat = true
    end
    self.State.isChannelingFishing = false
    self:ResetBobberCameraFocus()
    if self.HUD then
        if self.HUD.HidePoolAlert then self.HUD:HidePoolAlert() end
        if self.HUD.HideBaitMenu then self.HUD:HideBaitMenu() end
    end
    if self.Secure and self.Secure.DisableBindings then
        self.Secure:DisableBindings(true)
    end

    if self.State.hasPoleEquipped and self.db and self.db.revertGear then
        self.State.isUserEngaged = false
        self:RestorePreviousGear(false)
    end

    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:PLAYER_REGEN_ENABLED()
    if self.State.pendingGearRestore and self.db and self.db.revertGear then
        self:RestorePreviousGear(false)
    elseif self.State.wasActiveBeforeCombat then
        self.State.wasActiveBeforeCombat = false
        if self.db and self.db.resumeAfterCombat and self.State.hasPoleEquipped then
            self.State.isUserEngaged = true
        else
            self.State.isUserEngaged = false
        end
    end
    if self.State.pendingBindingSync and self.Secure and self.Secure.ProcessPending then
        self.Secure:ProcessPending()
    end
    self:EvaluateFishingState()
end

function FMA.Events:PLAYER_MOUNT_DISPLAY_CHANGED()
    self:EvaluateFishingState()
end

function FMA.Events:PLAYER_DEAD()
    self.State.isChannelingFishing = false
    self:ResetBobberCameraFocus()
    self:EvaluateFishingState()
end

function FMA.Events:PLAYER_UNGHOST()
    self:EvaluateFishingState()
end

function FMA.Events:SPELLS_CHANGED()
    if self.Secure and self.Secure.SyncSpellAttribute then
        self.Secure:SyncSpellAttribute()
    end
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:SKILL_LINES_CHANGED()
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:CHAT_MSG_SKILL()
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:ZONE_CHANGED()
    self.State.detectedPoolName = nil
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:ZONE_CHANGED_INDOORS()
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:ZONE_CHANGED_NEW_AREA()
    self.State.detectedPoolName = nil
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:BAG_UPDATE_DELAYED()
    if self.Secure then
        if self.Secure.UpdateLureButton then
            self.Secure:UpdateLureButton()
        end
        if self.Secure.UpdateRestoreGearButton then
            self.Secure:UpdateRestoreGearButton()
        end
    end
    if self.HUD and self.HUD.Refresh then
        self.HUD:Refresh()
    end
end

function FMA.Events:UNIT_INVENTORY_CHANGED(unit)
    if FMA.SafeString(unit) == "player" then
        if self.Secure and self.Secure.UpdateLureButton then
            self.Secure:UpdateLureButton()
        end
        if self.HUD and self.HUD.Refresh then
            self.HUD:Refresh()
        end
    end
end

function FMA.Events:UNIT_AURA(unit)
    if FMA.SafeString(unit) == "player" then
        if self.HUD and self.HUD.Refresh then
            self.HUD:Refresh()
        end
    end
end

function FMA.Events:PLAYER_SOFT_INTERACT_CHANGED()
    if UnitName and not self:IsUnitTokenCreature("softinteract") then
        local ok, softName = pcall(UnitName, "softinteract")
        local poolTitle = self:MatchesFishingPoolText(ok and softName or nil)
        if poolTitle then
            self:RecordWorldPoolSighting(poolTitle)
            if self.HUD and self.HUD.Refresh then
                self.HUD:Refresh()
            end
            self:TryTriggerPoolProximityAlert(poolTitle)
            return
        end
    end
    self:InspectTooltipForFishingPool()
end

function FMA.Events:UPDATE_MOUSEOVER_UNIT()
    -- UPDATE_MOUSEOVER_UNIT only fires for units (Creatures/NPCs/Players/Corpses), never for 3D Fishing Pool GameObjects.
    return
end

function FMA.Events:UNIT_SPELLCAST_CHANNEL_START(unit, _, spellID)
    if FMA.SafeString(unit) ~= "player" then return end
    local fishingName = self:GetFishingSpellInfo()
    local name, startTimeMS, endTimeMS = nil, nil, nil
    if UnitChannelInfo then
        local ok, n, _, _, sMS, eMS = pcall(UnitChannelInfo, "player")
        if ok then
            name = FMA.SafeString(n)
            startTimeMS = FMA.SafeNumber(sMS)
            endTimeMS = FMA.SafeNumber(eMS)
        end
    end

    local safeSpellID = FMA.SafeNumber(spellID)
    local isFishingCast = (name and name == fishingName)
    if not isFishingCast and safeSpellID then
        for _, id in ipairs(self.FishingSpellIDs) do
            if id == safeSpellID then
                isFishingCast = true
                break
            end
        end
    end

    if isFishingCast then
        self.State.isChannelingFishing = true
        self.State.sessionCasts = (self.State.sessionCasts or 0) + 1
        local now = GetTime and GetTime() or 0
        self.State.channelStartTime = startTimeMS and (startTimeMS / 1000) or now
        self.State.channelEndTime = endTimeMS and (endTimeMS / 1000) or (now + 20)
        if self.HUD and self.HUD.HidePoolAlert then
            self.HUD:HidePoolAlert()
        end
        self:StartBobberCameraFocus()
        if self.HUD and self.HUD.Refresh then
            self.HUD:Refresh()
        end
    end
end

function FMA.Events:UNIT_SPELLCAST_CHANNEL_UPDATE(unit)
    if FMA.SafeString(unit) ~= "player" or not self.State.isChannelingFishing then return end
    if UnitChannelInfo then
        local ok, _, _, _, sMS, eMS = pcall(UnitChannelInfo, "player")
        if ok and FMA.SafeNumber(sMS) and FMA.SafeNumber(eMS) then
            self.State.channelStartTime = FMA.SafeNumber(sMS) / 1000
            self.State.channelEndTime = FMA.SafeNumber(eMS) / 1000
        end
    end
end

function FMA.Events:UNIT_SPELLCAST_CHANNEL_STOP(unit)
    if FMA.SafeString(unit) ~= "player" then return end
    if self.State.isChannelingFishing or self.State.isBobberFocusActive then
        self.State.isChannelingFishing = false
        self:ResetBobberCameraFocus()
        if self.HUD and self.HUD.Refresh then
            self.HUD:Refresh()
        end
    end
end

function FMA.Events:LOOT_READY()
    if self.State.hasPoleEquipped and IsFishingLoot and IsFishingLoot() then
        local numItems = (GetNumLootItems and GetNumLootItems()) or 0
        local caughtAny = false
        for slot = 1, numItems do
            local link = GetLootSlotLink and GetLootSlotLink(slot)
            local icon, item, quantity = nil, nil, 1
            if GetLootSlotInfo then
                local ok, ic, it, qt = pcall(GetLootSlotInfo, slot)
                if ok then
                    icon = ic
                    item = FMA.SafeString(it)
                    quantity = FMA.SafeNumber(qt) or 1
                end
            end
            if item then
                caughtAny = true
                local key = item
                local entry = self.State.catchLedger[key]
                if not entry then
                    entry = { name = item, icon = icon, count = 0, link = FMA.SafeString(link) }
                    self.State.catchLedger[key] = entry
                end
                entry.count = entry.count + quantity
            end
        end

        if caughtAny or numItems > 0 then
            self.State.sessionCatches = (self.State.sessionCatches or 0) + 1
            if self.db then
                self.db.totalCatches = (self.db.totalCatches or 0) + 1
            end
        end

        if self.HUD and self.HUD.Refresh then
            self.HUD:Refresh()
        end
    end
end
