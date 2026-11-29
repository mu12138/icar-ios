import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "266b56e26ee62dc09e8ad1abfe2fe0b683c6fc9acc3f694577cbeb403bd021cf",
        "js/app.js": "13afdc090eb63901e431461313a187d03aadd4a0409b0b8c77e48405a2e07352",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "86afe9bc6e7bc4c61a724b92a040e2f595e91c1e3e5976647b5f761f119cd7aa",
    ]
}
