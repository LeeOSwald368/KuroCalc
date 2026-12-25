import Foundation

// MARK: - 静态库

struct Role: Codable, Identifiable, Hashable, Sendable {
    let roleId: Int
    let roleName: String
    let roleIconUrl: String?
    let starLevel: Int
    let attributeId: Int
    let weaponTypeId: Int?
    let weaponTypeName: String?

    var id: Int { roleId }
}

struct Weapon: Codable, Identifiable, Hashable, Sendable {
    let weaponId: Int
    let weaponName: String
    let weaponType: Int?
    let weaponStarLevel: Int?
    let weaponIcon: String?

    var id: Int { weaponId }
}

// MARK: - 账号养成状态

struct SkillLevel: Codable, Hashable, Sendable {
    let type: String
    let level: Int
    let recommend: Bool?
}

struct EquipWeapon: Codable, Hashable, Sendable {
    let id: Int
    let breach: Int?
    let level: Int
}

struct RoleStatus: Codable, Hashable, Sendable, Identifiable {
    let roleId: Int
    let roleName: String
    let roleLevel: Int
    let roleBreakLevel: Int
    let equipWeapon: EquipWeapon?
    let skillLevelList: [SkillLevel]?
    let skillBreakList: [String]?

    var id: Int { roleId }

    /// 前端的技能槽顺序：常态攻击 / 共鸣技能 / 共鸣回路 / 共鸣解放 / 变奏技能
    static let skillSlots = ["常态攻击", "共鸣技能", "共鸣回路", "共鸣解放", "变奏技能"]

    func level(of type: String) -> Int {
        skillLevelList?.first { $0.type == type }?.level ?? 1
    }

    var slotLevels: [Int] {
        Self.skillSlots.map { level(of: $0) }
    }
}

struct OwnedRole: Codable, Hashable, Sendable {
    let roleId: Int
    let level: Int
}

struct OwnedRoleList: Codable, Sendable {
    let roleInfoList: [OwnedRole]?
}

struct CostRecord: Codable, Sendable {
    let index: Int?
    let roleList: [CostRecordRole]?
}

struct CostRecordRole: Codable, Sendable {
    let roleId: Int?
    let roleIcon: String?
    let weaponId: Int?
    let weaponIcon: String?
}

// MARK: - 材料计算结果

struct Material: Codable, Hashable, Sendable, Identifiable {
    let id: String
    let name: String
    let iconUrl: String?
    let num: Int
    let type: Int?
    let quality: Int?
}

struct CostPreview: Codable, Sendable {
    let allCost: [Material]?
    let missingCost: [Material]?
}

struct CostEntry: Codable, Sendable {
    let allCost: [Material]?
    let missingCost: [Material]?
    let roleId: Int?
    let weaponId: Int?
}

struct CostResult: Codable, Sendable {
    let roleNum: Int?
    let weaponNum: Int?
    let preview: CostPreview?
    let costList: [CostEntry]?
}

// MARK: - 请求体

struct SkillPair: Codable, Hashable, Sendable {
    let startLevel: Int
    let endLevel: Int
}

struct RoleCostItem: Codable, Sendable {
    let roleId: Int
    let roleStartLevel: Int
    let roleEndLevel: Int
    let skillLevelUpList: [SkillPair]
    let advanceSkillList: [String]
    let weaponId: Int?
    let weaponStartLevel: Int
    let weaponEndLevel: Int
    let category: String
    let memoAdvanceSkillList: [String: Int]

    enum CodingKeys: String, CodingKey {
        case roleId, roleStartLevel, roleEndLevel, skillLevelUpList, advanceSkillList
        case weaponId, weaponStartLevel, weaponEndLevel
        case category = "_category"
        case memoAdvanceSkillList
    }

    /// 十个行迹节点（2-1…3-5），2 = UNSELECTED
    static let allNodes = ["2-1", "2-2", "2-3", "2-4", "2-5", "3-1", "3-2", "3-3", "3-4", "3-5"]

    static func make(roleId: Int, from: Int, to: Int, skillPairs: [SkillPair],
                     weaponId: Int?, weaponFrom: Int, weaponTo: Int) -> RoleCostItem {
        RoleCostItem(
            roleId: roleId,
            roleStartLevel: from,
            roleEndLevel: to,
            skillLevelUpList: skillPairs,
            advanceSkillList: [],
            weaponId: weaponId,
            weaponStartLevel: weaponFrom,
            weaponEndLevel: weaponTo,
            category: "self",
            memoAdvanceSkillList: Dictionary(uniqueKeysWithValues: allNodes.map { ($0, 2) })
        )
    }
}

