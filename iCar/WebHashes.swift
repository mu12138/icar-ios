import Foundation

/// 构建时由 scripts/gen-web-hashes.py 生成。启动时拿它和包里的网页文件比对。
enum WebHashes {
    static let map: [String: String] = [
        "index.html": "c8e1f691feb68c7d710ea9ba8c9602f364bd801308a42919dd0b5bd74dab585d",
        "js/app.js": "5c3f7c846b1527a521c4c69c9bbab3fbce67ec314be3b393e11344cbf3453362",
        "js/viewer3d.js": "b127e46a873cfaa305fb0241a2b90bb8e6bd1ec51a97edf8a755e15c4fbd95f1",
        "js/overlay.js": "19c3bf575bae8adbcb9862c63e24eec089163f6a85178880a739d4d3bded951f",
        "css/app.css": "2281c801c3a3e1a66aa4c1af76f906f61590d77790a818aac0b7d755f0e00c02",
    ]
}
