import Foundation
import SwiftUI
import UIKit
import PencilKit
import PDFKit
import Vision
import Compression
import UniformTypeIdentifiers

// MARK: - モード

enum WorkspaceMode: String, CaseIterable, Identifiable {
    case noteOnly
    case split
    case overlay

    var id: String { rawValue }

    var title: String {
        switch self {
        case .noteOnly: return "ノートのみ"
        case .split: return "スプリット"
        case .overlay: return "重ね書き"
        }
    }

    var symbolName: String {
        switch self {
        case .noteOnly: return "doc.text"
        case .split: return "rectangle.split.2x1"
        case .overlay: return "square.on.square"
        }
    }
}

enum PaperStyle: String, CaseIterable, Identifiable, Codable {
    case grid
    case dots
    case plain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .grid: return "方眼"
        case .dots: return "ドット"
        case .plain: return "無地"
        }
    }
}

// MARK: - ルーズリーフの用紙サイズ制限

enum LooseLeafPaperSize: String, CaseIterable, Identifiable, Codable {
    case a4
    case b5
    case a5
    case b4
    case unlimited

    var id: String { rawValue }

    var title: String {
        switch self {
        case .a4: return "A4"
        case .b5: return "B5"
        case .a5: return "A5"
        case .b4: return "B4"
        case .unlimited: return "無制限"
        }
    }

    var dimensionText: String {
        switch self {
        case .a4: return "210 × 297 mm"
        case .b5: return "182 × 257 mm"
        case .a5: return "148 × 210 mm"
        case .b4: return "257 × 364 mm"
        case .unlimited: return "縦スクロール自由"
        }
    }

    /// 縦向き基準の比率用サイズ（nil = 無制限）
    var aspectSize: CGSize? {
        switch self {
        case .a4: return CGSize(width: 794, height: 1123)
        case .b5: return CGSize(width: 688, height: 971)
        case .a5: return CGSize(width: 559, height: 794)
        case .b4: return CGSize(width: 971, height: 1376)
        case .unlimited: return nil
        }
    }
}

enum PDFDisplayMode: String, CaseIterable, Identifiable, Codable {
    case continuous
    case paged

    var id: String { rawValue }

    var title: String {
        switch self {
        case .continuous: return "連続"
        case .paged: return "手動"
        }
    }
}

// MARK: - 課題 PDF から抽出した問題項目

struct AssignmentItem: Identifiable, Codable, Equatable {
    var id: UUID
    /// PDF のページ番号（0始まり）
    var pdfPageIndex: Int
    /// 表示ラベル（例: "例題141", "重要例題147", "練習45"）
    var label: String
    /// 教材内検索にそのまま渡す正規化クエリ（例: "例題141"）
    var searchQuery: String
    /// PDF に書かれていた教材ヒント（例: "参考書"）
    var bookHint: String?
    /// 問題の見出し・単元名（例: "三角方程式の解法: sinθ, cosθ, tan"）
    var topic: String?
    var isDone: Bool
    /// この問題番号に紐付けられたルーズリーフ（`NoteItem.id`）
    var linkedLooseLeafID: UUID?
    /// 確定した教材のページ番号（例: 233）
    var linkedTextbookPage: Int?
    /// 確定した小問スライド URL
    var linkedSlideURL: String?
    /// 確定した教材側の問題タイトル（例: "基本例題136 75° の三角比"）
    var linkedProblemTitle: String?

    init(
        id: UUID = UUID(),
        pdfPageIndex: Int,
        label: String,
        searchQuery: String? = nil,
        bookHint: String? = nil,
        topic: String? = nil,
        isDone: Bool = false,
        linkedLooseLeafID: UUID? = nil,
        linkedTextbookPage: Int? = nil,
        linkedSlideURL: String? = nil,
        linkedProblemTitle: String? = nil
    ) {
        self.id = id
        self.pdfPageIndex = max(0, pdfPageIndex)
        self.label = label
        self.searchQuery = searchQuery ?? label
        self.bookHint = bookHint
        self.topic = topic
        self.isDone = isDone
        self.linkedLooseLeafID = linkedLooseLeafID
        self.linkedTextbookPage = linkedTextbookPage
        self.linkedSlideURL = linkedSlideURL
        self.linkedProblemTitle = linkedProblemTitle
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        pdfPageIndex = max(0, try c.decodeIfPresent(Int.self, forKey: .pdfPageIndex) ?? 0)
        label = try c.decode(String.self, forKey: .label)
        searchQuery = try c.decodeIfPresent(String.self, forKey: .searchQuery) ?? label
        bookHint = try c.decodeIfPresent(String.self, forKey: .bookHint)
        topic = try c.decodeIfPresent(String.self, forKey: .topic)
        isDone = try c.decodeIfPresent(Bool.self, forKey: .isDone) ?? false
        linkedLooseLeafID = try c.decodeIfPresent(UUID.self, forKey: .linkedLooseLeafID)
        linkedTextbookPage = try c.decodeIfPresent(Int.self, forKey: .linkedTextbookPage)
        linkedSlideURL = try c.decodeIfPresent(String.self, forKey: .linkedSlideURL)
        linkedProblemTitle = try c.decodeIfPresent(String.self, forKey: .linkedProblemTitle)
    }

    /// 種類部分（例: "基本例題", "重要例題", "応用例題", "発展例題", "例題", "練習", "EX"）
    var kindPart: String {
        let compact = PDFAssignmentExtractor.normalizeCompact(label)
        let prefixes = ["重要例題", "基本例題", "応用例題", "発展例題", "演習問題", "例題", "練習", "演習", "EX", "Ex", "ex", "問題", "研究", "重要", "基本"]
        for p in prefixes where compact.hasPrefix(p) {
            return p.lowercased() == "ex" ? "EX" : p
        }
        return ""
    }

    /// 番号部分（例: "136"）
    var numberPart: String {
        let compact = PDFAssignmentExtractor.normalizeCompact(label)
        let k = kindPart
        if !k.isEmpty && compact.hasPrefix(k) {
            let rest = String(compact.dropFirst(k.count))
            if !rest.isEmpty { return rest }
        }
        return compact.filter(\.isNumber)
    }

    /// 裸の「例題」ではなく「基本例題 / 重要例題 / 応用例題 / 発展例題」かどうか
    var isSpecificExample: Bool {
        switch kindPart {
        case "基本例題", "重要例題", "応用例題", "発展例題":
            return true
        default:
            return false
        }
    }
}

// MARK: - フォルダ

struct NoteFolder: Identifiable, Codable, Equatable {
    static let palette: [(name: String, hex: String)] = [
        ("ブルー", "#3B82F6"),
        ("インディゴ", "#6366F1"),
        ("ティール", "#14B8A6"),
        ("グリーン", "#22C55E"),
        ("オレンジ", "#F97316"),
        ("ピンク", "#EC4899"),
        ("パープル", "#A855F7"),
        ("グレー", "#64748B")
    ]

    var id: UUID
    var name: String
    var colorHex: String
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        colorHex: String = "#3B82F6",
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        colorHex = try c.decodeIfPresent(String.self, forKey: .colorHex) ?? "#3B82F6"
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
    }
}

// MARK: - ノートのメタデータ

struct NoteItem: Identifiable, Codable, Equatable {
    static let defaultCanvasHeight: CGFloat = 1800
    static let minimumCanvasHeight: CGFloat = 600
    static let maximumCanvasHeight: CGFloat = 20000
    static let heightStep: CGFloat = 600

    var id: UUID
    var title: String
    var paperStyle: PaperStyle
    var canvasHeight: CGFloat
    var createdAt: Date
    var updatedAt: Date
    var sourceURL: String?
    var hasScreenshot: Bool
    var pdfFileName: String?
    var pdfTitle: String?
    var pdfPageCount: Int
    var pdfCurrentPage: Int
    var pdfDisplayMode: PDFDisplayMode
    var pdfCanonicalWidth: CGFloat?
    /// ルーズリーフとして分岐作成したときの戻り先ノート ID
    var returnNoteID: UUID?
    /// 問題ごとのルーズリーフであるときの対象課題問題 ID（nil = ノート全体の汎用ルーズリーフ）
    var assignmentItemID: UUID?
    /// 課題 PDF から抽出した問題リスト（nil = 未解析）
    var pdfAssignmentItems: [AssignmentItem]?
    /// ライブラリで所属しているフォルダ ID（nil = ルート）
    var folderID: UUID?
    /// ライブラリでのピン留め
    var isPinned: Bool
    /// GoodNotes 風の表紙カラー（hex、nil なら既定のスカイブルー）
    var coverColorHex: String?
    /// 単体で作成されたルーズリーフかどうか（nil = 従来の戻り先付き判定）
    var isStandaloneLooseLeaf: Bool?
    /// ルーズリーフの用紙サイズ制限（nil = 無制限）
    var paperSize: LooseLeafPaperSize?
    /// ルーズリーフが横向きかどうか（nil / false = 縦向き）
    var isLandscapePaper: Bool?
    /// ノートごとの表示モード（nil = 既定の .noteOnly）
    var workspaceModeRaw: String?
    /// 複数ルーズリーフをまとめたバインダーのシート ID 一覧（nil = 通常ノート / 単体ルーズリーフ）
    var binderSheetIDs: [UUID]?

    var isBinder: Bool {
        binderSheetIDs != nil
    }

    func paperSheetPointSize() -> CGSize? {
        guard let base = paperSize?.aspectSize else { return nil }
        return (isLandscapePaper == true) ? CGSize(width: base.height, height: base.width) : base
    }

    var hasPDF: Bool {
        pdfFileName != nil && pdfPageCount > 0
    }

    var isScratchpad: Bool {
        returnNoteID != nil || isStandaloneLooseLeaf == true
    }

    var isNoteScratchpad: Bool {
        returnNoteID != nil
    }

    init(
        id: UUID = UUID(),
        title: String,
        paperStyle: PaperStyle = .grid,
        canvasHeight: CGFloat = NoteItem.defaultCanvasHeight,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        sourceURL: String? = nil,
        hasScreenshot: Bool = false,
        pdfFileName: String? = nil,
        pdfTitle: String? = nil,
        pdfPageCount: Int = 0,
        pdfCurrentPage: Int = 0,
        pdfDisplayMode: PDFDisplayMode = .continuous,
        pdfCanonicalWidth: CGFloat? = nil,
        returnNoteID: UUID? = nil,
        assignmentItemID: UUID? = nil,
        pdfAssignmentItems: [AssignmentItem]? = nil,
        folderID: UUID? = nil,
        isPinned: Bool = false,
        coverColorHex: String? = nil,
        isStandaloneLooseLeaf: Bool? = nil,
        paperSize: LooseLeafPaperSize? = nil,
        isLandscapePaper: Bool? = nil,
        workspaceModeRaw: String? = nil,
        binderSheetIDs: [UUID]? = nil
    ) {
        self.id = id
        self.title = title
        self.paperStyle = paperStyle
        self.canvasHeight = canvasHeight
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.sourceURL = sourceURL
        self.hasScreenshot = hasScreenshot
        self.pdfFileName = pdfFileName
        self.pdfTitle = pdfTitle
        self.pdfPageCount = pdfPageCount
        self.pdfCurrentPage = pdfCurrentPage
        self.pdfDisplayMode = pdfDisplayMode
        self.pdfCanonicalWidth = pdfCanonicalWidth
        self.returnNoteID = returnNoteID
        self.assignmentItemID = assignmentItemID
        self.pdfAssignmentItems = pdfAssignmentItems
        self.folderID = folderID
        self.isPinned = isPinned
        self.coverColorHex = coverColorHex
        self.isStandaloneLooseLeaf = isStandaloneLooseLeaf
        self.paperSize = paperSize
        self.isLandscapePaper = isLandscapePaper
        self.workspaceModeRaw = workspaceModeRaw
        self.binderSheetIDs = binderSheetIDs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        title = try c.decode(String.self, forKey: .title)
        paperStyle = try c.decodeIfPresent(PaperStyle.self, forKey: .paperStyle) ?? .grid
        canvasHeight = try c.decodeIfPresent(CGFloat.self, forKey: .canvasHeight) ?? NoteItem.defaultCanvasHeight
        createdAt = try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date()
        sourceURL = try c.decodeIfPresent(String.self, forKey: .sourceURL)
        hasScreenshot = try c.decodeIfPresent(Bool.self, forKey: .hasScreenshot) ?? false
        pdfFileName = try c.decodeIfPresent(String.self, forKey: .pdfFileName)
        pdfTitle = try c.decodeIfPresent(String.self, forKey: .pdfTitle)
        pdfPageCount = try c.decodeIfPresent(Int.self, forKey: .pdfPageCount) ?? 0
        pdfCurrentPage = try c.decodeIfPresent(Int.self, forKey: .pdfCurrentPage) ?? 0
        pdfDisplayMode = try c.decodeIfPresent(PDFDisplayMode.self, forKey: .pdfDisplayMode) ?? .continuous
        pdfCanonicalWidth = try c.decodeIfPresent(CGFloat.self, forKey: .pdfCanonicalWidth)
        returnNoteID = try c.decodeIfPresent(UUID.self, forKey: .returnNoteID)
        assignmentItemID = try c.decodeIfPresent(UUID.self, forKey: .assignmentItemID)
        pdfAssignmentItems = try c.decodeIfPresent([AssignmentItem].self, forKey: .pdfAssignmentItems)
        folderID = try c.decodeIfPresent(UUID.self, forKey: .folderID)
        isPinned = try c.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
        coverColorHex = try c.decodeIfPresent(String.self, forKey: .coverColorHex)
        isStandaloneLooseLeaf = try c.decodeIfPresent(Bool.self, forKey: .isStandaloneLooseLeaf)
        paperSize = try c.decodeIfPresent(LooseLeafPaperSize.self, forKey: .paperSize)
        isLandscapePaper = try c.decodeIfPresent(Bool.self, forKey: .isLandscapePaper)
        workspaceModeRaw = try c.decodeIfPresent(String.self, forKey: .workspaceModeRaw)
        binderSheetIDs = try c.decodeIfPresent([UUID].self, forKey: .binderSheetIDs)
    }
}

// MARK: - ノートストア（保存・読込・選択）

final class NoteStore: ObservableObject {
    @Published var notes: [NoteItem] = []
    @Published var folders: [NoteFolder] = []
    @Published var selectedNoteID: UUID?
    @Published private(set) var screenshots: [UUID: UIImage] = [:]
    @Published private(set) var pdfDocuments: [UUID: PDFDocument] = [:]
    @Published private(set) var thumbnailVersion: Int = 0

    private struct ThumbnailCacheEntry {
        var stamp: Date
        var style: PaperStyle
        var hasPDF: Bool
        var displayMode: PDFDisplayMode
        var isDark: Bool
        var image: UIImage
    }

    private var thumbnailCache: [UUID: ThumbnailCacheEntry] = [:]
    private var splitDrawings: [UUID: PKDrawing] = [:]
    private var pdfPageDrawings: [String: PKDrawing] = [:]
    private var overlayDrawings: [UUID: PKDrawing] = [:]
    private var dirtySplit: Set<UUID> = []
    private var dirtyPDFPages: Set<String> = []
    private var dirtyOverlay: Set<UUID> = []
    private var pendingUpdatedAt: [UUID: Date] = [:]
    private var dirtyIndex: Bool = false
    private var dirtyFolders: Bool = false
    private var saveWorkItem: DispatchWorkItem?
    private var isRestoringBackup: Bool = false
    private var isSavingBatch: Bool = false
    /// ノート・手書き・フォルダがディスクへ保存された直後に呼ばれるフック（Google ドライブ自動同期用）。
    var onDataSaved: (() -> Void)? = nil

    private let baseDirectory: URL
    private let lastSelectedKey = "\(AppConfig.storageKeyPrefix).lastSelectedNoteID"
    private let lastScratchpadPaperStyleKey = "\(AppConfig.storageKeyPrefix).lastScratchpadPaperStyle"

    /// ノート内で作るルーズリーフの罫線：直前に作った（または罫線を変えた）ルーズリーフの設定を覚え、
    /// 履歴がなければ無地から始める。
    var preferredScratchpadPaperStyle: PaperStyle {
        if let raw = UserDefaults.standard.string(forKey: lastScratchpadPaperStyleKey),
           let style = PaperStyle(rawValue: raw) {
            return style
        }
        return .plain
    }

