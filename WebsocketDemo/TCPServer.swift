import Foundation
import Network

// 🔹 Biến global lưu port hiện tại
var currentPort: UInt16 = 0

class TCPServer {
    private var listener: NWListener?

    // Kiểm tra port có rảnh không
    private func isPortAvailable(_ port: UInt16) -> Bool {
        do {
            let testListener = try NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: port)!)
            testListener.cancel()
            return true
        } catch {
            return false
        }
    }

    // Tìm port rảnh (nếu port bị bận)
    private func findFreePort(startingFrom startPort: UInt16) -> UInt16 {
        var port = startPort
        while port < UInt16.max {
            if isPortAvailable(port) {
                return port
            }
            port += 1
        }
        return 0 // Không tìm được
    }

    func start(on desiredPort: UInt16) {
        // Tìm port rảnh
        let portToUse = isPortAvailable(desiredPort) ? desiredPort : findFreePort(startingFrom: desiredPort)
        if portToUse == 0 {
            print("❌ Không tìm được port rảnh")
            return
        }

        do {
            listener = try NWListener(using: .tcp, on: NWEndpoint.Port(rawValue: portToUse)!)
            currentPort = portToUse // 🔹 Lưu vào biến global

            listener?.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    print("✅ Server đang chạy trên port \(currentPort)")
                case .failed(let error):
                    print("❌ Lỗi server: \(error)")
                default:
                    break
                }
            }

            listener?.newConnectionHandler = { connection in
                print("🔌 Client mới: \(connection.endpoint)")
                connection.start(queue: .main)
                self.receive(on: connection)
            }

            listener?.start(queue: .main)

        } catch {
            print("❌ Lỗi khởi tạo server: \(error)")
        }
    }

    private func receive(on connection: NWConnection) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 1024) { [weak self] data, _, isComplete, error in
            if let data = data, let message = String(data: data, encoding: .utf8) {
                print("📩 Nhận: \(message)")
                let reply = "Server nhận: \(message)"
                connection.send(content: reply.data(using: .utf8), completion: .contentProcessed({ _ in }))
            }

            if error == nil && !isComplete {
                self?.receive(on: connection)
            }
        }
    }
}
