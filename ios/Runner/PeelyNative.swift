import Flutter
import UIKit
import Vision

/// Native side of the "peely/whatsapp" and "peely/cutout" channels on iOS.
/// NOTE: written without a Mac; it has not been compiled or run yet.
enum PeelyNative {
  static func register(with registrar: FlutterPluginRegistrar) {
    let whatsApp = FlutterMethodChannel(
      name: "peely/whatsapp", binaryMessenger: registrar.messenger())
    whatsApp.setMethodCallHandler { call, result in
      switch call.method {
      case "addPack":
        guard let args = call.arguments as? [String: Any],
          let id = args["id"] as? String
        else {
          result(FlutterError(code: "bad_args", message: nil, details: nil))
          return
        }
        WhatsAppExport.send(packId: id, result: result)
      case "addedPacks":
        // WhatsApp on iOS offers no way to ask which packs it has.
        result([String]())
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let cutout = FlutterMethodChannel(
      name: "peely/cutout", binaryMessenger: registrar.messenger())
    cutout.setMethodCallHandler { call, result in
      guard call.method == "cutOut",
        let data = (call.arguments as? FlutterStandardTypedData)?.data
      else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let output = Cutout.subject(from: data)
        DispatchQueue.main.async {
          switch output {
          case .success(let png): result(FlutterStandardTypedData(bytes: png))
          case .failure(let problem):
            result(FlutterError(code: problem.rawValue, message: nil, details: nil))
          }
        }
      }
    }
  }
}

/// WhatsApp's iOS sticker import: the pack goes on the pasteboard as JSON
/// (stickers as base64 WebP), then WhatsApp is opened to read it.
enum WhatsAppExport {
  static let pasteboardType = "net.whatsapp.third-party.sticker-pack"
  static let publisher = "Peely"

  static func send(packId: String, result: @escaping FlutterResult) {
    guard let url = URL(string: "whatsapp://stickerPack"),
      UIApplication.shared.canOpenURL(url)
    else {
      result(FlutterError(code: "not_installed", message: nil, details: nil))
      return
    }
    guard let json = packJSON(packId: packId) else {
      result(FlutterError(code: "rejected", message: "Pack files are missing.", details: nil))
      return
    }
    UIPasteboard.general.setItems(
      [[pasteboardType: json]],
      options: [
        .localOnly: true,
        .expirationDate: Date(timeIntervalSinceNow: 60),
      ])
    UIApplication.shared.open(url) { opened in
      // WhatsApp gives no answer back on iOS; opening it is the best signal.
      opened
        ? result("added")
        : result(FlutterError(code: "other", message: nil, details: nil))
    }
  }

  /// Same folder path_provider's getApplicationSupportDirectory uses.
  static var stickersRoot: URL? {
    FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
      .first?.appendingPathComponent("stickers")
  }

  static func packJSON(packId: String) -> Data? {
    guard let root = stickersRoot,
      let index = try? Data(contentsOf: root.appendingPathComponent("packs.json")),
      let parsed = try? JSONSerialization.jsonObject(with: index) as? [String: Any],
      let packs = parsed["packs"] as? [[String: Any]],
      let pack = packs.first(where: { $0["id"] as? String == packId }),
      let name = pack["name"] as? String,
      let stickers = pack["stickers"] as? [[String: Any]]
    else { return nil }

    let dir = root.appendingPathComponent(packId)
    guard let tray = try? Data(contentsOf: dir.appendingPathComponent("tray.png")) else {
      return nil
    }
    var items: [[String: Any]] = []
    for sticker in stickers {
      guard let id = sticker["id"] as? String,
        let webp = try? Data(contentsOf: dir.appendingPathComponent("\(id).webp"))
      else { return nil }
      items.append([
        "image_data": webp.base64EncodedString(),
        "emojis": sticker["emojis"] as? [String] ?? ["🙂"],
      ])
    }
    let body: [String: Any] = [
      "identifier": packId,
      "name": name,
      "publisher": publisher,
      "tray_image": tray.base64EncodedString(),
      "animated_sticker_pack": (pack["kind"] as? String) == "animated",
      "stickers": items,
    ]
    return try? JSONSerialization.data(withJSONObject: body)
  }
}

/// Apple's on-device subject lift (the same one Photos uses), iOS 17+.
enum Cutout {
  enum Problem: String, Error { case unsupported, noSubject }

  static func subject(from data: Data) -> Result<Data, Problem> {
    guard #available(iOS 17.0, *) else { return .failure(.unsupported) }
    guard let image = UIImage(data: data), let cgImage = image.cgImage else {
      return .failure(.noSubject)
    }
    let request = VNGenerateForegroundInstanceMaskRequest()
    let handler = VNImageRequestHandler(cgImage: cgImage)
    do {
      try handler.perform([request])
      guard let observation = request.results?.first else { return .failure(.noSubject) }
      let buffer = try observation.generateMaskedMediaFromAllInstances(
        observation.allInstances, from: handler, croppedToInstancesExtent: false)
      let ciImage = CIImage(cvPixelBuffer: buffer)
      let context = CIContext()
      guard let out = context.createCGImage(ciImage, from: ciImage.extent),
        let png = UIImage(cgImage: out).pngData()
      else { return .failure(.noSubject) }
      return .success(png)
    } catch {
      return .failure(.noSubject)
    }
  }
}
