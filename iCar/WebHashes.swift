import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "c171b056367ffe891c06d8f22cd8a0c1122525a2b20652d9b0b9b3b8c994dfc2",
        "js/app.js": "f70fdcfb75bf709a3fa4d7a27e9a75804529570f2f78d41da633287f67596724",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "804bf24c07286c44fba980231ebd3b91367ff3b38b4cfbd833165912231ccfef",
    ]
}
