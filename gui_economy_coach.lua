--------------------------------------------------------------------------------
-- FILE: gui_economy_coach.lua
-- AUTHOR: The_Brain
-- DATE: 2025
-- VERSION: 1.0
-- DESCRIPTION: Main widget file for role-based Economy Coach
--              Provides real-time economy coaching for new BAR players
--------------------------------------------------------------------------------

function widget:GetInfo()
    return {
        name      = "Economy Coach",
        desc      = "Role-based economy coaching for new players",
        author    = "The_Brain",
        date      = "2025",
        license   = "GPL v2",
        version   = "1.0",
        layer     = 0,
        enabled   = true
    }
end

-- Load external modules
local STRATEGIES_DB = VFS.Include("LuaUI/Widgets/economy_strategies_data.lua")
local DETECTION = VFS.Include("LuaUI/Widgets/economy_detection_systems.lua")

-- Configuration
local posX = nil
local posY = nil
local width = 320
local minWidth = 280
local maxWidth = 450
local isMinimized = false
local showTips = true
local skillLevel = 1
local showSettings = false
local compactMode = false
local showRoleSelection = false

-- Role System
local currentRole = nil  -- Will be set via selection or auto-detection
local roleAutoDetected = false
local roleSelectionDismissed = false
local roleConstants = nil

-- UI Scale
local uiScale = 1.0
local fontSize = {
    small = 9,
    normal = 12,
    large = 16,
    header = 20
}

-- Drag and resize state
local isDragging = false
local isResizing = false
local dragOffsetX = 0
local dragOffsetY = 0
local dragStartWidth = 0

-- Colors
local bgColor = {0, 0, 0, 0.85}
local borderColor = {0.3, 0.3, 0.3, 1}
local headerGradientStart = {0.2, 0.4, 0.8, 1}
local headerGradientEnd = {0.4, 0.2, 0.8, 1}

local priorityColors = {
    critical = {0.8, 0.2, 0.2, 0.3},
    high = {0.9, 0.5, 0.2, 0.3},
    medium = {0.2, 0.5, 0.9, 0.3},
    success = {0.2, 0.8, 0.2, 0.3},
    low = {0.4, 0.4, 0.4, 0.3}
}

local priorityBorders = {
    critical = {0.8, 0.2, 0.2, 0.6},
    high = {0.9, 0.5, 0.2, 0.6},
    medium = {0.2, 0.5, 0.9, 0.6},
    success = {0.2, 0.8, 0.2, 0.6},
    low = {0.4, 0.4, 0.4, 0.6}
}

-- Game state tracking
local myTeamID
local gameTime = 0
local mapWindMin, mapWindMax = 0, 0
local mapTidalStrength = 0
local lastResourceCheck = {
    metalIncome = 0,
    energyIncome = 0,
    buildPower = 0,
    checkTime = 0
}

-- Hysteresis System
local hysteresis = {
    energy_stall = {
        current_state = false,
        enter_threshold = 0.15,
        exit_threshold = 0.25,
        min_duration = 5,
        state_entered_time = 0
    },
    metal_stall = {
        current_state = false,
        enter_threshold = 0.15,
        exit_threshold = 0.25,
        min_duration = 5,
        state_entered_time = 0
    }
}

-- Strategy State Machine
local strategyState = {
    current_strategy = nil,
    last_strategy_update = 0,
    strategy_update_interval = 30,
    forced_strategy = nil
}

-- Expansion Tracking System
local expansionTracking = {
    last_check_time = 0,
    check_interval = 15,
    mex_history = {},
    constructor_activity_history = {},
    is_blocked = false,
    blocked_since = 0,
    blocked_duration = 0,
    mex_growth_rate = 0,
    constructor_idle_percent = 0
}

-- Performance Cache
local performanceCache = {
    constructor_ids = {},
    last_constructor_count = 0,
    needs_rescan = true
}

-- Team Context
local teamContext = {
    isTeamGame = false,
    teammateCount = 0,
    lastCheck = 0
}

-- Auto-detect screen resolution and scale
local function DetectScreenScale()
    local vsx, vsy = gl.GetViewSizes()
    
    if vsx < 1920 or vsy < 1080 then
        uiScale = 0.8
        fontSize.small = 8
        fontSize.normal = 10
        fontSize.large = 14
        fontSize.header = 18
    elseif vsx >= 2560 or vsy >= 1440 then
        uiScale = 1.2
        fontSize.small = 11
        fontSize.normal = 14
        fontSize.large = 18
        fontSize.header = 24
    else
        uiScale = 1.0
        fontSize.small = 9
        fontSize.normal = 12
        fontSize.large = 16
        fontSize.header = 20
    end
    
    width = math.floor(320 * uiScale)
    minWidth = math.floor(280 * uiScale)
    maxWidth = math.floor(450 * uiScale)
end

function widget:Initialize()
    myTeamID = Spring.GetMyTeamID()
    mapWindMin, mapWindMax = Spring.GetWind()
    
    if Spring.GetTidalStrength then
        mapTidalStrength = Spring.GetTidalStrength()
    else
        mapTidalStrength = 0
    end
    
    DetectScreenScale()
    
    -- Show role selection at start
    showRoleSelection = true
    
    -- Detect team context
    teamContext = DETECTION.Team.DetectTeamContext()
end

function widget:ViewResize()
    DetectScreenScale()
end

function widget:Shutdown()
end

