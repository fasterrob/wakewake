import SwiftUI
import ServiceManagement

// MARK: - UI

struct ToggleCard: View {
    let icon: String
    let title: String
    let subtitle: String
    let command: String
    @Binding var isOn: Bool
    let tint: Color

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.system(size: 22, weight: .medium))
                .foregroundStyle(isOn ? tint : .secondary)
                .frame(width: 44, height: 44)
                .background(RoundedRectangle(cornerRadius: 10).fill((isOn ? tint : Color.secondary).opacity(0.15)))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                Text(command).font(.caption.monospaced()).foregroundStyle(.tertiary)
            }
            Spacer()
            Toggle("", isOn: $isOn).toggleStyle(.switch).labelsHidden()
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.primary.opacity(0.08)))
    }
}

struct ContentView: View {
    @ObservedObject var state: WakeState

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: statusIcon)
                    .font(.system(size: 30))
                    .foregroundStyle(.orange)
                VStack(alignment: .leading) {
                    Text("WakeWake").font(.title2.bold())
                    Text(statusText).foregroundStyle(.secondary)
                }
                Spacer()
                Button { state.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.borderless).help("รีเฟรชสถานะ")
            }

            ToggleCard(
                icon: "bolt.fill",
                title: "Disable Sleep",
                subtitle: "ปิดฝาแล้วเครื่องไม่หลับ (ทั้งระบบ)",
                command: "sudo pmset -a disablesleep \(state.sleepDisabled ? 1 : 0)",
                isOn: Binding(get: { state.sleepDisabled }, set: { state.setSleepDisabled($0) }),
                tint: .green)

            ToggleCard(
                icon: "display",
                title: "Keep Display Awake",
                subtitle: "จอไม่ดับ จนกว่าจะปิดหรือออกจากแอป",
                command: "caffeinate -d",
                isOn: Binding(get: { state.caffeinateOn }, set: { state.setCaffeinate($0) }),
                tint: .orange)

            Divider()

            permissionSection

            Divider()

            loginSection

            if let msg = state.message {
                Label(msg, systemImage: "exclamationmark.triangle.fill")
                    .font(.callout).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private var loginSection: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "power.circle")
                .font(.system(size: 22))
                .foregroundStyle(state.launchAtLogin ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text("เปิดเองตอน login").font(.headline)
                if state.loginNeedsApproval {
                    Text("macOS ยังไม่อนุญาต — เปิด System Settings › Login Items แล้วเปิด WakeWake")
                        .font(.subheadline).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    Button("เปิด Login Items") { SMAppService.openSystemSettingsLoginItems() }
                        .buttonStyle(.link)
                } else {
                    Text("WakeWake จะอยู่บน menu bar ทันทีที่เข้าเครื่อง")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Toggle("", isOn: Binding(get: { state.launchAtLogin }, set: { state.setLaunchAtLogin($0) }))
                .toggleStyle(.switch).labelsHidden()
        }
    }

    private var permissionSection: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: state.permissionGranted ? "checkmark.shield.fill" : "lock.shield")
                .font(.system(size: 22))
                .foregroundStyle(state.permissionGranted ? .green : .secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(state.permissionGranted ? "ได้รับสิทธิ์แล้ว" : "ยังไม่ได้ให้สิทธิ์").font(.headline)
                Text(state.permissionGranted
                     ? "เปิด/ปิด Disable Sleep ได้ทันทีโดยไม่ต้องใส่รหัสผ่าน"
                     : "ตอนนี้ต้องใส่รหัสผ่านทุกครั้งที่สลับ Disable Sleep ให้สิทธิ์ครั้งเดียวเพื่อไม่ต้องใส่อีก")
                    .font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("อนุญาตเฉพาะคำสั่ง pmset -a disablesleep 0/1 เท่านั้น")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            Spacer()
            if state.permissionGranted {
                Button("Revoke") { state.revokePermission() }
            } else {
                Button("Grant Permission") { state.grantPermission() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var statusIcon: String {
        switch (state.sleepDisabled, state.caffeinateOn) {
        case (true, true): return "bolt.circle.fill"
        case (true, false): return "bolt.fill"
        case (false, true): return "cup.and.saucer.fill"
        default: return "cup.and.saucer"
        }
    }

    private var statusText: String {
        switch (state.sleepDisabled, state.caffeinateOn) {
        case (true, true): return "ไม่หลับ + จอไม่ดับ"
        case (true, false): return "เครื่องไม่หลับ"
        case (false, true): return "จอไม่ดับ"
        default: return "ปกติ — เครื่องหลับได้ตามเดิม"
        }
    }
}
