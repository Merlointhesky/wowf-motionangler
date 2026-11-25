-- SecureBindings.lua for ForeverMotionAngler
-- Manages SecureActionButtonTemplate, OverrideBindings, Camera View Lock, Combat-Safe Weapon Revert Macro,
-- Secure Bait/Lure Picker Buttons, and Soft-Target/Audio/AutoLoot CVars.
-- STRICT RULE: Never call protected binding or attribute functions while InCombatLockdown() is true.

local addonName, FMA = ...
FMA.Secure = FMA.Secure or {}

local bindingOwner = CreateFrame("Frame", "FMA_BindingOwnerFrame", UIParent)

-- Primary Secure Cast Button (Bound to BUTTON1 while Fishing Mode is Engaged)
local castBtn = CreateFrame("Button", "FMA_CastButton", UIParent, "SecureActionButtonTemplate")
castBtn:RegisterForClicks("AnyDown", "AnyUp")
-- CRITICAL for WoW Forever 1.60.x (Interface: 16001):
-- ActionButtonUseKeyDown defaults to 1; explicitly set useOnKeyDown = false so override clicks fire reliably once.
castBtn:SetAttribute("useOnKeyDown", false)
castBtn:SetSize(1, 1)
castBtn:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
castBtn:Show()

FMA.Secure.BindingOwner = bindingOwner
FMA.Secure.CastButton = castBtn

----------------------------------------------------
-- CVar Auto-Tuner (Snapshot & Restore)
-- Configures Soft-Target (for no-aim Right-Click bobber reeling), Auto-Loot, and Splash Audio Boost
----------------------------------------------------
local MANAGED_CVAR_KEYS = {
    "SoftTargetInteract",
    "SoftTargetInteractArc",
    "SoftTargetInteractRange",
    "autoLootDefault",
    "Sound_EnableSFX",
    "Sound_SFXVolume",
    "Sound_MusicVolume",
    "Sound_AmbienceVolume",
}

local function GetCVarSafe(cvar)
    if C_CVar and C_CVar.GetCVar then
        local ok, val = pcall(C_CVar.GetCVar, cvar)
        if ok and val ~= nil then return tostring(val) end
    end
    if GetCVar then
        local ok, val = pcall(GetCVar, cvar)
        if ok and val ~= nil then return tostring(val) end
    end
    return nil
end

local function SetCVarSafe(cvar, value)
    if value == nil then return false end
    local current = GetCVarSafe(cvar)
    if current == nil or current == tostring(value) then
        return false
    end
    if C_CVar and C_CVar.SetCVar then
        local ok = pcall(C_CVar.SetCVar, cvar, tostring(value))
        return ok
    elseif SetCVar then
        local ok = pcall(SetCVar, cvar, tostring(value))
        return ok
    end
    return false
end

function FMA.Secure:ApplyCVars()
    if not FMA.db then return end
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return
    end

    if type(FMA.db.savedCVars) ~= "table" then
        FMA.db.savedCVars = {}
    end
    for _, key in ipairs(MANAGED_CVAR_KEYS) do
        if FMA.db.savedCVars[key] == nil then
            local current = GetCVarSafe(key)
            if current ~= nil then
                FMA.db.savedCVars[key] = current
            end
        end
    end

    if FMA.db.softTarget ~= false then
        SetCVarSafe("SoftTargetInteract", "3")
        SetCVarSafe("SoftTargetInteractArc", "2")
        SetCVarSafe("SoftTargetInteractRange", "30")
    elseif FMA.db.savedCVars then
        SetCVarSafe("SoftTargetInteract", FMA.db.savedCVars["SoftTargetInteract"])
        SetCVarSafe("SoftTargetInteractArc", FMA.db.savedCVars["SoftTargetInteractArc"])
        SetCVarSafe("SoftTargetInteractRange", FMA.db.savedCVars["SoftTargetInteractRange"])
    end

    if FMA.db.autoLoot ~= false then
        SetCVarSafe("autoLootDefault", "1")
    elseif FMA.db.savedCVars and FMA.db.savedCVars["autoLootDefault"] ~= nil then
        SetCVarSafe("autoLootDefault", FMA.db.savedCVars["autoLootDefault"])
    end

    if FMA.db.soundBoost ~= false then
        SetCVarSafe("Sound_EnableSFX", "1")
        SetCVarSafe("Sound_SFXVolume", "1.0")
        SetCVarSafe("Sound_MusicVolume", "0.15")
        SetCVarSafe("Sound_AmbienceVolume", "0.15")
    elseif FMA.db.savedCVars then
        SetCVarSafe("Sound_EnableSFX", FMA.db.savedCVars["Sound_EnableSFX"])
        SetCVarSafe("Sound_SFXVolume", FMA.db.savedCVars["Sound_SFXVolume"])
        SetCVarSafe("Sound_MusicVolume", FMA.db.savedCVars["Sound_MusicVolume"])
        SetCVarSafe("Sound_AmbienceVolume", FMA.db.savedCVars["Sound_AmbienceVolume"])
    end
