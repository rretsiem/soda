import AppKit
import SwiftUI
import WebKit

/// On-demand Mermaid diagram renderer using macOS's built-in WebKit and bundled offline mermaid.min.js.
/// Only instantiated for `mermaid` fenced code blocks so plain Markdown stays 100% pure SwiftUI.
struct MermaidBlockView: View {
    let source: String
    let palette: ThemePalette
    let colorScheme: ColorScheme
    let fontScale: Double

    @State private var renderedHeight: CGFloat = 180
    @State private var renderError: String?
    @State private var showSource = false
    @State private var isHovering = false
    @State private var copied = false

    var body: some View {
        ZStack(alignment: .topTrailing) {
            VStack(alignment: .leading, spacing: 0) {
                if let error = renderError {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Mermaid diagram error", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.orange)
                        Text(error)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(palette.secondaryText)
                            .textSelection(.enabled)
                        ScrollView(.horizontal) {
                            Text(source)
                                .font(.system(size: 12.5 * fontScale, design: .monospaced))
                                .foregroundStyle(palette.text)
                        }
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else if showSource {
                    ScrollView(.horizontal) {
                        Text(source)
                            .font(.system(size: 13 * fontScale, design: .monospaced))
                            .lineSpacing(4 * fontScale)
                            .foregroundStyle(palette.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                    }
                } else {
                    MermaidWebView(
                        source: source,
                        isDark: colorScheme == .dark,
                        renderedHeight: $renderedHeight,
                        renderError: $renderError
                    )
                    .frame(height: max(80, renderedHeight))
                    .padding(12)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.codeBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.border, lineWidth: 1)
                    )
            )

            HStack(spacing: 6) {
                Text("mermaid")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(palette.secondaryText)

                if isHovering || copied || showSource {
                    Button {
                        showSource.toggle()
                    } label: {
                        Image(systemName: showSource ? "eye" : "chevron.left.forwardslash.chevron.right")
                            .font(.system(size: 11))
                            .foregroundStyle(palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help(showSource ? "Show diagram" : "View Mermaid source")

                    Button {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(source, forType: .string)
                        copied = true
                        Task { @MainActor in
                            try? await Task.sleep(for: .seconds(1.2))
                            copied = false
                        }
                    } label: {
                        Image(systemName: copied ? "checkmark" : "doc.on.doc")
                            .font(.system(size: 11))
                            .foregroundStyle(copied ? palette.accent : palette.secondaryText)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 5))
                    }
                    .buttonStyle(.plain)
                    .help("Copy Mermaid source")
                }
            }
            .padding(8)
        }
        .onHover { isHovering = $0 }
        .onChange(of: source) { _, _ in
            renderError = nil
        }
        .onChange(of: colorScheme) { _, _ in
            renderError = nil
        }
    }
}

private struct MermaidWebView: NSViewRepresentable {
    let source: String
    let isDark: Bool
    @Binding var renderedHeight: CGFloat
    @Binding var renderError: String?

    func makeCoordinator() -> Coordinator {
        Coordinator(renderedHeight: $renderedHeight, renderError: $renderError)
    }

    func makeNSView(context: Context) -> WKWebView {
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "mermaid")

        let config = WKWebViewConfiguration()
        config.userContentController = contentController

        let webView = TransparentScrollPassWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        webView.navigationDelegate = context.coordinator

        context.coordinator.loadDiagram(in: webView, source: source, isDark: isDark)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.loadDiagramIfChanged(in: webView, source: source, isDark: isDark)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: "mermaid")
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        @Binding var renderedHeight: CGFloat
        @Binding var renderError: String?
        private var lastKey: String?

        init(renderedHeight: Binding<CGFloat>, renderError: Binding<String?>) {
            _renderedHeight = renderedHeight
            _renderError = renderError
        }

        func loadDiagramIfChanged(in webView: WKWebView, source: String, isDark: Bool) {
            let key = "\(isDark):\(source)"
            guard key != lastKey else { return }
            loadDiagram(in: webView, source: source, isDark: isDark)
        }

        func loadDiagram(in webView: WKWebView, source: String, isDark: Bool) {
            lastKey = "\(isDark):\(source)"
            guard let scriptURL = locateMermaidScript() else {
                renderError = "Bundled mermaid.min.js not found in app resources."
                return
            }

            let theme = isDark ? "dark" : "default"
            let escapedSource = (try? JSONEncoder().encode(source))
                .flatMap { String(data: $0, encoding: .utf8) }
                .map {
                    $0.replacingOccurrences(of: "</", with: "<\\/")
                        .replacingOccurrences(of: "<!--", with: "<\\!--")
                } ?? "\"\""

            let html = """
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
            <script src="\(scriptURL.lastPathComponent)"></script>
            </head>
            <body>
            <div id="container"></div>
            <script>
              (async () => {
                try {
                  mermaid.initialize({
                    startOnLoad: false,
                    theme: "\(theme)",
                    securityLevel: "strict",
                    fontFamily: "-apple-system, BlinkMacSystemFont, sans-serif"
                  });
                  const definition = \(escapedSource);
                  const { svg } = await mermaid.render("soda-mermaid-svg", definition);
                  const container = document.getElementById("container");
                  container.innerHTML = svg;
                  requestAnimationFrame(() => {
                    const rect = container.getBoundingClientRect();
                    window.webkit.messageHandlers.mermaid.postMessage({ height: Math.ceil(rect.height) });
                  });
                } catch (err) {
                  window.webkit.messageHandlers.mermaid.postMessage({ error: String(err && err.message ? err.message : err) });
                }
              })();
            </script>
            </body>
            </html>
            """

            webView.loadHTMLString(html, baseURL: scriptURL.deletingLastPathComponent())
        }

        func userContentController(
            _ userContentController: WKUserContentController,
            didReceive message: WKScriptMessage
        ) {
            guard let body = message.body as? [String: Any] else { return }
            let height = body["height"] as? CGFloat ?? (body["height"] as? Double).map { CGFloat($0) }
            let error = body["error"] as? String
            if let error {
                renderError = error
            } else if let height {
                renderError = nil
                renderedHeight = height
            }
        }

        private func locateMermaidScript() -> URL? {
            // Check Bundle.main paths first without touching Bundle.module (which fatalErrors if missing in a custom .app).
            if let direct = Bundle.main.resourceURL?.appendingPathComponent("mermaid.min.js"),
               FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
            if let nested = Bundle.main.resourceURL?.appendingPathComponent("Soda_Soda.bundle/Contents/Resources/mermaid.min.js"),
               FileManager.default.fileExists(atPath: nested.path) {
                return nested
            }
            if let moduleURL = Bundle.module.resourceURL?.appendingPathComponent("mermaid.min.js"),
               FileManager.default.fileExists(atPath: moduleURL.path) {
                return moduleURL
            }
            return nil
        }
    }
}

/// Forwards vertical scroll-wheel events to the enclosing SwiftUI ScrollView so scrolling never traps inside a diagram.
private final class TransparentScrollPassWebView: WKWebView {
    override func scrollWheel(with event: NSEvent) {
        if abs(event.scrollingDeltaY) > abs(event.scrollingDeltaX) {
            nextResponder?.scrollWheel(with: event)
        } else {
            super.scrollWheel(with: event)
        }
    }
}
