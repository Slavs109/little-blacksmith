package com.slavs109.littleblacksmith.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.GameViewModel
import com.slavs109.littleblacksmith.game.BattlePhase
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.DecreeChoice
import com.slavs109.littleblacksmith.game.EconomyEngine
import com.slavs109.littleblacksmith.game.GameCatalog
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.MAX_BUILDING_LEVEL
import com.slavs109.littleblacksmith.game.MAX_FORGE_TIER
import com.slavs109.littleblacksmith.game.Stance
import com.slavs109.littleblacksmith.game.UnitType
import com.slavs109.littleblacksmith.game.UpgradeCost

enum class CrownfallTab { KINGDOM, COURT, MAP, ARMY, LORE }

data class CrownfallActions(
    val onTab: (CrownfallTab) -> Unit = {},
    val onSettings: () -> Unit = {},
    val onCloseSettings: () -> Unit = {},
    val onToggleMusic: () -> Unit = {},
    val onUpgrade: (BuildingId) -> Unit = {},
    val onWorkers: (com.slavs109.littleblacksmith.game.Workers) -> Unit = {},
    val onHoldCourt: () -> Unit = {},
    val onDecree: (String) -> Unit = {},
    val onMarch: (String) -> Unit = {},
    val onStance: (Stance) -> Unit = {},
    val onFight: () -> Unit = {},
    val onCloseBattle: () -> Unit = {},
    val onRecruit: (UnitType) -> Unit = {},
    val onForge: (Boolean) -> Unit = {},
    val onSetting: (String, Boolean) -> Unit = { _, _ -> },
    val onTutorial: () -> Unit = {},
    val onHaptic: () -> Unit = {}
)

@Composable
fun CrownfallApp(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(CrownfallTab.KINGDOM) }
    var showSettings by rememberSaveable { mutableStateOf(false) }
    CrownfallGameUi(
        state = state,
        tab = tab,
        showSettings = showSettings,
        actions =
        CrownfallActions(
            onTab = {
                tab = it
                onHaptic()
            },
            onSettings = { showSettings = true },
            onCloseSettings = { showSettings = false },
            onToggleMusic = { viewModel.updateSettings(state.settings.copy(music = !state.settings.music)) },
            onUpgrade = viewModel::upgrade,
            onWorkers = viewModel::workers,
            onHoldCourt = viewModel::holdCourt,
            onDecree = viewModel::chooseDecree,
            onMarch = viewModel::march,
            onStance = viewModel::stance,
            onFight = viewModel::fight,
            onCloseBattle = viewModel::closeBattle,
            onRecruit = viewModel::recruit,
            onForge = viewModel::forge,
            onSetting = { key, value ->
                val next =
                    when (key) {
                        "music" -> state.settings.copy(music = value)
                        "sfx" -> state.settings.copy(sfx = value)
                        "haptics" -> state.settings.copy(haptics = value)
                        else -> state.settings.copy(reducedMotion = value)
                    }
                viewModel.updateSettings(next)
            },
            onTutorial = viewModel::markTutorialSeen,
            onHaptic = onHaptic
        )
    )
}

@Composable
fun CrownfallGameUi(
    state: GameState,
    tab: CrownfallTab,
    showSettings: Boolean,
    actions: CrownfallActions,
    selectedBuilding: BuildingId? = null,
    selectedTerritoryId: String? = null
) {
    var building by rememberSaveable { mutableStateOf(selectedBuilding?.name) }
    var territory by rememberSaveable { mutableStateOf(selectedTerritoryId ?: state.territories.first().id) }
    val focused = building?.let { name -> BuildingId.entries.find { it.name == name } }
    Scaffold(
        containerColor = ForestDeep,
        bottomBar = { WarTableNav(tab, actions) }
    ) { padding ->
        Column(
            modifier =
            Modifier
                .fillMaxSize()
                .padding(padding)
                .background(ForestDeep)
        ) {
            Header(state, actions)
            ResourceBar(state)
            Box(Modifier.weight(1f)) {
                when {
                    showSettings -> SettingsPane(state, actions)
                    state.battle != null -> BattlePane(state, actions)
                    state.pendingDecree != null -> DecreePane(state, actions)
                    tab == CrownfallTab.KINGDOM ->
                        KingdomPane(state, focused, { building = it.name }, actions)
                    tab == CrownfallTab.COURT -> CourtPane(state, actions)
                    tab == CrownfallTab.MAP -> MapPane(state, territory, { territory = it }, actions)
                    tab == CrownfallTab.ARMY -> ArmyPane(state, actions)
                    else -> ChroniclePane(state)
                }
            }
        }
    }
}

