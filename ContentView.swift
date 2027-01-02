import Foundation
import SwiftUI
import UIKit
import PencilKit
import CoreImage
import UniformTypeIdentifiers

// MARK: - Liquid Glass（iOS/iPadOS 26+ 純正 API・旧 SDK でもビルド互換）

struct SVPGlassContainer<Content: View>: View {
    var spacing: CGFloat = 8
    @ViewBuilder var content: () -> Content

    var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: spacing) {
                content()
            }
        } else {
            content()
        }
        #else
        content()
        #endif
    }
}

/// 当たり判定と押し心地を安定させるボタンスタイル（.plain の当たり抜け＆無反応感を防止）
struct SVPTapButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1.0)
            .opacity(configuration.isPressed ? 0.72 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// ダーク／ライト両方で白文字がくっきり読めるエメラルドグリーン
private let svpPasteGreen = Color(red: 0.11, green: 0.56, blue: 0.25)

/// Keynote ダークモード準拠のマットチャコール (#141517)
private let svpKeynoteDarkBg = Color(red: 0.106, green: 0.114, blue: 0.137)
private let svpStudioLightBg = Color(red: 0.953, green: 0.961, blue: 0.973)
private let svpKeynoteDarkUIColor = UIColor(red: 0.078, green: 0.082, blue: 0.090, alpha: 1.0)

extension View {
    @ViewBuilder
    func svpGlassPill(
        cornerRadius: CGFloat = 12,
        tint: Color? = nil,
        interactive: Bool = true,
        fallback: Color = Color(uiColor: .tertiarySystemFill)
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint = tint {
                if interactive {
                    self.glassEffect(.regular.tint(tint).interactive(), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                } else {
                    self.glassEffect(.regular.tint(tint), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            } else {
                if interactive {
                    self.glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                } else {
                    self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                }
            }
        } else {
            self.background(
                tint ?? fallback,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
        #else
        self.background(
            tint ?? fallback,
            in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        )
        #endif
    }

    @ViewBuilder
    func svpGlassCapsule(
        tint: Color? = nil,
        interactive: Bool = false,
        fallback: Color = Color(uiColor: .tertiarySystemFill)
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint = tint {
                if interactive {
                    self.glassEffect(.regular.tint(tint).interactive(), in: Capsule())
                } else {
                    self.glassEffect(.regular.tint(tint), in: Capsule())
                }
            } else {
                if interactive {
                    self.glassEffect(.regular.interactive(), in: Capsule())
                } else {
                    self.glassEffect(.regular, in: Capsule())
                }
            }
        } else {
            self.background(tint ?? fallback, in: Capsule())
        }
        #else
        self.background(tint ?? fallback, in: Capsule())
        #endif
    }

    @ViewBuilder
    func svpGlassCircle(
        tint: Color? = nil,
        interactive: Bool = true,
        fallback: Color = Color(uiColor: .tertiarySystemFill)
    ) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            if let tint = tint {
                if interactive {
                    self.glassEffect(.regular.tint(tint).interactive(), in: Circle())
                } else {
                    self.glassEffect(.regular.tint(tint), in: Circle())
                }
            } else {
                if interactive {
                    self.glassEffect(.regular.interactive(), in: Circle())
                } else {
                    self.glassEffect(.regular, in: Circle())
                }
            }
        } else {
            self.background(tint ?? fallback, in: Circle())
        }
        #else
        self.background(tint ?? fallback, in: Circle())
        #endif
    }

    @ViewBuilder
    func svpGlassProminentButton(tint: Color = .accentColor) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
                .tint(tint)
        } else {
            self.buttonStyle(SVPTapButtonStyle())
                .foregroundColor(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(tint, in: Capsule())
        }
        #else
        self.buttonStyle(SVPTapButtonStyle())
            .foregroundColor(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(tint, in: Capsule())
        #endif
    }

    @ViewBuilder
    func svpGlassBar(fallback: Color = Color(uiColor: .secondarySystemBackground)) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            // Keynote と同じ完全フロート配置: 裏の教材・ノートがそのまま透けて屈折する
            self.background(Color.clear)
        } else {
            self.background(fallback)
        }
        #else
        self.background(fallback)
        #endif
    }
}

// Appwright / LiveContainer など NSUserDefaults の KVO が届かない環境でも
// 即座に SwiftUI を再描画できるよう、@AppStorage の代わりに @Published で管理する
@MainActor
private final class AppSettingsStore: ObservableObject {
    static let shared = AppSettingsStore()
    private let defaults = UserDefaults.standard

    @Published var workspaceModeRaw: String {
        didSet { defaults.set(workspaceModeRaw, forKey: "workspaceMode") }
    }
    @Published var splitRatio: Double {
        didSet { defaults.set(splitRatio, forKey: "splitRatio") }
    }
    @Published var swapSplitSides: Bool {
        didSet { defaults.set(swapSplitSides, forKey: "swapSplitSides") }
    }
    @Published var isToolbarCollapsed: Bool {
        didSet { defaults.set(isToolbarCollapsed, forKey: "isToolbarCollapsed") }
    }
    @Published var isOverlayWriting: Bool {
        didSet { defaults.set(isOverlayWriting, forKey: "isOverlayWriting") }
    }
    @Published var drawWithFinger: Bool {
        didSet { defaults.set(drawWithFinger, forKey: "drawWithFinger") }
    }
    @Published var appThemeRaw: String {
        didSet { defaults.set(appThemeRaw, forKey: "app.theme") }
    }
    @Published var invertWebInDark: Bool {
        didSet { defaults.set(invertWebInDark, forKey: "app.invertWebInDark") }
    }
    @Published var uaModeRaw: String {
        didSet { defaults.set(uaModeRaw, forKey: "web.uaMode") }
    }
    @Published var useBuiltInFocusCSS: Bool {
        didSet { defaults.set(useBuiltInFocusCSS, forKey: "web.builtInFocusCSS") }
    }
    @Published var focusCSSEnabled: Bool {
        didSet { defaults.set(focusCSSEnabled, forKey: "web.focusCSSEnabled") }
    }
    @Published var focusCSS: String {
        didSet { defaults.set(focusCSS, forKey: "web.focusCSS") }
    }

    private init() {
        let d = UserDefaults.standard
        workspaceModeRaw = d.string(forKey: "workspaceMode") ?? WorkspaceMode.noteOnly.rawValue
        splitRatio = d.object(forKey: "splitRatio") as? Double ?? 0.5
        swapSplitSides = d.object(forKey: "swapSplitSides") as? Bool ?? false
        isToolbarCollapsed = d.object(forKey: "isToolbarCollapsed") as? Bool ?? false
        isOverlayWriting = d.object(forKey: "isOverlayWriting") as? Bool ?? false
        drawWithFinger = d.object(forKey: "drawWithFinger") as? Bool ?? true
        appThemeRaw = d.string(forKey: "app.theme") ?? "system"
        invertWebInDark = d.object(forKey: "app.invertWebInDark") as? Bool ?? true
        uaModeRaw = d.string(forKey: "web.uaMode") ?? UserAgentMode.standard.rawValue
        useBuiltInFocusCSS = d.object(forKey: "web.builtInFocusCSS") as? Bool ?? true
        focusCSSEnabled = d.object(forKey: "web.focusCSSEnabled") as? Bool ?? false
        focusCSS = d.string(forKey: "web.focusCSS") ?? ""
    }
}

private struct BinderManagerTarget: Identifiable {
    let id: UUID
}

struct ContentView: View {
    @StateObject private var store = NoteStore()
    @StateObject private var webModel = WebViewModel()
    @ObservedObject private var toolPicker = CanvasToolPicker.shared
    @ObservedObject private var settings = AppSettingsStore.shared
    @ObservedObject private var driveSync = GoogleDriveSyncManager.shared

    @State private var splitCanvas = CanvasController()
    @State private var overlayCanvas = CanvasController()

    private var modeRaw: String {
        get { settings.workspaceModeRaw }
        nonmutating set { settings.workspaceModeRaw = newValue }
    }
    private var splitRatio: Double {
        get { settings.splitRatio }
        nonmutating set { settings.splitRatio = newValue }
    }
    private var swapSplitSides: Bool {
        get { settings.swapSplitSides }
        nonmutating set { settings.swapSplitSides = newValue }
    }
    private var isToolbarCollapsed: Bool {
        get { settings.isToolbarCollapsed }
        nonmutating set { settings.isToolbarCollapsed = newValue }
    }
    private var isOverlayWriting: Bool {
        get { settings.isOverlayWriting }
        nonmutating set { settings.isOverlayWriting = newValue }
    }
    private var drawWithFinger: Bool {
        get { settings.drawWithFinger }
        nonmutating set { settings.drawWithFinger = newValue }
    }
    private var appThemeRaw: String {
        get { settings.appThemeRaw }
        nonmutating set { settings.appThemeRaw = newValue }
    }
    private var invertWebInDark: Bool {
        get { settings.invertWebInDark }
        nonmutating set { settings.invertWebInDark = newValue }
    }
    private var uaModeRaw: String {
        get { settings.uaModeRaw }
        nonmutating set { settings.uaModeRaw = newValue }
    }
    private var useBuiltInFocusCSS: Bool {
        get { settings.useBuiltInFocusCSS }
        nonmutating set { settings.useBuiltInFocusCSS = newValue }
    }
    private var focusCSSEnabled: Bool {
        get { settings.focusCSSEnabled }
        nonmutating set { settings.focusCSSEnabled = newValue }
    }
    private var focusCSS: String {
        get { settings.focusCSS }
        nonmutating set { settings.focusCSS = newValue }
    }

    @State private var showLibrary = true
    @State private var librarySelection: LibrarySidebarSelection? = .tab(.documents)
    @State private var preserveWorkspaceOnNextSelect = false
    @State private var isStandaloneWebOnly = false
    @State private var showNoteList = false
    @State private var showSettings = false
    @State private var showClearConfirm = false
    @State private var showPDFImporter = false
    @State private var showAssignmentSheet = false
    @State private var activeAssignmentID: UUID? = nil
    /// 直前にその親 PDF のルーズリーフから戻ってきた文脈（「次」押下時に次問題のルーズリーフを自動で開くため）。
    @State private var lastScratchpadReturnContext: (parentNoteID: UUID, assignmentItemID: UUID?)? = nil
    @State private var pendingAutoAssignment: (item: AssignmentItem, parentNoteID: UUID)? = nil
    /// 待機タイムアウトの識別用トークン（古いタイムアウトが新しい待機を誤って解除しないようにする）。
    @State private var pendingAutoAssignmentToken: Int = 0
    /// 同じ課題への待機の再試行回数（上限を超えたらエラーにして待機しない）。
    @State private var pendingAutoAssignmentAttempts: Int = 0
    @State private var textbookSyncToken: Int = 0
    @State private var activeBinderID: UUID? = nil
    @State private var presentedBinderManager: BinderManagerTarget? = nil
    @State private var pdfImportError: String? = nil
    @State private var shareItems: [Any] = []
    @State private var showShareSheet = false
    @State private var aiToastMessage: String? = nil
    @State private var lastNotePaneWidth: CGFloat = 500
    @State private var isTransformMode = false
    @State private var pasteRequestToken = 0
    @State private var lastConsumedPasteToken = 0
    @State private var pendingPasteAfterSwitch = false
    /// 「元へ貼付」でコピーしたルーズリーフの貼付が確定したら完了にする課題（貼付の確定時に消費する）。
    @State private var pendingPasteCompletion: (itemID: UUID, parentNoteID: UUID)? = nil
    @State private var hasStrokeClipboard = StrokeClipboard.shared.hasContent
    @State private var isAnswerExpanded = false
    @State private var workspaceSize: CGSize = .zero

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var systemColorScheme

    // MARK: 計算プロパティ

    private var preferredScheme: ColorScheme? {
        switch appThemeRaw {
        case "light": return .light
        case "dark": return .dark
        default: return nil
        }
    }

    private var effectiveIsDark: Bool {
        switch appThemeRaw {
        case "light": return false
        case "dark": return true
        default: return systemColorScheme == .dark
        }
    }

    private var mode: WorkspaceMode {
        WorkspaceMode(rawValue: modeRaw) ?? .split
    }

    private var uaMode: UserAgentMode {
        UserAgentMode(rawValue: uaModeRaw) ?? .standard
    }

    private var drawingPolicy: PKCanvasViewDrawingPolicy {
        drawWithFinger ? .anyInput : .pencilOnly
    }

    private var activeController: CanvasController {
        mode == .overlay ? overlayCanvas : splitCanvas
    }

    private var clearConfirmMessage: String {
        if mode != .overlay {
            if let note = store.selectedNote, note.hasPDF && note.pdfDisplayMode == .paged {
                return "このページ（\(note.pdfCurrentPage + 1) / \(note.pdfPageCount)）の書き込みを消します。他のページの書き込みと PDF は残ります。"
            }
            return "このノートの書き込みをすべて消します（貼り付けた画像・PDF は残ります）。"
        } else {
            return "重ね書きの線をすべて消します。計算ノートの書き込みは残ります。"
        }
    }

    private static var keyWindowBottomInset: CGFloat {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first { $0.isKeyWindow } ?? scenes.first?.windows.first
        return max(window?.safeAreaInsets.bottom ?? 0, 0)
    }

    // MARK: Body

