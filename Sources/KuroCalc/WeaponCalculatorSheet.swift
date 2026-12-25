import SwiftUI

struct WeaponCalculatorSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var selectedId: Int?
    @State private var fromLevel = 1
    @State private var toLevel = 90
    @State private var searchText = ""
    @State private var isComputing = false
    @State private var result: CostResult?
    @State private var errorText: String?

    private var filtered: [Weapon] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        let base = model.weapons
        return keyword.isEmpty ? base : base.filter { $0.weaponName.localizedStandardContains(keyword) }
    }

    private var selected: Weapon? {
        guard let selectedId else { return nil }
        return model.weapons.first { $0.weaponId == selectedId }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("武器养成计算")
                    .font(.headline)
                Spacer()
                Button("关闭") { dismiss() }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            Divider()
            HStack(spacing: 0) {
                List(filtered, selection: $selectedId) { weapon in
                    HStack(spacing: 10) {
                        RemoteIcon(urlString: weapon.weaponIcon, size: 32)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(weapon.weaponName)
                                .lineLimit(1)
                            Stars(count: weapon.weaponStarLevel ?? 1)
                        }
                    }
                    .tag(weapon.weaponId)
                }
                .frame(width: 280)
                .searchable(text: $searchText, prompt: "搜索武器")

                Divider()

                detail
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .frame(minWidth: 800, minHeight: 560)
        .onChange(of: selectedId) { _, _ in
            result = nil
            errorText = nil
            fromLevel = 1
            toLevel = 90
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let weapon = selected {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 14) {
                        RemoteIcon(urlString: weapon.weaponIcon, size: 64)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(weapon.weaponName)
                                .font(.title2.weight(.semibold))
                            Stars(count: weapon.weaponStarLevel ?? 1)
                        }
                    }
                    HStack(spacing: 16) {
                        Stepper("起始 Lv.\(fromLevel)", value: $fromLevel, in: 1...90)
                        Stepper("目标 Lv.\(toLevel)", value: $toLevel, in: 1...90)
                    }
                    .onChange(of: fromLevel) { _, newValue in
                        if toLevel < newValue { toLevel = newValue }
                    }

                    Button {
                        Task { await compute(weapon) }
                    } label: {
                        Label(isComputing ? "计算中…" : "计算材料", systemImage: "function")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(isComputing)

                    if let errorText {
                        Text(errorText)
                            .foregroundStyle(.red)
                    }
                    if let result {
                        MaterialListView(result: result)
                    }
                }
                .padding(16)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            ContentUnavailableView(
                "选一把武器",
                systemImage: "hammer",
                description: Text("左边挑一把武器，设定等级区间后算材料。")
            )
        }
    }

    private func compute(_ weapon: Weapon) async {
        isComputing = true
        errorText = nil
        defer { isComputing = false }
        let item = WeaponCostItem(
            weaponId: weapon.weaponId,
            weaponStartLevel: fromLevel,
            weaponEndLevel: toLevel
        )
        do {
            result = try await model.weaponCost(item: item)
        } catch {
            errorText = error.localizedDescription
        }
    }
}
