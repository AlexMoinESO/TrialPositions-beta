-- TrialPositions_Data.lua

TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.author = "@AlexMoin"

TP.ZONE_IDS = {
    HEL_RA_CITADEL = 636,
    SANCTUM_OPHIDIA = 639,
    MAW_OF_LORKHAJ = 725,
    HALLS_OF_FABRICATION = 975,
    ASYLUM_SANCTORIUM = 1000,
    CLOUDREST = 1051,
    SUNSPIRE = 1121,
    KYNES_AEGIS = 1196,
    ROCKGROVE = 1263,
    DREADSAIL_REEF = 1344,
    SANITYS_EDGE = 1427,
    LUCENT_CITADEL = 1478,
    OSSEIN_CAGE = 1548,
    OPULENT_ORDEAL = 1565,
}

TP.MECHANIC_KEYS = {
    HOF_LAST_BOSS = "assembly_general_execute",
    KNOT_HM = "arcane_knot_order_hm",
    KNOT_TIGHT_GRIP = "arcane_knot_order_tight_grip",
    DREADSAIL_INTERRUPTS_HM = "lylanar_turlassil_domes_interrupts_hm",
    LOKKESTIIZ_POSITIONS_HM = "lokkestiiz_positions_hm",
    YOLNAHKRIIN_HEAD_WING_HM = "yolnahkriin_head_wing_hm",
}

-- Add-on-only role marker; never passed to ESO's native role APIs.
TP.ASSIGNMENT_ROLE_ANY = "any"

TP.ASSIGNMENT_ROLE_LABELS = { tank = "Tank", healer = "Healer", dps = "DD", any = "Any" }

local function mechanic(key, displayName, legacyKeys, positions, options)
    local definition = {
        key = key,
        displayName = displayName,
        legacyKeys = legacyKeys,
        positions = positions,
    }

    if options then
        for optionKey, value in pairs(options) do
            definition[optionKey] = value
        end
    end

    return definition
end

local function roleAssignment(roleSlots)
    return {roleSlots = roleSlots}
end

