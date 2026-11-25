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
    fun defaultsIncludeAllTilesInStandardOrderWithOledDimOn() {
        val store = DeckCustomizationStore(FakeSharedPreferences())
        val config = store.load()

        assertEquals(HomeControl.entries, config.tileOrder)
        assertTrue(config.hiddenTiles.isEmpty())
        assertTrue(config.oledAutoDimEnabled)
        assertFalse(config.volumeButtonSaveEnabled)
    }

    @Test
    fun movesTilesTogglesVisibilityAndPersistsFlags() {
        val prefs = FakeSharedPreferences()
        val store = DeckCustomizationStore(prefs)

        store.moveTile(HomeControl.Microphone, -2)
        store.setTileVisible(HomeControl.Session, false)
        store.setOledAutoDim(false)
        store.setVolumeButtonSave(true)

        val reloaded = DeckCustomizationStore(prefs).load()
        assertEquals(HomeControl.Microphone, reloaded.tileOrder[2])
        assertFalse(reloaded.isTileVisible(HomeControl.Session))
        assertFalse(reloaded.oledAutoDimEnabled)
        assertTrue(reloaded.volumeButtonSaveEnabled)

        val visible = reloaded.orderedVisibleControls(
            setOf(HomeControl.SaveReplay, HomeControl.Session, HomeControl.Microphone)
        )
        assertEquals(listOf(HomeControl.SaveReplay, HomeControl.Microphone), visible)
    }

    @Test
    fun resetRestoresDefaultConfig() {
        val store = DeckCustomizationStore(FakeSharedPreferences())
        store.setTileVisible(HomeControl.SaveReplay, false)
        store.setOledAutoDim(false)
        store.setVolumeButtonSave(true)

        val reset = store.reset()
        assertEquals(DeckConfig(), reset)
        assertEquals(DeckConfig(), store.load())
    }
}