@Composable
private fun Header(state: GameState, actions: CrownfallActions) {
    val authority = crownAuthority(state.resources.morale, state.diplomacy)
    Row(
        modifier =
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically
    ) {
        Column(Modifier.weight(1f)) {
            Text("CROWNFALL", style = MaterialTheme.typography.displayLarge)
            Text(
                "${state.season.displayName} · Year ${state.year} · Turn ${state.turn}",
                color = Cream,
                style = MaterialTheme.typography.bodyMedium
            )
            Text(
                "Crown Authority $authority  ·  Dread ${dreadFrom(authority)}",
                color = Lantern,
                style = MaterialTheme.typography.bodyMedium
            )
        }
        Spacer(Modifier.width(12.dp))
        IconRoundButton("Music", onClick = actions.onToggleMusic) {
            Text(if (state.settings.music) "ON" else "OFF", color = Lantern, style = MaterialTheme.typography.labelLarge)
        }
        Spacer(Modifier.width(8.dp))
        IconRoundButton("Settings", onClick = actions.onSettings) {
            GearGlyph()
        }
    }
}

@Composable
private fun IconRoundButton(label: String, onClick: () -> Unit, content: @Composable () -> Unit) {
    Box(
        modifier =
        Modifier
            .size(48.dp)
            .clip(CircleShape)
            .background(Gunmetal)
            .border(1.dp, Lantern, CircleShape)
            .clickable(onClick = onClick)
            .semantics { contentDescription = label },
        contentAlignment = Alignment.Center
    ) { content() }
}

@Composable
private fun ResourceBar(state: GameState) {
    val r = state.resources
    val tick = EconomyEngine.hourlyProduction(state)
    Row(
        modifier =
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 8.dp)
            .clip(RoundedCornerShape(8.dp))
            .background(Brush.verticalGradient(listOf(Gunmetal, Forest)))
            .border(1.dp, Lantern, RoundedCornerShape(8.dp))
            .padding(horizontal = 8.dp, vertical = 8.dp)
            .semantics { contentDescription = "Gold ${r.gold} Grain ${r.grain} Timber ${r.timber} Iron ${r.iron}" },
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        ResourceChip(HudIcon.GOLD, "Gold", r.gold, tick.gold)
        ResourceChip(HudIcon.GRAIN, "Grain", r.grain, tick.grain)
        ResourceChip(HudIcon.TIMBER, "Timber", r.timber, tick.timber)
        ResourceChip(HudIcon.IRON, "Iron", r.iron, tick.iron)
        ResourceChip(HudIcon.FOLK, "Folk", r.population, 0)
        ResourceChip(HudIcon.MORALE, "Morale", r.morale, tick.moraleDelta)
    }
}