-- Set role and update constants
local function SetRole(role)
    currentRole = role
    roleConstants = STRATEGIES_DB.ROLE_CONSTANTS[role]
    showRoleSelection = false
    roleSelectionDismissed = true
    
    -- Select default strategy for role
    if role == "eco_backline" then
        strategyState.current_strategy = "eco_safe_boom"
    elseif role == "flex_hybrid" then
        strategyState.current_strategy = "flex_balanced"
    else
        strategyState.current_strategy = "frontline_raid_pressure"
    end
end

-- Hysteresis state checker
local function CheckHysteresisState(key, currentValue, isLowBad)
    local h = hysteresis[key]
    if not h then return false end
    
    local shouldBeActive
    if isLowBad then
        shouldBeActive = currentValue < h.enter_threshold
    else
        shouldBeActive = currentValue > h.enter_threshold
    end
    
    if shouldBeActive and not h.current_state then
        h.current_state = true
        h.state_entered_time = gameTime
        return true
    elseif not shouldBeActive and h.current_state then
        local exitCondition
        if isLowBad then
            exitCondition = currentValue > h.exit_threshold
        else
            exitCondition = currentValue < h.exit_threshold
        end
        
        if exitCondition and (gameTime - h.state_entered_time) >= h.min_duration then
            h.current_state = false
            return false
        end
    end
    
    return h.current_state
end

-- Performance optimized constructor tracking
local function UpdateConstructorCache()
    local myUnits = Spring.GetTeamUnits(myTeamID)
    performanceCache.constructor_ids = {}
    
    for _, unitID in ipairs(myUnits) do
        local unitDefID = Spring.GetUnitDefID(unitID)
        if unitDefID then
            local unitDef = UnitDefs[unitDefID]
            if unitDef and unitDef.isBuilder and not unitDef.isFactory then
                table.insert(performanceCache.constructor_ids, unitID)
            end
        end
    end
    
    performanceCache.last_constructor_count = #performanceCache.constructor_ids
    performanceCache.needs_rescan = false
end

local function GetConstructorActivity(resources)
    if resources.constructorCount ~= performanceCache.last_constructor_count then
        performanceCache.needs_rescan = true
    end
    
    if performanceCache.needs_rescan then
        UpdateConstructorCache()
    end
    
    local activeConstructors = 0
    local idleConstructors = 0
    
    for _, unitID in ipairs(performanceCache.constructor_ids) do
        local cmds = Spring.GetUnitCommands(unitID, 1)
        if cmds and #cmds > 0 then
            activeConstructors = activeConstructors + 1
        else
            idleConstructors = idleConstructors + 1
        end
    end
    
    local totalConstructors = #performanceCache.constructor_ids
    local idlePercent = totalConstructors > 0 and (idleConstructors / totalConstructors) or 0
    
    return {
        active = activeConstructors,
        idle = idleConstructors,
        idle_percent = idlePercent,
        has_activity = activeConstructors > 0
    }
end

