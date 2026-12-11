import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "a5e3d06969097b2bdc3d371418d82c52c4623a5aa2e8ab8ba39f25f60ec9178b",
        "js/app.js": "100bc60b3c49bde4a48bec97069fc00d05c5277d2e6b414368017bd4e3cca7f0",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "804bf24c07286c44fba980231ebd3b91367ff3b38b4cfbd833165912231ccfef",
    ]
}