@Composable
private fun ResourceChip(icon: HudIcon, label: String, value: Int, delta: Int) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        HudGlyph(icon, tint = Lantern)
        Text("$label $value", color = Cream, style = MaterialTheme.typography.bodyMedium)
        val deltaText =
            when {
                delta > 0 -> "+$delta"
                delta < 0 -> "$delta"
                else -> "·"
            }
        Text(deltaText, color = if (delta < 0) Oxblood else Lantern, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
private fun WarTableNav(tab: CrownfallTab, actions: CrownfallActions) {
    Row(
        modifier =
        Modifier
            .fillMaxWidth()
            .background(ForestDeep)
            .border(1.dp, Lantern)
            .padding(vertical = 6.dp),
        horizontalArrangement = Arrangement.SpaceEvenly
    ) {
        NavItem(CrownfallTab.KINGDOM, "Kingdom", NavIcon.KEEP, tab, actions)
        NavItem(CrownfallTab.COURT, "Court", NavIcon.SCROLL, tab, actions)
        NavItem(CrownfallTab.MAP, "Map", NavIcon.MAP, tab, actions)
        NavItem(CrownfallTab.ARMY, "Army", NavIcon.SWORDS, tab, actions)
        NavItem(CrownfallTab.LORE, "Lore", NavIcon.BOOK, tab, actions)
    }
}

@Composable
private fun NavItem(item: CrownfallTab, label: String, icon: NavIcon, current: CrownfallTab, actions: CrownfallActions) {
    val selected = item == current
    Column(
        modifier =
        Modifier
            .heightIn(min = 56.dp)
            .clip(RoundedCornerShape(8.dp))
            .background(if (selected) Clay else ForestDeep)
            .border(1.dp, if (selected) Lantern else Gunmetal, RoundedCornerShape(8.dp))
            .clickable { actions.onTab(item) }
            .padding(horizontal = 10.dp, vertical = 4.dp)
            .semantics { contentDescription = label },
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        NavGlyph(icon, selected)
        Text(label, color = Cream, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
private fun KingdomPane(state: GameState, selected: BuildingId?, onSelect: (BuildingId) -> Unit, actions: CrownfallActions) {
    Column(
        modifier =
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        if (!state.tutorialSeen) {
            LedgerCard {
                Text("THE VALLEY WAITS", style = MaterialTheme.typography.headlineMedium)
                Text(
                    "Raise the keep, hold a hard court each season, temper steel at the forge, and march on rival lords.",
                    style = MaterialTheme.typography.bodyLarge
                )
                BrassButton("Begin the reign") {
                    actions.onTutorial()
                    actions.onHaptic()
                }
            }
        }
        KingdomDiorama(state, selected = selected, onSelect = onSelect)
        Text("THE REALM", style = MaterialTheme.typography.headlineMedium, color = Lantern)
        BuildingId.entries.forEach { id ->
            BuildingCard(state, id, selected == id) {
                actions.onUpgrade(id)
                actions.onHaptic()
            }
        }
        WorkerCard(state, actions)
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun BuildingCard(state: GameState, id: BuildingId, highlighted: Boolean, onUpgrade: () -> Unit) {
    val level = state.buildingLevel(id)
    val cost = EconomyEngine.upgradeCost(id, level)
    val missing = missingResources(state, cost)
    val can = level < MAX_BUILDING_LEVEL && missing.isEmpty()
    LedgerCard(highlighted) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(10.dp)) {
            BuildingGlyph(id)
            Column(Modifier.weight(1f)) {
                Text("${GameCatalog.buildingName(id)}  ·  Lv $level", style = MaterialTheme.typography.titleMedium)
                LevelPips(level)
            }
        }
        Text(GameCatalog.buildingBlurb(id), style = MaterialTheme.typography.bodyMedium)
        if (level < MAX_BUILDING_LEVEL) {
            Text(
                "Upgrade: ${cost.gold} gold, ${cost.timber} timber, ${cost.iron} iron" +
                    if (cost.grain > 0) ", ${cost.grain} grain" else "",
                style = MaterialTheme.typography.bodyMedium
            )
            if (missing.isNotEmpty()) {
                Text("Need ${missing.joinToString()}", color = Clay, style = MaterialTheme.typography.bodyMedium)
            }
            BrassButton("Upgrade ${GameCatalog.buildingName(id)}", enabled = can, onClick = onUpgrade)
        } else {
            Text("This hall has reached its final story.", style = MaterialTheme.typography.bodyMedium)
        }
    }
}

private fun missingResources(state: GameState, cost: UpgradeCost): List<String> {
    val r = state.resources
    return buildList {
        if (r.gold < cost.gold) add("gold")
        if (r.timber < cost.timber) add("timber")
        if (r.iron < cost.iron) add("iron")
        if (r.grain < cost.grain) add("grain")
    }
}

@Composable
private fun LevelPips(level: Int) {
    Row(horizontalArrangement = Arrangement.spacedBy(4.dp)) {
        repeat(MAX_BUILDING_LEVEL) { i ->
            Box(
                Modifier
                    .size(8.dp)
                    .clip(CircleShape)
                    .background(if (i < level) Lantern else Gunmetal)
            )
        }
    }
}

@Composable
private fun WorkerCard(state: GameState, actions: CrownfallActions) {
    LedgerCard {
        Text("Work assignments", style = MaterialTheme.typography.titleMedium)
        Text("Assigned ${state.workers.total} of ${state.resources.population} folk.", style = MaterialTheme.typography.bodyMedium)
        WorkerRow("Farmers", state.workers.farmers) { actions.onWorkers(state.workers.copy(farmers = it)) }
        WorkerRow("Woodcutters", state.workers.woodcutters) { actions.onWorkers(state.workers.copy(woodcutters = it)) }
        WorkerRow("Miners", state.workers.miners) { actions.onWorkers(state.workers.copy(miners = it)) }
        WorkerRow("Smiths", state.workers.smiths) { actions.onWorkers(state.workers.copy(smiths = it)) }
        WorkerRow("Merchants", state.workers.merchants) { actions.onWorkers(state.workers.copy(merchants = it)) }
        WorkerRow("Soldiers", state.workers.soldiers) { actions.onWorkers(state.workers.copy(soldiers = it)) }
    }
}

@Composable
private fun WorkerRow(label: String, value: Int, onChange: (Int) -> Unit) {
    Row(
        modifier = Modifier.fillMaxWidth(),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text("$label $value", style = MaterialTheme.typography.bodyLarge)
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            CompactButton("− $label") { onChange((value - 1).coerceAtLeast(0)) }
            CompactButton("+ $label") { onChange(value + 1) }
        }
    }
}

@Composable
private fun CourtPane(state: GameState, actions: CrownfallActions) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        LedgerCard {
            Text("COURT OF SEASONS", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Advance the season to gather a short production tithe and hear a decree. " +
                    "Spring favors growth, summer trade, autumn harvest, and winter tests the granary.",
                style = MaterialTheme.typography.bodyLarge
            )
            BrassButton("Hold Court") {
                actions.onHoldCourt()
                actions.onHaptic()
            }
        }
        ChronicleEntries(state)
    }
}

@Composable
private fun DecreePane(state: GameState, actions: CrownfallActions) {
    val decree = state.pendingDecree ?: return
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        LedgerCard {
            Text("COURT DECREE", style = MaterialTheme.typography.labelLarge, color = Clay)
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(12.dp)) {
                AdvisorMedallion(decree.id)
                Column(Modifier.weight(1f)) {
                    Text(advisorRole(decree.id).uppercase(), color = Clay, style = MaterialTheme.typography.labelLarge)
                    Text(decree.title.uppercase(), style = MaterialTheme.typography.headlineMedium)
                }
                WaxSeal()
            }
            InkRule()
            InkRule()
            Text(decree.body, style = MaterialTheme.typography.bodyLarge)
            ChoiceBlock(decree.left, actions)
            ChoiceBlock(decree.right, actions)
        }
    }
}

