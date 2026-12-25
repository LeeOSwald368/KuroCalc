import Foundation
import Observation

@MainActor
@Observable
final class AppModel {
    var config: KuroConfig?
    var roles: [Role] = []
    var weapons: [Weapon] = []
    var phantoms: [Phantom] = []
    var fetters: [Fetter] = []
    var ownedLevels: [Int: Int] = [:]
    var statuses: [Int: RoleStatus] = [:]
    var isLoading = false
    var errorMessage: String?
    var infoMessage: String?
    var lastRefresh: Date?

    /// 多角色养成清单（最多 8 个，与官方页面一致）
    var plan: [PlanEntry] = []
    let planLimit = 8
    var planNotice: String?

    private static let supportDir: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appending(path: "Library/Application Support")
        return base.appending(path: "KuroCalc", directoryHint: .isDirectory)
    }()

    private static var configURL: URL { supportDir.appending(path: "config.json") }
    private static var cacheURL: URL { supportDir.appending(path: "cache.json") }

    private struct Cache: Codable {
        var roles: [Role]
        var weapons: [Weapon]
        var statuses: [Int: RoleStatus]
        var ownedLevels: [Int: Int]
        var phantoms: [Phantom]?
        var fetters: [Fetter]?
    }

    /// 供 alert 绑定，置 false 即清掉错误信息
    var hasError: Bool {
        get { errorMessage != nil }
        set { if !newValue { errorMessage = nil } }
    }

    // MARK: - 启动

    func bootstrap() async {
        config = Self.loadConfig()
        if let cache = Self.loadCache() {
            roles = cache.roles
            weapons = cache.weapons
            statuses = cache.statuses
            ownedLevels = cache.ownedLevels
            phantoms = cache.phantoms ?? []
            fetters = cache.fetters ?? []
        }
        if let stamp = UserDefaults.standard.object(forKey: "lastRefresh") as? Date {
            lastRefresh = stamp
        }
        if config != nil {
            // 每次启动都让服务端重拉一次游戏内数据，新角色/新素材才会出现
            await refresh(forceServer: true)
        }
    }

    /// 距上次刷新超过 maxAge 才真正刷新（回到前台、定时器都用它）
    func refreshIfStale(maxAge: TimeInterval = 300, forceServer: Bool = true) async {
        if let last = lastRefresh, Date().timeIntervalSince(last) < maxAge { return }
        await refresh(forceServer: forceServer)
    }

    /// forceServer = true 时先调 /aki/calculator/refreshData，让服务端重新拉游戏内数据
    func refresh(forceServer: Bool = false) async {
        guard let config else {
            errorMessage = "还没有配置 token"
            return
        }
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        let client = KuroClient(config: config)
        do {
            if forceServer {
                _ = try await client.refreshData()
            }

            async let rolesTask = client.roles()
            async let weaponsTask = client.weapons()
            async let phantomsTask = client.phantoms()
            async let fettersTask = client.fetters()
            let (roles, weapons, phantoms, fetters) = try await (rolesTask, weaponsTask, phantomsTask, fettersTask)
            self.roles = roles
            self.weapons = weapons
            self.phantoms = phantoms
            self.fetters = fetters

            let owned = try await client.ownedRoles()
            let list = owned.roleInfoList ?? []
            ownedLevels = Dictionary(uniqueKeysWithValues: list.map { ($0.roleId, $0.level) })

            let statusList = try await client.statuses(ids: list.map(\.roleId))
            statuses = Dictionary(uniqueKeysWithValues: statusList.map { ($0.roleId, $0) })

            Self.saveCache(Cache(
                roles: roles,
                weapons: weapons,
                statuses: statuses,
                ownedLevels: ownedLevels,
                phantoms: phantoms,
                fetters: fetters
            ))
            infoMessage = "已刷新：\(roles.count) 角色 / \(weapons.count) 武器 / \(phantoms.count) 声骸 / \(fetters.count) 套组，账号 \(list.count) 个角色"
            lastRefresh = Date()
            UserDefaults.standard.set(lastRefresh, forKey: "lastRefresh")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func saveConfig(_ newValue: KuroConfig) {
        config = newValue
        Self.saveConfig(newValue)
    }

    func cost(item: RoleCostItem) async throws -> CostResult {
        guard let config else { throw KuroError.noConfig }
        return try await KuroClient(config: config).roleCost(items: [item])
    }

    // MARK: - 养成清单

    /// 返回是否成功加入；已在清单里或超过上限时会给出提示
    @discardableResult
    func addToPlan(_ entry: PlanEntry) -> Bool {
        if plan.contains(where: { $0.roleId == entry.roleId }) {
            planNotice = "\(entry.roleName) 已经在清单里了"
            return false
        }
        guard plan.count < planLimit else {
            planNotice = "最多 \(planLimit) 个共鸣者"
            return false
        }
        plan.append(entry)
        planNotice = "已加入 \(entry.roleName)"
        return true
    }

    func removeFromPlan(roleId: Int) {
        plan.removeAll { $0.roleId == roleId }
    }

    func clearPlan() {
        plan.removeAll()
        planNotice = nil
    }

    /// 一次请求算完整份清单；返回结果里的 costList 与提交顺序一一对应
    func computePlan() async throws -> CostResult {
        guard let config else { throw KuroError.noConfig }
        guard !plan.isEmpty else { throw KuroError.decoding("清单是空的") }
        return try await KuroClient(config: config).roleCost(items: plan.map(\.costItem))
    }

    // MARK: - 武器 / 声骸 / 历史

    func weaponCost(item: WeaponCostItem) async throws -> CostResult {
        guard let config else { throw KuroError.noConfig }
        return try await KuroClient(config: config).weaponCost(items: [item])
    }

    func echoCost(item: EchoCostItem) async throws -> EchoCostResult {
        guard let config else { throw KuroError.noConfig }
        return try await KuroClient(config: config).echoCost(items: [item])
    }

    func history() async throws -> [CostHistoryRecord] {
        guard let config else { throw KuroError.noConfig }
        let response = try await KuroClient(config: config).history()
        return response.recordList ?? []
    }

    func fetter(id: Int?) -> Fetter? {
        guard let id else { return nil }
        return fetters.first { $0.groupId == id }
    }

    // MARK: - 便捷查询

    var ownedRoles: [Role] {
        roles.filter { ownedLevels[$0.roleId] != nil }
    }

    func weapon(id: Int?) -> Weapon? {
        guard let id else { return nil }
        return weapons.first { $0.weaponId == id }
    }

    // MARK: - 磁盘

    private static func loadConfig() -> KuroConfig? {
        if let data = try? Data(contentsOf: configURL),
           let saved = try? JSONDecoder().decode(KuroConfig.self, from: data) {
            return saved
        }
        return importFromPlugin()
    }

    /// 如果本机装了 local.kuro-checkin 插件，直接复用它的 token 与设备信息
    private static func importFromPlugin() -> KuroConfig? {
        let path = NSHomeDirectory() + "/.pi-desktop/plugins/data/local.kuro-checkin/settings.json"
        guard let data = FileManager.default.contents(atPath: path),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let token = root["token"] as? String,
              let cfg = root["config"] as? [String: Any],
              let account = root["account"] as? [String: Any],
              let userId = account["userId"] as? String else { return nil }
        let role = (root["roles"] as? [[String: Any]])?.first
        let config = KuroConfig(
            token: token,
            userId: userId,
            roleId: role?["roleId"] as? String ?? "",
            serverId: role?["serverId"] as? String ?? "",
            devcode: cfg["devcode"] as? String ?? "",
            version: cfg["version"] as? String ?? "1.0.9",
            versioncode: cfg["versioncode"] as? Int ?? 1090,
            ip: cfg["ip"] as? String ?? "",
            model: cfg["model"] as? String ?? "okhttp/3.10.0",
            userAgent: cfg["userAgent"] as? String ?? ""
        )
        saveConfig(config)
        return config
    }

    private static func saveConfig(_ config: KuroConfig) {
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(config) else { return }
        try? data.write(to: configURL, options: .atomic)
    }

    private static func loadCache() -> Cache? {
        guard let data = try? Data(contentsOf: cacheURL) else { return nil }
        return try? JSONDecoder().decode(Cache.self, from: data)
    }

    private static func saveCache(_ cache: Cache) {
        try? FileManager.default.createDirectory(at: supportDir, withIntermediateDirectories: true)
        guard let data = try? JSONEncoder().encode(cache) else { return }
        try? data.write(to: cacheURL, options: .atomic)
    }
}
