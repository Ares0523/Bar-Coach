--------------------------------------------------------------------------------
-- FILE: economy_strategies_data.lua
-- AUTHOR: The_Brain
-- DATE: 2025
-- DESCRIPTION: Comprehensive strategy database for BAR Economy Coach
--              Contains role definitions, strategies, and countermeasures
--------------------------------------------------------------------------------

local STRATEGIES_DB = {}

-- Role Definitions
STRATEGIES_DB.ROLES = {
    eco_backline = {
        name = "Eco Backline",
        short_name = "Eco",
        description = "Economy focus - support team with resources",
        color = {0.2, 0.8, 0.2, 1},
        priorities = {
            economy = 0.80,
            military = 0.10,
            defense = 0.10
        },
        playstyle = "Maximize resource generation, minimal military production, strong static defense"
    },
    
    flex_hybrid = {
        name = "Flex/Hybrid",
        short_name = "Flex",
        description = "Balanced economy and military",
        color = {0.2, 0.5, 0.9, 1},
        priorities = {
            economy = 0.50,
            military = 0.35,
            defense = 0.15
        },
        playstyle = "Adapt to game state, support where needed, maintain balanced growth"
    },
    
    frontline_aggressor = {
        name = "Frontline Aggressor",
        short_name = "Front",
        description = "Military focus - pressure and map control",
        color = {0.9, 0.3, 0.2, 1},
        priorities = {
            economy = 0.25,
            military = 0.60,
            defense = 0.15
        },
        playstyle = "Apply pressure, control metal spots, protect eco teammates"
    }
}

-- Constants per role
STRATEGIES_DB.ROLE_CONSTANTS = {
    eco_backline = {
        ENERGY_TO_METAL_IDEAL = 25,  -- Higher ratio for converters
        ENERGY_TO_METAL_MIN = 18,
        MAX_T1_FACTORIES = 1,
        MIN_CONSTRUCTORS = 4,
        IDEAL_CONSTRUCTORS = 8,
        CONVERTER_THRESHOLD = 200,  -- Start converters at 200 E/s
        DEFENSE_TURRETS_MIN = 4,
        METAL_PER_FACTORY = 15,
        T2_TRANSITION_METAL = 20,
        T2_TRANSITION_ENERGY = 400,
        PRIORITY_BUILDPOWER = true,
        PRIORITY_EXPANSION = true
    },
    
    flex_hybrid = {
        ENERGY_TO_METAL_IDEAL = 18,
        ENERGY_TO_METAL_MIN = 14,
        MAX_T1_FACTORIES = 2,
        MIN_CONSTRUCTORS = 3,
        IDEAL_CONSTRUCTORS = 5,
        CONVERTER_THRESHOLD = 250,
        DEFENSE_TURRETS_MIN = 3,
        METAL_PER_FACTORY = 12,
        T2_TRANSITION_METAL = 15,
        T2_TRANSITION_ENERGY = 300,
        PRIORITY_BUILDPOWER = false,
        PRIORITY_EXPANSION = true
    },
    
    frontline_aggressor = {
        ENERGY_TO_METAL_IDEAL = 15,
        ENERGY_TO_METAL_MIN = 12,
        MAX_T1_FACTORIES = 3,
        MIN_CONSTRUCTORS = 2,
        IDEAL_CONSTRUCTORS = 3,
        CONVERTER_THRESHOLD = 300,  -- Lower priority on converters
        DEFENSE_TURRETS_MIN = 2,
        METAL_PER_FACTORY = 8,
        T2_TRANSITION_METAL = 12,
        T2_TRANSITION_ENERGY = 250,
        PRIORITY_BUILDPOWER = false,
        PRIORITY_EXPANSION = false  -- Take territory via military
    }
}