@Composable
private fun ChoiceBlock(choice: DecreeChoice, actions: CrownfallActions) {
    Text(choice.summary, style = MaterialTheme.typography.bodyMedium)
    Row(horizontalArrangement = Arrangement.spacedBy(6.dp)) {
        DeltaPill("Gold", choice.gold)
        DeltaPill("Grain", choice.grain)
        DeltaPill("Timber", choice.timber)
        DeltaPill("Iron", choice.iron)
        DeltaPill("Morale", choice.morale)
    }
    val honor = choice.morale + choice.diplomacy
    Text(
        if (honor >= 0) "Crown Authority rises with this choice." else "Dread follows this choice.",
        color = if (honor >= 0) Color(0xFF3E4A38) else Clay,
        style = MaterialTheme.typography.bodyMedium
    )
    BrassButton(choice.label) {
        actions.onDecree(choice.id)
        actions.onHaptic()
    }
}

@Composable
private fun DeltaPill(label: String, value: Int) {
    if (value == 0) return
    val text = if (value > 0) "+$value $label" else "$value $label"
    Text(
        text,
        color = Cream,
        modifier =
        Modifier
            .clip(RoundedCornerShape(10.dp))
            .background(if (value > 0) Moss else Clay)
            .padding(horizontal = 8.dp, vertical = 4.dp),
        style = MaterialTheme.typography.labelLarge
    )
}

