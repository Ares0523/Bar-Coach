--------------------------------------------------------------------------------
-- FILE: economy_detection_systems.lua
-- AUTHOR: The_Brain
-- DATE: 2025
-- DESCRIPTION: Detection systems for BAR Economy Coach
--              Role analysis, issue detection, and countermeasure selection
--------------------------------------------------------------------------------

local DETECTION = {}

-- ============================================================================
-- ROLE AUTO-DETECTION SYSTEM
-- ============================================================================

DETECTION.RoleDetection = {}

-- Analyze player behavior to auto-detect role
function DETECTION.RoleDetection.AnalyzeRole(resources, gameTime, unitComposition)
    if gameTime < 180 then
        -- Too early to determine role accurately
        return nil
    end
    
    local score = {
        eco_backline = 0,
        flex_hybrid = 0,
        frontline_aggressor = 0
    }
    
    -- Factor 1: Factory count vs metal income
    local factoryToMetalRatio = resources.metalIncome > 0 and (resources.factoryCount / resources.metalIncome) or 0
    
    if factoryToMetalRatio < 0.1 then
        score.eco_backline = score.eco_backline + 3  -- Very few factories
    elseif factoryToMetalRatio > 0.25 then
        score.frontline_aggressor = score.frontline_aggressor + 3  -- Many factories
    else
        score.flex_hybrid = score.flex_hybrid + 2
    end
    
    -- Factor 2: Constructor count (eco players have many)
    if resources.constructorCount >= 6 then
        score.eco_backline = score.eco_backline + 3
    elseif resources.constructorCount >= 4 then
        score.flex_hybrid = score.flex_hybrid + 2
    else
        score.frontline_aggressor = score.frontline_aggressor + 1
    end
    
    -- Factor 3: Energy to metal ratio
    local energyRatio = resources.metalIncome > 0 and (resources.energyIncome / resources.metalIncome) or 0
    
    if energyRatio > 22 then
        score.eco_backline = score.eco_backline + 3  -- High ratio for converters
    elseif energyRatio > 16 then
        score.flex_hybrid = score.flex_hybrid + 2
    else
        score.frontline_aggressor = score.frontline_aggressor + 2  -- Low ratio, spending on units
    end
    
    -- Factor 4: Converter count
    if resources.converterCount >= 5 then
        score.eco_backline = score.eco_backline + 4  -- Clear eco player
    elseif resources.converterCount >= 2 then
        score.flex_hybrid = score.flex_hybrid + 1
    end
    
    -- Factor 5: Military unit count (if available)
    if unitComposition and unitComposition.military_units then
        local militaryCount = unitComposition.military_units
        
        if militaryCount < 15 and gameTime > 300 then
            score.eco_backline = score.eco_backline + 2
        elseif militaryCount > 30 then
            score.frontline_aggressor = score.frontline_aggressor + 3
        else
            score.flex_hybrid = score.flex_hybrid + 2
        end
    end
    
    -- Factor 6: Build power (eco players stack constructors)
    local buildPowerToMetalRatio = resources.metalIncome > 0 and (resources.buildPower / resources.metalIncome) or 0
    
    if buildPowerToMetalRatio > 100 then
        score.eco_backline = score.eco_backline + 2
    elseif buildPowerToMetalRatio < 60 then
        score.frontline_aggressor = score.frontline_aggressor + 1
    else
        score.flex_hybrid = score.flex_hybrid + 1
    end
    
    -- Determine highest score
    local maxRole = "flex_hybrid"
    local maxScore = score.flex_hybrid
    
    for role, roleScore in pairs(score) do
        if roleScore > maxScore then
            maxScore = roleScore
            maxRole = role
        end
    end
    
    -- Require minimum confidence (score >= 8)
    if maxScore >= 8 then
        return maxRole, maxScore
    else
        return "flex_hybrid", maxScore  -- Default to flex if uncertain
    end
end

-- ============================================================================
-- ECONOMIC ISSUE DETECTION
-- ============================================================================

DETECTION.Economic = {}

