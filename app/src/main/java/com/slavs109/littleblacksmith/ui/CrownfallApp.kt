package com.slavs109.littleblacksmith.ui

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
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
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.slavs109.littleblacksmith.GameViewModel
import com.slavs109.littleblacksmith.game.BattlePhase
import com.slavs109.littleblacksmith.game.BuildingId
import com.slavs109.littleblacksmith.game.EconomyEngine
import com.slavs109.littleblacksmith.game.GameCatalog
import com.slavs109.littleblacksmith.game.GameState
import com.slavs109.littleblacksmith.game.MAX_BUILDING_LEVEL
import com.slavs109.littleblacksmith.game.MAX_FORGE_TIER
import com.slavs109.littleblacksmith.game.Stance
import com.slavs109.littleblacksmith.game.UnitType

private enum class Tab { KINGDOM, COURT, MAP, ARMY, LORE }

@Composable
fun CrownfallApp(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    var tab by rememberSaveable { mutableStateOf(Tab.KINGDOM) }
    var showSettings by rememberSaveable { mutableStateOf(false) }
    Scaffold(
        containerColor = ForestDeep,
        bottomBar = {
            NavigationBar(containerColor = Forest) {
                Tab.entries.forEach { item ->
                    NavigationBarItem(
                        selected = tab == item,
                        onClick = {
                            tab = item
                            onHaptic()
                        },
                        icon = { Text(item.name.take(1), color = Lantern) },
                        label = { Text(item.name.lowercase().replaceFirstChar { it.titlecase() }) },
                        modifier = Modifier.heightIn(min = 48.dp)
                    )
                }
            }
        }
    ) { padding ->
        Column(
            modifier =
            Modifier
                .fillMaxSize()
                .padding(padding)
                .background(ForestDeep)
        ) {
            Header(state = state, onSettings = { showSettings = true })
            ResourceBar(state)
            Box(Modifier.weight(1f)) {
                when {
                    showSettings -> SettingsPane(state, viewModel) { showSettings = false }
                    state.battle != null -> BattlePane(state, viewModel, onHaptic)
                    state.pendingDecree != null -> DecreePane(state, viewModel, onHaptic)
                    tab == Tab.KINGDOM -> KingdomPane(state, viewModel, onHaptic)
                    tab == Tab.COURT -> CourtPane(state, viewModel, onHaptic)
                    tab == Tab.MAP -> MapPane(state, viewModel, onHaptic)
                    tab == Tab.ARMY -> ArmyPane(state, viewModel, onHaptic)
                    else -> ChroniclePane(state)
                }
            }
        }
    }
}

@Composable
private fun Header(state: GameState, onSettings: () -> Unit) {
    Row(
        modifier =
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 16.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        Column {
            Text("CROWNFALL", style = MaterialTheme.typography.displayLarge)
            Text(
                "${state.season.displayName} · Year ${state.year} · Turn ${state.turn}",
                color = Parchment,
                style = MaterialTheme.typography.bodyMedium
            )
        }
        CrownButton("Settings", onClick = onSettings)
    }
}

@Composable
private fun ResourceBar(state: GameState) {
    val r = state.resources
    Row(
        modifier =
        Modifier
            .fillMaxWidth()
            .padding(horizontal = 8.dp)
            .clip(RoundedCornerShape(12.dp))
            .background(Parchment)
            .padding(8.dp)
            .semantics { contentDescription = "Gold ${r.gold} Grain ${r.grain} Timber ${r.timber} Iron ${r.iron}" },
        horizontalArrangement = Arrangement.SpaceBetween
    ) {
        ResourceChip("Gold", r.gold)
        ResourceChip("Grain", r.grain)
        ResourceChip("Timber", r.timber)
        ResourceChip("Iron", r.iron)
        ResourceChip("Folk", r.population)
        ResourceChip("Morale", r.morale)
    }
}

@Composable
private fun ResourceChip(label: String, value: Int) {
    Column(horizontalAlignment = Alignment.CenterHorizontally) {
        Text(label, style = MaterialTheme.typography.labelLarge, color = Forest)
        Text("$value", style = MaterialTheme.typography.bodyLarge)
    }
}

