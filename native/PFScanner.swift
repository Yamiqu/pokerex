import AVFoundation
import UIKit

final class PFScanner: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
  var cancelTitle = "Cancel Scan"
  var completion: ((String?, String?) -> Void)?
  private let session = AVCaptureSession()
  private var layer: AVCaptureVideoPreviewLayer?
  private let camera = DispatchQueue(label: "app.paneferry.rn.camera")

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .black
    let cancel = UIButton(type: .system)
    cancel.setTitle(cancelTitle, for: .normal)
    cancel.backgroundColor = .systemBackground
    cancel.layer.cornerRadius = 12
    cancel.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(cancel)
    NSLayoutConstraint.activate([
      cancel.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      cancel.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16),
      cancel.widthAnchor.constraint(equalToConstant: 130),
      cancel.heightAnchor.constraint(equalToConstant: 46),
    ])
    cancel.addAction(UIAction { [weak self] _ in self?.finish(nil, "已取消扫码") }, for: .touchUpInside)
    AVCaptureDevice.requestAccess(for: .video) { granted in
      DispatchQueue.main.async { [weak self] in self?.configure(granted) }
    }
  }
  private func configure(_ allowed: Bool) {
    guard completion != nil else { return }
    guard allowed, let device = AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device), session.canAddInput(input)
    else {
      finish(nil, "相机不可用，可选择附近的 Mac，或从设置中开启相机。")
      return
    }
    session.addInput(input)
    let output = AVCaptureMetadataOutput()
    guard session.canAddOutput(output) else {
      finish(nil, "无法读取二维码")
      return
    }
    session.addOutput(output)
    output.setMetadataObjectsDelegate(self, queue: .main)
    output.metadataObjectTypes = [.qr]
    let preview = AVCaptureVideoPreviewLayer(session: session)
    preview.videoGravity = .resizeAspectFill
    view.layer.insertSublayer(preview, at: 0)
    layer = preview
    preview.frame = view.bounds
    camera.async { [session] in session.startRunning() }
  }
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    layer?.frame = view.bounds
  }
  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    if let value = (metadataObjects.first as? AVMetadataMachineReadableCodeObject)?.stringValue {
      finish(value, nil)
    }
  }
  private func finish(_ text: String?, _ error: String?) {
    guard let cb = completion else { return }
    completion = nil
    camera.async { [session] in if session.isRunning { session.stopRunning() } }
    dismiss(animated: true) { cb(text, error) }
  }
}