@Composable
private fun MapPane(state: GameState, selectedId: String, onSelect: (String) -> Unit, actions: CrownfallActions) {
    val land = state.territories.find { it.id == selectedId } ?: state.territories.first()
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("WAR TABLE", style = MaterialTheme.typography.headlineMedium, color = Lantern)
        Text(
            "Conquered ${state.conqueredCount()} of ${state.territories.size}",
            color = Cream,
            style = MaterialTheme.typography.bodyLarge
        )
        RealmMap(state, land.id, onSelect)
        LedgerCard {
            Text(land.name.uppercase(), style = MaterialTheme.typography.titleMedium)
            Text(rivalLord(land.id), color = Clay, style = MaterialTheme.typography.bodyMedium)
            Text(
                "${GameCatalog.terrainName(land.terrain)} · Garrison ${land.garrison.total} · Tribute ${land.tributeGold} gold",
                style = MaterialTheme.typography.bodyMedium
            )
            if (land.conquered) {
                Text("Sworn to Crownfall", style = MaterialTheme.typography.bodyLarge)
            } else {
                CrimsonButton("March on ${land.name}", enabled = state.army.total > 0) {
                    actions.onMarch(land.id)
                    actions.onHaptic()
                }
            }
        }
    }
}

@Composable
private fun BattlePane(state: GameState, actions: CrownfallActions) {
    val battle = state.battle ?: return
    val land = state.territories.find { it.id == battle.territoryId }
    val shake = if (state.settings.reducedMotion) 0.dp else if (battle.round > 1) 2.dp else 0.dp
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        LedgerCard {
            Text("Battle for ${land?.name ?: "the marches"}", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Infantry ${battle.player.infantry} · Archers ${battle.player.archers} · Cavalry ${battle.player.cavalry}",
                style = MaterialTheme.typography.bodyLarge
            )
            Text(
                "Foe infantry ${battle.enemy.infantry} · archers ${battle.enemy.archers} · cavalry ${battle.enemy.cavalry}",
                style = MaterialTheme.typography.bodyMedium
            )
            BattleCanvas(
                battle,
                land?.terrain ?: com.slavs109.littleblacksmith.game.Terrain.PLAINS,
                Modifier.offset(x = shake)
            )
            if (battle.phase == BattlePhase.FIGHTING) {
                Text("Choose a stance, then sound the round.", style = MaterialTheme.typography.bodyMedium)
                StanceGrid(battle.playerStance, actions)
                CrimsonButton("Fight Round") {
                    actions.onFight()
                    actions.onHaptic()
                }
            } else {
                Text(
                    if (battle.phase == BattlePhase.VICTORY) "Victory — tribute is sworn." else "Defeat — the host withdraws.",
                    style = MaterialTheme.typography.headlineMedium
                )
                BrassButton("Return to the map") {
                    actions.onCloseBattle()
                    actions.onHaptic()
                }
            }
            battle.log.takeLast(2).forEach { line ->
                Text(line, style = MaterialTheme.typography.bodyMedium)
            }
        }
    }
}