end

function FMA.Secure:RestoreCVars()
    if not FMA.db or type(FMA.db.savedCVars) ~= "table" then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return
    end

    for key, origValue in pairs(FMA.db.savedCVars) do
        SetCVarSafe(key, origValue)
    end
    FMA.db.savedCVars = nil
end

----------------------------------------------------
-- Secure Spell, Lure & Combat Weapon Restore Buttons
----------------------------------------------------
function FMA.Secure:Init()
    self:SyncSpellAttribute()
    self:UpdateLureButton()
    self:UpdateRestoreGearButton()
end

function FMA.Secure:SyncSpellAttribute()
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return false
    end

    local fishingSpellName = FMA:GetFishingSpellInfo()
    castBtn:SetAttribute("useOnKeyDown", false)
    castBtn:SetAttribute("type", "spell")
    castBtn:SetAttribute("spell", fishingSpellName)
    castBtn:SetAttribute("type1", "spell")
    castBtn:SetAttribute("spell1", fishingSpellName)
    FMA:DebugPrint("Configured FMA_CastButton for spell: " .. tostring(fishingSpellName))
    return true
end

function FMA.Secure:ConfigureBaitMacroOnButton(btn, lureItemID, isFoodConsumable)
    if not btn then return end
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return
    end
    btn:SetAttribute("useOnKeyDown", false)
    if lureItemID and isFoodConsumable then
        local macroText = string.format("/use item:%d", lureItemID)
        btn:SetAttribute("type", "macro")
        btn:SetAttribute("macrotext", macroText)
        btn:SetAttribute("type1", "macro")
        btn:SetAttribute("macrotext1", macroText)
    elseif lureItemID and FMA.State.hasPoleEquipped then
        local macroText = string.format("/use item:%d\n/use 16\n/click StaticPopup1Button1", lureItemID)
        btn:SetAttribute("type", "macro")
        btn:SetAttribute("macrotext", macroText)
        btn:SetAttribute("type1", "macro")
        btn:SetAttribute("macrotext1", macroText)
    else
        btn:SetAttribute("type", nil)
        btn:SetAttribute("macrotext", "")
        btn:SetAttribute("type1", nil)
        btn:SetAttribute("macrotext1", "")
    end
end

function FMA.Secure:UpdateLureButton()
    local lureBtn = self.LureButton
    if not lureBtn then return end
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return
    end

    local chosenLure = FMA:GetSelectedOrBestLureInBags()
    local openable = FMA:FindOpenableCatchInBags()
    lureBtn:SetAttribute("useOnKeyDown", false)

    if chosenLure and FMA.State.hasPoleEquipped then
        local macroText = string.format("/use item:%d\n/use 16\n/click StaticPopup1Button1", chosenLure.itemID)
        lureBtn:SetAttribute("type", "macro")
        lureBtn:SetAttribute("macrotext", macroText)
        lureBtn:SetAttribute("type1", "macro")
        lureBtn:SetAttribute("macrotext1", macroText)
    else
        lureBtn:SetAttribute("type", nil)
        lureBtn:SetAttribute("macrotext", "")
        lureBtn:SetAttribute("type1", nil)
        lureBtn:SetAttribute("macrotext1", "")
    end

    -- Right-clicking the Lure button opens any Clams / Bloated Fish in bags!
    if openable then
        local openMacro = string.format("/use item:%d", openable.itemID)
        lureBtn:SetAttribute("type2", "macro")
        lureBtn:SetAttribute("macrotext2", openMacro)
    else
        lureBtn:SetAttribute("type2", nil)
        lureBtn:SetAttribute("macrotext2", "")
    end
