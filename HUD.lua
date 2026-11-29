-- HUD.lua for ForeverMotionAngler
-- Modern Dark-Glass & Icon-Rich UI Suite:
-- 1. Minimap Icon (ForeverAltManager style with Fishing Rod icon, drag support, catch ledger tooltip, & quick equip)
-- 2. Modern On-Screen Angler HUD with Dynamic Item/Spell Icons, Top Accent Glow Bar, Inset Info Dashboard,
--    3-Way Iconized Landing Zone Badges ([Pool] [River] [Open]), Live Channel Bar, Custom Icon Action Buttons, & Icon Toggle Pills
-- 3. Modern Fishing Pool Proximity Alert Banner with Framed Icon, Pool Fishability Bar & Iconized Bait Choice Cards
-- 4. Modern Interactive Bait / Lure Picker Drawer with Framed Bait Icons & Projected Catch % Badges

local addonName, FMA = ...
FMA.HUD = FMA.HUD or {}

-- Standard WoW Icon Paths
local ICONS = {
    FishingPole  = "Interface\\Icons\\INV_Fishingpole_02",
    FishingSkill = "Interface\\Icons\\Trade_Fishing",
    FishCatch    = "Interface\\Icons\\INV_Misc_Fish_02",
    PoolSchool   = "Interface\\Icons\\INV_Misc_Fish_19",
    RiverWater   = "Interface\\Icons\\Spell_Shadow_DemonBreath",
    OpenWater    = "Interface\\Icons\\Spell_Frost_SummonWaterElemental",
    MapLocation  = "Interface\\Icons\\INV_Misc_Map_01",
    HookBait     = "Interface\\Icons\\INV_Misc_Hook_01",
    BaubleBait   = "Interface\\Icons\\INV_Misc_Orb_03",
    ClamShell    = "Interface\\Icons\\INV_Misc_Shell_01",
    GlovesGear   = "Interface\\Icons\\INV_Gauntlets_05",
    CombatWeapon = "Interface\\Icons\\INV_Sword_04",
    ShieldGear   = "Interface\\Icons\\INV_Shield_06",
    AutoLoot     = "Interface\\Icons\\INV_Misc_Bag_08",
    SplashSound  = "Interface\\Icons\\INV_Misc_Bell_01",
    PoolAlert    = "Interface\\Icons\\INV_Misc_Spyglass_02",
    GearRevert   = "Interface\\Icons\\INV_Chest_Chain_05",
    BuffDrink    = "Interface\\Icons\\INV_Drink_04",
    Warning      = "Interface\\Icons\\Spell_Nature_Polymorph",
}

local function InlineIcon(texPath, size)
    size = size or 13
    texPath = texPath or ICONS.FishingSkill
    return string.format("|T%s:%d:%d:0:0:64:64:5:59:5:59|t", tostring(texPath), size, size)
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.floor(tonumber(seconds) or 0))
    if seconds >= 60 then
        return string.format("%dm %02ds", math.floor(seconds / 60), seconds % 60)
    end
    return string.format("%ds", seconds)
end

----------------------------------------------------
-- Modern Flat Dark-Slate Card & Button Builders
----------------------------------------------------
local function ApplyModernPanel(frame, bgR, bgG, bgB, bgA, borderR, borderG, borderB, borderA)
    bgR, bgG, bgB, bgA = bgR or 0.05, bgG or 0.07, bgB or 0.10, bgA or 0.94
    borderR, borderG, borderB, borderA = borderR or 0.22, borderG or 0.34, borderB or 0.48, borderA or 0.90

    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8x8",
            edgeFile = "Interface\\Buttons\\WHITE8x8",
            tile = false,
            edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 },
        })
        frame:SetBackdropColor(bgR, bgG, bgB, bgA)
        frame:SetBackdropBorderColor(borderR, borderG, borderB, borderA)
    else
        if not frame.fallbackBg then
            local bg = frame:CreateTexture(nil, "BACKGROUND")
            bg:SetAllPoints()
            frame.fallbackBg = bg
        end
        frame.fallbackBg:SetColorTexture(bgR, bgG, bgB, bgA)
    end
end

-- Creates a modern flat button with a framed 20x20 icon on the left, crisp 1px border, and hover glow
local function CreateModernIconButton(name, parent, width, height, defaultIcon, defaultText, isSecure)
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    if isSecure then
        template = template and ("SecureActionButtonTemplate, " .. template) or "SecureActionButtonTemplate"
    end

    local btn = CreateFrame("Button", name, parent, template)
    btn:SetSize(width, height)
    ApplyModernPanel(btn, 0.09, 0.13, 0.19, 0.95, 0.24, 0.42, 0.60, 0.90)

    -- Hover highlight overlay
    local hl = btn:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(0.25, 0.65, 0.95, 0.22)
    btn.HighlightTex = hl

    -- Left Framed Icon Box
    local iconSize = height - 6
    local iconBg = btn:CreateTexture(nil, "BORDER")
    iconBg:SetSize(iconSize + 2, iconSize + 2)
    iconBg:SetPoint("LEFT", btn, "LEFT", 4, 0)
    iconBg:SetColorTexture(0.02, 0.03, 0.05, 0.95)
    btn.IconBorder = iconBg

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetSize(iconSize, iconSize)
    icon:SetPoint("CENTER", iconBg, "CENTER", 0, 0)
    icon:SetTexture(defaultIcon or ICONS.FishingSkill)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    btn.Icon = icon

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", iconBg, "RIGHT", 6, 0)
    label:SetPoint("RIGHT", btn, "RIGHT", -5, 0)
    label:SetJustifyH("CENTER")
    label:SetText(defaultText or "")
    btn.Text = label

    function btn:SetModernStyle(theme)
        if theme == "GREEN" then
            ApplyModernPanel(self, 0.06, 0.22, 0.16, 0.95, 0.18, 0.80, 0.52, 0.95)
        elseif theme == "RED" then
            ApplyModernPanel(self, 0.24, 0.08, 0.08, 0.95, 0.85, 0.28, 0.24, 0.95)
        elseif theme == "AMBER" then
            ApplyModernPanel(self, 0.22, 0.15, 0.05, 0.95, 0.88, 0.65, 0.18, 0.95)
        elseif theme == "CYAN" then
            ApplyModernPanel(self, 0.07, 0.18, 0.25, 0.95, 0.20, 0.72, 0.92, 0.95)
        elseif theme == "DISABLED" then
            ApplyModernPanel(self, 0.08, 0.09, 0.11, 0.85, 0.22, 0.24, 0.28, 0.70)
        else
            ApplyModernPanel(self, 0.09, 0.13, 0.19, 0.95, 0.24, 0.42, 0.60, 0.90)
        end
    end

    function btn:SetButtonIcon(texPath)
        if self.Icon then
            self.Icon:SetTexture(texPath or ICONS.FishingSkill)
            self.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        end
    end

    function btn:SetButtonText(text)
        if self.Text then
            self.Text:SetText(text or "")
        end
    end

    function btn:SetButtonEnabled(enabled)
        self:SetEnabled(enabled and true or false)
        if self.Icon then
            self.Icon:SetDesaturated(not enabled)
            self.Icon:SetAlpha(enabled and 1.0 or 0.45)
        end
        if not enabled then
            self:SetModernStyle("DISABLED")
        end
    end

    return btn
end

