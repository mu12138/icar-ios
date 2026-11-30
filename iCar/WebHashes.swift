import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "90308bdc320d5d4066acfe248df704588658ab51f532b2ca73cd89e59d85502f",
        "js/app.js": "93f6cd07cdeb9778b8c99ccd2b1609401b16026443a459b6aa4394cb3abbc4a5",
        "js/viewer3d.js": "752c7b70fb4a14b180e44e31868f8a3a7123be3c411fc6e4e75b9f73d48922c8",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "4c42d7e391c6d64800b8d3d413bbe24421d48aaf675e76ad7a9b38b4a22f0797",
    ]
}