    func rememberScratchpadPaperStyle(_ style: PaperStyle) {
        UserDefaults.standard.set(style.rawValue, forKey: lastScratchpadPaperStyleKey)
    }
    private let saveDebounce: TimeInterval = 0.6

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        baseDirectory = docs.appendingPathComponent(AppConfig.storageFolderName, isDirectory: true)
        try? FileManager.default.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        load()
    }

    // MARK: 選択中のノート

    var selectedNote: NoteItem? {
        if let id = selectedNoteID, let found = notes.first(where: { $0.id == id }) {
            return found
        }
        return notes.first
    }

    var selectedIndex: Int? {
        guard let note = selectedNote else { return nil }
        return notes.firstIndex(where: { $0.id == note.id })
    }

    // MARK: 選択

    func select(_ id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        guard selectedNoteID != id else { return }
        flush()
        selectedNoteID = id
        UserDefaults.standard.set(id.uuidString, forKey: lastSelectedKey)
    }

    func selectPrevious() {
        guard let index = selectedIndex, index > 0 else { return }
        select(notes[index - 1].id)
    }

    func selectNext() {
        guard let index = selectedIndex, index < notes.count - 1 else { return }
        select(notes[index + 1].id)
    }

    // MARK: ノートの作成・変更・削除

    @discardableResult
    func addNote(
        title: String? = nil,
        paperStyle: PaperStyle = .grid,
        folderID: UUID? = nil
    ) -> UUID {
        flush()
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let name = trimmed.isEmpty ? makeUniqueTitle() : trimmed
        let note = NoteItem(title: name, paperStyle: paperStyle, folderID: folderID)
        notes.append(note)
        splitDrawings[note.id] = PKDrawing()
        overlayDrawings[note.id] = PKDrawing()
        selectedNoteID = note.id
        UserDefaults.standard.set(note.id.uuidString, forKey: lastSelectedKey)
        dirtyIndex = true
        saveIndexNow()
        return note.id
    }

    @discardableResult
    func addLooseLeaf(
        title: String? = nil,
        paperStyle: PaperStyle = .grid,
        paperSize: LooseLeafPaperSize = .a4,
        isLandscape: Bool = false,
        folderID: UUID? = nil
    ) -> UUID {
        flush()
        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let existing = Set(notes.map(\.title))
        var name = trimmed
        if name.isEmpty {
            var idx = 1
            while existing.contains("ルーズリーフ \(idx)") {
                idx += 1
            }
            name = "ルーズリーフ \(idx)"
        }
        let targetH: CGFloat = {
            guard let base = paperSize.aspectSize else { return NoteItem.defaultCanvasHeight }
            return isLandscape ? base.width : base.height
        }()
        let note = NoteItem(
            title: name,
            paperStyle: paperStyle,
            canvasHeight: targetH,
            folderID: folderID,
            isStandaloneLooseLeaf: true,
            paperSize: paperSize,
            isLandscapePaper: isLandscape
        )
        notes.append(note)
        splitDrawings[note.id] = PKDrawing()
        overlayDrawings[note.id] = PKDrawing()
        selectedNoteID = note.id
        UserDefaults.standard.set(note.id.uuidString, forKey: lastSelectedKey)
        dirtyIndex = true
        saveIndexNow()
        return note.id
    }

    /// PDF を読み込んで新しいノートを作成して返す（失敗時はゴミノートを残さない）
    func addNoteWithPDF(from pickedURL: URL, folderID: UUID? = nil) -> (noteID: UUID?, error: String?) {
        let baseName = pickedURL.deletingPathExtension().lastPathComponent
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let title = baseName.isEmpty ? makeUniqueTitle() : baseName
        let id = addNote(title: title, paperStyle: .plain, folderID: folderID)
        if let err = attachPDF(from: pickedURL, for: id) {
            deleteNote(id)
            return (nil, err)
        }
        return (id, nil)
    }

    func moveNote(_ id: UUID, to folderID: UUID?) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].folderID != folderID else { return }
        notes[index].folderID = folderID
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func moveNotes(_ ids: Set<UUID>, to folderID: UUID?) {
        guard !ids.isEmpty else { return }
        var changed = false
        let now = Date()
        for index in notes.indices where ids.contains(notes[index].id) && notes[index].returnNoteID == nil {
            if notes[index].folderID != folderID {
                notes[index].folderID = folderID
                notes[index].updatedAt = now
                changed = true
            }
        }
        if changed {
            dirtyIndex = true
            saveIndexNow()
        }
    }

    func setPinned(_ pinned: Bool, for ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        var changed = false
        for index in notes.indices where ids.contains(notes[index].id) {
            if notes[index].isPinned != pinned {
                notes[index].isPinned = pinned
                changed = true
            }
        }
        if changed {
            dirtyIndex = true
            saveIndexNow()
        }
    }

    func deleteNotes(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        for id in ids {
            deleteNote(id)
        }
    }

    func deleteFolders(_ ids: Set<UUID>) {
        guard !ids.isEmpty else { return }
        for id in ids {
            deleteFolder(id)
        }
    }

    // MARK: バインダー（複数ルーズリーフの結合・管理）

    /// いずれかのバインダーに所属しているシート ID の集合
    var sheetIDsInBinders: Set<UUID> {
        var ids = Set<UUID>()
        for note in notes {
            if let list = note.binderSheetIDs {
                ids.formUnion(list)
            }
        }
        return ids
    }

    func binderSheets(for binderID: UUID) -> [NoteItem] {
        guard let binder = notes.first(where: { $0.id == binderID }),
              let ids = binder.binderSheetIDs else { return [] }
        return ids.compactMap { sid in notes.first(where: { $0.id == sid }) }
    }

    func binderContaining(_ sheetID: UUID) -> NoteItem? {
        notes.first { note in
            note.binderSheetIDs?.contains(sheetID) == true
        }
    }

    @discardableResult
    func createBinder(title: String? = nil, sheetIDs: [UUID], folderID: UUID? = nil) -> UUID {
        flush()
        let validIDs = sheetIDs.filter { sid in
            notes.contains(where: { $0.id == sid && !$0.isBinder && !$0.hasPDF })
        }
        // 重複を除いて順序を保持
        var seen = Set<UUID>()
        let uniqueIDs = validIDs.filter { seen.insert($0).inserted }

        let trimmed = title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let existing = Set(notes.map(\.title))
        var name = trimmed
        if name.isEmpty {
            var idx = 1
            while existing.contains("バインダー \(idx)") {
                idx += 1
            }
            name = "バインダー \(idx)"
        }

        // 他バインダーに含まれていたシートは移籍する
        for i in notes.indices where notes[i].binderSheetIDs != nil {
            let filtered = (notes[i].binderSheetIDs ?? []).filter { !uniqueIDs.contains($0) }
            if filtered.count != (notes[i].binderSheetIDs?.count ?? 0) {
                notes[i].binderSheetIDs = filtered
                notes[i].updatedAt = Date()
            }
        }

        let binder = NoteItem(
            title: name,
            paperStyle: .grid,
            folderID: folderID,
            binderSheetIDs: uniqueIDs
        )
        notes.append(binder)
        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion &+= 1
        return binder.id
    }

    @discardableResult
    func addAssignmentSheet(
        for returnNoteID: UUID,
        assignmentItemID: UUID? = nil,
        title: String,
        paperStyle: PaperStyle = .grid,
        paperSize: LooseLeafPaperSize = .a4,
        isLandscape: Bool = false,
        workspaceMode: WorkspaceMode = .split,
        folderID: UUID? = nil
    ) -> UUID {
        let newID = addLooseLeaf(
            title: title,
            paperStyle: paperStyle,
            paperSize: paperSize,
            isLandscape: isLandscape,
            folderID: folderID
        )
        if let idx = notes.firstIndex(where: { $0.id == newID }) {
            notes[idx].returnNoteID = returnNoteID
            notes[idx].assignmentItemID = assignmentItemID
            notes[idx].isStandaloneLooseLeaf = nil
            notes[idx].workspaceModeRaw = workspaceMode.rawValue
            dirtyIndex = true
            saveIndexNow()
            thumbnailVersion &+= 1
        }
        return newID
    }

    @discardableResult
    func addSheet(
        to binderID: UUID,
        paperStyle: PaperStyle = .grid,
        paperSize: LooseLeafPaperSize = .a4,
        isLandscape: Bool = false
    ) -> UUID? {
        guard let bIdx = notes.firstIndex(where: { $0.id == binderID && $0.isBinder }) else { return nil }
        let folderID = notes[bIdx].folderID
        let sheetID = addLooseLeaf(
            paperStyle: paperStyle,
            paperSize: paperSize,
            isLandscape: isLandscape,
            folderID: folderID
        )
        if let updatedIdx = notes.firstIndex(where: { $0.id == binderID }) {
            var list = notes[updatedIdx].binderSheetIDs ?? []
            list.append(sheetID)
            notes[updatedIdx].binderSheetIDs = list
            notes[updatedIdx].updatedAt = Date()
            dirtyIndex = true
            saveIndexNow()
            thumbnailVersion &+= 1
        }
        return sheetID
    }

    func attachSheets(_ sheetIDs: [UUID], to binderID: UUID) {
        guard let bIdx = notes.firstIndex(where: { $0.id == binderID && $0.isBinder }) else { return }
        var current = notes[bIdx].binderSheetIDs ?? []
        var changed = false
        for sid in sheetIDs {
            guard sid != binderID,
                  notes.contains(where: { $0.id == sid && !$0.isBinder && !$0.hasPDF }) else { continue }
            // 他バインダーから外す
            for i in notes.indices where i != bIdx && notes[i].binderSheetIDs?.contains(sid) == true {
                notes[i].binderSheetIDs?.removeAll { $0 == sid }
            }
            if !current.contains(sid) {
                current.append(sid)
                changed = true
            }
        }
        if changed {
            notes[bIdx].binderSheetIDs = current
            notes[bIdx].updatedAt = Date()
            dirtyIndex = true
            saveIndexNow()
            thumbnailVersion &+= 1
        }
    }

    func removeSheet(_ sheetID: UUID, from binderID: UUID) {
        guard let bIdx = notes.firstIndex(where: { $0.id == binderID && $0.isBinder }) else { return }
        guard notes[bIdx].binderSheetIDs?.contains(sheetID) == true else { return }
        notes[bIdx].binderSheetIDs?.removeAll { $0 == sheetID }
        notes[bIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion &+= 1
    }

    func reorderBinderSheets(_ binderID: UUID, newOrder: [UUID]) {
        guard let bIdx = notes.firstIndex(where: { $0.id == binderID && $0.isBinder }) else { return }
        notes[bIdx].binderSheetIDs = newOrder
        notes[bIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion &+= 1
    }

    func ungroupBinder(_ binderID: UUID) {
        guard notes.contains(where: { $0.id == binderID && $0.isBinder }) else { return }
        deleteNote(binderID)
    }

    func togglePin(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].isPinned.toggle()
        dirtyIndex = true
        saveIndexNow()
    }

    func setCoverColor(_ colorHex: String, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].coverColorHex = colorHex
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func setPaperOrientation(_ isLandscape: Bool, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard (notes[index].isLandscapePaper ?? false) != isLandscape else { return }
        notes[index].isLandscapePaper = isLandscape
        if let base = notes[index].paperSize?.aspectSize {
            notes[index].canvasHeight = isLandscape ? base.width : base.height
        }
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
        invalidateThumbnail(for: id)
    }

    func scratchpad(for sourceID: UUID, assignmentItemID: UUID? = nil) -> NoteItem? {
        if let aid = assignmentItemID {
            if let parent = notes.first(where: { $0.id == sourceID }),
               let item = parent.pdfAssignmentItems?.first(where: { $0.id == aid }),
               let linkedID = item.linkedLooseLeafID,
               let linkedNote = notes.first(where: { $0.id == linkedID }) {
                return linkedNote
            }
            return notes.first(where: { $0.returnNoteID == sourceID && $0.assignmentItemID == aid })
                ?? notes.first(where: { $0.assignmentItemID == aid })
        }
        return notes.first(where: { $0.returnNoteID == sourceID && $0.assignmentItemID == nil })
    }

    /// 問題番号に紐付けられたルーズリーフを取得（双方向 ID → レガシー参照の順で解決）
    func linkedLooseLeaf(for item: AssignmentItem, in parentNoteID: UUID) -> NoteItem? {
        if let linkedID = item.linkedLooseLeafID,
           let note = notes.first(where: { $0.id == linkedID }) {
            return note
        }
        return scratchpad(for: parentNoteID, assignmentItemID: item.id)
    }

    /// ルーズリーフ ID から逆引きで親課題ノートと問題番号を取得
    func linkedAssignment(for looseLeafID: UUID) -> (parentNote: NoteItem, item: AssignmentItem)? {
        for parent in notes {
            if let items = parent.pdfAssignmentItems,
               let found = items.first(where: { $0.linkedLooseLeafID == looseLeafID }) {
                return (parent, found)
            }
        }
        if let leaf = notes.first(where: { $0.id == looseLeafID }),
           let aid = leaf.assignmentItemID {
            if let rid = leaf.returnNoteID,
               let parent = notes.first(where: { $0.id == rid }),
               let found = parent.pdfAssignmentItems?.first(where: { $0.id == aid }) {
                return (parent, found)
            }
            for parent in notes {
                if let found = parent.pdfAssignmentItems?.first(where: { $0.id == aid }) {
                    return (parent, found)
                }
            }
        }
        return nil
    }

    /// 問題番号と既存ルーズリーフを双方向で紐付ける
    func linkLooseLeaf(_ looseLeafID: UUID, toAssignmentItem itemID: UUID, in parentNoteID: UUID) {
        guard let pIdx = notes.firstIndex(where: { $0.id == parentNoteID }),
              var items = notes[pIdx].pdfAssignmentItems,
              let iIdx = items.firstIndex(where: { $0.id == itemID }),
              let lIdx = notes.firstIndex(where: { $0.id == looseLeafID }) else { return }

        if let prevLeafID = items[iIdx].linkedLooseLeafID, prevLeafID != looseLeafID,
           let prevIdx = notes.firstIndex(where: { $0.id == prevLeafID }),
           notes[prevIdx].assignmentItemID == itemID {
            notes[prevIdx].assignmentItemID = nil
        }
        if let prevAID = notes[lIdx].assignmentItemID, prevAID != itemID {
            for np in notes.indices {
                if var arr = notes[np].pdfAssignmentItems,
                   let ai = arr.firstIndex(where: { $0.id == prevAID && $0.linkedLooseLeafID == looseLeafID }) {
                    arr[ai].linkedLooseLeafID = nil
                    notes[np].pdfAssignmentItems = arr
                }
            }
        }

        items[iIdx].linkedLooseLeafID = looseLeafID
        notes[pIdx].pdfAssignmentItems = items
        notes[pIdx].updatedAt = Date()

        notes[lIdx].assignmentItemID = itemID
        if notes[lIdx].returnNoteID == nil {
            notes[lIdx].returnNoteID = parentNoteID
        }
        notes[lIdx].updatedAt = Date()

        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion &+= 1
    }

    /// 問題番号とルーズリーフの紐付けを解除（ルーズリーフ自体は削除しない）
    func unlinkLooseLeaf(fromAssignmentItem itemID: UUID, in parentNoteID: UUID) {
        guard let pIdx = notes.firstIndex(where: { $0.id == parentNoteID }),
              var items = notes[pIdx].pdfAssignmentItems,
              let iIdx = items.firstIndex(where: { $0.id == itemID }) else { return }

        let oldLeafID = items[iIdx].linkedLooseLeafID
        items[iIdx].linkedLooseLeafID = nil
        notes[pIdx].pdfAssignmentItems = items
        notes[pIdx].updatedAt = Date()

        for nIdx in notes.indices {
            if (notes[nIdx].id == oldLeafID || (notes[nIdx].returnNoteID == parentNoteID && notes[nIdx].assignmentItemID == itemID)),
               notes[nIdx].assignmentItemID == itemID {
                notes[nIdx].assignmentItemID = nil
            }
        }

        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion &+= 1
    }

    /// 問題番号の確定済み教材ページ・スライドURL・タイトルを保存
    func updateAssignmentLink(
        itemID: UUID,
        in parentNoteID: UUID,
        textbookPage: Int?,
        slideURL: String?,
        problemTitle: String?,
        clearExisting: Bool = false
    ) {
        guard let pIdx = notes.firstIndex(where: { $0.id == parentNoteID }),
              var items = notes[pIdx].pdfAssignmentItems,
              let iIdx = items.firstIndex(where: { $0.id == itemID }) else { return }
        if clearExisting {
            items[iIdx].linkedTextbookPage = nil
            items[iIdx].linkedSlideURL = nil
            items[iIdx].linkedProblemTitle = nil
        } else {
            if let p = textbookPage, p > 0 { items[iIdx].linkedTextbookPage = p }
            if let u = slideURL, !u.isEmpty { items[iIdx].linkedSlideURL = u }
            if let t = problemTitle, !t.isEmpty { items[iIdx].linkedProblemTitle = t }
        }
        notes[pIdx].pdfAssignmentItems = items
        notes[pIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    /// 既存データ読み込み・インポート後に双方向リンクを自動補完＆不正参照を掃除
    func reconcileAssignmentLinks() {
        let validNoteIDs = Set(notes.map(\.id))
        var changed = false

        for pIdx in notes.indices {
            guard var items = notes[pIdx].pdfAssignmentItems, !items.isEmpty else { continue }
            let parentID = notes[pIdx].id
            var itemsChanged = false
            for iIdx in items.indices {
                let itemID = items[iIdx].id
                if let lid = items[iIdx].linkedLooseLeafID, !validNoteIDs.contains(lid) {
                    items[iIdx].linkedLooseLeafID = nil
                    itemsChanged = true
                }
                if items[iIdx].linkedLooseLeafID == nil {
                    if let match = notes.first(where: { $0.returnNoteID == parentID && $0.assignmentItemID == itemID })
                        ?? notes.first(where: { $0.assignmentItemID == itemID }) {
                        items[iIdx].linkedLooseLeafID = match.id
                        itemsChanged = true
                    }
                } else if let lid = items[iIdx].linkedLooseLeafID,
                          let lIdx = notes.firstIndex(where: { $0.id == lid }),
                          notes[lIdx].assignmentItemID != itemID {
                    notes[lIdx].assignmentItemID = itemID
                    changed = true
                }
            }
            if itemsChanged {
                notes[pIdx].pdfAssignmentItems = items
                changed = true
            }
        }
        if changed {
            dirtyIndex = true
        }
    }

    /// 手動紐付け候補となるルーズリーフ一覧
    func availableLooseLeafsForLinking(parentNoteID: UUID) -> [NoteItem] {
        let bundled = sheetIDsInBinders
        return notes.filter { note in
            note.id != parentNoteID
                && !note.isBinder
                && !note.hasPDF
                && !bundled.contains(note.id)
                && (note.isStandaloneLooseLeaf == true || note.returnNoteID == nil || note.returnNoteID == parentNoteID)
        }
        .sorted { $0.updatedAt > $1.updatedAt }
    }

    func scratchpads(for sourceID: UUID) -> [NoteItem] {
        notes.filter { $0.returnNoteID == sourceID }
    }

    func hasStrokes(for id: UUID) -> Bool {
        if let d = splitDrawings[id], !d.strokes.isEmpty {
            return true
        }
        return false
    }

    /// すべての課題 PDF から未完了の課題を収集（更新の新しい PDF 優先）
    func undoneAssignments() -> [(note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int)] {
        let pdfNotes = notes
            .filter { $0.hasPDF && !($0.pdfAssignmentItems ?? []).isEmpty }
            .sorted { $0.updatedAt > $1.updatedAt }
        var results: [(note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int)] = []
        for note in pdfNotes {
            let items = note.pdfAssignmentItems ?? []
            let done = items.filter(\.isDone).count
            let total = items.count
            for item in items where !item.isDone {
                results.append((note: note, item: item, doneCount: done, totalCount: total))
            }
        }
        return results
    }

    /// 全課題 PDF に抽出済み課題が 1つ以上あるか
    var hasAnyAssignments: Bool {
        notes.contains { $0.hasPDF && !($0.pdfAssignmentItems ?? []).isEmpty }
    }

    // MARK: フォルダの作成・変更・削除

    @discardableResult
    func addFolder(name: String, colorHex: String = "#3B82F6") -> UUID {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let folderName = trimmed.isEmpty ? makeUniqueFolderTitle() : trimmed
        let folder = NoteFolder(name: folderName, colorHex: colorHex)
        folders.append(folder)
        dirtyFolders = true
        saveFoldersNow()
        return folder.id
    }

    func renameFolder(_ id: UUID, to name: String) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        folders[index].name = trimmed
        folders[index].updatedAt = Date()
        dirtyFolders = true
        saveFoldersNow()
    }

    func setFolderColor(_ colorHex: String, for id: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        guard folders[index].colorHex != colorHex else { return }
        folders[index].colorHex = colorHex
        folders[index].updatedAt = Date()
        dirtyFolders = true
        saveFoldersNow()
    }

    func deleteFolder(_ id: UUID) {
        guard let index = folders.firstIndex(where: { $0.id == id }) else { return }
        folders.remove(at: index)
        var touchedNotes = false
        for i in notes.indices where notes[i].folderID == id {
            notes[i].folderID = nil
            touchedNotes = true
        }
        dirtyFolders = true
        saveFoldersNow()
        if touchedNotes {
            dirtyIndex = true
            saveIndexNow()
        }
    }

    /// 課題 PDF の問題数に合わせて、各問題に紐づくルーズリーフページを自動作成し、順番どおりに返す
    @discardableResult
    func ensureAssignmentSheets(
        for parentNoteID: UUID,
        paperStyle: PaperStyle = .grid,
        paperSize: LooseLeafPaperSize = .a4,
        isLandscape: Bool = false,
        workspaceMode: WorkspaceMode = .split
    ) -> [NoteItem] {
        guard let pIdx = notes.firstIndex(where: { $0.id == parentNoteID }) else { return [] }
        let parent = notes[pIdx]
        var items = parent.pdfAssignmentItems ?? []
        var didCreate = false
        var didUpdateLink = false
        var ordered: [NoteItem] = []

        for iIdx in items.indices {
            let item = items[iIdx]
            if let existing = linkedLooseLeaf(for: item, in: parentNoteID) {
                if item.linkedLooseLeafID != existing.id {
                    items[iIdx].linkedLooseLeafID = existing.id
                    didUpdateLink = true
                }
                if let eIdx = notes.firstIndex(where: { $0.id == existing.id }), notes[eIdx].assignmentItemID != item.id {
                    notes[eIdx].assignmentItemID = item.id
                    didUpdateLink = true
                }
                ordered.append(existing)
            } else {
                let sheet = NoteItem(
                    title: "\(item.label)（\(parent.title)）",
                    paperStyle: paperStyle,
                    returnNoteID: parentNoteID,
                    assignmentItemID: item.id,
                    folderID: parent.folderID,
                    paperSize: paperSize,
                    isLandscapePaper: isLandscape,
                    workspaceModeRaw: workspaceMode.rawValue
                )
                notes.append(sheet)
                splitDrawings[sheet.id] = PKDrawing()
                overlayDrawings[sheet.id] = PKDrawing()
                items[iIdx].linkedLooseLeafID = sheet.id
                ordered.append(sheet)
                didCreate = true
                didUpdateLink = true
            }
        }
        if didUpdateLink {
            notes[pIdx].pdfAssignmentItems = items
        }

        // 問題項目に紐付かない汎用ルーズリーフがあれば後ろに添える
        let extras = notes
            .filter { $0.returnNoteID == parentNoteID && $0.assignmentItemID == nil }
            .sorted { $0.createdAt < $1.createdAt }
        ordered.append(contentsOf: extras)

        if didCreate || didUpdateLink {
            dirtyIndex = true
            saveIndexNow()
            thumbnailVersion &+= 1
        }
        return ordered
    }

    func noteCount(in folderID: UUID) -> Int {
        let bundled = sheetIDsInBinders
        return notes.filter { $0.returnNoteID == nil && !bundled.contains($0.id) && $0.folderID == folderID }.count
    }

    func folderName(for id: UUID?) -> String? {
        guard let id = id else { return nil }
        return folders.first(where: { $0.id == id })?.name
    }

    /// 元のノート（PDFなど）や各課題問題に紐付いた専用ルーズリーフを開く（既存があれば再利用、なければ新規作成）
    @discardableResult
    func openOrCreateScratchpad(
        for sourceID: UUID,
        assignmentItemID: UUID? = nil,
        label: String? = nil,
        paperStyle: PaperStyle = .grid
    ) -> UUID {
        flush()
        if let aid = assignmentItemID,
           let parent = notes.first(where: { $0.id == sourceID }),
           let item = parent.pdfAssignmentItems?.first(where: { $0.id == aid }),
           let existing = linkedLooseLeaf(for: item, in: sourceID) {
            if item.linkedLooseLeafID != existing.id {
                linkLooseLeaf(existing.id, toAssignmentItem: aid, in: sourceID)
            }
            selectedNoteID = existing.id
            UserDefaults.standard.set(existing.id.uuidString, forKey: lastSelectedKey)
            return existing.id
        }
        if let existing = notes.first(where: {
            $0.returnNoteID == sourceID && $0.assignmentItemID == assignmentItemID
        }) {
            if let aid = assignmentItemID {
                linkLooseLeaf(existing.id, toAssignmentItem: aid, in: sourceID)
            }
            selectedNoteID = existing.id
            UserDefaults.standard.set(existing.id.uuidString, forKey: lastSelectedKey)
            return existing.id
        }
        let source = notes.first(where: { $0.id == sourceID })
        let sourceTitle = source?.title ?? "ノート"
        let trimmedLabel = label?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let leafTitle = trimmedLabel.isEmpty
            ? "ルーズリーフ: \(sourceTitle)"
            : "\(trimmedLabel)（\(sourceTitle)）"
        let scratch = NoteItem(
            title: leafTitle,
            paperStyle: paperStyle,
            returnNoteID: sourceID,
            assignmentItemID: assignmentItemID,
            folderID: source?.folderID
        )
        notes.append(scratch)
        rememberScratchpadPaperStyle(paperStyle)
        splitDrawings[scratch.id] = PKDrawing()
        overlayDrawings[scratch.id] = PKDrawing()
        if let aid = assignmentItemID,
           let pIdx = notes.firstIndex(where: { $0.id == sourceID }),
           var items = notes[pIdx].pdfAssignmentItems,
           let iIdx = items.firstIndex(where: { $0.id == aid }) {
            items[iIdx].linkedLooseLeafID = scratch.id
            notes[pIdx].pdfAssignmentItems = items
        }
        selectedNoteID = scratch.id
        UserDefaults.standard.set(scratch.id.uuidString, forKey: lastSelectedKey)
        dirtyIndex = true
        saveIndexNow()
        return scratch.id
    }

    func noteTitle(for id: UUID) -> String? {
        notes.first(where: { $0.id == id })?.title
    }

    func rename(_ id: UUID, to title: String) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        notes[index].title = trimmed
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func deleteNote(_ id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        // 他のノートの未保存の書き込みを先に書き出してから削除する
        flush()

        notes.remove(at: index)
        // 削除されたシートを各バインダー・課題項目の参照から外す
        for i in notes.indices {
            if notes[i].binderSheetIDs?.contains(id) == true {
                notes[i].binderSheetIDs?.removeAll { $0 == id }
            }
            if var items = notes[i].pdfAssignmentItems,
               items.contains(where: { $0.linkedLooseLeafID == id }) {
                for j in items.indices where items[j].linkedLooseLeafID == id {
                    items[j].linkedLooseLeafID = nil
                }
                notes[i].pdfAssignmentItems = items
            }
        }
        splitDrawings[id] = nil
        overlayDrawings[id] = nil
        screenshots[id] = nil
        pdfDocuments[id] = nil
        thumbnailCache[id] = nil
        pendingUpdatedAt[id] = nil
        dirtySplit.remove(id)
        dirtyOverlay.remove(id)
        let prefix = "\(id.uuidString)-p"
        pdfPageDrawings = pdfPageDrawings.filter { !$0.key.hasPrefix(prefix) }
        dirtyPDFPages = dirtyPDFPages.filter { !$0.hasPrefix(prefix) }

        let fileManager = FileManager.default
        try? fileManager.removeItem(at: splitURL(id))
        try? fileManager.removeItem(at: overlayURL(id))
        try? fileManager.removeItem(at: screenshotURL(id))
        try? fileManager.removeItem(at: pdfURL(id))
        if let files = try? fileManager.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil) {
            let pagePrefix = "\(id.uuidString)-pdf-p"
            for f in files where f.lastPathComponent.hasPrefix(pagePrefix) {
                try? fileManager.removeItem(at: f)
            }
        }

        if notes.isEmpty {
            selectedNoteID = nil
            UserDefaults.standard.removeObject(forKey: lastSelectedKey)
        } else if selectedNoteID == id {
            let newIndex = min(index, notes.count - 1)
            selectedNoteID = notes[newIndex].id
            UserDefaults.standard.set(notes[newIndex].id.uuidString, forKey: lastSelectedKey)
        }
        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion += 1
    }

    func setPaperStyle(_ style: PaperStyle, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].paperStyle != style else { return }
        notes[index].paperStyle = style
        // ルーズリーフの罫線を変えたら、次に作るルーズリーフの初期値として覚えておく。
        if notes[index].isScratchpad {
            rememberScratchpadPaperStyle(style)
        }
        notes[index].updatedAt = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func addCanvasHeight(for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let next = min(notes[index].canvasHeight + NoteItem.heightStep, NoteItem.maximumCanvasHeight)
        guard next != notes[index].canvasHeight else { return }
        notes[index].canvasHeight = next
        notes[index].updatedAt = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func updateSourceURL(_ urlString: String, for id: UUID?) {
        guard let id = id, let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].sourceURL != urlString else { return }
        notes[index].sourceURL = urlString
        dirtyIndex = true
        scheduleSave()
    }

    func setWorkspaceMode(_ mode: WorkspaceMode, for id: UUID?) {
        guard let id = id, let index = notes.firstIndex(where: { $0.id == id }) else { return }
        guard notes[index].workspaceModeRaw != mode.rawValue else { return }
        notes[index].workspaceModeRaw = mode.rawValue
        dirtyIndex = true
        scheduleSave()
    }

    // MARK: 書き込み（PKDrawing）

    func splitDrawing(for id: UUID) -> PKDrawing {
        if let drawing = splitDrawings[id] { return drawing }
        let loaded = loadDrawing(at: splitURL(id)) ?? PKDrawing()
        splitDrawings[id] = loaded
        return loaded
    }

    func overlayDrawing(for id: UUID) -> PKDrawing {
        if let drawing = overlayDrawings[id] { return drawing }
        let loaded = loadDrawing(at: overlayURL(id)) ?? PKDrawing()
        overlayDrawings[id] = loaded
        return loaded
    }

    func setSplitDrawing(_ drawing: PKDrawing, for id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        splitDrawings[id] = drawing
        dirtySplit.insert(id)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func setOverlayDrawing(_ drawing: PKDrawing, for id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        overlayDrawings[id] = drawing
        dirtyOverlay.insert(id)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func resetSplitDrawing(for id: UUID) {
        splitDrawings[id] = PKDrawing()
        dirtySplit.insert(id)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func resetOverlayDrawing(for id: UUID) {
        overlayDrawings[id] = PKDrawing()
        dirtyOverlay.insert(id)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    // MARK: PDF（連続 / 手動ページ切替 & ページ別書き込み）

    private func pdfPageKey(_ id: UUID, page: Int) -> String {
        "\(id.uuidString)-p\(page)"
    }

    func pdfPageDrawing(for id: UUID, page: Int) -> PKDrawing {
        let key = pdfPageKey(id, page: page)
        if let cached = pdfPageDrawings[key] { return cached }
        let loaded = loadDrawing(at: pdfPageDrawingURL(id, page: page)) ?? PKDrawing()
        pdfPageDrawings[key] = loaded
        return loaded
    }

    func setPDFPageDrawing(_ drawing: PKDrawing, for id: UUID, page: Int) {
        guard notes.contains(where: { $0.id == id }) else { return }
        let key = pdfPageKey(id, page: page)
        pdfPageDrawings[key] = drawing
        dirtyPDFPages.insert(key)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func resetPDFPageDrawing(for id: UUID, page: Int) {
        let key = pdfPageKey(id, page: page)
        pdfPageDrawings[key] = PKDrawing()
        dirtyPDFPages.insert(key)
        pendingUpdatedAt[id] = Date()
        dirtyIndex = true
        scheduleSave()
    }

    func activeNoteDrawing(for note: NoteItem) -> PKDrawing {
        if note.hasPDF && note.pdfDisplayMode == .paged {
            return pdfPageDrawing(for: note.id, page: note.pdfCurrentPage)
        }
        return splitDrawing(for: note.id)
    }

    func setActiveNoteDrawing(_ drawing: PKDrawing, for note: NoteItem) {
        if note.hasPDF && note.pdfDisplayMode == .paged {
            setPDFPageDrawing(drawing, for: note.id, page: note.pdfCurrentPage)
        } else {
            setSplitDrawing(drawing, for: note.id)
        }
    }

    func attachPDF(from pickedURL: URL, for id: UUID) -> String? {
        guard let index = notes.firstIndex(where: { $0.id == id }) else {
            return "ノートが見つかりません"
        }
        let secured = pickedURL.startAccessingSecurityScopedResource()
        defer {
            if secured { pickedURL.stopAccessingSecurityScopedResource() }
        }

        let dest = pdfURL(id)
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: dest.path) {
                try fm.removeItem(at: dest)
            }
            try fm.copyItem(at: pickedURL, to: dest)
        } catch {
            return "PDF のコピーに失敗しました: \(error.localizedDescription)"
        }

        guard let doc = PDFDocument(url: dest), doc.pageCount > 0 else {
            try? fm.removeItem(at: dest)
            return "この PDF を読み込めませんでした（パスワード保護や破損ファイルは未対応）"
        }

        flush()
        // 別の PDF に差し替えたときは古いページ別書き込みキャッシュをクリア
        let prefix = "\(id.uuidString)-p"
        pdfPageDrawings = pdfPageDrawings.filter { !$0.key.hasPrefix(prefix) }
        dirtyPDFPages = dirtyPDFPages.filter { !$0.hasPrefix(prefix) }
        if let files = try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil) {
            let pagePrefix = "\(id.uuidString)-pdf-p"
            for f in files where f.lastPathComponent.hasPrefix(pagePrefix) {
                try? fm.removeItem(at: f)
            }
        }

        pdfDocuments[id] = doc
        notes[index].pdfFileName = dest.lastPathComponent
        notes[index].pdfTitle = pickedURL.lastPathComponent
        notes[index].pdfPageCount = doc.pageCount
        notes[index].pdfCurrentPage = 0
        notes[index].pdfAssignmentItems = nil
        notes[index].updatedAt = Date()
        thumbnailCache[id] = nil
        dirtyIndex = true
        saveIndexNow()
        thumbnailVersion += 1
        return nil
    }

    func removePDF(for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        flush()
        let fm = FileManager.default
        try? fm.removeItem(at: pdfURL(id))
        if let files = try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil) {
            let pagePrefix = "\(id.uuidString)-pdf-p"
            for f in files where f.lastPathComponent.hasPrefix(pagePrefix) {
                try? fm.removeItem(at: f)
            }
        }
        let prefix = "\(id.uuidString)-p"
        pdfPageDrawings = pdfPageDrawings.filter { !$0.key.hasPrefix(prefix) }
        dirtyPDFPages = dirtyPDFPages.filter { !$0.hasPrefix(prefix) }
        pdfDocuments[id] = nil
        notes[index].pdfFileName = nil
        notes[index].pdfTitle = nil
        notes[index].pdfPageCount = 0
        notes[index].pdfCurrentPage = 0
        notes[index].pdfCanonicalWidth = nil
        notes[index].pdfAssignmentItems = nil
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func pdfFileURL(for id: UUID) -> URL? {
        guard let note = notes.first(where: { $0.id == id }), note.hasPDF else { return nil }
        let url = pdfURL(id)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func setAssignmentItems(_ items: [AssignmentItem], for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        notes[index].pdfAssignmentItems = items
        notes[index].updatedAt = Date()
        reconcileAssignmentLinks()
        dirtyIndex = true
        saveIndexNow()
    }

    func toggleAssignmentDone(_ itemID: UUID, for id: UUID) {
        guard let nIdx = notes.firstIndex(where: { $0.id == id }),
              var items = notes[nIdx].pdfAssignmentItems,
              let iIdx = items.firstIndex(where: { $0.id == itemID }) else { return }
        items[iIdx].isDone.toggle()
        notes[nIdx].pdfAssignmentItems = items
        notes[nIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    /// 課題を完了にする（すでに完了なら何もしない）。「元へ貼付」の貼付成功時に使う。
    /// 完了状態が変わった場合のみ true を返す。
    @discardableResult
    func markAssignmentDone(_ itemID: UUID, for id: UUID) -> Bool {
        guard let nIdx = notes.firstIndex(where: { $0.id == id }),
              var items = notes[nIdx].pdfAssignmentItems,
              let iIdx = items.firstIndex(where: { $0.id == itemID }),
              !items[iIdx].isDone else { return false }
        items[iIdx].isDone = true
        notes[nIdx].pdfAssignmentItems = items
        notes[nIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
        return true
    }

    func addAssignmentItem(_ item: AssignmentItem, for id: UUID) {
        guard let nIdx = notes.firstIndex(where: { $0.id == id }) else { return }
        var items = notes[nIdx].pdfAssignmentItems ?? []
        items.append(item)
        items.sort {
            if $0.pdfPageIndex != $1.pdfPageIndex { return $0.pdfPageIndex < $1.pdfPageIndex }
            return $0.label.localizedStandardCompare($1.label) == .orderedAscending
        }
        notes[nIdx].pdfAssignmentItems = items
        notes[nIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func deleteAssignmentItem(_ itemID: UUID, for id: UUID) {
        guard let nIdx = notes.firstIndex(where: { $0.id == id }),
              var items = notes[nIdx].pdfAssignmentItems else { return }
        items.removeAll { $0.id == itemID }
        notes[nIdx].pdfAssignmentItems = items
        notes[nIdx].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func setPDFCanonicalWidth(_ width: CGFloat, for id: UUID) {
        guard width > 100 else { return }
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        if let existing = notes[index].pdfCanonicalWidth, existing > 100 { return }
        notes[index].pdfCanonicalWidth = width
        dirtyIndex = true
        saveIndexNow()
    }

    /// 連続スクロール（1枚キャンバス）と手動ページ（ページ別キャンバス）で同じレイアウト計算を使う
    private func pdfContinuousPageRects(for doc: PDFDocument, baseWidth: CGFloat) -> [CGRect] {
        let hPad: CGFloat = 10
        let vPad: CGFloat = 10
        let gap: CGFloat = 14
        let availW = max(baseWidth - hPad * 2, 40)
        var y: CGFloat = vPad
        var rects: [CGRect] = []
        rects.reserveCapacity(doc.pageCount)
        for idx in 0..<doc.pageCount {
            guard let page = doc.page(at: idx) else {
                rects.append(CGRect(x: hPad, y: y, width: availW, height: 1))
                continue
            }
            let box = page.bounds(for: .cropBox)
            let rot = ((page.rotation % 360) + 360) % 360
            let pageW = (rot == 90 || rot == 270) ? box.height : box.width
            let pageH = (rot == 90 || rot == 270) ? box.width : box.height
            let drawH = availW * (max(pageH, 1) / max(pageW, 1))
            rects.append(CGRect(x: hPad, y: y, width: availW, height: drawH))
            y += drawH + gap
        }
        return rects
    }

    private func translateStroke(_ stroke: PKStroke, dy: CGFloat) -> PKStroke {
        guard abs(dy) > 0.001 else { return stroke }
        var moved = stroke
        moved.transform = moved.transform.concatenating(CGAffineTransform(translationX: 0, y: dy))
        return moved
    }

    private func migratePDFDrawings(
        for id: UUID,
        from oldMode: PDFDisplayMode,
        to newMode: PDFDisplayMode,
        note: NoteItem,
        fallbackWidth: CGFloat
    ) {
        guard note.hasPDF else { return }
        let doc = pdfDocuments[id] ?? PDFDocument(url: pdfURL(id))
        guard let doc = doc, doc.pageCount > 0 else { return }
        let vPad: CGFloat = 10
        let rawWidth = (note.pdfCanonicalWidth ?? 0) > 100 ? note.pdfCanonicalWidth! : fallbackWidth
        let baseWidth = max(rawWidth > 100 ? rawWidth : 400, 240)
        let rects = pdfContinuousPageRects(for: doc, baseWidth: baseWidth)
        guard !rects.isEmpty else { return }

        if oldMode == .continuous && newMode == .paged {
            let source = splitDrawing(for: id)
            let hasAnyTarget = (0..<rects.count).contains { !pdfPageDrawing(for: id, page: $0).strokes.isEmpty }
            if source.strokes.isEmpty && hasAnyTarget {
                // 既存のページ別書き込みだけが残っている場合は消さずに維持する
                return
            }
            var buckets = Array(repeating: [PKStroke](), count: rects.count)
            for stroke in source.strokes {
                let midY = stroke.renderBounds.midY
                var chosen = 0
                if rects.count > 1 {
                    chosen = rects.count - 1
                    for i in 0..<(rects.count - 1) {
                        let boundary = (rects[i].maxY + rects[i + 1].minY) * 0.5
                        if midY < boundary {
                            chosen = i
                            break
                        }
                    }
                }
                let dy = -(rects[chosen].minY - vPad)
                buckets[chosen].append(translateStroke(stroke, dy: dy))
            }
            for i in 0..<rects.count {
                let key = pdfPageKey(id, page: i)
                pdfPageDrawings[key] = PKDrawing(strokes: buckets[i])
                dirtyPDFPages.insert(key)
            }
            splitDrawings[id] = PKDrawing()
            dirtySplit.insert(id)
        } else if oldMode == .paged && newMode == .continuous {
            let pageDrawings = (0..<rects.count).map { pdfPageDrawing(for: id, page: $0) }
            let hasAnySource = pageDrawings.contains { !$0.strokes.isEmpty }
            let existingTarget = splitDrawing(for: id)
            if !hasAnySource && !existingTarget.strokes.isEmpty {
                // 既存の連続スクロール書き込みだけが残っている場合は消さずに維持する
                return
            }
            var merged: [PKStroke] = []
            for i in 0..<rects.count {
                let dy = rects[i].minY - vPad
                for stroke in pageDrawings[i].strokes {
                    merged.append(translateStroke(stroke, dy: dy))
                }
            }
            splitDrawings[id] = PKDrawing(strokes: merged)
            dirtySplit.insert(id)
            for i in 0..<rects.count {
                let key = pdfPageKey(id, page: i)
                pdfPageDrawings[key] = PKDrawing()
                dirtyPDFPages.insert(key)
            }
        }
    }

    func setPDFDisplayMode(_ mode: PDFDisplayMode, for id: UUID, fallbackWidth: CGFloat = 0) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let oldMode = notes[index].pdfDisplayMode
        guard oldMode != mode else { return }
        flush()
        migratePDFDrawings(
            for: id,
            from: oldMode,
            to: mode,
            note: notes[index],
            fallbackWidth: fallbackWidth
        )
        notes[index].pdfDisplayMode = mode
        notes[index].updatedAt = Date()
        dirtyIndex = true
        flush()
    }

    func setPDFPage(_ pageIndex: Int, for id: UUID) {
        guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
        let count = notes[index].pdfPageCount
        guard count > 0 else { return }
        let clamped = max(0, min(pageIndex, count - 1))
        guard notes[index].pdfCurrentPage != clamped else { return }
        flush()
        notes[index].pdfCurrentPage = clamped
        notes[index].updatedAt = Date()
        dirtyIndex = true
        saveIndexNow()
    }

    func prevPDFPage(for id: UUID) {
        guard let note = notes.first(where: { $0.id == id }) else { return }
        setPDFPage(note.pdfCurrentPage - 1, for: id)
    }

    func nextPDFPage(for id: UUID) {
        guard let note = notes.first(where: { $0.id == id }) else { return }
        setPDFPage(note.pdfCurrentPage + 1, for: id)
    }

    // MARK: PDF 書き出し（元の PDF ベクター保持 + 手書き合成、ダーク時も白紙×黒インクで出力）

    func exportPDF(for note: NoteItem, binder: NoteItem? = nil, canvasWidth: CGFloat) -> URL? {
        flush()
        let targetBinder: NoteItem? = {
            if let b = binder, b.isBinder { return b }
            if note.isBinder { return note }
            return binderContaining(note.id)
        }()
        let rawName = targetBinder?.title ?? note.title
        let baseWidth = max((note.hasPDF ? (note.pdfCanonicalWidth ?? canvasWidth) : canvasWidth), 240)
        let safeName = rawName
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = safeName.isEmpty ? AppConfig.storageKeyPrefix : safeName
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileName).pdf")
        try? FileManager.default.removeItem(at: outURL)

        let data: Data
        if let tb = targetBinder {
            let sheets = binderSheets(for: tb.id)
            if sheets.isEmpty {
                data = renderPlainNotePDF(note: note, baseWidth: baseWidth)
            } else {
                data = renderBinderPDF(sheets: sheets, fallbackWidth: baseWidth)
            }
        } else if note.hasPDF, let doc = pdfDocuments[note.id] ?? PDFDocument(url: pdfURL(note.id)), doc.pageCount > 0 {
            data = renderAnnotatedPDF(doc: doc, note: note, baseWidth: baseWidth)
        } else {
            data = renderPlainNotePDF(note: note, baseWidth: baseWidth)
        }

        do {
            try data.write(to: outURL, options: .atomic)
            return outURL
        } catch {
            return nil
        }
    }

    private func renderBinderPDF(sheets: [NoteItem], fallbackWidth: CGFloat) -> Data {
        let firstSize: CGSize = {
            guard let first = sheets.first else {
                return CGSize(width: fallbackWidth, height: fallbackWidth * 1.414)
            }
            return plainNotePDFPageSize(note: first, baseWidth: fallbackWidth)
        }()
        let safeFirstSize = CGSize(
            width: max(firstSize.width.isFinite ? firstSize.width : 595, 240),
            height: max(firstSize.height.isFinite ? firstSize.height : 842, 240)
        )
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: safeFirstSize))
        return renderer.pdfData { ctx in
            for sheet in sheets {
                if sheet.hasPDF, let doc = pdfDocuments[sheet.id] ?? PDFDocument(url: pdfURL(sheet.id)), doc.pageCount > 0 {
                    let bw = max(sheet.pdfCanonicalWidth ?? fallbackWidth, 240)
                    renderAnnotatedPages(doc: doc, note: sheet, baseWidth: bw, into: ctx)
                } else {
                    renderPlainNotePage(note: sheet, baseWidth: fallbackWidth, into: ctx)
                }
            }
        }
    }

    private func renderAnnotatedPDF(doc: PDFDocument, note: NoteItem, baseWidth: CGFloat) -> Data {
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 595, height: 842))
        return renderer.pdfData { ctx in
            renderAnnotatedPages(doc: doc, note: note, baseWidth: baseWidth, into: ctx)
        }
    }

    private func renderAnnotatedPages(doc: PDFDocument, note: NoteItem, baseWidth: CGFloat, into ctx: UIGraphicsPDFRendererContext) {
        let hPad: CGFloat = 10
        let vPad: CGFloat = 10
        let gap: CGFloat = 14
        let availW = max(baseWidth - hPad * 2, 40)
        var continuousY: CGFloat = vPad
        for idx in 0..<doc.pageCount {
            guard let page = doc.page(at: idx) else { continue }
            let crop = page.bounds(for: .cropBox)
            let swapped = !page.rotation.isMultiple(of: 180)
            let pageSize = swapped
                ? CGSize(width: crop.height, height: crop.width)
                : crop.size
            guard pageSize.width.isFinite, pageSize.height.isFinite,
                  pageSize.width > 0, pageSize.height > 0 else { continue }

            let pageBounds = CGRect(origin: .zero, size: pageSize)
            ctx.beginPage(withBounds: pageBounds, pageInfo: [:])
            let cg = ctx.cgContext
            cg.setFillColor(UIColor.white.cgColor)
            cg.fill(pageBounds)

            cg.saveGState()
            cg.translateBy(x: 0, y: pageSize.height)
            cg.scaleBy(x: 1, y: -1)
            page.draw(with: .cropBox, to: cg)
            cg.restoreGState()

            let drawH = availW * (pageSize.height / pageSize.width)
            let baseRect: CGRect
            let drawing: PKDrawing
            if note.pdfDisplayMode == .paged {
                baseRect = CGRect(x: hPad, y: vPad, width: availW, height: drawH)
                drawing = pdfPageDrawing(for: note.id, page: idx)
            } else {
                baseRect = CGRect(x: hPad, y: continuousY, width: availW, height: drawH)
                drawing = splitDrawing(for: note.id)
                continuousY += drawH + gap
            }

            if !drawing.strokes.isEmpty {
                var inkImage: UIImage?
                let lightTraits = UITraitCollection(userInterfaceStyle: .light)
                lightTraits.performAsCurrent {
                    inkImage = drawing.image(from: baseRect, scale: 2.0)
                }
                inkImage?.draw(in: pageBounds)
            }
        }
    }

    private func renderPlainNotePDF(note: NoteItem, baseWidth: CGFloat) -> Data {
        let pageSize = plainNotePDFPageSize(note: note, baseWidth: baseWidth)
        let renderer = UIGraphicsPDFRenderer(bounds: CGRect(origin: .zero, size: pageSize))
        return renderer.pdfData { ctx in
            renderPlainNotePage(note: note, baseWidth: baseWidth, into: ctx)
        }
    }

    private func plainNotePDFPageSize(note: NoteItem, baseWidth: CGFloat) -> CGSize {
        if let sheet = note.paperSheetPointSize() {
            return sheet
        }
        let drawing = splitDrawing(for: note.id)
        let screenshot = screenshots[note.id] ?? UIImage(contentsOfFile: screenshotURL(note.id).path)
        var contentBottom: CGFloat = 0
        if let img = screenshot, img.size.width > 0, img.size.height > 0 {
            let padding: CGFloat = 16
            let availW = max(baseWidth - padding * 2, 40)
            let scale = min(1, availW / img.size.width)
            contentBottom = max(contentBottom, padding + img.size.height * scale + 24)
        }
        if !drawing.bounds.isNull && !drawing.bounds.isEmpty {
            contentBottom = max(contentBottom, drawing.bounds.maxY + 48)
        }
        let totalHeight = max(contentBottom, baseWidth * 1.414)
        return CGSize(width: baseWidth, height: totalHeight)
    }

    private func renderPlainNotePage(note: NoteItem, baseWidth: CGFloat, into ctx: UIGraphicsPDFRendererContext) {
        let drawing = splitDrawing(for: note.id)
        let screenshot = screenshots[note.id] ?? UIImage(contentsOfFile: screenshotURL(note.id).path)
        let pageSize = plainNotePDFPageSize(note: note, baseWidth: baseWidth)
        let w = pageSize.width
        let totalHeight = pageSize.height
        let pageBounds = CGRect(origin: .zero, size: pageSize)

        ctx.beginPage(withBounds: pageBounds, pageInfo: [:])
        let cg = ctx.cgContext
        cg.setFillColor(UIColor.white.cgColor)
        cg.fill(pageBounds)

        if note.paperStyle != .plain {
            let spacing: CGFloat = 24
            if note.paperStyle == .dots {
                cg.setFillColor(UIColor(red: 0.62, green: 0.72, blue: 0.84, alpha: 1).cgColor)
                var y: CGFloat = spacing / 2
                while y < totalHeight {
                    var x: CGFloat = spacing / 2
                    while x < w {
                        cg.fillEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
                        x += spacing
                    }
                    y += spacing
                }
            } else {
                cg.setStrokeColor(UIColor(red: 0.76, green: 0.84, blue: 0.92, alpha: 1).cgColor)
                cg.setLineWidth(0.7)
                var x: CGFloat = 0
                while x <= w {
                    cg.move(to: CGPoint(x: x, y: 0))
                    cg.addLine(to: CGPoint(x: x, y: totalHeight))
                    x += spacing
                }
                var y: CGFloat = 0
                while y <= totalHeight {
                    cg.move(to: CGPoint(x: 0, y: y))
                    cg.addLine(to: CGPoint(x: w, y: y))
                    y += spacing
                }
                cg.strokePath()
            }
        }

        if let img = screenshot, img.size.width > 0, img.size.height > 0 {
            let padding: CGFloat = 16
            let availW = max(w - padding * 2, 40)
            let scale = min(1, availW / img.size.width)
            let iw = img.size.width * scale
            let ih = img.size.height * scale
            img.draw(in: CGRect(x: (w - iw) / 2, y: padding, width: iw, height: ih))
        }

        if !drawing.strokes.isEmpty {
            var inkImage: UIImage?
            let lightTraits = UITraitCollection(userInterfaceStyle: .light)
            lightTraits.performAsCurrent {
                inkImage = drawing.image(from: pageBounds, scale: 2.0)
            }
            inkImage?.draw(in: pageBounds)
        }
    }

    // MARK: スクリーンショット

    func attachScreenshot(_ image: UIImage, for id: UUID) {
        guard notes.contains(where: { $0.id == id }) else { return }
        if let data = image.pngData() {
            try? data.write(to: screenshotURL(id), options: .atomic)
        }
        screenshots[id] = image
        if let index = notes.firstIndex(where: { $0.id == id }) {
            notes[index].hasScreenshot = true
            notes[index].updatedAt = Date()
            dirtyIndex = true
        }
        scheduleSave()
    }

    func removeScreenshot(for id: UUID) {
        screenshots[id] = nil
        try? FileManager.default.removeItem(at: screenshotURL(id))
        if let index = notes.firstIndex(where: { $0.id == id }) {
            notes[index].hasScreenshot = false
            notes[index].updatedAt = Date()
            dirtyIndex = true
        }
        scheduleSave()
    }

    // MARK: 保存

    func flush() {
        cancelPendingSave()
        saveNow()
    }

    private func cancelPendingSave() {
        saveWorkItem?.cancel()
        saveWorkItem = nil
    }

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.saveNow()
        }
        saveWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDebounce, execute: item)
    }

    private func saveNow() {
        saveWorkItem = nil
        let options: Data.WritingOptions = .atomic
        var didPersistAny = false

        var invalidatedThumb = false
        if !dirtySplit.isEmpty {
            for id in dirtySplit {
                if let drawing = splitDrawings[id] {
                    try? drawing.dataRepresentation().write(to: splitURL(id), options: options)
                    didPersistAny = true
                }
                thumbnailCache[id] = nil
                invalidatedThumb = true
            }
            dirtySplit.removeAll()
        }
        if !dirtyPDFPages.isEmpty {
            for key in dirtyPDFPages {
                if let drawing = pdfPageDrawings[key],
                   let sepRange = key.range(of: "-p", options: .backwards),
                   let noteID = UUID(uuidString: String(key[..<sepRange.lowerBound])),
                   let page = Int(String(key[sepRange.upperBound...])) {
                    try? drawing.dataRepresentation().write(to: pdfPageDrawingURL(noteID, page: page), options: options)
                    didPersistAny = true
                    thumbnailCache[noteID] = nil
                    invalidatedThumb = true
                }
            }
            dirtyPDFPages.removeAll()
        }
        if !dirtyOverlay.isEmpty {
            for id in dirtyOverlay {
                if let drawing = overlayDrawings[id] {
                    try? drawing.dataRepresentation().write(to: overlayURL(id), options: options)
                    didPersistAny = true
                }
            }
            dirtyOverlay.removeAll()
        }
        if !pendingUpdatedAt.isEmpty {
            for (id, date) in pendingUpdatedAt {
                if let index = notes.firstIndex(where: { $0.id == id }) {
                    notes[index].updatedAt = date
                }
            }
            pendingUpdatedAt.removeAll()
            dirtyIndex = true
        }
        isSavingBatch = true
        if dirtyIndex {
            saveIndexNow()
            didPersistAny = true
        }
        if dirtyFolders {
            saveFoldersNow()
            didPersistAny = true
        }
        isSavingBatch = false
        if invalidatedThumb {
            thumbnailVersion += 1
        }
        if didPersistAny && !isRestoringBackup {
            onDataSaved?()
        }
    }

    private func saveIndexNow() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(notes) {
            try? data.write(to: indexURL, options: .atomic)
        }
        dirtyIndex = false
        if !isSavingBatch && !isRestoringBackup {
            onDataSaved?()
        }
    }

    private func saveFoldersNow() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(folders) {
            try? data.write(to: foldersURL, options: .atomic)
        }
        dirtyFolders = false
        if !isSavingBatch && !isRestoringBackup {
            onDataSaved?()
        }
    }

    // MARK: サムネイル

    func invalidateThumbnail(for id: UUID) {
        thumbnailCache[id] = nil
        thumbnailVersion += 1
    }

    func thumbnail(for note: NoteItem, isDark: Bool, targetSize: CGSize = CGSize(width: 320, height: 420)) -> UIImage {
        if let cached = thumbnailCache[note.id],
           cached.stamp == note.updatedAt,
           cached.style == note.paperStyle,
           cached.hasPDF == note.hasPDF,
           cached.displayMode == note.pdfDisplayMode,
           cached.isDark == isDark {
            return cached.image
        }

        let rendered = renderThumbnail(for: note, isDark: isDark, targetSize: targetSize)
        thumbnailCache[note.id] = ThumbnailCacheEntry(
            stamp: note.updatedAt,
            style: note.paperStyle,
            hasPDF: note.hasPDF,
            displayMode: note.pdfDisplayMode,
            isDark: isDark,
            image: rendered
        )
        return rendered
    }

    private func renderThumbnail(for note: NoteItem, isDark: Bool, targetSize: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: targetSize, format: format)

        if note.hasPDF, let doc = pdfDocuments[note.id], let page = doc.page(at: 0) {
            let pageImg = page.thumbnail(of: targetSize, for: .cropBox)
            let drawing: PKDrawing = {
                if note.pdfDisplayMode == .paged {
                    return pdfPageDrawing(for: note.id, page: 0)
                }
                let baseW = max(note.pdfCanonicalWidth ?? 600, 240)
                let rects = pdfContinuousPageRects(for: doc, baseWidth: baseW)
                let raw = splitDrawing(for: note.id)
                guard let firstRect = rects.first, !raw.strokes.isEmpty else { return PKDrawing() }
                let pageMid = firstRect.maxY + 7
                let filtered = raw.strokes.compactMap { stroke -> PKStroke? in
                    guard stroke.renderBounds.midY <= pageMid else { return nil }
                    return translateStroke(stroke, dy: -(firstRect.minY - 10))
                }
                return PKDrawing(strokes: filtered)
            }()

            let baseW = max(note.pdfCanonicalWidth ?? 600, 240)
            let availW = max(baseW - 20, 40)
            let rawBox = page.bounds(for: .cropBox)
            let rot = ((page.rotation % 360) + 360) % 360
            let naturalW = (rot == 90 || rot == 270) ? rawBox.height : rawBox.width
            let naturalH = (rot == 90 || rot == 270) ? rawBox.width : rawBox.height
            let logicalPageH = naturalW > 0 ? availW * (naturalH / naturalW) : availW * 1.414

            return renderer.image { ctx in
                UIColor.white.setFill()
                ctx.fill(CGRect(origin: .zero, size: targetSize))

                let imgSize = pageImg.size
                let scale = min(targetSize.width / max(imgSize.width, 1), targetSize.height / max(imgSize.height, 1))
                let drawSize = CGSize(width: imgSize.width * scale, height: imgSize.height * scale)
                let drawOrigin = CGPoint(
                    x: (targetSize.width - drawSize.width) / 2,
                    y: (targetSize.height - drawSize.height) / 2
                )
                let drawRect = CGRect(origin: drawOrigin, size: drawSize)
                pageImg.draw(in: drawRect)

                if !drawing.strokes.isEmpty {
                    let s = drawSize.width / availW
                    let srcRect = CGRect(x: 10, y: 10, width: availW, height: logicalPageH)
                    let strokeImg = drawing.image(from: srcRect, scale: max(s * 2.0, 1.0))
                    strokeImg.draw(in: drawRect)
                }
            }
        }

        // 通常ノート / メモ用紙
        let bgColor: UIColor = isDark
            ? UIColor(red: 0.11, green: 0.12, blue: 0.14, alpha: 1.0)
            : UIColor.white
        let lineColor: UIColor = isDark
            ? UIColor.white.withAlphaComponent(0.09)
            : UIColor(red: 0.18, green: 0.34, blue: 0.56, alpha: 0.12)
        let drawing = splitDrawing(for: note.id)

        return renderer.image { ctx in
            let cg = ctx.cgContext
            bgColor.setFill()
            cg.fill(CGRect(origin: .zero, size: targetSize))

            switch note.paperStyle {
            case .grid:
                let step: CGFloat = 18
                cg.setStrokeColor(lineColor.cgColor)
                cg.setLineWidth(0.5)
                var x: CGFloat = step
                while x < targetSize.width {
                    cg.move(to: CGPoint(x: x, y: 0))
                    cg.addLine(to: CGPoint(x: x, y: targetSize.height))
                    x += step
                }
                var y: CGFloat = step
                while y < targetSize.height {
                    cg.move(to: CGPoint(x: 0, y: y))
                    cg.addLine(to: CGPoint(x: targetSize.width, y: y))
                    y += step
                }
                cg.strokePath()
            case .dots:
                let step: CGFloat = 18
                cg.setFillColor(lineColor.withAlphaComponent(isDark ? 0.22 : 0.26).cgColor)
                var y: CGFloat = step
                while y < targetSize.height {
                    var x: CGFloat = step
                    while x < targetSize.width {
                        cg.fillEllipse(in: CGRect(x: x - 1.1, y: y - 1.1, width: 2.2, height: 2.2))
                        x += step
                    }
                    y += step
                }
            case .plain:
                break
            }

            if !drawing.strokes.isEmpty {
                let bounds = drawing.bounds
                let srcW = max(bounds.maxX + 24, 520)
                let srcH = srcW * (targetSize.height / max(targetSize.width, 1))
                let originY = max(bounds.minY - 24, 0)
                let srcRect = CGRect(x: 0, y: originY, width: srcW, height: srcH)
                let strokeImg = drawing.image(from: srcRect, scale: 2.0)
                strokeImg.draw(in: CGRect(origin: .zero, size: targetSize))
            }
        }
    }

    // MARK: 読込

    private func load() {
        if let fData = try? Data(contentsOf: foldersURL),
           let decodedFolders = try? JSONDecoder().decode([NoteFolder].self, from: fData) {
            folders = decodedFolders
        }

        if let data = try? Data(contentsOf: indexURL),
           let decoded = try? JSONDecoder().decode([NoteItem].self, from: data) {
            notes = decoded
        } else {
            notes = []
        }

        if let saved = UserDefaults.standard.string(forKey: lastSelectedKey),
           let savedID = UUID(uuidString: saved),
           notes.contains(where: { $0.id == savedID }) {
            selectedNoteID = savedID
        } else {
            selectedNoteID = notes.first?.id
        }

        for note in notes {
            splitDrawings[note.id] = loadDrawing(at: splitURL(note.id)) ?? PKDrawing()
            overlayDrawings[note.id] = loadDrawing(at: overlayURL(note.id)) ?? PKDrawing()
            if note.hasScreenshot, let image = UIImage(contentsOfFile: screenshotURL(note.id).path) {
                screenshots[note.id] = image
            }
            if note.hasPDF {
                let url = pdfURL(note.id)
                if let doc = PDFDocument(url: url), doc.pageCount > 0 {
                    pdfDocuments[note.id] = doc
                }
            }
        }

        reconcileAssignmentLinks()

        if dirtyIndex {
            saveIndexNow()
        }
    }

    private func loadDrawing(at url: URL) -> PKDrawing? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? PKDrawing(data: data)
    }

    private func makeUniqueTitle() -> String {
        var number = notes.count + 1
        let existing = Set(notes.map { $0.title })
        while existing.contains("ノート \(number)") {
            number += 1
        }
        return "ノート \(number)"
    }

    private func makeUniqueFolderTitle() -> String {
        var number = folders.count + 1
        let existing = Set(folders.map { $0.name })
        while existing.contains("フォルダ \(number)") {
            number += 1
        }
        return "フォルダ \(number)"
    }

    // MARK: パス

    private var indexURL: URL {
        baseDirectory.appendingPathComponent("index.json")
    }

    private var foldersURL: URL {
        baseDirectory.appendingPathComponent("folders.json")
    }

    private func splitURL(_ id: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString)-split.drawing")
    }

    private func overlayURL(_ id: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString)-overlay.drawing")
    }

    private func screenshotURL(_ id: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString)-screen.png")
    }

    private func pdfURL(_ id: UUID) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString).pdf")
    }

    private func pdfPageDrawingURL(_ id: UUID, page: Int) -> URL {
        baseDirectory.appendingPathComponent("\(id.uuidString)-pdf-p\(page).drawing")
    }
}