local function PopulateCatchLedgerTooltip()
    local openEval = FMA:EvaluatePoolFishability(nil)
    GameTooltip:AddDoubleLine(
        InlineIcon(ICONS.MapLocation, 13) .. " Location:",
        "|cffffffff" .. tostring(openEval.locationDisplay) .. "|r",
        0.7, 0.85, 1.0, 1, 1, 1
    )
    GameTooltip:AddDoubleLine(
        InlineIcon(ICONS.OpenWater, 13) .. " " .. tostring(openEval.waterType or "Open Water") .. " Catch %:",
        string.format("|cff%s%d%%|r (Skill %d / Req %d, 100%% at %d)", openEval.colorHex or "00ff88", openEval.readyCatchPct or 0, openEval.skillWithPole or 0, openEval.minSkill or 1, openEval.optimalSkill or 75),
        0.7, 0.85, 1.0, 1, 1, 1
    )
    if FMA.State.detectedPoolName then
        local poolEval = FMA:EvaluatePoolFishability(FMA.State.detectedPoolName)
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.PoolSchool, 13) .. " Last Pool Check:",
            string.format("|cffffffff%s|r -> |cff%s%d%%|r", tostring(FMA.State.detectedPoolName), poolEval.colorHex or "00ff88", poolEval.readyCatchPct or 0),
            0.7, 0.85, 1.0, 1, 1, 1
        )
    end

    local upgrades, _, activeEqBonus = FMA:FindFishingEnchantedGearInBags()
    if #upgrades > 0 then
        local parts = {}
        for _, u in ipairs(upgrades) do
            table.insert(parts, string.format("%s (+%d)", u.name, u.bonus))
        end
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.GlovesGear, 13) .. " Fishing Gear in Bags:",
            "|cff55ff88" .. table.concat(parts, ", ") .. "|r",
            0.7, 0.85, 1.0, 1, 1, 1
        )
    elseif activeEqBonus and activeEqBonus > 0 then
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.GlovesGear, 13) .. " Equipped Fishing Gear:",
            string.format("|cff55ff88+%d Fishing (Armor/Enchants)|r", activeEqBonus),
            0.7, 0.85, 1.0, 1, 1, 1
        )
    end

    local mhID, ohID = FMA:GetSavedCombatWeapons()
    local savedArmor = FMA:GetSavedCombatArmorSlots()
    local armorCount = 0
    for _ in pairs(savedArmor) do armorCount = armorCount + 1 end
    if mhID or ohID or armorCount > 0 then
        local mhName = mhID and FMA:GetItemNameSafe(mhID) or "None"
        local ohName = ohID and FMA:GetItemNameSafe(ohID) or nil
        local wepStr = ohName and (mhName .. " + " .. ohName) or mhName
        if armorCount > 0 then
            wepStr = wepStr .. string.format(" (+%d Armor)", armorCount)
        end
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.CombatWeapon, 13) .. " Saved Combat Gear:",
            wepStr,
            0.7, 0.85, 1.0, 1, 0.82, 0
        )
    end

    local totalCatches = FMA.State.sessionCatches or 0
    local totalCasts = FMA.State.sessionCasts or 0
    GameTooltip:AddDoubleLine(
        InlineIcon(ICONS.FishCatch, 13) .. " Session Activity:",
        string.format("%d Caught / %d Casts", totalCatches, totalCasts),
        0.7, 0.85, 1.0, 1, 1, 1
    )

    local entries = {}
    for _, data in pairs(FMA.State.catchLedger or {}) do
        table.insert(entries, data)
    end
    if #entries > 0 then
        table.sort(entries, function(a, b) return (a.count or 0) > (b.count or 0) end)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Session Catch Breakdown:", 0.4, 0.9, 1.0)
        for i = 1, math.min(#entries, 10) do
            local e = entries[i]
            local iconStr = e.icon and (InlineIcon(e.icon, 14) .. " ") or ""
            GameTooltip:AddDoubleLine(iconStr .. tostring(e.name), "x" .. tostring(e.count), 1, 1, 1, 0.3, 1.0, 0.5)
        end
    end
end

----------------------------------------------------
-- 1. Minimap Button (ForeverAltManager Style with Fishing Rod Icon)
----------------------------------------------------
function FMA.HUD:CreateMinimapButton()
    if self.MinimapButton or not Minimap then return end

    local minimapButton = CreateFrame("Button", "ForeverMotionAnglerMinimapButton", Minimap)
    minimapButton:SetSize(32, 32)
    minimapButton:SetFrameStrata("MEDIUM")
    minimapButton:SetFrameLevel(8)
    minimapButton:SetPoint("TOPLEFT", Minimap, "TOPLEFT", 0, 0)
    minimapButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local icon = minimapButton:CreateTexture(nil, "BACKGROUND")
    icon:SetTexture(ICONS.FishingPole)
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    minimapButton.Icon = icon

    local overlay = minimapButton:CreateTexture(nil, "OVERLAY")
    overlay:SetSize(53, 53)
    overlay:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    overlay:SetPoint("TOPLEFT", 0, 0)

    minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    minimapButton:SetScript("OnClick", function(self, button)
        if IsShiftKeyDown and IsShiftKeyDown() then
            FMA.HUD:ResetPosition()
            FMA.State.forceShowHUD = true
            FMA.HUD:Refresh()
            FMA:Print("HUD position reset to top-center.")
            return
        end

        if button == "RightButton" then
            if FMA.State.isFishingModeActive or FMA.State.isUserEngaged then
                FMA:StopFishingMode(false)
            elseif FMA.State.hasPoleEquipped then
                FMA:StartFishingMode(false)
            else
                FMA:EquipPoleAndStartFishing()
            end
        else
            if FMA.State.hasPoleEquipped then
                FMA:ToggleFishingMode()
            else
                FMA.State.forceShowHUD = not FMA.State.forceShowHUD
                FMA.HUD:Refresh()
            end
        end
    end)

    minimapButton:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(InlineIcon(ICONS.FishingPole, 16) .. " Forever Motion Angler", 0, 0.8, 1)

        if FMA.State.isFishingModeActive then
            GameTooltip:AddDoubleLine("Status:", "|cff00ff96Fishing Mode ON (View Locked)|r", 0.7, 0.85, 1.0, 1, 1, 1)
        elseif FMA.State.hasPoleEquipped then
            GameTooltip:AddDoubleLine("Status:", "|cffffd100Standby (Camera Unlocked)|r", 0.7, 0.85, 1.0, 1, 1, 1)
        else
            local bagPole = FMA:FindBestFishingPoleInBags()
            if bagPole then
                local pIcon = FMA:GetItemIconSafe(bagPole.itemID, ICONS.FishingPole)
                GameTooltip:AddDoubleLine("Rod in Bags:", string.format("%s |cff55ff88%s (+%d)|r", InlineIcon(pIcon, 13), bagPole.name, bagPole.bonus or 0), 0.7, 0.85, 1.0, 1, 1, 1)
            else
                GameTooltip:AddDoubleLine("Rod in Bags:", "|cff999999None Found|r", 0.7, 0.85, 1.0, 1, 1, 1)
            end
        end

        PopulateCatchLedgerTooltip()

        GameTooltip:AddLine(" ")
        if FMA.State.hasPoleEquipped then
            GameTooltip:AddLine("Left-Click: Toggle Fishing Mode (Lock/Unlock View)", 0.2, 1.0, 0.4)
            GameTooltip:AddLine("Right-Click: Stop Fishing & Equip Combat Gear", 1.0, 0.82, 0.0)
        else
            GameTooltip:AddLine("Left-Click: Toggle Angler HUD Panel", 1, 1, 1)
            GameTooltip:AddLine("Right-Click: Equip Fishing Rod/Gear & Start Fishing", 0.2, 1.0, 0.4)
        end
        GameTooltip:AddLine("Shift + Click: Reset HUD Position", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Drag: Move Minimap Icon", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)

    minimapButton:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    minimapButton:SetMovable(true)
    minimapButton:RegisterForDrag("LeftButton")
    minimapButton:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(self)
            local xpos, ypos = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = Minimap:GetCenter()
            local dx, dy = (xpos / scale) - cx, (ypos / scale) - cy

            local angle = math.atan2(dy, dx)
            local radius = (Minimap:GetWidth() / 2) + (self:GetWidth() / 3)

            self:ClearAllPoints()
            self:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
        end)
    end)
    minimapButton:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        if FMA.db then
            local xpos, ypos = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local cx, cy = Minimap:GetCenter()
            local dx, dy = (xpos / scale) - cx, (ypos / scale) - cy
            FMA.db.minimapAngle = math.atan2(dy, dx)
        end
    end)

    self.MinimapButton = minimapButton
    self:LoadMinimapPosition()
end

function FMA.HUD:LoadMinimapPosition()
    local btn = self.MinimapButton
    if not btn or not Minimap then return end
    local angle = (FMA.db and FMA.db.minimapAngle) or 2.45
    local radius = (Minimap:GetWidth() / 2) + (btn:GetWidth() / 3)
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

----------------------------------------------------
-- 2. Modern Interactive Bait & Lure Picker Drawer (Secure Icon Rows)
----------------------------------------------------
function FMA.HUD:CreateBaitMenu()
    if self.BaitMenu then return end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local menu = CreateFrame("Frame", "ForeverMotionAnglerBaitMenu", UIParent, template)
    menu:SetSize(330, 190)
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel(50)
    ApplyModernPanel(menu, 0.04, 0.06, 0.09, 0.98, 0.20, 0.70, 0.90, 0.98)
    menu:Hide()

    local accent = menu:CreateTexture(nil, "OVERLAY")
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT", menu, "TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -1, -1)
    accent:SetColorTexture(0.15, 0.80, 0.95, 0.95)

    local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -9)
    title:SetText(InlineIcon(ICONS.HookBait, 15) .. " |cff00ccffSelect & Apply Bait from Bags|r")
    menu.Title = title

    local sub = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
    sub:SetText("|cff99bbccClick any bait below to select & apply it to your rod:|r")
    menu.Sub = sub

    menu.Rows = {}
    for i = 1, 8 do
        local rowTemplate = BackdropTemplateMixin and "SecureActionButtonTemplate, BackdropTemplate" or "SecureActionButtonTemplate"
        local row = CreateFrame("Button", "FMA_BaitMenuRow" .. i, menu, rowTemplate)
        row:RegisterForClicks("AnyDown", "AnyUp")
        row:SetAttribute("useOnKeyDown", false)
        row:SetSize(310, 26)
        row:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, -38 - (i - 1) * 28)
        ApplyModernPanel(row, 0.08, 0.11, 0.16, 0.94, 0.18, 0.28, 0.40, 0.85)

        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
        hl:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(0.20, 0.70, 0.95, 0.25)

        local iconBorder = row:CreateTexture(nil, "BORDER")
        iconBorder:SetSize(22, 22)
        iconBorder:SetPoint("LEFT", row, "LEFT", 4, 0)
        iconBorder:SetColorTexture(0.02, 0.03, 0.05, 1.0)

        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("CENTER", iconBorder, "CENTER", 0, 0)
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        row.Icon = icon

        local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("LEFT", iconBorder, "RIGHT", 7, 0)
        label:SetJustifyH("LEFT")
        row.Label = label

        local badge = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        badge:SetPoint("RIGHT", row, "RIGHT", -7, 0)
        badge:SetJustifyH("RIGHT")
        row.Badge = badge

        row:HookScript("OnClick", function(self)
            if self.lureItemID then
                if self.isFoodConsumable then
                    FMA:Print(string.format("Consuming Fishing Food/Drink: |cff00ff96%s (+%d Fishing)|r...", tostring(self.lureName), self.lureBonus or 0))
                else
                    FMA:SetSelectedLure(self.lureItemID)
                    if not FMA.State.hasPoleEquipped then
                        FMA:Print(string.format("Selected bait: |cff00ff96%s (+%d)|r. Equip your Fishing Pole to apply it!", tostring(self.lureName), self.lureBonus or 0))
                    else
                        FMA:Print(string.format("Applying |cff00ff96%s (+%d Fishing)|r to your Fishing Pole...", tostring(self.lureName), self.lureBonus or 0))
                    end
                end
            end
            menu:Hide()
        end)

        menu.Rows[i] = row
    end

    self.BaitMenu = menu
end