@Composable
private fun KingdomPane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    Column(
        modifier =
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        if (!state.tutorialSeen) {
            ParchmentCard {
                Text("A quiet valley waits", style = MaterialTheme.typography.headlineMedium)
                Text(
                    "Upgrade the storybook village, hold court each season, temper steel at the forge, and march on rival keeps.",
                    style = MaterialTheme.typography.bodyLarge
                )
                CrownButton("Begin the reign") {
                    viewModel.markTutorialSeen()
                    onHaptic()
                }
            }
        }
        KingdomDiorama(state)
        Text("The realm", style = MaterialTheme.typography.headlineMedium, color = Parchment)
        BuildingId.entries.forEach { id ->
            BuildingCard(state, id) {
                viewModel.upgrade(id)
                onHaptic()
            }
        }
        WorkerCard(state, viewModel)
        Spacer(Modifier.height(24.dp))
    }
}

@Composable
private fun BuildingCard(state: GameState, id: BuildingId, onUpgrade: () -> Unit) {
    val level = state.buildingLevel(id)
    val cost = EconomyEngine.upgradeCost(id, level)
    val can = level < MAX_BUILDING_LEVEL && EconomyEngine.canAfford(state.resources, cost)
    ParchmentCard {
        Text("${GameCatalog.buildingName(id)}  ·  Lv $level", style = MaterialTheme.typography.titleMedium)
        Text(GameCatalog.buildingBlurb(id), style = MaterialTheme.typography.bodyMedium)
        if (level < MAX_BUILDING_LEVEL) {
            Text(
                "Upgrade: ${cost.gold} gold, ${cost.timber} timber, ${cost.iron} iron" +
                    if (cost.grain > 0) ", ${cost.grain} grain" else "",
                style = MaterialTheme.typography.bodyMedium
            )
            CrownButton("Upgrade ${GameCatalog.buildingName(id)}", enabled = can, onClick = onUpgrade)
        } else {
            Text("This hall has reached its final story.", style = MaterialTheme.typography.bodyMedium)
        }
    }
}

@Composable
private fun WorkerCard(state: GameState, viewModel: GameViewModel) {
    ParchmentCard {
        Text("Work assignments", style = MaterialTheme.typography.titleMedium)
        Text("Assigned ${state.workers.total} of ${state.resources.population} folk.", style = MaterialTheme.typography.bodyMedium)
        WorkerRow("Farmers", state.workers.farmers) {
            viewModel.workers(state.workers.copy(farmers = it))
        }
        WorkerRow("Woodcutters", state.workers.woodcutters) {
            viewModel.workers(state.workers.copy(woodcutters = it))
        }
        WorkerRow("Miners", state.workers.miners) {
            viewModel.workers(state.workers.copy(miners = it))
        }
        WorkerRow("Smiths", state.workers.smiths) {
            viewModel.workers(state.workers.copy(smiths = it))
        }
        WorkerRow("Merchants", state.workers.merchants) {
            viewModel.workers(state.workers.copy(merchants = it))
        }
        WorkerRow("Soldiers", state.workers.soldiers) {
            viewModel.workers(state.workers.copy(soldiers = it))
        }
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
            CrownButton("− $label") { onChange((value - 1).coerceAtLeast(0)) }
            CrownButton("+ $label") { onChange(value + 1) }
        }
    }
}

@Composable
private fun CourtPane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        ParchmentCard {
            Text("Court of Seasons", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Advance the season to gather a short production tithe and hear a decree. " +
                    "Spring favors growth, summer trade, autumn harvest, and winter tests the granary.",
                style = MaterialTheme.typography.bodyLarge
            )
            CrownButton("Hold Court") {
                viewModel.holdCourt()
                onHaptic()
            }
        }
        ChronicleEntries(state)
    }
}

