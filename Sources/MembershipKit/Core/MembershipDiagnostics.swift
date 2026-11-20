import Foundation
import OSLog

/// 保存少量跨启动诊断，供用户主动发送反馈；不收集 SDK Key、收据或完整 SDK 日志。
@MainActor
enum MembershipDiagnostics {
    static let apiURL = URL(string: "https://api.rc-backup.com/")!
    private static let storageKey = "MembershipKit.recentDiagnostics"
    private static let logger = Logger(subsystem: "MembershipKit", category: "Purchases")

    static var summary: String {
        (["endpoint=\(apiURL.host ?? "")"] + (UserDefaults.standard.stringArray(forKey: storageKey) ?? []))
            .joined(separator: "\n")
    }

    /// 阶段名由代码提供；错误只取域、码和最多三层底层错误，避免带出收据或 URL 参数。
    static func record(_ stage: String, _ result: String, error: Error? = nil) {
        let details = error.map(errorSummary) ?? ""
        let line = "\(Date().ISO8601Format()) \(stage) \(result) \(details)"
        var entries = UserDefaults.standard.stringArray(forKey: storageKey) ?? []
        entries.append(line)
        UserDefaults.standard.set(Array(entries.suffix(20)), forKey: storageKey)
        logger.info("\(line, privacy: .public)")
    }

    static func errorSummary(_ error: Error) -> String {
        var current: NSError? = error as NSError
        var parts: [String] = []
        for _ in 0..<3 {
            guard let value = current else { break }
            parts.append("\(value.domain.prefix(100)):\(value.code)")
            current = value.userInfo[NSUnderlyingErrorKey] as? NSError
        }
        return parts.joined(separator: " <- ")
    }
}
