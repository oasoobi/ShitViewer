import Foundation
import SwiftUI
import UIKit
import AuthenticationServices
import CryptoKit
import Security

// MARK: - Keychain ヘルパー（OAuth トークン・クライアント ID の安全な端末保存）

private enum DriveKeychain {
    private static let service = "\(AppConfig.storageKeyPrefix).GoogleDriveOAuth"

    static func save(_ value: String, for key: String) {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
        var attrs = query
        attrs[kSecValueData as String] = data
        attrs[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(attrs as CFDictionary, nil)
    }

    static func load(for key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func delete(for key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}

// MARK: - ASWebAuthenticationSession 用アンカー提供

private final class DriveWebAuthContextProvider: NSObject, ASWebAuthenticationPresentationContextProviding {
    static let shared = DriveWebAuthContextProvider()

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        for scene in scenes where scene.activationState == .foregroundActive {
            if let key = scene.windows.first(where: \.isKeyWindow) {
                return key
            }
            if let first = scene.windows.first {
                return first
            }
        }
        return scenes.flatMap(\.windows).first ?? ASPresentationAnchor()
    }
}

// MARK: - Google ドライブ同期（OAuth 2.0 PKCE / 依存ゼロ / クライアントシークレット不要）

@MainActor
final class GoogleDriveSyncManager: ObservableObject {
    static let shared = GoogleDriveSyncManager()

    private enum Keys {
        static let clientID = "clientID"
        static let accessToken = "accessToken"
        static let refreshToken = "refreshToken"
        static let expiresAt = "expiresAt"
        static let userEmail = "userEmail"
        static let lastSync = "\(AppConfig.storageKeyPrefix).driveLastSync"
        static let remoteFileID = "\(AppConfig.storageKeyPrefix).driveRemoteFileID"
        static let folderID = "\(AppConfig.storageKeyPrefix).driveFolderID"
        static let autoSyncEnabled = "\(AppConfig.storageKeyPrefix).driveAutoSyncEnabled"
        static let lastKnownRemoteModified = "\(AppConfig.storageKeyPrefix).driveLastKnownRemoteModified"
        static let lastKnownRemoteMD5 = "\(AppConfig.storageKeyPrefix).driveLastKnownRemoteMD5"
        static let hasLocalUnsyncedChanges = "\(AppConfig.storageKeyPrefix).driveHasLocalUnsyncedChanges"
    }

    private struct RemoteFileMeta {
        let id: String
        let modifiedTime: Date?
        let sizeBytes: Int64?
        let md5Checksum: String?
    }

    private let folderName = "StudyViewer"
    private let backupFileName = "StudyViewer-Latest.zip"
    private let scope = "https://www.googleapis.com/auth/drive.file"
    private let autoUploadDebounceSeconds: UInt64 = 4_000_000_000
    private let autoPullIntervalSeconds: UInt64 = 30_000_000_000

    @Published var clientID: String = "" {
        didSet {
            let trimmed = clientID.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                DriveKeychain.delete(for: Keys.clientID)
            } else {
                DriveKeychain.save(trimmed, for: Keys.clientID)
            }
        }
    }

    @Published var autoSyncEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(autoSyncEnabled, forKey: Keys.autoSyncEnabled)
            if !autoSyncEnabled {
                autoUploadTask?.cancel()
                autoUploadTask = nil
            }
        }
    }

    @Published private(set) var isSignedIn: Bool = false
    @Published private(set) var userEmail: String? = nil
    @Published private(set) var isWorking: Bool = false
    @Published private(set) var lastSyncDate: Date? = nil
    @Published private(set) var lastRemoteModified: Date? = nil
    @Published private(set) var lastRemoteSizeBytes: Int64? = nil
    @Published private(set) var hasLocalUnsyncedChanges: Bool = false
    @Published private(set) var hasConflict: Bool = false
    @Published private(set) var autoSyncStatus: String? = nil
    @Published var statusMessage: String? = nil
    @Published var errorMessage: String? = nil

    /// 他端末の更新を自動反映したときに UI へ通知するコールバック。
    var onRemoteBackupRestored: ((BackupSummary) -> Void)? = nil
    /// 競合や自動同期イベントの軽量トースト通知。
    var onAutoSyncNotice: ((String) -> Void)? = nil

    private var authSession: ASWebAuthenticationSession?
    private var autoUploadTask: Task<Void, Never>? = nil
    private var autoPullLoopTask: Task<Void, Never>? = nil
    private var localChangeGeneration: Int = 0
    private var pendingFollowUpUpload: Bool = false
    private var lastKnownRemoteModified: Date? = nil
    private var lastKnownRemoteMD5: String? = nil
    private var lastConflictNotifiedMarker: String? = nil

    private init() {
        clientID = DriveKeychain.load(for: Keys.clientID) ?? ""
        userEmail = DriveKeychain.load(for: Keys.userEmail)
        let hasToken = (DriveKeychain.load(for: Keys.refreshToken) != nil) || (DriveKeychain.load(for: Keys.accessToken) != nil)
        isSignedIn = hasToken
        if UserDefaults.standard.object(forKey: Keys.autoSyncEnabled) != nil {
            autoSyncEnabled = UserDefaults.standard.bool(forKey: Keys.autoSyncEnabled)
        } else {
            autoSyncEnabled = true
        }
        hasLocalUnsyncedChanges = UserDefaults.standard.bool(forKey: Keys.hasLocalUnsyncedChanges)
        let ts = UserDefaults.standard.double(forKey: Keys.lastSync)
        if ts > 0 {
            lastSyncDate = Date(timeIntervalSince1970: ts)
        }
        let remoteTS = UserDefaults.standard.double(forKey: Keys.lastKnownRemoteModified)
        if remoteTS > 0 {
            lastKnownRemoteModified = Date(timeIntervalSince1970: remoteTS)
            lastRemoteModified = lastKnownRemoteModified
        }
        lastKnownRemoteMD5 = UserDefaults.standard.string(forKey: Keys.lastKnownRemoteMD5)
    }

    var trimmedClientID: String {
        clientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Google iOS OAuth クライアントID から逆順カスタムスキームを生成
    var redirectScheme: String? {
        let id = trimmedClientID
        let suffix = ".apps.googleusercontent.com"
        guard !id.isEmpty, id.hasSuffix(suffix) else { return nil }
        let prefix = String(id.dropLast(suffix.count))
        guard !prefix.isEmpty else { return nil }
        return "com.googleusercontent.apps.\(prefix)"
    }

    var redirectURI: String? {
        guard let scheme = redirectScheme else { return nil }
        return "\(scheme):/oauth2redirect"
    }

    var isClientIDValid: Bool {
        redirectScheme != nil
    }

    // MARK: OAuth 2.0 + PKCE サインイン

    func signIn() async {
        errorMessage = nil
        statusMessage = nil

        guard let scheme = redirectScheme, let redirect = redirectURI else {
            errorMessage = "有効な Google iOS OAuth クライアント ID（...apps.googleusercontent.com）を入力してください。"
            return
        }

        let verifier = Self.generateCodeVerifier()
        let challenge = Self.codeChallengeS256(for: verifier)
        let state = UUID().uuidString

        var comps = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")!
        comps.queryItems = [
            URLQueryItem(name: "client_id", value: trimmedClientID),
            URLQueryItem(name: "redirect_uri", value: redirect),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "scope", value: scope),
            URLQueryItem(name: "code_challenge", value: challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "access_type", value: "offline"),
            URLQueryItem(name: "prompt", value: "consent")
        ]
        guard let authURL = comps.url else {
            errorMessage = "認証 URL を生成できませんでした。"
            return
        }

        isWorking = true
        defer { isWorking = false }

        do {
            let callbackURL: URL = try await withCheckedThrowingContinuation { continuation in
                let session = ASWebAuthenticationSession(
                    url: authURL,
                    callbackURLScheme: scheme
                ) { url, error in
                    if let error = error {
                        continuation.resume(throwing: error)
                    } else if let url = url {
                        continuation.resume(returning: url)
                    } else {
                        continuation.resume(throwing: DriveSyncError.cancelled)
                    }
                }
                session.presentationContextProvider = DriveWebAuthContextProvider.shared
                session.prefersEphemeralWebBrowserSession = false
                self.authSession = session
                if !session.start() {
                    continuation.resume(throwing: DriveSyncError.failedToStartAuth)
                }
            }
            self.authSession = nil

            let items = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)?.queryItems ?? []
            if let err = items.first(where: { $0.name == "error" })?.value {
                throw DriveSyncError.oauthError(err)
            }
            let returnedState = items.first(where: { $0.name == "state" })?.value
            guard returnedState == state else {
                throw DriveSyncError.invalidState
            }
            guard let code = items.first(where: { $0.name == "code" })?.value, !code.isEmpty else {
                throw DriveSyncError.missingAuthCode
            }

            try await exchangeCodeForTokens(code: code, redirectURI: redirect, codeVerifier: verifier)
            isSignedIn = true
            await fetchUserEmail()
            await checkRemoteStatus()
            statusMessage = "Google ドライブに接続しました！"
        } catch {
            self.authSession = nil
            let ns = error as NSError
            if ns.domain == ASWebAuthenticationSessionErrorDomain && ns.code == ASWebAuthenticationSessionError.canceledLogin.rawValue {
                return
            }
            errorMessage = error.localizedDescription
        }
    }

    func signOut() {
        DriveKeychain.delete(for: Keys.accessToken)
        DriveKeychain.delete(for: Keys.refreshToken)
        DriveKeychain.delete(for: Keys.expiresAt)
        DriveKeychain.delete(for: Keys.userEmail)
        UserDefaults.standard.removeObject(forKey: Keys.remoteFileID)
        UserDefaults.standard.removeObject(forKey: Keys.folderID)
        UserDefaults.standard.removeObject(forKey: Keys.lastKnownRemoteModified)
        UserDefaults.standard.removeObject(forKey: Keys.lastKnownRemoteMD5)
        UserDefaults.standard.removeObject(forKey: Keys.hasLocalUnsyncedChanges)
        autoUploadTask?.cancel()
        autoUploadTask = nil
        stopAutoSyncLoop()
        isSignedIn = false
        userEmail = nil
        lastRemoteModified = nil
        lastRemoteSizeBytes = nil
        lastKnownRemoteModified = nil
        lastKnownRemoteMD5 = nil
        hasLocalUnsyncedChanges = false
        hasConflict = false
        autoSyncStatus = nil
        lastConflictNotifiedMarker = nil
        statusMessage = "ログアウトしました（Drive 上のファイルは削除されていません）。"
        errorMessage = nil
    }

    // MARK: 自動同期（保存時アップロード ＆ 他端末更新の自動取り込み）

    func notifyLocalDataChanged(store: NoteStore) {
        guard isSignedIn else { return }
        localChangeGeneration &+= 1
        setUnsyncedChanges(true)
        guard autoSyncEnabled else { return }

        autoUploadTask?.cancel()
        autoUploadTask = Task { [weak self, weak store] in
            do {
                try await Task.sleep(nanoseconds: self?.autoUploadDebounceSeconds ?? 4_000_000_000)
            } catch {
                return
            }
            guard let self = self, let store = store, !Task.isCancelled else { return }
            await self.performAutoUpload(from: store)
        }
    }

    func flushAutoUploadIfNeeded(from store: NoteStore) {
        guard isSignedIn, autoSyncEnabled, hasLocalUnsyncedChanges else { return }
        autoUploadTask?.cancel()
        autoUploadTask = nil

        var bgTaskID: UIBackgroundTaskIdentifier = .invalid
        bgTaskID = UIApplication.shared.beginBackgroundTask(withName: "StudyViewerDriveAutoSync") {
            if bgTaskID != .invalid {
                UIApplication.shared.endBackgroundTask(bgTaskID)
                bgTaskID = .invalid
            }
        }
        Task { [weak self, weak store] in
            defer {
                if bgTaskID != .invalid {
                    UIApplication.shared.endBackgroundTask(bgTaskID)
                }
            }
            guard let self = self, let store = store else { return }
            await self.performAutoUpload(from: store)
        }
    }

    func startAutoSyncLoop(store: NoteStore) {
        autoPullLoopTask?.cancel()
        autoPullLoopTask = Task { [weak self, weak store] in
            guard let self = self, let store = store else { return }
            // 起動・復帰直後に 1 回チェック
            if self.isSignedIn && self.autoSyncEnabled {
                await self.syncFromRemoteIfNewer(into: store)
                if self.hasLocalUnsyncedChanges && !self.hasConflict {
                    await self.performAutoUpload(from: store)
                }
            }
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: self.autoPullIntervalSeconds)
                } catch {
                    return
                }
                guard !Task.isCancelled else { return }
                guard self.isSignedIn && self.autoSyncEnabled else { continue }
                await self.syncFromRemoteIfNewer(into: store)
            }
        }
    }

    func stopAutoSyncLoop() {
        autoPullLoopTask?.cancel()
        autoPullLoopTask = nil
    }

    func markDidRestoreFromRemote() {
        setUnsyncedChanges(false)
        hasConflict = false
        lastConflictNotifiedMarker = nil
        if let mod = lastRemoteModified {
            persistKnownRemote(modified: mod, md5: lastKnownRemoteMD5)
        }
        let now = Date()
        lastSyncDate = now
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Keys.lastSync)
    }

    private func setUnsyncedChanges(_ value: Bool) {
        hasLocalUnsyncedChanges = value
        UserDefaults.standard.set(value, forKey: Keys.hasLocalUnsyncedChanges)
    }

    private func persistKnownRemote(modified: Date?, md5: String?) {
        if let modified = modified {
            lastKnownRemoteModified = modified
            lastRemoteModified = modified
            UserDefaults.standard.set(modified.timeIntervalSince1970, forKey: Keys.lastKnownRemoteModified)
        }
        if let md5 = md5, !md5.isEmpty {
            lastKnownRemoteMD5 = md5
            UserDefaults.standard.set(md5, forKey: Keys.lastKnownRemoteMD5)
        }
    }

    private func remoteDiffersFromKnown(_ meta: RemoteFileMeta) -> Bool {
        if let remoteMD5 = meta.md5Checksum, !remoteMD5.isEmpty,
           let knownMD5 = lastKnownRemoteMD5, !knownMD5.isEmpty {
            return remoteMD5 != knownMD5
        }
        if let remoteMod = meta.modifiedTime {
            guard let knownMod = lastKnownRemoteModified else { return true }
            return abs(remoteMod.timeIntervalSince(knownMod)) > 1.5
        }
        return false
    }

    private func remoteConflictMarker(_ meta: RemoteFileMeta) -> String {
        if let md5 = meta.md5Checksum, !md5.isEmpty { return md5 }
        if let mod = meta.modifiedTime { return String(Int(mod.timeIntervalSince1970)) }
        return meta.id
    }

    private func performAutoUpload(from store: NoteStore) async {
        guard isSignedIn, autoSyncEnabled else { return }
        if isWorking {
            pendingFollowUpUpload = true
            return
        }

        let startGen = localChangeGeneration
        let isLocalEmpty = store.notes.isEmpty && store.folders.isEmpty
        isWorking = true
        autoSyncStatus = "Drive へ自動同期中…"
        defer {
            isWorking = false
            if pendingFollowUpUpload && isSignedIn && autoSyncEnabled && !hasConflict {
                pendingFollowUpUpload = false
                notifyLocalDataChanged(store: store)
            } else {
                pendingFollowUpUpload = false
            }
        }

        do {
            let token = try await validAccessToken()
            let folderID = try await ensureFolderID(token: token)
            let remoteMeta = try await fetchBackupFileMeta(in: folderID, token: token)

            if isLocalEmpty, remoteMeta != nil {
                // 空の端末で Drive 上のデータを上書きしない
                setUnsyncedChanges(false)
                autoSyncStatus = nil
                return
            }
            if let meta = remoteMeta, remoteDiffersFromKnown(meta) {
                hasConflict = true
                let marker = remoteConflictMarker(meta)
                autoSyncStatus = "他端末で更新があります（自動上書きを保留中）"
                if lastConflictNotifiedMarker != marker {
                    lastConflictNotifiedMarker = marker
                    onAutoSyncNotice?("他端末の更新を検出しました（設定→Google ドライブ同期から確認）")
                }
                return
            }

            let built = try store.createBackupArchiveData()
            let uploaded = try await uploadArchiveData(
                built.data,
                existingFileID: remoteMeta?.id,
                folderID: folderID,
                token: token
            )
            persistKnownRemote(modified: uploaded.modifiedTime, md5: uploaded.md5Checksum)
            lastRemoteSizeBytes = uploaded.sizeBytes ?? Int64(built.data.count)
            let now = Date()
            lastSyncDate = now
            store.lastBackupDate = now
            UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Keys.lastSync)
            hasConflict = false
            lastConflictNotifiedMarker = nil
            autoSyncStatus = "自動同期済み"
            if localChangeGeneration == startGen {
                setUnsyncedChanges(false)
            } else {
                pendingFollowUpUpload = true
            }
        } catch {
            // オフライン等の自動同期エラーは作業の邪魔にならないよう静かに保留する
            autoSyncStatus = "自動同期を保留中（次回保存または復帰時に再試行）"
        }
    }

    func syncFromRemoteIfNewer(into store: NoteStore) async {
        guard isSignedIn, autoSyncEnabled, !isWorking else { return }
        let startGen = localChangeGeneration
        let isLocalEmpty = store.notes.isEmpty && store.folders.isEmpty

        do {
            let token = try await validAccessToken()
            guard let folderID = try await findFolderID(token: token),
                  let meta = try await fetchBackupFileMeta(in: folderID, token: token) else {
                return
            }
            guard remoteDiffersFromKnown(meta) else {
                if hasConflict {
                    hasConflict = false
                    lastConflictNotifiedMarker = nil
                }
                return
            }

            let isFirstRemoteBaseline = (lastKnownRemoteModified == nil && (lastKnownRemoteMD5 ?? "").isEmpty)
            // 初回接続時にこの端末にもデータがある場合、または未同期のローカル変更がある場合は自動上書きしない
            if !isLocalEmpty && (hasLocalUnsyncedChanges || isFirstRemoteBaseline) {
                hasConflict = true
                let marker = remoteConflictMarker(meta)
                autoSyncStatus = isFirstRemoteBaseline
                    ? "Drive に既存バックアップがあります（設定から復元または同期で基準を確定）"
                    : "他端末の更新があります（設定から確認してください）"
                if lastConflictNotifiedMarker != marker {
                    lastConflictNotifiedMarker = marker
                    onAutoSyncNotice?(isFirstRemoteBaseline
                        ? "Drive に既存バックアップがあります（設定→Drive同期から確認）"
                        : "他端末の更新を検出しました（設定→Google ドライブ同期から確認）")
                }
                return
            }

            isWorking = true
            autoSyncStatus = "他端末の更新を取り込み中…"
            defer { isWorking = false }

            let tempURL = try await downloadFileData(fileID: meta.id, token: token)
            defer { try? FileManager.default.removeItem(at: tempURL) }

            // ダウンロード中にローカルで編集が走ったら上書きを中止する
            guard localChangeGeneration == startGen && (!hasLocalUnsyncedChanges || isLocalEmpty) else {
                hasConflict = true
                autoSyncStatus = "他端末の更新がありますが、編集中だったため取り込みを保留しました"
                return
            }

            let summary = try store.restoreBackupArchive(at: tempURL)
            persistKnownRemote(modified: meta.modifiedTime, md5: meta.md5Checksum)
            lastRemoteSizeBytes = meta.sizeBytes
            setUnsyncedChanges(false)
            hasConflict = false
            lastConflictNotifiedMarker = nil
            let now = Date()
            lastSyncDate = now
            store.lastBackupDate = now
            UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Keys.lastSync)
            autoSyncStatus = "他端末の更新を自動反映しました"
            onRemoteBackupRestored?(summary)
        } catch {
            // バックグラウンド確認・取得の失敗はサイレントに次回再試行
        }
    }

    // MARK: アップロード / 復元 / 確認

    func uploadBackup(from store: NoteStore) async {
        guard isSignedIn else {
            errorMessage = "先に Google ドライブへ接続してください。"
            return
        }
        autoUploadTask?.cancel()
        autoUploadTask = nil
        let startGen = localChangeGeneration
        isWorking = true
        errorMessage = nil
        statusMessage = nil
        defer { isWorking = false }

        do {
            let token = try await validAccessToken()
            let built = try store.createBackupArchiveData()
            let folderID = try await ensureFolderID(token: token)
            let existingMeta = try await fetchBackupFileMeta(in: folderID, token: token)
            let uploaded = try await uploadArchiveData(
                built.data,
                existingFileID: existingMeta?.id,
                folderID: folderID,
                token: token
            )
            persistKnownRemote(modified: uploaded.modifiedTime, md5: uploaded.md5Checksum)
            lastRemoteSizeBytes = uploaded.sizeBytes ?? Int64(built.data.count)

            let now = Date()
            lastSyncDate = now
            store.lastBackupDate = now
            UserDefaults.standard.set(now.timeIntervalSince1970, forKey: Keys.lastSync)
            hasConflict = false
            lastConflictNotifiedMarker = nil
            autoSyncStatus = "自動同期済み"
            if localChangeGeneration == startGen {
                setUnsyncedChanges(false)
            }
            statusMessage = "Google ドライブへ同期しました！（\(ByteCountFormatter.string(fromByteCount: Int64(built.data.count), countStyle: .file))）"
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func downloadLatestBackup(inspectWith store: NoteStore) async -> (url: URL, summary: BackupSummary)? {
        guard isSignedIn else {
            errorMessage = "先に Google ドライブへ接続してください。"
            return nil
        }
        isWorking = true
        errorMessage = nil
        statusMessage = nil
        defer { isWorking = false }

        do {
            let token = try await validAccessToken()
            let folderID = try await ensureFolderID(token: token)
            guard let meta = try await fetchBackupFileMeta(in: folderID, token: token) else {
                throw DriveSyncError.noBackupFound
            }
            let tempURL = try await downloadFileData(fileID: meta.id, token: token)
            let summary = try store.inspectBackupArchive(at: tempURL)
            persistKnownRemote(modified: meta.modifiedTime, md5: meta.md5Checksum)
            lastRemoteSizeBytes = meta.sizeBytes
            return (tempURL, summary)
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }

    func checkRemoteStatus() async {
        guard isSignedIn else { return }
        do {
            let token = try await validAccessToken()
            guard let folderID = try await findFolderID(token: token),
                  let meta = try await fetchBackupFileMeta(in: folderID, token: token) else {
                lastRemoteModified = nil
                lastRemoteSizeBytes = nil
                return
            }
            lastRemoteModified = meta.modifiedTime
            lastRemoteSizeBytes = meta.sizeBytes
            if let md5 = meta.md5Checksum, !md5.isEmpty, lastKnownRemoteMD5 == nil {
                // 初回のみ既存基準を取り込む（直後に手動判断できるように）
            } else if remoteDiffersFromKnown(meta), hasLocalUnsyncedChanges {
                hasConflict = true
            }
        } catch {
            // バックグラウンド確認の失敗は UI に邪魔なエラーを出さない
        }
    }

    private func uploadArchiveData(
        _ archiveData: Data,
        existingFileID: String?,
        folderID: String,
        token: String
    ) async throws -> RemoteFileMeta {
        let meta: [String: Any]
        let url: URL
        let method: String
        if let fid = existingFileID {
            meta = ["name": backupFileName]
            url = URL(string: "https://www.googleapis.com/upload/drive/v3/files/\(fid)?uploadType=multipart&fields=id,modifiedTime,size,md5Checksum")!
            method = "PATCH"
        } else {
            meta = [
                "name": backupFileName,
                "parents": [folderID],
                "mimeType": "application/zip"
            ]
            url = URL(string: "https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart&fields=id,modifiedTime,size,md5Checksum")!
            method = "POST"
        }

        let boundary = "StudyViewerBoundary-\(UUID().uuidString)"
        var body = Data()
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/json; charset=UTF-8\r\n\r\n".data(using: .utf8)!)
        body.append(try JSONSerialization.data(withJSONObject: meta))
        body.append("\r\n--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Type: application/zip\r\n\r\n".data(using: .utf8)!)
        body.append(archiveData)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/related; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)

        var fileID = existingFileID ?? ""
        var modDate: Date? = Date()
        var sizeBytes: Int64? = Int64(archiveData.count)
        var md5: String? = nil
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let fid = obj["id"] as? String {
                fileID = fid
                UserDefaults.standard.set(fid, forKey: Keys.remoteFileID)
            }
            if let modStr = obj["modifiedTime"] as? String {
                modDate = Self.parseISO8601(modStr)
            }
            if let sizeStr = obj["size"] as? String, let sz = Int64(sizeStr) {
                sizeBytes = sz
            }
            if let checksum = obj["md5Checksum"] as? String, !checksum.isEmpty {
                md5 = checksum
            }
        }
        return RemoteFileMeta(id: fileID, modifiedTime: modDate, sizeBytes: sizeBytes, md5Checksum: md5)
    }

    private func downloadFileData(fileID: String, token: String) async throws -> URL {
        let url = URL(string: "https://www.googleapis.com/drive/v3/files/\(fileID)?alt=media")!
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("drive-restore-\(UUID().uuidString).zip")
        try data.write(to: tempURL, options: .atomic)
        return tempURL
    }

    // MARK: 内部 API

    private func exchangeCodeForTokens(code: String, redirectURI: String, codeVerifier: String) async throws {
        let params: [String: String] = [
            "client_id": trimmedClientID,
            "code": code,
            "code_verifier": codeVerifier,
            "grant_type": "authorization_code",
            "redirect_uri": redirectURI
        ]
        try await requestToken(params: params)
    }

    private func refreshAccessToken() async throws -> String {
        guard let refresh = DriveKeychain.load(for: Keys.refreshToken), !refresh.isEmpty else {
            throw DriveSyncError.sessionExpired
        }
        let params: [String: String] = [
            "client_id": trimmedClientID,
            "refresh_token": refresh,
            "grant_type": "refresh_token"
        ]
        return try await requestToken(params: params)
    }

    @discardableResult
    private func requestToken(params: [String: String]) async throws -> String {
        let url = URL(string: "https://oauth2.googleapis.com/token")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        var comps = URLComponents()
        comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)

        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)

        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let accessToken = obj["access_token"] as? String else {
            throw DriveSyncError.invalidTokenResponse
        }
        DriveKeychain.save(accessToken, for: Keys.accessToken)
        if let refresh = obj["refresh_token"] as? String, !refresh.isEmpty {
            DriveKeychain.save(refresh, for: Keys.refreshToken)
        }
        let expiresIn = (obj["expires_in"] as? Double) ?? 3600
        let exp = Date().addingTimeInterval(max(expiresIn - 60, 60)).timeIntervalSince1970
        DriveKeychain.save(String(exp), for: Keys.expiresAt)
        return accessToken
    }

    private func validAccessToken() async throws -> String {
        if let token = DriveKeychain.load(for: Keys.accessToken),
           let expStr = DriveKeychain.load(for: Keys.expiresAt),
           let exp = Double(expStr),
           Date().timeIntervalSince1970 < exp {
            return token
        }
        return try await refreshAccessToken()
    }

    private func fetchUserEmail() async {
        guard let token = try? await validAccessToken(),
              let url = URL(string: "https://www.googleapis.com/drive/v3/about?fields=user(emailAddress)") else { return }
        var req = URLRequest(url: url)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let (data, resp) = try? await URLSession.shared.data(for: req),
           (resp as? HTTPURLResponse)?.statusCode == 200,
           let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let user = obj["user"] as? [String: Any],
           let email = user["emailAddress"] as? String {
            userEmail = email
            DriveKeychain.save(email, for: Keys.userEmail)
        }
    }

    private func findFolderID(token: String) async throws -> String? {
        if let cached = UserDefaults.standard.string(forKey: Keys.folderID), !cached.isEmpty {
            let checkURL = URL(string: "https://www.googleapis.com/drive/v3/files/\(cached)?fields=id,trashed")!
            var req = URLRequest(url: checkURL)
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               (resp as? HTTPURLResponse)?.statusCode == 200,
               let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               (obj["trashed"] as? Bool) != true,
               let id = obj["id"] as? String {
                return id
            }
        }
        let q = "name = '\(folderName)' and mimeType = 'application/vnd.google-apps.folder' and trashed = false"
        var comps = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        comps.queryItems = [
            URLQueryItem(name: "q", value: q),
            URLQueryItem(name: "fields", value: "files(id,name)"),
            URLQueryItem(name: "pageSize", value: "1")
        ]
        var req = URLRequest(url: comps.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let files = obj["files"] as? [[String: Any]],
           let first = files.first?["id"] as? String {
            UserDefaults.standard.set(first, forKey: Keys.folderID)
            return first
        }
        return nil
    }

    private func ensureFolderID(token: String) async throws -> String {
        if let existing = try await findFolderID(token: token) {
            return existing
        }
        let url = URL(string: "https://www.googleapis.com/drive/v3/files?fields=id")!
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        let meta: [String: Any] = [
            "name": folderName,
            "mimeType": "application/vnd.google-apps.folder"
        ]
        req.httpBody = try JSONSerialization.data(withJSONObject: meta)
        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let id = obj["id"] as? String else {
            throw DriveSyncError.invalidResponse
        }
        UserDefaults.standard.set(id, forKey: Keys.folderID)
        return id
    }

    private func fetchBackupFileMeta(in folderID: String, token: String) async throws -> RemoteFileMeta? {
        let q = "name = '\(backupFileName)' and '\(folderID)' in parents and trashed = false"
        var comps = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        comps.queryItems = [
            URLQueryItem(name: "q", value: q),
            URLQueryItem(name: "fields", value: "files(id,name,modifiedTime,size,md5Checksum)"),
            URLQueryItem(name: "orderBy", value: "modifiedTime desc"),
            URLQueryItem(name: "pageSize", value: "1")
        ]
        var req = URLRequest(url: comps.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let (data, resp) = try await URLSession.shared.data(for: req)
        try Self.checkHTTP(resp, data: data)
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let files = obj["files"] as? [[String: Any]],
           let first = files.first,
           let id = first["id"] as? String {
            UserDefaults.standard.set(id, forKey: Keys.remoteFileID)
            let modDate = (first["modifiedTime"] as? String).flatMap { Self.parseISO8601($0) }
            let sizeBytes = (first["size"] as? String).flatMap { Int64($0) }
            let md5 = first["md5Checksum"] as? String
            lastRemoteModified = modDate
            lastRemoteSizeBytes = sizeBytes
            return RemoteFileMeta(id: id, modifiedTime: modDate, sizeBytes: sizeBytes, md5Checksum: md5)
        }
        return nil
    }

    // MARK: PKCE・補助

    private static func generateCodeVerifier() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return base64URL(Data(bytes))
    }

    private static func codeChallengeS256(for verifier: String) -> String {
        let digest = SHA256.hash(data: Data(verifier.utf8))
        return base64URL(Data(digest))
    }

    private static func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    private static func parseISO8601(_ str: String) -> Date? {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: str) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: str)
    }

    private static func checkHTTP(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw DriveSyncError.invalidResponse
        }
        guard (200...299).contains(http.statusCode) else {
            if http.statusCode == 401 {
                throw DriveSyncError.sessionExpired
            }
            let snippet = String(data: data.prefix(240), encoding: .utf8) ?? ""
            throw DriveSyncError.httpError(status: http.statusCode, detail: snippet)
        }
    }
}