function FMA.HUD:ToggleBaitMenu(anchorFrame)
    if InCombatLockdown and InCombatLockdown() then
        FMA:Print("Cannot open Bait Picker during combat.")
        return
    end
    if not self.BaitMenu then
        self:CreateBaitMenu()
    end
    local menu = self.BaitMenu
    if menu:IsShown() and menu.anchorFrame == anchorFrame then
        menu:Hide()
        return
    end

    local allLures = FMA:FindAllLuresInBags()
    local allFoods = FMA:FindFishingFoodInBags()
    local combinedItems = {}
    for _, lure in ipairs(allLures) do
        table.insert(combinedItems, lure)
    end
    for _, food in ipairs(allFoods) do
        table.insert(combinedItems, food)
    end

    if #combinedItems == 0 then
        FMA:Print("No fishing baits, lures, or fishing food found in your bags!")
        menu:Hide()
        return
    end

    local eval = FMA:EvaluatePoolFishability(FMA.State.detectedPoolName)
    local selectedLure = FMA:GetSelectedOrBestLureInBags()

    menu.anchorFrame = anchorFrame
    menu:ClearAllPoints()
    menu:SetPoint("TOP", anchorFrame or self.Frame, "BOTTOM", 0, -4)

    for i = 1, 8 do
        local row = menu.Rows[i]
        local item = combinedItems[i]
        if item then
            row.lureItemID = item.itemID
            row.lureName = item.name
            row.lureBonus = item.bonus
            row.isFoodConsumable = item.isFood and true or false
            row.Icon:SetTexture(item.icon or ICONS.BaubleBait)

            local isSelected = (not item.isFood) and selectedLure and (selectedLure.itemID == item.itemID)
            if isSelected then
                ApplyModernPanel(row, 0.06, 0.22, 0.17, 0.96, 0.18, 0.85, 0.55, 0.95)
            elseif item.isFood then
                ApplyModernPanel(row, 0.14, 0.10, 0.05, 0.94, 0.70, 0.50, 0.20, 0.88)
            else
                ApplyModernPanel(row, 0.08, 0.11, 0.16, 0.94, 0.18, 0.28, 0.40, 0.85)
            end

            local prefix = isSelected and "|cff00ff88> |r" or (item.isFood and "|cffffcc44[Food] |r" or "")
            row.Label:SetText(string.format("%s%s |cff55ff88(+%d)|r |cffaaaaaa[x%d]|r", prefix, item.name, item.bonus, item.count))

            local currentBuffBonus = (eval.activeBreakdown and eval.activeBreakdown.buffBonus) or 0
            local projectedSkill
            if item.isFood then
                projectedSkill = eval.skillWithPole - currentBuffBonus + item.bonus
            else
                projectedSkill = eval.baseSkill + eval.totalGearBonus + item.bonus + currentBuffBonus
            end
            local projectedPct = FMA:CalculateCatchChancePercent(projectedSkill, eval.minSkill, eval.optimalSkill)
            if projectedSkill >= eval.optimalSkill then
                row.Badge:SetText(string.format("|cff00ff88-> %d (100%% Catch)|r", projectedSkill))
            elseif projectedSkill >= eval.minSkill then
                row.Badge:SetText(string.format("|cffffd100-> %d (%d%% Catch)|r", projectedSkill, projectedPct))
            else
                row.Badge:SetText(string.format("|cffff5555-> %d (0%% - Need %d)|r", projectedSkill, eval.minSkill))
            end

            FMA.Secure:ConfigureBaitMacroOnButton(row, item.itemID, item.isFood)
            row:Show()
        else
            row.lureItemID = nil
            row.isFoodConsumable = false
            FMA.Secure:ConfigureBaitMacroOnButton(row, nil, false)
            row:Hide()
        end
    end

    local count = math.min(#combinedItems, 8)
    menu:SetHeight(44 + count * 28)
    menu:Show()
end

function FMA.HUD:HideBaitMenu()
    if self.BaitMenu and self.BaitMenu:IsShown() then
        self.BaitMenu:Hide()
    end
end

----------------------------------------------------
-- 3. Modern Fishing Pool Proximity Alert Banner (With Framed Icon & Iconized Bait Cards)
----------------------------------------------------
function FMA.HUD:CreatePoolAlertFrame()
    if self.AlertFrame then return end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local alert = CreateFrame("Frame", "ForeverMotionAnglerAlertFrame", UIParent, template)
    alert:SetSize(456, 146)
    alert:SetPoint("TOP", UIParent, "TOP", 0, -335)
    alert:SetFrameStrata("HIGH")
    alert:SetFrameLevel(35)
    alert:SetClampedToScreen(true)
    alert:SetMovable(true)
    alert:EnableMouse(true)
    alert:RegisterForDrag("LeftButton")
    alert:SetScript("OnDragStart", alert.StartMoving)
    alert:SetScript("OnDragStop", alert.StopMovingOrSizing)
    ApplyModernPanel(alert, 0.04, 0.08, 0.12, 0.96, 0.15, 0.85, 0.70, 0.98)
    alert:Hide()

    -- Top Accent Strip
    local accent = alert:CreateTexture(nil, "OVERLAY")
    accent:SetHeight(2)
    accent:SetPoint("TOPLEFT", alert, "TOPLEFT", 1, -1)
    accent:SetPoint("TOPRIGHT", alert, "TOPRIGHT", -1, -1)
    accent:SetColorTexture(0.10, 0.95, 0.70, 0.95)
    alert.TopAccent = accent

    -- Large Framed Pool Icon
    local iconBorder = alert:CreateTexture(nil, "BORDER")
    iconBorder:SetSize(34, 34)
    iconBorder:SetPoint("TOPLEFT", alert, "TOPLEFT", 10, -10)
    iconBorder:SetColorTexture(0.02, 0.03, 0.05, 1.0)

    local icon = alert:CreateTexture(nil, "ARTWORK")
    icon:SetSize(32, 32)
    icon:SetPoint("CENTER", iconBorder, "CENTER", 0, 0)
    icon:SetTexture(ICONS.PoolSchool)
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    alert.PoolIcon = icon

    local header = alert:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    header:SetPoint("TOPLEFT", iconBorder, "TOPRIGHT", 10, -2)
    header:SetPoint("RIGHT", alert, "RIGHT", -12, 0)
    header:SetJustifyH("LEFT")
    header:SetWordWrap(false)
    header:SetText("|cff00ffccFishing Pool Detected Nearby!|r")
    alert.HeaderText = header

    local levelText = alert:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    levelText:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -6)
    levelText:SetPoint("RIGHT", alert, "RIGHT", -12, 0)
    levelText:SetJustifyH("LEFT")
    levelText:SetWordWrap(false)
    levelText:SetText("Checking pool level...")
    alert.LevelText = levelText

    -- Iconized Bait Choice Cards Row
    local baitLabel = alert:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    baitLabel:SetPoint("TOPLEFT", alert, "TOPLEFT", 12, -64)
    baitLabel:SetText(InlineIcon(ICONS.HookBait, 13) .. " |cff88ccffBaits:|r")
    alert.BaitLabel = baitLabel

    alert.BaitChoiceButtons = {}
    for i = 1, 4 do
        local bBtn = CreateFrame("Button", "FMA_AlertBaitChoice" .. i, alert, template)
        bBtn:SetSize(88, 22)
        bBtn:SetPoint("LEFT", baitLabel, "RIGHT", 6 + (i - 1) * 92, 0)
        ApplyModernPanel(bBtn, 0.08, 0.13, 0.19, 0.92, 0.22, 0.38, 0.52, 0.85)

        local bIcon = bBtn:CreateTexture(nil, "ARTWORK")
        bIcon:SetSize(15, 15)
        bIcon:SetPoint("LEFT", bBtn, "LEFT", 4, 0)
        bIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        bBtn.Icon = bIcon

        local bTxt = bBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        bTxt:SetPoint("LEFT", bIcon, "RIGHT", 4, 0)
        bTxt:SetPoint("RIGHT", bBtn, "RIGHT", -3, 0)
        bTxt:SetJustifyH("CENTER")
        bBtn.Text = bTxt

        bBtn:SetScript("OnClick", function(self)
            if self.lureItemID then
                FMA:SetSelectedLure(self.lureItemID)
                FMA.HUD:RefreshPoolAlertContents()
            end
        end)
        bBtn:SetScript("OnEnter", function(self)
            if not self.lureData then return end
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(InlineIcon(self.lureData.icon, 15) .. " " .. self.lureData.name, 0, 0.85, 1)
            GameTooltip:AddLine(string.format("+%d Fishing Skill (%d in bags)", self.lureData.bonus, self.lureData.count), 0.3, 1, 0.5)
            GameTooltip:AddLine("Click to select this bait for your rod.", 1, 1, 1)
            GameTooltip:Show()
        end)
        bBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

        alert.BaitChoiceButtons[i] = bBtn
    end

    -- Modern Icon Action Buttons on Alert Banner
    local equipBtn = CreateModernIconButton("FMA_AlertEquipButton", alert, 212, 28, ICONS.FishingPole, "Equip Rod & Start Fishing", false)
    equipBtn:SetPoint("BOTTOMLEFT", alert, "BOTTOMLEFT", 12, 12)
    equipBtn:SetModernStyle("GREEN")
    equipBtn:SetScript("OnClick", function()
        alert:Hide()
        if not FMA.State.isFishingModeActive then
            FMA:EquipPoleAndStartFishing()
        end
    end)
    alert.EquipButton = equipBtn

    local pickBaitBtn = CreateModernIconButton("FMA_AlertPickBaitButton", alert, 114, 28, ICONS.HookBait, "Bait List >", false)
    pickBaitBtn:SetPoint("LEFT", equipBtn, "RIGHT", 8, 0)
    pickBaitBtn:SetModernStyle("CYAN")
    pickBaitBtn:SetScript("OnClick", function(self)
        FMA.HUD:ToggleBaitMenu(self)
    end)
    alert.PickBaitButton = pickBaitBtn

    local dismissBtn = CreateModernIconButton("FMA_AlertDismissButton", alert, 98, 28, ICONS.PoolAlert, "Dismiss 30s", false)
    dismissBtn:SetPoint("BOTTOMRIGHT", alert, "BOTTOMRIGHT", -12, 12)
    dismissBtn:SetScript("OnClick", function()
        FMA:SnoozePoolAlert(30)
    end)
    alert.DismissButton = dismissBtn

    self.AlertFrame = alert
end

