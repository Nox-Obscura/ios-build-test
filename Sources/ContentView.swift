import SwiftUI
import UniformTypeIdentifiers
import OSLog

@main struct NativeLabApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

struct TextFile: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text: String
    init(_ text: String) { self.text = text }
    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents,
              let string = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        text = string
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

struct ContentView: View {
    @AppStorage("acceptanceNote") private var note = ""
    @FocusState private var focused: Bool
    @State private var sheet = false
    @State private var alert = false
    @State private var importing = false
    @State private var exporting = false
    @State private var status = ""
    @State private var busy = false
    @State private var endpoint = "wss://ws.postman-echo.com/raw"

    var body: some View {
        NavigationStack {
            List {
                Section("本机记录") {
                    TextField("输入续签后核对的文字", text: $note).focused($focused)
                    if #available(iOS 26.0, *) {
                        Button("打开 Sheet", systemImage: "rectangle.portrait") { sheet = true }.buttonStyle(.glass)
                    } else {
                        Button("打开 Sheet") { sheet = true }
                    }
                    Button("显示弹窗") { alert = true }
                }
                Section("网络") {
                    Button("测试 HTTPS") { Task { await test(false) } }.disabled(busy)
                    TextField("WebSocket 地址", text: $endpoint)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    Button("测试 WebSocket 回声") { Task { await test(true) } }.disabled(busy)
                    if busy { ProgressView() }
                    if !status.isEmpty { Text(status) }
                }
                Section("构建") { LabeledContent("构建编号", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?") }
                Section("文件") {
                    Button("读取 UTF-8 文本") { importing = true }
                    Button("导出本机记录") { exporting = true }
                }
                Section("滚动测试") { ForEach(1...25, id: \.self) { Text("项目 \($0)") } }
            }
            .navigationTitle("原生测试")
            .toolbar { ToolbarItemGroup(placement: .keyboard) { Spacer(); Button("完成") { UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) } } }
            .sheet(isPresented: $sheet) { NavigationStack { Button("关闭") { sheet = false }.navigationTitle("原生 Sheet") }.presentationDetents([.medium, .large]) }
            .alert("原生弹窗", isPresented: $alert) { Button("好") {} }
            .fileImporter(isPresented: $importing, allowedContentTypes: [.plainText]) { result in
                do {
                    let url = try result.get()
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    let handle = try FileHandle(forReadingFrom: url)
                    defer { try? handle.close() }
                    let data = try handle.read(upToCount: 65537) ?? Data()
                    guard data.count <= 65536, let value = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
                    note = value
                    status = "已导入"
                } catch { status = error.localizedDescription }
            }
            .fileExporter(isPresented: $exporting, document: TextFile(note), contentType: .plainText, defaultFilename: "native-test") {
                switch $0 { case .success: status = "已导出"; case .failure(let error): status = error.localizedDescription }
            }
        }
    }

    @MainActor private func test(_ ws: Bool) async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        do {
            if ws {
                guard let url = URL(string: endpoint), url.scheme == "wss", url.host != nil else { throw URLError(.badURL) }
                let socket = URLSession.shared.webSocketTask(with: url)
                socket.resume()
                defer { socket.cancel(with: .normalClosure, reason: nil) }
                let deadline = Task {
                    try await Task.sleep(nanoseconds: 12_000_000_000)
                    socket.cancel(with: .goingAway, reason: nil)
                }
                defer { deadline.cancel() }
                let probe = UUID().uuidString
                try await socket.send(.string(probe))
                guard case .string(let reply) = try await socket.receive(), reply == probe else { throw URLError(.badServerResponse) }
                status = "WebSocket 回声一致"
            } else {
                let (_, response) = try await URLSession.shared.data(from: URL(string: "https://example.com/")!)
                guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
                status = "HTTP \(http.statusCode)"
            }
        } catch { status = error.localizedDescription }
        Logger(subsystem: "org.noxobscura.NativeLab", category: "network").info("Probe finished: \(status, privacy: .public)")
    }
}
