@preconcurrency import AVFoundation
import SwiftUI

struct BarcodeScannerView: View {
    @Environment(\.dismiss) private var dismiss
    let onScanned: (String) -> Void

    @State private var authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
    @State private var isTorchOn = false
    @State private var manualCode = ""

    var body: some View {
        NavigationStack {
            ZStack {
                if authorizationStatus == .authorized {
                    ScannerCameraRepresentable(isTorchOn: $isTorchOn) { code in
                        HapticManager.shared.success()
                        onScanned(code)
                        dismiss()
                    }
                    .ignoresSafeArea()

                    VStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 18)
                            .strokeBorder(Color.atletAccent, lineWidth: 3)
                            .frame(width: 260, height: 150)
                            .background(Color.black.opacity(0.05))
                        Spacer()

                        VStack(spacing: 12) {
                            Text("Наведите камеру на штрихкод упаковки")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                            HStack(spacing: 12) {
                                Button {
                                    isTorchOn.toggle()
                                } label: {
                                    Label(isTorchOn ? "Фонарик вкл." : "Фонарик", systemImage: isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                        .font(.subheadline.weight(.semibold))
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 9)
                                        .background(.ultraThinMaterial)
                                        .clipShape(Capsule())
                                }
                            }
                        }
                        .padding(.bottom, 28)
                    }
                } else {
                    VStack(spacing: 16) {
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 52))
                            .foregroundStyle(Color.atletAccent)
                        Text("Доступ к камере для сканера")
                            .font(.headline)
                        Text("Вы можете разрешить доступ к камере или ввести цифровой код штрихкода вручную ниже.")
                            .font(.subheadline)
                            .foregroundStyle(Color.atletTextSecondary)
                            .multilineTextAlignment(.center)

                        if authorizationStatus == .notDetermined {
                            AtletPrimaryButton(title: "Разрешить камеру", systemImage: "camera.fill") {
                                AVCaptureDevice.requestAccess(for: .video) { granted in
                                    Task { @MainActor in
                                        authorizationStatus = granted ? .authorized : .denied
                                    }
                                }
                            }
                        }

                        HStack {
                            TextField("Штрихкод (напр. 4607025392408)", text: $manualCode)
                                .keyboardType(.numberPad)
                                .textFieldStyle(.roundedBorder)
                            Button("Найти") {
                                let trimmed = manualCode.trimmingCharacters(in: .whitespacesAndNewlines)
                                guard !trimmed.isEmpty else { return }
                                onScanned(trimmed)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                    .padding(24)
                }
            }
            .navigationTitle("Сканер штрихкода")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
    }
}

private struct ScannerCameraRepresentable: UIViewControllerRepresentable {
    @Binding var isTorchOn: Bool
    let onDetected: (String) -> Void

    func makeUIViewController(context: Context) -> ScannerViewController {
        let vc = ScannerViewController()
        vc.onDetected = onDetected
        return vc
    }

    func updateUIViewController(_ uiViewController: ScannerViewController, context: Context) {
        uiViewController.setTorch(enabled: isTorchOn)
    }
}

private final class ScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onDetected: ((String) -> Void)?

    private let session = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasReported = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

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
        output.metadataObjectTypes = [.ean8, .ean13, .upce, .code128]

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        preview.frame = view.bounds
        view.layer.addSublayer(preview)
        previewLayer = preview
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        hasReported = false
        let captureSession = session
        DispatchQueue.global(qos: .userInitiated).async {
            if !captureSession.isRunning {
                captureSession.startRunning()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        let captureSession = session
        DispatchQueue.global(qos: .userInitiated).async {
            if captureSession.isRunning {
                captureSession.stopRunning()
            }
        }
    }

    func setTorch(enabled: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = enabled ? .on : .off
        device.unlockForConfiguration()
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !hasReported,
              let obj = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = obj.stringValue, !value.isEmpty else {
            return
        }
        hasReported = true
        onDetected?(value)
    }
}