function FMA.HUD:RefreshPoolAlertContents()
    local alert = self.AlertFrame
    if not alert then return end

    local poolName = FMA.State.detectedPoolName or "Fishing Pool"
    local eval = FMA:EvaluatePoolFishability(poolName)
    local selectedLure, allLures = FMA:GetSelectedOrBestLureInBags()

    local gearBadge = ""
    if eval.bagGearUpgrades and #eval.bagGearUpgrades > 0 then
        gearBadge = string.format("  %s |cff55ff88+%d Gear|r", InlineIcon(ICONS.GlovesGear, 13), eval.armorBonus or 0)
    end
    alert.HeaderText:SetText(string.format("|cff00ffccPool Nearby: %s|r%s", tostring(poolName), gearBadge))
    alert.LevelText:SetText(eval.summaryText)

    if eval.status == "OPTIMAL" then
        ApplyModernPanel(alert, 0.04, 0.11, 0.09, 0.96, 0.15, 0.88, 0.52, 0.98)
        alert.TopAccent:SetColorTexture(0.15, 0.92, 0.55, 0.98)
    elseif eval.status == "FISHABLE" then
        ApplyModernPanel(alert, 0.08, 0.09, 0.04, 0.96, 0.85, 0.72, 0.18, 0.98)
        alert.TopAccent:SetColorTexture(0.95, 0.80, 0.20, 0.98)
    elseif eval.status == "NEEDS_BAIT" then
        ApplyModernPanel(alert, 0.12, 0.07, 0.04, 0.96, 0.95, 0.55, 0.15, 0.98)
        alert.TopAccent:SetColorTexture(0.98, 0.55, 0.15, 0.98)
        if eval.recommendedBait and (not FMA.db or not FMA.db.selectedLureID) then
            selectedLure = eval.recommendedBait
        end
    else
        ApplyModernPanel(alert, 0.13, 0.05, 0.05, 0.96, 0.90, 0.25, 0.25, 0.98)
        alert.TopAccent:SetColorTexture(0.95, 0.25, 0.25, 0.98)
    end

    if #allLures > 0 then
        alert.BaitLabel:SetText(InlineIcon(ICONS.HookBait, 13) .. " |cff88ccffBaits:|r")
        alert.PickBaitButton:SetButtonEnabled(true)
        alert.PickBaitButton:SetModernStyle("CYAN")
    else
        alert.BaitLabel:SetText(InlineIcon(ICONS.HookBait, 13) .. " |cff999999No Baits|r")
        alert.PickBaitButton:SetButtonEnabled(false)
    end

    for i = 1, 4 do
        local bBtn = alert.BaitChoiceButtons[i]
        local lure = allLures[i]
        if lure then
            bBtn.lureItemID = lure.itemID
            bBtn.lureData = lure
            bBtn.Icon:SetTexture(lure.icon or ICONS.BaubleBait)
            local isSel = selectedLure and (selectedLure.itemID == lure.itemID)
            if isSel then
                bBtn.Text:SetText(string.format("|cff00ff88+%d (x%d)|r", lure.bonus, lure.count))
                ApplyModernPanel(bBtn, 0.06, 0.26, 0.18, 0.96, 0.20, 0.92, 0.58, 0.98)
            else
                bBtn.Text:SetText(string.format("+%d (x%d)", lure.bonus, lure.count))
                ApplyModernPanel(bBtn, 0.08, 0.12, 0.17, 0.90, 0.22, 0.36, 0.50, 0.80)
            end
            bBtn:Show()
        else
            bBtn.lureItemID = nil
            bBtn.lureData = nil
            bBtn:Hide()
        end
    end

    local bagPole = eval.bagPole
    local poleIcon = (FMA.State.hasPoleEquipped and FMA:GetItemIconSafe(FMA.State.poleItemID, ICONS.FishingPole))
        or (bagPole and FMA:GetItemIconSafe(bagPole.itemID, ICONS.FishingPole))
        or ICONS.FishingPole
    alert.EquipButton:SetButtonIcon(poleIcon)
    if FMA.State.isFishingModeActive then
        alert.EquipButton:SetButtonText("Fishing Mode Active (Fish Pool)")
        alert.EquipButton:SetButtonEnabled(true)
        alert.EquipButton:SetModernStyle("GREEN")
    elseif FMA.State.hasPoleEquipped then
        alert.EquipButton:SetButtonText("Start Fishing (Lock View)")
        alert.EquipButton:SetButtonEnabled(true)
        alert.EquipButton:SetModernStyle("GREEN")
    elseif bagPole then
        if eval.bagGearUpgrades and #eval.bagGearUpgrades > 0 then
            alert.EquipButton:SetButtonText("Equip Rod + Gear & Fish")
        else
            alert.EquipButton:SetButtonText("Equip Rod & Start Fishing")
        end
        alert.EquipButton:SetButtonEnabled(true)
        alert.EquipButton:SetModernStyle("GREEN")
    else
        alert.EquipButton:SetButtonText("No Fishing Pole in Bags")
        alert.EquipButton:SetButtonEnabled(false)
    end
end

function FMA.HUD:ShowPoolAlert(poolName, bagPole)
    if not self.AlertFrame then
        self:CreatePoolAlertFrame()
    end
    local alert = self.AlertFrame
    if not alert then return end

    self:RefreshPoolAlertContents()

    if not alert:IsShown() then
        alert:Show()
        if PlaySound then
            pcall(PlaySound, 8960)
        end
    end
end

function FMA.HUD:HidePoolAlert()
    if self.AlertFrame and self.AlertFrame:IsShown() then
        self.AlertFrame:Hide()
    end
end