TP.TRIALS = {

    {
        id = "hel_ra_citadel",
        name = "Hel Ra Citadel",
        zoneId = TP.ZONE_IDS.HEL_RA_CITADEL,
        mechanics = {

            mechanic("rokdun_kai_groups", "2 Groups", {"2Groups"}, {
                "Upstairs", "Upstairs", "Upstairs", "Upstairs",
                "Downstairs", "Downstairs", "Downstairs", "Downstairs",
            }),
        },
    },

    {
        id = "sanctum_ophidia",
        name = "Sanctum Ophidia",
        zoneId = TP.ZONE_IDS.SANCTUM_OPHIDIA,
        mechanics = {
            mechanic("sanctum_ophidia_groups", "2 Groups", {}, {
                "Group 1", "Group 1", "Group 1", "Group 1", "Group 1", "Group 1",
                "Group 2", "Group 2", "Group 2", "Group 2", "Group 2", "Group 2",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1},
                        healer = {2, 8},
                        dps = {3, 4, 5, 6, 9, 10, 11, 12},
                        any = {7},
                    }
                ),
            }),
        },
    },

    {
        id = "maw_of_lorkhaj",
        name = "Maw of Lorkhaj",
        zoneId = TP.ZONE_IDS.MAW_OF_LORKHAJ,
        mechanics = {

            mechanic("vashai_skinrai_groups", "2 Groups", {"2Groups"}, {
                "Exit", "Exit", "Exit", "Exit",
                "Entrance", "Entrance", "Entrance", "Entrance",
            }),

            mechanic("rakkhat_runners", "Runners", {"Runner"}, {"R.Left", "R.Middle", "R.Right"}),
        },
    },

    {
        id = "halls_of_fabrication",
        name = "Halls of Fabrication",
        zoneId = TP.ZONE_IDS.HALLS_OF_FABRICATION,
        mechanics = {

            mechanic("pinnacle_factotum_portals", "Portals", {"Portals"}, {"N", "S", "W", "E"}),

            mechanic("refabrication_committee_groups", "2 Groups", {"2Groups"}, {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),

            mechanic(TP.MECHANIC_KEYS.HOF_LAST_BOSS, "Execute", {"Last Boss"}, {
                "Orange 1", "Orange 2", "Red 1", "Red 2",
                "N", "N", "W", "W", "E", "E", "S", "S",
            }, {
                description = "Orange 1/2 = healers; Red 1/2 = tanks; two DPS per compass direction.",
                assignment = roleAssignment(
                    {
                        healer = {1, 2},
                        tank = {3, 4},
                        dps = {5, 6, 7, 8, 9, 10, 11, 12},
                    }
                ),
            }),
        },
    },

    {
        id = "asylum_sanctorium",
        name = "Asylum Sanctorium",
        zoneId = TP.ZONE_IDS.ASYLUM_SANCTORIUM,
        mechanics = {

            mechanic("saint_olms_positions", "Positions", {"Positions"}, {"1", "2", "3", "4", "5", "6", "7", "8"}),

            mechanic("saint_olms_kite_hh", "Kite (H-H)", {"Kite(H-H)"}, {"Front Kite", "Back Kite"}, {
                assignment = roleAssignment(
                    {healer = {1, 2}}
                ),
            }),

            mechanic("saint_olms_kite_ht", "Kite (H-T)", {"Kite(H-T)"}, {"Front Kite", "Back Kite", "Group Healer"}, {
                assignment = roleAssignment(
                    {healer = {1, 3}, tank = {2}}
                ),
            }),
        },
    },

    {
        id = "cloudrest",
        name = "Cloudrest",
        zoneId = TP.ZONE_IDS.CLOUDREST,
        mechanics = {

            mechanic("cloudrest_portals", "Portals", {"Portals"}, {"P1", "P1", "P2", "P2"}),

            mechanic("zmaja_orbs", "Orbs", {"Orbs"}, {"Orbs"}),
        },
    },

    {
        id = "sunspire",
        name = "Sunspire",
        zoneId = TP.ZONE_IDS.SUNSPIRE,
        mechanics = {

            mechanic("lokkestiiz_tombs_ddd", "Tombs (D-D-D)", {"Tombs(D-D-D)"}, {"T1", "T2", "T3", "Healer"}, {
                assignment = roleAssignment(
                    {healer = {4}, dps = {1, 2, 3}}
                ),
            }),

            mechanic("lokkestiiz_tombs_hhd", "Tombs (H-H-D)", {"Tombs(H-H-D)"}, {"T1", "T2", "T3"}, {
                assignment = roleAssignment(
                    {healer = {1, 2}, dps = {3}}
                ),
            }),

            mechanic("lokkestiiz_tombs_hm", "Tombs (HM)", {"Tombs(HM)"}, {"T1A", "T1B", "T2A", "T2B", "T3A", "T3B"}),

            mechanic(TP.MECHANIC_KEYS.LOKKESTIIZ_POSITIONS_HM, "Positions (HM)", {"Positions(HM)"}, {
                "Orange 1", "Orange 2", "1", "2", "3", "4", "5", "6", "7", "8",
            }, {
                assignment = roleAssignment(
                    {healer = {1, 2}, dps = {3, 4, 5, 6, 7, 8, 9, 10}}
                ),
            }),

            mechanic(TP.MECHANIC_KEYS.YOLNAHKRIIN_HEAD_WING_HM, "Head & Wing (HM)", {"Head&Wing(HM)"}, {
                "Head", "Head", "Head", "Head", "Head",
                "Wing", "Wing", "Wing", "Wing", "Wing",
            }, {
                assignment = roleAssignment(
                    {healer = {1, 6}, dps = {2, 3, 4, 5, 7, 8, 9, 10}}
                ),
            }),

            mechanic("nahviintaas_portals", "Portals", {"Portals"}, {"P.Left", "P.Middle", "P.Right"}),
        },
    },

    {
        id = "kynes_aegis",
        name = "Kyne's Aegis",
        zoneId = TP.ZONE_IDS.KYNES_AEGIS,
        mechanics = {

            mechanic("captain_vrol_positions", "Positions", {"Positions"}, {"1", "2", "3", "4", "5", "6", "7", "8"}),

            mechanic("captain_vrol_boat", "Boat", {"Boat"}, {"Boat"}),

            mechanic("lord_falgravn_conga", "Conga", {"Conga"}, {"1", "2", "3", "4", "5"}),

            mechanic("lord_falgravn_stacks_hm", "Stacks (HM)", {"Stack(HM)"}, {"1", "1", "2", "2", "3", "3", "4", "4"}),
        },
    },

    {
        id = "rockgrove",
        name = "Rockgrove",
        zoneId = TP.ZONE_IDS.ROCKGROVE,
        mechanics = {

            mechanic("oaxiltso_kite", "Kite", {"Kite"}, {"Kite"}),

            mechanic("bahsei_portals_hm", "Portals (HM)", {"Portals(HM)"}, {
                "Group 1", "Group 1", "Group 1",
                "Group 2", "Group 2", "Group 2",
            }, {
                assignment = roleAssignment(
                    {dps = {1, 2, 3, 4, 5, 6}}
                ),
            }),
        },
    },

    {
        id = "dreadsail_reef",
        name = "Dreadsail Reef",
        zoneId = TP.ZONE_IDS.DREADSAIL_REEF,
        mechanics = {

            mechanic("lylanar_turlassil_interrupts", "Interrupts", {"Interrupts"}, {"Exit.R & Swap", "Exit.L & Swap", "Entrance.R", "Entrance.L"}),

            mechanic(TP.MECHANIC_KEYS.DREADSAIL_INTERRUPTS_HM, "Domes & Interrupts (HM)", {"Interrupts(HM)"}, {
                "Dome: Exit.R", "Dome: Exit.L", "Dome: Entrance.R", "Dome: Entrance.L",
                "Interrupt: Exit.R", "Interrupt: Exit.L", "Interrupt: Entrance.R", "Interrupt: Entrance.L",
            }, {
                chatSections = {
                    {title = "DOME", first = 1, last = 4, prefix = "Dome: "},
                    {title = "INTERRUPT", first = 5, last = 8, prefix = "Interrupt: "},
                },
            }),

            mechanic("reef_guardian_reefs", "Reefs", {"Reefs"}, {"1+2-5-8", "3-6-9", "4-7-10"}),

            mechanic("reef_guardian_reefs_backup", "Reefs + Backup", {"Reefs(Backup)"}, {
                "1+2-5-8", "1+2-5-8", "3-6-9", "3-6-9", "4-7-10", "4-7-10",
            }),

            mechanic("tideborn_taleria_bridges", "Bridges", {"Bridges"}, {"B1", "B1", "B2", "B2", "B3", "B3"}),
        },
    },

    {
        id = "sanitys_edge",
        name = "Sanity's Edge",
        zoneId = TP.ZONE_IDS.SANITYS_EDGE,
        mechanics = {

            mechanic("yaseyla_portals", "Portals", {"Portals"}, {"P1", "P1", "P1", "P1", "P2", "P2", "P2", "P2"}),

            mechanic("sanitys_edge_groups", "2 Groups", {"2Groups"}, {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),

            mechanic("ansuul_portal", "Portal", {"Ansuul Portal"}, {"+Portal", "+Portal", "+Portal"}),
        },
    },

    {
        id = "lucent_citadel",
        name = "Lucent Citadel",
        zoneId = TP.ZONE_IDS.LUCENT_CITADEL,
        mechanics = {

            mechanic("ryelaz_zilyesset_groups", "2 Groups", {"2Groups"}, {"Dark", "Dark", "Dark", "Dark", "Light", "Light", "Light", "Light"}),

            mechanic("orphic_shattered_shard_mirrors", "Mirrors", {"Mirrors"}, {"N", "S", "E", "W", "NE", "SE", "SW", "NW"}),

            mechanic(TP.MECHANIC_KEYS.KNOT_HM, "Order (HM)", {"Knot(HM)", "Knot (THHT)"}, {
                "1", "2", "3", "4", "5", "6",
                "7", "8", "9", "10", "11", "12",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1, 4},
                        healer = {2, 3},
                        dps = {5, 6, 7, 8, 9, 10, 11, 12},
                    }
                ),
            }),

            mechanic(TP.MECHANIC_KEYS.KNOT_TIGHT_GRIP, "Order (Tight Grip)", {"Knot(Tight Grip)", "Knot (tight grip)"}, {
                "1", "2", "3", "4", "5", "6",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1, 4},
                        healer = {2, 3},
                        dps = {5, 6},
                    }
                ),
            }),

            mechanic("xoryn_positions_hm", "Positions (HM)", {"Xoryn(HM)"}, {
                "Orange1", "Orange2", "1", "2", "3",
                "4", "5", "6", "7", "8",
            }, {
                assignment = roleAssignment(
                    {
                        healer = {1, 2},
                        dps = {3, 4, 5, 6, 7, 8, 9, 10},
                    }
                ),
            }),
        },
    },

    {
        id = "ossein_cage",
        name = "Ossein Cage",
        zoneId = TP.ZONE_IDS.OSSEIN_CAGE,
        mechanics = {

            mechanic("shapers_of_flesh_portal", "Portal", {"Portal"}, {"+P", "+P", "+P", "+P", "Healer"}, {
                assignment = roleAssignment(
                    {healer = {5}, dps = {1, 2, 3, 4}}
                ),
            }),

            mechanic("ossein_cage_groups", "2 Groups", {"2Groups"}, {
                "Left", "Left", "Left", "Left",
                "Right", "Right", "Right", "Right",
            }),
        },
    },

    {
        id = "opulent_ordeal",
        name = "Opulent Ordeal",
        zoneId = TP.ZONE_IDS.OPULENT_ORDEAL,
        mechanics = {
            mechanic("opulent_ordeal_affinities_standard", "Affinities - Standard", {}, {
                "Orange", "Orange", "Orange",
                "Purple", "Purple", "Purple",
                "Red", "Red", "Red",
                "Neutral", "Neutral", "Neutral",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1, 4, 10},
                        healer = {5},
                        dps = {2, 3, 6, 7, 8, 9, 11, 12},
                    }
                ),
            }),

            mechanic("opulent_ordeal_affinities_balanced", "Affinities - Balanced", {}, {
                "Orange", "Orange", "Orange",
                "Purple", "Purple", "Purple",
                "Red", "Red", "Red",
                "Neutral", "Neutral", "Neutral",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1, 7, 10},
                        healer = {4, 11},
                        dps = {2, 3, 5, 6, 8, 9, 12},
                    }
                ),
            }),

            mechanic("opulent_ordeal_affinities_safe", "Affinities - Safe", {}, {
                "Orange", "Orange", "Orange",
                "Purple", "Purple", "Purple",
                "Red", "Red", "Red",
                "Neutral", "Neutral", "Neutral",
            }, {
                assignment = roleAssignment(
                    {
                        tank = {1, 4, 7, 10},
                        healer = {11},
                        dps = {2, 3, 5, 6, 8, 9, 12},
                    }
                ),
            }),
        },
    },

}

