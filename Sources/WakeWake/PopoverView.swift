import SwiftUI

// MARK: - Menu bar popover

struct PopoverRow: View {
    let icon: String
    let title: String
    let subtitle: String
    let tint: Color
    @Binding var isOn: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(isOn ? .white : .secondary)
                .frame(width: 30, height: 30)
                .background(Circle().fill(isOn ? tint : Color.secondary.opacity(0.15)))
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13, weight: .medium))
                Text(subtitle).font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("", isOn: $isOn).toggleStyle(.switch).controlSize(.small).labelsHidden()
        }
    }
}

struct PopoverView: View {
    @ObservedObject var state: WakeState
    let openMain: () -> Void
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("WakeWake").font(.system(size: 14, weight: .bold))
                Spacer()
                Text(statusText)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(isActive ? Color.green.opacity(0.2) : Color.secondary.opacity(0.15)))
                    .foregroundStyle(isActive ? .green : .secondary)
            }

            PopoverRow(icon: "bolt.fill", title: "Disable Sleep", subtitle: "ปิดฝาแล้วเครื่องไม่หลับ", tint: .green,
                       isOn: Binding(get: { state.sleepDisabled }, set: { state.setSleepDisabled($0) }))
            PopoverRow(icon: "display", title: "Keep Display Awake", subtitle: "จอไม่ดับ (caffeinate -d)", tint: .orange,
                       isOn: Binding(get: { state.caffeinateOn }, set: { state.setCaffeinate($0) }))

            if !state.permissionGranted {
                Label("ยังไม่ได้ให้สิทธิ์ — จะถามรหัสผ่านทุกครั้ง", systemImage: "lock.shield")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            if let msg = state.message {
                Label(msg, systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 11)).foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            HStack {
                Button(action: openMain) {
                    Label("เปิดหน้าหลัก", systemImage: "macwindow")
                }
                Spacer()
                Button(action: quit) {
                    Label("Quit", systemImage: "power")
                }
            }
            .buttonStyle(.borderless)
            .font(.system(size: 12))
        }
        .padding(14)
        .frame(width: 290)
    }

    private var isActive: Bool { state.sleepDisabled || state.caffeinateOn }
    private var statusText: String {
        switch (state.sleepDisabled, state.caffeinateOn) {
        case (true, true): return "ไม่หลับ + จอไม่ดับ"
        case (true, false): return "ไม่หลับ"
        case (false, true): return "จอไม่ดับ"
        default: return "ปกติ"
        }
    }
}
