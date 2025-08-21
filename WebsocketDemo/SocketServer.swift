//
//  SocketServer.swift
//  WebsocketDemo
//
//  Created by ESGame on 14/8/25.
//

import Darwin
import Foundation
import CocoaAsyncSocket

class SocketServer: NSObject, GCDAsyncSocketDelegate {
    private var serverSocket: GCDAsyncSocket!
        private(set) var port: UInt16 = 8080

        override init() {
            super.init()
            serverSocket = GCDAsyncSocket(delegate: self, delegateQueue: DispatchQueue.main)
        }

        func start() {
            port = findAvailablePort(startingFrom: 8080)
            do {
                try serverSocket.accept(onPort: port)
                print("✅ Local server running at http://192.168.1.17:\(port)")
            } catch {
                print("❌ Error starting server: \(error)")
            }
        }

        func stop() {
            serverSocket.disconnect()
            print("🛑 Server stopped")
        }

        // MARK: - Socket delegate
        func socket(_ sock: GCDAsyncSocket, didAcceptNewSocket newSocket: GCDAsyncSocket) {
            newSocket.readData(to: GCDAsyncSocket.crlfData(), withTimeout: -1, tag: 0)
        }

        func socket(_ sock: GCDAsyncSocket, didRead data: Data, withTag tag: Int) {
            guard let _ = String(data: data, encoding: .utf8) else { return }

            // Đọc file HTML từ bundle
            var html = "<h1>Hello from CocoaAsyncSocket!</h1>"
            if let path = Bundle.main.path(forResource: "demo", ofType: "html"),
               let fileContent = try? String(contentsOfFile: path) {
                html = fileContent
            }

            // HTTP response chuẩn
            let httpResponse = """
            HTTP/1.1 200 OK\r
            Content-Type: text/html; charset=utf-8\r
            Content-Length: \(html.utf8.count)\r
            Connection: close\r
            \r
            \(html)
            """

            if let responseData = httpResponse.data(using: .utf8) {
                sock.write(responseData, withTimeout: -1, tag: 0)
            }

            sock.disconnectAfterWriting()
        }

        // MARK: - Tìm port rảnh

    // Kiểm tra port có bind được không (rảnh thì bind được)
    private func isPortAvailable(_ port: UInt16) -> Bool {
        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { Darwin.close(fd) }

        var yes: Int32 = 1
        _ = setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout.size(ofValue: yes)))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = port.bigEndian
        addr.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))

        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        return result == 0
    }

    // Tìm port rảnh trong khoảng [startPort, endPort]
    private func findAvailablePort(startingFrom startPort: UInt16,
                                   upTo endPort: UInt16 = 9000) -> UInt16 {
        var p = startPort
        while p <= endPort {
            if isPortAvailable(p) { return p }
            if p == UInt16.max { break }   // tránh overflow trap
            p &+= 1                        // +1 an toàn (wrap-around)
        }
        // Fallback: quét dải ephemeral 49152..65535
        p = 49152
        while p <= UInt16.max {
            if isPortAvailable(p) { return p }
            if p == UInt16.max { break }
            p &+= 1
        }
        // Nếu vẫn không tìm được, trả về port khởi điểm (để còn báo lỗi ở chỗ start)
        return startPort
    }

}

