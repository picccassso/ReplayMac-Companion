import XCTest
@testable import ReplayCapCompanion

final class CompanionProtocolParserTests: XCTestCase {

    func testParseAuthResponse() {
        let approvedJson = """
        {
            "type": "auth_response",
            "status": "approved",
            "serverName": "Alex's MacBook Pro",
            "serverVersion": "1.7.3"
        }
        """

        let approvedEvent = CompanionProtocolParser.parse(approvedJson)
        guard case .auth(let auth) = approvedEvent else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertEqual(auth.status, "approved")
        XCTAssertEqual(auth.serverName, "Alex's MacBook Pro")
        XCTAssertEqual(auth.serverVersion, "1.7.3")

        let pendingJson = """
        {"type":"auth_response","status":"pending","serverName":"Mac Mini","serverVersion":"1.0"}
        """
        let pendingEvent = CompanionProtocolParser.parse(pendingJson)
        guard case .auth(let pendingAuth) = pendingEvent else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertEqual(pendingAuth.status, "pending")

        let renamedJson = """
        {
            "type": "auth_response",
            "status": "approved",
            "serverName": "Living Room Mac",
            "serverVersion": "1.7.3",
            "deviceName": "Alex's iPhone"
        }
        """
        let renamedEvent = CompanionProtocolParser.parse(renamedJson)
        guard case .auth(let renamedAuth) = renamedEvent else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertEqual(renamedAuth.serverName, "Living Room Mac")
        XCTAssertEqual(renamedAuth.deviceName, "Alex's iPhone")
    }

    func testParseStateSnapshot() {
        let snapshotJson = """
        {
            "type": "state_snapshot",
            "isRecording": true,
            "isSessionRecording": false,
            "saveStatus": "idle",
            "recordingElapsedSeconds": 42.5,
            "extendedBufferElapsedSeconds": 120.0,
            "sessionElapsedSeconds": 0.0,
            "bufferedSeconds": 30.0,
            "bufferDurationSeconds": 30,
            "bufferMemoryBytes": 104857600,
            "bufferMemoryFormatted": "100 MB",
            "longBufferEnabled": true,
            "longBufferDurationSeconds": 300,
            "capturedDisplayName": "Built-in Retina Display",
            "isUsingFallbackDisplay": true,
            "isMicrophoneEnabled": true,
            "isMicrophoneMuted": false,
            "isSystemAudioEnabled": true,
            "isSystemAudioMuted": false,
            "recentClips": [
                {
                    "id": "clip-1",
                    "filename": "Replay 2026-10-08 14.00.00.mov",
                    "kind": "replay",
                    "savedAt": 1728392400.0,
                    "duration": 30.0,
                    "fileSize": 45000000,
                    "hasThumbnail": true
                }
            ]
        }
        """

        let event = CompanionProtocolParser.parse(snapshotJson)
        guard case .snapshot(let snapshot) = event else {
            XCTFail("Expected .snapshot event")
            return
        }
        XCTAssertTrue(snapshot.isRecording)
        XCTAssertEqual(snapshot.recordingElapsedSeconds, 42.5, accuracy: 0.01)
        XCTAssertEqual(snapshot.bufferDurationSeconds, 30)
        XCTAssertEqual(snapshot.bufferMemoryFormatted, "100 MB")
        XCTAssertEqual(snapshot.capturedDisplayName, "Built-in Retina Display")
        XCTAssertTrue(snapshot.isUsingFallbackDisplay)
        XCTAssertEqual(snapshot.recentClips.count, 1)
        XCTAssertEqual(snapshot.recentClips[0].id, "clip-1")
        XCTAssertTrue(snapshot.recentClips[0].hasThumbnail)
    }

    func testParseStateChanged() {
        let json = """
        {
            "type": "state_changed",
            "isRecording": false,
            "isSessionRecording": true,
            "saveStatus": "saving",
            "recordingElapsedSeconds": 0.0,
            "extendedBufferElapsedSeconds": 0.0,
            "sessionElapsedSeconds": 15.0,
            "bufferedSeconds": 0.0,
            "bufferDurationSeconds": 30,
            "bufferMemoryBytes": 0,
            "bufferMemoryFormatted": "0 MB",
            "longBufferEnabled": false,
            "longBufferDurationSeconds": 300,
            "capturedDisplayName": null,
            "isMicrophoneEnabled": false,
            "isMicrophoneMuted": false,
            "isSystemAudioEnabled": true,
            "isSystemAudioMuted": false,
            "recentClips": []
        }
        """

        let event = CompanionProtocolParser.parse(json)
        guard case .stateChanged(let snapshot) = event else {
            XCTFail("Expected .stateChanged event")
            return
        }
        XCTAssertTrue(snapshot.isSessionRecording)
        XCTAssertEqual(snapshot.saveStatus, "saving")
        XCTAssertTrue(snapshot.isSaveInProgress)
        XCTAssertFalse(snapshot.isUsingFallbackDisplay)
    }