// MARK: - 本地配置

struct KuroConfig: Codable, Sendable {
    var token: String
    var userId: String
    var roleId: String
    var serverId: String
    var devcode: String
    var version: String
    var versioncode: Int
    var ip: String
    var model: String
    var userAgent: String

    /// header 里的 source 必须与 token payload 里的 source 一致，payload 没有就用 h5
    var source: String {
        let parts = token.split(separator: ".")
        guard parts.count >= 2 else { return "h5" }
        var seg = String(parts[1])
        seg += String(repeating: "=", count: (4 - seg.count % 4) % 4)
        guard let data = Data(base64Encoded: seg, options: .ignoreUnknownCharacters),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return "h5" }
        return (json["source"] as? String) ?? "h5"
    }
}

// MARK: - 多角色养成清单

/// 清单里的一条：一个角色 + 它的目标配置。官方页面同样最多 8 个共鸣者。
struct PlanEntry: Identifiable, Hashable, Sendable {
    let roleId: Int
    let roleName: String
    let iconUrl: String?
    let fromLevel: Int
    let toLevel: Int
    let skillPairs: [SkillPair]
    let weaponId: Int?
    let weaponFrom: Int
    let weaponTo: Int

    var id: Int { roleId }

    var summary: String {
        var text = "Lv.\(fromLevel) → Lv.\(toLevel)"
        if let target = skillPairs.map(\.endLevel).max() {
            text += " · 技能 → Lv.\(target)"
        }
        if weaponId != nil {
            text += " · 武器 Lv.\(weaponFrom) → Lv.\(weaponTo)"
        }
        return text
    }

    var costItem: RoleCostItem {
        .make(
            roleId: roleId,
            from: fromLevel,
            to: toLevel,
            skillPairs: skillPairs,
            weaponId: weaponId,
            weaponFrom: weaponFrom,
            weaponTo: weaponTo
        )
    }
}

// MARK: - 声骸 / 套组

struct Phantom: Codable, Identifiable, Hashable, Sendable {
    let phantomId: Int
    let name: String
    let cost: Int?
    let risk: String?
    let iconUrl: String?
    let fetterIds: String?

    var id: Int { phantomId }

    var fetterIdList: [Int] {
        (fetterIds ?? "").split(separator: ",").compactMap { Int($0) }
    }

    /// 品质（几星）对应等级上限：5→25 / 4→20 / 3→15 / 2→10
    static func maxLevel(forQuality quality: Int) -> Int {
        switch quality {
        case 5: return 25
        case 4: return 20
        case 3: return 15
        case 2: return 10
        default: return 25
        }
    }
}

struct Fetter: Codable, Identifiable, Hashable, Sendable {
    let groupId: Int
    let name: String
    let iconUrl: String?
    let sort: Int?

    var id: Int { groupId }
}

// MARK: - 武器 / 声骸 算材料请求与返回

struct WeaponCostItem: Codable, Sendable {
    let weaponId: Int
    let weaponStartLevel: Int
    let weaponEndLevel: Int
}

struct EchoCostItem: Codable, Sendable {
    let id: Int
    let quality: Int
    let fetterId: Int
    let phantomStartLevel: Int
    let phantomEndLevel: Int
    let tune: Int
}

struct EchoCostEntry: Codable, Sendable {
    let allCost: [Material]?
    let missingCost: [Material]?
    let phantomId: Int?
    let quality: Int?
    let fetterId: Int?
}

struct EchoCostResult: Codable, Sendable {
    let phantomNum: Int?
    let preview: CostPreview?
    let costList: [EchoCostEntry]?
}

// MARK: - 计算历史（roleCost/history）

struct CostHistoryRecord: Codable, Sendable, Identifiable {
    let index: Int?
    let lastReq: String?
    let roleList: [CostRecordRole]?

    var id: Int { index ?? 0 }

    /// 角色数
    var roleCount: Int { roleList?.count ?? 0 }
}

struct CostHistory: Codable, Sendable {
    let recordList: [CostHistoryRecord]?
}
