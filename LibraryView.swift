import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - サイドバー項目・並び順・表示モード

enum LibrarySidebarTab: String, CaseIterable, Identifiable {
    case documents
    case favorites
    case assignments
    case pdfs
    case looseLeaf

    var id: String { rawValue }

    var title: String {
        switch self {
        case .documents: return "書類"
        case .favorites: return "よく使う項目"
        case .assignments: return "未完了の課題"
        case .pdfs: return "PDF"
        case .looseLeaf: return "ルーズリーフ"
        }
    }

    var symbolName: String {
        switch self {
        case .documents: return "folder.fill"
        case .favorites: return "bookmark.square"
        case .assignments: return "checklist"
        case .pdfs: return "doc.richtext"
        case .looseLeaf: return "note.text"
        }
    }
}

enum LibrarySortOrder: String, CaseIterable, Identifiable {
    case updated
    case created
    case title

    var id: String { rawValue }

    var label: String {
        switch self {
        case .updated: return "更新日順"
        case .created: return "作成日順"
        case .title: return "名前順"
        }
    }

    var symbolName: String {
        switch self {
        case .updated: return "clock"
        case .created: return "calendar"
        case .title: return "textformat"
        }
    }
}

private let svpCoverPalette: [(name: String, hex: String)] = [
    ("スカイ", "#4AD0F5"),
    ("ブルー", "#3B82F6"),
    ("ミント", "#34D399"),
    ("コーラル", "#FB7185"),
    ("アンバー", "#FBBF24"),
    ("ラベンダー", "#A78BFA"),
    ("ネイビー", "#1E3A5F"),
    ("チャコール", "#334155")
]

// MARK: - Color Hex ヘルパー

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r, g, b: Double
        if cleaned.count == 6 {
            r = Double((value >> 16) & 0xFF) / 255.0
            g = Double((value >> 8) & 0xFF) / 255.0
            b = Double(value & 0xFF) / 255.0
        } else {
            r = 0.29; g = 0.82; b = 0.96
        }
        self.init(red: r, green: g, blue: b)
    }

    func darkened(by amount: Double = 0.18) -> Color {
        let ui = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        guard ui.getRed(&r, green: &g, blue: &b, alpha: &a) else { return self }
        let factor = CGFloat(max(0, 1 - amount))
        return Color(red: Double(r * factor), green: Double(g * factor), blue: Double(b * factor), opacity: Double(a))
    }
}

// MARK: - GoodNotes 6 風 物理ノート表紙＆冊子サムネイル

private struct NotebookCoverView: View {
    let note: NoteItem
    let thumbnail: UIImage
    let isDark: Bool
    let hasStrokes: Bool
    let assignmentSummary: (done: Int, total: Int)?
    let looseLeafCount: Int

    private var coverHex: String {
        if let hex = note.coverColorHex, !hex.isEmpty {
            return hex
        }
        let idx = abs(note.id.hashValue) % svpCoverPalette.count
        return svpCoverPalette[idx].hex
    }

    var body: some View {
        if note.hasPDF {
            pdfBookletView
        } else if note.isScratchpad {
            looseLeafSheetView
        } else {
            boundNotebookView
        }
    }

