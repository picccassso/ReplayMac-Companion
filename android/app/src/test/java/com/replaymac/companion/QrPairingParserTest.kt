package com.replaymac.companion

import com.replaymac.companion.data.network.QrPairingParser
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class QrPairingParserTest {

    @Test
    fun parsesValidSingleHostQrUriWithEncodedName() {
        val payload = QrPairingParser.parse(
            "replaycap://pair?hosts=192.168.1.42&port=7375&id=MAC-1234&name=Alex%27s+MacBook%20Pro"
        )
        assertEquals(listOf("192.168.1.42"), payload?.hosts)
        assertEquals(7375, payload?.port)
        assertEquals("MAC-1234", payload?.serverId)
        assertEquals("Alex's MacBook Pro", payload?.serverName)
    }

    @Test
    fun parsesMultipleCommaSeparatedHosts() {
        val payload = QrPairingParser.parse(
            "replaycap://pair?hosts=192.168.1.42,%2010.0.0.15,192.168.1.42&port=8443"
        )
        assertEquals(listOf("192.168.1.42", "10.0.0.15"), payload?.hosts)
        assertEquals(8443, payload?.port)
        assertNull(payload?.serverId)
        assertNull(payload?.serverName)
    }

    @Test
    fun rejectsInvalidOrNonPairingUris() {
        assertNull(QrPairingParser.parse(null))
        assertNull(QrPairingParser.parse(""))
        assertNull(QrPairingParser.parse("https://example.com/pair?hosts=1.2.3.4&port=7375"))
        assertNull(QrPairingParser.parse("replaycap://other?hosts=1.2.3.4&port=7375"))
        assertNull(QrPairingParser.parse("replaycap://pair?hosts=&port=7375"))
        assertNull(QrPairingParser.parse("replaycap://pair?hosts=192.168.1.1&port=0"))
        assertNull(QrPairingParser.parse("replaycap://pair?hosts=192.168.1.1&port=70000"))
        assertNull(QrPairingParser.parse("replaycap://pair?hosts=192.168.1.1"))
    }
}
