package com.replaymac.companion.data.network

import java.net.URI
import java.net.URLDecoder
import java.nio.charset.StandardCharsets

data class QrPairingPayload(
    val hosts: List<String>,
    val port: Int,
    val serverId: String? = null,
    val serverName: String? = null
)

/**
 * Parses ReplayMac QR pairing URIs of the form:
 * `replaycap://pair?hosts=<comma-separated-IPs>&port=<port>&id=<serverId>&name=<url-encoded-serverName>`
 */
object QrPairingParser {
    private const val SCHEME = "replaycap"
    private const val HOST = "pair"

    fun parse(raw: String?): QrPairingPayload? {
        val trimmed = raw?.trim()?.takeIf { it.isNotEmpty() } ?: return null
        val uri = try {
            URI(trimmed)
        } catch (_: Exception) {
            return null
        }

        if (!SCHEME.equals(uri.scheme, ignoreCase = true)) return null
        if (!HOST.equals(uri.host, ignoreCase = true)) return null

        val query = uri.rawQuery ?: return null
        val params = parseQueryParams(query)

        val hosts = params["hosts"]
            ?.split(",")
            ?.map { it.trim() }
            ?.filter { it.isNotEmpty() }
            ?.distinct()
            ?: emptyList()
        if (hosts.isEmpty()) return null

        val port = params["port"]?.trim()?.toIntOrNull()?.takeIf { it in 1..65535 } ?: return null
        val serverId = params["id"]?.trim()?.takeIf { it.isNotEmpty() }
        val serverName = params["name"]?.trim()?.takeIf { it.isNotEmpty() }

        return QrPairingPayload(
            hosts = hosts,
            port = port,
            serverId = serverId,
            serverName = serverName
        )
    }

    private fun parseQueryParams(rawQuery: String): Map<String, String> {
        val map = linkedMapOf<String, String>()
        for (pair in rawQuery.split("&")) {
            if (pair.isEmpty()) continue
            val idx = pair.indexOf('=')
            val rawKey = if (idx >= 0) pair.substring(0, idx) else pair
            val rawVal = if (idx >= 0) pair.substring(idx + 1) else ""
            val key = decode(rawKey)
            val value = decode(rawVal)
            if (key.isNotEmpty()) {
                map[key] = value
            }
        }
        return map
    }

    private fun decode(value: String): String = try {
        URLDecoder.decode(value, StandardCharsets.UTF_8.name())
    } catch (_: Exception) {
        value
    }
}