    func testParseSnapshotTheme() {
        let json = """
        {"type":"state_changed","isRecording":true,"theme":{"atmosphere":"deep_ocean","atmosphereName":"Deep Ocean","colorScheme":"system","accentMode":"custom","surfaceStyle":"matte","dualTone":true,"dark":{"canvas":"#0A101D","card":"#121C30","accent":"#38BDF8","accentSecondary":"#6366F1"},"light":{"canvas":"#EEF4FA","card":"#E1ECF7","accent":"#38BDF8","accentSecondary":"#6366F1"}}}
        """
        guard case .stateChanged(let snapshot) = CompanionProtocolParser.parse(json) else {
            XCTFail("Expected .stateChanged event")
            return
        }
        let theme = snapshot.theme
        XCTAssertEqual(theme?.atmosphere, "deep_ocean")
        XCTAssertEqual(theme?.atmosphereName, "Deep Ocean")
        XCTAssertEqual(theme?.colorScheme, "system")
        XCTAssertEqual(theme?.accentMode, "custom")
        XCTAssertEqual(theme?.surfaceStyle, "matte")
        XCTAssertEqual(theme?.dualTone, true)
        XCTAssertEqual(theme?.dark, CompanionThemePalette(canvas: "#0A101D", card: "#121C30", accent: "#38BDF8", accentSecondary: "#6366F1"))
        XCTAssertEqual(theme?.light?.canvas, "#EEF4FA")
    }

    func testMalformedOrMissingThemeLeavesTheSnapshotIntact() {
        for themeJSON in [#""theme":"deep_ocean","#, #""theme":42,"#, ""] {
            let json = #"{"type":"state_snapshot",\#(themeJSON)"isRecording":true,"bufferedSeconds":7}"#
            guard case .snapshot(let snapshot) = CompanionProtocolParser.parse(json) else {
                XCTFail("Expected .snapshot event for \(themeJSON)")
                continue
            }
            XCTAssertNil(snapshot.theme)
            XCTAssertTrue(snapshot.isRecording)
            XCTAssertEqual(snapshot.bufferedSeconds, 7)
        }
    }

    func testParseTelemetryTick() {
        let tickJson = """
        {
            "type": "telemetry_tick",
            "recordingElapsedSeconds": 12.3,
            "extendedBufferElapsedSeconds": 45.6,
            "sessionElapsedSeconds": 0.0,
            "bufferedSeconds": 12.3,
            "bufferMemoryBytes": 52428800,
            "bufferMemoryFormatted": "50 MB"
        }
        """

        let event = CompanionProtocolParser.parse(tickJson)
        guard case .telemetry(let tick) = event else {
            XCTFail("Expected .telemetry event")
            return
        }
        XCTAssertEqual(tick.recordingElapsedSeconds, 12.3, accuracy: 0.01)
        XCTAssertEqual(tick.bufferMemoryBytes, 52428800)
        XCTAssertEqual(tick.bufferMemoryFormatted, "50 MB")
    }

    func testParseThumbnailResponse() {
        let thumbJson = """
        {
            "type": "thumbnail_response",
            "clipId": "clip-99",
            "thumbnailBase64": "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=="
        }
        """

        let event = CompanionProtocolParser.parse(thumbJson)
        guard case .thumbnail(let clipId, let base64) = event else {
            XCTFail("Expected .thumbnail event")
            return
        }
        XCTAssertEqual(clipId, "clip-99")
        XCTAssertTrue(base64?.hasPrefix("iVBORw0") == true)
    }

    func testParseThumbnailResponseWithNullBase64() {
        let thumbJson = """
        {
            "type": "thumbnail_response",
            "clipId": "clip-pending",
            "thumbnailBase64": null
        }
        """

        let event = CompanionProtocolParser.parse(thumbJson)
        guard case .thumbnail(let clipId, let base64) = event else {
            XCTFail("Expected .thumbnail event")
            return
        }
        XCTAssertEqual(clipId, "clip-pending")
        XCTAssertNil(base64)
    }

