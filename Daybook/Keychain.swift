import Foundation
import Security

enum Keychain {
    private static let service = Bundle.main.bundleIdentifier ?? "daybook"
    private static let tokenAccount = "canvas-token"
    private static let sessionAccount = "account-session"

    static func loadToken() -> String? {
        read(account: tokenAccount)
    }

    /// Stores the token in the Keychain. A self-installed Mac build often has no signing team,
    /// and macOS then refuses the Keychain, so the token is kept in a private file instead.
    static func saveToken(_ token: String) {
        write(account: tokenAccount, value: token)
    }

    static func deleteToken() {
        delete(account: tokenAccount)
    }

    static func loadSession() -> String? {
        read(account: sessionAccount)
    }

    static func saveSession(_ value: String) {
        write(account: sessionAccount, value: value)
    }

    static func deleteSession() {
        delete(account: sessionAccount)
    }

    private static func read(account: String) -> String? {
        if let value = readKeychain(account: account) { return value }
        return readFile(account: account)
    }

    private static func write(account: String, value: String) {
        if writeKeychain(account: account, value: value) {
            try? FileManager.default.removeItem(at: fileURL(account: account))
            return
        }
        writeFile(account: account, value: value)
    }

    private static func delete(account: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        try? FileManager.default.removeItem(at: fileURL(account: account))
    }

    private static func readKeychain(account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess,
              let data = item as? Data,
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty
        else { return nil }
        return value
    }

    private static func writeKeychain(account: String, value: String) -> Bool {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var add = query
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(add as CFDictionary, nil) == errSecSuccess
    }

    private static func fileURL(account: String) -> URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Daybook", isDirectory: true)
        return folder.appendingPathComponent(account, isDirectory: false)
    }

    private static func readFile(account: String) -> String? {
        guard let data = try? Data(contentsOf: fileURL(account: account)),
              let value = String(data: data, encoding: .utf8),
              !value.isEmpty
        else { return nil }
        return value
    }

    private static func writeFile(account: String, value: String) {
        let url = fileURL(account: account)
        do {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(value.utf8).write(to: url, options: .atomic)
            try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        } catch {
            // The app can still be used this session. The next launch will ask again.
        }
    }
}
