package com.replaymac.companion

import com.replaymac.companion.data.network.CompanionMediaUrl
import org.junit.Assert.assertEquals
import org.junit.Test

class CompanionMediaUrlTest {

    @Test
    fun buildsHttpClipUrlForIpv4AndHostname() {
        assertEquals(
            "http://192.168.1.25:7376/clips/clip-1?token=abc123",
            CompanionMediaUrl.build("192.168.1.25", 7376, "clip-1", "abc123")
        )
    }

    @Test
    fun wrapsIpv6InBracketsAndStripsZoneIndex() {
        assertEquals(
            "http://[fe80::1]:7376/clips/clip%201?token=t%2Bk",
            CompanionMediaUrl.build("fe80::1%en0", 7376, "clip 1", "t+k")
        )
        assertEquals(
            "http://[::1]:7376/clips/c1?token=tok",
            CompanionMediaUrl.build("[::1]", 7376, "c1", "tok")
        )
    }
}
