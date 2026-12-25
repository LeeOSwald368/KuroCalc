import SwiftUI

struct SettingsView: View {
    @Environment(AppModel.self) private var model

    @State private var token = ""
    @State private var userId = ""
    @State private var roleId = ""
    @State private var serverId = ""
    @State private var devcode = ""
    @State private var ip = ""
    @State private var model_ = ""
    @State private var userAgent = ""
    @State private var version = "1.0.9"
    @State private var versioncode = 1090
    @State private var savedHint = ""

    var body: some View {
        Form {
            Section("账号") {
                TextField("token", text: $token)
                    .textFieldStyle(.roundedBorder)
                TextField("userId", text: $userId)
                TextField("游戏内 roleId", text: $roleId)
                TextField("serverId", text: $serverId)
            }
            Section("设备指纹（沿用库街区 App 的请求头）") {
                TextField("devcode", text: $devcode)
                TextField("ip", text: $ip)
                TextField("model", text: $model_)
                TextField("user-agent", text: $userAgent)
                TextField("version", text: $version)
                TextField("versioncode", value: $versioncode, format: .number)
            }
            Section {
                HStack {
                    Button("保存并刷新") {
                        save()
                    }
                    .buttonStyle(.borderedProminent)
                    if !savedHint.isEmpty {
                        Text(savedHint).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 560, height: 460)
        .task {
            loadFromModel()
        }
    }

    private func loadFromModel() {
        guard let config = model.config else { return }
        token = config.token
        userId = config.userId
        roleId = config.roleId
        serverId = config.serverId
        devcode = config.devcode
        ip = config.ip
        model_ = config.model
        userAgent = config.userAgent
        version = config.version
        versioncode = config.versioncode
    }

    private func save() {
        let config = KuroConfig(
            token: token.trimmingCharacters(in: .whitespacesAndNewlines),
            userId: userId.trimmingCharacters(in: .whitespacesAndNewlines),
            roleId: roleId.trimmingCharacters(in: .whitespacesAndNewlines),
            serverId: serverId.trimmingCharacters(in: .whitespacesAndNewlines),
            devcode: devcode,
            version: version,
            versioncode: versioncode,
            ip: ip,
            model: model_,
            userAgent: userAgent
        )
        model.saveConfig(config)
        savedHint = "已保存"
        Task {
            await model.refresh()
            savedHint = model.errorMessage == nil ? "已刷新" : "保存了，但刷新失败"
        }
    }
}
