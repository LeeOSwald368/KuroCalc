import SwiftUI

struct ContentView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var selection: Role?
    @State private var searchText = ""
    @State private var showPlan = false
    @State private var showWeapons = false
    @State private var showEchoes = false
    @State private var showHistory = false

    var body: some View {
        @Bindable var model = model

        return NavigationSplitView {
            RoleSidebar(selection: $selection, searchText: $searchText)
                .navigationSplitViewColumnWidth(min: 240, ideal: 280, max: 360)
        } detail: {
            if let role = selection {
                RoleDetailView(role: role)
            } else {
                ContentUnavailableView(
                    "选一个角色",
                    systemImage: "person.crop.circle.badge.questionmark",
                    description: Text("左侧挑一个共鸣者，设定目标等级后算材料。")
                )
            }
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("养成清单（\(model.plan.count)）", systemImage: "list.bullet.clipboard") {
                    showPlan = true
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("武器计算", systemImage: "hammer") {
                    showWeapons = true
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("声骸计算", systemImage: "sparkles") {
                    showEchoes = true
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("计算历史", systemImage: "clock.arrow.circlepath") {
                    showHistory = true
                }
            }
            ToolbarItem(placement: .primaryAction) {
                Button("刷新账号数据", systemImage: "arrow.clockwise") {
                    Task { await model.refresh(forceServer: true) }
                }
                .disabled(model.isLoading)
            }
        }
        .sheet(isPresented: $showPlan) {
            PlanSheet()
                .environment(model)
        }
        .sheet(isPresented: $showWeapons) {
            WeaponCalculatorSheet()
                .environment(model)
        }
        .sheet(isPresented: $showEchoes) {
            EchoCalculatorSheet()
                .environment(model)
        }
        .sheet(isPresented: $showHistory) {
            HistorySheet()
                .environment(model)
        }
        .task {
            await model.bootstrap()
            let env = ProcessInfo.processInfo.environment
            // 调试钩子：KUROCALC_AUTOCALC=1 时自动选第一个角色并算一次
            if env["KUROCALC_AUTOCALC"] == "1", selection == nil {
                selection = model.ownedRoles.first
            }
            // KUROCALC_AUTOPLAN=1 时自动往清单塞 3 个角色并打开清单面板
            if env["KUROCALC_AUTOPLAN"] == "1", model.plan.isEmpty {
                for role in model.ownedRoles.prefix(3) {
                    let status = model.statuses[role.roleId]
                    let level = status?.roleLevel ?? model.ownedLevels[role.roleId] ?? 1
                    let pairs = RoleStatus.skillSlots.map { slot in
                        let start = status?.level(of: slot) ?? 1
                        return SkillPair(startLevel: start, endLevel: max(10, start))
                    }
                    model.addToPlan(PlanEntry(
                        roleId: role.roleId,
                        roleName: role.roleName,
                        iconUrl: role.roleIconUrl,
                        fromLevel: level,
                        toLevel: 90,
                        skillPairs: pairs,
                        weaponId: nil,
                        weaponFrom: 1,
                        weaponTo: 90
                    ))
                }
                showPlan = true
            }
        }
        // 回到前台时如果数据超过 5 分钟就补一次刷新（新角色、新素材会自动出现）
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            Task { await model.refreshIfStale() }
        }
        // 应用一直开着时每 10 分钟自动补刷新
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(600))
                guard !Task.isCancelled else { break }
                await model.refreshIfStale(maxAge: 300, forceServer: false)
            }
        }
        .overlay(alignment: .top) {
            if model.isLoading {
                ProgressView("拉取账号数据…")
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.regularMaterial, in: Capsule())
                    .padding(.top, 12)
            }
        }
        .alert("出错了", isPresented: $model.hasError) {
            Button("知道了") {}
        } message: {
            Text(model.errorMessage ?? "")
        }
    }
}

#Preview {
    ContentView()
        .environment(AppModel())
}