-- Comprehensive Strategy Collection
STRATEGIES_DB.STRATEGIES = {
    -- ECO BACKLINE STRATEGIES
    eco_safe_boom = {
        name = "Safe Eco Boom",
        role = "eco_backline",
        description = "Maximum economic growth with strong defense",
        map_preference = "any",
        
        opening = {
            { task = "mex", target = 3, desc = "Secure 3 starting Metal Extractors" },
            { task = "energy", target = 5, desc = "Heavy energy investment (5+ solars/wind)" },
            { task = "factory", target = 1, desc = "Single factory for constructors" },
            { task = "constructor", target = 2, desc = "2 constructors immediately" },
            { task = "defense", target = 2, desc = "2 light laser towers" }
        },
        
        early = {
            { task = "mex", target = 10, desc = "Safe expansion to 10 extractors" },
            { task = "energy_ratio", ratio = 25, desc = "Maintain 25:1 energy ratio" },
            { task = "constructor", target = 6, desc = "Build 6+ constructors" },
            { task = "defense", target = 4, desc = "4+ defensive positions" },
            { task = "buildpower", target = 1000, desc = "Reach 1000+ build power" }
        },
        
        mid = {
            { task = "t2_transition", desc = "Tech 2 at 20+ Metal, 400+ Energy" },
            { task = "converter", target = 10, desc = "Build 10+ Metal Converters" },
            { task = "mex_upgrade", target = 8, desc = "Upgrade 8+ mexes to Tech 2" },
            { task = "buildpower", target = 2000, desc = "Massive build power (2000+)" },
            { task = "support_team", desc = "Share excess resources with frontline" }
        },
        
        late = {
            { task = "mass_production", desc = "Mass unit production for team" },
            { task = "experimental", desc = "Build game-ending units" },
            { task = "support_team", desc = "Constant resource sharing" }
        }
    },
    
    eco_aggressive_expand = {
        name = "Aggressive Eco Expand",
        role = "eco_backline",
        description = "Rapid expansion with calculated risks",
        map_preference = "metal_rich",
        
        opening = {
            { task = "mex", target = 4, desc = "Push to 4 extractors quickly" },
            { task = "energy", target = 4, desc = "Adequate energy (4 solars/wind)" },
            { task = "factory", target = 1, desc = "Single factory" },
            { task = "constructor", target = 3, desc = "3 constructors for fast expansion" }
        },
        
        early = {
            { task = "mex", target = 15, desc = "Aggressive push to 15 extractors" },
            { task = "energy_ratio", ratio = 20, desc = "Keep 20:1 ratio minimum" },
            { task = "constructor", target = 8, desc = "8+ constructors" },
            { task = "buildpower", target = 1200, desc = "High build power" },
            { task = "defense_key", desc = "Defend only key positions" }
        },
        
        mid = {
            { task = "converter", target = 15, desc = "Heavy converter investment" },
            { task = "t2_transition", desc = "Quick Tech 2 transition" },
            { task = "mex_upgrade", target = 10, desc = "Upgrade 10+ to Tech 2" },
            { task = "buildpower", target = 2500, desc = "Maximum build power" }
        },
        
        late = {
            { task = "dominate_eco", desc = "Eco advantage wins game" },
            { task = "mass_production", desc = "Outproduce enemy completely" }
        }
    },
    
    eco_converter_focus = {
        name = "Converter-Focused Eco",
        role = "eco_backline",
        description = "Early converter spam, minimal expansion",
        map_preference = "high_wind_tidal",
        
        opening = {
            { task = "mex", target = 3, desc = "Minimal starting extractors" },
            { task = "energy", target = 6, desc = "Heavy energy (6+ wind/tidal)" },
            { task = "factory", target = 1, desc = "Single factory" },
            { task = "constructor", target = 2, desc = "2 constructors" }
        },
        
        early = {
            { task = "energy", target = 15, desc = "Mass energy production" },
            { task = "converter", target = 8, desc = "Build 8 Metal Converters early" },
            { task = "mex", target = 6, desc = "Only safe extractors" },
            { task = "defense", target = 5, desc = "Heavy static defense" }
        },
        
        mid = {
            { task = "t2_transition", desc = "Tech 2 for better converters" },
            { task = "converter", target = 20, desc = "20+ Tech 2 converters" },
            { task = "fusion", target = 3, desc = "Build fusion reactors" },
            { task = "mex_upgrade", target = 6, desc = "Upgrade safe mexes" }
        },
        
        late = {
            { task = "converter_spam", desc = "Converter spam = unlimited metal" },
            { task = "experimental", desc = "Build experimentals" }
        }
    },
    
    -- FLEX/HYBRID STRATEGIES
    flex_balanced = {
        name = "Balanced Flex",
        role = "flex_hybrid",
        description = "Standard balanced gameplay",
        map_preference = "any",
        
        opening = {
            { task = "mex", target = 3, desc = "3 starting extractors" },
            { task = "energy", target = 3, desc = "3-4 energy buildings" },
            { task = "factory", target = 1, desc = "First factory" },
            { task = "constructor", target = 1, desc = "First constructor" },
            { task = "units", target = 5, desc = "5 raiders for map control" }
        },
        
        early = {
            { task = "mex", target = 10, desc = "Expand to 10 extractors" },
            { task = "energy_ratio", ratio = 18, desc = "18:1 energy ratio" },
            { task = "factory", target = 2, desc = "2 factories" },
            { task = "constructor", target = 4, desc = "4 constructors" },
            { task = "units", target = 15, desc = "Balanced army composition" },
            { task = "buildpower", target = 800, desc = "800 build power" }
        },
        
        mid = {
            { task = "mex", target = 15, desc = "15+ extractors" },
            { task = "t2_transition", desc = "Tech 2 when eco allows" },
            { task = "adapt_military", desc = "Counter enemy composition" },
            { task = "buildpower", target = 1200, desc = "1200+ build power" }
        },
        
        late = {
            { task = "dominate", desc = "Leverage eco or military advantage" },
            { task = "support_push", desc = "Support team pushes" }
        }
    },
    
    flex_eco_leaning = {
        name = "Eco-Leaning Flex",
        role = "flex_hybrid",
        description = "Flex with eco emphasis, limited military",
        map_preference = "safe_position",
        
        opening = {
            { task = "mex", target = 4, desc = "4 starting extractors" },
            { task = "energy", target = 4, desc = "4 energy buildings" },
            { task = "factory", target = 1, desc = "Single factory" },
            { task = "constructor", target = 2, desc = "2 constructors" }
        },
        
        early = {
            { task = "mex", target = 12, desc = "Push to 12 extractors" },
            { task = "energy_ratio", ratio = 20, desc = "Higher 20:1 ratio" },
            { task = "constructor", target = 5, desc = "5 constructors" },
            { task = "units", target = 10, desc = "Defensive army" },
            { task = "buildpower", target = 1000, desc = "Strong build power" }
        },
        
        mid = {
            { task = "converter", target = 8, desc = "8 converters" },
            { task = "t2_transition", desc = "Early Tech 2" },
            { task = "support_team", desc = "Share resources if possible" }
        },
        
        late = {
            { task = "eco_support", desc = "Support team with economy" }
        }
    },
    
    flex_military_leaning = {
        name = "Military-Leaning Flex",
        role = "flex_hybrid",
        description = "Flex with military emphasis, minimum eco",
        map_preference = "contested",
        
        opening = {
            { task = "mex", target = 3, desc = "3 extractors" },
            { task = "energy", target = 3, desc = "3 energy buildings" },
            { task = "factory", target = 1, desc = "Factory immediately" },
            { task = "units", target = 8, desc = "Early raiders" },
            { task = "constructor", target = 1, desc = "1 constructor" }
        },
        
        early = {
            { task = "factory", target = 2, desc = "2 factories" },
            { task = "mex", target = 8, desc = "Contest extractors" },
            { task = "units", target = 20, desc = "Strong army" },
            { task = "energy_ratio", ratio = 15, desc = "Minimum 15:1 ratio" },
            { task = "pressure", desc = "Constant pressure on enemy" }
        },
        
        mid = {
            { task = "control_metal", desc = "Control metal spots via military" },
            { task = "factory", target = 3, desc = "3+ factories" },
            { task = "adapt_units", desc = "Counter enemy units" }
        },
        
        late = {
            { task = "map_control", desc = "Dominate map through military" }
        }
    },
    
    -- FRONTLINE AGGRESSOR STRATEGIES
    frontline_raid_pressure = {
        name = "Raid Pressure",
        role = "frontline_aggressor",
        description = "Constant raiding and harassment",
        map_preference = "open_map",
        
        opening = {
            { task = "mex", target = 2, desc = "Minimal starting mexes" },
            { task = "energy", target = 2, desc = "Minimal energy" },
            { task = "factory", target = 1, desc = "Factory ASAP" },
            { task = "units", target = 8, desc = "8+ fast raiders" }
        },
        
        early = {
            { task = "raid", desc = "Constant raiding of enemy eco" },
            { task = "factory", target = 2, desc = "2 factories" },
            { task = "mex", target = 6, desc = "Steal contested mexes" },
            { task = "units", target = 25, desc = "Mobile army" },
            { task = "energy_ratio", ratio = 15, desc = "Minimum ratios" }
        },
        
        mid = {
            { task = "map_control", desc = "Control 60%+ of map" },
            { task = "deny_enemy", desc = "Deny enemy expansion" },
            { task = "factory", target = 3, desc = "3+ factories" },
            { task = "adapt_army", desc = "Counter enemy units" }
        },
        
        late = {
            { task = "overwhelm", desc = "Overwhelm with unit count" },
            { task = "protect_eco", desc = "Protect eco teammates" }
        }
    },
    
    frontline_tank_push = {
        name = "Tank Push",
        role = "frontline_aggressor",
        description = "Heavy assault with tanks",
        map_preference = "flat_terrain",
        
        opening = {
            { task = "mex", target = 3, desc = "3 extractors" },
            { task = "energy", target = 3, desc = "3 energy" },
            { task = "factory", target = 1, desc = "Tank factory" },
            { task = "units", target = 5, desc = "Initial tanks" }
        },
        
        early = {
            { task = "factory", target = 2, desc = "2 tank factories" },
            { task = "mex", target = 8, desc = "Secure forward mexes" },
            { task = "units", target = 20, desc = "Tank army" },
            { task = "push", desc = "Push forward slowly" },
            { task = "defense", target = 2, desc = "Forward defenses" }
        },
        
        mid = {
            { task = "t2_tanks", desc = "Transition to Tech 2 tanks" },
            { task = "breakthrough", desc = "Break enemy lines" },
            { task = "factory", target = 3, desc = "3+ factories" }
        },
        
        late = {
            { task = "dominate", desc = "Control map with heavy units" }
        }
    },
    
    frontline_air_dominance = {
        name = "Air Dominance",
        role = "frontline_aggressor",
        description = "Control skies, bomb enemy eco",
        map_preference = "any",
        
        opening = {
            { task = "mex", target = 3, desc = "3 extractors" },
            { task = "energy", target = 4, desc = "4+ energy (air is expensive)" },
            { task = "air_factory", target = 1, desc = "Air factory" },
            { task = "fighters", target = 6, desc = "6 fighters" }
        },
        
        early = {
            { task = "air_superiority", desc = "Win air superiority" },
            { task = "bombers", target = 4, desc = "4+ bombers" },
            { task = "bomb_eco", desc = "Bomb enemy metal extractors" },
            { task = "mex", target = 8, desc = "Secure safe mexes" },
            { task = "energy_ratio", ratio = 18, desc = "High energy for air" }
        },
        
        mid = {
            { task = "t2_air", desc = "Tech 2 air units" },
            { task = "gunships", target = 10, desc = "Gunship swarm" },
            { task = "deny_air", desc = "Prevent enemy air" }
        },
        
        late = {
            { task = "air_dominance", desc = "Total air control wins" }
        }
    }
}