-- Detect energy issues with role-specific thresholds
function DETECTION.Economic.DetectEnergyIssues(resources, role, roleConstants)
    local issues = {}
    local energyRatio = resources.metalIncome > 0 and (resources.energyIncome / resources.metalIncome) or 0
    
    -- Role-specific thresholds
    local minRatio = roleConstants.ENERGY_TO_METAL_MIN
    local idealRatio = roleConstants.ENERGY_TO_METAL_IDEAL
    
    -- Critical stall
    if resources.energyStalling then
        table.insert(issues, {
            type = "energy_stall",
            severity = "critical",
            data = energyRatio
        })
    -- Low energy (deficit) - ONLY if ratio is BELOW minimum
    elseif energyRatio > 0 and energyRatio < minRatio and not resources.energyStalling then
        table.insert(issues, {
            type = "energy_deficit",
            severity = "high",
            data = energyRatio
        })
    end
    
    -- NOTE: Energy surplus is handled by DetectConverterOpportunity, not here
    
    return issues
end

-- Detect metal issues
function DETECTION.Economic.DetectMetalIssues(resources, role, roleConstants, gameTime)
    local issues = {}
    
    -- Critical stall
    if resources.metalStalling then
        table.insert(issues, {
            type = "metal_stall",
            severity = "critical",
            data = resources.metalIncome
        })
    end
    
    -- Low metal for role
    if role == "eco_backline" then
        if gameTime > 300 and resources.metalIncome < 8 then
            table.insert(issues, {
                type = "eco_low_metal",
                severity = "high",
                data = resources.metalIncome
            })
        end
    elseif role == "flex_hybrid" then
        if gameTime > 300 and resources.metalIncome < 6 then
            table.insert(issues, {
                type = "flex_low_metal",
                severity = "medium",
                data = resources.metalIncome
            })
        end
    end
    
    -- Metal stagnation (not growing)
    -- This would use historical data from main widget
    
    return issues
end

-- Detect storage issues
function DETECTION.Economic.DetectStorageIssues(resources, gameTime)
    local issues = {}
    
    if resources.metalWaste and resources.energyWaste and gameTime > 180 then
        table.insert(issues, {
            type = "storage_overflow",
            severity = "high",
            data = { resources.metalPercent, resources.energyPercent }
        })
    elseif resources.metalWaste and gameTime > 120 then
        table.insert(issues, {
            type = "metal_waste",
            severity = "medium",
            data = resources.metalPercent
        })
    elseif resources.energyWaste and gameTime > 120 then
        table.insert(issues, {
            type = "energy_waste",
            severity = "medium",
            data = resources.energyPercent
        })
    end
    
    return issues
end

-- Detect converter opportunities
function DETECTION.Economic.DetectConverterOpportunity(resources, role, roleConstants)
    local issues = {}
    local energyRatio = resources.metalIncome > 0 and (resources.energyIncome / resources.metalIncome) or 0
    
    -- Only detect surplus if ratio is HIGH (not low!)
    -- Check if energy surplus warrants converters
    if energyRatio > 25 and resources.energyIncome > roleConstants.CONVERTER_THRESHOLD then
        local wastedEnergy = resources.energyIncome - (resources.metalIncome * roleConstants.ENERGY_TO_METAL_IDEAL)
        
        if wastedEnergy > 70 then  -- At least enough for 1 converter
            table.insert(issues, {
                type = "converter_opportunity",
                severity = role == "eco_backline" and "high" or "medium",
                data = { ratio = energyRatio, wasted = wastedEnergy }
            })
        end
    end
    
    return issues
end

-- ============================================================================
-- MILITARY ISSUE DETECTION
-- ============================================================================

DETECTION.Military = {}

-- Detect factory issues
function DETECTION.Military.DetectFactoryIssues(resources, role, roleConstants, gameTime)
    local issues = {}
    
    -- Too many factories for eco
    if resources.factoryCount > roleConstants.MAX_T1_FACTORIES and gameTime < 480 then
        if resources.metalIncome < (resources.factoryCount * roleConstants.METAL_PER_FACTORY) then
            table.insert(issues, {
                type = "too_many_factories",
                severity = "high",
                data = resources.factoryCount
            })
        end
    end
    
    -- No factories (not normal for any role)
    if resources.factoryCount == 0 and gameTime > 120 then
        table.insert(issues, {
            type = "no_factory",
            severity = "critical",
            data = nil
        })
    end
    
    -- Frontline with too few factories
    if role == "frontline_aggressor" and resources.factoryCount < 2 and gameTime > 300 then
        table.insert(issues, {
            type = "frontline_low_factories",
            severity = "high",
            data = resources.factoryCount
        })
    end
    
    return issues
