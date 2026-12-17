import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "467a7daea058c8d7f9f31169ab453bd6196822bed7b63e2436dfdf07a3301d92",
        "js/app.js": "fd7f9fd4b724e04cee6cce0b81219f920e4b1a0062b0cf959fad7d431b63896a",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "524a5c4efd9b9b4b640396853ac3fc01399090828eaba7aae361b1b909f8a5d5",
    ]
}
