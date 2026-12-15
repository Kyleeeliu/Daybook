import AuthenticationServices
import CryptoKit
import Foundation
#if os(macOS)
import AppKit
#else
import UIKit
#endif

struct GoogleAuthCanceled: Error {}

@MainActor
final class GoogleAuth: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func signIn() async throws -> AccountSession {
        let verifier = PKCE.verifier()
        let challenge = PKCE.challenge(for: verifier)
        let url = AccountClient.googleAuthorizeURL(challenge: challenge)
        let callback = try await open(url)
        return try await AccountClient.session(fromGoogleCallback: callback, verifier: verifier)
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        #if os(macOS)
        NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first ?? ASPresentationAnchor()
        #else
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        return scene?.windows.first { $0.isKeyWindow } ?? scene?.windows.first ?? ASPresentationAnchor()
        #endif
    }

    private func open(_ url: URL) async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            let gate = ResumeOnce()
            let session = ASWebAuthenticationSession(url: url, callbackURLScheme: "daybook") { callback, error in
                gate.run {
                    if let error {
                        let ns = error as NSError
                        if ns.domain == ASWebAuthenticationSessionError.errorDomain,
                           ns.code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                            continuation.resume(throwing: GoogleAuthCanceled())
                            return
                        }
                        continuation.resume(throwing: error)
                        return
                    }
                    guard let callback else {
                        continuation.resume(throwing: AccountError(message: "Google sign-in didn't finish."))
                        return
                    }
                    continuation.resume(returning: callback)
                }
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            if !session.start() {
                gate.run {
                    continuation.resume(throwing: AccountError(message: "Couldn't open Google sign-in."))
                }
            }
        }
    }
}

private enum PKCE {
    static func verifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return Data(bytes).base64URLEncoded()
    }

    static func challenge(for verifier: String) -> String {
        Data(SHA256.hash(data: Data(verifier.utf8))).base64URLEncoded()
    }
}

private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func run(_ body: () -> Void) {
        lock.lock()
        defer { lock.unlock() }
        guard !done else { return }
        done = true
        body()
    }
}

private extension Data {
    func base64URLEncoded() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}
