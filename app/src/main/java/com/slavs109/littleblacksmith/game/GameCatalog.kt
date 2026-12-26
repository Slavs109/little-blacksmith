package com.slavs109.littleblacksmith.game

object GameCatalog {
    fun buildingName(id: BuildingId): String = when (id) {
        BuildingId.KEEP -> "Keep"
        BuildingId.FARMSTEAD -> "Farmstead"
        BuildingId.LUMBER_MILL -> "Lumber Mill"
        BuildingId.FORGE -> "Blacksmith Forge"
        BuildingId.MARKET -> "Market Hall"
        BuildingId.BARRACKS -> "Barracks"
        BuildingId.GRANARY -> "Granary"
    }

    fun buildingBlurb(id: BuildingId): String = when (id) {
        BuildingId.KEEP -> "Raises housing, tax gold, and the royal banner."
        BuildingId.FARMSTEAD -> "Fields that feed the realm, richest in harvest months."
        BuildingId.LUMBER_MILL -> "Turns forest timber into beams for every upgrade."
        BuildingId.FORGE -> "Mines iron and tempers weapons and armor for the host."
        BuildingId.MARKET -> "Summer traders turn surplus goods into gold."
        BuildingId.BARRACKS -> "Trains soldiers and raises the army cap."
        BuildingId.GRANARY -> "Stores grain and softens winter hunger."
    }

    fun terrainName(terrain: Terrain): String = when (terrain) {
        Terrain.PLAINS -> "Plains"
        Terrain.FOREST -> "Forest"
        Terrain.HILLS -> "Hills"
        Terrain.FORTRESS -> "Fortress"
    }

    fun unitName(type: UnitType): String = when (type) {
        UnitType.INFANTRY -> "Infantry"
        UnitType.ARCHERS -> "Archers"
        UnitType.CAVALRY -> "Cavalry"
    }

    fun stanceName(stance: Stance): String = when (stance) {
        Stance.SHIELD_WALL -> "Shield Wall"
        Stance.ARCHER_VOLLEY -> "Archer Volley"
        Stance.FLANKING_CHARGE -> "Flanking Charge"
        Stance.RALLY -> "Rally"
    }

    fun stanceBlurb(stance: Stance): String = when (stance) {
        Stance.SHIELD_WALL -> "Infantry hold. Strong versus cavalry, weaker versus arrows."
        Stance.ARCHER_VOLLEY -> "Archers darken the sky. Strong versus infantry."
        Stance.FLANKING_CHARGE -> "Cavalry sweep the flank. Strong versus archers."
        Stance.RALLY -> "Horns lift morale and steady every rank."
    }

    fun startingTerritories(): List<Territory> = listOf(
        Territory("millford", "Millford", Terrain.PLAINS, Army(3, 1, 0), 18, 10),
        Territory("oakwatch", "Oakwatch", Terrain.FOREST, Army(2, 3, 1), 16, 8),
        Territory("cairn", "Cairn Ridge", Terrain.HILLS, Army(4, 2, 1), 22, 6),
        Territory("reedmere", "Reedmere", Terrain.PLAINS, Army(5, 2, 1), 24, 12),
        Territory("thornwood", "Thornwood", Terrain.FOREST, Army(3, 4, 2), 20, 8),
        Territory("highcairn", "Highcairn", Terrain.HILLS, Army(5, 3, 2), 28, 8),
        Territory("ironkeep", "Ironkeep", Terrain.FORTRESS, Army(7, 4, 3), 40, 14)
    )

