import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "8780f466d12b0baf49ca9a49b38e2271d0097e80d3ba5b29417e08743b72e50d",
        "js/app.js": "73db0d349cb371b58371bd095c3267937b488b94ec14a887e4c15cf4323df3b1",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "524a5c4efd9b9b4b640396853ac3fc01399090828eaba7aae361b1b909f8a5d5",
    ]
}
