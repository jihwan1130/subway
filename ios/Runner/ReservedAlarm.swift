import Flutter
import Foundation
import SwiftUI

#if canImport(AlarmKit)
import ActivityKit
import AlarmKit

@available(iOS 26.0, *)
struct AlightingMetadata: AlarmMetadata {}
#endif

/// lib/data/reserved_alarm.dart: iOS 26 이상에서 하차 알람을 시스템 알람으로 맡긴다.
/// 무음 모드에서도 사용자가 끌 때까지 울린다. 안 되면 false 를 돌려주고,
/// 그때는 Dart 쪽에서 일반 예약 알림으로 대신한다.
enum ReservedAlarm {
  /// 앱을 다시 켜도 같은 알람을 거둘 수 있게 번호를 고정한다.
  private static let ids: [String: UUID] = [
    "early": UUID(uuidString: "6D0C1A52-0B0E-4C36-9A55-0D0C4A4B0001")!,
    "arrival": UUID(uuidString: "6D0C1A52-0B0E-4C36-9A55-0D0C4A4B0002")!,
  ]

  static func register(with messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "dochak/alarmkit", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "schedule":
        guard let args = call.arguments as? [String: Any],
          let kind = args["kind"] as? String, let id = ids[kind],
          let millis = (args["at"] as? NSNumber)?.doubleValue,
          let title = args["title"] as? String,
          let sound = args["sound"] as? String
        else {
          result(false)
          return
        }
        let date = Date(timeIntervalSince1970: millis / 1000)
        Task { @MainActor in
          result(await schedule(id: id, at: date, title: title, sound: sound))
        }
      case "cancel":
        if let kind = call.arguments as? String, let id = ids[kind] {
          cancel(id: id)
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func schedule(id: UUID, at date: Date, title: String, sound: String) async -> Bool {
    #if canImport(AlarmKit)
    guard #available(iOS 26.0, *) else { return false }
    do {
      // 이미 정했으면 다시 묻지 않고 그 답을 돌려준다.
      guard try await AlarmManager.shared.requestAuthorization() == .authorized else {
        return false
      }
      let alert = AlarmPresentation.Alert(
        title: LocalizedStringResource(stringLiteral: title),
        stopButton: AlarmButton(text: "알람 끄기", textColor: .white, systemImageName: "stop.circle"),
        secondaryButton: nil,
        secondaryButtonBehavior: nil)
      let attributes = AlarmAttributes<AlightingMetadata>(
        presentation: AlarmPresentation(alert: alert),
        metadata: AlightingMetadata(),
        tintColor: .green)
      let configuration = AlarmManager.AlarmConfiguration<AlightingMetadata>(
        countdownDuration: nil,
        schedule: .fixed(date),
        attributes: attributes,
        stopIntent: nil,
        secondaryIntent: nil,
        sound: .named(sound))
      _ = try await AlarmManager.shared.schedule(id: id, configuration: configuration)
      return true
    } catch {
      NSLog("시스템 알람 예약 실패: \(error)")
      return false
    }
    #else
    return false
    #endif
  }

  private static func cancel(id: UUID) {
    #if canImport(AlarmKit)
    guard #available(iOS 26.0, *) else { return }
    // 울리는 중이면 멈추고, 아직이면 거둔다. 없는 알람이면 그냥 실패한다.
    try? AlarmManager.shared.stop(id: id)
    try? AlarmManager.shared.cancel(id: id)
    #endif
  }
}
