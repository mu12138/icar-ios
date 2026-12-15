import Foundation
import Security

/// 登录态放 Keychain，比 UserDefaults 安全
enum Store {
    private static let service = "cn.icar.native"

    /// 共享 Keychain 组：App 与小组件要读同一份登录态（付费账号才有权限；
    /// 免费签名没有这个 entitlement → 自动退回各自默认组，App 照常工作）。
    /// 组名 = 当前签名 team 前缀 + 主 App 的 bundle id（官方 CarCore 也是这个做法）。
    private static var group: String? {
        guard let task = SecTaskCreateFromSelf(nil),
              let appId = SecTaskCopyValueForEntitlement(task, "application-identifier" as CFString, nil) as? String,
              let prefix = appId.split(separator: ".").first, !prefix.isEmpty else { return nil }
        return "\(prefix).cn.icar.native"
    }

    private static func query(_ key: String, _ grp: String?) -> [String: Any] {
        var q: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
        ]
        if let grp = grp { q[kSecAttrAccessGroup as String] = grp }
        return q
    }

    static func set(_ value: String, for key: String) {
        guard let data = value.data(using: .utf8) else { return }
        func put(_ grp: String?) -> OSStatus {
            let q = query(key, grp)
            SecItemDelete(q as CFDictionary)
            var add = q
            add[kSecValueData as String] = data
            add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
            return SecItemAdd(add as CFDictionary, nil)
        }
        let st = put(group)
        // 共享组不可用（免费签名）：退回默认组
        if st != errSecSuccess, group != nil { _ = put(nil) }
    }

    static func get(_ key: String) -> String? {
        func read(_ grp: String?) -> String? {
            var out: AnyObject?
            let extra: [String: Any] = [
                kSecReturnData as String: true,
                kSecMatchLimit as String: kSecMatchLimitOne,
            ]
            let q = query(key, grp).merging(extra) { _, new in new }
            guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
                  let data = out as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        }
        if let v = read(group) { return v }
        if group != nil { return read(nil) }
        return nil
    }

    static func del(_ key: String) {
        SecItemDelete(query(key, group) as CFDictionary)
        if group != nil { SecItemDelete(query(key, nil) as CFDictionary) }
    }
}