@Composable
private fun DecreePane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    val decree = state.pendingDecree ?: return
    Column(
        Modifier
            .fillMaxSize()
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(12.dp)
    ) {
        ParchmentCard {
            Text("Court Decree", style = MaterialTheme.typography.labelLarge)
            Text(decree.title, style = MaterialTheme.typography.headlineMedium)
            Text(decree.body, style = MaterialTheme.typography.bodyLarge)
            Text(decree.left.summary, style = MaterialTheme.typography.bodyMedium)
            CrownButton(decree.left.label) {
                viewModel.chooseDecree(decree.left.id)
                onHaptic()
            }
            Text(decree.right.summary, style = MaterialTheme.typography.bodyMedium)
            CrownButton(decree.right.label) {
                viewModel.chooseDecree(decree.right.id)
                onHaptic()
            }
        }
    }
}

@Composable
private fun MapPane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        Text("Rival marches", style = MaterialTheme.typography.headlineMedium, color = Parchment)
        Text(
            "Conquered ${state.conqueredCount()} of ${state.territories.size}",
            color = Parchment,
            style = MaterialTheme.typography.bodyLarge
        )
        state.territories.forEach { land ->
            ParchmentCard {
                Text(land.name, style = MaterialTheme.typography.titleMedium)
                Text(
                    "${GameCatalog.terrainName(land.terrain)} · Garrison ${land.garrison.total} · Tribute ${land.tributeGold} gold",
                    style = MaterialTheme.typography.bodyMedium
                )
                if (land.conquered) {
                    Text("Sworn to Crownfall", style = MaterialTheme.typography.bodyLarge)
                } else {
                    CrownButton("March on ${land.name}", enabled = state.army.total > 0) {
                        viewModel.march(land.id)
                        onHaptic()
                    }
                }
            }
        }
    }
}

@Composable
private fun BattlePane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    val battle = state.battle ?: return
    val land = state.territories.find { it.id == battle.territoryId }
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        ParchmentCard {
            Text("Battle for ${land?.name ?: "the marches"}", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Infantry ${battle.player.infantry} · Archers ${battle.player.archers} · Cavalry ${battle.player.cavalry}",
                style = MaterialTheme.typography.bodyLarge
            )
            Text(
                "Foe infantry ${battle.enemy.infantry} · archers ${battle.enemy.archers} · cavalry ${battle.enemy.cavalry}",
                style = MaterialTheme.typography.bodyMedium
            )
            BattleCanvas(battle, land?.terrain ?: com.slavs109.littleblacksmith.game.Terrain.PLAINS)
            if (battle.phase == BattlePhase.FIGHTING) {
                Text("Choose a stance, then sound the round.", style = MaterialTheme.typography.bodyMedium)
                Stance.entries.forEach { stance ->
                    CrownButton(GameCatalog.stanceName(stance), enabled = true) {
                        viewModel.stance(stance)
                        onHaptic()
                    }
                }
                CrownButton("Fight Round") {
                    viewModel.fight()
                    onHaptic()
                }
            } else {
                Text(
                    if (battle.phase == BattlePhase.VICTORY) "Victory — tribute is sworn." else "Defeat — the host withdraws.",
                    style = MaterialTheme.typography.headlineMedium
                )
                CrownButton("Return to the map") {
                    viewModel.closeBattle()
                    onHaptic()
                }
            }
            battle.log.takeLast(6).forEach { line ->
                Text(line, style = MaterialTheme.typography.bodyMedium)
            }
        }
    }
}

