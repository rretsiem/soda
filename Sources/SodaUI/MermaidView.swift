import AppKit
import SodaCore
import SwiftUI
import WebKit

/// Renders a `mermaid` fenced code block via the shared offscreen `MermaidRenderer` and displays
/// the resulting Retina `NSImage` from cache so documents with many diagrams share one WebContent process.
struct MermaidBlockView: View {
    let source: String

    @Environment(\.reader) private var reader
    @Environment(\.displayScale) private var displayScale
    @State private var bucketWidth: CGFloat = 0
    @State private var renderedImage: NSImage?
    @State private var renderError: String?
    @State private var showSource = false
    @State private var isHovering = false

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    private struct RenderKey: Equatable {
        let source: String
        let theme: SodaTheme
        let scheme: SchemeKind
        let width: Int
        let scale: Int
    }

    private var accessibilityLabel: String {
        let firstLine = source
            .split(whereSeparator: \.isNewline)
            .first?
            .trimmingCharacters(in: .whitespaces) ?? ""
        return firstLine.isEmpty ? "Diagram" : "Diagram: \(firstLine)"
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                if let error = renderError {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Mermaid diagram error", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(reader.syntaxPalette.warning.color)
                        Text(error)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(palette.secondaryText.color)
                            .textSelection(.enabled)
                        ScrollView(.horizontal) {
                            Text(source)
                                .font(.system(size: 12.5 * fontScale, design: .monospaced))
                                .foregroundStyle(palette.text.color)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if showSource {
                    ScrollView(.horizontal) {
                        Text(source)
                            .font(.system(size: 13 * fontScale, design: .monospaced))
                            .lineSpacing(4 * fontScale)
                            .foregroundStyle(palette.text.color)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                } else {
                    Group {
                        if let image = renderedImage {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(maxWidth: image.size.width)
                                .frame(maxWidth: .infinity)
                        } else {
                            ProgressView()
                                .controlSize(.small)
                                .frame(maxWidth: .infinity)
                                .frame(height: 120)
                        }
                    }
                    .padding(12)
                    .task(id: RenderKey(
                        source: source,
                        theme: reader.theme,
                        scheme: reader.scheme,
                        width: Int(bucketWidth),
                        scale: Int(displayScale * 10)
                    )) {
                        guard bucketWidth > 0 else { return }
                        if let cached = MermaidRenderer.shared.cachedImage(
                            source: source,
                            theme: reader.theme,
                            scheme: reader.scheme,
                            width: bucketWidth,
                            scale: displayScale
                        ) {
                            renderedImage = cached
                            renderError = nil
                            return
                        }
                        do {
                            let image = try await MermaidRenderer.shared.render(
                                source: source,
                                theme: reader.theme,
                                scheme: reader.scheme,
                                palette: palette,
                                width: bucketWidth,
                                scale: displayScale
                            )
                            guard !Task.isCancelled else { return }
                            renderedImage = image
                            renderError = nil
                        } catch is CancellationError {
                            return
                        } catch {
                            guard !Task.isCancelled else { return }
                            renderedImage = nil
                            renderError = error.localizedDescription
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { _, newWidth in
                guard newWidth > 0 else { return }
                let bucket = max(160, ((newWidth - 24) / 40).rounded(.down) * 40)
                if bucket != bucketWidth {
                    bucketWidth = bucket
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.codeBackground.color)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.border.color, lineWidth: 1)
                    )
            )

            HStack(spacing: 6) {
                Text("mermaid")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.secondaryText.color)

                if isHovering || showSource {
                    Button {
                        showSource.toggle()
                    } label: {
                        Image(systemName: showSource ? "eye" : "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.secondaryText.color)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help(showSource ? "Show diagram" : "View Mermaid source")
                }

                HoverCopyButton(isVisible: isHovering || showSource, helpText: "Copy Mermaid source") {
                    source
                }
            }
            .padding(8)
        }
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .onChange(of: source) { _, _ in
            renderError = nil
        }
        .onChange(of: reader.scheme) { _, _ in
            renderError = nil
        }
        .onChange(of: reader.theme) { _, _ in
            renderError = nil
        }
    }
}

private enum MermaidRenderError: LocalizedError {
    case missingScript
    case timedOut
    case script(String)

    var errorDescription: String? {
        switch self {
        case .missingScript:
            "Bundled mermaid.min.js not found in app resources."
        case .timedOut:
            "Mermaid diagram rendering timed out."
        case .script(let message):
            message
        }
    }
}

/// Shared offscreen `WKWebView` worker that serializes Mermaid renders and caches Retina snapshots.
@MainActor
final class MermaidRenderer: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    static let shared = MermaidRenderer()

    private struct Request {
        let id: UInt64
        let source: String
        let theme: SodaTheme
        let scheme: SchemeKind
        let palette: ThemePalette
        let width: CGFloat
        let scale: CGFloat
        let key: NSString
        let scriptURL: URL
        let continuation: CheckedContinuation<NSImage, Error>
    }

    private let cache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 48
        return cache
    }()

    // Hosting the offscreen WKWebView in an unshown NSWindow gives WebKit a Retina backing scale factor.
    private var hostWindow: NSWindow?
    private var webView: WKWebView?
    private var nextRequestID: UInt64 = 0
    private var queue: [Request] = []
    private var active: Request?
    private var timeoutTask: Task<Void, Never>?

    private override init() {
        super.init()
    }

    func cachedImage(
        source: String,
        theme: SodaTheme,
        scheme: SchemeKind,
        width: CGFloat,
        scale: CGFloat
    ) -> NSImage? {
        cache.object(forKey: cacheKey(theme: theme, scheme: scheme, width: width, scale: scale, source: source))
    }

    func render(
        source: String,
        theme: SodaTheme,
        scheme: SchemeKind,
        palette: ThemePalette,
        width: CGFloat,
        scale: CGFloat
    ) async throws -> NSImage {
        let key = cacheKey(theme: theme, scheme: scheme, width: width, scale: scale, source: source)
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let scriptURL = locateMermaidScript() else {
            throw MermaidRenderError.missingScript
        }

        nextRequestID &+= 1
        let requestID = nextRequestID

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if Task.isCancelled {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                let request = Request(
                    id: requestID,
                    source: source,
                    theme: theme,
                    scheme: scheme,
                    palette: palette,
                    width: width,
                    scale: scale,
                    key: key,
                    scriptURL: scriptURL,
                    continuation: continuation
                )
                queue.append(request)
                drainQueueIfIdle()
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.cancelQueued(id: requestID)
            }
        }
    }

    private func cancelQueued(id: UInt64) {
        guard let index = queue.firstIndex(where: { $0.id == id }) else { return }
        let removed = queue.remove(at: index)
        removed.continuation.resume(throwing: CancellationError())
    }

    private func drainQueueIfIdle() {
        guard active == nil, !queue.isEmpty else { return }
        let request = queue.removeFirst()

        if let cached = cache.object(forKey: request.key) {
            request.continuation.resume(returning: cached)
            drainQueueIfIdle()
            return
        }

        active = request
        let view = ensureWebView(width: request.width)
        resize(view, to: CGSize(width: request.width, height: 100))

        let html = buildHTML(for: request)
        timeoutTask?.cancel()
        timeoutTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: .seconds(10))
            } catch {
                return
            }
            self?.finishActive(id: request.id, result: .failure(MermaidRenderError.timedOut))
        }
        view.loadHTMLString(html, baseURL: request.scriptURL.deletingLastPathComponent())
    }

    private func finishActive(id: UInt64, result: Result<NSImage, Error>) {
        guard let current = active, current.id == id else { return }
        active = nil
        timeoutTask?.cancel()
        timeoutTask = nil
        switch result {
        case .success(let image):
            cache.setObject(image, forKey: current.key)
            current.continuation.resume(returning: image)
        case .failure(let error):
            current.continuation.resume(throwing: error)
        }
        drainQueueIfIdle()
    }

    private func ensureWebView(width: CGFloat) -> WKWebView {
        if let webView {
            return webView
        }
        let contentController = WKUserContentController()
        contentController.add(self, name: "mermaid")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController

        let initialRect = CGRect(origin: .zero, size: CGSize(width: width, height: 100))
        let view = WKWebView(frame: initialRect, configuration: config)
        view.setValue(false, forKey: "drawsBackground")
        view.navigationDelegate = self

        let window = NSWindow(
            contentRect: initialRect,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.isOpaque = false
        window.backgroundColor = .clear
        window.isReleasedWhenClosed = false
        window.contentView = view

        self.hostWindow = window
        self.webView = view
        return view
    }

    private func resize(_ view: WKWebView, to size: CGSize) {
        hostWindow?.setContentSize(size)
        view.setFrameSize(size)
        view.layoutSubtreeIfNeeded()
    }

    func userContentController(
        _ userContentController: WKUserContentController,
        didReceive message: WKScriptMessage
    ) {
        guard let body = message.body as? [String: Any],
              let idNumber = body["id"] as? NSNumber else { return }
        let requestID = idNumber.uint64Value
        guard let current = active, current.id == requestID else { return }

        if let error = body["error"] as? String {
            finishActive(id: requestID, result: .failure(MermaidRenderError.script(error)))
            return
        }

        let rawHeight = body["height"] as? CGFloat ?? (body["height"] as? Double).map { CGFloat($0) }
        guard let rawHeight else { return }
        let size = CGSize(width: current.width, height: max(1, ceil(rawHeight)))

        guard let view = webView else { return }
        resize(view, to: size)

        let config = WKSnapshotConfiguration()
        config.rect = CGRect(origin: .zero, size: size)
        config.snapshotWidth = NSNumber(value: Double(size.width))
        config.afterScreenUpdates = true

        Task { @MainActor [weak self] in
            do {
                let image = try await view.takeSnapshot(configuration: config)
                image.size = size
                self?.finishActive(id: requestID, result: .success(image))
            } catch {
                self?.finishActive(id: requestID, result: .failure(error))
            }
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        guard let current = active else { return }
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) else { return }
        finishActive(id: current.id, result: .failure(error))
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        guard let current = active else { return }
        let nsError = error as NSError
        guard !(nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled) else { return }
        finishActive(id: current.id, result: .failure(error))
    }

    private func buildHTML(for request: Request) -> String {
        let escapedSource = encodeJSONForScript(request.source, fallback: "\"\"")
        let escapedThemeVariables = encodeJSONForScript(
            MermaidTheme.variables(palette: request.palette, scheme: request.scheme),
            fallback: "{}"
        )

        return """
        <!doctype html>
        <html>
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <style>
          html, body {
            margin: 0;
            padding: 0;
            background: transparent;
            overflow-x: auto;
            overflow-y: hidden;
            font-family: -apple-system, BlinkMacSystemFont, sans-serif;
          }
          #container {
            display: flex;
            justify-content: center;
            padding: 8px 4px;
          }
          #container svg {
            max-width: 100%;
            height: auto;
          }
        </style>
        <script src="\(request.scriptURL.lastPathComponent)"></script>
        </head>
        <body>
        <div id="container"></div>
        <script>
          (async () => {
            const requestId = \(request.id);
            try {
              const themeVariables = \(escapedThemeVariables);
              // Mermaid's base theme checks darkMode truthiness; coerce the JSON string to boolean.
              themeVariables.darkMode = themeVariables.darkMode === "true";
              mermaid.initialize({
                startOnLoad: false,
                theme: "base",
                themeVariables,
                securityLevel: "strict",
                fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
              });
              const definition = \(escapedSource);
              const { svg } = await mermaid.render("soda-mermaid-svg-" + requestId, definition);
              const container = document.getElementById("container");
              container.innerHTML = svg;
              // Use setTimeout instead of requestAnimationFrame because offscreen WebViews may throttle rAF.
              setTimeout(() => {
                const rect = container.getBoundingClientRect();
                window.webkit.messageHandlers.mermaid.postMessage({ id: requestId, height: Math.ceil(rect.height) });
              }, 0);
            } catch (err) {
              window.webkit.messageHandlers.mermaid.postMessage({ id: requestId, error: String(err && err.message ? err.message : err) });
            }
          })();
        </script>
        </body>
        </html>
        """
    }

    private func cacheKey(
        theme: SodaTheme,
        scheme: SchemeKind,
        width: CGFloat,
        scale: CGFloat,
        source: String
    ) -> NSString {
        "\(theme.rawValue):\(scheme.rawValue):\(Int(width)):\(Int(scale * 10)):\(StableHash.fnv1a64Hex(source))" as NSString
    }

    private func encodeJSONForScript<T: Encodable>(_ value: T, fallback: String) -> String {
        (try? JSONEncoder().encode(value))
            .flatMap { String(data: $0, encoding: .utf8) }
            .map {
                $0.replacingOccurrences(of: "</", with: "<\\/")
                    .replacingOccurrences(of: "<!--", with: "<\\!--")
            } ?? fallback
    }

    private func locateMermaidScript() -> URL? {
        // Check Bundle.main paths first without touching Bundle.module (which fatalErrors if missing in a custom .app).
        if let nested = Bundle.main.resourceURL?.appendingPathComponent("Soda_SodaUI.bundle/Contents/Resources/mermaid.min.js"),
           FileManager.default.fileExists(atPath: nested.path) {
            return nested
        }
        if let direct = Bundle.main.resourceURL?.appendingPathComponent("mermaid.min.js"),
           FileManager.default.fileExists(atPath: direct.path) {
            return direct
        }
        if let moduleURL = Bundle.module.resourceURL?.appendingPathComponent("mermaid.min.js"),
           FileManager.default.fileExists(atPath: moduleURL.path) {
            return moduleURL
        }
        return nil
    }
}