@Composable
private fun StanceGrid(selected: Stance, actions: CrownfallActions) {
    Column(verticalArrangement = Arrangement.spacedBy(8.dp)) {
        Stance.entries.chunked(2).forEach { row ->
            Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                row.forEach { stance ->
                    val active = stance == selected
                    Column(
                        modifier =
                        Modifier
                            .weight(1f)
                            .heightIn(min = 72.dp)
                            .clip(RoundedCornerShape(8.dp))
                            .background(if (active) ColorParchmentSelected else ParchmentDark)
                            .border(2.dp, if (active) Lantern else Gunmetal, RoundedCornerShape(8.dp))
                            .clickable {
                                actions.onStance(stance)
                                actions.onHaptic()
                            }
                            .padding(8.dp)
                            .semantics { contentDescription = GameCatalog.stanceName(stance) }
                    ) {
                        Row(verticalAlignment = Alignment.CenterVertically) {
                            StanceGlyph(stance)
                            if (active) Text("  ✓", color = Clay, style = MaterialTheme.typography.titleMedium)
                        }
                        Text(GameCatalog.stanceName(stance), style = MaterialTheme.typography.titleMedium)
                        Text(GameCatalog.stanceBlurb(stance), style = MaterialTheme.typography.bodyMedium)
                    }
                }
            }
        }
    }
}

private val ColorParchmentSelected = Parchment

@Composable
private fun ArmyPane(state: GameState, actions: CrownfallActions) {
    val cap = EconomyEngine.armyCap(state.buildingLevel(BuildingId.BARRACKS), state.workers.soldiers)
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        LedgerCard {
            Text("HOST OF CROWNFALL", style = MaterialTheme.typography.headlineMedium)
            Text("Army ${state.army.total} / $cap", style = MaterialTheme.typography.bodyLarge)
            Text(
                "Infantry ${state.army.infantry} · Archers ${state.army.archers} · Cavalry ${state.army.cavalry}",
                style = MaterialTheme.typography.bodyMedium
            )
            BrassButton("Recruit Infantry") {
                actions.onRecruit(UnitType.INFANTRY)
                actions.onHaptic()
            }
            BrassButton("Recruit Archers") {
                actions.onRecruit(UnitType.ARCHERS)
                actions.onHaptic()
            }
            BrassButton("Recruit Cavalry") {
                actions.onRecruit(UnitType.CAVALRY)
                actions.onHaptic()
            }
        }
        LedgerCard {
            Text("BLACKSMITH FORGE", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Weapons tier ${state.forge.weapons} · Armor tier ${state.forge.armor}",
                style = MaterialTheme.typography.bodyLarge
            )
            val weaponCost = EconomyEngine.forgeCost(state.forge.weapons, armor = false)
            val armorCost = EconomyEngine.forgeCost(state.forge.armor, armor = true)
            Text("Temper weapons: ${weaponCost.gold} gold, ${weaponCost.iron} iron", style = MaterialTheme.typography.bodyMedium)
            BrassButton(
                "Temper Weapons",
                enabled = state.forge.weapons < MAX_FORGE_TIER && EconomyEngine.canAfford(state.resources, weaponCost)
            ) {
                actions.onForge(false)
                actions.onHaptic()
            }
            Text("Temper armor: ${armorCost.gold} gold, ${armorCost.iron} iron", style = MaterialTheme.typography.bodyMedium)
            BrassButton(
                "Temper Armor",
                enabled = state.forge.armor < MAX_FORGE_TIER && EconomyEngine.canAfford(state.resources, armorCost)
            ) {
                actions.onForge(true)
                actions.onHaptic()
            }
        }
    }
}

@Composable
private fun ChroniclePane(state: GameState) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp)
    ) {
        ChronicleEntries(state)
    }
}

@Composable
private fun ChronicleEntries(state: GameState) {
    Text("CHRONICLE", style = MaterialTheme.typography.headlineMedium, color = Lantern)
    state.chronicle.asReversed().forEach { line ->
        LedgerCard { Text(line, style = MaterialTheme.typography.bodyLarge) }
    }
}