// MARK: - 課題 PDF 問題番号エクストラクター（PDFKit テキスト + Vision OCR フォールバック）

struct PDFAssignmentExtractReport: Sendable {
    var items: [AssignmentItem]
    var pageCount: Int
    var ocrPages: Int
    var debugLog: String
}

enum PDFAssignmentExtractor {
    private static let kindPattern = "重要例題|基本例題|応用例題|発展例題|例題|練習|演習問題|演習|研究|重要|基本|EX|Ex|ex|問題"
    private static let spacedKindPattern = "重\\s*要\\s*例\\s*題|基\\s*本\\s*例\\s*題|応\\s*用\\s*例\\s*題|発\\s*展\\s*例\\s*題|例\\s*題|練\\s*習|演\\s*習\\s*問\\s*題|演\\s*習|EX|Ex|ex|問\\s*題"

    static func extractWithReport(
        from pdfURL: URL,
        existing: [AssignmentItem],
        onProgress: @escaping @MainActor @Sendable (Int, Int) -> Void
    ) async -> PDFAssignmentExtractReport {
        // 既存の完了状態・ルーズリーフ紐付け・確定ページを（ページ + 種類 + 番号）と（種類 + 番号）で厳密に引き継ぐ
        // 例: 基本例題136 と 例題136 / 重要例題136 / 練習136 は別物として扱う
        var existingByPageAndQuery: [String: AssignmentItem] = [:]
        var existingByQuery: [String: AssignmentItem] = [:]
        for ex in existing {
            let nq = normalizeCompact(ex.searchQuery)
            let key = "\(ex.pdfPageIndex)::\(nq)"
            if existingByPageAndQuery[key] == nil { existingByPageAndQuery[key] = ex }
            if existingByQuery[nq] == nil { existingByQuery[nq] = ex }
        }
        let fallbackExisting = existing

        return await Task.detached(priority: .userInitiated) {
            guard let doc = PDFDocument(url: pdfURL), doc.pageCount > 0 else {
                return PDFAssignmentExtractReport(
                    items: fallbackExisting,
                    pageCount: 0,
                    ocrPages: 0,
                    debugLog: "PDFDocument を開けませんでした: \(pdfURL.lastPathComponent)"
                )
            }
            let total = doc.pageCount
            var results: [AssignmentItem] = []
            var seen: Set<String> = []
            var ocrPages = 0
            var logLines: [String] = ["PDF: \(pdfURL.lastPathComponent) / 全\(total)ページ"]

            for pageIndex in 0..<total {
                if Task.isCancelled { break }
                await MainActor.run {
                    onProgress(pageIndex + 1, total)
                }
                guard let page = doc.page(at: pageIndex) else {
                    logLines.append("P\(pageIndex + 1): page nil")
                    continue
                }

                let pdfText = page.string ?? ""
                var pageItems = parsePageText(pdfText, pageIndex: pageIndex)
                let pdfChars = pdfText.filter { !$0.isWhitespace }.count
                var ocrChars = 0
                var ocrSample = ""

                // PDFKit テキストで問題番号が 1件も取れなかったページ（画像PDF・ヘッダーだけ文字・文字化け・3段組ズレ）は
                // 必ず Vision OCR（回転/CropBox 対応・高解像度）でも解析する
                if pageItems.isEmpty || pdfChars < 40 {
                    ocrPages += 1
                    let ocrResult = recognizeTextOnPage(page)
                    ocrChars = ocrResult.joined.filter { !$0.isWhitespace }.count
                    ocrSample = String(ocrResult.joined.prefix(180)).replacingOccurrences(of: "\n", with: " / ")

                    // 1) 観測文字列1つずつ（3段組で左右の列が混ざらない）
                    var ocrItems = parseLines(ocrResult.observations, pageIndex: pageIndex)
                    // 2) 行結合したテキスト（角括弧が2つの観測ボックスに分かれた場合も拾う）
                    if ocrItems.isEmpty {
                        ocrItems = parsePageText(ocrResult.joined, pageIndex: pageIndex)
                    } else {
                        for it in parsePageText(ocrResult.joined, pageIndex: pageIndex) {
                            let k = normalizeCompact(it.searchQuery)
                            if !ocrItems.contains(where: { normalizeCompact($0.searchQuery) == k }) {
                                ocrItems.append(it)
                            }
                        }
                    }

                    for it in ocrItems {
                        pageItems.append(it)
                    }
                }

                // 同一ページ内で「基本例題136」と裸の「例題136」が両方ある場合は詳細側（基本例題136）へ統合
                // （「基本例題136」と「重要例題136」や「練習136」は別物のまま残す）
                pageItems = mergePageItems(pageItems)

                let pdfSample = String(pdfText.prefix(120)).replacingOccurrences(of: "\n", with: " / ")
                let bounds = page.bounds(for: .cropBox)
                logLines.append(
                    "P\(pageIndex + 1) [\(Int(bounds.width))x\(Int(bounds.height)) rot:\(page.rotation)] " +
                    "pdf:\(pdfChars)字 ocr:\(ocrChars)字 -> \(pageItems.count)件" +
                    (pageItems.isEmpty ? "" : " \(pageItems.map(\.label).joined(separator: ","))")
                )
                if !pdfSample.isEmpty && pageIndex < 2 {
                    logLines.append("  pdf抜粋: \(pdfSample)")
                }
                if !ocrSample.isEmpty && pageIndex < 2 {
                    logLines.append("  ocr抜粋: \(ocrSample)")
                }

                for var item in pageItems {
                    let nq = normalizeCompact(item.searchQuery)
                    let key = "\(item.pdfPageIndex)::\(nq)"
                    guard !seen.contains(key) else { continue }
                    seen.insert(key)
                    if let prev = existingByPageAndQuery[key] ?? existingByQuery[nq] {
                        item.id = prev.id
                        item.isDone = prev.isDone
                        item.linkedLooseLeafID = prev.linkedLooseLeafID
                        item.linkedTextbookPage = prev.linkedTextbookPage
                        item.linkedSlideURL = prev.linkedSlideURL
                        item.linkedProblemTitle = prev.linkedProblemTitle
                    }
                    results.append(item)
                }
            }

            return PDFAssignmentExtractReport(
                items: results,
                pageCount: total,
                ocrPages: ocrPages,
                debugLog: logLines.joined(separator: "\n")
            )
        }.value
    }