----------------------------------------------------
-- 4. Modern On-Screen Angler HUD Frame & Icon Controls
----------------------------------------------------
function FMA.HUD:Init()
    self:CreateMinimapButton()
    self:CreateBaitMenu()
    self:CreatePoolAlertFrame()
    if self.Frame then return end

    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local hud = CreateFrame("Frame", "ForeverMotionAnglerHUD", UIParent, template)
    hud:SetSize(456, 226)
    hud:SetFrameStrata("MEDIUM")
    hud:SetFrameLevel(20)
    hud:SetClampedToScreen(true)
    hud:SetMovable(true)
    hud:EnableMouse(true)
    hud:RegisterForDrag("LeftButton")

    ApplyModernPanel(hud, 0.04, 0.06, 0.09, 0.95, 0.18, 0.55, 0.72, 0.92)

    -- 2px Top Accent Glow Bar (Color changes dynamically with HUD state!)
    local topAccent = hud:CreateTexture(nil, "OVERLAY")
    topAccent:SetHeight(2)
    topAccent:SetPoint("TOPLEFT", hud, "TOPLEFT", 1, -1)
    topAccent:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -1, -1)
    topAccent:SetColorTexture(0.10, 0.85, 0.70, 0.95)
    hud.TopAccent = topAccent

    hud:SetScript("OnDragStart", function(f)
        f:StartMoving()
    end)
    hud:SetScript("OnDragStop", function(f)
        f:StopMovingOrSizing()
        FMA.HUD:SavePosition()
    end)

    -- 1. Top Header Bar: Framed Rod Icon + Title + Status Pill + Iconized Session Stats Badge
    local iconBorder = hud:CreateTexture(nil, "BORDER")
    iconBorder:SetSize(24, 24)
    iconBorder:SetPoint("TOPLEFT", hud, "TOPLEFT", 12, -10)
    iconBorder:SetColorTexture(0.02, 0.03, 0.05, 1.0)

    local iconTex = hud:CreateTexture(nil, "ARTWORK")
    iconTex:SetSize(22, 22)
    iconTex:SetPoint("CENTER", iconBorder, "CENTER", 0, 0)
    iconTex:SetTexture(ICONS.FishingPole)
    iconTex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    hud.Icon = iconTex

    local titleText = hud:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("LEFT", iconBorder, "RIGHT", 8, 0)
    titleText:SetText("|cff00ccffForever Motion Angler|r")
    hud.TitleText = titleText

    local statsBtn = CreateFrame("Button", nil, hud, template)
    statsBtn:SetSize(162, 22)
    statsBtn:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -12, -11)
    ApplyModernPanel(statsBtn, 0.07, 0.11, 0.16, 0.92, 0.18, 0.32, 0.45, 0.80)

    local statsText = statsBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    statsText:SetPoint("CENTER", statsBtn, "CENTER", 0, 0)
    statsText:SetText(string.format("%s |cff55ff880|r   %s |cff88ccff0|r", InlineIcon(ICONS.FishCatch, 13), InlineIcon(ICONS.FishingSkill, 13)))
    hud.StatsText = statsText

    -- Subtle Header Divider Line
    local headerDiv = hud:CreateTexture(nil, "ARTWORK")
    headerDiv:SetHeight(1)
    headerDiv:SetPoint("TOPLEFT", hud, "TOPLEFT", 12, -39)
    headerDiv:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -12, -39)
    headerDiv:SetColorTexture(0.18, 0.30, 0.42, 0.45)

    statsBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.FishCatch, 15) .. " Session Fishing Summary", 0, 0.85, 1)
        PopulateCatchLedgerTooltip()
        GameTooltip:Show()
    end)
    statsBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- 2. Primary Status Banner & Iconized Controls Hint Subtitle
    local statusText = hud:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    statusText:SetPoint("TOP", hud, "TOP", 0, -47)
    statusText:SetText("FISHING MODE: STANDBY")
    hud.StatusText = statusText

    local subText = hud:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    subText:SetPoint("TOP", statusText, "BOTTOM", 0, -6)
    subText:SetText("Position your camera, then click 'Start Fishing' to lock view.")
    hud.SubText = subText

    -- 3. Modern Inset Info Dashboard Card (Location & Open Water % + Iconized Skill Breakdown & 3 Landing Zone Badges)
    local dashCard = CreateFrame("Button", nil, hud, template)
    dashCard:SetSize(432, 48)
    dashCard:SetPoint("TOP", hud, "TOP", 0, -86)
    ApplyModernPanel(dashCard, 0.02, 0.04, 0.06, 0.92, 0.15, 0.26, 0.36, 0.85)
    hud.DashboardCard = dashCard

    local dashDiv = dashCard:CreateTexture(nil, "ARTWORK")
    dashDiv:SetHeight(1)
    dashDiv:SetPoint("LEFT", dashCard, "LEFT", 10, 0)
    dashDiv:SetPoint("RIGHT", dashCard, "RIGHT", -10, 0)
    dashDiv:SetColorTexture(0.15, 0.25, 0.35, 0.35)

    local locationWaterText = dashCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    locationWaterText:SetPoint("TOPLEFT", dashCard, "TOPLEFT", 8, -7)
    locationWaterText:SetPoint("TOPRIGHT", dashCard, "TOPRIGHT", -8, -7)
    locationWaterText:SetJustifyH("CENTER")
    locationWaterText:SetText("Location: Checking Open Water / River Fishing %...")
    hud.LocationWaterText = locationWaterText

    local poolLevelText = dashCard:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    poolLevelText:SetPoint("BOTTOMLEFT", dashCard, "BOTTOMLEFT", 8, 7)
    poolLevelText:SetPoint("BOTTOMRIGHT", dashCard, "BOTTOMRIGHT", -8, 7)
    poolLevelText:SetJustifyH("CENTER")
    poolLevelText:SetText("Checking Fishing Skill & Applied Effects...")
    hud.PoolLevelText = poolLevelText

    dashCard:SetScript("OnEnter", function(self)
        local openEval = FMA:EvaluatePoolFishability(nil)
        local poolEval = FMA.State.detectedPoolName and FMA:EvaluatePoolFishability(FMA.State.detectedPoolName) or nil
        local b = openEval.activeBreakdown or {}
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.MapLocation, 15) .. " Location, Open Water & Pool Fishing Check", 0, 0.85, 1)
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.MapLocation, 13) .. " Current Location:",
            "|cffffffff" .. tostring(openEval.locationDisplay) .. "|r",
            0.7, 0.85, 1, 1, 1, 1
        )
        GameTooltip:AddDoubleLine(
            InlineIcon(ICONS.OpenWater, 13) .. " " .. tostring(openEval.waterType or "Open Water / River") .. " Catch %:",
            string.format("|cff%s%d%%|r (Req %d / 100%% at %d)", openEval.colorHex or "00ff88", openEval.readyCatchPct or 0, openEval.minSkill or 1, openEval.optimalSkill or 75),
            0.7, 0.85, 1, 1, 1, 1
        )
        if poolEval then
            GameTooltip:AddLine(" ")
            GameTooltip:AddDoubleLine(
                InlineIcon(ICONS.PoolSchool, 13) .. " Detected Pool:",
                "|cff00ffcc" .. tostring(FMA.State.detectedPoolName) .. "|r",
                0.7, 0.85, 1, 1, 1, 1
            )
            GameTooltip:AddDoubleLine(
                InlineIcon(ICONS.FishCatch, 13) .. " Pool Catch Success %:",
                string.format("|cff%s%d%%|r (Req %d / 100%% at %d)", poolEval.colorHex or "00ff88", poolEval.readyCatchPct or 0, poolEval.minSkill or 1, poolEval.optimalSkill or 75),
                0.7, 0.85, 1, 1, 1, 1
            )
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(string.format("Applied Effects Breakdown (Effective Skill: %d):", openEval.skillWithPole or 0), 0.4, 0.9, 1.0)
        GameTooltip:AddDoubleLine(InlineIcon(ICONS.FishingSkill, 13) .. " Base Fishing Skill:", tostring(openEval.baseSkill), 0.8, 0.85, 0.9, 1, 1, 1)
        GameTooltip:AddDoubleLine(InlineIcon(ICONS.FishingPole, 13) .. " Fishing Pole Bonus:", string.format("+%d", openEval.poleBonus or 0), 0.8, 0.85, 0.9, 0.3, 1, 0.5)
        GameTooltip:AddDoubleLine(InlineIcon(ICONS.GlovesGear, 13) .. " Enchanted Armor / Gear:", string.format("+%d", openEval.armorBonus or 0), 0.8, 0.85, 0.9, 0.3, 1, 0.5)
        if b.hasLure then
            GameTooltip:AddDoubleLine(InlineIcon(ICONS.HookBait, 13) .. " Active Lure:", string.format("+%d (%s left)", b.lureBonus or 0, FormatDuration(b.lureRemainingSec or 0)), 0.8, 0.85, 0.9, 0, 1, 0.8)
        else
            GameTooltip:AddDoubleLine(InlineIcon(ICONS.HookBait, 13) .. " Active Lure:", "|cff999999None Applied|r", 0.8, 0.85, 0.9, 1, 1, 1)
        end
        if b.foodBuffs and #b.foodBuffs > 0 then
            for _, fb in ipairs(b.foodBuffs) do
                local remStr = (fb.remainingSec and fb.remainingSec > 0) and (" (" .. FormatDuration(fb.remainingSec) .. " left)") or ""
                GameTooltip:AddDoubleLine(
                    InlineIcon(fb.icon or ICONS.BuffDrink, 13) .. " " .. tostring(fb.name) .. " (Food/Buff):",
                    string.format("+%d%s", fb.bonus or 0, remStr),
                    0.8, 0.85, 0.9, 0.3, 1, 0.5
                )
            end
        elseif (b.buffBonus or 0) > 0 then
            GameTooltip:AddDoubleLine(InlineIcon(ICONS.BuffDrink, 13) .. " Active Food / Fishing Buffs:", string.format("+%d", b.buffBonus), 0.8, 0.85, 0.9, 0.3, 1, 0.5)
        else
            local bagFoods = FMA:FindFishingFoodInBags()
            if bagFoods and #bagFoods > 0 then
                GameTooltip:AddDoubleLine(
                    InlineIcon(bagFoods[1].icon or ICONS.BuffDrink, 13) .. " Food in Bag (" .. tostring(bagFoods[1].name) .. "):",
                    string.format("|cffffd100+%d Available (x%d)|r", bagFoods[1].bonus, bagFoods[1].count),
                    0.8, 0.85, 0.9, 1, 1, 1
                )
            else
                GameTooltip:AddDoubleLine(InlineIcon(ICONS.BuffDrink, 13) .. " Active Food / Drink Buff:", "|cff999999None Active|r", 0.8, 0.85, 0.9, 1, 1, 1)
            end
        end
        if openEval.bagGearUpgrades and #openEval.bagGearUpgrades > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Fishing-Enchanted Gear Ready in Bags:", 0.3, 1.0, 0.6)
            for _, item in ipairs(openEval.bagGearUpgrades) do
                local gIcon = FMA:GetItemIconSafe(item.itemID, ICONS.GlovesGear)
                GameTooltip:AddDoubleLine(string.format("%s %s (%s)", InlineIcon(gIcon, 13), item.name, item.slotLabel), string.format("+%d Fishing", item.bonus), 1, 1, 1, 0.3, 1, 0.5)
            end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine((poolEval and poolEval.detailText) or openEval.detailText, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    dashCard:SetScript("OnLeave", function() GameTooltip:Hide() end)

    -- 4. Modern Sleek Live Channel Progress Bar
    local barBg = CreateFrame("Frame", nil, hud, template)
    barBg:SetSize(432, 18)
    barBg:SetPoint("TOP", hud, "TOP", 0, -142)
    ApplyModernPanel(barBg, 0.02, 0.03, 0.05, 0.94, 0.16, 0.30, 0.42, 0.85)

    local bar = CreateFrame("StatusBar", nil, barBg)
    bar:SetPoint("TOPLEFT", barBg, "TOPLEFT", 1, -1)
    bar:SetPoint("BOTTOMRIGHT", barBg, "BOTTOMRIGHT", -1, 1)
    bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
    bar:SetStatusBarColor(0.05, 0.72, 0.92, 0.90)
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)

    local barText = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    barText:SetPoint("CENTER", bar, "CENTER", 0, 0)
    barText:SetText("Ready")

    hud.ChannelBarBg = barBg
    hud.ChannelBar = bar
    hud.ChannelBarText = barText

    -- 5. Modern Icon Action Buttons Row: [Start/Stop (& Revert Gear)] + [Apply Selected Bait] + [Bait (N) >]
    local toggleBtn = CreateModernIconButton("FMA_HUDToggleButton", hud, 194, 28, ICONS.FishingSkill, "Start Fishing (Lock View)", false)
    toggleBtn:SetPoint("TOPLEFT", hud, "TOPLEFT", 12, -168)
    toggleBtn:SetScript("OnClick", function()
        if InCombatLockdown and InCombatLockdown() then
            FMA:Print("Cannot toggle Fishing Mode during combat.")
            return
        end
        if not FMA.State.hasPoleEquipped then
            FMA:EquipPoleAndStartFishing()
        else
            FMA:ToggleFishingMode()
        end
    end)
    toggleBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.FishingSkill, 15) .. " Fishing Mode & Camera View Lock", 0, 0.85, 1)
        if FMA.State.isFishingModeActive then
            GameTooltip:AddLine("Click to STOP Fishing Mode, unlock your camera view, and restore your previous weapons & armor (if Gear Revert is ON).", 1, 0.82, 0, true)
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("While Locked:", 0.6, 0.9, 1)
            GameTooltip:AddLine(InlineIcon(ICONS.FishingSkill, 13) .. " Left-Click: Cast Fishing", 1, 1, 1)
            GameTooltip:AddLine(InlineIcon(ICONS.HookBait, 13) .. " Right-Click: Reel Bobber (No-Aim Soft-Target)", 1, 1, 1)
            GameTooltip:AddLine(InlineIcon(ICONS.BaubleBait, 13) .. " Alt + Left-Click: Apply Selected Bait", 1, 1, 1)
            GameTooltip:AddLine(InlineIcon(ICONS.PoolAlert, 13) .. " Shift + Left/Right Drag: Rotate Camera", 0.8, 0.8, 0.8)
        elseif FMA.State.hasPoleEquipped then
            GameTooltip:AddLine("Click to START Fishing Mode (and auto-equip any Fishing-enchanted Gloves/Hat/Boots found in your bags).", 0.3, 1, 0.5, true)
        else
            GameTooltip:AddLine("Click to equip your best Fishing Pole + any Fishing-enchanted gear (Gloves, Hat, Boots) from bags, save your combat gear, and engage Fishing Mode!", 0.3, 1, 0.5, true)
        end
        GameTooltip:Show()
    end)
    toggleBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hud.ToggleButton = toggleBtn

    -- Combat-Safe Secure Weapon Restore Button
    local restoreGearBtn = CreateModernIconButton("FMA_RestoreGearButton", hud, 194, 28, ICONS.CombatWeapon, "Equip Combat Weapons!", true)
    restoreGearBtn:RegisterForClicks("AnyDown", "AnyUp")
    restoreGearBtn:SetAttribute("useOnKeyDown", false)
    restoreGearBtn:SetPoint("TOPLEFT", hud, "TOPLEFT", 12, -168)
    restoreGearBtn:SetModernStyle("RED")
    restoreGearBtn:Hide()
    restoreGearBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.CombatWeapon, 15) .. " Emergency Combat Weapon Swap", 1, 0.3, 0.3)
        GameTooltip:AddLine("Executes a secure /equipslot 16 & 17 macro to swap from your Fishing Pole back to your saved Main-Hand and Off-Hand combat weapons even during combat!", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    restoreGearBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hud.RestoreGearButton = restoreGearBtn
    FMA.Secure.RestoreGearButton = restoreGearBtn
    FMA.Secure:UpdateRestoreGearButton()

    -- Secure 1-Click Bait Applicator (& Right-Click Clam Opener) Button
    local lureBtn = CreateModernIconButton("FMA_LureButton", hud, 158, 28, ICONS.BaubleBait, "Bait: Checking...", true)
    lureBtn:RegisterForClicks("AnyDown", "AnyUp")
    lureBtn:SetAttribute("useOnKeyDown", false)
    lureBtn:SetPoint("LEFT", toggleBtn, "RIGHT", 7, 0)
    lureBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.HookBait, 15) .. " 1-Click Bait Applicator & Clam Opener", 0, 0.85, 1)
        local hasLure, remSec = FMA:GetActiveLureInfo()
        if hasLure then
            GameTooltip:AddLine("Active Bait Remaining: " .. FormatDuration(remSec), 0.2, 1, 0.4)
        else
            GameTooltip:AddLine("No active bait/lure on your Fishing Pole.", 1, 0.6, 0.2)
        end
        local selectedLure, allLures = FMA:GetSelectedOrBestLureInBags()
        if selectedLure then
            GameTooltip:AddLine(string.format("%s Left-Click (or Alt+Left-Click): Apply %s (+%d Fishing, %d in bags).", InlineIcon(selectedLure.icon, 13), selectedLure.name, selectedLure.bonus, selectedLure.count), 1, 1, 1, true)
            if #allLures > 1 then
                GameTooltip:AddLine(string.format("Click 'Bait >' next to this button to choose from %d different baits in your bags!", #allLures), 0.4, 0.9, 1.0, true)
            end
        else
            GameTooltip:AddLine("No fishing baits/lures found in bags.", 0.7, 0.7, 0.7, true)
        end
        local openable = FMA:FindOpenableCatchInBags()
        if openable then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(string.format("%s Right-Click this button: Open %s (%d in bags)!", InlineIcon(ICONS.ClamShell, 13), openable.name, openable.count), 0.3, 1.0, 0.6, true)
        end
        GameTooltip:Show()
    end)
    lureBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hud.LureButton = lureBtn
    FMA.Secure.LureButton = lureBtn
    FMA.Secure:UpdateLureButton()

    -- Bait Picker Menu Button ("(N) >")
    local baitMenuBtn = CreateModernIconButton("FMA_BaitMenuToggleButton", hud, 66, 28, ICONS.HookBait, "(0) >", false)
    baitMenuBtn:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -12, -168)
    baitMenuBtn:SetScript("OnClick", function(self)
        FMA.HUD:ToggleBaitMenu(lureBtn)
    end)
    baitMenuBtn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(InlineIcon(ICONS.HookBait, 15) .. " Choose Bait from Bags", 0, 0.85, 1)
        local _, allLures = FMA:GetSelectedOrBestLureInBags()
        if #allLures > 0 then
            GameTooltip:AddLine("Available Baits in Your Bags:", 0.7, 0.9, 1)
            for _, lure in ipairs(allLures) do
                GameTooltip:AddDoubleLine(string.format("%s %s (+%d)", InlineIcon(lure.icon, 14), lure.name, lure.bonus), "x" .. tostring(lure.count), 1, 1, 1, 0.3, 1, 0.5)
            end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("Click to open the interactive Bait List and choose which bait to apply!", 0.3, 1, 0.5, true)
        else
            GameTooltip:AddLine("No fishing baits found in your bags.", 0.7, 0.7, 0.7)
        end
        GameTooltip:Show()
    end)
    baitMenuBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hud.BaitMenuButton = baitMenuBtn

    -- 6. Bottom Iconized Quick Option Pills: [Loot] [SFX] [Pools] [Gear] [Focus Cam]
    local function CreateOptionPill(name, width, xOffset, iconPath, labelPrefix, dbKey, tooltipTitle, tooltipDesc)
        local pill = CreateFrame("Button", name, hud, template)
        pill:SetSize(width, 20)
        pill:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", xOffset, 8)
        ApplyModernPanel(pill, 0.08, 0.12, 0.17, 0.92, 0.22, 0.36, 0.50, 0.85)

        local pIcon = pill:CreateTexture(nil, "ARTWORK")
        pIcon:SetSize(13, 13)
        pIcon:SetPoint("LEFT", pill, "LEFT", 5, 0)
        pIcon:SetTexture(iconPath)
        pIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        pill.Icon = pIcon

        local txt = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        txt:SetPoint("LEFT", pIcon, "RIGHT", 3, 0)
        txt:SetPoint("RIGHT", pill, "RIGHT", -3, 0)
        txt:SetJustifyH("CENTER")
        pill.Text = txt
        pill.LabelPrefix = labelPrefix
        pill.DBKey = dbKey
        pill.IconPath = iconPath

        pill:SetScript("OnClick", function()
            if not FMA.db then return end
            FMA.db[dbKey] = not FMA.db[dbKey]
            if FMA.State.isFishingModeActive and FMA.Secure and FMA.Secure.ApplyCVars then
                FMA.Secure:ApplyCVars()
            end
            if dbKey == "poolAlert" and not FMA.db.poolAlert then
                FMA.HUD:HidePoolAlert()
            end
            if dbKey == "focusOnBobber" and not FMA.db.focusOnBobber and FMA.ResetBobberCameraFocus then
                FMA:ResetBobberCameraFocus()
            end
            FMA.HUD:Refresh()
        end)
        pill:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(InlineIcon(iconPath, 15) .. " " .. tooltipTitle, 0, 0.85, 1)
            GameTooltip:AddLine(tooltipDesc, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return pill
    end

    hud.AutoLootPill = CreateOptionPill(
        "FMA_AutoLootPill", 82, 12, ICONS.AutoLoot, "Loot", "autoLoot",
        "Auto-Loot While Fishing",
        "Automatically enables Auto-Loot while Fishing Mode is engaged so reeling in a bobber immediately loots your catch. Restores your normal Auto-Loot setting when stopped."
    )
    hud.SoundBoostPill = CreateOptionPill(
        "FMA_SoundBoostPill", 82, 99, ICONS.SplashSound, "SFX", "soundBoost",
        "Splash Audio Booster",
        "Temporarily boosts Sound Effects to 100% and lowers background Music & Ambience while Fishing Mode is active so the bobber splash cue is loud and clear. Restores your original volume on stop."
    )
    hud.PoolAlertPill = CreateOptionPill(
        "FMA_PoolAlertPill", 82, 186, ICONS.PoolAlert, "Pools", "poolAlert",
        "Fishing Pool Proximity Alert",
        "Detects nearby Fishing Pools / Schools (via Soft-Target, 3D World hover, or Minimap node hover), checks if your Fishing skill is high enough for the pool, lets you choose a bait, and equips your rod + fishing-enchanted gear."
    )
    hud.RevertGearPill = CreateOptionPill(
        "FMA_RevertGearPill", 82, 273, ICONS.GearRevert, "Gear", "revertGear",
        "Auto-Revert Weapons & Enchanted Gear",
        "Automatically equips any Gloves/Hat/Boots in your bags with +Fishing Enchants when you equip your rod, remembers your combat Main-Hand, Off-Hand, and Armor slots, and restores them on stop or combat."
    )
    hud.FocusBobberPill = CreateOptionPill(
        "FMA_FocusBobberPill", 84, 360, ICONS.HookBait, "Focus", "focusOnBobber",
        "Focus on Bobber Camera Animation",
        "Slowly pans/zooms the camera closer toward the fishing bobber as your cast progresses, and immediately resets back to your original camera distance the moment you retract the fishing line."
    )

    -- 7. Periodic OnUpdate for Live Channel Progress Bar, Player Movement Check & Active Lure Countdown
    local elapsedAccum = 0
    local movementAccum = 0
    hud:SetScript("OnUpdate", function(self, elapsed)
        movementAccum = movementAccum + (elapsed or 0)
        if movementAccum >= 0.10 then
            local dt = movementAccum
            movementAccum = 0
            if FMA.CheckPlayerMovementState then
                FMA:CheckPlayerMovementState(dt)
            end
        end

        if FMA.State.isChannelingFishing then
            local now = GetTime and GetTime() or 0
            local startT = FMA.State.channelStartTime or now
            local endT = FMA.State.channelEndTime or (now + 1)
            local total = math.max(0.1, endT - startT)
            local rem = math.max(0, endT - now)
            local progress = math.min(1, math.max(0, (now - startT) / total))
            self.ChannelBar:SetValue(progress)
            self.ChannelBar:SetStatusBarColor(0.06, 0.78, 0.58, 0.95)
            self.ChannelBarText:SetText(string.format("%s Fishing... %.1fs (Right-Click on Splash!)", InlineIcon(ICONS.FishingSkill, 12), rem))

            if rem <= 0 then
                FMA.State.isChannelingFishing = false
                if FMA.ResetBobberCameraFocus then
                    FMA:ResetBobberCameraFocus()
                end
                FMA.HUD:Refresh()
            end
        end

        elapsedAccum = elapsedAccum + (elapsed or 0)
        if elapsedAccum >= 1.0 then
            elapsedAccum = 0
            FMA.HUD:UpdateLureStatusText()
        end
    end)

    self.Frame = hud
    self:RestorePosition()
    self:Refresh()
end

----------------------------------------------------
-- Position Persistence
----------------------------------------------------
function FMA.HUD:SavePosition()
    if not self.Frame or not FMA.db then return end
    local point, _, relativePoint, xOfs, yOfs = self.Frame:GetPoint()
    FMA.db.hudPos = {
        point = point or "TOP",
        relativePoint = relativePoint or "TOP",
        x = math.floor((xOfs or 0) + 0.5),
        y = math.floor((yOfs or -95) + 0.5),
    }
end

function FMA.HUD:RestorePosition()
    if not self.Frame then return end
    self.Frame:ClearAllPoints()
    local pos = FMA.db and FMA.db.hudPos
    if type(pos) == "table" and pos.point then
        self.Frame:SetPoint(pos.point, UIParent, pos.relativePoint or pos.point, pos.x or 0, pos.y or -95)
    else
        self.Frame:SetPoint("TOP", UIParent, "TOP", 0, -95)
    end
end

function FMA.HUD:ResetPosition()
    if FMA.db then
        FMA.db.hudPos = { point = "TOP", relativePoint = "TOP", x = 0, y = -95 }
    end
    self:RestorePosition()
end

----------------------------------------------------
-- HUD State Refresh
----------------------------------------------------
function FMA.HUD:UpdateLureStatusText()
    local hud = self.Frame
    if not hud or not hud.LureButton then return end

    local inCombat = InCombatLockdown and InCombatLockdown()
    local hasLure, remSec = FMA:GetActiveLureInfo()
    local selectedLure, allLures = FMA:GetSelectedOrBestLureInBags()
    local openable = FMA:FindOpenableCatchInBags()
    local clamSuffix = openable and string.format(" |cff66ffcc[x%d]|r", openable.count) or ""

    if hud.BaitMenuButton then
        hud.BaitMenuButton:SetButtonText(string.format("(%d) >", #allLures))
        hud.BaitMenuButton:SetButtonEnabled(not inCombat and #allLures > 0)
        if not inCombat and #allLures > 0 then
            hud.BaitMenuButton:SetModernStyle("CYAN")
        end
    end

    local lureIcon = (selectedLure and selectedLure.icon) or (openable and FMA:GetItemIconSafe(openable.itemID, ICONS.ClamShell)) or ICONS.BaubleBait
    hud.LureButton:SetButtonIcon(lureIcon)

    if hasLure then
        hud.LureButton:SetButtonText(string.format("|cff55ff88Bait (%s)|r%s", FormatDuration(remSec), clamSuffix))
        hud.LureButton:SetButtonEnabled(not inCombat and (selectedLure ~= nil or openable ~= nil))
        if not inCombat then hud.LureButton:SetModernStyle("GREEN") end
    elseif selectedLure then
        hud.LureButton:SetButtonText(string.format("Apply +%d (%d)%s", selectedLure.bonus, selectedLure.count, clamSuffix))
        hud.LureButton:SetButtonEnabled(not inCombat and (FMA.State.hasPoleEquipped or openable ~= nil))
        if not inCombat and FMA.State.hasPoleEquipped then hud.LureButton:SetModernStyle("CYAN") end
    elseif openable then
        hud.LureButton:SetButtonIcon(FMA:GetItemIconSafe(openable.itemID, ICONS.ClamShell))
        hud.LureButton:SetButtonText(string.format("|cff66ffccOpen Clam (%d)|r", openable.count))
        hud.LureButton:SetButtonEnabled(not inCombat)
        if not inCombat then hud.LureButton:SetModernStyle("CYAN") end
    else
        hud.LureButton:SetButtonText("|cff888888No Baits|r")
        hud.LureButton:SetButtonEnabled(false)
    end
end

local function UpdatePillVisual(pill)
    if not pill or not FMA.db then return end
    local isOn = FMA.db[pill.DBKey] and true or false
    if isOn then
        pill.Text:SetText(string.format("%s: |cff00ff88ON|r", pill.LabelPrefix))
        if pill.Icon then pill.Icon:SetDesaturated(false); pill.Icon:SetAlpha(1.0) end
        ApplyModernPanel(pill, 0.05, 0.20, 0.15, 0.94, 0.18, 0.78, 0.52, 0.92)
    else
        pill.Text:SetText(string.format("%s: |cff888888OFF|r", pill.LabelPrefix))
        if pill.Icon then pill.Icon:SetDesaturated(true); pill.Icon:SetAlpha(0.55) end
        ApplyModernPanel(pill, 0.08, 0.10, 0.13, 0.88, 0.22, 0.25, 0.30, 0.70)
    end
end

function FMA.HUD:Refresh()
    local hud = self.Frame
    if not hud then return end

    if self.AlertFrame and self.AlertFrame:IsShown() then
        self:RefreshPoolAlertContents()
    end

    if not FMA.State.hasPoleEquipped and not FMA.State.forceShowHUD and not FMA.State.pendingGearRestore then
        hud:Hide()
        self:HideBaitMenu()
        return
    end
    hud:Show()

    local inCombat = InCombatLockdown and InCombatLockdown()
    local _, reason = FMA:CanActivateBindings()
    local mhID = FMA:GetSavedCombatWeapons()
    local savedArmor = FMA:GetSavedCombatArmorSlots()
    local hasSavedGear = (mhID ~= nil) or (next(savedArmor) ~= nil)

    -- Update Header Rod Icon to match the player's actual equipped or bagged Fishing Pole!
    local activePoleID = FMA.State.poleItemID
    if not activePoleID then
        local bagPole = FMA:FindBestFishingPoleInBags()
        activePoleID = bagPole and bagPole.itemID
    end
    hud.Icon:SetTexture(FMA:GetItemIconSafe(activePoleID, ICONS.FishingPole))

    -- Iconized Session stats badge
    hud.StatsText:SetText(string.format(
        "%s |cff55ff88%d|r  |cff556677|||r  %s |cff88ccff%d|r",
        InlineIcon(ICONS.FishCatch, 13),
        FMA.State.sessionCatches or 0,
        InlineIcon(ICONS.FishingSkill, 13),
        FMA.State.sessionCasts or 0
    ))

    -- 1. Location & Open Water / River Fishing % Line (With Map & Water Icons)
    local openEval = FMA:EvaluatePoolFishability(nil)
    local eval = FMA.State.detectedPoolName and FMA:EvaluatePoolFishability(FMA.State.detectedPoolName) or openEval
    local b = openEval.activeBreakdown or {}

    local waterTypeIcon = (openEval.waterType == "River" or openEval.waterType == "Lake / Inland") and ICONS.RiverWater or ICONS.OpenWater
    if hud.LocationWaterText then
        hud.LocationWaterText:SetText(string.format(
            "%s |cff88ccff%s|r  —  %s %s: |cff%s%d%% Catch|r |cffaaaaaa(Req %d / 100%% at %d)|r",
            InlineIcon(ICONS.MapLocation, 13),
            tostring(openEval.locationDisplay or "Unknown Zone"),
            InlineIcon(waterTypeIcon, 13),
            tostring(openEval.waterType or "Open Water"),
            tostring(openEval.colorHex or "00ff88"),
            openEval.readyCatchPct or 0,
            openEval.minSkill or 1,
            openEval.optimalSkill or 75
        ))
    end

    -- 2. Iconized Active Fishing Skill Breakdown & Nearby Pool Catch % Info
    if hud.PoolLevelText then
        local lureBonusVal = b.hasLure and (b.lureBonus or 0) or 0
        local buffPart = ((b.buffBonus or 0) > 0) and string.format(" %s+%d", InlineIcon(ICONS.BuffDrink, 11), b.buffBonus) or ""
        local skillBreakdownStr = string.format(
            "%s Skill: |cffffffff%d|r |cffaaaaaa(%d %s+%d %s+%d %s+%d%s)|r",
            InlineIcon(ICONS.FishingSkill, 13),
            openEval.skillWithPole or 0,
            openEval.baseSkill or 0,
            InlineIcon(ICONS.FishingPole, 11),
            openEval.poleBonus or 0,
            InlineIcon(ICONS.GlovesGear, 11),
            openEval.armorBonus or 0,
            InlineIcon(ICONS.HookBait, 11),
            lureBonusVal,
            buffPart
        )

        if FMA.State.detectedPoolName then
            local poolSummaryStr = string.format(
                "%s |cff00ffcc%s:|r |cff%s%d%% Catch|r",
                InlineIcon(ICONS.PoolSchool, 12),
                tostring(FMA.State.detectedPoolName),
                tostring(eval.colorHex or "00ff88"),
                eval.readyCatchPct or 0
            )
            hud.PoolLevelText:SetText(string.format("%s   —   %s", skillBreakdownStr, poolSummaryStr))
        else
            hud.PoolLevelText:SetText(skillBreakdownStr)
        end
    end

    -- Show Combat-Safe Secure RestoreGearButton if in combat with a Fishing Pole equipped and saved combat gear exists
    if (inCombat or reason == "COMBAT") and FMA.State.hasPoleEquipped and mhID and hud.RestoreGearButton then
        hud.RestoreGearButton:SetButtonIcon(FMA:GetItemIconSafe(mhID, ICONS.CombatWeapon))
        hud.ToggleButton:Hide()
        hud.RestoreGearButton:Show()
    else
        if hud.RestoreGearButton then hud.RestoreGearButton:Hide() end
        hud.ToggleButton:Show()
    end

    -- Banner, Top Accent & Button State
    if inCombat or reason == "COMBAT" then
        ApplyModernPanel(hud, 0.12, 0.04, 0.04, 0.96, 0.85, 0.22, 0.20, 0.95)
        hud.TopAccent:SetColorTexture(0.95, 0.22, 0.20, 0.98)
        hud.StatusText:SetText(InlineIcon(ICONS.CombatWeapon, 16) .. " |cffff5544FISHING MODE: OFF (In Combat)|r")
        if FMA.State.hasPoleEquipped and mhID then
            hud.SubText:SetText("|cffffaa44Fishing Pole still equipped! Click 'Equip Combat Weapons!' below.|r")
        else
            hud.SubText:SetText("Normal combat mouse & camera controls are active.")
        end
        hud.ToggleButton:SetButtonIcon(ICONS.CombatWeapon)
        hud.ToggleButton:SetButtonText("Paused (In Combat)")
        hud.ToggleButton:SetButtonEnabled(false)
        hud.ChannelBar:SetValue(0)
        hud.ChannelBarText:SetText("|cffff7766Combat Lockdown Active|r")
    elseif reason == "MOUNTED" then
        ApplyModernPanel(hud, 0.10, 0.08, 0.04, 0.95, 0.82, 0.62, 0.18, 0.92)
        hud.TopAccent:SetColorTexture(0.92, 0.72, 0.18, 0.98)
        hud.StatusText:SetText("|cffffbb33FISHING MODE: PAUSED (Mounted)|r")
        hud.SubText:SetText("Camera view unlocked while mounted — dismount to resume.")
        hud.ToggleButton:SetButtonIcon(ICONS.FishingSkill)
        hud.ToggleButton:SetButtonText(FMA.State.isUserEngaged and "Stop & Revert Gear" or "Start Fishing (Lock View)")
        hud.ToggleButton:SetButtonEnabled(true)
        hud.ToggleButton:SetModernStyle("AMBER")
        hud.ChannelBar:SetValue(0)
        hud.ChannelBarText:SetText("Dismount to Fish")
    elseif not FMA.State.hasPoleEquipped then
        ApplyModernPanel(hud, 0.05, 0.07, 0.11, 0.95, 0.30, 0.50, 0.70, 0.90)
        hud.TopAccent:SetColorTexture(0.30, 0.65, 0.95, 0.95)
        local bagPole = FMA:FindBestFishingPoleInBags()
        if bagPole then
            local poleIcon = FMA:GetItemIconSafe(bagPole.itemID, ICONS.FishingPole)
            local gearExtra = (eval.bagGearUpgrades and #eval.bagGearUpgrades > 0) and string.format(" + %s+%d Gear", InlineIcon(ICONS.GlovesGear, 12), eval.armorBonus or 0) or ""
            hud.StatusText:SetText(InlineIcon(ICONS.CombatWeapon, 15) .. " |cff66ccffCOMBAT GEAR EQUIPPED|r")
            hud.SubText:SetText(string.format("Ready in bags: %s |cff55ff88%s (+%d)|r%s", InlineIcon(poleIcon, 13), bagPole.name, bagPole.bonus or 0, gearExtra))
            hud.ToggleButton:SetButtonIcon(poleIcon)
            hud.ToggleButton:SetButtonText((#eval.bagGearUpgrades > 0) and "Equip Rod + Gear & Fish" or "Equip Rod & Start Fishing")
            hud.ToggleButton:SetButtonEnabled(true)
            hud.ToggleButton:SetModernStyle("GREEN")
            hud.ChannelBar:SetValue(0)
            hud.ChannelBarText:SetText("Combat Gear Active (Hover top-right badge for Saved Gear)")
        else
            hud.StatusText:SetText("|cffbbbbbbNO FISHING POLE FOUND|r")
            hud.SubText:SetText("Place a Fishing Pole in your bags or equip one in your Main Hand.")
            hud.ToggleButton:SetButtonIcon(ICONS.FishingPole)
            hud.ToggleButton:SetButtonText("No Fishing Pole in Bags")
            hud.ToggleButton:SetButtonEnabled(false)
            hud.ChannelBar:SetValue(0)
            hud.ChannelBarText:SetText("Waiting for Fishing Pole...")
        end
    elseif FMA.State.isFishingModeActive then
        ApplyModernPanel(hud, 0.03, 0.08, 0.10, 0.96, 0.15, 0.82, 0.65, 0.95)
        if FMA.State.isChannelingFishing then
            hud.TopAccent:SetColorTexture(0.05, 0.92, 0.95, 0.98)
            hud.StatusText:SetText(InlineIcon(ICONS.FishingSkill, 16) .. " |cff00ffffFISHING LINE CAST (VIEW LOCKED)|r")
            hud.SubText:SetText(string.format(
                "%s |cff00ff96R-Click: Reel|r   %s |cff88ccffL-Click: Recast|r   %s |cffaaaaaaShift+Drag: View|r",
                InlineIcon(ICONS.HookBait, 12),
                InlineIcon(ICONS.FishingSkill, 12),
                InlineIcon(ICONS.PoolAlert, 12)
            ))
        else
            hud.TopAccent:SetColorTexture(0.10, 0.92, 0.58, 0.98)
            hud.StatusText:SetText(InlineIcon(ICONS.FishingSkill, 16) .. " |cff00ff96FISHING MODE: ON (VIEW LOCKED)|r")
            hud.SubText:SetText(string.format(
                "%s |cff00ff96L-Click: Cast|r   %s |cff00ffffR-Click: Reel|r   %s |cffaaaaaaShift+Drag: Rotate View|r",
                InlineIcon(ICONS.FishingSkill, 12),
                InlineIcon(ICONS.HookBait, 12),
                InlineIcon(ICONS.PoolAlert, 12)
            ))
            hud.ChannelBar:SetValue(0)
            hud.ChannelBar:SetStatusBarColor(0.05, 0.72, 0.92, 0.90)
            local _, isLearned = FMA:GetFishingSpellInfo()
            if isLearned then
                hud.ChannelBarText:SetText(InlineIcon(ICONS.FishingSkill, 12) .. " |cff88ffccReady — Left-Click anywhere in the water to Cast!|r")
            else
                hud.ChannelBarText:SetText("|cffff9933Warning: Fishing skill not found in Spellbook!|r")
            end
        end
        if FMA.db and FMA.db.revertGear and hasSavedGear then
            hud.ToggleButton:SetButtonIcon(FMA:GetItemIconSafe(mhID, ICONS.CombatWeapon))
            hud.ToggleButton:SetButtonText("Stop & Revert Gear")
        else
            hud.ToggleButton:SetButtonIcon(ICONS.FishingPole)
            hud.ToggleButton:SetButtonText("Stop Fishing (Unlock View)")
        end
        hud.ToggleButton:SetButtonEnabled(true)
        hud.ToggleButton:SetModernStyle("RED")
    else
        ApplyModernPanel(hud, 0.06, 0.06, 0.10, 0.95, 0.80, 0.68, 0.22, 0.90)
        hud.TopAccent:SetColorTexture(0.95, 0.78, 0.20, 0.98)
        hud.StatusText:SetText(InlineIcon(ICONS.PoolAlert, 15) .. " |cffffd100STANDBY (CAMERA UNLOCKED)|r")
        hud.SubText:SetText("Face the water & aim camera, then click 'Start Fishing' below.")
        hud.ToggleButton:SetButtonIcon(ICONS.FishingSkill)
        hud.ToggleButton:SetButtonText("Start Fishing (Lock View)")
        hud.ToggleButton:SetButtonEnabled(true)
        hud.ToggleButton:SetModernStyle("GREEN")
        hud.ChannelBar:SetValue(0)
        hud.ChannelBarText:SetText("|cffffd100Standby — Normal Camera & Movement Controls Active|r")
    end

    self:UpdateLureStatusText()
    UpdatePillVisual(hud.AutoLootPill)
    UpdatePillVisual(hud.SoundBoostPill)
    UpdatePillVisual(hud.PoolAlertPill)
    UpdatePillVisual(hud.RevertGearPill)
    UpdatePillVisual(hud.FocusBobberPill)
end

----------------------------------------------------
-- Slash Commands (/fma, /ecf, /easycast)
----------------------------------------------------
SLASH_FOREVERMOTIONANGLER1 = "/fma"
SLASH_FOREVERMOTIONANGLER2 = "/motionangler"
SLASH_FOREVERMOTIONANGLER3 = "/ecf"
SLASH_FOREVERMOTIONANGLER4 = "/easycast"

SlashCmdList["FOREVERMOTIONANGLER"] = function(msg)
    local cmd = (msg or ""):match("^%s*(.-)%s*$"):lower()

    if cmd == "" or cmd == "toggle" then
        if InCombatLockdown and InCombatLockdown() then
            FMA:Print("Cannot toggle Fishing Mode during combat.")
            return
        end
        FMA:ToggleFishingMode()
    elseif cmd == "start" or cmd == "on" or cmd == "fish" then
        FMA:StartFishingMode(false)
    elseif cmd == "stop" or cmd == "off" or cmd == "pause" then
        FMA:StopFishingMode(false)
    elseif cmd == "bait" or cmd == "lure" then
        FMA.State.forceShowHUD = true
        FMA.HUD:Refresh()
        FMA.HUD:ToggleBaitMenu(FMA.HUD.Frame and FMA.HUD.Frame.LureButton)
    elseif cmd == "revert" or cmd == "gear" then
        if FMA.db then
            FMA.db.revertGear = not FMA.db.revertGear
            FMA.HUD:Refresh()
            FMA:Print("Auto-Revert to Combat Gear: " .. (FMA.db.revertGear and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "pool" or cmd == "alert" then
        if FMA.db then
            FMA.db.poolAlert = not FMA.db.poolAlert
            if not FMA.db.poolAlert then FMA.HUD:HidePoolAlert() end
            FMA.HUD:Refresh()
            FMA:Print("Fishing Pool Proximity Alert: " .. (FMA.db.poolAlert and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "testalert" then
        FMA:TriggerPoolProximityAlert("Stonescale Eel Swarm", FMA:FindBestFishingPoleInBags())
    elseif cmd == "reset" then
        if not (InCombatLockdown and InCombatLockdown()) and FMA.Secure then
            FMA.Secure:DisableBindings()
        end
        FMA.State.isUserEngaged = false
        FMA.HUD:ResetPosition()
        FMA.HUD:Refresh()
        FMA:Print("HUD position reset to top-center and override bindings cleared.")
    elseif cmd == "autoloot" then
        if FMA.db then
            FMA.db.autoLoot = not FMA.db.autoLoot
            if FMA.State.isFishingModeActive and FMA.Secure then FMA.Secure:ApplyCVars() end
            FMA.HUD:Refresh()
            FMA:Print("Auto-Loot while fishing: " .. (FMA.db.autoLoot and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "sound" then
        if FMA.db then
            FMA.db.soundBoost = not FMA.db.soundBoost
            if FMA.State.isFishingModeActive and FMA.Secure then FMA.Secure:ApplyCVars() end
            FMA.HUD:Refresh()
            FMA:Print("Splash Audio Booster: " .. (FMA.db.soundBoost and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "focus" or cmd == "cam" or cmd == "camera" or cmd == "bobber" then
        if FMA.db then
            FMA.db.focusOnBobber = not FMA.db.focusOnBobber
            if not FMA.db.focusOnBobber and FMA.ResetBobberCameraFocus then
                FMA:ResetBobberCameraFocus()
            end
            FMA.HUD:Refresh()
            FMA:Print("Focus on Bobber Camera Animation: " .. (FMA.db.focusOnBobber and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "autostart" then
        if FMA.db then
            FMA.db.autoEngage = not FMA.db.autoEngage
            FMA.HUD:Refresh()
            FMA:Print("Auto-Start on Rod Equip: " .. (FMA.db.autoEngage and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    elseif cmd == "show" then
        FMA.State.forceShowHUD = not FMA.State.forceShowHUD
        FMA.HUD:Refresh()
        FMA:Print("HUD Panel Pin: " .. (FMA.db and FMA.State.forceShowHUD and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
    elseif cmd == "debug" then
        if FMA.db then
            FMA.db.debugMode = not FMA.db.debugMode
            FMA:Print("Debug logging: " .. (FMA.db.debugMode and "|cff00ff88ON|r" or "|cffff5555OFF|r"))
        end
    else
        FMA:Print("Commands:")
        print("  |cffffd100/fma|r or |cffffd100/ecf|r — Toggle Fishing Mode (or Equip Rod + Fishing Gear & Start)")
        print("  |cffffd100/fma start|r / |cffffd100stop|r — Start Fishing Mode or Stop & Revert to Combat Gear")
        print("  |cffffd100/fma bait|r — Open the Bait / Lure Picker menu")
        print("  |cffffd100/fma focus|r (or |cffffd100/fma cam|r) — Toggle 'Focus on Bobber' Camera Pan Animation")
        print("  |cffffd100/fma pool|r — Toggle Fishing Pool Proximity Alert popup")
        print("  |cffffd100/fma testalert|r — Preview the Fishing Pool Proximity Alert banner")
        print("  |cffffd100/fma gear|r — Toggle Auto-Revert to Combat Gear on stop/combat")
        print("  |cffffd100/fma autoloot|r — Toggle automatic Auto-Loot while fishing")
        print("  |cffffd100/fma sound|r — Toggle Splash Audio Booster while fishing")
        print("  |cffffd100/fma show|r — Toggle HUD panel even without a rod equipped")
        print("  |cffffd100/fma reset|r — Reset HUD position and clear override bindings")
    end
end