enum DriveSyncError: LocalizedError {
    case cancelled
    case failedToStartAuth
    case oauthError(String)
    case invalidState
    case missingAuthCode
    case invalidTokenResponse
    case sessionExpired
    case invalidResponse
    case noBackupFound
    case httpError(status: Int, detail: String)

    var errorDescription: String? {
        switch self {
        case .cancelled:
            return "認証がキャンセルされました。"
        case .failedToStartAuth:
            return "ブラウザ認証画面を開けませんでした。"
        case .oauthError(let msg):
            return "Google 認証エラー: \(msg)"
        case .invalidState:
            return "認証セッションの検証に失敗しました（state 不一致）。もう一度お試しください。"
        case .missingAuthCode:
            return "認証コードを取得できませんでした。"
        case .invalidTokenResponse:
            return "トークン取得レスポンスの形式が不正でした。"
        case .sessionExpired:
            return "Google のログイン有効期限が切れました。もう一度接続してください。"
        case .invalidResponse:
            return "Google ドライブから有効な応答が得られませんでした。"
        case .noBackupFound:
            return "Google ドライブの「StudyViewer」フォルダにバックアップファイルが見つかりませんでした。"
        case .httpError(let status, let detail):
            return "通信エラー（HTTP \(status)）\(detail.isEmpty ? "" : ": \(detail)")"
        }
    }
}