end

-- Detect factory types and production focus
function DETECTION.Military.DetectProductionFocus(myTeamID)
    local myUnits = Spring.GetTeamUnits(myTeamID)
    local factories = {
        land = 0,
        air = 0,
        sea = 0,
        total = 0
    }
    
    for _, unitID in ipairs(myUnits) do
        local unitDefID = Spring.GetUnitDefID(unitID)
        if unitDefID then
            local unitDef = UnitDefs[unitDefID]
            if unitDef and unitDef.isFactory then
                factories.total = factories.total + 1
                local name = string.lower(unitDef.name or "")
                
                -- Detect factory type
                if string.find(name, "air") or string.find(name, "plane") or string.find(name, "aircraft") then
                    factories.air = factories.air + 1
                elseif string.find(name, "sea") or string.find(name, "ship") or string.find(name, "naval") or 
                       string.find(name, "hover") then
                    factories.sea = factories.sea + 1
                else
                    -- Default to land
                    factories.land = factories.land + 1
                end
            end
        end
    end
    
    -- Determine primary focus
    local primaryFocus = "land"  -- Default
    if factories.air > factories.land and factories.air > factories.sea then
        primaryFocus = "air"
    elseif factories.sea > factories.land and factories.sea > factories.air then
        primaryFocus = "sea"
    end
    
    return {
        land = factories.land,
        air = factories.air,
        sea = factories.sea,
        total = factories.total,
        primary = primaryFocus,
        is_air = factories.air > 0,
        is_sea = factories.sea > 0,
        is_land = factories.land > 0
    }
end

-- Count military units (simplified - actual implementation would scan units)
function DETECTION.Military.CountMilitaryUnits(myTeamID)
    -- This is a placeholder. Real implementation would:
    -- 1. Get all team units
    -- 2. Filter for combat units (exclude constructors, factories, etc.)
    -- 3. Categorize by type (raiders, tanks, artillery, air, etc.)
    
    local myUnits = Spring.GetTeamUnits(myTeamID)
    local militaryCount = 0
    local unitTypes = {
        raiders = 0,
        tanks = 0,
        artillery = 0,
        air = 0,
        aa = 0
    }
    
    for _, unitID in ipairs(myUnits) do
        local unitDefID = Spring.GetUnitDefID(unitID)
        if unitDefID then
            local unitDef = UnitDefs[unitDefID]
            if unitDef and not unitDef.isBuilder and not unitDef.isFactory then
                -- Check if it's a military unit
                if unitDef.canAttack or unitDef.weapons then
                    militaryCount = militaryCount + 1
                    
                    -- Categorize (simplified)
                    local name = string.lower(unitDef.name or "")
                    if string.find(name, "scout") or string.find(name, "raider") then
                        unitTypes.raiders = unitTypes.raiders + 1
                    elseif string.find(name, "tank") or string.find(name, "panther") then
                        unitTypes.tanks = unitTypes.tanks + 1
                    elseif string.find(name, "arty") or string.find(name, "artillery") then
                        unitTypes.artillery = unitTypes.artillery + 1
                    elseif string.find(name, "fighter") or string.find(name, "bomber") then
                        unitTypes.air = unitTypes.air + 1
                    elseif string.find(name, "aa") or string.find(name, "missile") then
                        unitTypes.aa = unitTypes.aa + 1
                    end
                end
            end
        end
    end
    
    return {
        total = militaryCount,
        types = unitTypes
    }
end

