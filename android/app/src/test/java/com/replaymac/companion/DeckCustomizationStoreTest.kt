package com.replaymac.companion

import com.replaymac.companion.data.repository.DeckConfig
import com.replaymac.companion.data.repository.DeckCustomizationStore
import com.replaymac.companion.ui.screens.HomeControl
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class DeckCustomizationStoreTest {

    @Test
    fun defaultsIncludeAllTilesInStandardOrder() {
        val store = DeckCustomizationStore(FakeSharedPreferences())
        val config = store.load()

        assertEquals(HomeControl.entries, config.tileOrder)
        assertTrue(config.hiddenTiles.isEmpty())
        assertFalse(config.volumeButtonSaveEnabled)
    }

    @Test
    fun movesTilesTogglesVisibilityAndPersistsFlags() {
        val prefs = FakeSharedPreferences()
        val store = DeckCustomizationStore(prefs)

        store.moveTile(HomeControl.Microphone, -2)
        store.setTileVisible(HomeControl.Session, false)
        store.setVolumeButtonSave(true)

        val reloaded = DeckCustomizationStore(prefs).load()
        assertEquals(
            HomeControl.entries.indexOf(HomeControl.Microphone) - 2,
            reloaded.tileOrder.indexOf(HomeControl.Microphone)
        )
        assertFalse(reloaded.isTileVisible(HomeControl.Session))
        assertTrue(reloaded.volumeButtonSaveEnabled)

        val visible = reloaded.orderedVisibleControls(
            setOf(HomeControl.SaveReplay, HomeControl.Session, HomeControl.Microphone)
        )
        assertEquals(listOf(HomeControl.SaveReplay, HomeControl.Microphone), visible)
    }

    @Test
    fun loadsLegacyJsonWithRemovedOledAutoDimField() {
        val prefs = FakeSharedPreferences()
        prefs.edit().putString(
            DeckCustomizationStore.KEY_DECK_CONFIG,
            """{"tileOrder":["Microphone","SaveReplay"],"hiddenTiles":["Camera"],"oledAutoDimEnabled":true,"volumeButtonSaveEnabled":true}"""
        ).apply()

        val loaded = DeckCustomizationStore(prefs).load()
        assertEquals(HomeControl.Microphone, loaded.tileOrder.first())
        assertTrue(loaded.tileOrder.contains(HomeControl.TakeScreenshot))
        assertTrue(loaded.isTileVisible(HomeControl.TakeScreenshot))
        assertFalse(loaded.isTileVisible(HomeControl.Camera))
        assertTrue(loaded.volumeButtonSaveEnabled)
    }

    @Test
    fun takeScreenshotDefaultsAfterSaveReplayAndAppendsOnLegacyJson() {
        val defaultOrder = DeckConfig().tileOrder
        assertEquals(HomeControl.SaveReplay, defaultOrder[0])
        assertEquals(HomeControl.TakeScreenshot, defaultOrder[1])

        val prefs = FakeSharedPreferences()
        prefs.edit().putString(
            DeckCustomizationStore.KEY_DECK_CONFIG,
            """{"tileOrder":["SaveReplay","SaveExtendedReplay","ReplayBuffer","Session","Microphone","SystemAudio","Camera"],"hiddenTiles":[]}"""
        ).apply()

        val loaded = DeckCustomizationStore(prefs).load()
        assertEquals(HomeControl.entries.size, loaded.tileOrder.size)
        assertEquals(HomeControl.TakeScreenshot, loaded.tileOrder.last())
        assertTrue(loaded.isTileVisible(HomeControl.TakeScreenshot))
    }

    @Test
    fun resetRestoresDefaultConfig() {
        val store = DeckCustomizationStore(FakeSharedPreferences())
        store.setTileVisible(HomeControl.SaveReplay, false)
        store.setVolumeButtonSave(true)

        val reset = store.reset()
        assertEquals(DeckConfig(), reset)
        assertEquals(DeckConfig(), store.load())
    }
}
