import SwiftUI
import AVFoundation
import UIKit

public struct QRScannerView: View {
    @Environment(\.themePalette) private var palette

    public var onScannedURI: (QRPairingURI) -> Void
    public var onOpenSettings: () -> Void
    public var onDismiss: () -> Void

    @State private var authorizationStatus: AVAuthorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var scanError: String? = nil
    @State private var hasHandledScan = false

    public init(
        onScannedURI: @escaping (QRPairingURI) -> Void,
        onOpenSettings: @escaping () -> Void = {},
        onDismiss: @escaping () -> Void
    ) {
        self.onScannedURI = onScannedURI
        self.onOpenSettings = onOpenSettings
        self.onDismiss = onDismiss
    }

    private var hasCameraHardware: Bool {
        AVCaptureDevice.default(for: .video) != nil
    }

    public var body: some View {
        ZStack {
            palette.canvasColor.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    Text("Scan Pairing QR Code")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)

                    Spacer()

                    Button("Cancel") {
                        onDismiss()
                    }
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(palette.accentColor)
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 14)

                contentView
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear {
            checkPermission()
        }
    }

    @ViewBuilder
    private var contentView: some View {
        if !hasCameraHardware {
            fallbackCard(
                icon: "camera.fill",
                title: "Camera unavailable",
                message: "This device doesn’t have a camera available for QR scanning. Enter your Mac’s IP address manually instead.",
                actionTitle: nil,
                action: nil
            )
        } else {
            switch authorizationStatus {
            case .authorized:
                ZStack {
                    QRCameraPreview(onCodeScanned: handleScannedCode)
                        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .strokeBorder(palette.accentColor.opacity(0.65), lineWidth: 2)
                                .frame(width: 220, height: 220)
                        )
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)

                    VStack {
                        Spacer()

                        if let scanError {
                            Text(scanError)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .background(AppColors.danger.opacity(0.92), in: Capsule())
                                .padding(.bottom, 12)
                        }

                        Text("Point at the QR code in ReplayCap → Settings → Companion")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(.white)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .background(Color.black.opacity(0.65), in: Capsule())
                            .padding(.horizontal, 24)
                            .padding(.bottom, 34)
                    }
                }

            case .notDetermined:
                ProgressView("Requesting camera access…")
                    .foregroundColor(AppColors.textSecondary)

            case .denied, .restricted:
                fallbackCard(
                    icon: "camera.badge.ellipsis",
                    title: "Camera access is off",
                    message: "Allow camera access in Settings so ReplayCap Companion can scan pairing QR codes.",
                    actionTitle: "Open Settings",
                    action: onOpenSettings
                )

            @unknown default:
                fallbackCard(
                    icon: "camera.fill",
                    title: "Camera unavailable",
                    message: "Unable to access the camera on this device.",
                    actionTitle: nil,
                    action: nil
                )
            }
        }
    }

    private func fallbackCard(
        icon: String,
        title: String,
        message: String,
        actionTitle: String?,
        action: (() -> Void)?
    ) -> some View {
        VStack(spacing: 16) {
            GlassCard(cornerRadius: AppRadii.large) {
                VStack(spacing: 14) {
                    Image(systemName: icon)
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundColor(palette.accentColor)

                    Text(title)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(AppColors.textPrimary)

                    Text(message)
                        .font(.system(size: 14))
                        .foregroundColor(AppColors.textSecondary)
                        .multilineTextAlignment(.center)

                    if let actionTitle, let action {
                        AccentButton(text: actionTitle, onClick: action)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 24)
        }
    }

    private func checkPermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationStatus = status
        if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async {
                    authorizationStatus = granted ? .authorized : .denied
                }
            }
        }
    }

    private func handleScannedCode(_ raw: String) {
        guard !hasHandledScan else { return }
        if let uri = QRPairingURI.parse(raw) {
            hasHandledScan = true
            CompanionHaptics.performOutcome(.success)
            onScannedURI(uri)
        } else {
            scanError = "Not a valid ReplayCap pairing QR code"
        }
    }
}

private struct QRCameraPreview: UIViewRepresentable {
    let onCodeScanned: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCodeScanned: onCodeScanned)
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        context.coordinator.startSession(in: view)
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        context.coordinator.onCodeScanned = onCodeScanned
        uiView.updatePreviewFrame()
    }

    static func dismantleUIView(_ uiView: PreviewUIView, coordinator: Coordinator) {
        coordinator.stopSession()
    }

    final class PreviewUIView: UIView {
        var previewLayer: AVCaptureVideoPreviewLayer?

        override func layoutSubviews() {
            super.layoutSubviews()
            updatePreviewFrame()
        }

        func updatePreviewFrame() {
            previewLayer?.frame = bounds
        }
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate {
        var onCodeScanned: (String) -> Void
        private let session = AVCaptureSession()
        private let sessionQueue = DispatchQueue(label: "com.replaycap.qrscanner")
        private var isConfigured = false

        init(onCodeScanned: @escaping (String) -> Void) {
            self.onCodeScanned = onCodeScanned
        }

        func startSession(in view: PreviewUIView) {
            sessionQueue.async { [weak self] in
                guard let self else { return }
                if !self.isConfigured {
                    self.configureSession()
                }
                if !self.session.isRunning {
                    self.session.startRunning()
                }
                DispatchQueue.main.async {
                    if view.previewLayer == nil {
                        let layer = AVCaptureVideoPreviewLayer(session: self.session)
                        layer.videoGravity = .resizeAspectFill
                        layer.frame = view.bounds
                        view.layer.addSublayer(layer)
                        view.previewLayer = layer
                    }
                }
            }
        }

        func stopSession() {
            sessionQueue.async { [weak self] in
                guard let self, self.session.isRunning else { return }
                self.session.stopRunning()
            }
        }

        private func configureSession() {
            guard let device = AVCaptureDevice.default(for: .video),
                  let input = try? AVCaptureDeviceInput(device: device),
                  session.canAddInput(input) else {
                return
            }
            session.addInput(input)

            let output = AVCaptureMetadataOutput()
            guard session.canAddOutput(output) else { return }
            session.addOutput(output)
            output.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            if output.availableMetadataObjectTypes.contains(.qr) {
                output.metadataObjectTypes = [.qr]
            }
            isConfigured = true
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
                  object.type == .qr,
                  let stringValue = object.stringValue else {
                return
            }
            onCodeScanned(stringValue)
        }
    }
}