@Composable
private fun SettingsPane(state: GameState, actions: CrownfallActions) {
    Column(
        Modifier
            .fillMaxSize()
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        LedgerCard {
            Text("SETTINGS", style = MaterialTheme.typography.headlineMedium)
            SettingRow("Music and ambience", state.settings.music) { actions.onSetting("music", it) }
            SettingRow("Sound effects", state.settings.sfx) { actions.onSetting("sfx", it) }
            SettingRow("Haptics", state.settings.haptics) { actions.onSetting("haptics", it) }
            SettingRow("Reduced Motion", state.settings.reducedMotion) { actions.onSetting("motion", it) }
            Text("Crownfall is fully offline. Saves stay on this device.", style = MaterialTheme.typography.bodyMedium)
            BrassButton("Close Settings", onClick = actions.onCloseSettings)
        }
    }
}

@Composable
private fun SettingRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    Row(
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Text(label, style = MaterialTheme.typography.bodyLarge)
        Switch(checked = checked, onCheckedChange = onChange, modifier = Modifier.semantics { contentDescription = label })
    }
}

@Composable
private fun LedgerCard(highlighted: Boolean = false, content: @Composable () -> Unit) {
    Column(
        modifier =
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(4.dp))
            .background(Parchment)
            .border(2.dp, if (highlighted) Lantern else Ink, RoundedCornerShape(4.dp))
            .padding(3.dp)
            .border(1.dp, Color(0xFF8A6A32), RoundedCornerShape(2.dp))
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        content = { content() }
    )
}

@Composable
private fun WaxSeal() {
    Box(
        modifier =
        Modifier
            .size(36.dp)
            .clip(CircleShape)
            .background(Clay)
            .border(2.dp, Lantern, CircleShape),
        contentAlignment = Alignment.Center
    ) {
        Text("C", color = Cream, style = MaterialTheme.typography.titleMedium)
    }
}

private fun rivalLord(id: String): String = when (id) {
    "millford" -> "Lord Hale keeps the mill road and taxes every wagon."
    "oakwatch" -> "The Oakwatch reeve answers to no crown but his own."
    "cairn" -> "Cairn Ridge sells spears to whoever pays in iron."
    "reedmere" -> "Reedmere smugglers move grain under a false banner."
    "thornwood" -> "Thornwood raiders burn what they cannot carry."
    "highcairn" -> "Highcairn's warlord demands tribute in blood or gold."
    else -> "Ironkeep's black lord holds the last fortress on the march."
}

@Composable
private fun InkRule() {
    Box(
        Modifier
            .fillMaxWidth()
            .height(2.dp)
            .background(Ink)
    )
}

@Composable
private fun BrassButton(label: String, enabled: Boolean = true, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier =
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .semantics { contentDescription = label },
        colors =
        ButtonDefaults.buttonColors(
            containerColor = Forest,
            contentColor = Cream,
            disabledContainerColor = Gunmetal,
            disabledContentColor = Slate
        ),
        shape = RoundedCornerShape(6.dp)
    ) {
        Text(label, textAlign = TextAlign.Center, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
private fun CrimsonButton(label: String, enabled: Boolean = true, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier =
        Modifier
            .fillMaxWidth()
            .heightIn(min = 52.dp)
            .border(2.dp, Lantern, RoundedCornerShape(6.dp))
            .semantics { contentDescription = label },
        colors = ButtonDefaults.buttonColors(containerColor = Clay, contentColor = Cream),
        shape = RoundedCornerShape(6.dp)
    ) {
        Text(label, textAlign = TextAlign.Center, style = MaterialTheme.typography.labelLarge)
    }
}

@Composable
private fun CompactButton(label: String, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        modifier =
        Modifier
            .heightIn(min = 48.dp)
            .semantics { contentDescription = label },
        colors = ButtonDefaults.buttonColors(containerColor = Forest, contentColor = Cream),
        shape = RoundedCornerShape(6.dp)
    ) {
        Text(label, style = MaterialTheme.typography.labelLarge)
    }
}
