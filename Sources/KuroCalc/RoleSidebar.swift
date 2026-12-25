import SwiftUI

struct RoleSidebar: View {
    @Environment(AppModel.self) private var model
    @Binding var selection: Role?
    @Binding var searchText: String

    private var owned: [Role] {
        filtered.filter { model.ownedLevels[$0.roleId] != nil }
    }

    private var others: [Role] {
        filtered.filter { model.ownedLevels[$0.roleId] == nil }
    }

    private var filtered: [Role] {
        let keyword = searchText.trimmingCharacters(in: .whitespaces)
        let base = model.roles
        let matched = keyword.isEmpty ? base : base.filter { $0.roleName.localizedStandardContains(keyword) }
        return matched.sorted {
            if $0.starLevel != $1.starLevel { return $0.starLevel > $1.starLevel }
            return $0.roleName < $1.roleName
        }
    }

    var body: some View {
        List(selection: $selection) {
            if !owned.isEmpty {
                Section("已拥有（\(owned.count)）") {
                    ForEach(owned) { role in
                        RoleRow(role: role, ownedLevel: model.ownedLevels[role.roleId])
                            .tag(role)
                    }
                }
            }
            Section("全部共鸣者（\(others.count)）") {
                ForEach(others) { role in
                    RoleRow(role: role, ownedLevel: nil)
                        .tag(role)
                }
            }
        }
        .searchable(text: $searchText, placement: .sidebar, prompt: "搜索共鸣者")
        .overlay {
            if model.roles.isEmpty && !model.isLoading {
                ContentUnavailableView(
                    "还没有角色数据",
                    systemImage: "wifi.exclamationmark",
                    description: Text("点右上角刷新，或先在设置里填好 token。")
                )
            }
        }
        .safeAreaInset(edge: .bottom) {
            if let last = model.lastRefresh {
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                    Text("数据刷新于 \(last.formatted(date: .omitted, time: .shortened))")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            }
        }
    }
}

private struct RoleRow: View {
    let role: Role
    let ownedLevel: Int?

    var body: some View {
        HStack(spacing: 10) {
            RemoteIcon(urlString: role.roleIconUrl, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(role.roleName)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 4) {
                    Stars(count: role.starLevel)
                    if let ownedLevel {
                        Text("Lv.\(ownedLevel)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.vertical, 2)
    }
}

struct Stars: View {
    let count: Int

    var body: some View {
        HStack(spacing: 1) {
            ForEach(1...max(count, 1), id: \.self) { index in
                Image(systemName: index <= count ? "star.fill" : "star")
                    .font(.system(size: 8))
                    .foregroundStyle(.yellow)
            }
        }
        .accessibilityLabel("\(count) 星")
    }
}