    func testParseDeniedAuthResponse() {
        let deniedJson = """
        {
            "type": "auth_response",
            "status": "denied",
            "serverName": "Security Mac",
            "serverVersion": "1.7.3"
        }
        """

        let event = CompanionProtocolParser.parse(deniedJson)
        guard case .auth(let auth) = event else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertEqual(auth.status, "denied")
        XCTAssertEqual(auth.serverName, "Security Mac")
    }

    func testParsePongAndError() {
        let pongEvent = CompanionProtocolParser.parse("{\"type\":\"pong\"}")
        XCTAssertEqual(pongEvent, .pong)

        let errEvent = CompanionProtocolParser.parse("{\"type\":\"error\",\"message\":\"Invalid token\"}")
        guard case .serverError(let err) = errEvent else {
            XCTFail("Expected .serverError event")
            return
        }
        XCTAssertEqual(err.message, "Invalid token")
        XCTAssertFalse(err.endsConnection, "An error without a code doesn't explain a disconnect")

        let busy = CompanionProtocolParser.parse("{\"type\":\"error\",\"message\":\"Busy\",\"code\":\"busy\"}")
        guard case .serverError(let busyErr) = busy else {
            XCTFail("Expected .serverError event")
            return
        }
        XCTAssertEqual(busyErr.code, "busy")
        XCTAssertTrue(busyErr.endsConnection)
    }

