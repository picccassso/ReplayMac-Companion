package com.replaymac.companion.data.network

import java.net.URLEncoder
import java.nio.charset.StandardCharsets

/**
 * Builds the local HTTP URL for streaming or downloading a clip from ReplayMac's
 * CompanionMediaServer.
 */
object CompanionMediaUrl {
    fun build(host: String, httpPort: Int, clipId: String, token: String): String {
        val cleanHost = host.trim()
            .removePrefix("[")
            .removeSuffix("]")
            .let { if (it.contains("%")) it.substringBefore("%") else it }
        val formattedHost = if (cleanHost.contains(":")) "[$cleanHost]" else cleanHost
        val encodedClipId = URLEncoder.encode(clipId, StandardCharsets.UTF_8.name()).replace("+", "%20")
        val encodedToken = URLEncoder.encode(token, StandardCharsets.UTF_8.name())
        return "http://$formattedHost:$httpPort/clips/$encodedClipId?token=$encodedToken"
    }
}