-- Detect if units are idle
function DETECTION.Military.DetectIdleArmy(myTeamID, role, gameTime)
    local issues = {}
    
    local militaryUnits = DETECTION.Military.CountMilitaryUnits(myTeamID)
    
    if militaryUnits.total == 0 then
        -- No army at all
        if role == "frontline_aggressor" and gameTime > 240 then
            table.insert(issues, {
                type = "no_army",
                severity = "critical",
                data = nil
            })
        elseif role == "flex_hybrid" and gameTime > 360 then
            table.insert(issues, {
                type = "no_army",
                severity = "high",
                data = nil
            })
        end
    else
        -- Check if units are idle (simplified - would need to check unit commands)
        -- This is a placeholder for actual idle detection
        if role == "frontline_aggressor" and militaryUnits.total > 15 then
            table.insert(issues, {
                type = "idle_army_warning",
                severity = "high",
                data = militaryUnits.total
            })
        end
    end
    
    return issues
end

-- Detect defense issues
function DETECTION.Military.DetectDefenseIssues(resources, role, roleConstants, gameTime)
    local issues = {}
    
    -- Count defense structures (simplified)
    -- Real implementation would count turrets, AA, etc.
    
    if role == "eco_backline" and gameTime > 240 then
        -- Eco players need strong defense
        -- Placeholder: assume we need to check for turret count
        table.insert(issues, {
            type = "eco_needs_defense",
            severity = "medium",
            data = roleConstants.DEFENSE_TURRETS_MIN
        })
    end
    
    return issues
end

-- ============================================================================
-- BUILD POWER DETECTION
-- ============================================================================

DETECTION.BuildPower = {}

-- Detect build power issues
function DETECTION.BuildPower.DetectBuildPowerIssues(resources, role, roleConstants, gameTime)
    local issues = {}
    
    -- Idle constructors
    if resources.idleConstructors >= 3 and gameTime > 240 then
        table.insert(issues, {
            type = "idle_constructors",
            severity = role == "eco_backline" and "high" or "medium",
            data = resources.idleConstructors
        })
    end
    
    -- Insufficient build power for role
    if role == "eco_backline" then
        if resources.constructorCount < roleConstants.MIN_CONSTRUCTORS and gameTime > 300 then
            table.insert(issues, {
                type = "eco_low_buildpower",
                severity = "high",
                data = resources.constructorCount
            })
        end
    end
    
    -- Build power bottleneck (spending slower than income)
    local idealBuildPower = DETECTION.BuildPower.CalculateIdealBuildPower(resources)
    if resources.buildPower < idealBuildPower * 0.4 and idealBuildPower > 300 then
        table.insert(issues, {
            type = "buildpower_bottleneck",
            severity = "medium",
            data = { current = resources.buildPower, ideal = idealBuildPower }
        })
    end
    
    return issues
end

function DETECTION.BuildPower.CalculateIdealBuildPower(resources)
    local bpFromEnergy = (resources.energyIncome / 100) * 200
    local bpFromMetal = (resources.metalIncome / 5) * 200
    return bpFromEnergy + bpFromMetal
end

-- ============================================================================
-- EXPANSION AND POSITIONING DETECTION
-- ============================================================================

DETECTION.Position = {}

-- Detect if player is overextended (simplified)
function DETECTION.Position.DetectOverextension(resources, role, gameTime)
    local issues = {}
    
    -- This would require map position analysis
    -- Placeholder: eco players with many contested mexes
    if role == "eco_backline" and resources.mexCount > 12 and gameTime < 600 then
        -- Might be too aggressive for eco role
        table.insert(issues, {
            type = "eco_overextended",
            severity = "medium",
            data = resources.mexCount
        })
    end
    
    return issues
end

-- Detect expansion blocking (from original widget)
function DETECTION.Position.DetectExpansionBlocking(expansionTracking, resources, gameTime)
    if not expansionTracking.is_blocked then
        return {}
    end
    
    local issues = {}
    local severity = "medium"
    
    if expansionTracking.blocked_duration > 90 then
        severity = "critical"
    elseif expansionTracking.blocked_duration > 45 then
        severity = "high"
    end
    
    table.insert(issues, {
        type = "expansion_blocked",
        severity = severity,
        data = {
            duration = expansionTracking.blocked_duration,
            mexCount = resources.mexCount
        }
    })
    
    return issues
end

-- ============================================================================
-- TEAM CONTEXT DETECTION
-- ============================================================================

DETECTION.Team = {}