    static func extract(
        from pdfURL: URL,
        existing: [AssignmentItem],
        onProgress: @escaping @MainActor @Sendable (Int, Int) -> Void
    ) async -> [AssignmentItem] {
        await extractWithReport(from: pdfURL, existing: existing, onProgress: onProgress).items
    }

    /// 1ページのテキストから `[例題141]` や単独 `基本例題 141` を抽出
    static func parsePageText(_ rawText: String, pageIndex: Int) -> [AssignmentItem] {
        let normalized = normalizeHalfWidth(rawText)
        let rawLines = normalized
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return parseLines(rawLines, pageIndex: pageIndex)
    }

    private static func parseLines(_ rawLines: [String], pageIndex: Int) -> [AssignmentItem] {
        let lines = rawLines.map { normalizeHalfWidth($0).trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }

        var items: [AssignmentItem] = []
        var pageSeen: Set<String> = []

        func appendItem(label: String, query: String, bookHint: String?, topic: String?) {
            let cleanLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanQuery = normalizeCompact(query)
            guard !cleanLabel.isEmpty, !cleanQuery.isEmpty else { return }
            guard !pageSeen.contains(cleanQuery) else { return }
            pageSeen.insert(cleanQuery)
            items.append(
                AssignmentItem(
                    pdfPageIndex: pageIndex,
                    label: cleanLabel,
                    searchQuery: cleanQuery,
                    bookHint: bookHint?.isEmpty == true ? nil : bookHint,
                    topic: topic?.isEmpty == true ? nil : topic,
                    isDone: false
                )
            )
        }

        let bracketRegex = try? NSRegularExpression(pattern: "[\\[【〔《]([^\\[\\]【〔〕《》]{2,100})[\\]】〕》]")
        let refRegex = try? NSRegularExpression(pattern: "(\(spacedKindPattern))\\s*([0-9]{1,4})((?:\\s*[,、・]\\s*[0-9]{1,4})*)")
        let standaloneRegex = try? NSRegularExpression(pattern: "(\(spacedKindPattern))\\s*([0-9]{1,4})")

        for (lineIdx, line) in lines.enumerated() {
            var foundBracketOnLine = false
            let nsLine = line as NSString
            let fullRange = NSRange(location: 0, length: nsLine.length)

            // 1) 角括弧内の教材＋問題番号（最優先）: 例 `三角方程式の解法 [例題141]`
            if let bRegex = bracketRegex {
                let bMatches = bRegex.matches(in: line, range: fullRange)
                for m in bMatches {
                    guard m.numberOfRanges >= 2 else { continue }
                    let inner = nsLine.substring(with: m.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
                    let nsInner = inner as NSString
                    let innerRange = NSRange(location: 0, length: nsInner.length)
                    guard let rRegex = refRegex else { continue }
                    let rMatches = rRegex.matches(in: inner, range: innerRange)
                    guard !rMatches.isEmpty else { continue }

                    foundBracketOnLine = true
                    let beforeBracket = nsLine.substring(to: m.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
                    let topic = cleanTopic(beforeBracket.isEmpty ? previousHeading(in: lines, before: lineIdx) : beforeBracket)

                    let firstMatchLoc = rMatches[0].range.location
                    let rawHint = nsInner.substring(to: firstMatchLoc).trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "・:：,，/")))
                    let bookHint = rawHint.isEmpty ? nil : rawHint

                    for rm in rMatches {
                        guard rm.numberOfRanges >= 3 else { continue }
                        let rawKind = nsInner.substring(with: rm.range(at: 1))
                        var kind = canonicalKind(rawKind)
                        // 裸の「例題」の直前に「基本/重要/応用/発展」がある場合は昇格
                        if kind == "例題" && rm.range(at: 1).location > 0 {
                            let prefix = nsInner.substring(to: rm.range(at: 1).location)
                            kind = promoteExampleKind(bareKind: kind, precedingText: prefix)
                        }
                        let firstNum = nsInner.substring(with: rm.range(at: 2))
                        var numbers = [firstNum]
                        if rm.numberOfRanges >= 4 {
                            let tail = nsInner.substring(with: rm.range(at: 3))
                            if !tail.isEmpty, let numRx = try? NSRegularExpression(pattern: "[0-9]{1,4}") {
                                let nsTail = tail as NSString
                                for nm in numRx.matches(in: tail, range: NSRange(location: 0, length: nsTail.length)) {
                                    numbers.append(nsTail.substring(with: nm.range))
                                }
                            }
                        }
                        for num in numbers {
                            let label = "\(kind)\(num)"
                            appendItem(label: label, query: label, bookHint: bookHint, topic: topic)
                        }
                    }
                }
            }

            if foundBracketOnLine { continue }

            // 2) 角括弧なしの単独表記（例: `基本例題 141` / `重要例題147` / `例 題 136` / `EX 102`）
            if let sRegex = standaloneRegex {
                let sMatches = sRegex.matches(in: line, range: fullRange)
                guard !sMatches.isEmpty else { continue }
                let firstLoc = sMatches[0].range.location
                let beforeMatch = nsLine.substring(to: firstLoc).trimmingCharacters(in: .whitespacesAndNewlines)
                let afterLast = nsLine.substring(from: sMatches[sMatches.count - 1].range.location + sMatches[sMatches.count - 1].range.length)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let rawTopic: String?
                if afterLast.count >= 3 && afterLast.count <= 40 && !afterLast.hasPrefix("=") {
                    rawTopic = afterLast
                } else if beforeMatch.count >= 3 && beforeMatch.count <= 40 {
                    rawTopic = beforeMatch
                } else {
                    rawTopic = previousHeading(in: lines, before: lineIdx)
                }
                let topic = cleanTopic(rawTopic)

                for sm in sMatches {
                    guard sm.numberOfRanges >= 3 else { continue }
                    var kind = canonicalKind(nsLine.substring(with: sm.range(at: 1)))
                    if kind == "例題" && sm.range(at: 1).location > 0 {
                        let prefix = nsLine.substring(to: sm.range(at: 1).location)
                        kind = promoteExampleKind(bareKind: kind, precedingText: prefix)
                    }
                    let num = nsLine.substring(with: sm.range(at: 2))
                    let label = "\(kind)\(num)"
                    appendItem(label: label, query: label, bookHint: nil, topic: topic)
                }
            }
        }

