import SwiftUI
import WebKit
import UniformTypeIdentifiers

@main
struct TunUnityFSApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ContentView: View {
    @State private var exportURL: URL?
    @State private var showExporter = false

    var body: some View {
        WebAppView { fileName, data in
            let safeName = URL(fileURLWithPath: fileName).lastPathComponent
            let url = FileManager.default.temporaryDirectory
                .appendingPathComponent(safeName.isEmpty ? "assetindexer" : safeName)
            do {
                try data.write(to: url, options: .atomic)
                exportURL = url
                showExporter = true
            } catch {
                print("Save error: \(error.localizedDescription)")
            }
        }
        .ignoresSafeArea(edges: .bottom)
        .fileExporter(
            isPresented: $showExporter,
            document: exportURL.map(ExportedFile.init(url:)),
            contentType: .data,
            defaultFilename: exportURL?.lastPathComponent ?? "assetindexer"
        ) { result in
            if case .failure(let error) = result {
                print("Export error: \(error.localizedDescription)")
            }
        }
    }
}

struct ExportedFile: FileDocument {
    static var readableContentTypes: [UTType] { [.data] }
    let url: URL

    init(url: URL) { self.url = url }

    init(configuration: ReadConfiguration) throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("imported-file")
        try configuration.file.regularFileContents?.write(to: url)
        self.url = url
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(url: url, options: .immediate)
    }
}

struct WebAppView: UIViewRepresentable {
    let onSave: (String, Data) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onSave: onSave)
    }

    func makeUIView(context: Context) -> WKWebView {
        let content = WKUserContentController()
        content.add(context.coordinator, name: "saveFile")

        let config = WKWebViewConfiguration()
        config.userContentController = content
        config.preferences.javaScriptCanOpenWindowsAutomatically = false

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 9/255, green: 13/255, blue: 22/255, alpha: 1)
        webView.scrollView.backgroundColor = webView.backgroundColor
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.allowsBackForwardNavigationGestures = false

        if let htmlURL = Bundle.main.url(forResource: "index", withExtension: "html") {
            webView.loadFileURL(htmlURL, allowingReadAccessTo: htmlURL.deletingLastPathComponent())
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKScriptMessageHandler {
        private let onSave: (String, Data) -> Void

        init(onSave: @escaping (String, Data) -> Void) {
            self.onSave = onSave
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard message.name == "saveFile",
                  let body = message.body as? [String: Any],
                  let name = body["name"] as? String,
                  let base64 = body["b64"] as? String,
                  let data = Data(base64Encoded: base64) else {
                return
            }
            DispatchQueue.main.async {
                self.onSave(name, data)
            }
        }
    }
}