-- Countermeasure Library
STRATEGIES_DB.COUNTERMEASURES = {
    -- Economic Countermeasures
    energy_stall = {
        eco_backline = {
            priority = "critical",
            actions = {
                { text = "Build 6+ energy buildings NOW", detail = "Eco role cannot afford energy stalls" },
                { text = "Pause all non-essential construction", detail = "Stop converters, defenses until energy stable" },
                { text = "Request energy from teammates", detail = "Ask flex/front for energy assistance" }
            },
            use_smart_recommendation = true
        },
        flex_hybrid = {
            priority = "critical",
            actions = {
                { text = "Build 4+ energy buildings", detail = "Quick energy fix needed" },
                { text = "Pause heavy construction", detail = "Stop factory assist until stable" }
            },
            use_smart_recommendation = true
        },
        frontline_aggressor = {
            priority = "high",
            actions = {
                { text = "Build 2-3 energy buildings", detail = "Minimum to sustain army" },
                { text = "Reduce factory production", detail = "Less units until energy fixed" }
            },
            use_smart_recommendation = true
        }
    },
    
    energy_deficit = {
        eco_backline = {
            priority = "high",
            actions = {
                { text = "Energy ratio too low - build more", detail = "Eco players need high energy for converters" }
            },
            use_smart_recommendation = true
        },
        flex_hybrid = {
            priority = "medium",
            actions = {
                { text = "Build more energy production", detail = "Maintain balanced energy ratio" }
            },
            use_smart_recommendation = true
        },
        frontline_aggressor = {
            priority = "medium",
            actions = {
                { text = "Add energy production", detail = "Keep energy sufficient for unit production" }
            },
            use_smart_recommendation = true
        }
    },
    
    metal_stall = {
        eco_backline = {
            priority = "critical",
            actions = {
                { text = "Build Metal Converters", detail = "You have energy - convert to metal" },
                { text = "Expand to more extractors", detail = "Primary job is metal generation" },
                { text = "Check if frontline is blocking expansion", detail = "Communicate need for territory" }
            }
        },
        flex_hybrid = {
            priority = "high",
            actions = {
                { text = "Capture more extractors", detail = "Balance military and expansion" },
                { text = "Consider converters if safe", detail = "If expansion too dangerous" }
            }
        },
        frontline_aggressor = {
            priority = "medium",
            actions = {
                { text = "Request metal from eco player", detail = "Your job is military, not metal" },
                { text = "Steal enemy extractors", detail = "Take their mexes" },
                { text = "Reclaim wreckage aggressively", detail = "Free metal from battles" }
            }
        }
    },
    
    -- Military Countermeasures
    enemy_raid = {
        eco_backline = {
            priority = "critical",
            actions = {
                { text = "Build defensive turrets immediately", detail = "4+ Light Laser Towers at mexes" },
                { text = "Alert frontline teammate", detail = "They should defend you" },
                { text = "Pull back constructors", detail = "Protect them from raiders" },
                { text = "Build mobile defense", detail = "Few raiders to patrol" }
            }
        },
        flex_hybrid = {
            priority = "high",
            actions = {
                { text = "Counter-raid with mobile units", detail = "Chase down raiders" },
                { text = "Build defensive turrets", detail = "3+ at key positions" },
                { text = "Defend eco player if you have one", detail = "Protect teammate" }
            }
        },
        frontline_aggressor = {
            priority = "medium",
            actions = {
                { text = "Hunt down raiders", detail = "Your units should handle this" },
                { text = "Minimal static defense", detail = "Mobile units preferred" },
                { text = "Counter-raid enemy eco", detail = "Offense is defense" }
            }
        }
    },
    
    enemy_bombers = {
        eco_backline = {
            priority = "critical",
            actions = {
                { text = "Build AA turrets IMMEDIATELY", detail = "10+ AA towers" },
                { text = "Space out economy buildings", detail = "Reduce bomber efficiency" },
                { text = "Request air support", detail = "Need fighters from team" },
                { text = "Build mobile AA", detail = "AA vehicles to supplement" }
            }
        },
        flex_hybrid = {
            priority = "high",
            actions = {
                { text = "Build fighters if you have air", detail = "Counter in air" },
                { text = "Build AA turrets", detail = "5+ at key positions" },
                { text = "Mobile AA units", detail = "AA vehicles" }
            }
        },
        frontline_aggressor = {
            priority = "high",
            actions = {
                { text = "Build fighters to protect team", detail = "Your job to defend eco" },
                { text = "AA turrets at forward bases", detail = "3+ minimum" },
                { text = "Bombers counter bombers", detail = "If you have air factory" }
            }
        }
    },
    
    no_defense = {
        eco_backline = {
            priority = "high",
            actions = {
                { text = "Build 6+ Light Laser Towers", detail = "Eco must be defended" },
                { text = "Perimeter defense", detail = "Ring of turrets around base" },
                { text = "Constructor on patrol", detail = "Quick repairs" }
            }
        },
        flex_hybrid = {
            priority = "medium",
            actions = {
                { text = "Mix of static and mobile", detail = "3 turrets + mobile army" },
                { text = "Key point defense", detail = "Defend critical areas only" }
            }
        },
        frontline_aggressor = {
            priority = "low",
            actions = {
                { text = "Minimal static defense", detail = "2 turrets maximum" },
                { text = "Army is your defense", detail = "Mobile units better" }
            }
        }
    },
    
    idle_army = {
        eco_backline = {
            priority = "low",
            actions = {
                { text = "Patrol army around base", detail = "Set patrol routes" },
                { text = "You shouldn't have large army", detail = "Eco role means minimal military" }
            }
        },
        flex_hybrid = {
            priority = "high",
            actions = {
                { text = "Attack or defend", detail = "Idle army wastes eco investment" },
                { text = "Support frontline push", detail = "Help frontline player" },
                { text = "Patrol contested areas", detail = "Deny enemy expansion" }
            }
        },
        frontline_aggressor = {
            priority = "critical",
            actions = {
                { text = "ATTACK NOW", detail = "Frontline role means constant action" },
                { text = "Raid enemy eco", detail = "Hit their metal extractors" },
                { text = "Control metal spots", detail = "Take territory" },
                { text = "Idle army = wasted metal", detail = "You must be aggressive" }
            }
        }
    },
    
    -- Positional Countermeasures
    overextended = {
        eco_backline = {
            priority = "high",
            actions = {
                { text = "Pull back to safe territory", detail = "Eco should be in back" },
                { text = "Let frontline take forward mexes", detail = "Not your job" },
                { text = "Focus on safe extractors", detail = "Defend what you have" }
            }
        },
        flex_hybrid = {
            priority = "medium",
            actions = {
                { text = "Consolidate position", detail = "Defend what you took" },
                { text = "Build forward defense", detail = "Turrets at new territory" }
            }
        },
        frontline_aggressor = {
            priority = "low",
            actions = {
                { text = "Overextension is risky but acceptable", detail = "Aggression is your role" },
                { text = "Ensure you can retreat", detail = "Don't get surrounded" }
            }
        }
    },
    
    losing_territory = {
        eco_backline = {
            priority = "critical",
            actions = {
                { text = "Request help from frontline", detail = "They should defend you" },
                { text = "Heavy static defense", detail = "10+ turrets" },
                { text = "Switch to converters", detail = "Can't expand = must convert" }
            }
        },
        flex_hybrid = {
            priority = "high",
            actions = {
                { text = "Counter-attack", detail = "Retake lost ground" },
                { text = "Build defensive line", detail = "Stop the bleeding" },
                { text = "Reclaim lost buildings", detail = "Deny enemy metal" }
            }
        },
        frontline_aggressor = {
            priority = "critical",
            actions = {
                { text = "This is your job to prevent", detail = "Frontline failing" },
                { text = "Aggressive counter-push", detail = "Take back territory" },
                { text = "You may need to switch roles", detail = "Consider going defensive" }
            }
        }
    }
}