    /// GoodNotes の「Kada」のような背表紙・ゴムバンド・紙束・星リボン付き物理ノート
    private var boundNotebookView: some View {
        let base = Color(hex: coverHex)
        let strap = base.darkened(by: 0.22)
        let spine = base.darkened(by: 0.14)
        let paperEdge = isDark ? Color(white: 0.72) : Color(white: 0.93)

        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let r = max(8, w * 0.055)
            let paperPeek = max(5, w * 0.038)
            let bandW = max(8, w * 0.068)
            let bandInset = max(14, w * 0.12)

            ZStack(alignment: .leading) {
                // 下に重なる白い紙の束（右側から少し覗かせる）
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .fill(paperEdge)
                    .overlay(
                        RoundedRectangle(cornerRadius: r, style: .continuous)
                            .strokeBorder(Color.black.opacity(isDark ? 0.28 : 0.09), lineWidth: 0.6)
                    )
                    .frame(width: w - 2, height: h - 3)
                    .offset(x: 2, y: 1.5)
                    .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: 7, x: 0, y: 4)

                // 表紙本体
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [base.opacity(0.96), base.darkened(by: 0.05)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )

                    // 左側の背表紙と折り目の影
                    HStack(spacing: 0) {
                        LinearGradient(
                            colors: [spine.opacity(0.55), spine.opacity(0.18), Color.clear],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                        .frame(width: max(12, w * 0.09))
                        Rectangle()
                            .fill(Color.black.opacity(0.08))
                            .frame(width: 0.75)
                        Spacer()
                    }

                    // 右側の縦ゴムバンド（GoodNotes 象徴デザイン）
                    HStack {
                        Spacer()
                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [strap.opacity(0.92), strap],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: bandW)
                            .shadow(color: Color.black.opacity(0.16), radius: 1.5, x: -0.5, y: 0)
                            .padding(.trailing, bandInset)
                    }

                    // ノートに書き込みがある場合だけ、中央に小さな白い紙窓プレビュー
                    if hasStrokes {
                        Image(uiImage: thumbnail)
                            .resizable()
                            .scaledToFill()
                            .frame(width: w * 0.56, height: h * 0.44)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.85), lineWidth: 1.5)
                            )
                            .shadow(color: Color.black.opacity(0.16), radius: 3, x: 0, y: 2)
                            .position(x: (w - paperPeek) * 0.42, y: h * 0.48)
                    }

                    // 左下にさりげなく罫線アイコン（方眼 / ドット / 無地）
                    VStack {
                        Spacer()
                        HStack(spacing: 4) {
                            Image(systemName: note.paperStyle == .grid ? "square.grid.3x3" : (note.paperStyle == .dots ? "circle.grid.3x3" : "doc"))
                                .font(.system(size: 10, weight: .semibold))
                            Text(note.paperStyle.title)
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundColor(.white.opacity(0.82))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.18), in: Capsule())
                        .padding(.leading, max(10, w * 0.08))
                        .padding(.bottom, 10)
                    }

                    // 右上のピン留め星リボンバッジ（GoodNotes 風）
                    if note.isPinned {
                        VStack {
                            HStack {
                                Spacer()
                                Image(systemName: "star.fill")
                                    .font(.system(size: max(12, w * 0.085), weight: .bold))
                                    .foregroundColor(.white)
                                    .shadow(color: Color.black.opacity(0.28), radius: 2, x: 0, y: 1)
                                    .padding(6)
                                    .background(
                                        Circle()
                                            .fill(Color.black.opacity(0.22))
                                            .overlay(Circle().strokeBorder(Color.white.opacity(0.5), lineWidth: 1))
                                    )
                                    .padding(.top, 8)
                                    .padding(.trailing, max(4, bandInset - bandW * 0.45))
                            }
                            Spacer()
                        }
                    }

                    // 右下のルーズリーフ枚数タグ
                    if looseLeafCount > 0 {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                HStack(spacing: 2) {
                                    Image(systemName: "note.text")
                                        .font(.system(size: 9, weight: .bold))
                                    if looseLeafCount > 1 {
                                        Text("\(looseLeafCount)")
                                            .font(.system(size: 9, weight: .bold))
                                    }
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.92), in: Capsule())
                                .padding(.trailing, 8)
                                .padding(.bottom, 10)
                            }
                        }
                    }
                }
                .frame(width: w - paperPeek, height: h)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
                )
            }
        }
        .aspectRatio(0.76, contentMode: .fit)
    }

    /// PDF 冊子（重なりページ束＋1ページ目サムネイル＋課題進捗・ルーズリーフ数）
    private var pdfBookletView: some View {
        let paperEdge = isDark ? Color(white: 0.24) : Color(white: 0.94)
        return GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let r = max(8, w * 0.05)

            ZStack(alignment: .leading) {
                if note.pdfPageCount > 1 {
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .fill(paperEdge)
                        .overlay(
                            RoundedRectangle(cornerRadius: r, style: .continuous)
                                .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.10), lineWidth: 0.6)
                        )
                        .frame(width: w - 2, height: h - 4)
                        .offset(x: 4, y: 2)
                }

                ZStack {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFill()
                        .frame(width: max(w - 4, 1), height: h)
                        .clipped()

                    // 上下オーバーレイバッジ
                    VStack {
                        HStack(alignment: .top) {
                            Text("PDF · \(note.pdfPageCount)p")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.red.opacity(0.86), in: Capsule())

                            Spacer()

                            if note.isPinned {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(.yellow)
                                    .padding(5)
                                    .background(Color.black.opacity(0.54), in: Circle())
                            }
                        }
                        .padding(7)

                        Spacer()

                        HStack(alignment: .bottom) {
                            if let summary = assignmentSummary {
                                Text("課題 \(summary.done)/\(summary.total)")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        (summary.done == summary.total ? Color.green : Color.accentColor).opacity(0.92),
                                        in: Capsule()
                                    )
                            }
                            Spacer()
                            if looseLeafCount > 0 {
                                HStack(spacing: 2) {
                                    Image(systemName: "note.text")
                                        .font(.system(size: 9, weight: .bold))
                                    Text("\(looseLeafCount)")
                                        .font(.system(size: 9, weight: .bold))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.teal.opacity(0.92), in: Capsule())
                            }
                        }
                        .padding(7)
                    }
                }
                .frame(width: max(w - 4, 1), height: h)
                .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: r, style: .continuous)
                        .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 0.75)
                )
                .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.12), radius: 7, x: 0, y: 4)
            }
        }
        .aspectRatio(0.76, contentMode: .fit)
    }

    /// ルーズリーフ単体（左穴パンチ＋紙カード）
    private var looseLeafSheetView: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let r = max(8, w * 0.045)

            ZStack(alignment: .leading) {
                Image(uiImage: thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: w, height: h)
                    .clipped()

                // 左端のルーズリーフ穴
                VStack(spacing: h * 0.085) {
                    ForEach(0..<6, id: \.self) { _ in
                        Circle()
                            .fill(isDark ? Color(red: 0.08, green: 0.085, blue: 0.095) : Color(uiColor: .systemGroupedBackground))
                            .frame(width: max(6, w * 0.042), height: max(6, w * 0.042))
                            .overlay(
                                Circle()
                                    .strokeBorder(Color.black.opacity(isDark ? 0.35 : 0.14), lineWidth: 0.6)
                            )
                    }
                }
                .padding(.leading, max(7, w * 0.048))

                VStack {
                    HStack {
                        Spacer()
                        Text("ルーズリーフ")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.teal.opacity(0.90), in: Capsule())
                    }
                    .padding(7)
                    Spacer()
                }
            }
            .frame(width: w, height: h)
            .clipShape(RoundedRectangle(cornerRadius: r, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: r, style: .continuous)
                    .strokeBorder(isDark ? Color.white.opacity(0.14) : Color.black.opacity(0.10), lineWidth: 0.75)
            )
            .shadow(color: Color.black.opacity(isDark ? 0.32 : 0.10), radius: 6, x: 0, y: 3)
        }
        .aspectRatio(0.76, contentMode: .fit)
    }
}

// MARK: - GoodNotes 6 風 フォルダアイコンタイル

private struct GoodNotesFolderTile: View {
    let color: Color
    let count: Int
    let isDark: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let tabH = h * 0.16
            let bodyTop = tabH * 0.55

            ZStack(alignment: .topLeading) {
                // 後ろのフォルダ耳タブ
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(color.darkened(by: 0.14))
                    .frame(width: w * 0.42, height: tabH * 1.45)
                    .padding(.leading, 2)

                // 白い中紙がわずかに覗く
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isDark ? Color(white: 0.82) : Color.white)
                    .frame(width: w * 0.86, height: h * 0.25)
                    .offset(x: w * 0.07, y: bodyTop - 3)