-- Detect if playing in team game
function DETECTION.Team.DetectTeamContext()
    local allyTeamID = Spring.GetMyAllyTeamID()
    local teamList = Spring.GetTeamList(allyTeamID)
    
    -- Count human players on team (exclude AI)
    local humanTeammates = 0
    for _, teamID in ipairs(teamList) do
        local _, _, _, isAI = Spring.GetTeamInfo(teamID)
        if not isAI and teamID ~= Spring.GetMyTeamID() then
            humanTeammates = humanTeammates + 1
        end
    end
    
    return {
        isTeamGame = humanTeammates > 0,
        teammateCount = humanTeammates,
        teamSize = #teamList
    }
end

-- Detect role conflicts in team (multiple eco players, no frontline, etc.)
function DETECTION.Team.DetectRoleConflicts(myRole, teamContext)
    local issues = {}
    
    -- Note: This would require shared data between teammates
    -- For now, just provide generic team advice
    
    if teamContext.isTeamGame then
        if myRole == "eco_backline" then
            table.insert(issues, {
                type = "team_eco_reminder",
                severity = "low",
                data = "Ensure team has frontline support"
            })
        elseif myRole == "frontline_aggressor" then
            table.insert(issues, {
                type = "team_front_reminder",
                severity = "low",
                data = "Protect eco teammates from raids"
            })
        end
    end
    
    return issues
end

-- ============================================================================
-- MASTER DETECTION FUNCTION
-- ============================================================================

-- Run all detection systems and return prioritized issues
function DETECTION.DetectAllIssues(resources, role, roleConstants, gameTime, expansionTracking, myTeamID)
    local allIssues = {}
    
    -- Economic detection
    local economicIssues = {}
    for _, issue in ipairs(DETECTION.Economic.DetectEnergyIssues(resources, role, roleConstants)) do
        table.insert(economicIssues, issue)
    end
    for _, issue in ipairs(DETECTION.Economic.DetectMetalIssues(resources, role, roleConstants, gameTime)) do
        table.insert(economicIssues, issue)
    end
    for _, issue in ipairs(DETECTION.Economic.DetectStorageIssues(resources, gameTime)) do
        table.insert(economicIssues, issue)
    end
    for _, issue in ipairs(DETECTION.Economic.DetectConverterOpportunity(resources, role, roleConstants)) do
        table.insert(economicIssues, issue)
    end
    
    -- Military detection
    local militaryIssues = {}
    for _, issue in ipairs(DETECTION.Military.DetectFactoryIssues(resources, role, roleConstants, gameTime)) do
        table.insert(militaryIssues, issue)
    end
    for _, issue in ipairs(DETECTION.Military.DetectIdleArmy(myTeamID, role, gameTime)) do
        table.insert(militaryIssues, issue)
    end
    for _, issue in ipairs(DETECTION.Military.DetectDefenseIssues(resources, role, roleConstants, gameTime)) do
        table.insert(militaryIssues, issue)
    end
    
    -- Build power detection
    local buildPowerIssues = {}
    for _, issue in ipairs(DETECTION.BuildPower.DetectBuildPowerIssues(resources, role, roleConstants, gameTime)) do
        table.insert(buildPowerIssues, issue)
    end
    
    -- Position detection
    local positionIssues = {}
    for _, issue in ipairs(DETECTION.Position.DetectOverextension(resources, role, gameTime)) do
        table.insert(positionIssues, issue)
    end
    if expansionTracking then
        for _, issue in ipairs(DETECTION.Position.DetectExpansionBlocking(expansionTracking, resources, gameTime)) do
            table.insert(positionIssues, issue)
        end
    end
    
    -- Combine all issues
    for _, issue in ipairs(economicIssues) do table.insert(allIssues, issue) end
    for _, issue in ipairs(militaryIssues) do table.insert(allIssues, issue) end
    for _, issue in ipairs(buildPowerIssues) do table.insert(allIssues, issue) end
    for _, issue in ipairs(positionIssues) do table.insert(allIssues, issue) end
    
    -- Sort by severity
    local severityOrder = { critical = 1, high = 2, medium = 3, low = 4 }
    table.sort(allIssues, function(a, b)
        return severityOrder[a.severity] < severityOrder[b.severity]
    end)
    
    return allIssues
end

return DETECTION