-- Smart Energy Recommendation System
-- Considers: map conditions, production focus (air/sea/land), and role
STRATEGIES_DB.GetEnergyRecommendation = function(mapWindMin, mapWindMax, mapTidalStrength, productionFocus)
    local avgWind = (mapWindMin + mapWindMax) / 2
    local recommendations = {}
    
    -- Energy requirements by unit type
    local energyNeeds = {
        air = "very_high",     -- Aircraft are energy hungry
        sea = "high",          -- Ships need good energy
        land = "moderate"      -- Tanks are less energy dependent
    }
    
    local currentNeed = energyNeeds[productionFocus.primary] or "moderate"
    
    -- Priority 1: Tidal for sea/air players (if available)
    if mapTidalStrength > 15 then
        if productionFocus.is_sea then
            table.insert(recommendations, {
                type = "tidal",
                priority = "high",
                reason = string.format("Naval production + strong tidal (%.0f) = perfect match", mapTidalStrength),
                description = "Build Tidal Generators - consistent energy for ships"
            })
        elseif productionFocus.is_air then
            table.insert(recommendations, {
                type = "tidal",
                priority = "high",
                reason = string.format("Air production needs reliable energy - tidal (%.0f) is perfect", mapTidalStrength),
                description = "Build Tidal Generators - aircraft need constant power"
            })
        else
            table.insert(recommendations, {
                type = "tidal",
                priority = "medium",
                reason = string.format("Strong tidal (%.0f) available", mapTidalStrength),
                description = "Build Tidal Generators - best energy source on this map"
            })
        end
    end
    
    -- Priority 2: Wind for air players or good wind maps
    if avgWind > 7 then
        if productionFocus.is_air then
            table.insert(recommendations, {
                type = "wind",
                priority = "high",
                reason = string.format("Air units need lots of energy - wind (%.1f) is good", avgWind),
                description = "Build Wind Turbines - cheap energy for aircraft"
            })
        else
            table.insert(recommendations, {
                type = "wind",
                priority = "medium",
                reason = string.format("Good wind (%.1f)", avgWind),
                description = "Build Wind Turbines - better than solar on this map"
            })
        end
    end
    
    -- Priority 3: Solar as fallback or for land-focused players
    if avgWind <= 7 and mapTidalStrength <= 15 then
        table.insert(recommendations, {
            type = "solar",
            priority = productionFocus.is_land and "high" or "medium",
            reason = string.format("Low wind (%.1f), no tidal - solar is reliable", avgWind),
            description = "Build Solar Collectors - most reliable option"
        })
    end
    
    -- Add context about energy needs
    local context = ""
    if productionFocus.is_air then
        context = "IMPORTANT: Air production is extremely energy-hungry - build 2x more energy than normal"
    elseif productionFocus.is_sea then
        context = "NOTE: Naval units need significant energy - prioritize energy production"
    elseif productionFocus.is_land then
        context = "Land units have moderate energy needs - standard ratios work well"
    end
    
    -- Sort by priority
    table.sort(recommendations, function(a, b)
        local priorityOrder = { high = 1, medium = 2, low = 3 }
        return priorityOrder[a.priority] < priorityOrder[b.priority]
    end)
    
    return {
        recommendations = recommendations,
        context = context,
        primary = recommendations[1],
        energyNeed = currentNeed
    }
