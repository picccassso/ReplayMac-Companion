package com.replaymac.companion.data.repository

import android.content.SharedPreferences
import com.replaymac.companion.ui.screens.HomeControl
import org.json.JSONArray
import org.json.JSONObject

data class DeckConfig(
    val tileOrder: List<HomeControl> = HomeControl.entries,
    val hiddenTiles: Set<HomeControl> = emptySet(),
    val oledAutoDimEnabled: Boolean = true,
    val volumeButtonSaveEnabled: Boolean = false
) {
    fun isTileVisible(control: HomeControl): Boolean = !hiddenTiles.contains(control)

    fun orderedVisibleControls(availableControls: Set<HomeControl>): List<HomeControl> {
        val ordered = (tileOrder + HomeControl.entries).distinct()
        return ordered.filter { availableControls.contains(it) && isTileVisible(it) }
    }
}

/**
 * Persists Enhanced Deck Mode preferences: tile order, tile visibility,
 * OLED auto-dimming, and hardware volume button quick-save.
 */
class DeckCustomizationStore(private val prefs: SharedPreferences) {
    companion object {
        const val KEY_DECK_CONFIG = "deck_mode_config_v1"
    }

    fun load(): DeckConfig {
        val raw = prefs.getString(KEY_DECK_CONFIG, null) ?: return DeckConfig()
        return try {
            val obj = JSONObject(raw)
            val orderArray = obj.optJSONArray("tileOrder")
            val parsedOrder = buildList {
                if (orderArray != null) {
                    for (i in 0 until orderArray.length()) {
                        val name = orderArray.optString(i)
                        HomeControl.entries.firstOrNull { it.name == name }?.let { add(it) }
                    }
                }
                HomeControl.entries.forEach { if (!contains(it)) add(it) }
            }

            val hiddenArray = obj.optJSONArray("hiddenTiles")
            val hidden = buildSet {
                if (hiddenArray != null) {
                    for (i in 0 until hiddenArray.length()) {
                        val name = hiddenArray.optString(i)
                        HomeControl.entries.firstOrNull { it.name == name }?.let { add(it) }
                    }
                }
            }

            DeckConfig(
                tileOrder = parsedOrder,
                hiddenTiles = hidden,
                oledAutoDimEnabled = obj.optBoolean("oledAutoDimEnabled", true),
                volumeButtonSaveEnabled = obj.optBoolean("volumeButtonSaveEnabled", false)
            )
        } catch (_: Exception) {
            DeckConfig()
        }
    }

    fun save(config: DeckConfig) {
        val obj = JSONObject().apply {
            put("tileOrder", JSONArray(config.tileOrder.map { it.name }))
            put("hiddenTiles", JSONArray(config.hiddenTiles.map { it.name }))
            put("oledAutoDimEnabled", config.oledAutoDimEnabled)
            put("volumeButtonSaveEnabled", config.volumeButtonSaveEnabled)
        }
        prefs.edit().putString(KEY_DECK_CONFIG, obj.toString()).apply()
    }

    fun moveTile(control: HomeControl, delta: Int): DeckConfig {
        val current = load()
        val list = current.tileOrder.toMutableList()
        val index = list.indexOf(control)
        if (index == -1) return current
        val target = (index + delta).coerceIn(0, list.lastIndex)
        if (target == index) return current
        list.removeAt(index)
        list.add(target, control)
        return current.copy(tileOrder = list).also(::save)
    }

    fun setTileVisible(control: HomeControl, visible: Boolean): DeckConfig {
        val current = load()
        val updated = if (visible) current.hiddenTiles - control else current.hiddenTiles + control
        return current.copy(hiddenTiles = updated).also(::save)
    }

    fun setOledAutoDim(enabled: Boolean): DeckConfig =
        load().copy(oledAutoDimEnabled = enabled).also(::save)

    fun setVolumeButtonSave(enabled: Boolean): DeckConfig =
        load().copy(volumeButtonSaveEnabled = enabled).also(::save)

    fun reset(): DeckConfig = DeckConfig().also(::save)
}