        return items
    }

    private struct OCRPageResult {
        var observations: [String]
        var joined: String
    }

    private static func recognizeTextOnPage(_ page: PDFPage) -> OCRPageResult {
        // cropBox と rotation を考慮して正しい向き・高解像度で描画
        let crop = page.bounds(for: .cropBox)
        guard crop.width > 10, crop.height > 10 else {
            return OCRPageResult(observations: [], joined: "")
        }
        let rot = ((page.rotation % 360) + 360) % 360
        let isQuarterTurn = (rot == 90 || rot == 270)
        let displayW = isQuarterTurn ? crop.height : crop.width
        let displayH = isQuarterTurn ? crop.width : crop.height

        let maxSide: CGFloat = 2600
        let scale = min(maxSide / max(displayW, displayH), 4.0)
        let targetSize = CGSize(
            width: max(1, round(displayW * scale)),
            height: max(1, round(displayH * scale))
        )

        // PDFKit 純正の thumbnail(of:for:) は rotation / cropBox を自動処理する
        let thumb = page.thumbnail(of: targetSize, for: .cropBox)
        guard let cgImage = thumb.cgImage else {
            return OCRPageResult(observations: [], joined: "")
        }

        var rawObs: [VNRecognizedTextObservation] = []
        let request = VNRecognizeTextRequest { req, _ in
            if let observations = req.results as? [VNRecognizedTextObservation] {
                rawObs = observations
            }
        }
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        request.recognitionLanguages = ["ja-JP", "en-US"]
        if #available(iOS 16.0, *) {
            request.automaticallyDetectsLanguage = false
        }

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try? handler.perform([request])

        // 1) 個々の観測文字列（列が混ざらないので横並び3段組の PDF でも超正確）
        let obsStrings = rawObs.compactMap { $0.topCandidates(1).first?.string }

        // 2) Y 座標 → X 座標で並べて行結合した全文
        let sorted = rawObs.sorted { a, b in
            if abs(a.boundingBox.midY - b.boundingBox.midY) > 0.012 {
                return a.boundingBox.midY > b.boundingBox.midY
            }
            return a.boundingBox.minX < b.boundingBox.minX
        }
        let sortedStrings = sorted.compactMap { $0.topCandidates(1).first?.string }
        return OCRPageResult(observations: obsStrings, joined: sortedStrings.joined(separator: "\n"))
    }

    private static func previousHeading(in lines: [String], before index: Int) -> String? {
        guard index > 0 else { return nil }
        for offset in 1...min(2, index) {
            let candidate = lines[index - offset]
            if candidate.count >= 2 && candidate.count <= 48 && !candidate.hasPrefix("[") {
                return candidate
            }
        }
        return nil
    }

    private static func cleanTopic(_ raw: String?) -> String? {
        guard let raw = raw else { return nil }
        let trimmed = raw
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "・:：-—|/／")))
        guard trimmed.count >= 2 else { return nil }
        if trimmed.count > 44 {
            return String(trimmed.prefix(44)) + "…"
        }
        return trimmed
    }

    private static func canonicalKind(_ raw: String) -> String {
        let compact = raw.filter { !$0.isWhitespace }
        let lower = compact.lowercased()
        if lower == "ex" { return "EX" }
        return compact
    }

    private static func promoteExampleKind(bareKind: String, precedingText: String) -> String {
        guard bareKind == "例題" else { return bareKind }
        let compact = precedingText.filter { !$0.isWhitespace }
        for prefix in ["基本", "重要", "応用", "発展"] where compact.hasSuffix(prefix) {
            return "\(prefix)例題"
        }
        return bareKind
    }

    /// 同一ページ内で重複を整理しつつ、「基本例題136」と「重要例題136」と「練習136」は別物として保持し、
    /// 「基本例題136」があるときに裸の「例題136」だけが重複している場合は詳細側へ統合する
    static func mergePageItems(_ items: [AssignmentItem]) -> [AssignmentItem] {
        var deduped: [AssignmentItem] = []
        for item in items {
            let k = normalizeCompact(item.searchQuery)
            if let idx = deduped.firstIndex(where: { normalizeCompact($0.searchQuery) == k }) {
                if deduped[idx].topic == nil, let t = item.topic { deduped[idx].topic = t }
                if deduped[idx].bookHint == nil, let h = item.bookHint { deduped[idx].bookHint = h }
            } else {
                deduped.append(item)
            }
        }
        let specificNums: Set<String> = Set(
            deduped.filter(\.isSpecificExample).map(\.numberPart).filter { !$0.isEmpty }
        )
        return deduped.compactMap { item in
            if item.kindPart == "例題" && !item.numberPart.isEmpty && specificNums.contains(item.numberPart) {
                // 詳細側（基本例題/重要例題など）へ topic / bookHint を引き継いで裸の「例題」を落とす
                if let idx = deduped.firstIndex(where: { $0.isSpecificExample && $0.numberPart == item.numberPart }) {
                    if deduped[idx].topic == nil, let t = item.topic { deduped[idx].topic = t }
                    if deduped[idx].bookHint == nil, let h = item.bookHint { deduped[idx].bookHint = h }
                }
                return nil
            }
            return item
        }
    }

    static func normalizeHalfWidth(_ s: String) -> String {
        var out = ""
        out.reserveCapacity(s.count)
        for scalar in s.unicodeScalars {
            if scalar.value >= 0xFF01 && scalar.value <= 0xFF5E,
               let mapped = UnicodeScalar(scalar.value - 0xFEE0) {
                out.unicodeScalars.append(mapped)
            } else if scalar.value == 0x3000 {
                out.append(" ")
            } else {
                // Vision OCR の稀な簡体字誤認を正規化
                switch scalar {
                case "题": out.append("題")
                case "练": out.append("練")
                case "习": out.append("習")
                case "问": out.append("問")
                case "［": out.append("[")
                case "］": out.append("]")
                default: out.unicodeScalars.append(scalar)
                }
            }
        }
        return out
    }

    static func normalizeCompact(_ s: String) -> String {
        normalizeHalfWidth(s).filter { !$0.isWhitespace }
    }
}