                // フォルダ前面
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [color.opacity(0.95), color.darkened(by: 0.08)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(Color.white.opacity(0.24), lineWidth: 0.75)
                        )
                        .shadow(color: Color.black.opacity(isDark ? 0.32 : 0.12), radius: 6, x: 0, y: 3)

                    Text("\(count)")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white.opacity(0.92))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.20), in: Capsule())
                        .padding(8)
                }
                .frame(width: w, height: h - bodyTop)
                .offset(y: bodyTop)
            }
        }
        .aspectRatio(1.18, contentMode: .fit)
    }
}

// MARK: - GoodNotes 6 風ホームライブラリ画面

struct LibraryView: View {
    @ObservedObject var store: NoteStore
    let effectiveIsDark: Bool
    let onOpenNote: (UUID) -> Void
    let onOpenAssignment: (UUID, AssignmentItem) -> Void
    let onOpenWebOnly: () -> Void
    let onOpenSettings: () -> Void

    @State private var activeTab: LibrarySidebarTab = .documents
    @State private var currentFolderID: UUID? = nil
    @State private var isSidebarVisible: Bool = true
    @State private var isSearchExpanded: Bool = false
    @State private var searchText: String = ""
    @State private var sortOrder: LibrarySortOrder = .updated
    @State private var isListMode: Bool = false

    // モーダル / アラート状態
    @State private var showPDFImporter = false
    @State private var pdfImportError: String? = nil

    @State private var showNewFolderAlert = false
    @State private var newFolderName: String = ""
    @State private var newFolderColorHex: String = "#3B82F6"

    @State private var renameFolderTarget: NoteFolder? = nil
    @State private var renameFolderText: String = ""
    @State private var deleteFolderTarget: NoteFolder? = nil

    @State private var renameNoteTarget: NoteItem? = nil
    @State private var renameNoteText: String = ""
    @State private var deleteNoteTarget: NoteItem? = nil

    private let darkBg = Color(red: 0.078, green: 0.082, blue: 0.090)
    private let darkSidebarBg = Color(red: 0.102, green: 0.108, blue: 0.120)
    private let lightSidebarBg = Color(red: 0.933, green: 0.953, blue: 0.969)
    private let goodNotesBlue = Color(red: 0.04, green: 0.45, blue: 0.88)

    private var currentFolder: NoteFolder? {
        guard let fid = currentFolderID else { return nil }
        return store.folders.first(where: { $0.id == fid })
    }

    private var undoneEntries: [(note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int)] {
        store.undoneAssignments()
    }

    private var looseLeafCountAll: Int {
        store.notes.filter(\.isScratchpad).count
    }

    private var favoriteCount: Int {
        store.notes.filter { !$0.isScratchpad && $0.isPinned }.count
    }

    private var pageTitle: String {
        if let folder = currentFolder {
            return folder.name
        }
        return activeTab.title
    }

