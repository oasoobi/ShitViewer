import SwiftUI
import UIKit
import UniformTypeIdentifiers

// MARK: - ライブラリ並び順・フィルタ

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

enum LibraryFilter: String, CaseIterable, Identifiable {
    case all
    case pdf
    case note
    case pinned
    case looseLeaf

    var id: String { rawValue }

    var label: String {
        switch self {
        case .all: return "すべて"
        case .pdf: return "PDF"
        case .note: return "ノート"
        case .pinned: return "ピン留め"
        case .looseLeaf: return "ルーズリーフ"
        }
    }

    var symbolName: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .pdf: return "doc.richtext"
        case .note: return "doc.text"
        case .pinned: return "star.fill"
        case .looseLeaf: return "note.text"
        }
    }
}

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
            r = 0.23; g = 0.51; b = 0.96
        }
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - GoodNotes 風ホームライブラリ画面

struct LibraryView: View {
    @ObservedObject var store: NoteStore
    let effectiveIsDark: Bool
    let onOpenNote: (UUID) -> Void
    let onOpenWebOnly: () -> Void
    let onOpenSettings: () -> Void

    @State private var currentFolderID: UUID? = nil
    @State private var searchText: String = ""
    @State private var sortOrder: LibrarySortOrder = .updated
    @State private var filter: LibraryFilter = .all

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

    private var currentFolder: NoteFolder? {
        guard let fid = currentFolderID else { return nil }
        return store.folders.first(where: { $0.id == fid })
    }

    private var hasAnyLooseLeaf: Bool {
        store.notes.contains(where: { $0.isScratchpad })
    }

    private var availableFilters: [LibraryFilter] {
        if hasAnyLooseLeaf {
            return LibraryFilter.allCases
        }
        return LibraryFilter.allCases.filter { $0 != .looseLeaf }
    }

