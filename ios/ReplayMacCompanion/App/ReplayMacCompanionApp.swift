import SwiftUI

@main
struct ReplayCapCompanionApp: App {
    @Environment(\.colorScheme) private var systemColorScheme
    @StateObject private var viewModel: CompanionViewModel

    init() {
        let repo = CompanionRepository()
        _viewModel = StateObject(wrappedValue: CompanionViewModel(repository: repo))
    }

    private var activeServerName: String {
        if case .connected(let name, _, _, _, _, _) = viewModel.connectionState {
            return name
        }
        return "ReplayCap"
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                if viewModel.connectionState.isConnected {
                    HomeScreen(
                        connectionState: viewModel.connectionState,
                        snapshot: viewModel.snapshot,
                        thumbnails: viewModel.thumbnails,
                        isDemo: viewModel.isDemo,
                        keepScreenAwake: viewModel.keepScreenAwake,
                        actionFeedback: viewModel.actionFeedback,
                        onDismissActionFeedback: {
                            viewModel.dismissActionFeedback()
                        },
                        onToggleKeepScreenAwake: {
                            viewModel.setKeepScreenAwake(!viewModel.keepScreenAwake)
                        },
                        onDisconnect: {
                            viewModel.disconnect()
                        },
                        onSaveReplay: {
                            viewModel.saveReplay()
                        },
                        onSaveReplayDuration: { seconds in
                            viewModel.saveReplayDuration(seconds)
                        },
                        onTakeScreenshot: {
                            viewModel.takeScreenshot()
                        },
                        onSaveExtendedReplay: {
                            viewModel.saveExtendedReplay()
                        },
                        onToggleBuffer: {
                            viewModel.toggleBuffer()
                        },
                        onToggleSession: {
                            viewModel.toggleSession()
                        },
                        onToggleMicrophone: {
                            viewModel.toggleMicrophone()
                        },
                        onToggleSystemAudio: {
                            viewModel.toggleSystemAudio()
                        },
                        onToggleCamera: {
                            viewModel.toggleCamera()
                        },
                        onOpenAudioMixer: {
                            viewModel.openAudioMixer()
                        },
                        onOpenCaptureSetup: {
                            viewModel.openCaptureSetup()
                        },
                        onClipSelected: { clip in
                            viewModel.selectClip(clip)
                        },
                        onOpenTutorial: {
                            viewModel.openTutorial()
                        },
                        onOpenAppearance: {
                            viewModel.openAppearance()
                        }
                    )
                } else {
                    ConnectionScreen(
                        connectionState: viewModel.connectionState,
                        previouslyConnectedItems: viewModel.previouslyConnectedItems,
                        discoveredMacs: viewModel.filteredDiscoveredMacs,
                        isDiscovering: viewModel.isDiscovering,
                        isLocalNetworkDenied: viewModel.isLocalNetworkDenied,
                        manualHost: viewModel.manualHost,
                        manualPort: viewModel.manualPort,
                        onManualHostChange: { host in
                            viewModel.setManualHost(host)
                        },
                        onManualPortChange: { port in
                            viewModel.setManualPort(port)
                        },
                        onConnect: { host, port in
                            viewModel.connect(host: host, portStr: port)
                        },
                        onConnectRememberedMac: { item in
                            viewModel.connectRememberedMac(item)
                        },
                        onForgetMac: { mac in
                            viewModel.forgetMac(mac)
                        },
                        onOpenSettings: {
                            viewModel.openAppSettings()
                        },
                        onRefreshDiscovery: {
                            viewModel.refreshDiscovery()
                        },
                        onCancelConnection: {
                            viewModel.disconnect()
                        },
                        onDismissError: {
                            viewModel.dismissError()
                        },
                        onOpenTutorial: {
                            viewModel.openTutorial()
                        },
                        onOpenQRScanner: {
                            viewModel.openQRScanner()
                        },
                        onTryDemo: {
                            viewModel.startDemo()
                        }
                    )
                }

                if viewModel.showTutorialDialog {
                    OnboardingDialog {
                        viewModel.dismissTutorial()
                    }
                    .transition(.opacity)
                }
            }
            .themed(viewModel.palette)
            .onAppear {
                viewModel.setSystemColorScheme(systemColorScheme)
            }
            .onChange(of: systemColorScheme) { newScheme in
                viewModel.setSystemColorScheme(newScheme)
            }
            .sheet(item: $viewModel.selectedClip) { clip in
                ClipDetailsBottomSheet(
                    clip: clip,
                    thumbnailBase64: viewModel.thumbnails[clip.id],
                    connectedHost: viewModel.connectedHost,
                    isDemo: viewModel.isDemo,
                    clipMediaResponse: viewModel.clipMediaResponse,
                    onRevealInFinder: { clipId in
                        viewModel.revealClip(clipId)
                    },
                    onTrimClip: { clipId in
                        viewModel.trimClip(clipId)
                    },
                    onCopyClip: { clipId in
                        viewModel.copyClip(clipId)
                    },
                    onDeleteClip: { clipId in
                        viewModel.deleteClip(clipId)
                    },
                    onToggleFavorite: { clipId in
                        viewModel.toggleClipFavorite(clipId)
                    },
                    onUpdateMetadata: { clipId, isFav, tags, note in
                        viewModel.updateClipMetadata(clipId: clipId, isFavorite: isFav, tags: tags, note: note)
                    },
                    onRenameClip: { clipId, newName in
                        viewModel.renameClip(clipId: clipId, newName: newName)
                    },
                    onRequestClipMedia: { clipId in
                        viewModel.requestClipMedia(clipId)
                    },
                    onClearClipMedia: {
                        viewModel.clearClipMediaResponse()
                    },
                    onDismiss: {
                        viewModel.selectClip(nil)
                    }
                )
                .themed(viewModel.palette)
            }
            .sheet(isPresented: $viewModel.showAudioMixerSheet) {
                AudioMixerBottomSheet(
                    snapshot: viewModel.snapshot,
                    audioLevels: viewModel.audioLevels,
                    onToggleMicrophone: {
                        viewModel.toggleMicrophone()
                    },
                    onToggleSystemAudio: {
                        viewModel.toggleSystemAudio()
                    },
                    onSetMicrophoneVolume: { volume, isFinal in
                        viewModel.setMicrophoneVolume(volume, isFinal: isFinal)
                    },
                    onSetSystemAudioVolume: { volume, isFinal in
                        viewModel.setSystemAudioVolume(volume, isFinal: isFinal)
                    },
                    onToggleAppMute: { bundleId in
                        viewModel.toggleAppMute(bundleId)
                    },
                    onUnmuteAllApps: {
                        viewModel.unmuteAllApps()
                    },
                    onSubscribeAudioLevels: {
                        viewModel.subscribeAudioLevels()
                    },
                    onUnsubscribeAudioLevels: {
                        viewModel.unsubscribeAudioLevels()
                    },
                    onDismiss: {
                        viewModel.dismissAudioMixer()
                    }
                )
                .themed(viewModel.palette)
            }
            .sheet(isPresented: $viewModel.showCaptureSetupSheet) {
                CaptureSetupBottomSheet(
                    snapshot: viewModel.snapshot,
                    onSelectDisplay: { displayId in
                        viewModel.selectDisplay(displayId)
                    },
                    onApplyProfile: { profileId in
                        viewModel.applyProfile(profileId)
                    },
                    onToggleCursor: {
                        viewModel.toggleCursor()
                    },
                    onToggleAutoRecordGames: {
                        viewModel.toggleAutoRecordGames()
                    },
                    onSetCameraLayout: { position, size in
                        viewModel.setCameraLayout(position: position, size: size)
                    },
                    onDismiss: {
                        viewModel.dismissCaptureSetup()
                    }
                )
                .themed(viewModel.palette)
            }
            .sheet(isPresented: $viewModel.showAppearanceSheet) {
                AppearanceBottomSheet(
                    macTheme: viewModel.macTheme,
                    matchMac: viewModel.matchMacTheme,
                    isDemo: viewModel.isDemo,
                    onSetMatchMac: { match in
                        viewModel.setMatchMacTheme(match)
                    },
                    onSelectAtmosphere: { atmosphereId in
                        viewModel.selectDemoAtmosphere(atmosphereId)
                    },
                    onDismiss: {
                        viewModel.dismissAppearance()
                    }
                )
                .themed(viewModel.palette)
            }
            .sheet(isPresented: $viewModel.showQRScannerSheet) {
                QRScannerView(
                    onScannedURI: { uri in
                        viewModel.connectWithQRCode(uri)
                    },
                    onOpenSettings: {
                        viewModel.openAppSettings()
                    },
                    onDismiss: {
                        viewModel.dismissQRScanner()
                    }
                )
                .themed(viewModel.palette)
            }
            .fullScreenCover(isPresented: $viewModel.showDeckMode) {
                DeckModeView(
                    serverName: activeServerName,
                    snapshot: viewModel.snapshot,
                    configuration: viewModel.deckConfiguration,
                    onUpdateConfiguration: { config in
                        viewModel.updateDeckConfiguration(config)
                    },
                    onSaveReplay: {
                        viewModel.saveReplay()
                    },
                    onTakeScreenshot: {
                        viewModel.takeScreenshot()
                    },
                    onSaveExtendedReplay: {
                        viewModel.saveExtendedReplay()
                    },
                    onToggleBuffer: {
                        viewModel.toggleBuffer()
                    },
                    onToggleSession: {
                        viewModel.toggleSession()
                    },
                    onToggleMicrophone: {
                        viewModel.toggleMicrophone()
                    },
                    onToggleSystemAudio: {
                        viewModel.toggleSystemAudio()
                    },
                    onToggleCamera: {
                        viewModel.toggleCamera()
                    },
                    onPushToMute: { active in
                        viewModel.pushToMute(active: active)
                    },
                    onExit: {
                        viewModel.exitDeckMode()
                    }
                )
                .themed(viewModel.palette)
            }
        }
    }
}
