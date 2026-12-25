import Foundation

enum KuroError: LocalizedError {
    case badURL
    case http(Int)
    case api(code: Int, message: String)
    case decoding(String)
    case noConfig

    var errorDescription: String? {
        switch self {
        case .badURL: return "接口地址无效"
        case .http(let status): return "网络错误：HTTP \(status)"
        case .api(let code, let message): return "接口返回 \(code)：\(message)"
        case .decoding(let message): return "解析失败：\(message)"
        case .noConfig: return "还没有配置 token，请先在「设置」里填好"
        }
    }
}

private struct Envelope<T: Decodable>: Decodable {
    let code: Int
    let msg: String?
    let data: T?
}

struct KuroClient: Sendable {
    let config: KuroConfig

    private static let base = "https://api.kurobbs.com"

    private var headers: [String: String] {
        [
            "token": config.token,
            "devcode": config.devcode,
            "countrycode": "CN",
            "source": config.source,
            "lang": "zh-Hans",
            "version": config.version,
            "versioncode": String(config.versioncode),
            "user-agent": config.userAgent,
            "origin": "https://www.kurobbs.com",
            "referer": "https://www.kurobbs.com/",
            "osversion": "Android",
            "ip": config.ip,
            "model": config.model,
            "accept": "application/json, text/plain, */*",
            "content-type": "application/x-www-form-urlencoded",
        ]
    }

    func call<T: Decodable>(_ path: String, form: [String: String], as type: T.Type) async throws -> T {
        guard let url = URL(string: Self.base + path) else { throw KuroError.badURL }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        for (key, value) in headers {
            request.setValue(value, forHTTPHeaderField: key)
        }
        request.httpBody = Self.formBody(form)

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw KuroError.http(http.statusCode)
        }
        let envelope: Envelope<T>
        do {
            envelope = try JSONDecoder().decode(Envelope<T>.self, from: data)
        } catch {
            throw KuroError.decoding(String(data: data.prefix(200), encoding: .utf8) ?? "\(error)")
        }
        guard envelope.code == 200 else {
            throw KuroError.api(code: envelope.code, message: envelope.msg ?? "")
        }
        guard let payload = envelope.data else {
            throw KuroError.decoding("data 为空")
        }
        return payload
    }

    // MARK: - 静态库

    func roles() async throws -> [Role] {
        try await call("/aki/calculator/listRole", form: ["userId": config.userId], as: [Role].self)
    }

    func weapons() async throws -> [Weapon] {
        try await call("/aki/calculator/listWeapon", form: ["userId": config.userId], as: [Weapon].self)
    }

    func phantoms() async throws -> [Phantom] {
        try await call("/aki/calculator/listPhantom", form: ["userId": config.userId], as: [Phantom].self)
    }

    func fetters() async throws -> [Fetter] {
        try await call("/aki/calculator/listFetter", form: ["userId": config.userId], as: [Fetter].self)
    }

    // MARK: - 账号

    func ownedRoles() async throws -> OwnedRoleList {
        try await call("/aki/calculator/ownedRole/roleInfo", form: serverFields(), as: OwnedRoleList.self)
    }

    func statuses(ids: [Int]) async throws -> [RoleStatus] {
        var form = serverFields()
        form["ids"] = ids.map(String.init).joined(separator: ",")
        return try await call("/aki/calculator/roleCultivateStatus", form: form, as: [RoleStatus].self)
    }

    /// 让服务端重新拉一次游戏内数据（对应页面上的「刷新」）
    func refreshData() async throws -> Bool {
        try await call("/aki/calculator/refreshData", form: serverFields(), as: Bool.self)
    }

    /// 之前的计算历史，recordList[].lastReq 是上次提交的 content
    func history() async throws -> CostHistory {
        try await call("/aki/calculator/roleCost/history", form: serverFields(), as: CostHistory.self)
    }

    // MARK: - 算材料

    func roleCost(items: [RoleCostItem], save: Bool = false) async throws -> CostResult {
        try await batch("/aki/calculator/batchRoleCost", items: items, save: save, as: CostResult.self)
    }

    func weaponCost(items: [WeaponCostItem], save: Bool = false) async throws -> CostResult {
        try await batch("/aki/calculator/batchWeaponCost", items: items, save: save, as: CostResult.self)
    }

    func echoCost(items: [EchoCostItem], save: Bool = false) async throws -> EchoCostResult {
        try await batch("/aki/calculator/batchPhantomCost", items: items, save: save, as: EchoCostResult.self)
    }

    private func batch<T: Decodable & Sendable>(
        _ path: String,
        items: [some Encodable & Sendable],
        save: Bool,
        as type: T.Type
    ) async throws -> T {
        let encoded = try JSONEncoder().encode(items)
        var form = serverFields()
        form["content"] = String(decoding: encoded, as: UTF8.self)
        if save { form["save"] = "true" }
        return try await call(path, form: form, as: type)
    }

    private func serverFields() -> [String: String] {
        ["userId": config.userId, "roleId": config.roleId, "serverId": config.serverId]
    }

    private static func formBody(_ form: [String: String]) -> Data {
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        return form
            .map { key, value in
                let k = key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key
                let v = value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
                return "\(k)=\(v)"
            }
            .joined(separator: "&")
            .data(using: .utf8) ?? Data()
    }
}