    func testParseAuthChallengeAndPairingFields() {
        let challenge = CompanionProtocolParser.parse(#"{"type":"auth_challenge","nonce":"n0nce","serverId":"mac-1","serverName":"Studio","serverVersion":"1.8"}"#)
        XCTAssertEqual(challenge, .challenge(CompanionAuthChallenge(nonce: "n0nce", serverId: "mac-1", serverName: "Studio", serverVersion: "1.8")))

        guard case .auth(let pending) = CompanionProtocolParser.parse(#"{"type":"auth_response","status":"pending","serverName":"Studio","serverVersion":"1.8","pairingCode":"0420"}"#) else {
            return XCTFail("Expected .auth event")
        }
        XCTAssertEqual(pending.pairingCode, "0420")

        guard case .auth(let denied) = CompanionProtocolParser.parse(#"{"type":"auth_response","status":"denied","serverName":"Studio","serverVersion":"1.8","reason":"revoked"}"#) else {
            return XCTFail("Expected .auth event")
        }
        XCTAssertEqual(denied.reason, "revoked")
    }

    func testHelloAnnouncesProtocolVersion() throws {
        let json = try CompanionProtocolParser.encodeClientMessage(.hello(deviceId: "d", deviceName: "n"))
        XCTAssertTrue(json.contains(#""protocolVersion":2"#), json)
    }

    func testParseMalformedOrUnknown() {
        let unknownEvent = CompanionProtocolParser.parse("{\"type\":\"custom_future_type\",\"foo\":\"bar\"}")
        guard case .unknown(let rawType, _) = unknownEvent else {
            XCTFail("Expected .unknown event")
            return
        }
        XCTAssertEqual(rawType, "custom_future_type")

        let malformedEvent = CompanionProtocolParser.parse("NOT_JSON")
        guard case .error = malformedEvent else {
            XCTFail("Expected .error event for malformed input")
            return
        }
    }

    func testAuthResponseCarriesTheMacsStableIdWhenSent() {
        let withId = CompanionProtocolParser.parse(
            "{\"type\":\"auth_response\",\"status\":\"approved\",\"serverName\":\"Mac\",\"serverVersion\":\"1.7.3\",\"serverId\":\"5F1C\"}"
        )
        guard case .auth(let authWithId) = withId else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertEqual(authWithId.serverId, "5F1C")

        let withoutId = CompanionProtocolParser.parse(
            "{\"type\":\"auth_response\",\"status\":\"approved\",\"serverName\":\"Mac\",\"serverVersion\":\"1.7.3\"}"
        )
        guard case .auth(let authWithoutId) = withoutId else {
            XCTFail("Expected .auth event")
            return
        }
        XCTAssertNil(authWithoutId.serverId)
    }

    func testParseExtendedStateSnapshotWithAudioAppsDisplaysAndProfiles() {
        let json = """
        {
            "type": "state_snapshot",
            "isRecording": true,
            "isSessionRecording": false,
            "saveStatus": "idle",
            "microphoneVolume": 0.65,
            "systemAudioVolume": 0.85,
            "perAppAudioEnabled": false,
            "audioApps": [
                {"bundleId": "com.hnc.Discord", "name": "Discord", "isMuted": true, "isRunning": true}
            ],
            "displays": [
                {"id": "builtin:main", "name": "Built-in Retina Display", "isActive": true, "isConnected": true}
            ],
            "profiles": [
                {"id": "prof-1", "name": "Gaming", "summary": "120 fps · 35 Mbps", "isActive": true}
            ],
            "recentClips": []
        }
        """

        guard case .snapshot(let snapshot) = CompanionProtocolParser.parse(json) else {
            return XCTFail("Expected .snapshot event")
        }
        XCTAssertEqual(snapshot.microphoneVolume, 0.65, accuracy: 0.001)
        XCTAssertEqual(snapshot.systemAudioVolume, 0.85, accuracy: 0.001)
        XCTAssertFalse(snapshot.perAppAudioEnabled)
        XCTAssertEqual(snapshot.audioApps, [CompanionAudioApp(bundleId: "com.hnc.Discord", name: "Discord", isMuted: true, isRunning: true)])
        XCTAssertEqual(snapshot.displays, [CompanionDisplayInfo(id: "builtin:main", name: "Built-in Retina Display", isActive: true, isConnected: true)])
        XCTAssertEqual(snapshot.profiles, [CompanionProfileSummary(id: "prof-1", name: "Gaming", summary: "120 fps · 35 Mbps", isActive: true)])
        XCTAssertEqual(snapshot.mutedAudioAppsCount, 1)
        XCTAssertEqual(snapshot.activeDisplayName, "Built-in Retina Display")
        XCTAssertEqual(snapshot.activeProfileName, "Gaming")
        XCTAssertTrue(snapshot.hasCaptureSetupOptions)
        // This Mac predates the camera overlay, so it has no camera fields.
        XCTAssertFalse(snapshot.isCameraOverlayEnabled)
        XCTAssertFalse(snapshot.isCameraOverlayAvailable)
    }

    func testParseCameraOverlayState() {
        let json = """
        {
            "type": "state_snapshot",
            "isRecording": true,
            "isSessionRecording": false,
            "saveStatus": "idle",
            "isCameraOverlayEnabled": true,
            "isCameraOverlayAvailable": true,
            "recentClips": []
        }
        """

        guard case .snapshot(let snapshot) = CompanionProtocolParser.parse(json) else {
            return XCTFail("Expected .snapshot event")
        }
        XCTAssertTrue(snapshot.isCameraOverlayEnabled)
        XCTAssertTrue(snapshot.isCameraOverlayAvailable)
    }

    func testParseProtocolV2SnapshotFieldsAndSafeDefaults() {
        let minimalJson = """
        {"type":"state_snapshot","microphoneVolume":0.7}
        """
        guard case .snapshot(let minimal) = CompanionProtocolParser.parse(minimalJson) else {
            return XCTFail("Expected .snapshot event")
        }
        XCTAssertEqual(minimal.microphoneGain, 0.7, accuracy: 0.001)
        XCTAssertEqual(minimal.microphoneGainMax, 1.0, accuracy: 0.001)
        XCTAssertTrue(minimal.isExtendedReplayAvailable)
        XCTAssertTrue(minimal.isSessionRecordingAvailable)
        XCTAssertTrue(minimal.isAudioMixingAvailable)
        XCTAssertTrue(minimal.isQuickSavePresetsAvailable)
        XCTAssertTrue(minimal.isCaptureProfilesAvailable)
        XCTAssertFalse(minimal.isAutoRecordGamesAvailable)
        XCTAssertFalse(minimal.autoRecordGamesEnabled)
        XCTAssertNil(minimal.activeGameName)
        XCTAssertTrue(minimal.showCursorInRecordings)
        XCTAssertNil(minimal.cameraOverlayPosition)
        XCTAssertNil(minimal.cameraOverlaySize)
        XCTAssertTrue(minimal.warnings.isEmpty)

        let fullJson = """
        {
            "type": "state_snapshot",
            "microphoneVolume": 0.8,
            "microphoneGain": 2.4,
            "microphoneGainMax": 4.0,
            "isExtendedReplayAvailable": false,
            "isSessionRecordingAvailable": false,
            "isAudioMixingAvailable": false,
            "isQuickSavePresetsAvailable": false,
            "isCaptureProfilesAvailable": false,
            "isAutoRecordGamesAvailable": true,
            "autoRecordGamesEnabled": true,
            "activeGameName": "Hades II",
            "showCursorInRecordings": false,
            "cameraOverlayPosition": "topRight",
            "cameraOverlaySize": "large",
            "warnings": ["External drive disconnected", "Microphone stalled"],
            "recentClips": [
                {
                    "id": "c1",
                    "filename": "Clip.mp4",
                    "isFavorite": true,
                    "tags": ["Clutch", "Highlight"],
                    "note": "Final boss clear"
                }
            ]
        }
        """
        guard case .snapshot(let full) = CompanionProtocolParser.parse(fullJson) else {
            return XCTFail("Expected .snapshot event")
        }
        XCTAssertEqual(full.microphoneGain, 2.4, accuracy: 0.001)
        XCTAssertEqual(full.microphoneGainMax, 4.0, accuracy: 0.001)
        XCTAssertFalse(full.isExtendedReplayAvailable)
        XCTAssertFalse(full.isSessionRecordingAvailable)
        XCTAssertFalse(full.isAudioMixingAvailable)
        XCTAssertFalse(full.isQuickSavePresetsAvailable)
        XCTAssertFalse(full.isCaptureProfilesAvailable)
        XCTAssertTrue(full.isAutoRecordGamesAvailable)
        XCTAssertTrue(full.autoRecordGamesEnabled)
        XCTAssertEqual(full.activeGameName, "Hades II")
        XCTAssertFalse(full.showCursorInRecordings)
        XCTAssertEqual(full.cameraOverlayPosition, "topRight")
        XCTAssertEqual(full.cameraOverlaySize, "large")
        XCTAssertEqual(full.warnings, ["External drive disconnected", "Microphone stalled"])
        XCTAssertEqual(full.recentClips.first?.isFavorite, true)
        XCTAssertEqual(full.recentClips.first?.tags, ["Clutch", "Highlight"])
        XCTAssertEqual(full.recentClips.first?.note, "Final boss clear")
    }

    func testParseNewServerEventsAndMediaURL() {
        let levelsJson = #"{"type":"audio_levels","microphone":0.42,"systemAudio":0.65}"#
        guard case .audioLevels(let levels) = CompanionProtocolParser.parse(levelsJson) else {
            return XCTFail("Expected .audioLevels")
        }
        XCTAssertEqual(levels.microphone, 0.42, accuracy: 0.001)
        XCTAssertEqual(levels.systemAudio, 0.65, accuracy: 0.001)

        let feedbackJson = #"{"type":"action_feedback","kind":"error","title":"Save failed","message":"Disk full"}"#
        guard case .actionFeedback(let feedback) = CompanionProtocolParser.parse(feedbackJson) else {
            return XCTFail("Expected .actionFeedback")
        }
        XCTAssertEqual(feedback.parsedKind, .error)
        XCTAssertEqual(feedback.title, "Save failed")
        XCTAssertEqual(feedback.message, "Disk full")

        let mediaJson = #"{"type":"clip_media_response","clipId":"clip-1","httpPort":7376,"token":"abc123","filename":"Replay.mp4","fileSize":123456,"mimeType":"video/mp4","error":null}"#
        guard case .clipMedia(let media) = CompanionProtocolParser.parse(mediaJson) else {
            return XCTFail("Expected .clipMedia")
        }
        XCTAssertEqual(media.mediaURL(connectedHost: "192.168.1.50")?.absoluteString, "http://192.168.1.50:7376/clips/clip-1?token=abc123")
        XCTAssertEqual(media.mediaURL(connectedHost: "fe80::1%en0")?.absoluteString, "http://[fe80::1]:7376/clips/clip-1?token=abc123")
    }

    func testEncodeNewClientMessagesAndMicBoostVolume() throws {
        XCTAssertEqual(CompanionClientMessage.setVolume(target: "microphone", volume: 2.75, maxGain: 4.0).volume ?? 0, 2.75, accuracy: 0.001)
        XCTAssertEqual(CompanionClientMessage.setVolume(target: "microphone", volume: 5.0, maxGain: 4.0).volume ?? 0, 4.0, accuracy: 0.001)
        XCTAssertEqual(CompanionClientMessage.setVolume(target: "systemAudio", volume: 2.5).volume ?? 0, 1.0, accuracy: 0.001)

        let durationJson = try CompanionProtocolParser.encodeClientMessage(.saveReplayDuration(15))
        XCTAssertTrue(durationJson.contains(#""type":"save_replay_duration""#))
        XCTAssertTrue(durationJson.contains(#""durationSeconds":15"#))

        let subJson = try CompanionProtocolParser.encodeClientMessage(.subscribeAudioLevels())
        XCTAssertTrue(subJson.contains(#""type":"subscribe_audio_levels""#))

        let unsubJson = try CompanionProtocolParser.encodeClientMessage(.unsubscribeAudioLevels())
        XCTAssertTrue(unsubJson.contains(#""type":"unsubscribe_audio_levels""#))

        let favJson = try CompanionProtocolParser.encodeClientMessage(.toggleClipFavorite("c1"))
        XCTAssertTrue(favJson.contains(#""type":"toggle_clip_favorite""#))
        XCTAssertTrue(favJson.contains(#""clipId":"c1""#))

        let metaJson = try CompanionProtocolParser.encodeClientMessage(.updateClipMetadata(clipId: "c1", isFavorite: true, tags: ["Clutch"], note: "Nice"))
        XCTAssertTrue(metaJson.contains(#""type":"update_clip_metadata""#))
        XCTAssertTrue(metaJson.contains(#""note":"Nice""#))

        let renameJson = try CompanionProtocolParser.encodeClientMessage(.renameClip(clipId: "c1", newName: "Ace"))
        XCTAssertTrue(renameJson.contains(#""type":"rename_clip""#))
        XCTAssertTrue(renameJson.contains(#""newName":"Ace""#))

        let camJson = try CompanionProtocolParser.encodeClientMessage(.setCameraLayout(position: "topLeft", size: "small"))
        XCTAssertTrue(camJson.contains(#""type":"set_camera_layout""#))
        XCTAssertTrue(camJson.contains(#""position":"topLeft""#))
        XCTAssertTrue(camJson.contains(#""size":"small""#))

        let ptmJson = try CompanionProtocolParser.encodeClientMessage(.pushToMute(active: true))
        XCTAssertTrue(ptmJson.contains(#""type":"push_to_mute""#))
        XCTAssertTrue(ptmJson.contains(#""active":true"#))

        let reqMediaJson = try CompanionProtocolParser.encodeClientMessage(.requestClipMedia("c1"))
        XCTAssertTrue(reqMediaJson.contains(#""type":"request_clip_media""#))
        XCTAssertTrue(reqMediaJson.contains(#""clipId":"c1""#))

        let shotActionJson = try CompanionProtocolParser.encodeClientMessage(.action(CompanionActions.takeScreenshot))
        XCTAssertTrue(shotActionJson.contains(#""action":"takeScreenshot""#))
    }

    func testParseScreenshotAvailabilityAndScreenshotClipSummary() {
        let supportedJson = """
        {
            "type": "state_snapshot",
            "isScreenshotAvailable": true,
            "recentClips": [
                {
                    "id": "shot-1",
                    "filename": "Screenshot_2026-12-02.png",
                    "kind": "screenshot",
                    "savedAt": 1760000000.0,
                    "fileSize": 2400000,
                    "hasThumbnail": true
                }
            ]
        }
        """
        guard case .snapshot(let snap) = CompanionProtocolParser.parse(supportedJson) else {
            return XCTFail("Expected .snapshot")
        }
        XCTAssertTrue(snap.isScreenshotAvailable)
        XCTAssertEqual(snap.recentClips.first?.isScreenshot, true)
        XCTAssertNil(snap.recentClips.first?.duration)

        let afterTick = snap.applying(CompanionTelemetryTick(recordingElapsedSeconds: 5))
        XCTAssertTrue(afterTick.isScreenshotAvailable)

        let legacyJson = #"{"type":"state_snapshot","isRecording":false}"#
        guard case .snapshot(let legacy) = CompanionProtocolParser.parse(legacyJson) else {
            return XCTFail("Expected legacy .snapshot")
        }
        XCTAssertFalse(legacy.isScreenshotAvailable)
    }
}