    private var visibleFolders: [NoteFolder] {
        guard activeTab == .documents, currentFolderID == nil else { return [] }
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = q.isEmpty ? store.folders : store.folders.filter { $0.name.lowercased().contains(q) }
        return base.sorted { lhs, rhs in
            switch sortOrder {
            case .updated: return lhs.updatedAt > rhs.updatedAt
            case .created: return lhs.createdAt > rhs.createdAt
            case .title: return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    private var visibleNotes: [NoteItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()

        var list = store.notes.filter { note in
            switch activeTab {
            case .documents:
                if note.isScratchpad && q.isEmpty { return false }
                if let fid = currentFolderID, q.isEmpty {
                    guard note.folderID == fid else { return false }
                } else if currentFolderID == nil && q.isEmpty {
                    guard note.folderID == nil || !store.folders.contains(where: { $0.id == note.folderID }) else {
                        return false
                    }
                }
            case .favorites:
                if note.isScratchpad || !note.isPinned { return false }
            case .pdfs:
                if !note.hasPDF { return false }
            case .looseLeaf:
                if !note.isScratchpad { return false }
            case .assignments:
                return false
            }

            if !q.isEmpty {
                let hay = [note.title, note.pdfTitle ?? "", store.folderName(for: note.folderID) ?? ""]
                    .joined(separator: " ")
                    .lowercased()
                if !hay.contains(q) { return false }
            }
            return true
        }

        list.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            switch sortOrder {
            case .updated: return lhs.updatedAt > rhs.updatedAt
            case .created: return lhs.createdAt > rhs.createdAt
            case .title: return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
        }
        return list
    }

    private var gridColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 152, maximum: 192), spacing: 26, alignment: .top)]
    }

    var body: some View {
        GeometryReader { geo in
            let isCompact = geo.size.width < 680
            let showSidebarPane = isSidebarVisible && !isCompact

            ZStack(alignment: .leading) {
                HStack(spacing: 0) {
                    if showSidebarPane {
                        sidebarView(isCompactOverlay: false)
                            .frame(width: 248)
                            .transition(.move(edge: .leading).combined(with: .opacity))
                    }

                    mainContentArea(isCompact: isCompact, sidebarShowing: showSidebarPane)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }

                // コンパクト幅（縦向き iPhone 等）でサイドバーを開いたときのオーバーレイ
                if isCompact && isSidebarVisible {
                    Color.black.opacity(0.28)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isSidebarVisible = false
                            }
                        }
                    sidebarView(isCompactOverlay: true)
                        .frame(width: 256)
                        .shadow(color: .black.opacity(0.22), radius: 18, x: 4, y: 0)
                        .transition(.move(edge: .leading))
                }
            }
            .onAppear {
                if isCompact {
                    isSidebarVisible = false
                }
            }
        }
        .background(effectiveIsDark ? darkBg : Color.white)
        .onChange(of: store.folders) { folders in
            if let fid = currentFolderID, !folders.contains(where: { $0.id == fid }) {
                currentFolderID = nil
            }
        }
        .fileImporter(
            isPresented: $showPDFImporter,
            allowedContentTypes: [.pdf],
            allowsMultipleSelection: false
        ) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                let (noteID, err) = store.addNoteWithPDF(from: url, folderID: currentFolderID)
                if let err = err {
                    pdfImportError = err
                } else if let noteID = noteID {
                    onOpenNote(noteID)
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
        .alert("新規フォルダ", isPresented: $showNewFolderAlert) {
            TextField("フォルダ名（例: 数学I・A）", text: $newFolderName)
            Button("キャンセル", role: .cancel) { newFolderName = "" }
            Button("作成") {
                _ = store.addFolder(name: newFolderName, colorHex: newFolderColorHex)
                newFolderName = ""
            }
        } message: {
            Text("PDF やノートを教科・単元ごとに整理できます。")
        }
        .alert("フォルダ名を変更", isPresented: Binding(
            get: { renameFolderTarget != nil },
            set: { if !$0 { renameFolderTarget = nil } }
        )) {
            TextField("フォルダ名", text: $renameFolderText)
            Button("キャンセル", role: .cancel) { renameFolderTarget = nil }
            Button("変更") {
                if let target = renameFolderTarget {
                    store.renameFolder(target.id, to: renameFolderText)
                }
                renameFolderTarget = nil
            }
        }
        .confirmationDialog(
            "フォルダを削除しますか？",
            isPresented: Binding(
                get: { deleteFolderTarget != nil },
                set: { if !$0 { deleteFolderTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("フォルダだけ削除（中のノートは残す）", role: .destructive) {
                if let target = deleteFolderTarget {
                    if currentFolderID == target.id { currentFolderID = nil }
                    store.deleteFolder(target.id)
                }
                deleteFolderTarget = nil
            }
            Button("キャンセル", role: .cancel) { deleteFolderTarget = nil }
        } message: {
            Text(deleteFolderTarget.map { "「\($0.name)」を削除します。中のノートや PDF は書類ルートへ戻ります。" } ?? "")
        }
        .alert("タイトルを変更", isPresented: Binding(
            get: { renameNoteTarget != nil },
            set: { if !$0 { renameNoteTarget = nil } }
        )) {
            TextField("タイトル", text: $renameNoteText)
            Button("キャンセル", role: .cancel) { renameNoteTarget = nil }
            Button("変更") {
                if let target = renameNoteTarget {
                    store.rename(target.id, to: renameNoteText)
                }
                renameNoteTarget = nil
            }
        }
        .confirmationDialog(
            "削除しますか？",
            isPresented: Binding(
                get: { deleteNoteTarget != nil },
                set: { if !$0 { deleteNoteTarget = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("削除", role: .destructive) {
                if let target = deleteNoteTarget {
                    store.deleteNote(target.id)
                }
                deleteNoteTarget = nil
            }
            Button("キャンセル", role: .cancel) { deleteNoteTarget = nil }
        } message: {
            Text(deleteNoteTarget.map { "「\($0.title)」の書き込みと PDF を端末から削除します。" } ?? "")
        }
    }

    // MARK: 左サイドバー（GoodNotes 6 風）

    private func sidebarView(isCompactOverlay: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            // 上端トグルボタン（iOS 26 ネイティブ Liquid Glass）
            HStack {
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        isSidebarVisible = false
                    }
                } label: {
                    Image(systemName: "sidebar.left")
                        .font(.body.weight(.medium))
                        .foregroundColor(.primary)
                        .frame(width: 40, height: 40)
                        .svpGlassCircle(interactive: true)
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("サイドバーを閉じる")
            }
            .padding(.top, 12)
            .padding(.trailing, 14)
            .padding(.bottom, 10)

            SVPGlassContainer(spacing: 4) {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(LibrarySidebarTab.allCases) { tab in
                        let isSelected = (activeTab == tab && currentFolderID == nil)
                        let badgeCount: Int? = {
                            switch tab {
                            case .assignments: return undoneEntries.isEmpty ? nil : undoneEntries.count
                            case .favorites: return favoriteCount > 0 ? favoriteCount : nil
                            case .looseLeaf: return looseLeafCountAll > 0 ? looseLeafCountAll : nil
                            default: return nil
                            }
                        }()
                        Button {
                            withAnimation(.easeOut(duration: 0.16)) {
                                activeTab = tab
                                currentFolderID = nil
                                if isCompactOverlay {
                                    isSidebarVisible = false
                                }
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: tab.symbolName)
                                    .font(.body.weight(.medium))
                                    .foregroundColor(
                                        isSelected
                                            ? (tab == .documents ? goodNotesBlue : .accentColor)
                                            : (tab == .assignments && !undoneEntries.isEmpty ? .orange : .primary.opacity(0.85))
                                    )
                                    .frame(width: 24)
                                Text(tab.title)
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                if let badge = badgeCount {
                                    Text("\(badge)")
                                        .font(.caption2.weight(.bold))
                                        .foregroundColor(tab == .assignments ? .white : .secondary)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(
                                            tab == .assignments
                                                ? Color.orange
                                                : (effectiveIsDark ? Color.white.opacity(0.10) : Color.black.opacity(0.07)),
                                            in: Capsule()
                                        )
                                }
                            }
                            .padding(.horizontal, 14)
                            .frame(height: 44)
                            .modifier(SVPSidebarItemGlassModifier(isSelected: isSelected, isDark: effectiveIsDark))
                            .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .padding(.horizontal, 12)
                    }
                }
            }

            Spacer()

            // 下部: 教材だけ開くショートカット
            Divider()
                .padding(.horizontal, 18)
                .padding(.vertical, 6)

            Button {
                if isCompactOverlay { isSidebarVisible = false }
                onOpenWebOnly()
            } label: {
                HStack(spacing: 12) {
                    Image(systemName: "safari")
                        .font(.body.weight(.medium))
                        .foregroundColor(.accentColor)
                        .frame(width: 24)
                    Text("教材だけ開く")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(height: 42)
                .contentShape(Capsule())
            }
            .buttonStyle(SVPTapButtonStyle())
            .padding(.horizontal, 12)
            .padding(.bottom, 18)
        }
        .background(
            Group {
                if isCompactOverlay {
                    Rectangle().fill(.regularMaterial).ignoresSafeArea()
                } else {
                    (effectiveIsDark ? darkSidebarBg : lightSidebarBg).ignoresSafeArea()
                }
            }
        )
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(effectiveIsDark ? Color.white.opacity(0.07) : Color.black.opacity(0.06))
                .frame(width: 0.5)
                .ignoresSafeArea()
        }
    }

    // MARK: 右メイン領域（GoodNotes 6 風）

    private func mainContentArea(isCompact: Bool, sidebarShowing: Bool) -> some View {
        VStack(spacing: 0) {
            // 右上ユーティリティバー（iPadOS 26 ネイティブ GlassEffectContainer）
            SVPGlassContainer(spacing: 10) {
                HStack(spacing: 10) {
                    if !sidebarShowing {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                isSidebarVisible = true
                            }
                        } label: {
                            Image(systemName: "sidebar.left")
                                .font(.body.weight(.medium))
                                .foregroundColor(.primary)
                                .frame(width: 40, height: 40)
                                .svpGlassCircle(interactive: true)
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel("サイドバーを開く")
                    }

                    Spacer(minLength: 8)

                    if isSearchExpanded {
                        HStack(spacing: 6) {
                            Image(systemName: "magnifyingglass")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            TextField("タイトル・PDF名で検索", text: $searchText)
                                .font(.subheadline)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled(true)
                                .frame(minWidth: 110, maxWidth: 230)
                            Button {
                                searchText = ""
                                withAnimation(.easeOut(duration: 0.16)) {
                                    isSearchExpanded = false
                                }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.subheadline)
                                    .foregroundColor(.secondary)
                            }
                            .buttonStyle(SVPTapButtonStyle())
                        }
                        .padding(.horizontal, 14)
                        .frame(height: 40)
                        .svpGlassCapsule(interactive: true)
                        .transition(.opacity.combined(with: .scale(scale: 0.94, anchor: .trailing)))
                    }

                    HStack(spacing: 2) {
                        if !isSearchExpanded {
                            Button {
                                withAnimation(.easeOut(duration: 0.16)) {
                                    isSearchExpanded = true
                                }
                            } label: {
                                Image(systemName: "magnifyingglass")
                                    .font(.body.weight(.medium))
                                    .foregroundColor(.primary)
                                    .frame(width: 38, height: 38)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(SVPTapButtonStyle())
                            .accessibilityLabel("検索")
                        }

                        Button {
                            onOpenWebOnly()
                        } label: {
                            Image(systemName: "safari")
                                .font(.body.weight(.medium))
                                .foregroundColor(.primary)
                                .frame(width: 38, height: 38)
                                .contentShape(Circle())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel("教材だけ開く")

                        Button {
                            onOpenSettings()
                        } label: {
                            Image(systemName: "gearshape")
                                .font(.body.weight(.medium))
                                .foregroundColor(.primary)
                                .frame(width: 38, height: 38)
                                .contentShape(Circle())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .accessibilityLabel("設定")
                    }
                    .padding(.horizontal, 4)
                    .frame(height: 40)
                    .svpGlassCapsule(interactive: true)
                }
            }
            .padding(.horizontal, isCompact ? 18 : 30)
            .padding(.top, 12)
            .padding(.bottom, 6)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    // でっかい GoodNotes 風見出し
                    HStack(alignment: .center, spacing: 10) {
                        if currentFolder != nil {
                            Button {
                                withAnimation(.easeInOut(duration: 0.18)) {
                                    currentFolderID = nil
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.title3.weight(.bold))
                                    .foregroundColor(.secondary)
                                    .frame(width: 32, height: 32)
                                    .contentShape(Circle())
                            }
                            .buttonStyle(SVPTapButtonStyle())
                        }
                        Text(pageTitle)
                            .font(.system(size: isCompact ? 28 : 34, weight: .bold))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Spacer()
                    }

                    // サブ操作行（iOS 26 ネイティブ Liquid Glass コントロール群）
                    if activeTab != .assignments {
                        SVPGlassContainer(spacing: 10) {
                            HStack(spacing: 10) {
                                Menu {
                                    ForEach(LibrarySortOrder.allCases) { order in
                                        Button {
                                            sortOrder = order
                                        } label: {
                                            if sortOrder == order {
                                                Label(order.label, systemImage: "checkmark")
                                            } else {
                                                Label(order.label, systemImage: order.symbolName)
                                            }
                                        }
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "line.3.horizontal.decrease")
                                            .font(.subheadline.weight(.medium))
                                        Text(sortOrder == .updated ? "すべて" : sortOrder.label)
                                            .font(.subheadline.weight(.medium))
                                    }
                                    .foregroundColor(.primary)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .svpGlassCapsule(interactive: true)
                                }

                                Spacer()

                                newActionMenu

                                Button {
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        isListMode.toggle()
                                    }
                                } label: {
                                    Image(systemName: isListMode ? "square.grid.2x2" : "list.bullet")
                                        .font(.body.weight(.medium))
                                        .foregroundColor(.primary)
                                        .frame(width: 38, height: 38)
                                        .svpGlassCircle(interactive: true)
                                }
                                .buttonStyle(SVPTapButtonStyle())
                                .accessibilityLabel(isListMode ? "グリッド表示に切替" : "リスト表示に切替")
                            }
                        }
                    }

                    // 未完了の課題タブ or 書類ルート最上部の未完了の課題ボード
                    if activeTab == .assignments {
                        fullAssignmentsList
                    } else {
                        if activeTab == .documents && currentFolderID == nil && searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            undoneAssignmentsStrip
                        }

                        if visibleFolders.isEmpty && visibleNotes.isEmpty {
                            emptyDocumentsState
                        } else if isListMode {
                            documentsListView
                        } else {
                            documentsGridView
                        }
                    }
                }
                .padding(.horizontal, isCompact ? 18 : 30)
                .padding(.top, 8)
                .padding(.bottom, 48)
            }
        }
    }

    // MARK: GoodNotes 風「+ 新規」青いカプセルボタン

    private var newActionMenu: some View {
        Menu {
            Section("新しいノート") {
                Button {
                    let id = store.addNote(paperStyle: .grid, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（方眼）", systemImage: "square.grid.3x3")
                }
                Button {
                    let id = store.addNote(paperStyle: .dots, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（ドット）", systemImage: "circle.grid.3x3")
                }
                Button {
                    let id = store.addNote(paperStyle: .plain, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("ノート（無地）", systemImage: "doc")
                }
            }
            Divider()
            Button {
                showPDFImporter = true
            } label: {
                Label("PDF を読み込む…", systemImage: "doc.badge.plus")
            }
            if activeTab == .documents && currentFolderID == nil {
                Button {
                    newFolderName = ""
                    newFolderColorHex = NoteFolder.palette[store.folders.count % NoteFolder.palette.count].hex
                    showNewFolderAlert = true
                } label: {
                    Label("フォルダ", systemImage: "folder.badge.plus")
                }
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: "plus")
                    .font(.subheadline.weight(.bold))
                Text("新規")
                    .font(.subheadline.weight(.bold))
            }
            .foregroundColor(.white)
            .padding(.horizontal, 16)
            .frame(height: 38)
            .svpGlassCapsule(tint: goodNotesBlue, interactive: true)
        }
        .buttonStyle(SVPTapButtonStyle())
    }

    // MARK: 未完了の課題ストリップ（書類ルート最上部）

    @ViewBuilder
    private var undoneAssignmentsStrip: some View {
        let undone = undoneEntries
        if !undone.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Text("未完了の課題")
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.primary)
                    Text("残り \(undone.count) 問")
                        .font(.caption2.weight(.bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.orange, in: Capsule())

                    Spacer()

                    if undone.count > 4 {
                        Button("すべて見る") {
                            withAnimation(.easeOut(duration: 0.16)) {
                                activeTab = .assignments
                            }
                        }
                        .font(.caption.weight(.semibold))
                    }

                    if let first = undone.first {
                        Button {
                            onOpenAssignment(first.note.id, first.item)
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "play.fill")
                                    .font(.caption2.weight(.bold))
                                Text("続きから")
                                    .font(.caption.weight(.bold))
                            }
                        }
                        .svpGlassProminentButton(tint: goodNotesBlue)
                    }
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(Array(undone.prefix(12)), id: \.item.id) { entry in
                            undoneAssignmentCard(entry, cardWidth: 214)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
            .padding(14)
            .svpGlassPill(
                cornerRadius: 20,
                interactive: false,
                fallback: effectiveIsDark ? Color.white.opacity(0.045) : Color(red: 0.96, green: 0.97, blue: 0.985)
            )
        }
    }

    // MARK: 未完了の課題フル一覧（サイドバー「未完了の課題」）

    private var fullAssignmentsList: some View {
        let undone = undoneEntries
        return Group {
            if undone.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: store.hasAnyAssignments ? "checkmark.seal.fill" : "checklist")
                        .font(.system(size: 44, weight: .light))
                        .foregroundColor(store.hasAnyAssignments ? .green : .secondary)
                    Text(store.hasAnyAssignments ? "すべての課題を完了しました！" : "まだ抽出された課題がありません")
                        .font(.headline)
                        .foregroundColor(.primary)
                    Text(store.hasAnyAssignments ? "お疲れさまでした。" : "PDF を開いて下部の「課題」から問題番号を抽出できます。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 72)
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    if let first = undone.first {
                        HStack {
                            Text("残り \(undone.count) 問")
                                .font(.subheadline.weight(.semibold))
                                .foregroundColor(.secondary)
                            Spacer()
                            Button {
                                onOpenAssignment(first.note.id, first.item)
                            } label: {
                                Label("最初の未完了から解く", systemImage: "play.fill")
                                    .font(.subheadline.weight(.bold))
                            }
                            .svpGlassProminentButton(tint: goodNotesBlue)
                        }
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 220, maximum: 320), spacing: 14, alignment: .top)], spacing: 14) {
                        ForEach(undone, id: \.item.id) { entry in
                            undoneAssignmentCard(entry, cardWidth: nil)
                        }
                    }
                }
            }
        }
    }

    private func undoneAssignmentCard(
        _ entry: (note: NoteItem, item: AssignmentItem, doneCount: Int, totalCount: Int),
        cardWidth: CGFloat?
    ) -> some View {
        let item = entry.item
        let note = entry.note
        let badgeColor = AssignmentMatcher.kindBadgeColor(forKind: item.kindPart)
        let leaf = store.scratchpad(for: note.id, assignmentItemID: item.id)
        let hasWork = leaf.map { store.hasStrokes(for: $0.id) } ?? false
        let progress = entry.totalCount > 0 ? Double(entry.doneCount) / Double(entry.totalCount) : 0

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Text(item.kindPart.isEmpty ? "問題" : item.kindPart)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(badgeColor, in: Capsule())

                Spacer(minLength: 4)

                Button {
                    withAnimation(.easeOut(duration: 0.16)) {
                        store.toggleAssignmentDone(item.id, for: note.id)
                    }
                } label: {
                    Image(systemName: "circle")
                        .font(.body.weight(.semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Circle())
                }
                .buttonStyle(SVPTapButtonStyle())
                .accessibilityLabel("\(item.label) を完了にする")
            }

            Button {
                onOpenAssignment(note.id, item)
            } label: {
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.label)
                        .font(.subheadline.weight(.bold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    if let topic = item.topic, !topic.isEmpty {
                        Text(topic)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(2)
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                    } else {
                        Text("P\(item.pdfPageIndex + 1) · タップで解く")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, minHeight: 28, alignment: .topLeading)
                    }

                    HStack(spacing: 5) {
                        Text(note.title)
                            .font(.caption2.weight(.medium))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                        Spacer(minLength: 4)
                        if leaf != nil {
                            HStack(spacing: 2) {
                                Image(systemName: hasWork ? "pencil.line" : "note.text")
                                    .font(.system(size: 8.5, weight: .bold))
                                Text(hasWork ? "途中" : "リーフ")
                                    .font(.system(size: 8.5, weight: .bold))
                            }
                            .foregroundColor(.teal)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.teal.opacity(0.15), in: Capsule())
                        }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(effectiveIsDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                            Capsule()
                                .fill(goodNotesBlue)
                                .frame(width: max(geo.size.width * progress, entry.doneCount > 0 ? 4 : 0))
                        }
                    }
                    .frame(height: 3)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(SVPTapButtonStyle())
        }
        .padding(11)
        .frame(width: cardWidth, alignment: .leading)
        .frame(maxWidth: cardWidth == nil ? .infinity : nil, alignment: .leading)
        .background(
            effectiveIsDark ? Color.white.opacity(0.065) : Color.white,
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(effectiveIsDark ? Color.white.opacity(0.09) : Color.black.opacity(0.07), lineWidth: 0.75)
        )
    }

    // MARK: グリッド表示（GoodNotes 6 本棚）

    private var documentsGridView: some View {
        LazyVGrid(columns: gridColumns, spacing: 28) {
            ForEach(visibleFolders) { folder in
                folderGridItem(folder)
            }

            ForEach(visibleNotes) { note in
                documentGridItem(note)
            }
        }
    }

    private func folderGridItem(_ folder: NoteFolder) -> some View {
        let color = Color(hex: folder.colorHex)
        let count = store.noteCount(in: folder.id)
        return VStack(spacing: 10) {
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    currentFolderID = folder.id
                }
            } label: {
                GoodNotesFolderTile(color: color, count: count, isDark: effectiveIsDark)
                    .padding(.top, 18)
                    .padding(.horizontal, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(SVPTapButtonStyle())

            VStack(spacing: 2) {
                Menu {
                    folderMenuContent(folder)
                } label: {
                    HStack(spacing: 3) {
                        Text(folder.name)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }
                Text("\(count) 件")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .contextMenu {
            folderMenuContent(folder)
        }
    }

    private func documentGridItem(_ note: NoteItem) -> some View {
        let _ = store.thumbnailVersion
        let thumb = store.thumbnail(for: note, isDark: effectiveIsDark)
        let looseLeafCount = note.isScratchpad ? 0 : store.scratchpads(for: note.id).count
        let assignmentSummary: (done: Int, total: Int)? = {
            guard note.hasPDF, let items = note.pdfAssignmentItems, !items.isEmpty else { return nil }
            return (items.filter(\.isDone).count, items.count)
        }()

        return VStack(spacing: 10) {
            Button {
                onOpenNote(note.id)
            } label: {
                NotebookCoverView(
                    note: note,
                    thumbnail: thumb,
                    isDark: effectiveIsDark,
                    hasStrokes: store.hasStrokes(for: note.id),
                    assignmentSummary: assignmentSummary,
                    looseLeafCount: looseLeafCount
                )
                .contentShape(Rectangle())
            }
            .buttonStyle(SVPTapButtonStyle())

            VStack(spacing: 2) {
                Menu {
                    noteMenuContent(note)
                } label: {
                    HStack(spacing: 3) {
                        Text(note.title)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.primary)
                            .lineLimit(1)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(.secondary)
                    }
                }

                Text(relativeDateString(note.updatedAt))
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .contextMenu {
            noteMenuContent(note)
        }
    }

    // MARK: リスト表示

    private var documentsListView: some View {
        VStack(spacing: 0) {
            ForEach(visibleFolders) { folder in
                HStack(spacing: 14) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            currentFolderID = folder.id
                        }
                    } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "folder.fill")
                                .font(.title2)
                                .foregroundColor(Color(hex: folder.colorHex))
                                .frame(width: 40)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(folder.name)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundColor(.primary)
                                Text("\(store.noteCount(in: folder.id)) 件")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Menu {
                        folderMenuContent(folder)
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(.secondary)
                            .frame(width: 32, height: 32)
                    }
                }
                .padding(.vertical, 10)
                Divider()
            }

            ForEach(visibleNotes) { note in
                let _ = store.thumbnailVersion
                let thumb = store.thumbnail(for: note, isDark: effectiveIsDark)
                let looseLeafCount = note.isScratchpad ? 0 : store.scratchpads(for: note.id).count
                HStack(spacing: 14) {
                    Button {
                        onOpenNote(note.id)
                    } label: {
                        HStack(spacing: 14) {
                            NotebookCoverView(
                                note: note,
                                thumbnail: thumb,
                                isDark: effectiveIsDark,
                                hasStrokes: store.hasStrokes(for: note.id),
                                assignmentSummary: nil,
                                looseLeafCount: 0
                            )
                            .frame(width: 36, height: 47)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 6) {
                                    Text(note.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundColor(.primary)
                                        .lineLimit(1)
                                    if note.isPinned {
                                        Image(systemName: "star.fill")
                                            .font(.caption2)
                                            .foregroundColor(.yellow)
                                    }
                                }
                                HStack(spacing: 6) {
                                    Text(note.hasPDF ? "PDF · \(note.pdfPageCount)p" : (note.isScratchpad ? "ルーズリーフ" : note.paperStyle.title))
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    if looseLeafCount > 0 {
                                        Text("· リーフ \(looseLeafCount)")
                                            .font(.caption)
                                            .foregroundColor(.teal)
                                    }
                                    Text("· \(relativeDateString(note.updatedAt))")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                }
                            }
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    Menu {
                        noteMenuContent(note)
                    } label: {
                        Image(systemName: "ellipsis")
                            .foregroundColor(.secondary)
                            .frame(width: 32, height: 32)
                    }
                }
                .padding(.vertical, 10)
                Divider()
            }
        }
    }

    // MARK: 共通コンテキスト／▾メニュー

    @ViewBuilder
    private func folderMenuContent(_ folder: NoteFolder) -> some View {
        Button {
            currentFolderID = folder.id
        } label: {
            Label("開く", systemImage: "folder")
        }
        Button {
            renameFolderText = folder.name
            renameFolderTarget = folder
        } label: {
            Label("名前を変更", systemImage: "pencil")
        }
        Menu {
            ForEach(NoteFolder.palette, id: \.hex) { entry in
                Button {
                    store.setFolderColor(entry.hex, for: folder.id)
                } label: {
                    HStack {
                        Text(entry.name)
                        if folder.colorHex.caseInsensitiveCompare(entry.hex) == .orderedSame {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
        } label: {
            Label("色を変更", systemImage: "paintpalette")
        }
        Divider()
        Button(role: .destructive) {
            deleteFolderTarget = folder
        } label: {
            Label("削除", systemImage: "trash")
        }
    }

    @ViewBuilder
    private func noteMenuContent(_ note: NoteItem) -> some View {
        Button {
            onOpenNote(note.id)
        } label: {
            Label("開く", systemImage: "arrow.up.forward.square")
        }
        if !note.isScratchpad {
            Button {
                let leafID = store.openOrCreateScratchpad(for: note.id, paperStyle: .grid)
                onOpenNote(leafID)
            } label: {
                Label("ルーズリーフを開く", systemImage: "note.text")
            }
        } else if let rid = note.returnNoteID, store.notes.contains(where: { $0.id == rid }) {
            Button {
                onOpenNote(rid)
            } label: {
                Label("元のノートを開く", systemImage: "doc.richtext")
            }
        }
        Button {
            store.togglePin(note.id)
        } label: {
            Label(note.isPinned ? "よく使う項目から外す" : "よく使う項目に追加", systemImage: note.isPinned ? "star.slash" : "star")
        }
        if !note.hasPDF && !note.isScratchpad {
            Menu {
                ForEach(svpCoverPalette, id: \.hex) { entry in
                    Button {
                        store.setCoverColor(entry.hex, for: note.id)
                    } label: {
                        HStack {
                            Text(entry.name)
                            if (note.coverColorHex ?? "").caseInsensitiveCompare(entry.hex) == .orderedSame {
                                Image(systemName: "checkmark")
                            }
                        }
                    }
                }
            } label: {
                Label("表紙の色を変更", systemImage: "paintpalette")
            }
        }
        if !store.folders.isEmpty && !note.isScratchpad {
            Menu {
                Button {
                    store.moveNote(note.id, to: nil)
                } label: {
                    HStack {
                        Text("書類（ルート）")
                        if note.folderID == nil { Image(systemName: "checkmark") }
                    }
                }
                Divider()
                ForEach(store.folders) { folder in
                    Button {
                        store.moveNote(note.id, to: folder.id)
                    } label: {
                        HStack {
                            Text(folder.name)
                            if note.folderID == folder.id { Image(systemName: "checkmark") }
                        }
                    }
                }
            } label: {
                Label("フォルダへ移動", systemImage: "folder")
            }
        }
        Button {
            renameNoteText = note.title
            renameNoteTarget = note
        } label: {
            Label("名前を変更", systemImage: "pencil")
        }
        Divider()
        Button(role: .destructive) {
            deleteNoteTarget = note
        } label: {
            Label("削除", systemImage: "trash")
        }
    }

    // MARK: 空状態

    private var emptyDocumentsState: some View {
        VStack(spacing: 14) {
            Image(systemName: activeTab == .favorites ? "star" : (activeTab == .looseLeaf ? "note.text" : "book.closed"))
                .font(.system(size: 46, weight: .light))
                .foregroundColor(.secondary.opacity(0.7))
            Text(emptyTitleText)
                .font(.headline)
                .foregroundColor(.primary)
            Text(emptySubtitleText)
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            if activeTab == .documents && searchText.isEmpty {
                newActionMenu
                    .padding(.top, 4)
            } else if !searchText.isEmpty {
                Button("検索をクリア") {
                    searchText = ""
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 76)
    }

    private var emptyTitleText: String {
        if !searchText.isEmpty {
            return "「\(searchText)」が見つかりません"
        }
        switch activeTab {
        case .favorites: return "よく使う項目がありません"
        case .pdfs: return "PDF がありません"
        case .looseLeaf: return "ルーズリーフがありません"
        case .assignments: return "未完了の課題はありません"
        case .documents: return currentFolder != nil ? "このフォルダは空です" : "ノートがまだありません"
        }
    }

    private var emptySubtitleText: String {
        if !searchText.isEmpty {
            return "別のキーワードで試してみてください。"
        }
        switch activeTab {
        case .favorites: return "ノートの「▾」や長押しから星を付けられます。"
        case .pdfs: return "右上の「+ 新規 → PDF を読み込む…」から追加できます。"
        case .looseLeaf: return "ノートや課題の各問題からルーズリーフを作るとここにまとまります。"
        case .assignments: return ""
        case .documents: return "右上の青い「+ 新規」からノート作成や PDF 読み込みができます。"
        }
    }

    private func relativeDateString(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "今日 H:mm"
            return fmt.string(from: date)
        } else if cal.isDateInYesterday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "昨日 H:mm"
            return fmt.string(from: date)
        } else {
            let fmt = DateFormatter()
            fmt.dateFormat = cal.isDate(date, equalTo: Date(), toGranularity: .year) ? "M/d H:mm" : "yyyy/M/d"
            return fmt.string(from: date)
        }
    }
}

private struct SVPSidebarItemGlassModifier: ViewModifier {
    let isSelected: Bool
    let isDark: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if isSelected {
            content.svpGlassCapsule(
                interactive: true,
                fallback: isDark ? Color.white.opacity(0.11) : Color.black.opacity(0.07)
            )
        } else {
            content
        }
    }
}