// MARK: - 課題問題マッチング（単元キーワード・種別境界一致を全画面で共有）

enum AssignmentMatcher {
    static func matchesWithBoundary(_ title: String, exactQuery: String) -> Bool {
        let nt = PDFAssignmentExtractor.normalizeCompact(title)
        if nt == exactQuery { return true }
        guard let range = nt.range(of: exactQuery) else { return false }
        if range.upperBound < nt.endIndex && nt[range.upperBound].isNumber {
            return false
        }
        return true
    }

    static func mathUnitScore(text: String, snippet: String) -> Int {
        let lowT = text.lowercased()
        let lowS = snippet.lowercased()
        if lowT.isEmpty || lowS.isEmpty { return 0 }
        var score = 0

        let pattern = "[\\p{Han}]{2,}|[a-z]{2,}"
        if let regex = try? NSRegularExpression(pattern: pattern, options: []) {
            let ns = lowT as NSString
            let matches = regex.matches(in: lowT, range: NSRange(location: 0, length: ns.length))
            var seen = Set<String>()
            for m in matches {
                let tok = ns.substring(with: m.range)
                guard seen.insert(tok).inserted else { continue }
                if lowS.contains(tok) {
                    score += (tok.count >= 3 ? 10 : 6)
                }
            }
        }

        let unitGroups: [(triggers: [String], chapterWords: [String])] = [
            (["三角比", "三角関数", "正弦", "余弦", "正接", "sin", "cos", "tan", "θ", "°", "三角形", "鋭角", "鈍角", "弧度", "ラジアン", "単位円"],
             ["三角比", "三角関数", "正弦", "余弦", "正接", "三角形"]),
            (["互除法", "不定方程式", "ユークリッド", "整数", "約数", "倍数", "素数", "最大公約", "最小公倍", "剰余", "余り", "n進", "mod", "gcd", "lcm"],
             ["ユークリッド", "互除法", "不定方程式", "整数", "約数", "倍数", "剰余", "n進"]),
            (["2次関数", "二次関数", "放物線", "頂点", "平方完成", "判別式", "平行移動", "最大値", "最小値", "定義域", "値域", "軸"],
             ["2次関数", "二次関数", "放物線", "2次方程式", "2次不等式", "最大", "最小"]),
            (["集合", "命題", "必要条件", "十分条件", "対偶", "背理法", "否定", "ベン図", "∈", "⊂", "∪", "∩", "ド・モルガン"],
             ["集合", "命題", "条件", "対偶", "背理法"]),
            (["データ", "平均値", "中央値", "最頻値", "分散", "標準偏差", "四分位", "箱ひげ", "相関", "散布図", "ヒストグラム", "外れ値", "共分散"],
             ["データ", "分散", "標準偏差", "四分位", "相関", "散布図", "箱ひげ"]),
            (["場合の数", "順列", "組合せ", "組み合わせ", "確率", "期待値", "反復試行", "余事象", "円順列", "重複", "事象"],
             ["場合の数", "順列", "組合せ", "確率", "期待値", "試行"]),
            (["図形の性質", "接線", "方べき", "チェバ", "メネラウス", "内接", "外接", "二等分線", "円周角", "重心", "内心", "外心", "多面体", "オイラー"],
             ["図形の性質", "三角形の性質", "円の性質", "作図", "空間図形", "多面体", "方べき", "チェバ", "メネラウス"]),
            (["数と式", "因数分解", "展開", "対称式", "有理化", "絶対値", "2重根号", "不等式", "恒等式", "複素数", "高次方程式"],
             ["数と式", "因数分解", "実数", "絶対値", "1次不等式", "式と証明", "複素数"]),
            (["図形と方程式", "軌跡", "領域", "内分", "外分", "点と直線"],
             ["図形と方程式", "直線", "円", "軌跡", "領域"]),
            (["指数", "対数", "log", "常用対数", "底の変換"],
             ["指数", "対数"]),
            (["微分", "積分", "導関数", "極大", "極小", "極値", "定積分", "不定積分", "∫"],
             ["微分", "積分", "導関数", "面積"]),
            (["数列", "等差", "等比", "漸化式", "帰納法", "階差", "σ", "∑", "Σ"],
             ["数列", "漸化式", "帰納法"]),
            (["ベクトル", "内積", "位置ベクトル", "法線"],
             ["ベクトル", "内積"])
        ]
        for group in unitGroups {
            let triggerHits = group.triggers.filter { lowT.contains($0) }.count
            if triggerHits > 0 && group.chapterWords.contains(where: { lowS.contains($0) }) {
                score += 8 + min(triggerHits * 3, 9)
            }
        }
        return score
    }