local Z = TP.ZONE_IDS
local encounterSpecs = {
    [Z.HEL_RA_CITADEL] = {{"Ra Kotu"}, {"Rok'dun & Kai", "rokdun_kai_groups"}, {"The Warrior"}},
    [Z.SANCTUM_OPHIDIA] = {{"Possessed Mantikora"}, {"Stonebreaker"}, {"Ozara"}, {"Feeding Pit"}, {"The Serpent"}},
    [Z.MAW_OF_LORKHAJ] = {{"Zhaj'hassa"}, {"Vashai & S'kinrai", "vashai_skinrai_groups"}, {"Rakkhat", "rakkhat_runners"}},
    [Z.HALLS_OF_FABRICATION] = {{"Hunter-Killers"}, {"Pinnacle Factotum", "pinnacle_factotum_portals"}, {"Archcustodian"},
        {"Refabrication Committee", "refabrication_committee_groups"}, {"Assembly General", "assembly_general_execute"}},
    [Z.ASYLUM_SANCTORIUM] = {{"Saint Llothis"}, {"Saint Felms"},
        {"Saint Olms", "saint_olms_positions", "saint_olms_kite_hh", "saint_olms_kite_ht"}},
    [Z.CLOUDREST] = {{"Galenwe"}, {"Relequen"}, {"Siroria"}, {"Z'Maja", "zmaja_orbs"}},
    [Z.SUNSPIRE] = {{"Lokkestiiz", "lokkestiiz_tombs_ddd", "lokkestiiz_tombs_hhd", "lokkestiiz_tombs_hm", "lokkestiiz_positions_hm"},
        {"Yolnahkriin", "yolnahkriin_head_wing_hm"}, {"Nahviintaas", "nahviintaas_portals"}},
    [Z.KYNES_AEGIS] = {{"Yandir"}, {"Captain Vrol", "captain_vrol_positions", "captain_vrol_boat"}, {"Lord Falgravn", "lord_falgravn_conga", "lord_falgravn_stacks_hm"}},
    [Z.ROCKGROVE] = {{"Basks-In-Snakes"}, {"Oaxiltso", "oaxiltso_kite"}, {"Flame-Herald Bahsei", "bahsei_portals_hm"},
        {"Ash Titan"}, {"Xalvakka"}},
    [Z.DREADSAIL_REEF] = {{"Lylanar & Turlassil", "lylanar_turlassil_interrupts", "lylanar_turlassil_domes_interrupts_hm"},
        {"Reef Guardian", "reef_guardian_reefs", "reef_guardian_reefs_backup"}, {"Bow Breaker"}, {"Sail Ripper"}, {"Tideborn Taleria", "tideborn_taleria_bridges"}},
    [Z.SANITYS_EDGE] = {{"Spiral Descender"}, {"Exarchanic Yaseyla", "yaseyla_portals"}, {"Archwizard Twelvane"},
        {"Ansuul", "ansuul_portal"}},
    [Z.LUCENT_CITADEL] = {{"Count Ryelaz & Zilyesset", "ryelaz_zilyesset_groups"}, {"Cavot Agnan"}, {"Orphic Shattered Shard", "orphic_shattered_shard_mirrors"},
        {"Arcane Knot", "arcane_knot_order_hm", "arcane_knot_order_tight_grip"}, {"Xoryn", "xoryn_positions_hm"}},
    [Z.OSSEIN_CAGE] = {{"Red Witch Gedna Relvel"}, {"Shapers of Flesh", "shapers_of_flesh_portal"}, {"Tortured Trio"},
        {"Jynorah & Skorkhif"}, {"Blood Drinker Thisa"}, {"Overfiend Kazpian"}},
    [Z.OPULENT_ORDEAL] = {{"Running Phase"}, {"Opulent Web Eater"}, {"Opulent Arid Varlet"}, {"Opulent Knightshade"}},
}

