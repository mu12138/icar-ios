import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "90308bdc320d5d4066acfe248df704588658ab51f532b2ca73cd89e59d85502f",
        "js/app.js": "24719ea145f63adf828e84580f9a937bc7164494dd50953a3fcccf82664fcabc",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "c83cca8831da948b921bc5f28b065ed09e5f6f5c59e6f605bb4244869ee46a46",
    ]
}