    static func rankCandidates(
        item: AssignmentItem,
        allItems: [AssignmentItem],
        hits: [ProblemSearchHit]
    ) -> (best: ProblemSearchHit?, ranked: [ProblemSearchHit]) {
        guard !hits.isEmpty else { return (nil, []) }

        let normQ = PDFAssignmentExtractor.normalizeCompact(item.searchQuery)
        let qKind = item.kindPart
        let qNum = item.numberPart
        let specificPrefixes = ["基本", "重要", "応用", "発展"]

        let candidates: [ProblemSearchHit] = {
            if item.isSpecificExample {
                let strictHits = hits.filter { matchesWithBoundary($0.title, exactQuery: normQ) }
                return strictHits.isEmpty ? hits : strictHits
            }
            if qKind == "例題" && !qNum.isEmpty {
                let bareHits = hits.filter { hit in
                    let nt = PDFAssignmentExtractor.normalizeCompact(hit.title)
                    guard matchesWithBoundary(nt, exactQuery: normQ), let r = nt.range(of: normQ) else { return false }
                    let before = String(nt[..<r.lowerBound])
                    return !specificPrefixes.contains(where: { before.hasSuffix($0) })
                }
                if !bareHits.isEmpty { return bareHits }
                let numHits = hits.filter { matchesWithBoundary($0.title, exactQuery: normQ) }
                return numHits.isEmpty ? hits : numHits
            }
            let exactMatches = hits.filter { matchesWithBoundary($0.title, exactQuery: normQ) }
            return exactMatches.isEmpty ? hits : exactMatches
        }()

        if candidates.count == 1 {
            return (candidates[0], candidates)
        }

        let samePageTopics = allItems
            .filter { $0.id != item.id && $0.pdfPageIndex == item.pdfPageIndex }
            .compactMap { $0.topic }
            .joined(separator: " ")
        let nearPageTopics = allItems
            .filter { $0.id != item.id && abs($0.pdfPageIndex - item.pdfPageIndex) == 1 }
            .compactMap { $0.topic }
            .joined(separator: " ")
        let directText = [item.topic ?? "", item.bookHint ?? ""].joined(separator: " ")

        let scored = candidates
            .map { hit -> (hit: ProblemSearchHit, score: Int) in
                guard !hit.snippet.isEmpty else { return (hit, 0) }
                var total = mathUnitScore(text: directText, snippet: hit.snippet) * 3
                total += mathUnitScore(text: samePageTopics, snippet: hit.snippet)
                if total == 0 {
                    total += mathUnitScore(text: nearPageTopics, snippet: hit.snippet)
                }
                return (hit, total)
            }
            .sorted { a, b in
                if a.score != b.score { return a.score > b.score }
                return a.hit.pageNum < b.hit.pageNum
            }

        if scored[0].score > 0 && scored[0].score > scored[1].score {
            return (scored[0].hit, scored.map(\.hit))
        }
        return (nil, scored.map(\.hit))
    }

    static func kindBadgeColor(forKind kind: String) -> Color {
        switch kind {
        case "基本例題", "基本": return .blue
        case "重要例題", "重要": return .orange
        case "応用例題": return .purple
        case "発展例題": return .pink
        case "例題": return .indigo
        case "練習": return .teal
        case "演習問題", "演習": return .green
        case "EX", "Ex", "ex": return .cyan
        default: return .gray
        }
    }
}

// MARK: - バックアップ (.zip) 書き出し＆復元（外部依存ゼロ）

struct BackupSummary: Codable {
    var version: Int = 1
    var createdAt: Date
    var noteCount: Int
    var folderCount: Int
    var pdfCount: Int
    var totalBytes: Int64
}

enum BackupError: LocalizedError {
    case invalidArchive(String)
    case missingIndex
    case corruptIndex
    case unsafeEntry(String)
    case unsupportedCompression(UInt16)
    case decompressionFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidArchive(let msg): return "ZIP ファイルを読み込めませんでした（\(msg)）"
        case .missingIndex: return "バックアップ内に index.json（ノート一覧）が見つかりません。"
        case .corruptIndex: return "バックアップ内の index.json（ノート一覧）が壊れているため復元を中止しました。"
        case .unsafeEntry(let name): return "安全でないファイル名が含まれているため中止しました（\(name)）"
        case .unsupportedCompression(let m): return "未対応の圧縮方式が含まれています（method \(m)）"
        case .decompressionFailed(let name): return "展開に失敗しました（\(name)）"
        }
    }
}

struct BackupFileDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.zip] }

    var data: Data

    init(data: Data = Data()) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

private enum StudyZipArchive {
    private static let crcTable: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFFFFFF
        data.withUnsafeBytes { raw in
            for b in raw {
                let idx = Int((crc ^ UInt32(b)) & 0xFF)
                crc = crcTable[idx] ^ (crc >> 8)
            }
        }
        return crc ^ 0xFFFFFFFF
    }

    private static func appendLE<T: FixedWidthInteger>(_ data: inout Data, _ value: T) {
        var v = value.littleEndian
        withUnsafeBytes(of: &v) { data.append(contentsOf: $0) }
    }

    private static func readU16(_ bytes: [UInt8], at offset: Int) -> UInt16 {
        guard offset + 2 <= bytes.count else { return 0 }
        return UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readU32(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        guard offset + 4 <= bytes.count else { return 0 }
        return UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }

    /// すべてのエントリを標準 PKZIP（method 0 / UTF-8）で生成
    static func createZip(entries: [(name: String, data: Data)]) -> Data {
        var out = Data()
        var central = Data()
        let utf8Flag: UInt16 = 0x0800

        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let body = entry.data
            let crc = crc32(body)
            let size = UInt32(body.count)
            let localOffset = UInt32(out.count)

            // Local file header
            appendLE(&out, UInt32(0x04034B50))
            appendLE(&out, UInt16(20))       // version needed
            appendLE(&out, utf8Flag)         // flags
            appendLE(&out, UInt16(0))        // method: stored
            appendLE(&out, UInt16(0))        // mod time
            appendLE(&out, UInt16(0x5421))   // mod date (2022-01-01)
            appendLE(&out, crc)
            appendLE(&out, size)             // compressed size
            appendLE(&out, size)             // uncompressed size
            appendLE(&out, UInt16(nameData.count))
            appendLE(&out, UInt16(0))        // extra len
            out.append(nameData)
            out.append(body)

            // Central directory header
            appendLE(&central, UInt32(0x02014B50))
            appendLE(&central, UInt16(20))   // version made by
            appendLE(&central, UInt16(20))   // version needed
            appendLE(&central, utf8Flag)     // flags
            appendLE(&central, UInt16(0))    // method: stored
            appendLE(&central, UInt16(0))    // mod time
            appendLE(&central, UInt16(0x5421))
            appendLE(&central, crc)
            appendLE(&central, size)
            appendLE(&central, size)
            appendLE(&central, UInt16(nameData.count))
            appendLE(&central, UInt16(0))    // extra len
            appendLE(&central, UInt16(0))    // comment len
            appendLE(&central, UInt16(0))    // disk number
            appendLE(&central, UInt16(0))    // internal attrs
            appendLE(&central, UInt32(0))    // external attrs
            appendLE(&central, localOffset)
            central.append(nameData)
        }

        let cdOffset = UInt32(out.count)
        let cdSize = UInt32(central.count)
        let count = UInt16(min(entries.count, Int(UInt16.max)))
        out.append(central)

        // End of central directory
        appendLE(&out, UInt32(0x06054B50))
        appendLE(&out, UInt16(0))            // disk number
        appendLE(&out, UInt16(0))            // cd disk
        appendLE(&out, count)
        appendLE(&out, count)
        appendLE(&out, cdSize)
        appendLE(&out, cdOffset)
        appendLE(&out, UInt16(0))            // comment len
        return out
    }

    /// 標準 PKZIP（Stored / Deflate）を安全に展開
    static func extractZip(data: Data) throws -> [(name: String, data: Data)] {
        let bytes = [UInt8](data)
        guard bytes.count >= 22 else {
            throw BackupError.invalidArchive("ファイルが小さすぎます")
        }

        let minOffset = max(0, bytes.count - 65557)
        var eocdOffset: Int? = nil
        var idx = bytes.count - 22
        while idx >= minOffset {
            if readU32(bytes, at: idx) == 0x06054B50 {
                eocdOffset = idx
                break
            }
            if idx == 0 { break }
            idx -= 1
        }
        guard let eocd = eocdOffset else {
            throw BackupError.invalidArchive("終端レコードが見つかりません")
        }

        let totalEntries = Int(readU16(bytes, at: eocd + 10))
        let cdSize = Int(readU32(bytes, at: eocd + 12))
        let cdOffset = Int(readU32(bytes, at: eocd + 16))
        guard cdOffset >= 0, cdOffset + cdSize <= bytes.count else {
            throw BackupError.invalidArchive("ディレクトリ領域が破損しています")
        }

        var results: [(name: String, data: Data)] = []
        var pos = cdOffset
        for _ in 0..<totalEntries {
            guard pos + 46 <= bytes.count, readU32(bytes, at: pos) == 0x02014B50 else {
                throw BackupError.invalidArchive("ディレクトリヘッダが破損しています")
            }
            let method = readU16(bytes, at: pos + 10)
            let compSize = Int(readU32(bytes, at: pos + 20))
            let uncompSize = Int(readU32(bytes, at: pos + 24))
            let nameLen = Int(readU16(bytes, at: pos + 28))
            let extraLen = Int(readU16(bytes, at: pos + 30))
            let commentLen = Int(readU16(bytes, at: pos + 32))
            let localOff = Int(readU32(bytes, at: pos + 42))

            let nameStart = pos + 46
            guard nameStart + nameLen <= bytes.count else {
                throw BackupError.invalidArchive("ファイル名領域が破損しています")
            }
            let rawName = String(decoding: bytes[nameStart..<(nameStart + nameLen)], as: UTF8.self)
            pos = nameStart + nameLen + extraLen + commentLen

            // ディレクトリエントリと macOS メタデータをスキップ
            if rawName.hasSuffix("/") || rawName.hasPrefix("__MACOSX/") || rawName.hasSuffix(".DS_Store") {
                continue
            }
            if rawName.contains("..") || rawName.hasPrefix("/") || rawName.contains("\\") {
                throw BackupError.unsafeEntry(rawName)
            }

            guard localOff + 30 <= bytes.count, readU32(bytes, at: localOff) == 0x04034B50 else {
                throw BackupError.invalidArchive("ローカルヘッダが破損しています")
            }
            let lNameLen = Int(readU16(bytes, at: localOff + 26))
            let lExtraLen = Int(readU16(bytes, at: localOff + 28))
            let dataStart = localOff + 30 + lNameLen + lExtraLen
            guard dataStart + compSize <= bytes.count else {
                throw BackupError.invalidArchive("データ本体が破損しています")
            }

            let fileData: Data
            if method == 0 {
                fileData = Data(bytes[dataStart..<(dataStart + compSize)])
            } else if method == 8 {
                if uncompSize == 0 {
                    fileData = Data()
                } else {
                    var dst = [UInt8](repeating: 0, count: uncompSize)
                    let decodedCount = bytes.withUnsafeBufferPointer { srcBuf -> Int in
                        guard let base = srcBuf.baseAddress else { return 0 }
                        return compression_decode_buffer(
                            &dst,
                            uncompSize,
                            base.advanced(by: dataStart),
                            compSize,
                            nil,
                            COMPRESSION_ZLIB
                        )
                    }
                    guard decodedCount == uncompSize else {
                        throw BackupError.decompressionFailed(rawName)
                    }
                    fileData = Data(dst)
                }
            } else {
                throw BackupError.unsupportedCompression(method)
            }

            results.append((name: rawName, data: fileData))
        }
        return results
    }
}

