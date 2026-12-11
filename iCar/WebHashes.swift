import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "da851f92252992f0036f60be5ea1cb44f87fe984d7f76f84f48095f96111382e",
        "js/app.js": "7ea543ec9408f1384e0a37c2d370339229aeae15b6cd44984bf788290448b4e1",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "c56732827aa35b873dd5e4a54955c872cf60d6108a2e41cd630063a54a79399c",
    ]
}