local function CalculateMexGrowthRate()
    if #expansionTracking.mex_history < 2 then
        return 0
    end
    
    local oldest = expansionTracking.mex_history[1]
    local newest = expansionTracking.mex_history[#expansionTracking.mex_history]
    
    local timeDiff = newest.time - oldest.time
    if timeDiff <= 0 then return 0 end
    
    local mexDiff = newest.count - oldest.count
    return (mexDiff / timeDiff) * 60
end

local function UpdateExpansionTracking(resources, gameTime)
    if gameTime - expansionTracking.last_check_time < expansionTracking.check_interval then
        return
    end
    
    expansionTracking.last_check_time = gameTime
    
    table.insert(expansionTracking.mex_history, {
        time = gameTime,
        count = resources.mexCount
    })
    
    if #expansionTracking.mex_history > 16 then
        table.remove(expansionTracking.mex_history, 1)
    end
    
    local activity = GetConstructorActivity(resources)
    
    table.insert(expansionTracking.constructor_activity_history, {
        time = gameTime,
        has_activity = activity.has_activity
    })
    
    if #expansionTracking.constructor_activity_history > 8 then
        table.remove(expansionTracking.constructor_activity_history, 1)
    end
    
    expansionTracking.mex_growth_rate = CalculateMexGrowthRate()
    expansionTracking.constructor_idle_percent = activity.idle_percent
    
    local constructorsWorking = false
    if #expansionTracking.constructor_activity_history >= 4 then
        local recentActivity = 0
        for i = math.max(1, #expansionTracking.constructor_activity_history - 3), 
                #expansionTracking.constructor_activity_history do
            if expansionTracking.constructor_activity_history[i].has_activity then
                recentActivity = recentActivity + 1
            end
        end
        constructorsWorking = recentActivity >= 3
    end
    
    local mexesGrowing = expansionTracking.mex_growth_rate > 0.5
    
    if constructorsWorking and not mexesGrowing and gameTime > 180 then
        if not expansionTracking.is_blocked then
            expansionTracking.is_blocked = true
            expansionTracking.blocked_since = gameTime
        end
        expansionTracking.blocked_duration = gameTime - expansionTracking.blocked_since
    else
        if expansionTracking.is_blocked and mexesGrowing then
            expansionTracking.is_blocked = false
            expansionTracking.blocked_duration = 0
        end
    end
end

local function CountUnits(unitDefNames)
    local count = 0
    local myUnits = Spring.GetTeamUnits(myTeamID)
    
    for _, unitID in ipairs(myUnits) do
        local unitDefID = Spring.GetUnitDefID(unitID)
        if unitDefID then
            local unitDef = UnitDefs[unitDefID]
            if unitDef and unitDef.name then
                for _, defName in ipairs(unitDefNames) do
                    if string.find(string.lower(unitDef.name), string.lower(defName)) then
                        count = count + 1
                        break
                    end
                end
            end
        end
    end
    
    return count
end

local function GetResources()
    local metalCurrent, metalStorage, metalPull, metalIncome = Spring.GetTeamResources(myTeamID, "metal")
    local energyCurrent, energyStorage, energyPull, energyIncome = Spring.GetTeamResources(myTeamID, "energy")
    
    local metalNet = metalIncome - metalPull
    local energyNet = energyIncome - energyPull
    
    local metalPercent = metalStorage > 0 and (metalCurrent / metalStorage) or 0
    local energyPercent = energyStorage > 0 and (energyCurrent / energyStorage) or 0
    
    local myUnits = Spring.GetTeamUnits(myTeamID)
    local buildPower = 0
    local constructorCount = 0
    local factoryCount = 0
    local t1FactoryCount = 0
    local idleConstructors = 0
    
    for _, unitID in ipairs(myUnits) do
        local unitDefID = Spring.GetUnitDefID(unitID)
        if unitDefID then
            local unitDef = UnitDefs[unitDefID]
            if unitDef then
                if unitDef.isBuilder and not unitDef.isFactory then
                    buildPower = buildPower + (unitDef.buildSpeed or 0)
                    constructorCount = constructorCount + 1
                    
                    local cmds = Spring.GetUnitCommands(unitID, 1)
                    if not cmds or #cmds == 0 then
                        idleConstructors = idleConstructors + 1
                    end
                end
                if unitDef.isFactory then
                    factoryCount = factoryCount + 1
                    local name = string.lower(unitDef.name or "")
                    if not string.find(name, "adv") then
                        t1FactoryCount = t1FactoryCount + 1
                    end
                end
            end
        end
    end
    
    local mexCount = CountUnits({"mex", "extractor"})
    local converterCount = CountUnits({"converter", "maker"})
    
    local metalWaste = metalPercent > 0.95
    local energyWaste = energyPercent > 0.95
    
    local metalStalling = CheckHysteresisState("metal_stall", metalPercent, true) and metalPull > metalIncome
    local energyStalling = CheckHysteresisState("energy_stall", energyPercent, true) and energyPull > energyIncome
    
    return {
        metalIncome = metalIncome,
        energyIncome = energyIncome,
        metalNet = metalNet,
        energyNet = energyNet,
        metalCurrent = metalCurrent,
        energyCurrent = energyCurrent,
        metalPercent = metalPercent,
        energyPercent = energyPercent,
        buildPower = buildPower,
        metalStorage = metalStorage,
        energyStorage = energyStorage,
        metalPull = metalPull,
        energyPull = energyPull,
        metalStalling = metalStalling,
        energyStalling = energyStalling,
        constructorCount = constructorCount,
        factoryCount = factoryCount,
        t1FactoryCount = t1FactoryCount,
        mexCount = mexCount,
        converterCount = converterCount,
        idleConstructors = idleConstructors,
        metalWaste = metalWaste,
        energyWaste = energyWaste
    }
end

local function GetPhase()
    if gameTime < 120 then return 'opening' end
    if gameTime < 600 then return 'early' end
    if gameTime < 1500 then return 'mid' end
    return 'late'
end

-- Get smart energy advice based on map and production focus
local function GetSmartEnergyAdvice()
    -- Get production focus from detection system
    local productionFocus = DETECTION.Military.DetectProductionFocus(myTeamID)
    
    -- Call the smart recommendation system from STRATEGIES_DB
    return STRATEGIES_DB.GetEnergyRecommendation(mapWindMin, mapWindMax, mapTidalStrength, productionFocus)
end

-- Generate advice using new system
local function GetAdvice(resources)
    UpdateExpansionTracking(resources, gameTime)
    
    -- Auto-detect role if not set
    if not currentRole and gameTime > 180 and not roleSelectionDismissed then
        local militaryUnits = DETECTION.Military.CountMilitaryUnits(myTeamID)
        local detectedRole, confidence = DETECTION.RoleDetection.AnalyzeRole(resources, gameTime, militaryUnits)
        if detectedRole and confidence >= 10 then
            SetRole(detectedRole)
            roleAutoDetected = true
        end
    end
    
    -- If still no role, show default advice
    if not currentRole then
        return {
            {
                text = "Select your role to get started",
                detail = "Click Settings to choose Eco, Flex, or Frontline",
                priority = "medium"
            }
        }
    end
    
    -- Detect all issues using new detection system
    local allIssues = DETECTION.DetectAllIssues(resources, currentRole, roleConstants, gameTime, expansionTracking, myTeamID)
    
    -- Get smart energy recommendation
    local energyRec = GetSmartEnergyAdvice()
    
    -- Convert issues to advice using countermeasures
    local advice = {}
    
    for _, issue in ipairs(allIssues) do
        local countermeasure = STRATEGIES_DB.COUNTERMEASURES[issue.type]
        
        if countermeasure and countermeasure[currentRole] then
            local roleCountermeasure = countermeasure[currentRole]
            
            for _, action in ipairs(roleCountermeasure.actions) do
                local adviceText = action.text
                local adviceDetail = action.detail
                
                -- Replace generic "energy buildings" with smart recommendation
                if roleCountermeasure.use_smart_recommendation and energyRec.primary then
                    adviceText = string.gsub(adviceText, "energy buildings", energyRec.primary.description:match("Build (.+)"))
                    
                    -- Add production-specific context to detail
                    if energyRec.context and energyRec.context ~= "" then
                        adviceDetail = adviceDetail .. " - " .. energyRec.context
                    else
                        adviceDetail = adviceDetail .. " (" .. energyRec.primary.reason .. ")"
                    end
                end
                
                table.insert(advice, {
                    text = adviceText,
                    detail = adviceDetail,
                    priority = issue.severity
                })
                
                if #advice >= 3 then break end
            end
        else
            -- Fallback: generic issue description
            table.insert(advice, {
                text = "Issue detected: " .. issue.type,
                detail = "Severity: " .. issue.severity,
                priority = issue.severity
            })
        end
        
        if #advice >= 3 then break end
    end
    
    -- If no issues, show strategy progress
    if #advice == 0 then
        local strategy = STRATEGIES_DB.STRATEGIES[strategyState.current_strategy]
        if strategy then
            local phase = GetPhase()
            local goals = strategy[phase]
            
            if goals and #goals > 0 then
                table.insert(advice, {
                    text = "[" .. strategy.name .. "] " .. goals[1].desc,
                    detail = strategy.description,
                    priority = "success"
                })
            end
        end
    end
    
    -- Fallback
    if #advice == 0 then
        table.insert(advice, {
            text = "Economy stable",
            detail = "Continue current strategy",
            priority = "success"
        })
    end
    
    return advice
end

-- Drawing helpers
local function DrawRect(x, y, w, h, color)
    gl.Color(color)
    gl.Rect(x, y, x + w, y - h)
end

local function DrawBorder(x, y, w, h, color, thickness)
    thickness = thickness or 1
    gl.Color(color)
    gl.Rect(x, y, x + w, y - thickness)
    gl.Rect(x, y - h, x + w, y - h + thickness)
    gl.Rect(x, y, x + thickness, y - h)
    gl.Rect(x + w - thickness, y, x + w, y - h)
end

local function DrawText(text, x, y, size, color, align)
    gl.Color(color or {1, 1, 1, 1})
    size = size * uiScale
    if align == 'right' then
        gl.Text(text, x, y, size, 'r')
    elseif align == 'center' then
        gl.Text(text, x, y, size, 'c')
    else
        gl.Text(text, x, y, size, 'o')
    end
end

local function DrawResourceIcon(x, y, size, iconType)
    local iconText = ""
    local iconColor = {0.8, 0.8, 0.8, 1}
    local iconSize = size * 1.2
    
    if iconType == "metal" then
        iconText = "M"
        iconColor = {0.2, 0.8, 0.2, 1}
    elseif iconType == "energy" then
        iconText = "E"
        iconColor = {0.9, 0.9, 0.2, 1}
    elseif iconType == "build" then
        iconText = "BP"
        iconColor = {0.3, 0.5, 0.9, 1}
    end
    
    gl.Color(iconColor)
    gl.Text(iconText, x + size * 0.1, y - size + 2, iconSize, 'o')
end

local function DrawPulsingBorder(x, y, w, h, color)
    local pulse = math.abs(math.sin(gameTime * 3))
    local alpha = 0.5 + pulse * 0.5
    local glowColor = {color[1], color[2], color[3], alpha}
    
    DrawBorder(x - 2, y + 2, w + 4, h + 4, glowColor, 3)
    DrawBorder(x, y, w, h, color, 2)
end

function widget:DrawScreen()
    local vsx, vsy = gl.GetViewSizes()
    gameTime = Spring.GetGameSeconds()
    
    if posX == nil or posY == nil then
        posX = vsx - width - 20
        posY = vsy - 20
    end
    
    posX = math.max(0, math.min(posX, vsx - 100))
    posY = math.max(100, math.min(posY, vsy))
    
    local actualX = posX
    local actualY = posY
    
    -- Role Selection Overlay
    if showRoleSelection then
        local overlayWidth = math.floor(400 * uiScale)
        local overlayHeight = math.floor(280 * uiScale)
        local overlayX = (vsx - overlayWidth) / 2
        local overlayY = (vsy + overlayHeight) / 2
        
        DrawRect(overlayX, overlayY, overlayWidth, overlayHeight, {0.1, 0.1, 0.1, 0.95})
        DrawBorder(overlayX, overlayY, overlayWidth, overlayHeight, {0.5, 0.7, 1, 1}, 3)
        
        DrawText("Select Your Role", overlayX + overlayWidth/2, overlayY - 30, fontSize.header, {1, 1, 1, 1}, 'center')
        
        local btnY = overlayY - 80
        local btnWidth = math.floor(350 * uiScale)
        local btnHeight = math.floor(50 * uiScale)
        local btnX = overlayX + (overlayWidth - btnWidth) / 2
        
        -- Eco Backline button
        local ecoColor = STRATEGIES_DB.ROLES.eco_backline.color
        DrawRect(btnX, btnY, btnWidth, btnHeight, {ecoColor[1] * 0.3, ecoColor[2] * 0.3, ecoColor[3] * 0.3, 0.8})
        DrawBorder(btnX, btnY, btnWidth, btnHeight, ecoColor, 2)
        DrawText("Eco Backline", btnX + 10, btnY - 18, fontSize.normal, {1, 1, 1, 1})
        DrawText(STRATEGIES_DB.ROLES.eco_backline.description, btnX + 10, btnY - 35, fontSize.small, {0.8, 0.8, 0.8, 1})
        
        btnY = btnY - btnHeight - 10
        
        -- Flex button
        local flexColor = STRATEGIES_DB.ROLES.flex_hybrid.color
        DrawRect(btnX, btnY, btnWidth, btnHeight, {flexColor[1] * 0.3, flexColor[2] * 0.3, flexColor[3] * 0.3, 0.8})
        DrawBorder(btnX, btnY, btnWidth, btnHeight, flexColor, 2)
        DrawText("Flex/Hybrid", btnX + 10, btnY - 18, fontSize.normal, {1, 1, 1, 1})
        DrawText(STRATEGIES_DB.ROLES.flex_hybrid.description, btnX + 10, btnY - 35, fontSize.small, {0.8, 0.8, 0.8, 1})
        
        btnY = btnY - btnHeight - 10
        
        -- Frontline button
        local frontColor = STRATEGIES_DB.ROLES.frontline_aggressor.color
        DrawRect(btnX, btnY, btnWidth, btnHeight, {frontColor[1] * 0.3, frontColor[2] * 0.3, frontColor[3] * 0.3, 0.8})
        DrawBorder(btnX, btnY, btnWidth, btnHeight, frontColor, 2)
        DrawText("Frontline Aggressor", btnX + 10, btnY - 18, fontSize.normal, {1, 1, 1, 1})
        DrawText(STRATEGIES_DB.ROLES.frontline_aggressor.description, btnX + 10, btnY - 35, fontSize.small, {0.8, 0.8, 0.8, 1})
        
        -- Dismiss button
        btnY = btnY - btnHeight - 20
        local dismissBtn = math.floor(100 * uiScale)
        DrawText("I'll decide later", overlayX + overlayWidth/2, btnY - 10, fontSize.small, {0.6, 0.6, 0.6, 1}, 'center')
        
        return
    end
    
    -- Minimized view
    if isMinimized then
        local btnSize = math.floor(40 * uiScale)
        DrawRect(posX, posY, btnSize, btnSize, {0.1, 0.1, 0.1, 0.9})
        DrawBorder(posX, posY, btnSize, btnSize, {0.3, 0.5, 0.8, 1}, 2)
        DrawText("i", posX + btnSize/2, posY - btnSize/2 + 5, fontSize.header, {0.3, 0.5, 0.8, 1}, 'center')
        return
    end
    
    -- Compact mode
    if compactMode then
        local resources = GetResources()
        local compactHeight = math.floor(35 * uiScale)
        
        DrawRect(actualX, actualY, width, compactHeight, bgColor)
        DrawBorder(actualX, actualY, width, compactHeight, borderColor, 2)
        
        local padding = math.floor(8 * uiScale)
        local iconSize = math.floor(16 * uiScale)
        
        DrawResourceIcon(actualX + padding, actualY - padding, iconSize, "metal")
        DrawText(string.format("%.1f", resources.metalIncome), actualX + padding + iconSize + 4, actualY - compactHeight/2 + 3, fontSize.small, {0.2, 0.8, 0.2, 1})
        
        local energyX = actualX + width/3
        DrawResourceIcon(energyX, actualY - padding, iconSize, "energy")
        DrawText(string.format("%.0f", resources.energyIncome), energyX + iconSize + 4, actualY - compactHeight/2 + 3, fontSize.small, {0.9, 0.9, 0.2, 1})
        
        local buildX = actualX + width * 2/3
        DrawResourceIcon(buildX, actualY - padding, iconSize, "build")
        DrawText(string.format("%.0f", resources.buildPower), buildX + iconSize + 4, actualY - compactHeight/2 + 3, fontSize.small, {0.3, 0.5, 0.9, 1})
        
        DrawText("+", actualX + width - 20, actualY - compactHeight/2 + 3, fontSize.large, {1, 1, 1, 0.8})
        
        return
    end
    
    -- Main widget view
    local resources = GetResources()
    local advice = GetAdvice(resources)
    
    local currentY = actualY
    local padding = math.floor(12 * uiScale)
    
    local headerHeight = math.floor(40 * uiScale)
    local settingsHeight = showSettings and math.floor(140 * uiScale) or 0
    local statsHeight = math.floor(50 * uiScale)
    local tipsHeight = showTips and (math.floor(#advice * 70 * uiScale) + math.floor(40 * uiScale)) or 0
    local footerHeight = math.floor(35 * uiScale)
    local controlBarHeight = math.floor(35 * uiScale)
    local totalHeight = headerHeight + settingsHeight + statsHeight + tipsHeight + footerHeight + controlBarHeight
    
    local hasCritical = false
    for _, tip in ipairs(advice) do
        if tip.priority == 'critical' then
            hasCritical = true
            break
        end
    end
    
    DrawRect(actualX, currentY, width, totalHeight, bgColor)
    
    if hasCritical then
        DrawPulsingBorder(actualX, currentY, width, totalHeight, {0.8, 0.2, 0.2, 1})
    else
        DrawBorder(actualX, currentY, width, totalHeight, borderColor, 2)
    end
    
    -- Header with role badge (no buttons)
    local roleColor = currentRole and STRATEGIES_DB.ROLES[currentRole].color or headerGradientStart
    DrawRect(actualX, currentY, width, headerHeight, roleColor)
    
    -- Display role name (centered and prominent)
    if currentRole then
        local roleName = STRATEGIES_DB.ROLES[currentRole].name
        DrawText(roleName, actualX + width/2, currentY - headerHeight/2 + 5, fontSize.large, {1, 1, 1, 1}, 'center')
    else
        DrawText("Select Role", actualX + width/2, currentY - headerHeight/2 + 5, fontSize.large, {1, 1, 1, 0.7}, 'center')
    end
    
    currentY = currentY - headerHeight
    
    -- Settings panel
    if showSettings then
        DrawRect(actualX, currentY, width, settingsHeight, {0.1, 0.1, 0.1, 0.95})
        DrawBorder(actualX, currentY, width, settingsHeight, {0.4, 0.4, 0.4, 1}, 2)
        
        DrawText("Role:", actualX + padding, currentY - 15, fontSize.small, {0.9, 0.9, 0.9, 1})
        
        local roleBtnY = currentY - 35
        local roleBtnWidth = math.floor(90 * uiScale)
        local roleBtnHeight = math.floor(25 * uiScale)
        local roleBtnX = actualX + padding
        
        for _, roleKey in ipairs({"eco_backline", "flex_hybrid", "frontline_aggressor"}) do
            local role = STRATEGIES_DB.ROLES[roleKey]
            local isSelected = (currentRole == roleKey)
            local btnColor = isSelected and {role.color[1] * 0.5, role.color[2] * 0.5, role.color[3] * 0.5, 0.8} or {0.2, 0.2, 0.2, 0.8}
            
            DrawRect(roleBtnX, roleBtnY, roleBtnWidth, roleBtnHeight, btnColor)
            DrawBorder(roleBtnX, roleBtnY, roleBtnWidth, roleBtnHeight, role.color, 2)
            DrawText(role.short_name, roleBtnX + roleBtnWidth/2, roleBtnY - roleBtnHeight/2 + 3, fontSize.small, {1, 1, 1, 1}, 'center')
            
            roleBtnX = roleBtnX + roleBtnWidth + 2
        end
        
        DrawText("Skill:", actualX + padding, currentY - 70, fontSize.small, {0.9, 0.9, 0.9, 1})
        
        local skillBtnY = currentY - 90
        local skillBtnWidth = math.floor(90 * uiScale)
        local skillBtnHeight = math.floor(25 * uiScale)
        local skillBtnX = actualX + padding
        
        local skillLevels = {"Beginner", "Intermediate", "Advanced"}
        for i = 1, 3 do
            local isSelected = (skillLevel == i)
            local btnColor = isSelected and {0.2, 0.5, 0.9, 0.8} or {0.2, 0.2, 0.2, 0.8}
            
            DrawRect(skillBtnX, skillBtnY, skillBtnWidth, skillBtnHeight, btnColor)
            DrawBorder(skillBtnX, skillBtnY, skillBtnWidth, skillBtnHeight, {0.4, 0.4, 0.4, 1}, 2)
            DrawText(skillLevels[i]:sub(1,3), skillBtnX + skillBtnWidth/2, skillBtnY - skillBtnHeight/2 + 3, fontSize.small, {1, 1, 1, 1}, 'center')
            
            skillBtnX = skillBtnX + skillBtnWidth + 2
        end
        
        currentY = currentY - settingsHeight
    end
    
    -- Stats bar
    DrawRect(actualX, currentY, width, statsHeight, {0.15, 0.15, 0.15, 0.8})
    DrawBorder(actualX, currentY, width, statsHeight, borderColor, 1)
    
    local statX = actualX + padding
    local iconSize = math.floor(16 * uiScale)
    
    DrawResourceIcon(statX, currentY - 10, iconSize, "metal")
    DrawText(string.format("%.1f/s", resources.metalIncome), statX + iconSize + 4, currentY - 32, fontSize.normal, {0.2, 0.8, 0.2, 1})
    
    statX = statX + width / 3
    DrawResourceIcon(statX, currentY - 10, iconSize, "energy")
    DrawText(string.format("%.0f/s", resources.energyIncome), statX + iconSize + 4, currentY - 32, fontSize.normal, {0.9, 0.9, 0.2, 1})
    
    statX = statX + width / 3
    DrawResourceIcon(statX, currentY - 10, iconSize, "build")
    DrawText(string.format("%.0f", resources.buildPower), statX + iconSize + 4, currentY - 32, fontSize.normal, {0.3, 0.5, 0.9, 1})
    
    currentY = currentY - statsHeight
    
    -- Tips section
    if showTips then
        local phase = GetPhase()
        DrawRect(actualX, currentY, width, tipsHeight, {0.05, 0.05, 0.05, 0.5})
        
        DrawText("PHASE: " .. phase:upper(), actualX + padding, currentY - 20, fontSize.small, {0.6, 0.6, 0.6, 1})
        
        local tipY = currentY - math.floor(40 * uiScale)
        for _, tip in ipairs(advice) do
            local tipHeight = math.floor(60 * uiScale)
            local tipX = actualX + padding
            local tipWidth = width - padding * 2
            
            DrawRect(tipX, tipY, tipWidth, tipHeight, priorityColors[tip.priority])
            
            if tip.priority == 'critical' then
                DrawPulsingBorder(tipX, tipY, tipWidth, tipHeight, priorityBorders[tip.priority])
            else
                DrawBorder(tipX, tipY, tipWidth, tipHeight, priorityBorders[tip.priority], 2)
            end
            
            DrawText(tip.text, tipX + 8, tipY - 15, fontSize.normal, {1, 1, 1, 1})
            DrawText(tip.detail, tipX + 8, tipY - 35, fontSize.small, {0.8, 0.8, 0.8, 1})
            
            tipY = tipY - tipHeight - math.floor(8 * uiScale)
        end
        
        currentY = currentY - tipsHeight
    end
    
    -- Footer
    DrawRect(actualX, currentY, width, footerHeight, {0.15, 0.15, 0.15, 0.6})
    DrawBorder(actualX, currentY, width, footerHeight, borderColor, 1)
    
    local footerText = currentRole and STRATEGIES_DB.ROLES[currentRole].playstyle or "Select role to begin"
    DrawText(footerText, actualX + padding, currentY - 18, fontSize.small, {0.6, 0.6, 0.6, 1})
    DrawText(string.format("%d:%02d", math.floor(gameTime / 60), gameTime % 60), 
             actualX + width - padding - math.floor(50 * uiScale), currentY - 18, fontSize.small, {0.5, 0.5, 0.5, 1})
    
    currentY = currentY - footerHeight
    
    -- Control Bar (buttons at bottom)
    DrawRect(actualX, currentY, width, controlBarHeight, {0.1, 0.1, 0.1, 0.9})
    DrawBorder(actualX, currentY, width, controlBarHeight, borderColor, 2)
    
    local btnY = currentY - math.floor(controlBarHeight / 2) + 3
    local btnSpacing = math.floor(width / 5)
    local btnStartX = actualX + math.floor(btnSpacing / 2)
    
    -- Show/Hide Tips button
    DrawText(showTips and "Hide" or "Show", btnStartX, btnY, fontSize.normal, {1, 1, 1, 0.9}, 'center')
    
    -- Compact button
    DrawText("Compact", btnStartX + btnSpacing, btnY, fontSize.normal, {1, 1, 1, 0.9}, 'center')
    
    -- Settings button
    DrawText("Settings", btnStartX + btnSpacing * 2, btnY, fontSize.normal, {1, 1, 1, 0.9}, 'center')
    
    -- Close button
    DrawText("Close", btnStartX + btnSpacing * 3, btnY, fontSize.normal, {1, 1, 1, 0.9}, 'center')
    
    -- Resize handle (far right)
    local handleSize = math.floor(20 * uiScale)
    local handleX = actualX + width - handleSize - 5
    local handleY = currentY - math.floor((controlBarHeight - handleSize) / 2)
    
    DrawRect(handleX, handleY, handleSize, handleSize, {0.3, 0.5, 0.8, 0.8})
    DrawBorder(handleX, handleY, handleSize, handleSize, {0.5, 0.7, 1, 1}, 1)
    
    gl.Color({0.8, 0.9, 1, 1})
    for i = 0, 3 do
        local offset = i * math.floor(4 * uiScale)
        gl.Rect(handleX + offset + 4, handleY - 4, handleX + offset + 6, handleY - handleSize + offset + 4)
    end
end

function widget:MousePress(x, y, button)
    if button ~= 1 then return false end
    
    local vsx, vsy = gl.GetViewSizes()
    
    if posX == nil or posY == nil then
        posX = vsx - width - 20
        posY = vsy - 20
    end
    
    -- Role selection overlay
    if showRoleSelection then
        local overlayWidth = math.floor(400 * uiScale)
        local overlayHeight = math.floor(280 * uiScale)
        local overlayX = (vsx - overlayWidth) / 2
        local overlayY = (vsy + overlayHeight) / 2
        
        local btnY = overlayY - 80
        local btnWidth = math.floor(350 * uiScale)
        local btnHeight = math.floor(50 * uiScale)
        local btnX = overlayX + (overlayWidth - btnWidth) / 2
        
        -- Check Eco button
        if x >= btnX and x <= btnX + btnWidth and y >= btnY - btnHeight and y <= btnY then
            SetRole("eco_backline")
            return true
        end
        
        btnY = btnY - btnHeight - 10
        
        -- Check Flex button
        if x >= btnX and x <= btnX + btnWidth and y >= btnY - btnHeight and y <= btnY then
            SetRole("flex_hybrid")
            return true
        end
        
        btnY = btnY - btnHeight - 10
        
        -- Check Frontline button
        if x >= btnX and x <= btnX + btnWidth and y >= btnY - btnHeight and y <= btnY then
            SetRole("frontline_aggressor")
            return true
        end
        
        -- Dismiss button
        btnY = btnY - btnHeight - 20
        if y >= btnY - 30 and y <= btnY then
            roleSelectionDismissed = true
            showRoleSelection = false
            return true
        end
        
        return false
    end
    
    local actualX = posX
    local actualY = posY
    
    if isMinimized then
        local btnSize = math.floor(40 * uiScale)
        if x >= posX and x <= posX + btnSize and y >= posY - btnSize and y <= posY then
            isMinimized = false
            return true
        end
        return false
    end
    
    if compactMode then
        local compactHeight = math.floor(35 * uiScale)
        if x >= actualX + width - 30 and x <= actualX + width and 
           y >= actualY - compactHeight and y <= actualY then
            compactMode = false
            return true
        end
        return false
    end
    
    local headerHeight = math.floor(40 * uiScale)
    local padding = math.floor(12 * uiScale)
    
    -- Control bar button detection (at bottom)
    local resources = GetResources()
    local advice = GetAdvice(resources)
    local settingsHeight = showSettings and math.floor(140 * uiScale) or 0
    local statsHeight = math.floor(50 * uiScale)
    local tipsHeight = showTips and (math.floor(#advice * 70 * uiScale) + math.floor(40 * uiScale)) or 0
    local footerHeight = math.floor(35 * uiScale)
    local controlBarHeight = math.floor(35 * uiScale)
    
    local controlBarY = actualY - headerHeight - settingsHeight - statsHeight - tipsHeight - footerHeight
    local controlBarBottom = controlBarY - controlBarHeight
    
    if y >= controlBarBottom and y <= controlBarY then
        local btnSpacing = math.floor(width / 5)
        local btnStartX = actualX + math.floor(btnSpacing / 2)
        local btnWidth = btnSpacing - 10
        
        -- Show/Hide button
        if x >= btnStartX - btnWidth/2 and x <= btnStartX + btnWidth/2 then
            showTips = not showTips
            return true
        end
        
        -- Compact button
        local compactBtnX = btnStartX + btnSpacing
        if x >= compactBtnX - btnWidth/2 and x <= compactBtnX + btnWidth/2 then
            compactMode = true
            return true
        end
        
        -- Settings button
        local settingsBtnX = btnStartX + btnSpacing * 2
        if x >= settingsBtnX - btnWidth/2 and x <= settingsBtnX + btnWidth/2 then
            showSettings = not showSettings
            return true
        end
        
        -- Close button
        local closeBtnX = btnStartX + btnSpacing * 3
        if x >= closeBtnX - btnWidth/2 and x <= closeBtnX + btnWidth/2 then
            isMinimized = true
            return true
        end
        
        -- Resize handle
        local handleSize = math.floor(20 * uiScale)
        local handleX = actualX + width - handleSize - 5
        if x >= handleX and x <= handleX + handleSize then
            isResizing = true
            dragOffsetX = x
            dragStartWidth = width
            return true
        end
    end
    
    -- Settings panel buttons
    if showSettings then
        local settingsY = actualY - headerHeight
        
        -- Role buttons
        local roleBtnY = settingsY - 35
        local roleBtnWidth = math.floor(90 * uiScale)
        local roleBtnHeight = math.floor(25 * uiScale)
        local roleBtnX = actualX + math.floor(12 * uiScale)
        
        local roleKeys = {"eco_backline", "flex_hybrid", "frontline_aggressor"}
        for i, roleKey in ipairs(roleKeys) do
            if x >= roleBtnX and x <= roleBtnX + roleBtnWidth and 
               y >= roleBtnY - roleBtnHeight and y <= roleBtnY then
                SetRole(roleKey)
                return true
            end
            roleBtnX = roleBtnX + roleBtnWidth + 2
        end
        
        -- Skill buttons
        local skillBtnY = settingsY - 90
        local skillBtnWidth = math.floor(90 * uiScale)
        local skillBtnHeight = math.floor(25 * uiScale)
        local skillBtnX = actualX + math.floor(12 * uiScale)
        
        for i = 1, 3 do
            if x >= skillBtnX and x <= skillBtnX + skillBtnWidth and 
               y >= skillBtnY - skillBtnHeight and y <= skillBtnY then
                skillLevel = i
                return true
            end
            skillBtnX = skillBtnX + skillBtnWidth + 2
        end
    end
    
    -- Resize handle (now at bottom-right of footer)
    local resources = GetResources()
    local advice = GetAdvice(resources)
    local settingsHeight = showSettings and math.floor(140 * uiScale) or 0
    local statsHeight = math.floor(50 * uiScale)
    local tipsHeight = showTips and (math.floor(#advice * 70 * uiScale) + math.floor(40 * uiScale)) or 0
    local footerHeight = math.floor(35 * uiScale)
    
    local footerBottom = actualY - headerHeight - settingsHeight - statsHeight - tipsHeight - footerHeight
    local handleSize = math.floor(20 * uiScale)
    local handleX = actualX + width - handleSize
    local handleY = footerBottom
    
    if x >= handleX and x <= actualX + width and 
       y >= handleY - handleSize and y <= handleY then
        isResizing = true
        dragOffsetX = x
        dragStartWidth = width
        return true
    end
    
    -- Header drag (entire header is now draggable)
    if x >= actualX and x <= actualX + width and 
       y >= actualY - headerHeight and y <= actualY then
        isDragging = true
        dragOffsetX = x - actualX
        dragOffsetY = y - actualY
        return true
    end
    
    return false
end

function widget:MouseMove(x, y, dx, dy, button)
    if isDragging then
        posX = x - dragOffsetX
        posY = y - dragOffsetY
        return true
    elseif isResizing then
        local deltaX = x - dragOffsetX
        width = math.max(minWidth, math.min(maxWidth, dragStartWidth + deltaX))
        return true
    end
    return false
end

function widget:MouseRelease(x, y, button)
    if button == 1 then
        if isDragging or isResizing then
            isDragging = false
            isResizing = false
            return true
        end
    end
    return false
end

function widget:GetConfigData()
    return {
        isMinimized = isMinimized,
        showTips = showTips,
        skillLevel = skillLevel,
        posX = posX,
        posY = posY,
        width = width,
        compactMode = compactMode,
        currentRole = currentRole,
        roleSelectionDismissed = roleSelectionDismissed
    }
end

function widget:SetConfigData(data)
    isMinimized = data.isMinimized or false
    showTips = data.showTips ~= false
    skillLevel = data.skillLevel or 1
    posX = data.posX
    posY = data.posY
    width = data.width or math.floor(320 * uiScale)
    width = math.max(minWidth, math.min(maxWidth, width))
    compactMode = data.compactMode or false
    currentRole = data.currentRole
    roleSelectionDismissed = data.roleSelectionDismissed or false
    
    if currentRole then
        roleConstants = STRATEGIES_DB.ROLE_CONSTANTS[currentRole]
    end
    
    if not roleSelectionDismissed and not currentRole then
        showRoleSelection = true
    end
end