    var body: some View {
        let currentMode = mode
        let currentSplitRatio = splitRatio
        let currentSwap = swapSplitSides
        let currentOverlayWriting = isOverlayWriting
        let currentDrawingPolicy = drawingPolicy
        ZStack(alignment: .top) {
            ZStack(alignment: .top) {
                GeometryReader { geometry in
                    Color.clear
                        .onAppear {
                            if workspaceSize != geometry.size {
                                workspaceSize = geometry.size
                            }
                        }
                        .onChange(of: geometry.size) { newSize in
                            if workspaceSize != newSize {
                                workspaceSize = newSize
                            }
                        }
                }
                .allowsHitTesting(false)

                if workspaceSize.width > 0 && workspaceSize.height > 0 {
                    workspace(
                        size: workspaceSize,
                        currentMode: currentMode,
                        currentSplitRatio: currentSplitRatio,
                        currentSwap: currentSwap,
                        currentOverlayWriting: currentOverlayWriting,
                        currentDrawingPolicy: currentDrawingPolicy
                    )
                }

                if !isToolbarCollapsed {
                    toolbar
                }
            }
            .opacity(showLibrary ? 0 : 1)
            .allowsHitTesting(!showLibrary)

            if showLibrary {
                LibraryView(
                    store: store,
                    effectiveIsDark: effectiveIsDark,
                    sidebarSelection: $librarySelection,
                    onOpenNote: { id in
                        isStandaloneWebOnly = false
                        let targetID: UUID
                        if let opened = store.notes.first(where: { $0.id == id }), opened.isBinder {
                            activeBinderID = opened.id
                            let sheets = store.binderSheets(for: opened.id)
                            if let first = sheets.first {
                                targetID = first.id
                            } else if let created = store.addSheet(to: opened.id) {
                                targetID = created
                            } else {
                                targetID = id
                            }
                        } else if let parentBinder = store.binderContaining(id) {
                            activeBinderID = parentBinder.id
                            targetID = id
                        } else {
                            activeBinderID = nil
                            targetID = id
                        }
                        store.select(targetID)
                        let openedTarget = store.notes.first(where: { $0.id == targetID })
                        activeAssignmentID = openedTarget?.assignmentItemID
                        if openedTarget?.isScratchpad != true {
                            lastScratchpadReturnContext = nil
                        }
                        applyOpenedNoteContext(for: targetID)
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
                            showLibrary = false
                        }
                        toolPicker.setSuspended(false)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                            toolPicker.refresh()
                        }
                    },
                    onOpenAssignment: { noteID, item in
                        isStandaloneWebOnly = false
                        if mode == .overlay {
                            modeRaw = WorkspaceMode.split.rawValue
                        }
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
                            showLibrary = false
                        }
                        toolPicker.setSuspended(false)
                        jumpToAssignmentItem(item, parentNoteID: noteID, openInScratchpad: true)
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) {
                            toolPicker.refresh()
                        }
                    },
                    onOpenWebOnly: {
                        isStandaloneWebOnly = true
                        modeRaw = WorkspaceMode.overlay.rawValue
                        isOverlayWriting = false
                        toolPicker.setSuspended(true)
                        webModel.goHome()
                        withAnimation(.spring(response: 0.32, dampingFraction: 0.92)) {
                            showLibrary = false
                        }
                    },
                    onOpenSettings: {
                        showSettings = true
                    }
                )
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 26)),
                    removal: .opacity.combined(with: .offset(y: 16))
                ))
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .background(effectiveIsDark ? svpKeynoteDarkBg : svpStudioLightBg)
        .onAppear {
            store.onDataSaved = { [weak store] in
                guard let store = store else { return }
                driveSync.notifyLocalDataChanged(store: store)
            }
            driveSync.onRemoteBackupRestored = { summary in
                if let currentID = store.selectedNoteID,
                   !store.notes.contains(where: { $0.id == currentID }) {
                    store.selectedNoteID = store.notes.first?.id
                    if store.notes.isEmpty {
                        showLibrary = true
                    }
                }
                toolPicker.refresh()
                showToast("Drive から他端末の更新を反映しました（\(summary.noteCount)件）")
            }
            driveSync.onAutoSyncNotice = { msg in
                showToast(msg)
            }
            if driveSync.isSignedIn {
                driveSync.startAutoSyncLoop(store: store)
            }
            if showLibrary {
                toolPicker.setSuspended(true)
            }
        }
        .onChange(of: driveSync.isSignedIn) { signedIn in
            if signedIn {
                driveSync.startAutoSyncLoop(store: store)
            } else {
                driveSync.stopAutoSyncLoop()
            }
        }
        .onChange(of: showLibrary) { isLib in
            if isLib {
                store.flush()
                clearPendingAutoAssignment()
                pendingPasteCompletion = nil
                if let id = store.selectedNoteID {
                    store.invalidateThumbnail(for: id)
                }
                toolPicker.setSuspended(true)
            } else {
                toolPicker.setSuspended(isStandaloneWebOnly)
            }
        }
        .onChange(of: settings.drawWithFinger) { allowFinger in
            let policy: PKCanvasViewDrawingPolicy = allowFinger ? .anyInput : .pencilOnly
            splitCanvas.applyDrawingPolicy(policy)
            overlayCanvas.applyDrawingPolicy(policy)
        }
        .overlay(alignment: .topTrailing) {
            if isToolbarCollapsed && !showLibrary {
                collapsedExpandButton
            }
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase != .active {
                store.flush()
                driveSync.stopAutoSyncLoop()
                driveSync.flushAutoUploadIfNeeded(from: store)
            } else {
                toolPicker.refresh()
                if driveSync.isSignedIn {
                    driveSync.startAutoSyncLoop(store: store)
                }
            }
        }
        .onChange(of: webModel.currentURLString) { newValue in
            guard !isStandaloneWebOnly && !showLibrary else { return }
            store.updateSourceURL(newValue, for: store.selectedNoteID)
            if let pending = pendingAutoAssignment, webModel.hasTextbookParams {
                clearPendingAutoAssignment()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.65) {
                    self.syncTextbookForAssignmentItem(pending.item, parentNoteID: pending.parentNoteID)
                }
            }
        }
        .onChange(of: store.selectedNoteID) { newID in
            guard !isStandaloneWebOnly && !showLibrary else { return }
            if !pendingPasteAfterSwitch {
                pendingPasteCompletion = nil
            }
            if let ctx = lastScratchpadReturnContext {
                let targetNote = store.notes.first(where: { $0.id == newID })
                if newID != ctx.parentNoteID && targetNote?.returnNoteID != ctx.parentNoteID {
                    lastScratchpadReturnContext = nil
                }
            }
            if let pending = pendingAutoAssignment {
                let targetNote = store.notes.first(where: { $0.id == newID })
                if newID != pending.parentNoteID && targetNote?.returnNoteID != pending.parentNoteID {
                    clearPendingAutoAssignment()
                }
            }
            applyOpenedNoteContext(for: newID)
        }
        .sheet(isPresented: $showNoteList) {
            NoteListSheet(store: store)
        }
        .preferredColorScheme(preferredScheme)
        .sheet(isPresented: $showSettings) {
            SettingsSheet(
                store: store,
                webModel: webModel,
                appThemeRaw: $settings.appThemeRaw,
                invertWebInDark: $settings.invertWebInDark,
                uaModeRaw: $settings.uaModeRaw,
                useBuiltInFocusCSS: $settings.useBuiltInFocusCSS,
                focusCSSEnabled: $settings.focusCSSEnabled,
                focusCSS: $settings.focusCSS
            )
        }
        .sheet(isPresented: $webModel.showTOCSheet) {
            TableOfContentsSheet(webModel: webModel)
        }
        .sheet(isPresented: $showAssignmentSheet) {
            if let current = store.selectedNote {
                let targetNote: NoteItem? = {
                    if let rid = current.returnNoteID,
                       let parent = store.notes.first(where: { $0.id == rid }),
                       parent.hasPDF {
                        return parent
                    }
                    return current.hasPDF ? current : nil
                }()
                if let target = targetNote {
                    let fromScratchpad = current.isScratchpad && (current.returnNoteID == target.id)
                    AssignmentListSheet(
                        store: store,
                        webModel: webModel,
                        noteID: target.id,
                        isFromScratchpad: fromScratchpad,
                        activeItemID: activeAssignmentID,
                        onActivateItem: { itemID in
                            activeAssignmentID = itemID
                        },
                        onSwitchToScratchpad: { item in
                            let preservedMode: WorkspaceMode = (mode == .overlay) ? .split : mode
                            if mode == .overlay {
                                modeRaw = WorkspaceMode.split.rawValue
                            }
                            if target.hasPDF && !(target.pdfAssignmentItems ?? []).isEmpty {
                                _ = store.ensureAssignmentSheets(
                                    for: target.id,
                                    paperStyle: .grid,
                                    paperSize: .a4,
                                    isLandscape: false,
                                    workspaceMode: preservedMode
                                )
                            }
                            preserveWorkspaceOnNextSelect = true
                            let label = item?.label
                            let itemID = item?.id
                            let leafID = store.openOrCreateScratchpad(
                                for: target.id,
                                assignmentItemID: itemID,
                                label: label,
                                paperStyle: store.preferredScratchpadPaperStyle
                            )
                            store.setWorkspaceMode(preservedMode, for: leafID)
                            activeAssignmentID = itemID
                            store.invalidateThumbnail(for: leafID)
                        },
                        onOpenedProblem: { label in
                            showToast(label)
                        }
                    )
                }
            }
        }
        .alert("書き込みを全消去しますか？", isPresented: $showClearConfirm) {
            Button("消去", role: .destructive) {
                clearActiveCanvas()
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text(clearConfirmMessage)
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first, let id = store.selectedNoteID else { return }
                if let err = store.attachPDF(from: url, for: id) {
                    pdfImportError = err
                }
            case .failure(let error):
                pdfImportError = error.localizedDescription
            }
        }
        .alert("PDF 読み込みエラー", isPresented: Binding(
            get: { pdfImportError != nil },
            set: { if !$0 { pdfImportError = nil } }
        )) {
            Button("OK", role: .cancel) { pdfImportError = nil }
        } message: {
            Text(pdfImportError ?? "")
        }
        .sheet(isPresented: $showShareSheet) {
            if !shareItems.isEmpty {
                ShareActivityView(items: shareItems)
            }
        }
        .sheet(item: $presentedBinderManager) { target in
            if store.notes.contains(where: { $0.id == target.id && $0.isBinder }) {
                BinderManagerSheet(
                    store: store,
                    binderID: target.id,
                    onSelectSheet: { sid in
                        activeBinderID = target.id
                        preserveWorkspaceOnNextSelect = true
                        store.select(sid)
                        presentedBinderManager = nil
                    },
                    onUngroup: {
                        activeBinderID = nil
                        presentedBinderManager = nil
                    }
                )
            }
        }
        .overlay(alignment: .bottom) {
            if let msg = aiToastMessage {
                Text(msg)
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.primary)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .svpGlassCapsule()
                    .padding(.bottom, 76)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    // MARK: ツールバー

    private func applyOpenedNoteContext(for id: UUID?) {
        if preserveWorkspaceOnNextSelect {
            preserveWorkspaceOnNextSelect = false
            return
        }
        guard let id = id, let note = store.notes.first(where: { $0.id == id }) else { return }
        if note.isStandaloneLooseLeaf == true {
            modeRaw = WorkspaceMode.noteOnly.rawValue
        } else {
            modeRaw = note.workspaceModeRaw ?? WorkspaceMode.noteOnly.rawValue
        }
        if let saved = note.sourceURL, !saved.isEmpty {
            webModel.loadURLString(saved)
        } else {
            webModel.goHome()
        }
    }

    private var collapsedExpandButton: some View {
        Button {
            isToolbarCollapsed = false
        } label: {
            Image(systemName: "chevron.down")
                .font(.footnote.weight(.semibold))
                .foregroundColor(.primary)
                .frame(width: 40, height: 40)
                .svpGlassCircle(interactive: true)
                .contentShape(Circle())
        }
        .buttonStyle(SVPTapButtonStyle())
        .padding(8)
        .accessibilityLabel("ツールバーを開く")
    }

    private func barGlassBackdrop(
        isDark: Bool,
        includeTopSafeArea: Bool = false,
        showBottomHairline: Bool = true
    ) -> some View {
        ZStack {
            Rectangle()
                .fill(.ultraThinMaterial)
            Rectangle()
                .fill((isDark ? svpKeynoteDarkBg : Color.white).opacity(isDark ? 0.48 : 0.42))
        }
        .overlay(alignment: .bottom) {
            if showBottomHairline {
                Rectangle()
                    .fill(Color(uiColor: .separator).opacity(0.42))
                    .frame(height: 0.5)
            }
        }
        .ignoresSafeArea(.container, edges: includeTopSafeArea ? .top : [])
        .allowsHitTesting(false)
    }

    private var toolbar: some View {
        HStack(spacing: 8) {
            // ⓪ ライブラリへ戻る（固定左端 44pt カプセル）
            Button {
                if !isStandaloneWebOnly {
                    store.flush()
                    if let id = store.selectedNoteID {
                        store.invalidateThumbnail(for: id)
                    }
                }
                isStandaloneWebOnly = false
                withAnimation(.spring(response: 0.34, dampingFraction: 0.90)) {
                    showLibrary = true
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                    Image(systemName: "books.vertical")
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 12)
                .frame(height: 44)
                .foregroundColor(.primary)
                .contentShape(Capsule())
            }
            .buttonStyle(SVPTapButtonStyle())
            .svpGlassCapsule(interactive: true)
            .padding(.leading, 12)
            .accessibilityLabel("ライブラリに戻る")

            ScrollView(.horizontal, showsIndicators: false) {
                SVPGlassContainer(spacing: 12) {
                    HStack(spacing: 12) {
                        if isStandaloneWebOnly {
                            webNavigationButtons
                        } else {
                            // 1: 元に戻す・やり直す・ツールパレット（ルーズリーフ時は削除ゴミ箱もここに配置）
                            HStack(spacing: 2) {
                                iconButton(systemImage: "arrow.uturn.backward", label: "元に戻す") {
                                    activeController.undo()
                                }
                                iconButton(systemImage: "arrow.uturn.forward", label: "やり直す") {
                                    activeController.redo()
                                }
                                iconButton(
                                    systemImage: toolPicker.isVisible ? "pencil.tip" : "pencil.tip.crop.circle",
                                    label: toolPicker.isVisible ? "ツールピッカーを隠す" : "ツールピッカーを表示"
                                ) {
                                    toolPicker.toggleVisibility()
                                }
                                if store.selectedNote?.isScratchpad == true && mode != .overlay {
                                    Button {
                                        showClearConfirm = true
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundColor(.red)
                                            .frame(width: 36, height: 36)
                                            .contentShape(Circle())
                                    }
                                    .buttonStyle(SVPTapButtonStyle())
                                    .accessibilityLabel("書き込みを全消去")
                                }
                            }
                            .padding(.horizontal, 6)
                            .frame(height: 44)
                            .svpGlassCapsule()

                            // 2: 全コピー / 範囲選択 / 共有 / ノート
                            contextualControls

                            // 3: Web ナビゲーション（ノートのみ中は非表示）
                            if mode != .noteOnly {
                                webNavigationButtons
                            }

                            // 4: ノート切替
                            noteSwitcher

                            // 5: モード切替（単体ルーズリーフ中は不要なので非表示）
                            if store.selectedNote?.isStandaloneLooseLeaf != true {
                                modeSwitcher
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                }
            }
            .frame(height: 56)

            // ⑥ 設定・折りたたみ（Keynote 右端同等 44pt カプセル）
            SVPGlassContainer(spacing: 12) {
                HStack(spacing: 2) {
                    iconButton(systemImage: "gearshape", label: "設定") {
                        showSettings = true
                    }
                    iconButton(systemImage: "chevron.up", label: "ツールバーをたたむ") {
                        isToolbarCollapsed = true
                    }
                }
                .padding(.horizontal, 6)
                .frame(height: 44)
                .svpGlassCapsule()
            }
            .padding(.trailing, 12)
        }
        .frame(height: 56)
        .background {
            barGlassBackdrop(isDark: effectiveIsDark, includeTopSafeArea: true, showBottomHairline: true)
        }
    }

    private var groupSeparator: some View {
        Rectangle()
            .fill(Color(uiColor: .separator).opacity(0.45))
            .frame(width: 1, height: 18)
    }

    @ViewBuilder
    private var contextualControls: some View {
        if mode != .overlay {
            HStack(spacing: 4) {
                toolbarButton(title: "全コピー", systemImage: "doc.on.doc") {
                    copyAllStrokesFromCurrentNote()
                }
                if hasStrokeClipboard {
                    Button {
                        isTransformMode = true
                        pasteRequestToken += 1
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "doc.on.clipboard")
                                .font(.subheadline.weight(.semibold))
                            Text("貼付")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                        .background(svpPasteGreen, in: Capsule())
                        .foregroundColor(.white)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                }
                Button {
                    isTransformMode.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "rectangle.dashed")
                            .font(.subheadline.weight(.medium))
                        Text("範囲選択")
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 10)
                    .frame(height: 36)
                    .background(isTransformMode ? Color.accentColor : Color.clear, in: Capsule())
                    .foregroundColor(isTransformMode ? .white : .primary)
                    .contentShape(Capsule())
                }
                .buttonStyle(SVPTapButtonStyle())

                // 共有・出力系は1メニューに集約
                Menu {
                    Button {
                        captureAIStudyScreenshot()
                    } label: {
                        Label("AIスクショ（問題＋ノート全体）", systemImage: "sparkles.rectangle.stack")
                    }
                    Button {
                        exportCurrentNotePDF()
                    } label: {
                        Label("PDF 書き出し", systemImage: "square.and.arrow.up")
                    }
                    Button {
                        exportCurrentNotePackage()
                    } label: {
                        Label("独自形式で書き出し (.svpkg)", systemImage: "archivebox")
                    }
                    Divider()
                    Button {
                        pasteSnapshot()
                    } label: {
                        Label("問題のスクショをノートに貼る", systemImage: "photo.on.rectangle.angled")
                    }
                    if store.selectedNote?.hasScreenshot == true {
                        Button(role: .destructive) {
                            removeScreenshot()
                        } label: {
                            Label("貼り付けた画像を消す", systemImage: "photo.badge.minus")
                        }
                    }
                } label: {
                    toolbarChipLabel(title: "共有", systemImage: "square.and.arrow.up")
                }

                // ノート設定系は1メニューに集約
                Menu {
                    Menu {
                        ForEach(PaperStyle.allCases) { style in
                            Button {
                                if let id = store.selectedNote?.id {
                                    store.setPaperStyle(style, for: id)
                                }
                            } label: {
                                if store.selectedNote?.paperStyle == style {
                                    Label(style.title, systemImage: "checkmark")
                                } else {
                                    Text(style.title)
                                }
                            }
                        }
                    } label: {
                        Label("罫線（\(store.selectedNote?.paperStyle.title ?? "方眼")）", systemImage: "squareshape.split.3x3")
                    }
                    if let cur = store.selectedNote, cur.paperSize != nil && cur.paperSize != .unlimited {
                        Button {
                            store.setPaperOrientation(!(cur.isLandscapePaper ?? false), for: cur.id)
                        } label: {
                            Label(
                                (cur.isLandscapePaper == true) ? "縦向きにする（\(cur.paperSize?.title ?? "")）" : "横向きにする（\(cur.paperSize?.title ?? "")）",
                                systemImage: "rectangle.landscape.rotate"
                            )
                        }
                    }
                    if store.selectedNote?.isStandaloneLooseLeaf != true {
                        Button {
                            swapSplitSides.toggle()
                        } label: {
                            Label(swapSplitSides ? "問題左 / ノート右にする" : "ノート左 / 問題右にする", systemImage: "arrow.left.arrow.right")
                        }
                    }
                    if store.selectedNote?.paperSheetPointSize() == nil {
                        Button {
                            addCanvasSpace()
                        } label: {
                            Label("余白を +600 伸ばす", systemImage: "arrow.down.to.line")
                        }
                    }
                    Button {
                        showPDFImporter = true
                    } label: {
                        Label("PDF を読み込む", systemImage: "doc.badge.plus")
                    }
                    Divider()
                    Button {
                        drawWithFinger.toggle()
                        let policy: PKCanvasViewDrawingPolicy = drawWithFinger ? .anyInput : .pencilOnly
                        splitCanvas.applyDrawingPolicy(policy)
                        overlayCanvas.applyDrawingPolicy(policy)
                    } label: {
                        Label(drawWithFinger ? "Pencil のみ描画にする" : "指でも描画できるようにする", systemImage: drawWithFinger ? "pencil.tip" : "hand.draw")
                    }
                    Divider()
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("書き込みを全消去", systemImage: "trash")
                    }
                } label: {
                    toolbarChipLabel(title: "ノート", systemImage: "slider.horizontal.3")
                }
            }
            .padding(.horizontal, 6)
            .frame(height: 44)
            .svpGlassCapsule()
        } else {
            HStack(spacing: 10) {
                overlayModeToggle
                Menu {
                    Button {
                        drawWithFinger.toggle()
                        let policy: PKCanvasViewDrawingPolicy = drawWithFinger ? .anyInput : .pencilOnly
                        splitCanvas.applyDrawingPolicy(policy)
                        overlayCanvas.applyDrawingPolicy(policy)
                    } label: {
                        Label(drawWithFinger ? "Pencil のみ描画にする" : "指でも描画できるようにする", systemImage: drawWithFinger ? "pencil.tip" : "hand.draw")
                    }
                    Divider()
                    Button(role: .destructive) {
                        showClearConfirm = true
                    } label: {
                        Label("書き込みを全消去", systemImage: "trash")
                    }
                } label: {
                    toolbarChipLabel(title: "メニュー", systemImage: "slider.horizontal.3")
                }
                .padding(.horizontal, 6)
                .frame(height: 44)
                .svpGlassCapsule()
            }
        }
    }

    private func toolbarChipLabel(title: String, systemImage: String) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.medium))
            Text(title)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
            Image(systemName: "chevron.down")
                .font(.caption.weight(.semibold))
        }
        .padding(.horizontal, 9)
        .frame(height: 36)
        .foregroundColor(.primary)
        .contentShape(Capsule())
    }

    private var toolDivider: some View {
        Rectangle()
            .fill(Color(uiColor: .separator))
            .frame(width: 1, height: 22)
            .padding(.horizontal, 2)
    }

    private var modeSwitcher: some View {
        HStack(spacing: 2) {
            ForEach(WorkspaceMode.allCases) { item in
                Button {
                    modeRaw = item.rawValue
                    store.setWorkspaceMode(item, for: store.selectedNoteID)
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: item.symbolName)
                            .font(.subheadline.weight(.medium))
                        Text(item.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 12)
                    .frame(height: 36)
                    .background(
                        item == mode ? Color.accentColor : Color.clear,
                        in: Capsule()
                    )
                    .foregroundColor(item == mode ? .white : .primary)
                    .contentShape(Capsule())
                }
                .buttonStyle(SVPTapButtonStyle())
            }
        }
        .padding(4)
        .frame(height: 44)
        .svpGlassCapsule()
    }

    private var webNavigationButtons: some View {
        HStack(spacing: 2) {
            iconButton(systemImage: "chevron.backward", label: "Web で戻る", disabled: !webModel.canGoBack) {
                webModel.goBack()
            }
            iconButton(systemImage: "chevron.forward", label: "Web で進む", disabled: !webModel.canGoForward) {
                webModel.goForward()
            }
            iconButton(systemImage: webModel.isLoading ? "xmark" : "arrow.clockwise", label: webModel.isLoading ? "読み込みを停止" : "再読み込み") {
                if webModel.isLoading {
                    webModel.stopLoading()
                } else {
                    webModel.reload()
                }
            }
        }
        .padding(.horizontal, 5)
        .frame(height: 44)
        .svpGlassCapsule()
    }

    private var noteSwitcher: some View {
        HStack(spacing: 2) {
            iconButton(systemImage: "chevron.left", label: "前のノート", disabled: (store.selectedIndex ?? 0) <= 0) {
                store.selectPrevious()
            }
            Button {
                showNoteList = true
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "book")
                        .font(.subheadline.weight(.medium))
                    Text(store.selectedNote?.title ?? "ノート")
                        .font(.subheadline.weight(.medium))
                        .lineLimit(1)
                        .frame(maxWidth: 108, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 8)
                .frame(height: 36)
                .foregroundColor(Color.primary)
                .contentShape(Capsule())
            }
            .buttonStyle(SVPTapButtonStyle())
            iconButton(
                systemImage: "chevron.right",
                label: "次のノート",
                disabled: (store.selectedIndex ?? 0) >= max(store.notes.count - 1, 0)
            ) {
                store.selectNext()
            }
        }
        .padding(.horizontal, 5)
        .frame(height: 44)
        .svpGlassCapsule()
    }

    private var paperStyleMenu: some View {
        Menu {
            ForEach(PaperStyle.allCases) { style in
                Button {
                    if let id = store.selectedNoteID {
                        store.setPaperStyle(style, for: id)
                    }
                } label: {
                    if store.selectedNote?.paperStyle == style {
                        Label(style.title, systemImage: "checkmark")
                    } else {
                        Text(style.title)
                    }
                }
            }
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "square.grid.3x3")
                    .font(.footnote.weight(.medium))
                Text("罫線: \(store.selectedNote?.paperStyle.title ?? "方眼")")
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                Color(uiColor: .tertiarySystemFill),
                in: RoundedRectangle(cornerRadius: 8, style: .continuous)
            )
            .foregroundColor(Color.primary)
        }
    }

    private var overlayModeToggle: some View {
        HStack(spacing: 2) {
            overlaySegment(title: "操作", systemImage: "hand.tap", isActive: !isOverlayWriting) {
                isOverlayWriting = false
            }
            overlaySegment(title: "書込", systemImage: "pencil.tip", isActive: isOverlayWriting) {
                isOverlayWriting = true
                toolPicker.show()
            }
        }
        .padding(4)
        .frame(height: 44)
        .svpGlassCapsule()
    }

    private func overlaySegment(
        title: String,
        systemImage: String,
        isActive: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.medium))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .background(
                isActive ? Color.accentColor : Color.clear,
                in: Capsule()
            )
            .foregroundColor(isActive ? Color.white : Color.primary)
            .contentShape(Capsule())
        }
        .buttonStyle(SVPTapButtonStyle())
    }

    private func toolbarButton(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: systemImage)
                    .font(.subheadline.weight(.medium))
                Text(title)
                    .font(.subheadline.weight(.medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, 9)
            .frame(height: 36)
            .foregroundColor(Color.primary)
            .contentShape(Capsule())
        }
        .buttonStyle(SVPTapButtonStyle())
    }

    private func iconButton(
        systemImage: String,
        label: String = "",
        disabled: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 16, weight: .medium))
                .frame(width: 36, height: 36)
                .foregroundColor(disabled ? Color.secondary.opacity(0.35) : Color.primary)
                .contentShape(Circle())
        }
        .buttonStyle(SVPTapButtonStyle())
        .disabled(disabled)
        .accessibilityLabel(Text(label.isEmpty ? systemImage : label))
    }

    // MARK: ワークスペース

    private struct WorkspaceLayout {
        var webFrame: CGRect
        var noteFrame: CGRect
        var isLandscape: Bool
        var ratio: CGFloat
    }

    private func workspaceLayout(
        for size: CGSize,
        currentMode: WorkspaceMode,
        currentSplitRatio: Double,
        currentSwap: Bool
    ) -> WorkspaceLayout {
        let ratio = CGFloat(min(max(currentSplitRatio, 0.25), 0.75))
        let isLandscape = size.width >= size.height
        if currentMode == .overlay {
            return WorkspaceLayout(
                webFrame: CGRect(origin: .zero, size: size),
                noteFrame: .zero,
                isLandscape: isLandscape,
                ratio: ratio
            )
        }
        if currentMode == .noteOnly {
            return WorkspaceLayout(
                webFrame: .zero,
                noteFrame: CGRect(origin: .zero, size: size),
                isLandscape: isLandscape,
                ratio: ratio
            )
        }
        if isLandscape {
            let firstWidth = (size.width * ratio).rounded()
            let firstRect = CGRect(x: 0, y: 0, width: firstWidth, height: size.height)
            let secondRect = CGRect(x: firstWidth, y: 0, width: size.width - firstWidth, height: size.height)
            return WorkspaceLayout(
                webFrame: currentSwap ? secondRect : firstRect,
                noteFrame: currentSwap ? firstRect : secondRect,
                isLandscape: true,
                ratio: ratio
            )
        }
        let firstHeight = (size.height * ratio).rounded()
        let firstRect = CGRect(x: 0, y: 0, width: size.width, height: firstHeight)
        let secondRect = CGRect(x: 0, y: firstHeight, width: size.width, height: size.height - firstHeight)
        return WorkspaceLayout(
            webFrame: currentSwap ? secondRect : firstRect,
            noteFrame: currentSwap ? firstRect : secondRect,
            isLandscape: false,
            ratio: ratio
        )
    }

    private func workspace(
        size: CGSize,
        currentMode: WorkspaceMode,
        currentSplitRatio: Double,
        currentSwap: Bool,
        currentOverlayWriting: Bool,
        currentDrawingPolicy: PKCanvasViewDrawingPolicy
    ) -> some View {
        let layout = workspaceLayout(
            for: size,
            currentMode: currentMode,
            currentSplitRatio: currentSplitRatio,
            currentSwap: currentSwap
        )
        let webFrame = layout.webFrame
        let noteFrame = layout.noteFrame
        let bottomInset = Self.keyWindowBottomInset
        let topToolbarHeight: CGFloat = isToolbarCollapsed ? 0 : 56
        let showSlideTopBar = webModel.isSlideViewer
        let showPopupTopBar = webModel.hasPopup && !webModel.isSlideViewer
        let secondaryTopHeight: CGFloat = (showSlideTopBar || showPopupTopBar) ? 54 : 0
        let bottomBarHeight: CGFloat = (webModel.isSlideViewer || webModel.isBookViewer) ? (62 + bottomInset) : 0
        let webTopInset = topToolbarHeight + secondaryTopHeight
        let webBottomInset = bottomBarHeight
        // 紙面ビューア・小問スライドは html, body { height: 100%; overflow: hidden; } で
        // clientHeight を基準に transform 配置するため、UIScrollView の contentInset を掛けると
        // focus / resize / scrollTo(0,0) 等で突然 contentOffset.y が跳んで上部バー裏に潜り込む。
        // これらの画面では WebView 自体のフレームを上下バーの内側に収め、contentInset を 0 に固定する。
        let fitWebFrameInsideBars = webModel.isBookViewer || webModel.isSlideViewer
        let webDisplayFrame = fitWebFrameInsideBars
            ? CGRect(
                x: webFrame.minX,
                y: webFrame.minY + webTopInset,
                width: max(webFrame.width, 1),
                height: max(webFrame.height - webTopInset - webBottomInset, 1)
            )
            : webFrame
        let answerTopY = webFrame.minY + webTopInset
        let answerAreaHeight = max(webFrame.height - webTopInset - webBottomInset, 1)
        let showWeb = currentMode != .noteOnly
        return ZStack(alignment: .topLeading) {
            effectiveIsDark ? svpKeynoteDarkBg : svpStudioLightBg

            StudyWebView(
                model: webModel,
                userAgentMode: uaMode,
                isDarkModeInvert: effectiveIsDark && invertWebInDark,
                useBuiltInFocusCSS: useBuiltInFocusCSS,
                isFocusCSSEnabled: focusCSSEnabled,
                focusCSS: focusCSS,
                topContentInset: fitWebFrameInsideBars ? 0 : webTopInset,
                bottomContentInset: fitWebFrameInsideBars ? 0 : webBottomInset
            )
            .frame(width: max(webDisplayFrame.width, 1), height: max(webDisplayFrame.height, 1))
            .position(x: showWeb ? webDisplayFrame.midX : -1000, y: showWeb ? webDisplayFrame.midY : -1000)
            .opacity(showWeb ? 1 : 0)
            .allowsHitTesting(showWeb)

            // ネイティブ Liquid Glass 本棚オーバーレイ（認証済み WebView DOM から直接描画）
            if showWeb && webModel.isBookshelfPage && !webModel.showWebBookshelfFallback {
                NativeBookshelfView(
                    webModel: webModel,
                    isDark: effectiveIsDark,
                    topInset: topToolbarHeight
                )
                .frame(width: max(webFrame.width, 1), height: max(webFrame.height, 1))
                .position(x: webFrame.midX, y: webFrame.midY)
                .transition(.opacity)
            } else if webModel.isBookshelfPage && webModel.showWebBookshelfFallback {
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        webModel.showWebBookshelfFallback = false
                        webModel.refreshBookshelf()
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.grid.2x2")
                            .font(.caption.weight(.bold))
                        Text("ネイティブ本棚")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 38)
                    .svpGlassCapsule(interactive: true)
                    .shadow(color: .black.opacity(0.18), radius: 8, x: 0, y: 3)
                }
                .buttonStyle(SVPTapButtonStyle())
                .position(x: max(webFrame.maxX - 88, webFrame.midX), y: max(webFrame.maxY - 90, webFrame.minY + topToolbarHeight + 40))
            }

            // 重ね書きキャンバスは WebView の上・ネイティブバー／解答パネルの下に配置
            if currentMode == .overlay, let note = store.selectedNote {
                OverlayCanvasRepresentable(
                    noteID: note.id,
                    initialDrawing: store.overlayDrawing(for: note.id),
                    isDarkPaper: effectiveIsDark && invertWebInDark,
                    drawingPolicy: currentDrawingPolicy,
                    allowsInteraction: currentOverlayWriting,
                    controller: overlayCanvas
                ) { newDrawing in
                    store.setOverlayDrawing(newDrawing, for: note.id)
                }
                .id(note.id)
                .frame(width: max(size.width, 1), height: max(size.height, 1))
                .position(x: size.width / 2, y: size.height / 2)
                .allowsHitTesting(currentOverlayWriting)
            }

            if showWeb && webModel.isSlideViewer, let tabName = webModel.activeSlideTab {
                let panelHeight = isAnswerExpanded
                    ? max(answerAreaHeight, 120)
                    : max(answerAreaHeight * 0.62, 180)
                NativeAnswerPanel(
                    tabName: tabName,
                    image: webModel.nativeAnswerImage,
                    errorMessage: webModel.nativeAnswerError,
                    isLoading: webModel.isLoadingAnswer,
                    isDarkInvert: effectiveIsDark && invertWebInDark,
                    isExpanded: $isAnswerExpanded,
                    onClose: { webModel.closeSlideDrawer() }
                )
                .frame(width: max(webFrame.width, 1), height: panelHeight)
                .position(x: webFrame.midX, y: max(webFrame.maxY - bottomBarHeight - panelHeight / 2, answerTopY + panelHeight / 2))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if showWeb && showSlideTopBar {
                slideTopBar
                    .frame(width: max(webFrame.width, 1), height: secondaryTopHeight)
                    .position(x: webFrame.midX, y: webFrame.minY + topToolbarHeight + secondaryTopHeight / 2)
            } else if showWeb && showPopupTopBar {
                popupTopBar
                    .frame(width: max(webFrame.width, 1), height: secondaryTopHeight)
                    .position(x: webFrame.midX, y: webFrame.minY + topToolbarHeight + secondaryTopHeight / 2)
            }

            if showWeb && webModel.isSlideViewer {
                slideControlBar(bottomInset: bottomInset)
                    .frame(width: max(webFrame.width, 1), height: bottomBarHeight)
                    .position(x: webFrame.midX, y: webFrame.maxY - bottomBarHeight / 2)
            } else if showWeb && webModel.isBookViewer {
                bookControlBar(bottomInset: bottomInset)
                    .frame(width: max(webFrame.width, 1), height: bottomBarHeight)
                    .position(x: webFrame.midX, y: webFrame.maxY - bottomBarHeight / 2)
            }

            if currentMode != .overlay {
                if let note = store.selectedNote {
                    let hasPDF = note.hasPDF
                    let hasReturnTarget = (note.returnNoteID.flatMap { rid in store.notes.contains(where: { $0.id == rid }) ? rid : nil }) != nil
                    let activeBinder: NoteItem? = {
                        if let bid = activeBinderID, let b = store.notes.first(where: { $0.id == bid && $0.isBinder }) {
                            return b
                        }
                        if note.isBinder { return note }
                        return store.binderContaining(note.id)
                    }()
                    let noteBaseTopInset: CGFloat = noteFrame.minY <= 1 ? topToolbarHeight : 0
                    let showTopNoteBar = !hasPDF && (activeBinder != nil || hasReturnTarget)
                    let noteTopBarHeight: CGFloat = showTopNoteBar ? 54 : 0
                    let noteBottomBarHeight: CGFloat = hasPDF ? (62 + bottomInset) : 0
                    let adjustedNoteFrame = noteFrame
                    let sheetPointSize = hasPDF ? nil : note.paperSheetPointSize()
                    let canvasIdentity = "\(note.id.uuidString)-\(note.pdfDisplayMode.rawValue)-\(note.pdfDisplayMode == .paged ? note.pdfCurrentPage : -1)-\(note.paperSize?.rawValue ?? "u")-\(note.isLandscapePaper == true ? "L" : "P")"

                    NoteCanvasRepresentable(
                        noteID: note.id,
                        initialDrawing: store.activeNoteDrawing(for: note),
                        paperStyle: note.paperStyle,
                        isDarkPaper: effectiveIsDark && !note.hasPDF,
                        canvasHeight: sheetPointSize?.height ?? note.canvasHeight,
                        fixedPaperSize: sheetPointSize,
                        screenshot: store.screenshots[note.id],
                        pdfDocument: store.pdfDocuments[note.id],
                        pdfDisplayMode: note.pdfDisplayMode,
                        pdfCurrentPage: note.pdfCurrentPage,
                        pdfCanonicalWidth: note.pdfCanonicalWidth,
                        drawingPolicy: currentDrawingPolicy,
                        topContentInset: noteBaseTopInset + noteTopBarHeight,
                        isTransformMode: isTransformMode,
                        pasteRequestToken: pasteRequestToken,
                        lastConsumedPasteToken: lastConsumedPasteToken,
                        controller: splitCanvas,
                        onDrawingChange: { newDrawing in
                            store.setActiveNoteDrawing(newDrawing, for: note)
                        },
                        onExitTransform: {
                            isTransformMode = false
                            // 貼付せずに変形モードを抜けたら、完了待ちも破棄する（後の無関係な貼付で完了にしない）。
                            pendingPasteCompletion = nil
                        },
                        onClipboardUpdated: {
                            hasStrokeClipboard = StrokeClipboard.shared.hasContent
                        },
                        onPasteConsumed: { token in
                            if token > lastConsumedPasteToken {
                                lastConsumedPasteToken = token
                            }
                        },
                        onPasteCommitted: {
                            if let pending = pendingPasteCompletion {
                                pendingPasteCompletion = nil
                                let label = store.notes.first(where: { $0.id == pending.parentNoteID })?
                                    .pdfAssignmentItems?.first(where: { $0.id == pending.itemID })?.label
                                if store.markAssignmentDone(pending.itemID, for: pending.parentNoteID) {
                                    showToast("貼付しました。「\(label ?? "課題")」を完了にしました")
                                }
                            }
                        },
                        onPasteAborted: {
                            pendingPasteCompletion = nil
                        },
                        onCanonicalWidthEstablished: { width in
                            store.setPDFCanonicalWidth(width, for: note.id)
                        }
                    )
                    .id(canvasIdentity)
                    .frame(width: max(adjustedNoteFrame.width, 1), height: max(adjustedNoteFrame.height, 1))
                    .position(x: adjustedNoteFrame.midX, y: adjustedNoteFrame.midY)
                    .overlay(alignment: .bottomTrailing) {
                        if let sz = note.paperSize, sz != .unlimited {
                            Text("\(sz.title) \((note.isLandscapePaper == true) ? "横" : "縦")")
                                .font(.caption2.weight(.semibold))
                                .foregroundColor(.secondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(.ultraThinMaterial, in: Capsule())
                                .padding(.trailing, 12)
                                .padding(.bottom, noteBottomBarHeight + 10)
                                .allowsHitTesting(false)
                        }
                    }
                    .onChange(of: canvasIdentity) { _ in
                        if pendingPasteAfterSwitch {
                            pendingPasteAfterSwitch = false
                            isTransformMode = true
                            pasteRequestToken += 1
                        } else {
                            isTransformMode = false
                        }
                    }
                    .onAppear {
                        if noteFrame.width > 100 {
                            lastNotePaneWidth = noteFrame.width
                        }
                    }
                    .onChange(of: noteFrame.width) { newW in
                        if newW > 100 {
                            lastNotePaneWidth = newW
                        }
                    }

                    if hasPDF {
                        notePDFControlBar(note: note, bottomInset: bottomInset)
                            .frame(width: max(noteFrame.width, 1), height: noteBottomBarHeight)
                            .position(x: noteFrame.midX, y: noteFrame.maxY - noteBottomBarHeight / 2)
                    } else if let binder = activeBinder {
                        binderControlBar(binder: binder, currentSheet: note)
                            .frame(width: max(noteFrame.width, 1), height: noteTopBarHeight)
                            .position(x: noteFrame.midX, y: noteFrame.minY + noteBaseTopInset + noteTopBarHeight / 2)
                    } else if let returnID = note.returnNoteID,
                              store.notes.contains(where: { $0.id == returnID }) {
                        scratchpadControlBar(note: note, returnID: returnID)
                            .frame(width: max(noteFrame.width, 1), height: noteTopBarHeight)
                            .position(x: noteFrame.midX, y: noteFrame.minY + noteBaseTopInset + noteTopBarHeight / 2)
                    }
                } else {
                    VStack(spacing: 14) {
                        Image(systemName: "books.vertical")
                            .font(.system(size: 38, weight: .light))
                            .foregroundColor(.secondary)
                        Text("ノートが選択されていません")
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.secondary)
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                showLibrary = true
                            }
                        } label: {
                            Label("ライブラリを開く", systemImage: "square.grid.2x2")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Color.accentColor, in: Capsule())
                                .foregroundColor(.white)
                        }
                        .buttonStyle(SVPTapButtonStyle())
                    }
                    .frame(width: max(noteFrame.width, 1), height: max(noteFrame.height, 1))
                    .position(x: noteFrame.midX, y: noteFrame.midY)
                }
                if currentMode == .split {
                    splitDivider(size: size, isLandscape: layout.isLandscape, ratio: layout.ratio)
                }
            }
        }
        .coordinateSpace(name: "workspace")
        .clipped()
    }

    private func splitDivider(size: CGSize, isLandscape: Bool, ratio: CGFloat) -> some View {
        let x = size.width * ratio
        let y = size.height * ratio
        return Group {
            if isLandscape {
                ZStack {
                    Rectangle()
                        .fill(Color(uiColor: .separator))
                        .frame(width: 1, height: size.height)
                    Capsule()
                        .fill(Color(uiColor: .secondaryLabel).opacity(0.5))
                        .frame(width: 4, height: 44)
                }
                .frame(width: 26, height: size.height)
                .contentShape(Rectangle())
                .position(x: x, y: size.height / 2)
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("workspace"))
                        .onChanged { value in
                            let newRatio = Double(value.location.x / max(size.width, 1))
                            splitRatio = min(max(newRatio, 0.25), 0.75)
                        }
                )
            } else {
                ZStack {
                    Rectangle()
                        .fill(Color(uiColor: .separator))
                        .frame(width: size.width, height: 1)
                    Capsule()
                        .fill(Color(uiColor: .secondaryLabel).opacity(0.5))
                        .frame(width: 44, height: 4)
                }
                .frame(width: size.width, height: 26)
                .contentShape(Rectangle())
                .position(x: size.width / 2, y: y)
                .gesture(
                    DragGesture(minimumDistance: 1, coordinateSpace: .named("workspace"))
                        .onChanged { value in
                            let newRatio = Double(value.location.y / max(size.height, 1))
                            splitRatio = min(max(newRatio, 0.25), 0.75)
                        }
                )
            }
        }
    }

    // MARK: 小問スライドビューア用ネイティブ操作バー（上部=教材に戻る / 下部=大きめ操作ボタン）

    private var popupTopBar: some View {
        SVPGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    webModel.closePopup()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.backward")
                            .font(.subheadline.weight(.bold))
                        Text("教材に戻る")
                            .font(.subheadline.weight(.bold))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .foregroundColor(.primary)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .svpGlassCapsule(interactive: true)
                    .contentShape(Capsule())
                }
                .buttonStyle(SVPTapButtonStyle())

                if !webModel.pageTitle.isEmpty {
                    Text(webModel.pageTitle)
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 14)
                        .frame(height: 44)
                        .svpGlassCapsule(interactive: false)
                }

                Spacer(minLength: 6)
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            barGlassBackdrop(isDark: effectiveIsDark, includeTopSafeArea: false, showBottomHairline: true)
        }
    }

    private var slideTopBar: some View {
        SVPGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                // ① 左側ナビカプセル（この問題が載っている教材ページへ移動）
                if webModel.hasPopup {
                    HStack(spacing: 2) {
                        Button {
                            webModel.jumpToCurrentSlideTextbookPage()
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "book.pages")
                                    .font(.subheadline.weight(.semibold))
                                Text(webModel.currentSlideTextbookPage > 0 ? "P\(webModel.currentSlideTextbookPage) へ" : "問題のページへ")
                                    .font(.subheadline.weight(.bold))
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .foregroundColor(.primary)
                            .padding(.horizontal, 12)
                            .frame(height: 36)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel(webModel.currentSlideTextbookPage > 0 ? "教材の \(webModel.currentSlideTextbookPage) ページを開く" : "この問題がある教材ページを開く")
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 44)
                    .svpGlassCapsule()
                }

                Spacer(minLength: 6)

                // ② 右側アクションカプセル（コンテンツ ｜ タイマー）
                if webModel.hasSlideContents || !webModel.slideTimerText.isEmpty {
                    HStack(spacing: 2) {
                        if webModel.hasSlideContents {
                            Button {
                                webModel.openSlideContentsMenu()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: "play.rectangle.on.rectangle")
                                        .font(.subheadline.weight(.semibold))
                                    Text("コンテンツ")
                                        .font(.subheadline.weight(.bold))
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .foregroundColor(webModel.showSlideContentsMenu ? .white : .primary)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .background(
                                    webModel.showSlideContentsMenu ? Color.accentColor : Color.clear,
                                    in: Capsule()
                                )
                                .contentShape(Capsule())
                            }
                            .buttonStyle(SVPTapButtonStyle())
                            .popover(
                                isPresented: $webModel.showSlideContentsMenu,
                                attachmentAnchor: .rect(.bounds),
                                arrowEdge: .top
                            ) {
                                slideContentsPopover
                            }
                        }

                        if !webModel.slideTimerText.isEmpty {
                            Button {
                                webModel.toggleSlideTimer()
                            } label: {
                                HStack(spacing: 5) {
                                    Image(systemName: webModel.isSlideTimerPaused ? "play.fill" : "pause.fill")
                                        .font(.caption.weight(.bold))
                                    Text(webModel.slideTimerText)
                                        .font(.system(.subheadline, design: .monospaced).weight(.bold))
                                        .fixedSize(horizontal: true, vertical: false)
                                }
                                .foregroundColor(webModel.isSlideTimerPaused ? .orange : .primary)
                                .padding(.horizontal, 12)
                                .frame(height: 36)
                                .contentShape(Capsule())
                            }
                            .buttonStyle(SVPTapButtonStyle())
                            .accessibilityLabel(webModel.isSlideTimerPaused ? "タイマーを再開" : "タイマーを一時停止")
                        }
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 44)
                    .svpGlassCapsule()
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            barGlassBackdrop(isDark: effectiveIsDark, includeTopSafeArea: false, showBottomHairline: true)
        }
    }

    private var slideContentsPopover: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("コンテンツ")
                    .font(.subheadline.weight(.bold))
                    .foregroundColor(.secondary)
                Spacer()
                if webModel.isLoadingSlideContents {
                    ProgressView()
                        .scaleEffect(0.8)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if webModel.isLoadingSlideContents && webModel.slideContentsLinks.isEmpty {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("読み込み中...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .center)
                .padding(.vertical, 20)
            } else if let err = webModel.slideContentsError, webModel.slideContentsLinks.isEmpty {
                Text(err)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(18)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(webModel.slideContentsLinks.enumerated()), id: \.element.id) { index, item in
                            Button {
                                webModel.selectSlideContentLink(item)
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: item.title.contains("動画") ? "play.circle.fill" : "doc.text.fill")
                                        .font(.title3)
                                        .foregroundColor(item.title.contains("動画") ? .accentColor : .secondary)
                                    Text(item.title)
                                        .font(.subheadline.weight(.medium))
                                        .foregroundColor(.primary)
                                        .multilineTextAlignment(.leading)
                                    Spacer(minLength: 8)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundColor(.secondary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)

                            if index < webModel.slideContentsLinks.count - 1 {
                                Divider()
                                    .padding(.leading, 44)
                            }
                        }
                    }
                }
                .frame(maxHeight: 340)
            }
        }
        .frame(minWidth: 280, maxWidth: 360)
        .background(effectiveIsDark ? svpKeynoteDarkBg : svpStudioLightBg)
    }

    private func bookControlBar(bottomInset: CGFloat) -> some View {
        SVPGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                // ① ページ送り（コンパクト独立カプセル）
                HStack(spacing: 2) {
                    Button {
                        webModel.slidePrev()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(width: 42, height: 38)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("前のページ")

                    Button {
                        webModel.slideNext()
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .frame(width: 42, height: 38)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("次のページ")
                }
                .padding(.horizontal, 4)
                .frame(height: 46)
                .svpGlassCapsule()

                // ② 目次（独立ガラスカプセル）
                Button {
                    webModel.openTableOfContents()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "list.bullet")
                            .font(.subheadline.weight(.semibold))
                        Text("目次")
                            .font(.subheadline.weight(.bold))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .svpGlassCapsule(interactive: true)
                    .foregroundColor(.primary)
                    .contentShape(Capsule())
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("目次を開く")

                // ③ 本棚（独立ガラスカプセル）
                Button {
                    webModel.openHome()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "books.vertical")
                            .font(.subheadline.weight(.semibold))
                        Text("本棚")
                            .font(.subheadline.weight(.bold))
                            .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 46)
                    .svpGlassCapsule(interactive: true)
                    .foregroundColor(.primary)
                    .contentShape(Capsule())
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("本棚を開く（教材切替）")

                if !isStandaloneWebOnly {
                    Spacer(minLength: 4)

                    // ④ ルーズリーフ / 元のノート（独立インタラクティブガラス）
                    Button {
                        openScratchpadFromCurrentNote()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: store.selectedNote?.isScratchpad == true ? "arrow.uturn.backward" : "note.text")
                                .font(.subheadline.weight(.bold))
                            Text(store.selectedNote?.isScratchpad == true ? "元のノート" : "ルーズリーフ")
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 46)
                        .svpGlassCapsule(tint: store.selectedNote?.isScratchpad == true ? .accentColor : nil, interactive: true)
                        .foregroundColor(store.selectedNote?.isScratchpad == true ? .white : .primary)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel(store.selectedNote?.isScratchpad == true ? "元のノートに戻る" : "ルーズリーフを開く")
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8 + bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .svpGlassBar()
    }

    private func slideControlBar(bottomInset: CGFloat) -> some View {
        SVPGlassContainer(spacing: 8) {
            HStack(spacing: 8) {
                // ① 前へ ｜ 目次 ｜ 次へ を 1 カプセルに結合
                HStack(spacing: 0) {
                    Button {
                        webModel.slidePrev()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.body.weight(.semibold))
                            .frame(width: 40, height: 38)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("前の問題")

                    Button {
                        webModel.openTableOfContents()
                    } label: {
                        Image(systemName: "list.bullet")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 40, height: 38)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("目次を開く")

                    Button {
                        webModel.slideNext()
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.body.weight(.semibold))
                            .frame(width: 40, height: 38)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("次の問題")
                }
                .padding(.horizontal, 4)
                .frame(height: 46)
                .svpGlassCapsule()

                // ② 本棚（独立丸ガラス）
                Button {
                    webModel.openHome()
                } label: {
                    Image(systemName: "books.vertical")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 46, height: 46)
                        .svpGlassCapsule(interactive: true)
                        .foregroundColor(.primary)
                        .contentShape(Circle())
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("本棚を開く（教材切替）")

                // ③ 指針 ｜ 答 ｜ 詳解 を 1 カプセルに結合
                HStack(spacing: 2) {
                    slideTabButton(label: "指針", icon: "lightbulb.fill")
                    slideTabButton(label: "答", icon: "checkmark.circle.fill")
                    slideTabButton(label: "詳解", icon: "doc.text.magnifyingglass")
                }
                .padding(4)
                .frame(height: 46)
                .svpGlassCapsule()

                // ④ パネル閉じる（独立丸ガラス）
                Button {
                    webModel.closeSlideDrawer()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.body.weight(.semibold))
                        .frame(width: 46, height: 46)
                        .svpGlassCapsule(interactive: true)
                        .foregroundColor(.secondary)
                        .contentShape(Circle())
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("解答パネルを閉じる")
            }
        }
        .padding(.horizontal, 10)
        .padding(.top, 8)
        .padding(.bottom, 8 + bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .svpGlassBar()
    }

    private func slideTabButton(label: String, icon: String) -> some View {
        let isAvailable = webModel.availableSlideTabs.isEmpty || webModel.availableSlideTabs.contains(label)
        let isActive = isAvailable && (webModel.activeSlideTab == label)
        return Button {
            webModel.clickSlideTab(label)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.semibold))
                Text(label)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .frame(maxWidth: .infinity, minHeight: 38)
            .background(
                isActive ? Color.accentColor : Color.clear,
                in: Capsule()
            )
            .foregroundColor(isActive ? .white : (isAvailable ? .primary : .secondary))
            .opacity(isAvailable ? 1.0 : 0.35)
            .contentShape(Capsule())
        }
        .buttonStyle(SVPTapButtonStyle())
        .disabled(!isAvailable)
    }

    // MARK: アクション

    private func addCanvasSpace() {
        guard let id = store.selectedNoteID else { return }
        store.addCanvasHeight(for: id)
    }

    private func pasteSnapshot() {
        guard let id = store.selectedNoteID else { return }
        webModel.captureSnapshot { image in
            guard let image = image else { return }
            store.attachScreenshot(image, for: id)
        }
    }

    private func removeScreenshot() {
        guard let id = store.selectedNoteID else { return }
        store.removeScreenshot(for: id)
    }

    private func binderControlBar(binder: NoteItem, currentSheet: NoteItem) -> some View {
        let sheets = store.binderSheets(for: binder.id)
        let currentIndex = sheets.firstIndex(where: { $0.id == currentSheet.id }) ?? 0
        let canPrev = currentIndex > 0
        let canNext = currentIndex + 1 < sheets.count

        return HStack(spacing: 8) {
            // 前後シート移動
            HStack(spacing: 2) {
                Button {
                    guard canPrev else { return }
                    let target = sheets[currentIndex - 1].id
                    activeBinderID = binder.id
                    preserveWorkspaceOnNextSelect = true
                    store.select(target)
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 36)
                        .foregroundColor(canPrev ? .primary : .secondary)
                        .opacity(canPrev ? 1 : 0.35)
                        .contentShape(Circle())
                }
                .buttonStyle(SVPTapButtonStyle())
                .disabled(!canPrev)

                Text("\(sheets.isEmpty ? 0 : currentIndex + 1)/\(sheets.count)")
                    .font(.caption.weight(.bold).monospacedDigit())
                    .foregroundColor(.primary)
                    .padding(.horizontal, 4)

                Button {
                    guard canNext else { return }
                    let target = sheets[currentIndex + 1].id
                    activeBinderID = binder.id
                    preserveWorkspaceOnNextSelect = true
                    store.select(target)
                } label: {
                    Image(systemName: "chevron.right")
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 36)
                        .foregroundColor(canNext ? .primary : .secondary)
                        .opacity(canNext ? 1 : 0.35)
                        .contentShape(Circle())
                }
                .buttonStyle(SVPTapButtonStyle())
                .disabled(!canNext)
            }
            .padding(.horizontal, 4)
            .frame(height: 40)
            .svpGlassCapsule()

            // シート番号 / タイトル横スクロール
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(Array(sheets.enumerated()), id: \.element.id) { idx, sheet in
                        let isActive = sheet.id == currentSheet.id
                        Button {
                            activeBinderID = binder.id
                            preserveWorkspaceOnNextSelect = true
                            store.select(sheet.id)
                        } label: {
                            Text("\(idx + 1). \(sheet.title)")
                                .font(.caption.weight(isActive ? .bold : .medium))
                                .lineLimit(1)
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(
                                    isActive ? Color.teal : Color.clear,
                                    in: Capsule()
                                )
                                .foregroundColor(isActive ? .white : .primary)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                    }
                }
                .padding(.horizontal, 6)
            }
            .frame(height: 40)
            .svpGlassCapsule()

            // シート追加（ガラス装飾を label 内側に置き、タップ領域を 100% ネイティブ維持）
            Button {
                let style = currentSheet.paperStyle
                let size = currentSheet.paperSize ?? .a4
                let land = currentSheet.isLandscapePaper ?? false
                let keptMode = mode
                if let newID = store.addSheet(to: binder.id, paperStyle: style, paperSize: size, isLandscape: land) {
                    store.setWorkspaceMode(keptMode, for: newID)
                    activeBinderID = binder.id
                    preserveWorkspaceOnNextSelect = true
                    store.select(newID)
                    showToast("シートを追加しました")
                }
            } label: {
                Image(systemName: "plus")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.teal)
                    .frame(width: 40, height: 40)
                    .svpGlassCircle(interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(SVPTapButtonStyle())
            .accessibilityLabel("シートを追加")

            // バインダー管理（item ベース sheet で確実に開く）
            Button {
                activeBinderID = binder.id
                presentedBinderManager = BinderManagerTarget(id: binder.id)
            } label: {
                Image(systemName: "list.bullet")
                    .font(.body.weight(.semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .svpGlassCircle(interactive: true)
                    .contentShape(Circle())
            }
            .buttonStyle(SVPTapButtonStyle())
            .accessibilityLabel("バインダーを管理")
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            barGlassBackdrop(isDark: effectiveIsDark, includeTopSafeArea: false, showBottomHairline: true)
        }
    }

    /// PDFの表示モード（連続 / 手動）を切り替える。切り替え前に現在の書き込みを保存する。
    private func applyPDFDisplayMode(_ mode: PDFDisplayMode, for note: NoteItem) {
        guard note.pdfDisplayMode != mode else { return }
        if let live = splitCanvas.canvasView?.drawing {
            store.setActiveNoteDrawing(live, for: note)
        }
        let fallbackW = max(note.pdfCanonicalWidth ?? lastNotePaneWidth, 240)
        store.setPDFDisplayMode(mode, for: note.id, fallbackWidth: fallbackW)
    }

    private func notePDFControlBar(note: NoteItem, bottomInset: CGFloat) -> some View {
        SVPGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                if note.pdfDisplayMode == .paged {
                    // ② ページ送り統合カプセル（‹ 1 / 12 ›）— 左端寄せ（手前の Spacer を置かず、後ろの Spacer だけ残す）
                    HStack(spacing: 2) {
                        Button {
                            store.prevPDFPage(for: note.id)
                        } label: {
                            Image(systemName: "chevron.left")
                                .font(.body.weight(.semibold))
                                .frame(width: 42, height: 38)
                                .foregroundColor(.primary)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .disabled(note.pdfCurrentPage <= 0)
                        .opacity(note.pdfCurrentPage <= 0 ? 0.35 : 1.0)

                        Text("\(note.pdfCurrentPage + 1) / \(note.pdfPageCount)")
                            .font(.system(.subheadline, design: .monospaced).weight(.bold))
                            .foregroundColor(.primary)
                            .frame(minWidth: 58)

                        Button {
                            store.nextPDFPage(for: note.id)
                        } label: {
                            Image(systemName: "chevron.right")
                                .font(.body.weight(.semibold))
                                .frame(width: 42, height: 38)
                                .foregroundColor(.primary)
                                .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .disabled(note.pdfCurrentPage >= note.pdfPageCount - 1)
                        .opacity(note.pdfCurrentPage >= note.pdfPageCount - 1 ? 0.35 : 1.0)
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 46)
                    .svpGlassCapsule()
                    Spacer(minLength: 4)
                } else {
                    Text("\(note.pdfTitle ?? "PDF") · 全\(note.pdfPageCount)ページ")
                        .font(.caption.weight(.medium))
                        .foregroundColor(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 4)
                }

                // ③ 課題リスト（PDF から問題番号抽出 → 1タップで解く）＆ 次の問題ボタン
                let assignItems = note.pdfAssignmentItems ?? []
                let assignTitle: String = {
                    guard !assignItems.isEmpty else { return "課題" }
                    let done = assignItems.filter(\.isDone).count
                    return "\(done)/\(assignItems.count)"
                }()
                let nextPDFTarget: AssignmentItem? = {
                    guard !assignItems.isEmpty else { return nil }
                    if let aid = activeAssignmentID,
                       let idx = assignItems.firstIndex(where: { $0.id == aid }),
                       idx + 1 < assignItems.count {
                        return assignItems[idx + 1]
                    }
                    return assignItems.first(where: { !$0.isDone })
                }()
                HStack(spacing: 2) {
                    Button {
                        showAssignmentSheet = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "checklist")
                                .font(.subheadline.weight(.semibold))
                            Text(assignTitle)
                                .font(.subheadline.weight(.bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(!assignItems.isEmpty ? .accentColor : .primary)
                        .padding(.horizontal, 12)
                        .frame(height: 38)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())

                    if let nextItem = nextPDFTarget {
                        let shouldOpenNextInScratchpad: Bool = {
                            guard let ctx = lastScratchpadReturnContext, ctx.parentNoteID == note.id else { return false }
                            if let ctxItemID = ctx.assignmentItemID, let aid = activeAssignmentID {
                                return ctxItemID == aid
                            }
                            return true
                        }()
                        Button {
                            jumpToAssignmentItem(
                                nextItem,
                                parentNoteID: note.id,
                                openInScratchpad: shouldOpenNextInScratchpad
                            )
                        } label: {
                            HStack(spacing: 3) {
                                Text("次")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 9)
                            .frame(height: 32)
                            .background(Color.accentColor, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .padding(.trailing, 4)
                        .accessibilityLabel(shouldOpenNextInScratchpad ? "次の問題 \(nextItem.label) のルーズリーフへ移動" : "次の問題 \(nextItem.label) へ移動")
                    }
                }
                .padding(.horizontal, nextPDFTarget == nil ? 0 : 4)
                .frame(height: 46)
                .svpGlassCapsule()

                // ④ メニュー丸ガラス
                Menu {
                    Picker("ページ表示", selection: Binding(
                        get: { note.pdfDisplayMode },
                        set: { applyPDFDisplayMode($0, for: note) }
                    )) {
                        ForEach(PDFDisplayMode.allCases) { m in
                            Text(m.title).tag(m)
                        }
                    }
                    Divider()
                    Button {
                        showAssignmentSheet = true
                    } label: {
                        Label("課題リストを開く", systemImage: "checklist")
                    }
                    Button {
                        exportCurrentNotePDF()
                    } label: {
                        Label("PDF を書き出し", systemImage: "square.and.arrow.up")
                    }
                    Divider()
                    Button {
                        showPDFImporter = true
                    } label: {
                        Label("別の PDF に変更", systemImage: "doc.badge.plus")
                    }
                    Button(role: .destructive) {
                        store.removePDF(for: note.id)
                    } label: {
                        Label("PDF を外す", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.primary)
                        .frame(width: 46, height: 46)
                        .svpGlassCapsule()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8 + bottomInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .environment(\.colorScheme, .light)
        .svpGlassBar()
    }

    private func showToast(_ msg: String) {
        withAnimation(.easeInOut(duration: 0.2)) {
            aiToastMessage = msg
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
            if aiToastMessage == msg {
                withAnimation(.easeInOut(duration: 0.25)) {
                    aiToastMessage = nil
                }
            }
        }
    }

    private func copyAllStrokesFromCurrentNote() {
        guard let note = store.selectedNote else { return }
        store.flush()
        let drawing = store.activeNoteDrawing(for: note)
        let count = StrokeClipboard.copyAll(from: drawing)
        if count > 0 {
            hasStrokeClipboard = true
            showToast("全コピーしました！ 貼る先で「貼付」→ 枠をドラッグ")
        } else {
            showToast("このノートにコピーできる書き込みがありません")
        }
    }

    /// 保存済みキャッシュ（linkedProblemTitle / linkedSlideURL）がこの問題番号と矛盾していないか検証する
    private func isTrustedCachedLink(for item: AssignmentItem) -> Bool {
        guard let num = item.numberPart.isEmpty ? nil : item.numberPart else { return true }
        if let title = item.linkedProblemTitle, !title.isEmpty {
            let normTitle = PDFAssignmentExtractor.normalizeCompact(title)
            let normNum = PDFAssignmentExtractor.normalizeCompact(num)
            if !normTitle.contains(normNum) {
                return false
            }
        }
        return true
    }

    // MARK: 未完了の課題からの教材連携待機（タイムアウト・再試行上限付き）

    /// 教材が開かれるのを待つ待機を開始する。教材が開かれないまま無限に待たないよう、
    /// 20秒でタイムアウトしてエラーを出し、同じ課題への再試行は最大2回までにする。
    /// 待機を開始できた場合は true、再試行上限を超えて待機しなかった場合は false を返す。
    private func setPendingAutoAssignment(_ item: AssignmentItem, parentNoteID: UUID, countAsAttempt: Bool = true) -> Bool {
        if pendingAutoAssignment?.item.id != item.id {
            pendingAutoAssignmentAttempts = 0
        }
        if countAsAttempt {
            pendingAutoAssignmentAttempts += 1
            guard pendingAutoAssignmentAttempts <= 2 else {
                pendingAutoAssignment = nil
                pendingAutoAssignmentAttempts = 0
                showToast("教材を開けませんでした。右画面で教材を開いてからもう一度お試しください")
                return false
            }
        }
        pendingAutoAssignment = (item: item, parentNoteID: parentNoteID)
        pendingAutoAssignmentToken &+= 1
        let token = pendingAutoAssignmentToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 20) {
            guard self.pendingAutoAssignmentToken == token,
                  self.pendingAutoAssignment?.item.id == item.id else { return }
            self.pendingAutoAssignment = nil
            self.pendingAutoAssignmentAttempts = 0
            self.webModel.stopLoading()
            self.showToast("教材を開けませんでした。右画面で教材を開いてからもう一度お試しください")
        }
        return true
    }

    /// 待機を解除し、再試行回数もリセットする（教材が開けた・別操作に移ったとき用）。
    private func clearPendingAutoAssignment() {
        pendingAutoAssignment = nil
        pendingAutoAssignmentAttempts = 0
    }

    private func syncTextbookForAssignmentItem(_ item: AssignmentItem, parentNoteID: UUID) {
        textbookSyncToken &+= 1
        let syncToken = textbookSyncToken
        let allItems = store.notes.first(where: { $0.id == parentNoteID })?.pdfAssignmentItems ?? []
        let trustedCache = isTrustedCachedLink(for: item)

        // キャッシュが明らかに別の問題と紐づいている場合は自動破棄して再検索する
        if !trustedCache {
            store.updateAssignmentLink(
                itemID: item.id,
                in: parentNoteID,
                textbookPage: nil,
                slideURL: nil,
                problemTitle: nil,
                clearExisting: true
            )
        } else {
            if let savedURL = item.linkedSlideURL, !savedURL.isEmpty {
                webModel.openLinkedTextbook(
                    pageNum: item.linkedTextbookPage,
                    slideURL: savedURL,
                    title: item.linkedProblemTitle ?? item.label
                )
                return
            }
            if let savedPage = item.linkedTextbookPage, savedPage > 0 {
                webModel.openLinkedTextbook(pageNum: savedPage, slideURL: nil, title: item.linkedProblemTitle ?? item.label)
                return
            }
        }

        // まだ教材を開いていない場合は検索エラーを出さず待機する（ページ送り操作では再試行回数を消費しない）
        guard webModel.hasTextbookParams else {
            _ = setPendingAutoAssignment(item, parentNoteID: parentNoteID, countAsAttempt: false)
            return
        }

        webModel.searchProblemNumber(item.searchQuery) { hits, errMsg in
            // 途中でさらに別の問題へ切り替わっていたら古い結果を捨てる
            guard self.textbookSyncToken == syncToken else { return }
            if hits.isEmpty {
                if let err = errMsg, err.contains("教材ID") {
                    _ = self.setPendingAutoAssignment(item, parentNoteID: parentNoteID)
                    return
                }
                self.showToast("「\(item.label)」が見つかりませんでした")
                return
            }
            let result = AssignmentMatcher.rankCandidates(item: item, allItems: allItems, hits: hits)
            if let best = result.best {
                let isSyntheticDirect = (best.pageNum == 0 && best.pageLabel == "直リンク")
                if !isSyntheticDirect {
                    self.store.updateAssignmentLink(
                        itemID: item.id,
                        in: parentNoteID,
                        textbookPage: best.pageNum > 0 ? best.pageNum : nil,
                        slideURL: best.slideURL.isEmpty ? nil : best.slideURL,
                        problemTitle: best.title
                    )
                }
                self.webModel.selectSearchHit(best, preferPaper: false)
                return
            }
            // 同点候補のときは誤ったページ番号（例: 別単元の P94）へ自動ジャンプせず、候補選択を案内する
            self.showToast("「\(item.label)」の候補が \(result.ranked.count) 件あります（課題リストから選んでください）")
        }
    }

    private func jumpToAssignmentItem(_ item: AssignmentItem, parentNoteID: UUID, openInScratchpad: Bool) {
        guard let parentNote = store.notes.first(where: { $0.id == parentNoteID }) else { return }
        let allItems = parentNote.pdfAssignmentItems ?? []
        store.flush()
        activeAssignmentID = item.id
        store.setPDFPage(item.pdfPageIndex, for: parentNoteID)

        if openInScratchpad {
            let preservedMode: WorkspaceMode = (mode == .overlay) ? .split : mode
            if mode == .overlay {
                modeRaw = WorkspaceMode.split.rawValue
            }
            if parentNote.hasPDF && !allItems.isEmpty {
                _ = store.ensureAssignmentSheets(
                    for: parentNoteID,
                    paperStyle: .grid,
                    paperSize: .a4,
                    isLandscape: false,
                    workspaceMode: preservedMode
                )
            }
            preserveWorkspaceOnNextSelect = true
            let leafID = store.openOrCreateScratchpad(
                for: parentNoteID,
                assignmentItemID: item.id,
                label: item.label,
                paperStyle: store.preferredScratchpadPaperStyle
            )
            store.setWorkspaceMode(preservedMode, for: leafID)
        } else {
            lastScratchpadReturnContext = nil
            store.select(parentNoteID)
        }

        if let savedURL = item.linkedSlideURL, !savedURL.isEmpty {
            clearPendingAutoAssignment()
            webModel.openLinkedTextbook(
                pageNum: item.linkedTextbookPage,
                slideURL: savedURL,
                title: item.linkedProblemTitle ?? item.label
            )
            let pLabel = (item.linkedTextbookPage ?? 0) > 0 ? "（P\(item.linkedTextbookPage!)）" : ""
            showToast(openInScratchpad ? "\(item.label)\(pLabel) のルーズリーフ" : "\(item.label)\(pLabel) を開きました")
            return
        }

        // 未完了の課題から開いた直後など、まだ教材が開かれていない場合はエラートーストを出さずに連携待機する
        // （待機は20秒でタイムアウトし、再試行は最大2回まで。教材が開けなければエラーを出す）
        if !webModel.hasTextbookParams {
            guard setPendingAutoAssignment(item, parentNoteID: parentNoteID) else { return }
            if let src = parentNote.sourceURL,
               !src.isEmpty,
               let comps = URLComponents(string: src),
               let qItems = comps.queryItems,
               !(qItems.first(where: { $0.name == "sub" })?.value ?? "").isEmpty,
               !(qItems.first(where: { $0.name == "id" })?.value ?? "").isEmpty {
                webModel.loadURLString(src)
                showToast("教材を読み込んで「\(item.label)」を開きます…")
            } else {
                showToast("教材を選ぶと「\(item.label)」を自動で開きます")
            }
            return
        }

        clearPendingAutoAssignment()
        webModel.searchProblemNumber(item.searchQuery) { hits, errMsg in
            if hits.isEmpty {
                if let err = errMsg, err.contains("教材ID") {
                    if self.setPendingAutoAssignment(item, parentNoteID: parentNoteID) {
                        self.showToast("教材を選ぶと「\(item.label)」を自動で開きます")
                    }
                    return
                }
                let fallback = errMsg ?? "「\(item.label)」が見つかりませんでした（右画面の教材をご確認ください）"
                self.showToast(fallback)
                return
            }
            let result = AssignmentMatcher.rankCandidates(item: item, allItems: allItems, hits: hits)
            if let best = result.best {
                let isSyntheticDirect = (best.pageNum == 0 && best.pageLabel == "直リンク")
                if !isSyntheticDirect {
                    self.store.updateAssignmentLink(
                        itemID: item.id,
                        in: parentNoteID,
                        textbookPage: best.pageNum > 0 ? best.pageNum : nil,
                        slideURL: best.slideURL.isEmpty ? nil : best.slideURL,
                        problemTitle: best.title
                    )
                }
                self.webModel.selectSearchHit(best, preferPaper: false)
                let chapSuffix = best.snippet.isEmpty ? "" : "（\(best.snippet)）"
                if openInScratchpad {
                    self.showToast("\(best.title)\(chapSuffix) のルーズリーフ")
                } else {
                    self.showToast("\(best.title)\(chapSuffix) を開きました")
                }
            } else {
                // 同点候補が複数あるときは課題リストを開いて選択できるようにする
                self.showToast("「\(item.label)」に複数候補があります。一覧から選んでください")
                self.showAssignmentSheet = true
            }
        }
    }

    private func markReturnedFromScratchpad(_ scratchpad: NoteItem, to parentID: UUID) {
        let linkedItemID = scratchpad.assignmentItemID
            ?? activeAssignmentID
            ?? store.linkedAssignment(for: scratchpad.id)?.item.id
        if let itemID = linkedItemID,
           store.notes.first(where: { $0.id == parentID })?.pdfAssignmentItems?.contains(where: { $0.id == itemID }) == true {
            activeAssignmentID = itemID
            lastScratchpadReturnContext = (parentNoteID: parentID, assignmentItemID: itemID)
        } else {
            lastScratchpadReturnContext = (parentNoteID: parentID, assignmentItemID: nil)
        }
    }

    private func openScratchpadFromCurrentNote() {
        guard let current = store.selectedNote else { return }
        if let returnID = current.returnNoteID,
           store.notes.contains(where: { $0.id == returnID }) {
            store.flush()
            pendingPasteAfterSwitch = false
            preserveWorkspaceOnNextSelect = true
            markReturnedFromScratchpad(current, to: returnID)
            store.select(returnID)
            return
        }
        // 現在の表示モード（スプリット等）を維持し、重ね書きの場合のみスプリットに切り替える
        let preservedMode: WorkspaceMode = (mode == .overlay) ? .split : mode
        if mode == .overlay {
            modeRaw = WorkspaceMode.split.rawValue
        }
        preserveWorkspaceOnNextSelect = true
        // ノート内ルーズリーフは直前の設定を引き継ぎ、履歴がなければ無地から始める。
        let targetStyle: PaperStyle = store.preferredScratchpadPaperStyle
        if current.hasPDF && !(current.pdfAssignmentItems ?? []).isEmpty {
            _ = store.ensureAssignmentSheets(
                for: current.id,
                paperStyle: targetStyle,
                paperSize: .a4,
                isLandscape: false,
                workspaceMode: preservedMode
            )
        }
        if current.hasPDF,
           let aid = activeAssignmentID,
           let item = current.pdfAssignmentItems?.first(where: { $0.id == aid }) {
            store.openOrCreateScratchpad(
                for: current.id,
                assignmentItemID: item.id,
                label: item.label,
                paperStyle: targetStyle
            )
            store.setWorkspaceMode(preservedMode, for: store.selectedNoteID)
            showToast("\(item.label) のルーズリーフを開きました")
        } else if current.hasPDF, let firstItem = current.pdfAssignmentItems?.first {
            activeAssignmentID = firstItem.id
            store.openOrCreateScratchpad(
                for: current.id,
                assignmentItemID: firstItem.id,
                label: firstItem.label,
                paperStyle: targetStyle
            )
            store.setWorkspaceMode(preservedMode, for: store.selectedNoteID)
            showToast("\(firstItem.label) のルーズリーフを開きました")
        } else {
            store.openOrCreateScratchpad(for: current.id, paperStyle: targetStyle)
            store.setWorkspaceMode(preservedMode, for: store.selectedNoteID)
            showToast("ルーズリーフを開きました（書き終わったら「元へ貼付」）")
        }
    }

    private func pasteScratchpadIntoReturnNote(note: NoteItem, returnID: UUID) {
        store.flush()
        let drawing = store.activeNoteDrawing(for: note)
        let count = StrokeClipboard.copyAll(from: drawing)
        guard count > 0 else {
            showToast("ルーズリーフにコピーする書き込みがありません")
            return
        }
        hasStrokeClipboard = true
        pendingPasteAfterSwitch = true
        // 貼付が確定したら、このルーズリーフに紐づく課題を完了にする。
        // コピーに失敗した場合はここに来ないので、完了にもならない。
        let linkedItemID = note.assignmentItemID
            ?? activeAssignmentID
            ?? store.linkedAssignment(for: note.id)?.item.id
        if let itemID = linkedItemID,
           store.notes.first(where: { $0.id == returnID })?.pdfAssignmentItems?.contains(where: { $0.id == itemID }) == true {
            pendingPasteCompletion = (itemID: itemID, parentNoteID: returnID)
        } else {
            pendingPasteCompletion = nil
        }
        markReturnedFromScratchpad(note, to: returnID)
        store.select(returnID)
        showToast("貼る範囲をドラッグして離してください")
    }

    private func scratchpadControlBar(note: NoteItem, returnID: UUID) -> some View {
        let returnNote = store.notes.first(where: { $0.id == returnID })
        let returnTitle = returnNote?.title ?? "元のノート"
        let hasParentPDF = returnNote?.hasPDF == true
        let assignItems = returnNote?.pdfAssignmentItems ?? []
        let activeID = note.assignmentItemID ?? activeAssignmentID
        let activeIndex: Int? = {
            guard hasParentPDF, let aid = activeID else { return nil }
            return assignItems.firstIndex(where: { $0.id == aid })
        }()
        let activeItem: AssignmentItem? = activeIndex.map { assignItems[$0] }
        let assignLabel: String = {
            if assignItems.isEmpty { return "課題" }
            return "\(assignItems.filter(\.isDone).count)/\(assignItems.count)"
        }()
        // 課題の問題順に並んだルーズリーフシート列（双方向リンク優先）
        let orderedSheets: [NoteItem] = {
            guard hasParentPDF else { return [] }
            var list: [NoteItem] = []
            var seen = Set<UUID>()
            for item in assignItems {
                if let match = store.linkedLooseLeaf(for: item, in: returnID), seen.insert(match.id).inserted {
                    list.append(match)
                }
            }
            let extras = store.notes
                .filter { $0.returnNoteID == returnID && $0.assignmentItemID == nil && !seen.contains($0.id) }
                .sorted { $0.createdAt < $1.createdAt }
            list.append(contentsOf: extras)
            return list
        }()
        let sheetIndex = orderedSheets.firstIndex(where: { $0.id == note.id }) ?? 0
        let canSheetPrev = sheetIndex > 0
        let canSheetNext = sheetIndex + 1 < orderedSheets.count

        return HStack(spacing: 8) {
            // 左 1: < 1/N >（ページ送り）
            if hasParentPDF && !orderedSheets.isEmpty {
                HStack(spacing: 2) {
                    Button {
                        guard canSheetPrev else { return }
                        let target = orderedSheets[sheetIndex - 1]
                        preserveWorkspaceOnNextSelect = true
                        store.select(target.id)
                        let matchedItem = store.linkedAssignment(for: target.id)?.item
                            ?? target.assignmentItemID.flatMap { aid in assignItems.first(where: { $0.id == aid }) }
                        activeAssignmentID = matchedItem?.id
                        if let item = matchedItem {
                            store.setPDFPage(item.pdfPageIndex, for: returnID)
                            syncTextbookForAssignmentItem(item, parentNoteID: returnID)
                        }
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.caption.weight(.bold))
                            .frame(width: 32, height: 34)
                            .foregroundColor(canSheetPrev ? .primary : .secondary)
                            .opacity(canSheetPrev ? 1 : 0.35)
                            .contentShape(Circle())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .disabled(!canSheetPrev)

                    Text("\(sheetIndex + 1)/\(orderedSheets.count)")
                        .font(.caption.weight(.bold).monospacedDigit())
                        .foregroundColor(.primary)
                        .padding(.horizontal, 4)

                    Button {
                        guard canSheetNext else { return }
                        let target = orderedSheets[sheetIndex + 1]
                        preserveWorkspaceOnNextSelect = true
                        store.select(target.id)
                        let matchedItem = store.linkedAssignment(for: target.id)?.item
                            ?? target.assignmentItemID.flatMap { aid in assignItems.first(where: { $0.id == aid }) }
                        activeAssignmentID = matchedItem?.id
                        if let item = matchedItem {
                            store.setPDFPage(item.pdfPageIndex, for: returnID)
                            syncTextbookForAssignmentItem(item, parentNoteID: returnID)
                        }
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .frame(width: 32, height: 34)
                            .foregroundColor(canSheetNext ? .primary : .secondary)
                            .opacity(canSheetNext ? 1 : 0.35)
                            .contentShape(Circle())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .disabled(!canSheetNext)
                }
                .padding(.horizontal, 4)
                .frame(height: 40)
                .svpGlassCapsule()
            }

            // 左 2: 例題136 / 0/23（問題番号・進捗）
            if hasParentPDF {
                HStack(spacing: 4) {
                    if let active = activeItem {
                        Button {
                            store.toggleAssignmentDone(active.id, for: returnID)
                            showToast(active.isDone ? "\(active.label) を未完了に戻しました" : "\(active.label) を完了にしました！")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: active.isDone ? "checkmark.circle.fill" : "circle")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(active.isDone ? .green : .secondary)
                                Text(active.label)
                                    .font(.caption.weight(.bold))
                                    .foregroundColor(active.isDone ? .green : .primary)
                                    .lineLimit(1)
                                    .fixedSize(horizontal: true, vertical: false)
                            }
                            .padding(.horizontal, 8)
                            .frame(height: 34)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                    }

                    Button {
                        showAssignmentSheet = true
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: "checklist")
                                .font(.subheadline.weight(.semibold))
                            Text(assignLabel)
                                .font(.caption.weight(.bold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .foregroundColor(assignItems.isEmpty ? .primary : .accentColor)
                        .padding(.horizontal, 8)
                        .frame(height: 34)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("課題リストを開く")
                }
                .padding(.horizontal, 4)
                .frame(height: 40)
                .svpGlassCapsule()
            }

            Spacer(minLength: 4)

            // 右 3: 元へ貼付 ボタン
            Button {
                pasteScratchpadIntoReturnNote(note: note, returnID: returnID)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "doc.on.clipboard.fill")
                        .font(.subheadline.weight(.bold))
                    Text(hasParentPDF ? "元へ貼付" : "元のノートに貼付")
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(svpPasteGreen, in: Capsule())
                .foregroundColor(.white)
                .contentShape(Capsule())
            }
            .buttonStyle(SVPTapButtonStyle())

            // 右 4: < 課題名（戻るボタン — 左手ペンツール操作の誤タップ防止）
            Button {
                store.flush()
                pendingPasteAfterSwitch = false
                preserveWorkspaceOnNextSelect = true
                markReturnedFromScratchpad(note, to: returnID)
                store.select(returnID)
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                    Text(returnTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                }
                .padding(.horizontal, 12)
                .frame(height: 40)
                .foregroundColor(.primary)
                .svpGlassCapsule(interactive: true)
                .contentShape(Capsule())
            }
            .buttonStyle(SVPTapButtonStyle())
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            barGlassBackdrop(isDark: effectiveIsDark, includeTopSafeArea: false, showBottomHairline: true)
        }
    }

    private func exportCurrentNotePDF() {
        guard let note = store.selectedNote else { return }
        let activeBinder = activeBinderID.flatMap { bid in
            store.notes.first(where: { $0.id == bid && $0.isBinder })
        } ?? store.binderContaining(note.id) ?? (note.isBinder ? note : nil)
        if let url = store.exportPDF(for: note, binder: activeBinder, canvasWidth: lastNotePaneWidth) {
            shareItems = [url]
            showShareSheet = true
        } else {
            pdfImportError = "PDF の書き出しに失敗しました"
        }
    }

    private func exportCurrentNotePackage() {
        guard let note = store.selectedNote else { return }
        let activeBinder = activeBinderID.flatMap { bid in
            store.notes.first(where: { $0.id == bid && $0.isBinder })
        } ?? store.binderContaining(note.id) ?? (note.isBinder ? note : nil)
        let exportedURL: URL?
        if let b = activeBinder {
            exportedURL = store.exportPackage(binderID: b.id)
        } else {
            exportedURL = store.exportPackage(noteID: note.id)
        }
        if let url = exportedURL {
            shareItems = [url]
            showShareSheet = true
        } else {
            pdfImportError = "独自形式の書き出しに失敗しました"
        }
    }

    private func captureAIStudyScreenshot() {
        let wasTransform = isTransformMode
        if wasTransform {
            isTransformMode = false
        }
        store.flush()
        webModel.captureSnapshot { webImg in
            guard let webImage = webImg else {
                pdfImportError = "問題画面のキャプチャに失敗しました"
                return
            }

            let noteImage: UIImage?
            if let note = store.selectedNote {
                noteImage = renderFullNoteForAI(note: note)
            } else {
                noteImage = nil
            }

            guard let finalNoteImage = noteImage else {
                shareItems = [webImage]
                UIPasteboard.general.image = webImage
                showShareSheet = true
                return
            }

            let combined = composeProblemAndNoteImage(
                problem: webImage,
                note: finalNoteImage,
                noteOnLeft: swapSplitSides,
                isDark: effectiveIsDark
            )
            UIPasteboard.general.image = combined
            shareItems = [combined]
            showShareSheet = true
            withAnimation(.easeInOut(duration: 0.2)) {
                aiToastMessage = "クリップボードにコピーしました（ノート全体入り）"
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) {
                withAnimation(.easeInOut(duration: 0.25)) {
                    aiToastMessage = nil
                }
            }
        }
    }

    private func renderFullNoteForAI(note: NoteItem) -> UIImage? {
        let noteBg: UIColor = effectiveIsDark
            ? svpKeynoteDarkUIColor
            : .white
        let traits = UITraitCollection(userInterfaceStyle: effectiveIsDark ? .dark : .light)

        // PDF（手動モード）：現在ページ全体＋そのページの全ストロークを切らずに描画
        if note.hasPDF && note.pdfDisplayMode == .paged,
           let doc = store.pdfDocuments[note.id],
           let page = doc.page(at: max(0, min(note.pdfCurrentPage, doc.pageCount - 1))) {
            let baseWidth = max(note.pdfCanonicalWidth ?? lastNotePaneWidth, 240)
            let hPad: CGFloat = 10
            let vPad: CGFloat = 10
            let availW = max(baseWidth - hPad * 2, 40)
            let crop = page.bounds(for: .cropBox)
            let swapped = !page.rotation.isMultiple(of: 180)
            let pageSize = swapped ? CGSize(width: crop.height, height: crop.width) : crop.size
            let drawH = availW * (max(pageSize.height, 1) / max(pageSize.width, 1))
            let pageRect = CGRect(x: hPad, y: vPad, width: availW, height: drawH)
            let drawing = store.pdfPageDrawing(for: note.id, page: note.pdfCurrentPage)

            let outSize = CGSize(width: baseWidth, height: drawH + vPad * 2)
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 2.0
            fmt.opaque = true
            return UIGraphicsImageRenderer(size: outSize, format: fmt).image { ctx in
                noteBg.setFill()
                ctx.fill(CGRect(origin: .zero, size: outSize))

                let cg = ctx.cgContext
                UIColor.white.setFill()
                ctx.fill(pageRect)
                cg.saveGState()
                cg.translateBy(x: pageRect.minX, y: pageRect.maxY)
                cg.scaleBy(x: pageRect.width / max(pageSize.width, 1), y: -pageRect.height / max(pageSize.height, 1))
                page.draw(with: .cropBox, to: cg)
                cg.restoreGState()

                if !drawing.strokes.isEmpty {
                    var ink: UIImage?
                    UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
                        ink = drawing.image(from: pageRect, scale: 2.0)
                    }
                    ink?.draw(in: pageRect)
                }
            }
        }

        // 通常ノート：スクロール外も含めた全ストローク＋貼付スクショが丸ごと入る範囲を計算
        if !note.hasPDF {
            let drawing = store.splitDrawing(for: note.id)
            let screenshot = store.screenshots[note.id]
            let viewW = max(lastNotePaneWidth, 320)
            var minX: CGFloat = 0
            var minY: CGFloat = 0
            var maxX: CGFloat = viewW
            var maxY: CGFloat = 420

            if let img = screenshot, img.size.width > 0, img.size.height > 0 {
                let availW = max(viewW - 32, 40)
                let scale = min(1, availW / img.size.width)
                let h = img.size.height * scale
                maxY = max(maxY, 16 + h + 24)
            }
            if !drawing.bounds.isNull && !drawing.bounds.isEmpty {
                let b = drawing.bounds
                minX = min(minX, b.minX - 24)
                minY = min(minY, b.minY - 24)
                maxX = max(maxX, b.maxX + 24)
                maxY = max(maxY, b.maxY + 28)
            }
            let cropRect = CGRect(x: minX, y: minY, width: max(maxX - minX, 200), height: max(maxY - minY, 240))
            let fmt = UIGraphicsImageRendererFormat()
            fmt.scale = 2.0
            fmt.opaque = true
            return UIGraphicsImageRenderer(size: cropRect.size, format: fmt).image { ctx in
                noteBg.setFill()
                ctx.fill(CGRect(origin: .zero, size: cropRect.size))

                let cg = ctx.cgContext
                cg.saveGState()
                cg.translateBy(x: -cropRect.minX, y: -cropRect.minY)

                if note.paperStyle != .plain {
                    let spacing: CGFloat = 24
                    if note.paperStyle == .dots {
                        let dotColor = effectiveIsDark
                            ? UIColor(red: 0.30, green: 0.34, blue: 0.42, alpha: 0.7)
                            : UIColor(red: 0.62, green: 0.72, blue: 0.84, alpha: 1)
                        cg.setFillColor(dotColor.cgColor)
                        var y = floor(cropRect.minY / spacing) * spacing + spacing / 2
                        while y < cropRect.maxY {
                            var x = floor(cropRect.minX / spacing) * spacing + spacing / 2
                            while x < cropRect.maxX {
                                cg.fillEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
                                x += spacing
                            }
                            y += spacing
                        }
                    } else {
                        let lineColor = effectiveIsDark
                            ? UIColor(red: 0.20, green: 0.23, blue: 0.29, alpha: 1)
                            : UIColor(red: 0.76, green: 0.84, blue: 0.92, alpha: 1)
                        cg.setStrokeColor(lineColor.cgColor)
                        cg.setLineWidth(0.7)
                        var x = floor(cropRect.minX / spacing) * spacing
                        while x <= cropRect.maxX {
                            cg.move(to: CGPoint(x: x, y: cropRect.minY))
                            cg.addLine(to: CGPoint(x: x, y: cropRect.maxY))
                            x += spacing
                        }
                        var y = floor(cropRect.minY / spacing) * spacing
                        while y <= cropRect.maxY {
                            cg.move(to: CGPoint(x: cropRect.minX, y: y))
                            cg.addLine(to: CGPoint(x: cropRect.maxX, y: y))
                            y += spacing
                        }
                        cg.strokePath()
                    }
                }

                if let img = screenshot, img.size.width > 0, img.size.height > 0 {
                    let availW = max(viewW - 32, 40)
                    let scale = min(1, availW / img.size.width)
                    let w = img.size.width * scale
                    let h = img.size.height * scale
                    img.draw(in: CGRect(x: (viewW - w) / 2, y: 16, width: w, height: h))
                }

                if !drawing.strokes.isEmpty {
                    var ink: UIImage?
                    traits.performAsCurrent {
                        ink = drawing.image(from: cropRect, scale: 2.0)
                    }
                    ink?.draw(in: cropRect)
                }
                cg.restoreGState()
            }
        }

        // PDF（連続モード）：現在の表示範囲をキャプチャ
        guard let cv = splitCanvas.canvasView, cv.bounds.width > 10, cv.bounds.height > 10 else { return nil }
        let noteFormat = UIGraphicsImageRendererFormat()
        noteFormat.scale = 2.0
        noteFormat.opaque = true
        return UIGraphicsImageRenderer(size: cv.bounds.size, format: noteFormat).image { ctx in
            noteBg.setFill()
            ctx.fill(CGRect(origin: .zero, size: cv.bounds.size))
            cv.drawHierarchy(in: CGRect(origin: .zero, size: cv.bounds.size), afterScreenUpdates: false)
        }
    }

    private func composeProblemAndNoteImage(
        problem: UIImage,
        note: UIImage,
        noteOnLeft: Bool,
        isDark: Bool
    ) -> UIImage {
        let leftItem: (title: String, image: UIImage) = noteOnLeft ? ("ノート", note) : ("問題", problem)
        let rightItem: (title: String, image: UIImage) = noteOnLeft ? ("問題", problem) : ("ノート", note)

        // 左右それぞれの列幅を確保して、縦長のノート全体を入れても問題文が小さく潰れないようにする
        let colW: CGFloat = 540
        let leftH = colW * (leftItem.image.size.height / max(leftItem.image.size.width, 1))
        let rightH = colW * (rightItem.image.size.height / max(rightItem.image.size.width, 1))
        let bodyH = max(leftH, rightH, 400)
        let dividerW: CGFloat = 2
        let headerH: CGFloat = 30
        let rawTotalW = colW * 2 + dividerW
        let rawTotalH = headerH + bodyH

        // 長辺を最大 2200px（@2x = 1100pt）に収めて鮮明さと送信速度を両立
        let maxSidePt: CGFloat = 1100
        let downScale = min(1.0, maxSidePt / max(rawTotalW, rawTotalH))
        let finalSize = CGSize(width: rawTotalW * downScale, height: rawTotalH * downScale)

        let bg: UIColor = isDark
            ? svpKeynoteDarkUIColor
            : .white
        let barBg: UIColor = isDark
            ? UIColor(red: 0.13, green: 0.14, blue: 0.17, alpha: 1)
            : UIColor(white: 0.96, alpha: 1)
        let textColor: UIColor = isDark ? UIColor(white: 0.9, alpha: 1) : UIColor(white: 0.25, alpha: 1)
        let divColor: UIColor = isDark ? UIColor(white: 0.28, alpha: 1) : UIColor(white: 0.82, alpha: 1)

        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 2.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: finalSize, format: fmt).image { ctx in
            let cg = ctx.cgContext
            bg.setFill()
            ctx.fill(CGRect(origin: .zero, size: finalSize))

            cg.scaleBy(x: downScale, y: downScale)

            barBg.setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: rawTotalW, height: headerH))

            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 15, weight: .bold),
                .foregroundColor: textColor
            ]
            (leftItem.title as NSString).draw(at: CGPoint(x: 12, y: 6), withAttributes: attrs)
            (rightItem.title as NSString).draw(at: CGPoint(x: colW + dividerW + 12, y: 6), withAttributes: attrs)

            leftItem.image.draw(in: CGRect(x: 0, y: headerH, width: colW, height: leftH))
            rightItem.image.draw(in: CGRect(x: colW + dividerW, y: headerH, width: colW, height: rightH))

            divColor.setFill()
            ctx.fill(CGRect(x: colW, y: 0, width: dividerW, height: rawTotalH))
        }
    }

    private func clearActiveCanvas() {
        guard let id = store.selectedNoteID else { return }
        if mode != .overlay {
            splitCanvas.clear()
            if let note = store.selectedNote, note.hasPDF && note.pdfDisplayMode == .paged {
                store.resetPDFPageDrawing(for: id, page: note.pdfCurrentPage)
            } else {
                store.resetSplitDrawing(for: id)
            }
        } else {
            overlayCanvas.clear()
            store.resetOverlayDrawing(for: id)
        }
        store.flush()
    }
}

// MARK: - 共有シート（PDF 書き出し用）

struct ShareActivityView: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

// MARK: - ノート一覧シート

private struct NoteListSheet: View {
    @ObservedObject var store: NoteStore
    @Environment(\.dismiss) private var dismiss

    private enum ListFilter: String, CaseIterable, Identifiable {
        case looseLeafOnly
        case all
        var id: String { rawValue }
        var title: String {
            switch self {
            case .looseLeafOnly: return "ルーズリーフのみ"
            case .all: return "すべて"
            }
        }
    }

    @State private var filter: ListFilter = .looseLeafOnly
    @State private var renameTarget: NoteItem?
    @State private var renameText: String = ""
    @State private var deleteTarget: NoteItem?
    @State private var showDeleteConfirm = false

    private var currentParentNoteID: UUID? {
        guard let selected = store.selectedNote else { return nil }
        return selected.returnNoteID ?? selected.id
    }

    private var displayedNotes: [NoteItem] {
        switch filter {
        case .all:
            return store.notes
        case .looseLeafOnly:
            if let parentID = currentParentNoteID {
                let childLooseLeafs = store.notes.filter { $0.returnNoteID == parentID }
                if !childLooseLeafs.isEmpty {
                    return childLooseLeafs
                }
            }
            return store.notes.filter { $0.isScratchpad }
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Picker("表示切替", selection: $filter) {
                        ForEach(ListFilter.allCases) { item in
                            Text(item.title).tag(item)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                }

                Section {
                    if displayedNotes.isEmpty {
                        Text("このノートに紐づくルーズリーフはまだありません")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 12)
                    } else {
                        ForEach(displayedNotes) { note in
                            noteRow(note)
                        }
                    }
                } footer: {
                    Text("タイトルをタップで切替。右スワイプで名前変更・削除。書き込みは自動保存されます（計算ノートと重ね書きは別々に保存）。")
                }
            }
            .navigationTitle("ノート")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        _ = store.addNote()
                        dismiss()
                    } label: {
                        Label("新規ノート", systemImage: "plus")
                    }
                }
            }
            .alert("ノート名を変更", isPresented: renameAlertBinding) {
                TextField("ノート名", text: $renameText)
                Button("キャンセル", role: .cancel) {
                    renameTarget = nil
                }
                Button("変更") {
                    if let target = renameTarget {
                        store.rename(target.id, to: renameText)
                    }
                    renameTarget = nil
                }
            }
            .confirmationDialog("このノートを削除しますか？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
                Button("削除", role: .destructive) {
                    if let target = deleteTarget {
                        store.deleteNote(target.id)
                    }
                    deleteTarget = nil
                }
                Button("キャンセル", role: .cancel) {
                    deleteTarget = nil
                }
            } message: {
                Text(deleteTarget.map { "「\($0.title)」の書き込みと貼り付けた画像を端末から削除します。" } ?? "")
            }
        }
    }

    private var renameAlertBinding: Binding<Bool> {
        Binding(
            get: { renameTarget != nil },
            set: { newValue in
                if !newValue {
                    renameTarget = nil
                }
            }
        )
    }

    private func noteRow(_ note: NoteItem) -> some View {
        Button {
            store.select(note.id)
            dismiss()
        } label: {
            HStack(spacing: 10) {
                Image(systemName: store.selectedNoteID == note.id ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(store.selectedNoteID == note.id ? .accentColor : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(note.title)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text(note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if note.hasPDF {
                    Text("PDF \(note.pdfPageCount)p")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.accentColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                } else if note.isScratchpad {
                    Text("ルーズリーフ")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.teal)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.teal.opacity(0.14), in: Capsule())
                }
                if note.hasScreenshot {
                    Image(systemName: "photo")
                        .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                deleteTarget = note
                showDeleteConfirm = true
            } label: {
                Label("削除", systemImage: "trash")
            }
            Button {
                renameText = note.title
                renameTarget = note
            } label: {
                Label("名前変更", systemImage: "pencil")
            }
            .tint(.blue)
        }
    }
}

// MARK: - ネイティブ目次 & 問題番号/ページジャンプ シート（テンキー内蔵でキーボード不要）

private struct TableOfContentsSheet: View {
    @ObservedObject var webModel: WebViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    enum SheetTab: String, CaseIterable, Identifiable {
        case toc = "目次"
        case problem = "問題番号"
        case page = "ページ"
        var id: String { rawValue }
    }

    private static let prefixes = ["", "例題", "基本例題", "重要例題", "練習", "問", "応用", "発展"]

    @State private var selectedTab: SheetTab = .toc
    @State private var problemDigits: String = ""
    @State private var problemPrefix: String = ""
    @State private var pageDigits: String = ""

    private var composedProblemQuery: String {
        problemPrefix + problemDigits
    }

    var body: some View {
        let sheetBg = colorScheme == .dark ? svpKeynoteDarkBg : Color(uiColor: .systemGroupedBackground)
        let navBarBg = colorScheme == .dark ? Color(red: 0.11, green: 0.115, blue: 0.125) : Color(uiColor: .secondarySystemGroupedBackground)
        NavigationStack {
            VStack(spacing: 0) {
                Picker("切替", selection: $selectedTab) {
                    ForEach(SheetTab.allCases) { tab in
                        Text(tab.rawValue).tag(tab)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(navBarBg)

                Divider()

                switch selectedTab {
                case .toc:
                    tocListView
                case .problem:
                    problemJumpView
                case .page:
                    pageJumpView
                }
            }
            .background(sheetBg)
            .scrollContentBackground(.hidden)
            .navigationTitle(selectedTab.rawValue)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(navBarBg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") {
                        dismiss()
                    }
                }
            }
        }
        .modifier(SVPPresentationBackground(color: sheetBg))
    }

    private var tocListView: some View {
        Group {
            if webModel.tocEntries.isEmpty && webModel.isLoadingTOC {
                VStack(spacing: 12) {
                    Spacer()
                    ProgressView("目次を読み込み中…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            } else if webModel.tocEntries.isEmpty {
                VStack(spacing: 10) {
                    Spacer()
                    Text("この画面では目次を読み取れませんでした")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Button("もう一度読み込む") {
                        webModel.openTableOfContents()
                    }
                    .buttonStyle(.bordered)
                    Button("問題番号・ページで探す") {
                        selectedTab = .problem
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
            } else {
                List(webModel.tocEntries) { entry in
                    if entry.kind == "chapter" {
                        Text(entry.title)
                            .font(.headline)
                            .foregroundColor(.primary)
                            .padding(.vertical, 2)
                    } else {
                        Button {
                            webModel.selectTOCEntry(entry)
                        } label: {
                            HStack(spacing: 8) {
                                Text(entry.title)
                                    .font(entry.kind == "section" ? .body.weight(.semibold) : .subheadline)
                                    .foregroundColor(.primary)
                                    .padding(.leading, entry.kind == "item" ? 16 : 0)
                                    .lineLimit(2)
                                Spacer(minLength: 8)
                                if !entry.page.isEmpty {
                                    Text(entry.page)
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.vertical, 2)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    private var problemJumpView: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Text(composedProblemQuery.isEmpty ? "例: 215 / 例題19" : composedProblemQuery)
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                        .foregroundColor(composedProblemQuery.isEmpty ? .secondary.opacity(0.6) : .primary)
                        .lineLimit(1)
                    Spacer()
                    if !composedProblemQuery.isEmpty {
                        Button {
                            problemDigits = ""
                            problemPrefix = ""
                            webModel.searchHits = []
                            webModel.searchStatusMessage = nil
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Self.prefixes, id: \.self) { prefix in
                            let label = prefix.isEmpty ? "番号のみ" : prefix
                            let isSelected = (problemPrefix == prefix)
                            Button {
                                problemPrefix = prefix
                            } label: {
                                Text(label)
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .background(
                                        isSelected ? Color.accentColor : Color(uiColor: .tertiarySystemFill),
                                        in: Capsule()
                                    )
                                    .foregroundColor(isSelected ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                compactNumpad(digits: $problemDigits, actionTitle: "検索", actionDisabled: composedProblemQuery.isEmpty) {
                    webModel.searchProblemNumber(composedProblemQuery)
                }

                if webModel.isSearchingProblem {
                    ProgressView("検索中…")
                        .padding(.vertical, 8)
                } else if let msg = webModel.searchStatusMessage {
                    Text(msg)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.vertical, 6)
                }

                if !webModel.searchHits.isEmpty {
                    VStack(spacing: 8) {
                        HStack {
                            Text("ヒット \(webModel.searchHits.count) 件（タップで移動）")
                                .font(.caption.weight(.semibold))
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        ForEach(webModel.searchHits) { hit in
                            HStack(spacing: 8) {
                                Button {
                                    webModel.selectSearchHit(hit, preferPaper: false)
                                } label: {
                                    HStack(alignment: .center, spacing: 10) {
                                        Text(hit.pageLabel)
                                            .font(.system(.caption, design: .monospaced).weight(.bold))
                                            .foregroundColor(.white)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(hit.title)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundColor(.primary)
                                                .lineLimit(1)
                                            if !hit.snippet.isEmpty {
                                                Text(hit.snippet)
                                                    .font(.caption)
                                                    .foregroundColor(.secondary)
                                                    .lineLimit(1)
                                            }
                                        }
                                        Spacer(minLength: 4)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if !hit.slideURL.isEmpty && hit.pageNum > 0 {
                                    Button {
                                        webModel.selectSearchHit(hit, preferPaper: true)
                                    } label: {
                                        Text("紙面")
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 6)
                                            .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                                            .foregroundColor(.primary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(10)
                            .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                }
            }
            .padding(16)
        }
    }

    private var pageJumpView: some View {
        ScrollView {
            VStack(spacing: 16) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("P")
                        .font(.title2.weight(.bold))
                        .foregroundColor(.secondary)
                    Text(pageDigits.isEmpty ? "—" : pageDigits)
                        .font(.system(size: 36, weight: .bold, design: .monospaced))
                        .foregroundColor(pageDigits.isEmpty ? .secondary.opacity(0.6) : .primary)
                    Spacer()
                    if !pageDigits.isEmpty {
                        Button {
                            pageDigits = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title3)
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 14)
                .background(Color(uiColor: .secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                let pageNum = Int(pageDigits) ?? 0
                compactNumpad(digits: $pageDigits, actionTitle: "飛ぶ", actionDisabled: pageNum <= 0) {
                    webModel.jumpToPageNumber(pageNum)
                }

                Text("紙面の下端に印刷されているページ番号を入力してください。小問を開いているときは紙面に戻って指定ページへ移動します。")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
            .padding(16)
        }
    }

    private func compactNumpad(
        digits: Binding<String>,
        actionTitle: String,
        actionDisabled: Bool,
        onAction: @escaping () -> Void
    ) -> some View {
        let rows: [[String]] = [
            ["1", "2", "3"],
            ["4", "5", "6"],
            ["7", "8", "9"]
        ]
        return VStack(spacing: 8) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            if digits.wrappedValue.count < 5 {
                                digits.wrappedValue.append(key)
                            }
                        } label: {
                            Text(key)
                                .font(.title3.weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 50)
                                .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .foregroundColor(.primary)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack(spacing: 8) {
                Button {
                    if !digits.wrappedValue.isEmpty {
                        digits.wrappedValue.removeLast()
                    }
                } label: {
                    Image(systemName: "delete.left")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundColor(.primary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("1文字削除")

                Button {
                    if digits.wrappedValue.count < 5 {
                        digits.wrappedValue.append("0")
                    }
                } label: {
                    Text("0")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .foregroundColor(.primary)
                }
                .buttonStyle(.plain)

                Button(action: onAction) {
                    Text(actionTitle)
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background(
                            actionDisabled ? Color.accentColor.opacity(0.35) : Color.accentColor,
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .foregroundColor(.white)
                }
                .buttonStyle(.plain)
                .disabled(actionDisabled)
            }
        }
    }
}

// MARK: - ネイティブ解答パネル（指針 / 答 / 詳解・ピンチ拡大・ハーフ/フル切替）

private struct SVPPresentationBackground: ViewModifier {
    let color: Color
    func body(content: Content) -> some View {
        if #available(iOS 16.4, *) {
            content.presentationBackground(color)
        } else {
            content
        }
    }
}

private struct NativeAnswerPanel: View {
    let tabName: String
    let image: UIImage?
    let errorMessage: String?
    let isLoading: Bool
    let isDarkInvert: Bool
    @Binding var isExpanded: Bool
    let onClose: () -> Void

    var body: some View {
        let panelShape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let paperBg = Color(uiColor: isDarkInvert ? svpKeynoteDarkUIColor : .white)

        ZStack(alignment: .top) {
            ZStack {
                paperBg

                if isLoading {
                    ProgressView("読み込み中…")
                        .font(.footnote)
                        .padding(.top, 52)
                } else if let errorMessage = errorMessage {
                    VStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.title2)
                            .foregroundColor(.orange)
                        Text(errorMessage)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                    }
                    .padding(.top, 52)
                } else if let image = image {
                    ZoomableAnswerImageView(image: image, isDarkInvert: isDarkInvert)
                        .padding(.top, 52)
                }
            }

            // 上部フローティング Liquid Glass コントロール
            SVPGlassContainer(spacing: 8) {
                HStack(spacing: 10) {
                    Text(tabName)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .svpGlassCapsule(tint: .accentColor, interactive: false)

                    Spacer()

                    HStack(spacing: 2) {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                                isExpanded.toggle()
                            }
                        } label: {
                            Image(systemName: isExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                                .font(.footnote.weight(.semibold))
                                .frame(width: 36, height: 36)
                                .foregroundColor(.primary)
                                .contentShape(Circle())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel(isExpanded ? "ハーフ表示に戻す" : "フル表示に広げる")

                        Button(action: onClose) {
                            Image(systemName: "xmark")
                                .font(.footnote.weight(.bold))
                                .frame(width: 36, height: 36)
                                .foregroundColor(.secondary)
                                .contentShape(Circle())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel("閉じる")
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 40)
                    .svpGlassCapsule()
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
            }
        }
        .clipShape(panelShape)
        .overlay {
            panelShape
                .stroke(
                    Color.white.opacity(isDarkInvert ? 0.14 : 0.45),
                    lineWidth: 0.8
                )
        }
        .shadow(color: Color.black.opacity(isDarkInvert ? 0.45 : 0.14), radius: 16, y: 4)
        .padding(.horizontal, 10)
        .padding(.bottom, 6)
    }
}

private final class ZoomableScrollView: UIScrollView {
    var onLayout: (() -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?()
    }
}

private struct ZoomableAnswerImageView: UIViewRepresentable {
    let image: UIImage
    let isDarkInvert: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> UIScrollView {
        let scroll = ZoomableScrollView()
        scroll.minimumZoomScale = 1.0
        scroll.maximumZoomScale = 4.0
        scroll.bouncesZoom = true
        scroll.showsHorizontalScrollIndicator = true
        scroll.showsVerticalScrollIndicator = true
        scroll.backgroundColor = isDarkInvert
            ? svpKeynoteDarkUIColor
            : .white
        scroll.delegate = context.coordinator
        scroll.onLayout = { [weak coordinator = context.coordinator] in
            coordinator?.updateLayoutIfNeeded()
        }

        let imageView = UIImageView(image: image)
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scroll.addSubview(imageView)

        let doubleTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleDoubleTap(_:)))
        doubleTap.numberOfTapsRequired = 2
        scroll.addGestureRecognizer(doubleTap)

        context.coordinator.scrollView = scroll
        context.coordinator.imageView = imageView
        context.coordinator.applyImage(image, isDarkInvert: isDarkInvert)
        return scroll
    }

    func updateUIView(_ scroll: UIScrollView, context: Context) {
        scroll.backgroundColor = isDarkInvert
            ? svpKeynoteDarkUIColor
            : .white
        context.coordinator.applyImage(image, isDarkInvert: isDarkInvert)
        context.coordinator.updateLayoutIfNeeded()
    }

    final class Coordinator: NSObject, UIScrollViewDelegate {
        private static let ciContext: CIContext = {
            if let srgb = CGColorSpace(name: CGColorSpace.sRGB) {
                return CIContext(options: [.workingColorSpace: srgb, .outputColorSpace: srgb])
            }
            return CIContext()
        }()
        weak var scrollView: UIScrollView?
        weak var imageView: UIImageView?
        private var currentImage: UIImage?
        private var currentDarkInvert: Bool?
        private var lastSize: CGSize = .zero

        func viewForZooming(in scrollView: UIScrollView) -> UIView? {
            return imageView
        }

        func applyImage(_ image: UIImage, isDarkInvert: Bool) {
            if currentImage !== image || currentDarkInvert != isDarkInvert {
                currentImage = image
                currentDarkInvert = isDarkInvert
                imageView?.image = isDarkInvert ? Self.inverted(image) : image
                scrollView?.setZoomScale(1.0, animated: false)
                lastSize = .zero
                updateLayoutIfNeeded()
            }
        }

        func updateLayoutIfNeeded() {
            guard let scroll = scrollView, let imageView = imageView, let img = currentImage else { return }
            let size = scroll.bounds.size
            guard size.width > 10, size.height > 10, img.size.width > 0 else { return }
            guard size != lastSize else { return }
            guard abs(scroll.zoomScale - 1.0) < 0.01 else { return }
            lastSize = size
            let width = size.width
            let height = max(width * (img.size.height / img.size.width), 1)
            imageView.frame = CGRect(x: 0, y: 0, width: width, height: height)
            scroll.contentSize = CGSize(width: width, height: height)
            scroll.setContentOffset(.zero, animated: false)
        }

        @objc func handleDoubleTap(_ gesture: UITapGestureRecognizer) {
            guard let scroll = scrollView else { return }
            if scroll.zoomScale > 1.2 {
                scroll.setZoomScale(1.0, animated: true)
            } else {
                let point = gesture.location(in: imageView)
                let size = CGSize(width: scroll.bounds.width / 2.0, height: scroll.bounds.height / 2.0)
                let origin = CGPoint(x: point.x - size.width / 2.0, y: point.y - size.height / 2.0)
                scroll.zoom(to: CGRect(origin: origin, size: size), animated: true)
            }
        }

        private static func inverted(_ image: UIImage) -> UIImage {
            guard let ciInput = CIImage(image: image) else { return image }
            guard let invert = CIFilter(name: "CIColorInvert") else { return image }
            invert.setValue(ciInput, forKey: kCIInputImageKey)
            guard let invertedOut = invert.outputImage,
                  let hue = CIFilter(name: "CIHueAdjust") else { return image }
            hue.setValue(invertedOut, forKey: kCIInputImageKey)
            hue.setValue(Float.pi, forKey: kCIInputAngleKey)
            guard let hued = hue.outputImage else { return image }
            // 真っ黒(#000000)の背景を Keynote ダーク紙面と同じ #141517 に持ち上げる
            let finalOut: CIImage
            if let matrix = CIFilter(name: "CIColorMatrix") {
                matrix.setValue(hued, forKey: kCIInputImageKey)
                matrix.setValue(CIVector(x: 0.922, y: 0, z: 0, w: 0), forKey: "inputRVector")
                matrix.setValue(CIVector(x: 0, y: 0.918, z: 0, w: 0), forKey: "inputGVector")
                matrix.setValue(CIVector(x: 0, y: 0, z: 0.910, w: 0), forKey: "inputBVector")
                matrix.setValue(CIVector(x: 0, y: 0, z: 0, w: 1), forKey: "inputAVector")
                matrix.setValue(CIVector(x: 0.078, y: 0.082, z: 0.090, w: 0), forKey: "inputBiasVector")
                finalOut = matrix.outputImage ?? hued
            } else {
                finalOut = hued
            }
            guard let cg = ciContext.createCGImage(finalOut, from: finalOut.extent) else { return image }
            return UIImage(cgImage: cg, scale: image.scale, orientation: image.imageOrientation)
        }
    }
}

// MARK: - 設定シート（テーマ / UA / 集中 CSS / DOM 診断）

private struct SettingsSheet: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var webModel: WebViewModel
    @Binding var appThemeRaw: String
    @Binding var invertWebInDark: Bool
    @Binding var uaModeRaw: String
    @Binding var useBuiltInFocusCSS: Bool
    @Binding var focusCSSEnabled: Bool
    @Binding var focusCSS: String

    @Environment(\.dismiss) private var dismiss
    @State private var diagnostics: String = ""
    @State private var hasDiagnostics: Bool = false
    @State private var copied: Bool = false

    // バックアップ（.zip）状態
    @StateObject private var driveSync = GoogleDriveSyncManager.shared
    @State private var backupDocument = BackupFileDocument()
    @State private var backupFileName: String = "StudyViewer-Backup.zip"
    @State private var showBackupExporter: Bool = false
    @State private var showBackupImporter: Bool = false
    @State private var pendingRestoreURL: URL? = nil
    @State private var pendingRestoreSummary: BackupSummary? = nil
    @State private var pendingRestoreIsFromDrive: Bool = false
    @State private var backupAlertTitle: String = ""
    @State private var backupAlertMessage: String = ""
    @State private var showBackupAlert: Bool = false
    @State private var copiedRedirectURI: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("ノート \(store.notes.count) 冊 · フォルダ \(store.folders.count) 個 · PDF \(store.notes.filter(\.hasPDF).count) 件")
                            .font(.subheadline.weight(.medium))
                        Text("データ容量: \(formatByteSize(store.backupStorageBytes()))")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Text(lastBackupLabel)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .padding(.vertical, 2)

                    Button {
                        do {
                            let built = try store.createBackupArchiveData()
                            backupDocument = BackupFileDocument(data: built.data)
                            backupFileName = built.fileName
                            showBackupExporter = true
                        } catch {
                            backupAlertTitle = "バックアップ作成エラー"
                            backupAlertMessage = error.localizedDescription
                            showBackupAlert = true
                        }
                    } label: {
                        Label("バックアップを書き出す（.zip）", systemImage: "arrow.up.doc")
                    }

                    Button {
                        showBackupImporter = true
                    } label: {
                        Label("バックアップから復元…", systemImage: "arrow.down.doc")
                    }
                } header: {
                    Text("バックアップ（Google Drive / iCloud）")
                } footer: {
                    Text("iPad の「ファイル」アプリで Google Drive を有効にしておくと、そのまま Google Drive へ保存・復元できます。復元すると現在の全ノートが選択したバックアップの内容に置き換わります。")
                }

                Section {
                    TextField("iOS OAuth クライアント ID（...apps.googleusercontent.com）", text: $driveSync.clientID)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                        .font(.caption.monospaced())

                    if let redirectURI = driveSync.redirectURI {
                        HStack {
                            Text(redirectURI)
                                .font(.caption2.monospaced())
                                .foregroundColor(.secondary)
                                .lineLimit(2)
                                .textSelection(.enabled)
                            Spacer()
                            Button(copiedRedirectURI ? "コピー済" : "コピー") {
                                UIPasteboard.general.string = redirectURI
                                copiedRedirectURI = true
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                                    copiedRedirectURI = false
                                }
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }

                    if driveSync.isSignedIn {
                        VStack(alignment: .leading, spacing: 3) {
                            Label(driveSync.userEmail ?? "Google アカウント接続済み", systemImage: "checkmark.circle.fill")
                                .font(.subheadline.weight(.medium))
                                .foregroundColor(.green)
                            if let syncDate = driveSync.lastSyncDate {
                                Text("最終同期: \(formatDriveDate(syncDate))")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            if let remoteDate = driveSync.lastRemoteModified {
                                let sizeLabel = driveSync.lastRemoteSizeBytes.map { "（\(formatByteSize($0))）" } ?? ""
                                Text("Drive 上のバックアップ: \(formatDriveDate(remoteDate))\(sizeLabel)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            } else {
                                Text("Drive 上にまだバックアップはありません")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding(.vertical, 2)

                        Toggle("自動同期（保存時／他端末更新を反映）", isOn: $driveSync.autoSyncEnabled)
                            .font(.subheadline)

                        if let autoStatus = driveSync.autoSyncStatus {
                            Text(autoStatus)
                                .font(.caption)
                                .foregroundColor(driveSync.hasConflict ? .orange : .secondary)
                        }

                        Button {
                            Task {
                                await driveSync.uploadBackup(from: store)
                            }
                        } label: {
                            HStack {
                                Label("今すぐ Google ドライブへ同期", systemImage: "icloud.and.arrow.up")
                                if driveSync.isWorking {
                                    Spacer()
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(driveSync.isWorking)

                        Button {
                            Task {
                                if let result = await driveSync.downloadLatestBackup(inspectWith: store) {
                                    pendingRestoreIsFromDrive = true
                                    pendingRestoreURL = result.url
                                    pendingRestoreSummary = result.summary
                                }
                            }
                        } label: {
                            Label("Google ドライブから復元…", systemImage: "icloud.and.arrow.down")
                        }
                        .disabled(driveSync.isWorking)

                        Button {
                            Task {
                                await driveSync.checkRemoteStatus()
                            }
                        } label: {
                            Label("Drive の更新日時を確認", systemImage: "arrow.clockwise")
                        }
                        .disabled(driveSync.isWorking)

                        Button(role: .destructive) {
                            driveSync.signOut()
                        } label: {
                            Label("Google アカウントの接続を解除", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .disabled(driveSync.isWorking)
                    } else {
                        Button {
                            Task {
                                await driveSync.signIn()
                            }
                        } label: {
                            HStack {
                                Label("Google ドライブに接続（OAuth）", systemImage: "person.badge.key")
                                if driveSync.isWorking {
                                    Spacer()
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(driveSync.isWorking || !driveSync.isClientIDValid)
                    }

                    if let status = driveSync.statusMessage {
                        Text(status)
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                    if let err = driveSync.errorMessage {
                        Text(err)
                            .font(.caption)
                            .foregroundColor(.red)
                    }
                } header: {
                    Text("Google ドライブ同期（OAuth 2.0 PKCE）")
                } footer: {
                    Text("Google Cloud Console で作成した「iOS」タイプの OAuth クライアント ID を入力すると、PKCE（クライアントシークレット不要）で drive.file スコープに安全接続できます。認証情報は端末の Keychain にのみ保存され、リポジトリには一切含まれません。Drive 内の「StudyViewer/StudyViewer-Latest.zip」を同期します。")
                }

                Section {
                    Picker("外観テーマ", selection: $appThemeRaw) {
                        Text("自動").tag("system")
                        Text("ライト").tag("light")
                        Text("ダーク").tag("dark")
                    }
                    .pickerStyle(.segmented)
                    Toggle("ダーク時に教材・解答も暗色反転", isOn: $invertWebInDark)
                } header: {
                    Text("表示テーマ")
                } footer: {
                    Text("ダーク時は計算ノートの紙面も暗色になり、黒インクが自動で白インクに反転します（赤・青などの色はそのまま鮮やかに残ります）。本棚の表紙画像は反転されません。")
                }

                Section {
                    Picker("User-Agent", selection: $uaModeRaw) {
                        ForEach(UserAgentMode.allCases) { item in
                            Text(item.title).tag(item.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)
                    Text(uaDescription)
                        .font(.caption)
                        .foregroundColor(.secondary)
                } header: {
                    Text("ブラウザ設定")
                } footer: {
                    Text("Google などのソーシャルログインが弾かれる場合は User-Agent を切り替えてみてください。変更するとページを再読み込みします。")
                }

                Section {
                    Toggle("内蔵の集中 CSS を有効にする", isOn: $useBuiltInFocusCSS)
                    Toggle("追加カスタム CSS を有効にする", isOn: $focusCSSEnabled)
                    TextEditor(text: $focusCSS)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 140)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    Button("入力欄を空にする") {
                        focusCSS = ""
                    }
                    .foregroundColor(.red)
                } header: {
                    Text("集中 CSS")
                } footer: {
                    Text("内蔵 CSS はWeb 教材のツールバー・浮きパネル・ペンレイヤー・小問の余白と重複ボタンを自動で整えます（本棚画面には影響しません）。さらに調整したい CSS があれば下の欄に追記できます。")
                }

                Section {
                    Button {
                        runDiagnostics()
                    } label: {
                        Label("今のページの要素・クラス名をコピー", systemImage: "doc.on.doc")
                    }
                    if copied {
                        Text("クリップボードにコピーしました")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    if hasDiagnostics {
                        ScrollView {
                            Text(diagnostics)
                                .font(.system(.caption2, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .frame(minHeight: 120, maxHeight: 260)
                    }
                } header: {
                    Text("DOM 診断")
                } footer: {
                    Text("ログイン後の問題表示画面で実行すると、画面上の主要要素（タグ・id・class・位置・大きさ・テキスト）を抽出してクリップボードにコピーします。その結果を貼ってもらえれば「問題だけ表示する CSS」を作れます。")
                }

                Section {
                    Button {
                        webModel.reload()
                    } label: {
                        Label("ページを再読み込み", systemImage: "arrow.clockwise")
                    }
                    if let error = webModel.lastErrorMessage {
                        Text("直近のエラー: \(error)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("設定")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完了") {
                        dismiss()
                    }
                }
            }
            .fileExporter(
                isPresented: $showBackupExporter,
                document: backupDocument,
                contentType: .zip,
                defaultFilename: backupFileName
            ) { result in
                switch result {
                case .success:
                    store.lastBackupDate = Date()
                    backupAlertTitle = "バックアップ完了"
                    backupAlertMessage = "\(backupFileName) を保存しました！"
                    showBackupAlert = true
                case .failure(let error):
                    let ns = error as NSError
                    if ns.code != NSUserCancelledError {
                        backupAlertTitle = "保存エラー"
                        backupAlertMessage = error.localizedDescription
                        showBackupAlert = true
                    }
                }
            }
            .fileImporter(
                isPresented: $showBackupImporter,
                allowedContentTypes: [.zip],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let url = urls.first else { return }
                    do {
                        let summary = try store.inspectBackupArchive(at: url)
                        pendingRestoreURL = url
                        pendingRestoreSummary = summary
                    } catch {
                        backupAlertTitle = "バックアップ確認エラー"
                        backupAlertMessage = error.localizedDescription
                        showBackupAlert = true
                    }
                case .failure(let error):
                    let ns = error as NSError
                    if ns.code != NSUserCancelledError {
                        backupAlertTitle = "読み込みエラー"
                        backupAlertMessage = error.localizedDescription
                        showBackupAlert = true
                    }
                }
            }
            .alert(
                "バックアップから復元しますか？",
                isPresented: Binding(
                    get: { pendingRestoreSummary != nil },
                    set: { if !$0 { pendingRestoreSummary = nil; pendingRestoreURL = nil } }
                ),
                presenting: pendingRestoreSummary
            ) { _ in
                Button("キャンセル", role: .cancel) {
                    pendingRestoreSummary = nil
                    pendingRestoreURL = nil
                    pendingRestoreIsFromDrive = false
                }
                Button("復元して置き換える", role: .destructive) {
                    guard let url = pendingRestoreURL else { return }
                    let fromDrive = pendingRestoreIsFromDrive
                    pendingRestoreSummary = nil
                    pendingRestoreURL = nil
                    pendingRestoreIsFromDrive = false
                    do {
                        let restored = try store.restoreBackupArchive(at: url)
                        if fromDrive {
                            driveSync.markDidRestoreFromRemote()
                        }
                        backupAlertTitle = "復元完了"
                        backupAlertMessage = "ノート \(restored.noteCount) 冊・フォルダ \(restored.folderCount) 個（\(formatByteSize(restored.totalBytes))）を復元しました！"
                        showBackupAlert = true
                    } catch {
                        backupAlertTitle = "復元エラー"
                        backupAlertMessage = error.localizedDescription
                        showBackupAlert = true
                    }
                }
            } message: { summary in
                Text("ノート \(summary.noteCount) 冊・フォルダ \(summary.folderCount) 個・PDF \(summary.pdfCount) 件（\(formatByteSize(summary.totalBytes))）の内容に置き換わります。")
            }
            .alert(backupAlertTitle, isPresented: $showBackupAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(backupAlertMessage)
            }
            .task {
                if driveSync.isSignedIn {
                    await driveSync.checkRemoteStatus()
                }
            }
        }
    }

    private var lastBackupLabel: String {
        guard let date = store.lastBackupDate else {
            return "最終バックアップ: まだありません"
        }
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy/M/d H:mm"
        return "最終バックアップ: \(fmt.string(from: date))"
    }

    private func formatDriveDate(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy/M/d H:mm"
        return fmt.string(from: date)
    }

    private func formatByteSize(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: max(bytes, 0))
    }

    private var uaDescription: String {
        switch UserAgentMode(rawValue: uaModeRaw) ?? .standard {
        case .standard:
            return "標準（iPad の Safari と同じ UA）"
        case .desktopSafari:
            return "Mac Safari 互換（デスクトップ版サイトとして表示されることがあります）"
        case .iPadSafari:
            return "iPad Safari 互換（Version/17.6 付き）"
        }
    }

    private func runDiagnostics() {
        webModel.runDOMDiagnostics { text in
            diagnostics = text
            hasDiagnostics = true
            UIPasteboard.general.string = text
            copied = true
        }
    }
}

// MARK: - 課題リストシート（課題 PDF 問題番号抽出 → 1タップで左右同時ジャンプ）

private struct AssignmentListSheet: View {
    @ObservedObject var store: NoteStore
    @ObservedObject var webModel: WebViewModel
    let noteID: UUID
    let isFromScratchpad: Bool
    let activeItemID: UUID?
    let onActivateItem: (UUID) -> Void
    let onSwitchToScratchpad: (AssignmentItem?) -> Void
    let onOpenedProblem: (String) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    enum FilterMode: String, CaseIterable, Identifiable {
        case all = "すべて"
        case undone = "未完了"
        var id: String { rawValue }
    }

    @State private var filter: FilterMode = .all
    @State private var isExtracting = false
    @State private var extractCurrent = 0
    @State private var extractTotal = 0
    @State private var isOpeningItemID: UUID? = nil
    @State private var pendingCandidatesItem: AssignmentItem? = nil
    @State private var pendingCandidates: [ProblemSearchHit] = []
    @State private var pendingOpenInScratchpad = false
    @State private var statusBanner: String? = nil
    @State private var showAddSheet = false
    @State private var lastDebugLog: String = ""
    @State private var showDebugLog = false
    @State private var linkingTargetItem: AssignmentItem? = nil

    private var note: NoteItem? {
        store.notes.first(where: { $0.id == noteID })
    }

    private var allItems: [AssignmentItem] {
        note?.pdfAssignmentItems ?? []
    }

    private var doneCount: Int {
        allItems.filter(\.isDone).count
    }

    private var visibleItems: [AssignmentItem] {
        switch filter {
        case .all: return allItems
        case .undone: return allItems.filter { !$0.isDone }
        }
    }

    private var nextUndone: AssignmentItem? {
        allItems.first(where: { !$0.isDone })
    }

    var body: some View {
        let sheetBg = colorScheme == .dark ? svpKeynoteDarkBg : Color(uiColor: .systemGroupedBackground)
        let navBarBg = colorScheme == .dark
            ? Color(red: 0.11, green: 0.115, blue: 0.125)
            : Color(uiColor: .secondarySystemGroupedBackground)
        let cardBg = colorScheme == .dark
            ? Color(red: 0.13, green: 0.135, blue: 0.15)
            : Color(uiColor: .secondarySystemGroupedBackground)

        NavigationStack {
            VStack(spacing: 0) {
                if isExtracting {
                    extractingBanner
                } else {
                    summaryHeader(cardBg: cardBg)
                }

                if let banner = statusBanner {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundColor(.orange)
                        Text(banner)
                            .font(.caption)
                            .foregroundColor(.primary)
                        Spacer(minLength: 4)
                        Button("目次") {
                            dismiss()
                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                                webModel.openTableOfContents()
                            }
                        }
                        .font(.caption.weight(.bold))
                        Button {
                            statusBanner = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }

                if let candItem = pendingCandidatesItem, !pendingCandidates.isEmpty {
                    candidatePickerSection(for: candItem, hits: pendingCandidates, cardBg: cardBg)
                }

                if !isExtracting && allItems.isEmpty {
                    emptyStateView
                } else if !isExtracting && visibleItems.isEmpty {
                    VStack(spacing: 12) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 40))
                            .foregroundColor(.green)
                        Text("未完了の問題はありません！")
                            .font(.headline)
                        Button("すべて表示") { filter = .all }
                            .font(.subheadline.weight(.semibold))
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                } else {
                    List {
                        ForEach(visibleItems) { item in
                            assignmentRow(item: item)
                                .listRowBackground(cardBg)
                                .contextMenu {
                                    Button {
                                        linkingTargetItem = item
                                    } label: {
                                        Label("既存ルーズリーフを紐付け…", systemImage: "link")
                                    }
                                    if store.linkedLooseLeaf(for: item, in: noteID) != nil {
                                        Button(role: .destructive) {
                                            store.unlinkLooseLeaf(fromAssignmentItem: item.id, in: noteID)
                                        } label: {
                                            Label("ルーズリーフの紐付けを解除", systemImage: "link.badge.plus")
                                        }
                                    }
                                    if item.linkedTextbookPage != nil || item.linkedSlideURL != nil {
                                        Button {
                                            store.updateAssignmentLink(
                                                itemID: item.id,
                                                in: noteID,
                                                textbookPage: nil,
                                                slideURL: nil,
                                                problemTitle: nil,
                                                clearExisting: true
                                            )
                                        } label: {
                                            Label("教材ページのキャッシュをリセット", systemImage: "arrow.counterclockwise")
                                        }
                                    }
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                    Button(role: .destructive) {
                                        store.deleteAssignmentItem(item.id, for: noteID)
                                    } label: {
                                        Label("削除", systemImage: "trash")
                                    }
                                }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(sheetBg)
            .navigationTitle("課題リスト")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(navBarBg, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("問題を手動追加")

                    Button {
                        runExtraction()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .disabled(isExtracting)
                    .accessibilityLabel("PDFから再抽出")
                }
            }
        }
        .modifier(SVPPresentationBackground(color: sheetBg))
        .onAppear {
            if let note = note, (note.pdfAssignmentItems == nil || note.pdfAssignmentItems?.isEmpty == true), !isExtracting {
                runExtraction()
            }
        }
        .sheet(isPresented: $showDebugLog) {
            NavigationStack {
                ScrollView {
                    Text(lastDebugLog.isEmpty ? "まだ解析していません。「再抽出」を押してから開いてください。" : lastDebugLog)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(16)
                        .textSelection(.enabled)
                }
                .navigationTitle("PDF 解析ログ")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("閉じる") { showDebugLog = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("コピー") {
                            UIPasteboard.general.string = lastDebugLog
                        }
                        .disabled(lastDebugLog.isEmpty)
                    }
                }
            }
        }
        .sheet(isPresented: $showAddSheet) {
            AddAssignmentItemSheet(
                pageCount: note?.pdfPageCount ?? 1,
                defaultPage: (note?.pdfCurrentPage ?? 0) + 1
            ) { newItem in
                store.addAssignmentItem(newItem, for: noteID)
            }
        }
        .sheet(item: $linkingTargetItem) { targetItem in
            LooseLeafLinkPickerSheet(
                item: targetItem,
                parentNoteID: noteID,
                store: store
            )
        }
    }

    private var extractingBanner: some View {
        VStack(spacing: 10) {
            HStack {
                ProgressView()
                Text(extractTotal > 0 ? "PDF を解析中… (\(extractCurrent) / \(extractTotal) ページ)" : "PDF を解析中…")
                    .font(.subheadline.weight(.semibold))
                Spacer()
            }
            if extractTotal > 0 {
                ProgressView(value: Double(extractCurrent), total: Double(extractTotal))
            }
            Text("文字データとスキャン画像（OCR）の両方から問題番号を拾っています")
                .font(.caption)
                .foregroundColor(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(16)
    }

    private func summaryHeader(cardBg: Color) -> some View {
        VStack(spacing: 10) {
            if !allItems.isEmpty {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("完了 \(doneCount) / \(allItems.count)")
                            .font(.subheadline.weight(.bold))
                        ProgressView(value: Double(doneCount), total: Double(max(1, allItems.count)))
                            .tint(.green)
                    }
                    if let next = nextUndone {
                        Button {
                            openAssignmentItem(next)
                        } label: {
                            HStack(spacing: 5) {
                                Image(systemName: "play.fill")
                                    .font(.caption)
                                Text("次: \(next.label)")
                                    .font(.caption.weight(.bold))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.accentColor, in: Capsule())
                            .foregroundColor(.white)
                        }
                        .buttonStyle(.plain)
                        .disabled(isOpeningItemID != nil)
                    }
                }
                .padding(12)
                .background(cardBg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                if isFromScratchpad {
                    HStack(spacing: 6) {
                        Image(systemName: "square.and.pencil")
                            .font(.caption.weight(.bold))
                            .foregroundColor(.accentColor)
                        Text("ルーズリーフと連動中 · 問題を選ぶと元の PDF ページも自動で揃います")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                Picker("表示", selection: $filter) {
                    ForEach(FilterMode.allCases) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    private func candidatePickerSection(for item: AssignmentItem, hits: [ProblemSearchHit], cardBg: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("「\(item.label)」の候補（\(hits.count)件）")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.secondary)
                Spacer()
                Button("閉じる") {
                    pendingCandidatesItem = nil
                    pendingCandidates = []
                }
                .font(.caption.weight(.semibold))
            }
            ForEach(hits.prefix(6)) { hit in
                HStack(spacing: 8) {
                    Button {
                        store.updateAssignmentLink(
                            itemID: item.id,
                            in: noteID,
                            textbookPage: hit.pageNum > 0 ? hit.pageNum : nil,
                            slideURL: hit.slideURL.isEmpty ? nil : hit.slideURL,
                            problemTitle: hit.title
                        )
                        webModel.selectSearchHit(hit, preferPaper: false)
                        onActivateItem(item.id)
                        if pendingOpenInScratchpad {
                            onSwitchToScratchpad(item)
                            onOpenedProblem("\(hit.title) のルーズリーフを開きました")
                        } else if isFromScratchpad {
                            onSwitchToScratchpad(item)
                            onOpenedProblem("\(hit.title) のルーズリーフに切替（PDF P\(item.pdfPageIndex + 1)）")
                        } else {
                            onOpenedProblem("\(hit.title) を開きました")
                        }
                        dismiss()
                    } label: {
                        HStack(spacing: 8) {
                            let badge = kindBadgeStyle(forTitle: hit.title)
                            Text(badge.label)
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(badge.color, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(hit.title)（\(hit.pageLabel)）")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                if !hit.snippet.isEmpty {
                                    Text(hit.snippet)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if !hit.slideURL.isEmpty && hit.pageNum > 0 {
                        Button("紙面") {
                            store.updateAssignmentLink(
                                itemID: item.id,
                                in: noteID,
                                textbookPage: hit.pageNum > 0 ? hit.pageNum : nil,
                                slideURL: hit.slideURL.isEmpty ? nil : hit.slideURL,
                                problemTitle: hit.title
                            )
                            webModel.selectSearchHit(hit, preferPaper: true)
                            onActivateItem(item.id)
                            if pendingOpenInScratchpad || isFromScratchpad {
                                onSwitchToScratchpad(item)
                            }
                            onOpenedProblem("\(hit.title)（紙面）を開きました")
                            dismiss()
                        }
                        .font(.caption.weight(.semibold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        .buttonStyle(.plain)
                    }
                }
                .padding(.vertical, 3)
            }
        }
        .padding(12)
        .background(cardBg, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private func assignmentRow(item: AssignmentItem) -> some View {
        let isActive = (activeItemID == item.id)
        let badge = kindBadgeStyle(forKind: item.kindPart)
        return HStack(spacing: 10) {
            Button {
                store.toggleAssignmentDone(item.id, for: noteID)
            } label: {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundColor(item.isDone ? .green : .secondary)
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                openAssignmentItem(item, openScratchpad: isFromScratchpad)
            } label: {
                HStack(spacing: 8) {
                    Text("P\(item.pdfPageIndex + 1)")
                        .font(.system(.caption2, design: .monospaced).weight(.bold))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 3)
                        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: 6, style: .continuous))

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            if !badge.label.isEmpty {
                                Text(badge.label)
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(badge.color.opacity(item.isDone ? 0.45 : 1.0), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            Text(badge.label.isEmpty ? item.label : item.numberPart)
                                .font(.subheadline.weight(.bold))
                                .foregroundColor(item.isDone ? .secondary : .primary)
                                .strikethrough(item.isDone, color: .secondary)
                            if isActive {
                                Text("取組中")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.accentColor)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.accentColor.opacity(0.16), in: Capsule())
                            }
                            if let tp = item.linkedTextbookPage, tp > 0 {
                                Menu {
                                    Button {
                                        openAssignmentItem(item, openScratchpad: false)
                                    } label: {
                                        Label("この教材ページを開く", systemImage: "book")
                                    }
                                    Button(role: .destructive) {
                                        store.updateAssignmentLink(
                                            itemID: item.id,
                                            in: noteID,
                                            textbookPage: nil,
                                            slideURL: nil,
                                            problemTitle: nil,
                                            clearExisting: true
                                        )
                                    } label: {
                                        Label("キャッシュをリセット", systemImage: "arrow.counterclockwise")
                                    }
                                } label: {
                                    HStack(spacing: 2) {
                                        Text("教材P\(tp)")
                                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 9))
                                            .opacity(0.7)
                                    }
                                    .foregroundColor(.teal)
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(Color.teal.opacity(0.14), in: Capsule())
                                }
                            }
                            if let hint = item.bookHint, !hint.isEmpty {
                                Text(hint)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        if let topic = item.topic, !topic.isEmpty {
                            Text(topic)
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 4)

                    if isOpeningItemID == item.id {
                        ProgressView()
                            .scaleEffect(0.8)
                    } else {
                        Image(systemName: "arrow.up.right.square")
                            .font(.subheadline)
                            .foregroundColor(.accentColor)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isOpeningItemID != nil)

            // 各問題専用のルーズリーフを開くボタン（双方向リンク対応・作成済／途中バッジ付き）
            let existingLeaf = store.linkedLooseLeaf(for: item, in: noteID)
            let leafHasWork = existingLeaf.map { store.hasStrokes(for: $0.id) } ?? false
            Button {
                openAssignmentItem(item, openScratchpad: true)
            } label: {
                VStack(spacing: 1) {
                    Image(systemName: leafHasWork ? "pencil.line" : (existingLeaf != nil ? "note.text" : "doc.badge.plus"))
                        .font(.caption.weight(.bold))
                    Text(leafHasWork ? "途中" : (existingLeaf != nil ? "リーフ" : "作成"))
                        .font(.system(size: 9, weight: .bold))
                }
                .foregroundColor(existingLeaf != nil ? .teal : .accentColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    (existingLeaf != nil ? Color.teal : Color.accentColor).opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                )
            }
            .buttonStyle(.plain)
            .disabled(isOpeningItemID != nil)
            .accessibilityLabel("\(item.label) のルーズリーフを開く")
        }
        .padding(.vertical, 2)
    }

    private func kindBadgeStyle(forTitle title: String) -> (label: String, color: Color) {
        let compact = PDFAssignmentExtractor.normalizeCompact(title)
        for prefix in ["重要例題", "基本例題", "応用例題", "発展例題", "演習問題", "例題", "練習", "演習", "EX", "問題"] {
            if compact.contains(prefix) {
                return kindBadgeStyle(forKind: prefix)
            }
        }
        return ("小問", .accentColor)
    }

    private func kindBadgeStyle(forKind kind: String) -> (label: String, color: Color) {
        let color = AssignmentMatcher.kindBadgeColor(forKind: kind)
        switch kind {
        case "基本例題", "重要例題", "応用例題", "発展例題", "例題", "練習", "演習問題", "演習", "問題":
            return (kind, color)
        case "EX":
            return ("EX", color)
        default:
            return ("", color)
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "doc.text.magnifyingglass")
                .font(.system(size: 42))
                .foregroundColor(.secondary)
            Text("問題番号が見つかりませんでした")
                .font(.headline)
            Text("右上の「＋」から手動で追加するか、「再抽出」をお試しください。")
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            HStack(spacing: 12) {
                Button("再抽出") { runExtraction() }
                    .buttonStyle(.bordered)
                Button("手動追加") { showAddSheet = true }
                    .buttonStyle(.borderedProminent)
            }
            if !lastDebugLog.isEmpty {
                Button {
                    showDebugLog = true
                } label: {
                    Label("解析ログを見る", systemImage: "doc.plaintext")
                        .font(.caption.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .padding(.top, 4)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    private func runExtraction() {
        guard let url = store.pdfFileURL(for: noteID) else {
            lastDebugLog = "PDF ファイルが見つかりませんでした (noteID: \(noteID.uuidString))"
            statusBanner = "PDF ファイルの読み込みパスが見つかりませんでした"
            return
        }
        guard !isExtracting else { return }
        let existing = allItems
        isExtracting = true
        extractCurrent = 0
        extractTotal = note?.pdfPageCount ?? 0
        statusBanner = nil
        pendingCandidatesItem = nil
        pendingCandidates = []

        Task {
            let report = await PDFAssignmentExtractor.extractWithReport(
                from: url,
                existing: existing
            ) { current, total in
                self.extractCurrent = current
                self.extractTotal = total
            }
            await MainActor.run {
                self.lastDebugLog = report.debugLog
                store.setAssignmentItems(report.items, for: noteID)
                isExtracting = false
                if report.items.isEmpty {
                    statusBanner = "全\(report.pageCount)ページ解析（OCR \(report.ocrPages)p）で 0件でした。下の「解析ログを見る」で原因確認できます。"
                }
            }
        }
    }

    private func openAssignmentItem(_ item: AssignmentItem, openScratchpad: Bool = false) {
        statusBanner = nil
        pendingCandidatesItem = nil
        pendingCandidates = []
        pendingOpenInScratchpad = openScratchpad
        isOpeningItemID = item.id
        onActivateItem(item.id)

        // 1) 元の PDF ノートをその問題のページへ即移動（メモ用紙中も裏で揃えるので「元へ貼付」がドンピシャ）
        store.setPDFPage(item.pdfPageIndex, for: noteID)

        // 2) 保存済みの確定教材リンクがあれば即座にジャンプ、なければ検索して自動保存
        if let savedURL = item.linkedSlideURL, !savedURL.isEmpty {
            isOpeningItemID = nil
            webModel.openLinkedTextbook(
                pageNum: item.linkedTextbookPage,
                slideURL: savedURL,
                title: item.linkedProblemTitle ?? item.label
            )
            let pLabel = (item.linkedTextbookPage ?? 0) > 0 ? "（P\(item.linkedTextbookPage!)）" : ""
            if openScratchpad || isFromScratchpad {
                onSwitchToScratchpad(item)
                onOpenedProblem("\(item.label)\(pLabel) のルーズリーフ")
            } else {
                onOpenedProblem("\(item.label)\(pLabel) を開きました")
            }
            dismiss()
            return
        }

        // 3) 右の Web 教材で問題番号を検索して、共通マッチャーで種別・単元スコア判定
        webModel.searchProblemNumber(item.searchQuery) { hits, errMsg in
            self.isOpeningItemID = nil
            if hits.isEmpty {
                self.statusBanner = errMsg ?? "「\(item.label)」が見つかりませんでした。右画面で対応する教材を開いてからお試しください。"
                return
            }

            let result = AssignmentMatcher.rankCandidates(item: item, allItems: self.allItems, hits: hits)
            if let best = result.best {
                let isSyntheticDirect = (best.pageNum == 0 && best.pageLabel == "直リンク")
                if !isSyntheticDirect {
                    self.store.updateAssignmentLink(
                        itemID: item.id,
                        in: self.noteID,
                        textbookPage: best.pageNum > 0 ? best.pageNum : nil,
                        slideURL: best.slideURL.isEmpty ? nil : best.slideURL,
                        problemTitle: best.title
                    )
                }
                self.webModel.selectSearchHit(best, preferPaper: false)
                let chapSuffix = best.snippet.isEmpty ? "" : "（\(best.snippet)）"
                if openScratchpad || self.isFromScratchpad {
                    self.onSwitchToScratchpad(item)
                    self.onOpenedProblem("\(best.title)\(chapSuffix) のルーズリーフ")
                } else {
                    self.onOpenedProblem("\(best.title)\(chapSuffix) を開きました")
                }
                self.dismiss()
            } else {
                self.pendingCandidatesItem = item
                self.pendingCandidates = result.ranked
            }
        }
    }
}

private struct LooseLeafLinkPickerSheet: View {
    let item: AssignmentItem
    let parentNoteID: UUID
    @ObservedObject var store: NoteStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let candidates = store.availableLooseLeafsForLinking(parentNoteID: parentNoteID)
        let currentLeafID = store.linkedLooseLeaf(for: item, in: parentNoteID)?.id

        NavigationStack {
            List {
                if candidates.isEmpty {
                    Text("紐付けできるルーズリーフがまだありません")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                } else {
                    ForEach(candidates) { leaf in
                        Button {
                            store.linkLooseLeaf(leaf.id, toAssignmentItem: item.id, in: parentNoteID)
                            dismiss()
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "note.text")
                                    .foregroundColor(.teal)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(leaf.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    if let linked = store.linkedAssignment(for: leaf.id), linked.item.id != item.id {
                                        Text("現在「\(linked.item.label)」に紐付け中")
                                            .font(.caption2)
                                            .foregroundColor(.orange)
                                    } else if let size = leaf.paperSize {
                                        Text(size.title)
                                            .font(.caption2)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                Spacer()
                                if leaf.id == currentLeafID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(.teal)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("「\(item.label)」に紐付け")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
        }
    }
}

private struct AddAssignmentItemSheet: View {
    let pageCount: Int
    let defaultPage: Int
    let onAdd: (AssignmentItem) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var selectedKind = "例題"
    @State private var numberText = ""
    @State private var pdfPage: Int
    @State private var topicText = ""

    private let kinds = ["基本例題", "重要例題", "例題", "練習", "演習", "EX", "問題"]

    init(pageCount: Int, defaultPage: Int, onAdd: @escaping (AssignmentItem) -> Void) {
        self.pageCount = max(1, pageCount)
        self.defaultPage = max(1, min(defaultPage, max(1, pageCount)))
        self.onAdd = onAdd
        _pdfPage = State(initialValue: max(1, min(defaultPage, max(1, pageCount))))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("問題") {
                    Picker("種類", selection: $selectedKind) {
                        ForEach(kinds, id: \.self) { k in
                            Text(k).tag(k)
                        }
                    }
                    TextField("番号（例: 141）", text: $numberText)
                        .keyboardType(.numberPad)
                }
                Section("課題 PDF のページ") {
                    Stepper("P\(pdfPage) / \(pageCount)", value: $pdfPage, in: 1...pageCount)
                }
                Section("メモ（任意）") {
                    TextField("単元名や内容など", text: $topicText)
                }
            }
            .navigationTitle("問題を追加")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("追加") {
                        let num = PDFAssignmentExtractor.normalizeCompact(numberText)
                        let label = "\(selectedKind)\(num)"
                        let item = AssignmentItem(
                            pdfPageIndex: pdfPage - 1,
                            label: label,
                            searchQuery: label,
                            topic: topicText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : topicText.trimmingCharacters(in: .whitespacesAndNewlines)
                        )
                        onAdd(item)
                        dismiss()
                    }
                    .disabled(PDFAssignmentExtractor.normalizeCompact(numberText).isEmpty)
                }
            }
        }
    }
}

// MARK: - バインダー管理シート

private struct BinderManagerSheet: View {
    @ObservedObject var store: NoteStore
    let binderID: UUID
    let onSelectSheet: (UUID) -> Void
    let onUngroup: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var binderName: String = ""
    @State private var showUngroupConfirm = false

    private var binder: NoteItem? {
        store.notes.first(where: { $0.id == binderID })
    }

    private var sheets: [NoteItem] {
        store.binderSheets(for: binderID)
    }

    private var attachableCandidates: [NoteItem] {
        let existingIDs = Set(binder?.binderSheetIDs ?? [])
        return store.notes.filter { !$0.isBinder && !$0.hasPDF && !existingIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("バインダー名") {
                    HStack {
                        TextField("バインダー名", text: $binderName)
                        Button("保存") {
                            store.rename(binderID, to: binderName)
                        }
                        .disabled(binderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                Section {
                    if sheets.isEmpty {
                        Text("シートがありません")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(sheets.enumerated()), id: \.element.id) { idx, sheet in
                            Button {
                                onSelectSheet(sheet.id)
                            } label: {
                                HStack {
                                    Text("\(idx + 1)")
                                        .font(.caption.weight(.bold).monospacedDigit())
                                        .foregroundColor(.white)
                                        .frame(width: 24, height: 24)
                                        .background(Color.teal, in: Circle())
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(sheet.title)
                                            .foregroundColor(.primary)
                                        Text("\(sheet.paperStyle.title)\(sheet.paperSize.map { $0 == .unlimited ? "" : " · \($0.title)\(sheet.isLandscapePaper == true ? "横" : "縦")" } ?? "")")
                                            .font(.caption)
                                            .foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    if store.selectedNoteID == sheet.id {
                                        Image(systemName: "checkmark")
                                            .foregroundColor(.accentColor)
                                    }
                                }
                            }
                            .swipeActions(edge: .trailing) {
                                Button("外す", role: .destructive) {
                                    store.removeSheet(sheet.id, from: binderID)
                                }
                            }
                        }
                        .onMove { from, to in
                            var ids = sheets.map(\.id)
                            ids.move(fromOffsets: from, toOffset: to)
                            store.reorderBinderSheets(binderID, newOrder: ids)
                        }
                    }
                } header: {
                    Text("含まれるシート（ドラッグで並び替え）")
                } footer: {
                    Text("左スワイプでバインダーから外せます（元の書き込みは単体ルーズリーフとして残ります）。")
                }

                Section {
                    Button {
                        if let newID = store.addSheet(to: binderID) {
                            onSelectSheet(newID)
                        }
                    } label: {
                        Label("新しいルーズリーフを追加", systemImage: "note.text.badge.plus")
                    }

                    if !attachableCandidates.isEmpty {
                        Menu {
                            ForEach(attachableCandidates) { candidate in
                                Button(candidate.title) {
                                    store.attachSheets([candidate.id], to: binderID)
                                }
                            }
                        } label: {
                            Label("既存のルーズリーフを追加", systemImage: "plus.square.on.square")
                        }
                    }
                }

                Section {
                    Button(role: .destructive) {
                        showUngroupConfirm = true
                    } label: {
                        Label("バインダーを解除（バラす）", systemImage: "square.stack.3d.down.right")
                    }
                } footer: {
                    Text("解除しても中のルーズリーフと書き込みは削除されず、すべて単体で残ります。")
                }
            }
            .navigationTitle(binder?.title ?? "バインダー")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("閉じる") { dismiss() }
                }
            }
            .onAppear {
                binderName = binder?.title ?? ""
            }
            .confirmationDialog("バインダーを解除しますか？", isPresented: $showUngroupConfirm, titleVisibility: .visible) {
                Button("解除する（シートは残す）", role: .destructive) {
                    store.ungroupBinder(binderID)
                    onUngroup()
                }
                Button("キャンセル", role: .cancel) {}
            }
        }
    }
}