extension NoteStore {
    private var lastBackupDateKey: String {
        "\(AppConfig.storageKeyPrefix).lastBackupDate"
    }

    var lastBackupDate: Date? {
        get {
            let t = UserDefaults.standard.double(forKey: lastBackupDateKey)
            return t > 0 ? Date(timeIntervalSince1970: t) : nil
        }
        set {
            if let d = newValue {
                UserDefaults.standard.set(d.timeIntervalSince1970, forKey: lastBackupDateKey)
            } else {
                UserDefaults.standard.removeObject(forKey: lastBackupDateKey)
            }
            objectWillChange.send()
        }
    }

    func backupStorageBytes() -> Int64 {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: [.isRegularFileKey, .fileSizeKey]) else {
            return 0
        }
        var total: Int64 = 0
        for u in urls {
            if let vals = try? u.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
               vals.isRegularFile == true {
                total += Int64(vals.fileSize ?? 0)
            }
        }
        return total
    }

    func createBackupArchiveData() throws -> (data: Data, fileName: String, summary: BackupSummary) {
        flush()
        let fm = FileManager.default
        let urls = (try? fm.contentsOfDirectory(
            at: baseDirectory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []

        var entries: [(name: String, data: Data)] = []
        var totalBytes: Int64 = 0
        for u in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let vals = try? u.resourceValues(forKeys: [.isRegularFileKey])
            guard vals?.isRegularFile == true else { continue }
            guard let body = try? Data(contentsOf: u) else { continue }
            entries.append((name: u.lastPathComponent, data: body))
            totalBytes += Int64(body.count)
        }

        // 未保存・空状態でも index.json を必ず同梱する
        if !entries.contains(where: { $0.name == "index.json" }) {
            let idxEnc = JSONEncoder()
            idxEnc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? idxEnc.encode(notes) {
                entries.append((name: "index.json", data: data))
                totalBytes += Int64(data.count)
            }
        }
        if !folders.isEmpty && !entries.contains(where: { $0.name == "folders.json" }) {
            let fEnc = JSONEncoder()
            fEnc.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? fEnc.encode(folders) {
                entries.append((name: "folders.json", data: data))
                totalBytes += Int64(data.count)
            }
        }

        let summary = BackupSummary(
            version: 1,
            createdAt: Date(),
            noteCount: notes.count,
            folderCount: folders.count,
            pdfCount: notes.filter(\.hasPDF).count,
            totalBytes: totalBytes
        )
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        if let manifest = try? enc.encode(summary) {
            entries.insert((name: "manifest.json", data: manifest), at: 0)
        }

        let fmt = DateFormatter()
        fmt.dateFormat = "yyyy-MM-dd-HHmm"
        let fileName = "StudyViewer-Backup-\(fmt.string(from: Date())).zip"
        let zipData = StudyZipArchive.createZip(entries: entries)
        return (zipData, fileName, summary)
    }

    private func validatedBackupEntries(from url: URL) throws -> (entries: [(name: String, data: Data)], summary: BackupSummary) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let zipData = try Data(contentsOf: url)
        let rawEntries = try StudyZipArchive.extractZip(data: zipData)

        // フラット配置および単一トップフォルダ包みの両方を受け入れる
        var normalized: [(name: String, data: Data)] = rawEntries.compactMap { entry in
            let base = (entry.name as NSString).lastPathComponent
            guard !base.isEmpty else { return nil }
            return (name: base, data: entry.data)
        }

        // 実際の保存ファイル名は index.json（旧互換で notes.json も受け入れる）
        let hasIndexJSON = normalized.contains(where: { $0.name == "index.json" })
        guard let indexEntry = normalized.first(where: { $0.name == "index.json" })
                ?? normalized.first(where: { $0.name == "notes.json" }) else {
            throw BackupError.missingIndex
        }
        guard let decodedNotes = try? JSONDecoder().decode([NoteItem].self, from: indexEntry.data) else {
            throw BackupError.corruptIndex
        }
        if !hasIndexJSON && indexEntry.name == "notes.json" {
            normalized.removeAll { $0.name == "notes.json" }
            normalized.append((name: "index.json", data: indexEntry.data))
        }
        let folderCount: Int = {
            guard let fEntry = normalized.first(where: { $0.name == "folders.json" }),
                  let decodedFolders = try? JSONDecoder().decode([NoteFolder].self, from: fEntry.data) else {
                return 0
            }
            return decodedFolders.count
        }()
        let totalBytes = normalized
            .filter { $0.name != "manifest.json" }
            .reduce(Int64(0)) { $0 + Int64($1.data.count) }
        let summary = BackupSummary(
            version: 1,
            createdAt: Date(),
            noteCount: decodedNotes.count,
            folderCount: folderCount,
            pdfCount: decodedNotes.filter(\.hasPDF).count,
            totalBytes: totalBytes
        )
        return (normalized, summary)
    }

    func inspectBackupArchive(at url: URL) throws -> BackupSummary {
        try validatedBackupEntries(from: url).summary
    }

    func restoreBackupArchive(at url: URL) throws -> BackupSummary {
        let (entries, summary) = try validatedBackupEntries(from: url)
        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent("svp-restore-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        for entry in entries where entry.name != "manifest.json" {
            let safeName = (entry.name as NSString).lastPathComponent
            guard !safeName.isEmpty, safeName != ".", safeName != ".." else {
                throw BackupError.unsafeEntry(entry.name)
            }
            let target = staging.appendingPathComponent(safeName)
            try entry.data.write(to: target, options: .atomic)
        }

        // 既存データを消す前に staging が整っていることを保証済み
        if let existing = try? fm.contentsOfDirectory(at: baseDirectory, includingPropertiesForKeys: nil) {
            for item in existing {
                try? fm.removeItem(at: item)
            }
        }
        try fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        let stagedFiles = try fm.contentsOfDirectory(at: staging, includingPropertiesForKeys: nil)
        for item in stagedFiles {
            let dst = baseDirectory.appendingPathComponent(item.lastPathComponent)
            try fm.copyItem(at: item, to: dst)
        }

        saveWorkItem?.cancel()
        saveWorkItem = nil
        dirtySplit.removeAll()
        dirtyPDFPages.removeAll()
        dirtyOverlay.removeAll()
        pendingUpdatedAt.removeAll()
        dirtyIndex = false
        dirtyFolders = false
        splitDrawings.removeAll()
        overlayDrawings.removeAll()
        pdfPageDrawings.removeAll()
        screenshots.removeAll()
        pdfDocuments.removeAll()
        thumbnailCache.removeAll()

        isRestoringBackup = true
        defer { isRestoringBackup = false }
        load()
        thumbnailVersion &+= 1
        return summary
    }

    // MARK: 独自形式パッケージ（.svpkg）書き出し・読み込み（バインダー / ノート / ルーズリーフ / フォルダ）

    private func sanitizeExportFileName(_ raw: String, fallback: String) -> String {
        let cleaned = raw
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: ":", with: "_")
            .replacingOccurrences(of: "\\", with: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? fallback : cleaned
    }

    private func packageAssetEntries(for noteIDs: Set<UUID>) -> [(name: String, data: Data)] {
        let fm = FileManager.default
        let urls = (try? fm.contentsOfDirectory(
            at: baseDirectory,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        let prefixes = noteIDs.map { $0.uuidString }
        var entries: [(name: String, data: Data)] = []
        for url in urls.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let name = url.lastPathComponent
            let matches = prefixes.contains { prefix in
                name == "\(prefix).pdf"
                    || name == "\(prefix)-split.drawing"
                    || name == "\(prefix)-overlay.drawing"
                    || name == "\(prefix)-screen.png"
                    || name.hasPrefix("\(prefix)-pdf-p")
            }
            guard matches, let data = try? Data(contentsOf: url) else { continue }
            entries.append((name: name, data: data))
        }
        return entries
    }

    private func writePackage(
        kind: StudyPackageKind,
        title: String,
        targetNotes: [NoteItem],
        targetFolders: [NoteFolder]
    ) -> URL? {
        flush()
        let noteIDs = Set(targetNotes.map(\.id))
        var entries = packageAssetEntries(for: noteIDs)
        let manifest = StudyPackageManifest(
            format: StudyPackageManifest.formatIdentifier,
            version: 1,
            kind: kind,
            title: title,
            exportedAt: Date(),
            notes: targetNotes,
            folders: targetFolders
        )
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        guard let manifestData = try? enc.encode(manifest) else { return nil }
        entries.insert((name: "package.json", data: manifestData), at: 0)

        let zipData = StudyZipArchive.createZip(entries: entries)
        let fileName = sanitizeExportFileName(title, fallback: kind.rawValue)
        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("\(fileName).svpkg")
        try? FileManager.default.removeItem(at: outURL)
        do {
            try zipData.write(to: outURL, options: .atomic)
            return outURL
        } catch {
            return nil
        }
    }

    func exportPackage(binderID: UUID) -> URL? {
        guard let binder = notes.first(where: { $0.id == binderID && $0.isBinder }) else { return nil }
        let sheets = binderSheets(for: binderID)
        var included = [binder]
        included.append(contentsOf: sheets)
        let sheetIDs = Set(sheets.map(\.id))
        let children = notes.filter { $0.returnNoteID.map { sheetIDs.contains($0) } == true }
        included.append(contentsOf: children)
        return writePackage(kind: .binder, title: binder.title, targetNotes: uniqueNotes(included), targetFolders: [])
    }

    func exportPackage(noteID: UUID) -> URL? {
        guard let note = notes.first(where: { $0.id == noteID }) else { return nil }
        if note.isBinder {
            return exportPackage(binderID: note.id)
        }
        let kind: StudyPackageKind = note.isStandaloneLooseLeaf == true ? .looseLeaf : .note
        var included = [note]
        let children = notes.filter { $0.returnNoteID == note.id }
        included.append(contentsOf: children)
        return writePackage(kind: kind, title: note.title, targetNotes: uniqueNotes(included), targetFolders: [])
    }

    func exportPackage(folderID: UUID) -> URL? {
        guard let folder = folders.first(where: { $0.id == folderID }) else { return nil }
        var included = notes.filter { $0.folderID == folderID }
        // フォルダ内バインダーのシート・子ルーズリーフも欠かさず同梱
        let binderSheetIDs = Set(included.compactMap(\.binderSheetIDs).flatMap { $0 })
        for sid in binderSheetIDs {
            if let s = notes.first(where: { $0.id == sid }) {
                included.append(s)
            }
        }
        let baseIDs = Set(included.map(\.id))
        let children = notes.filter { $0.returnNoteID.map { baseIDs.contains($0) } == true }
        included.append(contentsOf: children)
        return writePackage(kind: .folder, title: folder.name, targetNotes: uniqueNotes(included), targetFolders: [folder])
    }

    private func uniqueNotes(_ items: [NoteItem]) -> [NoteItem] {
        var seen = Set<UUID>()
        return items.filter { seen.insert($0.id).inserted }
    }

    func importPackage(from url: URL, defaultFolderID: UUID? = nil) throws -> StudyPackageImportSummary {
        let accessed = url.startAccessingSecurityScopedResource()
        defer {
            if accessed { url.stopAccessingSecurityScopedResource() }
        }
        let zipData = try Data(contentsOf: url)
        let rawEntries = try StudyZipArchive.extractZip(data: zipData)
        let normalized: [(name: String, data: Data)] = rawEntries.compactMap { entry in
            let base = (entry.name as NSString).lastPathComponent
            guard !base.isEmpty else { return nil }
            return (name: base, data: entry.data)
        }
        guard let manifestEntry = normalized.first(where: { $0.name == "package.json" }) else {
            throw StudyPackageError.missingManifest
        }
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        guard let manifest = try? dec.decode(StudyPackageManifest.self, from: manifestEntry.data),
              manifest.format == StudyPackageManifest.formatIdentifier else {
            throw StudyPackageError.invalidManifest
        }

        // 既存データと衝突しないよう ID を全件新規発行して参照を張り替える
        var folderMap: [UUID: UUID] = [:]
        var importedFolders: [NoteFolder] = []
        for f in manifest.folders {
            let newID = UUID()
            folderMap[f.id] = newID
            var copy = f
            copy.id = newID
            copy.updatedAt = Date()
            importedFolders.append(copy)
        }

        var noteMap: [UUID: UUID] = [:]
        var assignmentMap: [UUID: UUID] = [:]
        for n in manifest.notes {
            noteMap[n.id] = UUID()
            if let items = n.pdfAssignmentItems {
                for item in items {
                    assignmentMap[item.id] = UUID()
                }
            }
        }

        var importedNotes: [NoteItem] = []
        for n in manifest.notes {
            guard let newID = noteMap[n.id] else { continue }
            var copy = n
            copy.id = newID
            if let fid = n.folderID, let mappedFolder = folderMap[fid] {
                copy.folderID = mappedFolder
            } else if manifest.kind == .folder, let firstFolder = importedFolders.first {
                copy.folderID = firstFolder.id
            } else {
                copy.folderID = defaultFolderID
            }
            if let rid = n.returnNoteID {
                copy.returnNoteID = noteMap[rid]
            }
            if let aid = n.assignmentItemID {
                copy.assignmentItemID = assignmentMap[aid]
            }
            if let sids = n.binderSheetIDs {
                copy.binderSheetIDs = sids.compactMap { noteMap[$0] }
            }
            if let items = n.pdfAssignmentItems {
                copy.pdfAssignmentItems = items.map { item in
                    var c = item
                    if let mapped = assignmentMap[item.id] {
                        c.id = mapped
                    }
                    if let lid = item.linkedLooseLeafID {
                        c.linkedLooseLeafID = noteMap[lid]
                    }
                    return c
                }
            }
            copy.updatedAt = Date()
            importedNotes.append(copy)
        }

        // 添付ファイル（描画・PDF・スクショ）を新 UUID 名で書き込む
        let sortedOldIDs = noteMap.keys.sorted { $0.uuidString.count > $1.uuidString.count }
        for entry in normalized where entry.name != "package.json" {
            guard let oldID = sortedOldIDs.first(where: { entry.name.hasPrefix($0.uuidString) }),
                  let newID = noteMap[oldID] else { continue }
            let suffix = String(entry.name.dropFirst(oldID.uuidString.count))
            let validSuffix = suffix == ".pdf"
                || suffix == "-split.drawing"
                || suffix == "-overlay.drawing"
                || suffix == "-screen.png"
                || suffix.hasPrefix("-pdf-p")
            guard validSuffix else { continue }
            let dest = baseDirectory.appendingPathComponent("\(newID.uuidString)\(suffix)")
            try entry.data.write(to: dest, options: .atomic)
        }

        // 新規 PDF の Document キャッシュを読み込み
        for n in importedNotes where n.hasPDF {
            let url = pdfURL(n.id)
            if let doc = PDFDocument(url: url) {
                pdfDocuments[n.id] = doc
            }
        }

        folders.append(contentsOf: importedFolders)
        notes.append(contentsOf: importedNotes)
        dirtyFolders = dirtyFolders || !importedFolders.isEmpty
        dirtyIndex = true
        if !importedFolders.isEmpty { saveFoldersNow() }
        saveIndexNow()
        thumbnailVersion &+= 1

        let openedID: UUID? = {
            if let binder = importedNotes.first(where: \.isBinder) { return binder.id }
            return importedNotes.first(where: { $0.returnNoteID == nil })?.id ?? importedNotes.first?.id
        }()

        reconcileAssignmentLinks()

        return StudyPackageImportSummary(
            kind: manifest.kind,
            title: manifest.title,
            noteCount: importedNotes.count,
            folderCount: importedFolders.count,
            openedNoteID: openedID
        )
    }
}

enum StudyPackageKind: String, Codable {
    case binder
    case note
    case looseLeaf
    case folder

    var displayName: String {
        switch self {
        case .binder: return "バインダー"
        case .note: return "ノート"
        case .looseLeaf: return "ルーズリーフ"
        case .folder: return "フォルダ"
        }
    }
}

struct StudyPackageManifest: Codable {
    static let formatIdentifier = "studyviewer-package"

    var format: String
    var version: Int
    var kind: StudyPackageKind
    var title: String
    var exportedAt: Date
    var notes: [NoteItem]
    var folders: [NoteFolder]
}

struct StudyPackageImportSummary {
    var kind: StudyPackageKind
    var title: String
    var noteCount: Int
    var folderCount: Int
    var openedNoteID: UUID?
}

enum StudyPackageError: LocalizedError {
    case missingManifest
    case invalidManifest

    var errorDescription: String? {
        switch self {
        case .missingManifest:
            return "独自形式ファイル（package.json）が見つかりません。"
        case .invalidManifest:
            return "このファイルは対応していない形式か、破損しています。"
        }
    }
}

