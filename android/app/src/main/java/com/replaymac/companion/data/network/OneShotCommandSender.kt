package com.replaymac.companion.data.network

import android.content.Context
import android.os.Build
import com.replaymac.companion.BuildConfig
import com.replaymac.companion.data.model.CompanionActions
import com.replaymac.companion.data.model.CompanionClientMessage
import com.replaymac.companion.data.model.CompanionServerEvent
import com.replaymac.companion.data.model.ConnectionState
import com.replaymac.companion.data.model.MacEndpoint
import com.replaymac.companion.data.repository.CompanionRepository
import com.replaymac.companion.data.repository.PairingSecretStore
import com.replaymac.companion.data.repository.RememberedMacStore
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.withTimeoutOrNull
import okhttp3.OkHttpClient
import okhttp3.Request
import okhttp3.Response
import okhttp3.WebSocket
import okhttp3.WebSocketListener
import java.util.concurrent.TimeUnit

sealed interface OneShotResult {
    data class Sent(val serverName: String) : OneShotResult
    data object NotPaired : OneShotResult
    data object ApprovalRequired : OneShotResult
    data class Failed(val reason: String) : OneShotResult
}

/**
 * Sends a single authenticated action (used by Quick Settings tiles when the app
 * UI is not connected). Prefers the active repository socket when already open,
 * otherwise opens a short-lived WebSocket to the remembered Mac using stored
 * pairing credentials.
 */
object OneShotCommandSender {
    private val httpClient = OkHttpClient.Builder()
        .connectTimeout(4, TimeUnit.SECONDS)
        .readTimeout(0, TimeUnit.MILLISECONDS)
        .build()

    suspend fun sendAction(
        context: Context,
        activeRepository: CompanionRepository?,
        actionName: String
    ): OneShotResult {
        if (activeRepository != null) {
            val state = activeRepository.connectionState.value
            if (state is ConnectionState.Connected) {
                when (actionName) {
                    CompanionActions.SAVE_REPLAY -> activeRepository.saveReplay()
                    CompanionActions.TAKE_SCREENSHOT -> activeRepository.takeScreenshot()
                    CompanionActions.TOGGLE_MICROPHONE -> activeRepository.toggleMicrophone()
                    else -> return OneShotResult.Failed("Unsupported action")
                }
                return OneShotResult.Sent(state.serverName)
            }
        }

        val prefs = context.getSharedPreferences(CompanionRepository.PREFS_NAME, Context.MODE_PRIVATE)
        val deviceId = prefs.getString(CompanionRepository.KEY_DEVICE_ID, null) ?: return OneShotResult.NotPaired
        val remembered = RememberedMacStore(prefs).load() ?: return OneShotResult.NotPaired
        val secrets = PairingSecretStore(
            context.getSharedPreferences(PairingSecretStore.PREFS_NAME, Context.MODE_PRIVATE)
        )

        val candidates = buildList {
            if (remembered.lastUsedUsb) {
                remembered.usbPort?.let { add(MacEndpoint(MacEndpoint.USB_HOST, it)) }
                remembered.networkEndpoint?.let { add(it) }
            } else {
                remembered.networkEndpoint?.let { add(it) }
                remembered.usbPort?.let { add(MacEndpoint(MacEndpoint.USB_HOST, it)) }
            }
        }
        if (candidates.isEmpty()) return OneShotResult.NotPaired

        val deviceName = run {
            val manufacturer = Build.MANUFACTURER.orEmpty().replaceFirstChar { it.uppercase() }
            val model = Build.MODEL.orEmpty()
            if (model.startsWith(manufacturer, ignoreCase = true)) model
            else "$manufacturer $model".trim().ifEmpty { "Android Device" }
        }

        var lastResult: OneShotResult = OneShotResult.Failed("Mac unreachable")
        for (endpoint in candidates) {
            val attempt = sendOverSocket(
                endpoint = endpoint,
                deviceId = deviceId,
                deviceName = deviceName,
                secrets = secrets,
                actionName = actionName
            )
            if (attempt is OneShotResult.Sent || attempt is OneShotResult.ApprovalRequired) {
                return attempt
            }
            lastResult = attempt
        }
        return lastResult
    }

    private suspend fun sendOverSocket(
        endpoint: MacEndpoint,
        deviceId: String,
        deviceName: String,
        secrets: PairingSecretStore,
        actionName: String
    ): OneShotResult {
        val cleanHost = endpoint.host.trim().let { if (it.contains("%")) it.substringBefore("%") else it }
        val formattedHost = if (cleanHost.contains(":") && !cleanHost.startsWith("[")) "[$cleanHost]" else cleanHost
        val url = "ws://$formattedHost:${endpoint.port}"
        val request = try {
            Request.Builder().url(url).build()
        } catch (e: Exception) {
            return OneShotResult.Failed("Invalid Mac address")
        }

        val session = CompanionSession(deviceId, endpoint.host, endpoint.port, secrets)
        val completion = CompletableDeferred<OneShotResult>()
        var sentAction = false

        val ws = httpClient.newWebSocket(request, object : WebSocketListener() {
            override fun onOpen(webSocket: WebSocket, response: Response) {
                val hello = CompanionClientMessage.hello(
                    deviceId = deviceId,
                    deviceName = deviceName,
                    clientVersion = BuildConfig.VERSION_NAME
                )
                webSocket.send(CompanionProtocolParser.encodeClientMessage(hello))
            }

            override fun onMessage(webSocket: WebSocket, text: String) {
                val event = CompanionProtocolParser.parse(text)
                val step = session.handle(event)
                step.reply?.let { reply ->
                    webSocket.send(CompanionProtocolParser.encodeClientMessage(reply))
                }
                when (val state = step.state) {
                    is ConnectionState.Connected -> {
                        if (!sentAction) {
                            sentAction = true
                            val msg = CompanionClientMessage.action(actionName)
                            webSocket.send(CompanionProtocolParser.encodeClientMessage(msg))
                            completion.complete(OneShotResult.Sent(state.serverName))
                        }
                    }
                    is ConnectionState.PendingApproval -> {
                        completion.complete(OneShotResult.ApprovalRequired)
                    }
                    is ConnectionState.Failed -> {
                        completion.complete(OneShotResult.Failed(state.error))
                    }
                    else -> {}
                }
            }

            override fun onFailure(webSocket: WebSocket, t: Throwable, response: Response?) {
                if (!completion.isCompleted) {
                    completion.complete(OneShotResult.Failed(t.message ?: "Connection failed"))
                }
            }

            override fun onClosed(webSocket: WebSocket, code: Int, reason: String) {
                if (!completion.isCompleted) {
                    completion.complete(OneShotResult.Failed("Connection closed"))
                }
            }
        })

        val result = withTimeoutOrNull(5_000L) { completion.await() }
            ?: OneShotResult.Failed("Timed out connecting to Mac")

        if (result is OneShotResult.Sent) {
            // Brief yield so OkHttp flushes the action frame before closing.
            kotlinx.coroutines.delay(250L)
        }
        try {
            ws.close(1000, "Done")
        } catch (_: Exception) {
            ws.cancel()
        }
        return result
    }
}