@Composable
private fun ArmyPane(state: GameState, viewModel: GameViewModel, onHaptic: () -> Unit) {
    val cap = EconomyEngine.armyCap(state.buildingLevel(BuildingId.BARRACKS), state.workers.soldiers)
    Column(
        Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        ParchmentCard {
            Text("Host of Crownfall", style = MaterialTheme.typography.headlineMedium)
            Text("Army ${state.army.total} / $cap", style = MaterialTheme.typography.bodyLarge)
            Text(
                "Infantry ${state.army.infantry} · Archers ${state.army.archers} · Cavalry ${state.army.cavalry}",
                style = MaterialTheme.typography.bodyMedium
            )
            CrownButton("Recruit Infantry") {
                viewModel.recruit(UnitType.INFANTRY)
                onHaptic()
            }
            CrownButton("Recruit Archers") {
                viewModel.recruit(UnitType.ARCHERS)
                onHaptic()
            }
            CrownButton("Recruit Cavalry") {
                viewModel.recruit(UnitType.CAVALRY)
                onHaptic()
            }
        }
        ParchmentCard {
            Text("Blacksmith Forge", style = MaterialTheme.typography.headlineMedium)
            Text(
                "Weapons tier ${state.forge.weapons} · Armor tier ${state.forge.armor}",
                style = MaterialTheme.typography.bodyLarge
            )
            val weaponCost = EconomyEngine.forgeCost(state.forge.weapons, armor = false)
            val armorCost = EconomyEngine.forgeCost(state.forge.armor, armor = true)
            Text(
                "Temper weapons: ${weaponCost.gold} gold, ${weaponCost.iron} iron",
                style = MaterialTheme.typography.bodyMedium
            )
            CrownButton(
                "Temper Weapons",
                enabled = state.forge.weapons < MAX_FORGE_TIER && EconomyEngine.canAfford(state.resources, weaponCost)
            ) {
                viewModel.forge(false)
                onHaptic()
            }
            Text(
                "Temper armor: ${armorCost.gold} gold, ${armorCost.iron} iron",
                style = MaterialTheme.typography.bodyMedium
            )
            CrownButton(
                "Temper Armor",
                enabled = state.forge.armor < MAX_FORGE_TIER && EconomyEngine.canAfford(state.resources, armorCost)
            ) {
                viewModel.forge(true)
                onHaptic()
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
    Text("Chronicle", style = MaterialTheme.typography.headlineMedium, color = Parchment)
    state.chronicle.asReversed().forEach { line ->
        ParchmentCard { Text(line, style = MaterialTheme.typography.bodyLarge) }
    }
}

@Composable
private fun SettingsPane(state: GameState, viewModel: GameViewModel, onClose: () -> Unit) {
    Column(
        Modifier
            .fillMaxSize()
            .padding(12.dp),
        verticalArrangement = Arrangement.spacedBy(10.dp)
    ) {
        ParchmentCard {
            Text("Settings", style = MaterialTheme.typography.headlineMedium)
            SettingRow("Music and ambience", state.settings.music) {
                viewModel.updateSettings(state.settings.copy(music = it))
            }
            SettingRow("Sound effects", state.settings.sfx) {
                viewModel.updateSettings(state.settings.copy(sfx = it))
            }
            SettingRow("Haptics", state.settings.haptics) {
                viewModel.updateSettings(state.settings.copy(haptics = it))
            }
            SettingRow("Reduced Motion", state.settings.reducedMotion) {
                viewModel.updateSettings(state.settings.copy(reducedMotion = it))
            }
            Text(
                "Crownfall is fully offline. Saves stay on this device.",
                style = MaterialTheme.typography.bodyMedium
            )
            CrownButton("Close Settings", onClick = onClose)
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
private fun ParchmentCard(content: @Composable () -> Unit) {
    Column(
        modifier =
        Modifier
            .fillMaxWidth()
            .clip(RoundedCornerShape(16.dp))
            .background(Parchment)
            .padding(14.dp),
        verticalArrangement = Arrangement.spacedBy(8.dp),
        content = { content() }
    )
}

@Composable
private fun CrownButton(label: String, enabled: Boolean = true, onClick: () -> Unit) {
    Button(
        onClick = onClick,
        enabled = enabled,
        modifier =
        Modifier
            .fillMaxWidth()
            .heightIn(min = 48.dp)
            .semantics { contentDescription = label },
        colors = ButtonDefaults.buttonColors(containerColor = Forest, contentColor = Parchment),
        shape = RoundedCornerShape(12.dp)
    ) {
        Text(label, textAlign = TextAlign.Center, style = MaterialTheme.typography.labelLarge)
    }
}
