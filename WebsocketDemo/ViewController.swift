import UIKit
import WebKit
import NIO
import NIOHTTP1

class ViewController: UIViewController {
    
    private var webView: WKWebView!
    private var group: MultiThreadedEventLoopGroup!
    private var serverChannel: Channel!
    private var serverPort: Int = 0
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupWebView()
        startWebServer()
    }
    
    // MARK: - Setup WKWebView
    private func setupWebView() {
        let config = WKWebViewConfiguration()
        
        let css = """
        html, body {
            font-size: 18px !important;
            line-height: 1.6 !important;
        }
        input, button, select, textarea {
            font-size: 1em !important;
            padding: 0.5em 0.8em !important;
        }
        """
        let js = """
        var style = document.createElement('style');
        style.innerHTML = `\(css)`;
        document.head.appendChild(style);
        """
        config.userContentController.addUserScript(
            WKUserScript(source: js, injectionTime: .atDocumentEnd, forMainFrameOnly: true)
        )
        
        webView = WKWebView(frame: view.bounds, configuration: config)
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        
        NSLayoutConstraint.activate([
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.topAnchor.constraint(equalTo: view.topAnchor),
            webView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }
    
    // MARK: - Start HTTP Server
    private func startWebServer() {
        group = MultiThreadedEventLoopGroup(numberOfThreads: 1)
        
        let bootstrap = ServerBootstrap(group: group)
            .serverChannelOption(ChannelOptions.backlog, value: 256)
            .childChannelOption(ChannelOptions.socketOption(.so_reuseaddr), value: 1)
            .childChannelInitializer { channel in
                channel.pipeline.configureHTTPServerPipeline().flatMap {
                    channel.pipeline.addHandler(HTTPHandler())
                }
            }
        
        DispatchQueue.global().async {
            do {
                self.serverChannel = try bootstrap.bind(host: "127.0.0.1", port: 0).wait()
                if let localAddress = self.serverChannel.localAddress {
                    self.serverPort = localAddress.port ?? 0
                    print("✅ HTTP server running on http://127.0.0.1:\(self.serverPort)")
                }
                DispatchQueue.main.async {
                    self.loadWebView()
                }
                try self.serverChannel.closeFuture.wait()
            } catch {
                print("❌ Failed to start server: \(error)")
            }
        }
    }
    
    // MARK: - Load WKWebView
    private func loadWebView() {
        if let url = URL(string: "http://127.0.0.1:\(serverPort)/demo.html") {
            webView.load(URLRequest(url: url))
        }
    }
}

// MARK: - HTTP Handler
class HTTPHandler: ChannelInboundHandler {
    typealias InboundIn = HTTPServerRequestPart
    typealias OutboundOut = HTTPServerResponsePart
    
    private var buffer: ByteBuffer!
    
    func channelRead(context: ChannelHandlerContext, data: NIOAny) {
        let reqPart = unwrapInboundIn(data)
        
        switch reqPart {
        case .head(let request):
            if request.uri == "/demo.html",
               let path = Bundle.main.path(forResource: "demo", ofType: "html"),
               var html = try? String(contentsOfFile: path) {
                
                if !html.contains("viewport") {
                    let metaTag = """
                    <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0">
                    """
                    html = html.replacingOccurrences(of: "<head>", with: "<head>\n\(metaTag)")
                }
                
                buffer = context.channel.allocator.buffer(string: html)
            } else {
                buffer = context.channel.allocator.buffer(string: "<h1>404 Not Found</h1>")
            }
            
        case .end:
            var headers = HTTPHeaders()
            headers.add(name: "Content-Type", value: "text/html; charset=utf-8")
            headers.add(name: "Content-Length", value: "\(buffer.readableBytes)")
            
            let head = HTTPResponseHead(version: .http1_1, status: .ok, headers: headers)
            context.write(wrapOutboundOut(.head(head)), promise: nil)
            context.write(wrapOutboundOut(.body(.byteBuffer(buffer))), promise: nil)
            context.writeAndFlush(wrapOutboundOut(.end(nil)), promise: nil)
            
        default:
            break
        }
    }
}