    fun decrees(): List<Decree> = listOf(
        Decree(
            id = "spring_fair",
            title = "The Lantern Fair",
            body = "Peddlers hang brass lanterns along the market lane. Some pay the Crown. Others pay whoever holds the knife.",
            season = Season.SPRING,
            left =
            DecreeChoice(
                id = "fair_welcome",
                label = "Welcome the fair",
                summary = "Gold and morale rise; grain stores dip from the feast.",
                gold = 22,
                grain = -8,
                morale = 6
            ),
            right =
            DecreeChoice(
                id = "fair_tax",
                label = "Levy a stall tax",
                summary = "The treasury fattens. The commons mutter, and dread walks the lane.",
                gold = 34,
                morale = -5,
                diplomacy = -2
            )
        ),
        Decree(
            id = "summer_caravan",
            title = "A Dusty Caravan",
            body = "Southern wagons arrive with iron, rumor, and men who will fight for coin.",
            season = Season.SUMMER,
            left =
            DecreeChoice(
                id = "caravan_trade",
                label = "Trade timber for iron",
                summary = "Lose timber, gain iron and a little gold.",
                timber = -12,
                iron = 10,
                gold = 8
            ),
            right =
            DecreeChoice(
                id = "caravan_escort",
                label = "Hire their outriders",
                summary = "Pay gold to add cavalry and goodwill.",
                gold = -18,
                cavalry = 1,
                diplomacy = 4
            )
        ),
        Decree(
            id = "autumn_tithe",
            title = "Harvest Tithe",
            body = "The reeves lay sheaves at the Keep steps. A light hand buys loyalty. A heavy hand fills the granary.",
            season = Season.AUTUMN,
            left =
            DecreeChoice(
                id = "tithe_light",
                label = "Take a light tithe",
                summary = "Modest grain, grateful villages.",
                grain = 16,
                morale = 5
            ),
            right =
            DecreeChoice(
                id = "tithe_heavy",
                label = "Fill the granary",
                summary = "A heavy tithe feeds winter and angers farmers.",
                grain = 32,
                morale = -8
            )
        ),
        Decree(
            id = "winter_wolves",
            title = "Wolves at the Fold",
            body = "Snow hides pawprints around the sheepfolds. The night watch asks for spears or a hunt.",
            season = Season.WINTER,
            left =
            DecreeChoice(
                id = "wolves_hunt",
                label = "Send a hunting party",
                summary = "Spend grain to save livestock and morale.",
                grain = -10,
                morale = 4,
                infantry = 1
            ),
            right =
            DecreeChoice(
                id = "wolves_walls",
                label = "Bar the gates",
                summary = "Keep the host safe; lose grain to the packs.",
                grain = -18,
                morale = -3
            )
        ),
        Decree(
            id = "border_envoy",
            title = "An Envoy from Ironkeep",
            body = "A rider in black iron offers a year of uneasy peace if Crownfall will kneel and send tribute.",
            season = null,
            left =
            DecreeChoice(
                id = "envoy_tribute",
                label = "Pay the tribute",
                summary = "Gold leaves the vault; diplomacy improves.",
                gold = -24,
                diplomacy = 8,
                morale = 2
            ),
            right =
            DecreeChoice(
                id = "envoy_refuse",
                label = "Refuse the demand",
                summary = "Pride lifts the host; the border cools.",
                morale = 4,
                diplomacy = -8,
                infantry = 1
            )
        ),
        Decree(
            id = "forge_guild",
            title = "The Smiths' Petition",
            body = "The forge guild asks for charcoal and a seat at court. Refuse, and their hammers may serve another lord.",
            season = null,
            left =
            DecreeChoice(
                id = "guild_grant",
                label = "Grant charcoal and honor",
                summary = "Spend timber, gain iron and a steadier forge.",
                timber = -10,
                iron = 8,
                morale = 3
            ),
            right =
            DecreeChoice(
                id = "guild_levy",
                label = "Demand a royal levy",
                summary = "Take gold from the guild and sour their hammers.",
                gold = 16,
                morale = -4
            )
        ),
        Decree(
            id = "bard_omen",
            title = "A Bard's Omen",
            body = "A traveling singer claims the next battle will favor the patient shield. Songs can steady a hall, or empty it.",
            season = null,
            left =
            DecreeChoice(
                id = "bard_feast",
                label = "Feast the hall",
                summary = "Spend grain for morale and a loyal song.",
                grain = -6,
                gold = -6,
                morale = 7
            ),
            right =
            DecreeChoice(
                id = "bard_dismiss",
                label = "Dismiss the omen",
                summary = "Save the stores; the hall grows quiet.",
                morale = -2
            )
        ),
        Decree(
            id = "militia_call",
            title = "Call of the Militia",
            body = "Village captains offer spears if the Crown will spare grain. Hungry men make poor soldiers and worse subjects.",
            season = null,
            left =
            DecreeChoice(
                id = "militia_raise",
                label = "Raise the levy",
                summary = "Spend grain to add infantry and archers.",
                grain = -12,
                infantry = 2,
                archers = 1
            ),
            right =
            DecreeChoice(
                id = "militia_spare",
                label = "Leave them to the fields",
                summary = "Harvest labor stays home; morale holds.",
                grain = 8,
                morale = 2
            )
        )
    )
}
