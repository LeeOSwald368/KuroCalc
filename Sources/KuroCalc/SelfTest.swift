import Foundation

/// 终端自检：`KuroCalc --selftest` 直接走一遍抓取 + 计算，不弹窗。
enum SelfTest {
    static func run() {
        let semaphore = DispatchSemaphore(value: 0)

        Task.detached {
            defer { semaphore.signal() }
            do {
                let config = try loadConfig()
                let client = KuroClient(config: config)

                let roles = try await client.roles()
                print("角色库：\(roles.count)")

                let owned = try await client.ownedRoles()
                let ownedList = owned.roleInfoList ?? []
                print("已拥有：\(ownedList.count)")

                let statuses = try await client.statuses(ids: ownedList.map(\.roleId))
                print("养成状态：\(statuses.count) 条")
                if let first = statuses.first {
                    print("  例：\(first.roleName) Lv.\(first.roleLevel) 技能 \(first.slotLevels)")
                }

                guard let sample = roles.first(where: { $0.roleName == "散华" }) ?? roles.first else {
                    print("没有角色数据")
                    exit(1)
                }
                let pairs = RoleStatus.skillSlots.map { _ in SkillPair(startLevel: 1, endLevel: 10) }
                let item = RoleCostItem.make(
                    roleId: sample.roleId,
                    from: 1,
                    to: 90,
                    skillPairs: pairs,
                    weaponId: nil,
                    weaponFrom: 1,
                    weaponTo: 90
                )
                let cost = try await client.roleCost(items: [item])
                let materials = cost.preview?.allCost ?? []
                let missing = cost.preview?.missingCost ?? []
                print("\(sample.roleName) 1→90 技能 1→10：\(materials.count) 种材料，缺口 \(missing.count) 种")
                for material in materials.prefix(5) {
                    print("  \(material.name) ×\(material.num)")
                }

                // 多角色批量
                let batchRoles = Array(statuses.prefix(3))
                let batchItems = batchRoles.map { st -> RoleCostItem in
                    let pairs = RoleStatus.skillSlots.map { slot -> SkillPair in
                        let start = st.level(of: slot)
                        return SkillPair(startLevel: start, endLevel: max(10, start))
                    }
                    return RoleCostItem.make(
                        roleId: st.roleId,
                        from: st.roleLevel,
                        to: 90,
                        skillPairs: pairs,
                        weaponId: nil,
                        weaponFrom: 1,
                        weaponTo: 90
                    )
                }
                let batch = try await client.roleCost(items: batchItems)
                let batchNames = batchRoles.map(\.roleName).joined(separator: "、")
                print("批量 \(batchNames)：roleNum=\(batch.roleNum ?? -1)，合计材料 \(batch.preview?.allCost?.count ?? 0) 种，分角色 \(batch.costList?.count ?? 0) 条")

                // 武器成本
                if let weapon = try await client.weapons().first(where: { $0.weaponStarLevel == 5 }) {
                    let weaponResult = try await client.weaponCost(items: [
                        WeaponCostItem(weaponId: weapon.weaponId, weaponStartLevel: 1, weaponEndLevel: 90)
                    ])
                    print("武器 \(weapon.weaponName) 1→90：材料 \(weaponResult.preview?.allCost?.count ?? 0) 种")
                }

                // 声骸成本
                let phantoms = try await client.phantoms()
                let fetters = try await client.fetters()
                print("声骸库：\(phantoms.count)，套组：\(fetters.count)")
                if let phantom = phantoms.first(where: { !$0.fetterIdList.isEmpty }) {
                    let echoResult = try await client.echoCost(items: [
                        EchoCostItem(
                            id: phantom.phantomId,
                            quality: 5,
                            fetterId: phantom.fetterIdList.first ?? 0,
                            phantomStartLevel: 0,
                            phantomEndLevel: 25,
                            tune: 1
                        )
                    ])
                    print("声骸 \(phantom.name) 5★ 0→25：材料 \(echoResult.preview?.allCost?.count ?? 0) 种")
                }

                // 历史 + 刷新
                let history = try await client.history()
                print("历史记录：\(history.recordList?.count ?? 0) 条")
                let refreshed = try await client.refreshData()
                print("refreshData：\(refreshed)")
                print("SELFTEST OK")
                exit(0)
            } catch {
                print("SELFTEST FAILED: \(error.localizedDescription)")
                exit(1)
            }
        }

        semaphore.wait()
    }

    private static func loadConfig() throws -> KuroConfig {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appending(path: "Library/Application Support")
        let url = dir.appending(path: "KuroCalc/config.json")
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(KuroConfig.self, from: data)
    }
}