    private var visibleFolders: [NoteFolder] {
        guard currentFolderID == nil, filter == .all else { return [] }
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
            if filter == .looseLeaf {
                guard note.isScratchpad else { return false }
            } else {
                // ルート・通常フィルタではルーズリーフは親ノートにネスト（検索時はヒットさせる）
                if note.isScratchpad && q.isEmpty {
                    return false
                }
            }

            if let fid = currentFolderID, q.isEmpty {
                guard note.folderID == fid else { return false }
            } else if currentFolderID == nil && filter == .all && q.isEmpty {
                // ルートの「すべて」ではフォルダ未分類のみを直下表示
                guard note.folderID == nil || !store.folders.contains(where: { $0.id == note.folderID }) else {
                    return false
                }
            }

            switch filter {
            case .all:
                break
            case .pdf:
                if !note.hasPDF { return false }
            case .note:
                if note.hasPDF || note.isScratchpad { return false }
            case .pinned:
                if !note.isPinned { return false }
            case .looseLeaf:
                if !note.isScratchpad { return false }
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
        [GridItem(.adaptive(minimum: 158, maximum: 214), spacing: 18, alignment: .top)]
    }

    private var folderColumns: [GridItem] {
        [GridItem(.adaptive(minimum: 168, maximum: 240), spacing: 14, alignment: .top)]
    }

    private var headerCountText: String {
        let count = visibleNotes.count
        let folderCount = visibleFolders.count
        if folderCount > 0 {
            return "\(folderCount) フォルダ · \(count) 件"
        }
        return "\(count) 件"
    }

    var body: some View {
        ZStack(alignment: .top) {
            (effectiveIsDark ? darkBg : Color(uiColor: .systemGroupedBackground))
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    filterRow

                    if !visibleFolders.isEmpty {
                        folderSection
                    }

                    documentsSection
                }
                .padding(.horizontal, 20)
                .padding(.top, 82)
                .padding(.bottom, 48)
            }

            topBar
        }
        .onChange(of: store.folders) { folders in
            if let fid = currentFolderID, !folders.contains(where: { $0.id == fid }) {
                currentFolderID = nil
            }
        }
        .onChange(of: hasAnyLooseLeaf) { exists in
            if !exists && filter == .looseLeaf {
                filter = .all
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
            Button("キャンセル", role: .cancel) {
                newFolderName = ""
            }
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
            Text(deleteFolderTarget.map { "「\($0.name)」を削除します。中のノートや PDF はルートへ戻ります。" } ?? "")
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

    // MARK: 上部フロートバー

    private var topBar: some View {
        HStack(spacing: 10) {
            // 左: タイトル or フォルダ戻る
            SVPGlassContainer(spacing: 10) {
                HStack(spacing: 8) {
                    if let folder = currentFolder {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                currentFolderID = nil
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.subheadline.weight(.semibold))
                                Text("ライブラリ")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .padding(.horizontal, 12)
                            .frame(height: 40)
                            .foregroundColor(.primary)
                            .contentShape(Capsule())
                        }
                        .buttonStyle(SVPTapButtonStyle())
                        .svpGlassCapsule(interactive: true)

                        HStack(spacing: 6) {
                            Image(systemName: "folder.fill")
                                .foregroundColor(Color(hex: folder.colorHex))
                                .font(.headline)
                            Text(folder.name)
                                .font(.title3.weight(.bold))
                                .lineLimit(1)
                        }
                    } else {
                        HStack(spacing: 8) {
                            Image(systemName: "books.vertical.fill")
                                .font(.title3.weight(.semibold))
                                .foregroundColor(.accentColor)
                            Text("ライブラリ")
                                .font(.title2.weight(.bold))
                        }
                    }

                    Text(headerCountText)
                        .font(.caption.weight(.medium))
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 8)

            // 検索カプセル
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                TextField("検索", text: $searchText)
                    .font(.subheadline)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled(true)
                    .frame(minWidth: 90, maxWidth: 200)
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(SVPTapButtonStyle())
                }
            }
            .padding(.horizontal, 12)
            .frame(height: 40)
            .svpGlassCapsule(interactive: false)

            // 右アクション群
            SVPGlassContainer(spacing: 8) {
                HStack(spacing: 4) {
                    // 並び替え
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
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .foregroundColor(.primary)
                            .contentShape(Circle())
                    }
                    .accessibilityLabel("並び替え")

                    // 教材だけ開く
                    Button {
                        onOpenWebOnly()
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: "safari")
                                .font(.subheadline.weight(.semibold))
                            Text("教材")
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        .padding(.horizontal, 10)
                        .frame(height: 36)
                        .foregroundColor(.primary)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("教材だけ開く")

                    // 設定
                    Button {
                        onOpenSettings()
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 36, height: 36)
                            .foregroundColor(.primary)
                            .contentShape(Circle())
                    }
                    .buttonStyle(SVPTapButtonStyle())
                    .accessibilityLabel("設定")
                }
                .padding(.horizontal, 6)
                .frame(height: 40)
                .svpGlassCapsule(interactive: true)
            }
        }
        .padding(.horizontal, 20)
        .frame(height: 64)
        .background {
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        (effectiveIsDark ? Color(red: 0.08, green: 0.085, blue: 0.095) : Color.white)
                            .opacity(effectiveIsDark ? 0.56 : 0.62)
                    )
                Rectangle()
                    .fill(effectiveIsDark ? Color.white.opacity(0.10) : Color.black.opacity(0.08))
                    .frame(height: 0.5)
            }
            .ignoresSafeArea(.container, edges: .top)
            .allowsHitTesting(false)
        }
    }

    // MARK: フィルタチップ

    private var filterRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableFilters) { item in
                    let isSelected = (filter == item)
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            filter = item
                        }
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: item.symbolName)
                                .font(.caption.weight(.semibold))
                            Text(item.label)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 13)
                        .frame(height: 34)
                        .background(
                            isSelected
                                ? Color.accentColor
                                : (effectiveIsDark ? Color.white.opacity(0.08) : Color(uiColor: .secondarySystemGroupedBackground)),
                            in: Capsule()
                        )
                        .foregroundColor(isSelected ? .white : .primary)
                        .overlay(
                            Capsule()
                                .strokeBorder(
                                    isSelected
                                        ? Color.clear
                                        : (effectiveIsDark ? Color.white.opacity(0.10) : Color.black.opacity(0.06)),
                                    lineWidth: 0.5
                                )
                        )
                    }
                    .buttonStyle(SVPTapButtonStyle())
                }
            }
        }
    }

    // MARK: フォルダセクション

    private var folderSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("フォルダ")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
                Spacer()
                Button {
                    newFolderName = ""
                    newFolderColorHex = NoteFolder.palette[store.folders.count % NoteFolder.palette.count].hex
                    showNewFolderAlert = true
                } label: {
                    Label("追加", systemImage: "folder.badge.plus")
                        .font(.footnote.weight(.semibold))
                }
                .buttonStyle(SVPTapButtonStyle())
            }

            LazyVGrid(columns: folderColumns, spacing: 12) {
                ForEach(visibleFolders) { folder in
                    folderCard(folder)
                }
            }
        }
    }

    private func folderCard(_ folder: NoteFolder) -> some View {
        let tint = Color(hex: folder.colorHex)
        let count = store.noteCount(in: folder.id)
        return Button {
            withAnimation(.easeInOut(duration: 0.2)) {
                currentFolderID = folder.id
            }
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(tint.opacity(effectiveIsDark ? 0.22 : 0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: "folder.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundColor(tint)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(folder.name)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text("\(count) 件")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(
                effectiveIsDark ? Color.white.opacity(0.06) : Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(effectiveIsDark ? Color.white.opacity(0.09) : Color.black.opacity(0.05), lineWidth: 0.5)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(SVPTapButtonStyle())
        .contextMenu {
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
    }

    // MARK: ドキュメントグリッド

    private var documentsSection: some View {
        let showNewTile = searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && filter != .looseLeaf
        return VStack(alignment: .leading, spacing: 12) {
            if !visibleFolders.isEmpty {
                Text("ノート・PDF")
                    .font(.footnote.weight(.semibold))
                    .foregroundColor(.secondary)
            }

            if visibleNotes.isEmpty && !showNewTile {
                emptySearchState
            } else {
                LazyVGrid(columns: gridColumns, spacing: 20) {
                    if showNewTile {
                        newItemTile
                    }

                    ForEach(visibleNotes) { note in
                        documentCard(note)
                    }
                }

                if visibleNotes.isEmpty && showNewTile {
                    emptyHintBanner
                }
            }
        }
    }

    private var newItemTile: some View {
        Menu {
            Section("新しいノート") {
                Button {
                    let id = store.addNote(paperStyle: .grid, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("新規ノート（方眼）", systemImage: "square.grid.3x3")
                }
                Button {
                    let id = store.addNote(paperStyle: .dots, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("新規ノート（ドット）", systemImage: "circle.grid.3x3")
                }
                Button {
                    let id = store.addNote(paperStyle: .plain, folderID: currentFolderID)
                    onOpenNote(id)
                } label: {
                    Label("新規ノート（無地）", systemImage: "doc")
                }
            }
            Divider()
            Button {
                showPDFImporter = true
            } label: {
                Label("PDF を読み込む…", systemImage: "doc.badge.plus")
            }
            if currentFolderID == nil {
                Button {
                    newFolderName = ""
                    newFolderColorHex = NoteFolder.palette[store.folders.count % NoteFolder.palette.count].hex
                    showNewFolderAlert = true
                } label: {
                    Label("新規フォルダ", systemImage: "folder.badge.plus")
                }
            }
        } label: {
            VStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(effectiveIsDark ? Color.white.opacity(0.035) : Color.white.opacity(0.55))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    Color.accentColor.opacity(effectiveIsDark ? 0.52 : 0.45),
                                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                                )
                        )
                        .aspectRatio(0.75, contentMode: .fit)

                    VStack(spacing: 10) {
                        ZStack {
                            Circle()
                                .fill(Color.accentColor.opacity(effectiveIsDark ? 0.22 : 0.12))
                                .frame(width: 52, height: 52)
                            Image(systemName: "plus")
                                .font(.title2.weight(.semibold))
                                .foregroundColor(.accentColor)
                        }
                        Text("新規")
                            .font(.subheadline.weight(.semibold))
                            .foregroundColor(.accentColor)
                        Text("ノート / PDF / フォルダ")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                    }
                }

                VStack(spacing: 2) {
                    Text("作成・読み込み")
                        .font(.subheadline.weight(.medium))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    Text("タップして選択")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SVPTapButtonStyle())
    }

    private func documentCard(_ note: NoteItem) -> some View {
        // サムネイル更新バージョンを購読
        let _ = store.thumbnailVersion
        let thumb = store.thumbnail(for: note, isDark: effectiveIsDark)
        let linkedLooseLeaf = note.isScratchpad ? nil : store.scratchpad(for: note.id)
        let assignmentSummary: (done: Int, total: Int)? = {
            guard note.hasPDF, let items = note.pdfAssignmentItems, !items.isEmpty else { return nil }
            let done = items.filter { $0.isDone }.count
            return (done, items.count)
        }()
        let showFolderChip = (currentFolderID == nil && !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            || (filter != .all && note.folderID != nil)
        let folderName = showFolderChip ? store.folderName(for: note.folderID) : nil

        return Button {
            onOpenNote(note.id)
        } label: {
            VStack(alignment: .center, spacing: 8) {
                ZStack {
                    Image(uiImage: thumb)
                        .resizable()
                        .scaledToFill()
                        .frame(maxWidth: .infinity)
                        .aspectRatio(0.75, contentMode: .fit)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .strokeBorder(
                                    effectiveIsDark ? Color.white.opacity(0.14) : Color.black.opacity(0.08),
                                    lineWidth: 0.75
                                )
                        )
                        .shadow(
                            color: Color.black.opacity(effectiveIsDark ? 0.38 : 0.10),
                            radius: effectiveIsDark ? 10 : 6,
                            x: 0,
                            y: 4
                        )

                    // オーバーレイバッジ群
                    VStack {
                        HStack(alignment: .top) {
                            // 左上: PDF / ルーズリーフ / 罫線
                            Group {
                                if note.hasPDF {
                                    Text("PDF · \(note.pdfPageCount)p")
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.red.opacity(0.86), in: Capsule())
                                } else if note.isScratchpad {
                                    Text("ルーズリーフ")
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.teal.opacity(0.88), in: Capsule())
                                } else {
                                    Text(note.paperStyle.title)
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(Color.black.opacity(0.54), in: Capsule())
                                }
                            }
                            .font(.caption2.weight(.bold))

                            Spacer(minLength: 4)

                            if note.isPinned {
                                Image(systemName: "star.fill")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.yellow)
                                    .padding(5)
                                    .background(Color.black.opacity(0.56), in: Circle())
                            }
                        }
                        .padding(8)

                        Spacer()

                        HStack(alignment: .bottom) {
                            if let summary = assignmentSummary {
                                Text("課題 \(summary.done)/\(summary.total)")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 3)
                                    .background(
                                        (summary.done == summary.total ? Color.green : Color.accentColor).opacity(0.90),
                                        in: Capsule()
                                    )
                            }

                            Spacer(minLength: 4)

                            if linkedLooseLeaf != nil {
                                Image(systemName: "note.text")
                                    .font(.caption2.weight(.bold))
                                    .foregroundColor(.white)
                                    .padding(5)
                                    .background(Color.teal.opacity(0.88), in: Circle())
                                    .accessibilityLabel("ルーズリーフあり")
                            }
                        }
                        .padding(8)
                    }
                }

                VStack(spacing: 2) {
                    Text(note.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)

                    HStack(spacing: 4) {
                        if let folderName = folderName {
                            Text(folderName)
                                .font(.caption2.weight(.medium))
                                .foregroundColor(.accentColor)
                                .lineLimit(1)
                            Text("·")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Text(relativeDateString(note.updatedAt))
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(SVPTapButtonStyle())
        .contextMenu {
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
                    Label(linkedLooseLeaf != nil ? "ルーズリーフを開く" : "ルーズリーフを作成", systemImage: "note.text")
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
                Label(note.isPinned ? "ピン留めを外す" : "ピン留め", systemImage: note.isPinned ? "star.slash" : "star")
            }
            if !store.folders.isEmpty && !note.isScratchpad {
                Menu {
                    Button {
                        store.moveNote(note.id, to: nil)
                    } label: {
                        HStack {
                            Text("ルート（なし）")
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
    }

    private var emptySearchState: some View {
        VStack(spacing: 12) {
            Image(systemName: filter == .pinned ? "star" : "magnifyingglass")
                .font(.system(size: 38, weight: .light))
                .foregroundColor(.secondary)
            Text(searchText.isEmpty ? "該当する項目がありません" : "「\(searchText)」に一致するノートがありません")
                .font(.subheadline.weight(.medium))
                .foregroundColor(.secondary)
            if !searchText.isEmpty || filter != .all {
                Button("条件をクリア") {
                    searchText = ""
                    filter = .all
                }
                .font(.subheadline.weight(.semibold))
                .buttonStyle(SVPTapButtonStyle())
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 64)
    }

    private var emptyHintBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "sparkles")
                .foregroundColor(.accentColor)
            Text("左上の「新規」からノート作成や PDF 読み込みができます。PDF の中から「ルーズリーフ」もそのまま開けます。")
                .font(.footnote)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            effectiveIsDark ? Color.white.opacity(0.05) : Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
        )
    }

    private func relativeDateString(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "今日 HH:mm"
            return fmt.string(from: date)
        } else if cal.isDateInYesterday(date) {
            let fmt = DateFormatter()
            fmt.dateFormat = "昨日 HH:mm"
            return fmt.string(from: date)
        } else {
            let fmt = DateFormatter()
            fmt.dateFormat = cal.isDate(date, equalTo: Date(), toGranularity: .year) ? "M/d HH:mm" : "yyyy/M/d"
            return fmt.string(from: date)
        }
    }
}