-- Keep existing layouts and full-name imports compatible with the concise headings.
local headingNames = {
    [Z.HEL_RA_CITADEL] = {["yokeda rok'dun & kai"] = "Rok'dun & Kai"},
    [Z.ASYLUM_SANCTORIUM] = {
        ["saint llothis the pious"] = "Saint Llothis",
        ["saint felms the bold"] = "Saint Felms",
        ["saint olms the just"] = "Saint Olms",
    },
    [Z.HALLS_OF_FABRICATION] = {["fabrication committee"] = "Refabrication Committee"},
    [Z.SANITYS_EDGE] = {["archwizard twelvane & chimera"] = "Archwizard Twelvane", ["ansuul the tormentor"] = "Ansuul"},
    [Z.KYNES_AEGIS] = {["yandir the butcher"] = "Yandir"},
    [Z.MAW_OF_LORKHAJ] = {["zhaj'hassa the forgotten"] = "Zhaj'hassa"},
}
for zone, specs in pairs(encounterSpecs) do
    local names = headingNames[zone] or {}
    headingNames[zone] = names
    for _, spec in ipairs(specs) do names[string.lower(spec[1])] = spec[1] end
end

function TP.CanonicalEncounterName(zone, name)
    local names = headingNames[zone]
    return type(name) == "string" and ((names and names[string.lower(name)]) or name) or name
