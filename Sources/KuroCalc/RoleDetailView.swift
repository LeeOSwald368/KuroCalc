import SwiftUI

struct RoleDetailView: View {
    let role: Role
    @Environment(AppModel.self) private var model

    @State private var fromLevel = 1
    @State private var toLevel = 90
    @State private var skillTarget = 10
    @State private var includeWeapon = true
    @State private var weaponFrom = 1
    @State private var weaponTo = 90
    @State private var isComputing = false
    @State private var result: CostResult?
    @State private var computeError: String?

    private var status: RoleStatus? { model.statuses[role.roleId] }
    private var equipped: Weapon? { model.weapon(id: status?.equipWeapon?.id) }
    private var ownedLevel: Int? { model.ownedLevels[role.roleId] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                statusSection
                targetSection
                resultSection
            }
            .padding(24)
            .frame(maxWidth: 720, alignment: .leading)
        }
        .task(id: role.roleId) {
            reset()
            if ProcessInfo.processInfo.environment["KUROCALC_AUTOCALC"] == "1" {
                await compute()
            }
        }
    }

    // MARK: - 头部

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            RemoteIcon(urlString: role.roleIconUrl, size: 84)
            VStack(alignment: .leading, spacing: 6) {
                Text(role.roleName)
                    .font(.largeTitle.weight(.semibold))
                HStack(spacing: 8) {
                    Stars(count: role.starLevel)
                    if let weaponTypeName = role.weaponTypeName {
                        Text("· \(weaponTypeName)")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.callout)
            }
            Spacer()
        }
    }

    // MARK: - 当前状态

    @ViewBuilder
    private var statusSection: some View {
        GroupBox("当前养成状态") {
            if let status {
                VStack(alignment: .leading, spacing: 8) {
                    LabeledValue(label: "等级", value: "Lv.\(status.roleLevel)（突破 \(status.roleBreakLevel) 阶）")
                    if let equipped {
                        LabeledValue(label: "武器", value: "\(equipped.weaponName) Lv.\(status.equipWeapon?.level ?? 0)")
                    } else {
                        LabeledValue(label: "武器", value: "未装备")
                    }
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 4) {
                        ForEach(RoleStatus.skillSlots, id: \.self) { slot in
                            GridRow {
                                Text(slot).foregroundStyle(.secondary)
                                Text("Lv.\(status.level(of: slot))")
                            }
                        }
                    }
                    .font(.callout)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            } else {
                Text("账号里没有这个角色，材料将按 1 级开始算。")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(4)
            }
        }
    }

    // MARK: - 目标

    private var targetSection: some View {
        GroupBox("养成目标") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 16) {
                    Stepper("当前等级 Lv.\(fromLevel)", value: $fromLevel, in: 1...90)
                    Stepper("目标等级 Lv.\(toLevel)", value: $toLevel, in: 1...90)
                }
                .onChange(of: fromLevel) { _, newValue in
                    if toLevel < newValue { toLevel = newValue }
                }

                HStack {
                    Text("技能目标等级")
                    Picker("技能目标等级", selection: $skillTarget) {
                        ForEach(1...10, id: \.self) { level in
                            Text("Lv.\(level)").tag(level)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                }

                if equipped != nil {
                    Toggle("同时计算武器", isOn: $includeWeapon)
                    if includeWeapon {
                        HStack(spacing: 16) {
                            Stepper("武器起始 Lv.\(weaponFrom)", value: $weaponFrom, in: 1...90)
                            Stepper("武器目标 Lv.\(weaponTo)", value: $weaponTo, in: 1...90)
                        }
                        .onChange(of: weaponFrom) { _, newValue in
                            if weaponTo < newValue { weaponTo = newValue }
                        }
                    }
                }

                HStack(spacing: 12) {
                    Button {
                        Task { await compute() }
                    } label: {
                        Label(isComputing ? "计算中…" : "计算材料", systemImage: "function")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isComputing)

                    Button {
                        model.addToPlan(makeEntry())
                    } label: {
                        Label("加入清单", systemImage: "plus.circle")
                    }

                    if let computeError {
                        Text(computeError)
                            .font(.callout)
                            .foregroundStyle(.red)
                    }
                }

                if let notice = model.planNotice {
                    Text(notice)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 结果

    @ViewBuilder
    private var resultSection: some View {
        if let result {
            GroupBox("所需材料") {
                MaterialListView(result: result)
                    .padding(4)
            }
        }
    }

    // MARK: - 逻辑

    private func reset() {
        let current = status?.roleLevel ?? ownedLevel ?? 1
        fromLevel = current
        toLevel = 90
        skillTarget = 10
        includeWeapon = equipped != nil
        weaponFrom = status?.equipWeapon?.level ?? 1
        weaponTo = 90
        result = nil
        computeError = nil
    }

    private func makeEntry() -> PlanEntry {
        let pairs = RoleStatus.skillSlots.map { slot in
            let start = status?.level(of: slot) ?? 1
            return SkillPair(startLevel: start, endLevel: max(skillTarget, start))
        }
        return PlanEntry(
            roleId: role.roleId,
            roleName: role.roleName,
            iconUrl: role.roleIconUrl,
            fromLevel: fromLevel,
            toLevel: toLevel,
            skillPairs: pairs,
            weaponId: includeWeapon ? status?.equipWeapon?.id : nil,
            weaponFrom: weaponFrom,
            weaponTo: weaponTo
        )
    }

    private func compute() async {
        isComputing = true
        computeError = nil
        defer { isComputing = false }

        do {
            result = try await model.cost(item: makeEntry().costItem)
        } catch {
            computeError = error.localizedDescription
        }
    }
}

private struct LabeledValue: View {
    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(label).foregroundStyle(.secondary)
            Text(value)
        }
        .font(.callout)
    }
}