end

-- Pre-populates a SecureActionButtonTemplate with /equipslot 16 and /equipslot 17
-- so even during combat lockdown, clicking the button swaps back to Main-Hand + Off-Hand legally!
function FMA.Secure:UpdateRestoreGearButton()
    local gearBtn = self.RestoreGearButton
    if not gearBtn then return end
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        return
    end

    local mhID, ohID = FMA:GetSavedCombatWeapons()
    gearBtn:SetAttribute("useOnKeyDown", false)
    local lines = {}
    if mhID then
        table.insert(lines, string.format("/equipslot 16 item:%d", mhID))
    end
    if ohID then
        table.insert(lines, string.format("/equipslot 17 item:%d", ohID))
    end

    if #lines > 0 then
        local macroText = table.concat(lines, "\n")
        gearBtn:SetAttribute("type", "macro")
        gearBtn:SetAttribute("macrotext", macroText)
        gearBtn:SetAttribute("type1", "macro")
        gearBtn:SetAttribute("macrotext1", macroText)
    else
        gearBtn:SetAttribute("type", nil)
        gearBtn:SetAttribute("macrotext", "")
        gearBtn:SetAttribute("type1", nil)
        gearBtn:SetAttribute("macrotext1", "")
    end
end

----------------------------------------------------
-- Override Bindings & Camera Lock
----------------------------------------------------
function FMA.Secure:EnableBindings()
    if InCombatLockdown and InCombatLockdown() then
        FMA.State.pendingBindingSync = true
        FMA:DebugPrint("EnableBindings deferred: InCombatLockdown() is true.")
        return false
    end

    if IsMouselooking and IsMouselooking() and MouselookStop then
        pcall(MouselookStop)
    end

    self:SyncSpellAttribute()
    self:UpdateLureButton()
    self:UpdateRestoreGearButton()

    ClearOverrideBindings(bindingOwner)

    -- Bind Left-Click (BUTTON1) -> Cast Fishing via FMA_CastButton
    SetOverrideBindingClick(bindingOwner, true, "BUTTON1", "FMA_CastButton", "LeftButton")

    -- Bind Right-Click (BUTTON2) -> Reel / Interact with Bobber (INTERACTTARGET)
    SetOverrideBinding(bindingOwner, true, "BUTTON2", "INTERACTTARGET")

    -- Optional convenience: Bind Alt+Left-Click (ALT-BUTTON1) -> Apply Selected Lure
    if self.LureButton then
        SetOverrideBindingClick(bindingOwner, true, "ALT-BUTTON1", self.LureButton:GetName(), "LeftButton")
    end

    self:ApplyCVars()

    FMA.State.isFishingModeActive = true
    FMA.State.pendingBindingSync = false
    FMA:DebugPrint("Override bindings active (BUTTON1 -> Cast Fishing, BUTTON2 -> INTERACTTARGET).")
    return true
end

function FMA.Secure:DisableBindings(fromCombatEvent)
    if InCombatLockdown and InCombatLockdown() then
        local ok = pcall(ClearOverrideBindings, bindingOwner)
        if not ok then
            FMA.State.pendingBindingSync = true
            FMA.State.isFishingModeActive = false
            return false
        end
    else
        ClearOverrideBindings(bindingOwner)
    end

    FMA.State.isFishingModeActive = false
    self:RestoreCVars()

    if not fromCombatEvent then
        FMA.State.pendingBindingSync = false
    end
    FMA:DebugPrint("Override bindings cleared and CVars restored.")
    return true
end

function FMA.Secure:ProcessPending()
    if InCombatLockdown and InCombatLockdown() then
        return
    end
    FMA.State.pendingBindingSync = false
    self:SyncSpellAttribute()
    self:UpdateLureButton()
    self:UpdateRestoreGearButton()
end