end

TP.TRIALS_BY_ZONE_ID = {}
TP.TRIALS_BY_ID = {}
local stableMechanicKeys = {}

for trialIndex, trial in ipairs(TP.TRIALS) do
    assert(type(trial.id) == "string" and trial.id ~= "", "Trial requires a stable id.")
    assert(type(trial.name) == "string" and trial.name ~= "", "Trial requires a display name.")
    assert(type(trial.zoneId) == "number", "Trial " .. trial.id .. " requires a numeric zoneId.")
    assert(not TP.TRIALS_BY_ZONE_ID[trial.zoneId], "Duplicate trial Zone ID: " .. trial.zoneId)
    assert(not TP.TRIALS_BY_ID[trial.id], "Duplicate trial id: " .. trial.id)
    -- A supported trial can start with custom assignments only.
    assert(type(trial.mechanics) == "table",
        "Trial " .. trial.id .. " requires a mechanics table.")

    trial.index = trialIndex
    trial.mechanicOrder = {}
    trial.mechanicsByKey = {}
    local legacyMechanicKeys = {}

    for mechanicIndex, definition in ipairs(trial.mechanics) do
        assert(type(definition.key) == "string" and definition.key:match("^[a-z][a-z0-9_]*$"),
            "Mechanic in " .. trial.id .. " requires a stable identifier.")
        assert(not stableMechanicKeys[definition.key], "Duplicate mechanic ID: " .. definition.key .. ".")
        stableMechanicKeys[definition.key] = true
        assert(type(definition.displayName) == "string" and definition.displayName ~= "",
            "Mechanic " .. definition.key .. " requires a display name.")
        for _, legacyKey in ipairs(definition.legacyKeys) do
            assert(type(legacyKey) == "string" and legacyKey ~= "" and legacyKey ~= definition.key
                and not legacyMechanicKeys[legacyKey], "Duplicate or invalid legacy mechanic key: " .. tostring(legacyKey))
            legacyMechanicKeys[legacyKey] = true
        end
        assert(type(definition.positions) == "table" and #definition.positions > 0,
            "Mechanic " .. definition.key .. " in " .. trial.id .. " requires positions.")
        for positionIndex, positionLabel in ipairs(definition.positions) do
            assert(type(positionLabel) == "string" and positionLabel ~= "",
                "Invalid position label at slot " .. positionIndex .. " in " .. definition.key .. ".")
        end

        definition.index = mechanicIndex
        table.insert(trial.mechanicOrder, definition.key)
        trial.mechanicsByKey[definition.key] = definition

        if definition.chatSections then
            local sectionSlots = {}
            for _, section in ipairs(definition.chatSections) do
                assert(type(section.title) == "string" and section.title ~= "",
                    "Chat section in " .. definition.key .. " requires a title.")
                assert(type(section.first) == "number" and type(section.last) == "number"
                    and section.first >= 1 and section.last >= section.first
                    and section.last <= #definition.positions
                    and section.first % 1 == 0 and section.last % 1 == 0,
                    "Invalid chat section range in " .. definition.key .. ".")
                assert(type(section.prefix) == "string" and section.prefix ~= "",
                    "Chat section in " .. definition.key .. " requires a display prefix.")
                for slotIndex = section.first, section.last do
                    assert(not sectionSlots[slotIndex],
                        "Overlapping chat sections in " .. definition.key .. ".")
                    assert(string.sub(definition.positions[slotIndex], 1, #section.prefix) == section.prefix,
                        "Position label does not match chat section prefix in " .. definition.key .. ".")
                    sectionSlots[slotIndex] = true
                end
            end
        end

        if definition.assignment then
            local assignment = definition.assignment
            assert(type(assignment.roleSlots) == "table", "Invalid role slots in " .. definition.key)
            local coveredSlots = {}
            for roleName, slots in pairs(assignment.roleSlots) do
                assert(TP.ASSIGNMENT_ROLE_LABELS[roleName], "Unknown slot role in " .. definition.key)
                assert(type(slots) == "table" and #slots > 0,
                    "Missing role slots for " .. roleName .. " in " .. definition.key)
                for _, slotIndex in ipairs(slots) do
                    assert(type(slotIndex) == "number" and slotIndex >= 1
                        and slotIndex <= #definition.positions and slotIndex % 1 == 0,
                        "Invalid role slot in " .. definition.key)
                    assert(not coveredSlots[slotIndex], "Overlapping role slots in " .. definition.key)
                    coveredSlots[slotIndex] = roleName
                end
            end
            for slotIndex = 1, #definition.positions do
                assert(coveredSlots[slotIndex],
                    "Unassigned role slot " .. slotIndex .. " in " .. definition.key .. ".")
            end
        end

    end

    trial.encounters = {}
    local encounterNames = {}
    for _, spec in ipairs(encounterSpecs[trial.zoneId] or {}) do
        assert(not encounterNames[spec[1]] and spec[1] ~= "General", "Duplicate encounter: " .. spec[1])
        encounterNames[spec[1]] = true
        trial.encounters[#trial.encounters + 1] = spec[1]
        for i = 2, #spec do
            local definition = assert(trial.mechanicsByKey[spec[i]], "Unknown encounter assignment: " .. spec[i])
            assert(not definition.category, "Duplicate encounter assignment: " .. spec[i])
            definition.category = spec[1]
        end
    end
    for _, definition in ipairs(trial.mechanics) do
        definition.category = definition.category or "General"
    end

    TP.TRIALS_BY_ZONE_ID[trial.zoneId] = trial
    TP.TRIALS_BY_ID[trial.id] = trial
end

function TP.GetTrialData(zoneId)
    return TP.TRIALS_BY_ZONE_ID[tonumber(zoneId)]
end

function TP.GetTrialById(trialId)
    return TP.TRIALS_BY_ID[trialId]
end

function TP.GetMechanicDefinition(zoneId, mechanicKey)
    local trial = TP.GetTrialData(zoneId)
    return trial and trial.mechanicsByKey[mechanicKey] or nil
end

function TP.GetMechanicPositions(zoneId, mechanicKey)
    local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
    return definition and definition.positions or nil
end

function TP.GetMechanicOrder(zoneId)
    local trial = TP.GetTrialData(zoneId)
    return trial and trial.mechanicOrder or nil
end

function TP.GetMechanicAssignment(zoneId, mechanicKey)
    local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
    return definition and definition.assignment or nil
end

function TP.IsSupportedTrialZone(zoneId)
    return TP.GetTrialData(zoneId) ~= nil
end