end

-- Role-specific milestones (time-based expectations)
STRATEGIES_DB.MILESTONES = {
    eco_backline = {
        ["2:00"] = { metal = 5, energy = 100, desc = "Early eco base established" },
        ["5:00"] = { metal = 10, energy = 250, desc = "Expansion phase complete" },
        ["10:00"] = { metal = 15, energy = 500, constructors = 6, desc = "Strong eco backbone" },
        ["15:00"] = { metal = 20, energy = 800, converters = 8, desc = "Converter economy online" },
        ["20:00"] = { tech2 = true, buildpower = 2000, desc = "Tech 2 mass production" }
    },
    
    flex_hybrid = {
        ["2:00"] = { metal = 4, energy = 75, units = 5, desc = "Balanced start" },
        ["5:00"] = { metal = 8, energy = 150, units = 15, desc = "Early presence" },
        ["10:00"] = { metal = 12, energy = 300, units = 25, desc = "Army + eco growing" },
        ["15:00"] = { metal = 15, energy = 400, desc = "Adapt to situation" },
        ["20:00"] = { desc = "Leverage advantage (eco or military)" }
    },
    
    frontline_aggressor = {
        ["2:00"] = { units = 8, desc = "Early raiders on map" },
        ["5:00"] = { units = 20, metal = 6, desc = "Raiding enemy eco" },
        ["10:00"] = { units = 35, factories = 2, desc = "Constant pressure" },
        ["15:00"] = { units = 50, map_control = 0.6, desc = "Map control achieved" },
        ["20:00"] = { desc = "Overwhelm enemy with numbers" }
    }
}

return STRATEGIES_DB