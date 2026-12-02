import AppKit
import Combine
import ServiceManagement

// MARK: - State

final class WakeState: ObservableObject {
    static let sudoersPath = "/etc/sudoers.d/wakewake"
    static let pmset = "/usr/bin/pmset"

    @Published var sleepDisabled = false
    @Published var caffeinateOn = false
    @Published var permissionGranted = false
    @Published var busy = false
    @Published var message: String?

    private var caffeinate: Process?

    @Published var launchAtLogin = false
    @Published var loginNeedsApproval = false

    init() {
        // Turn on "open at login" the first time the app runs; after that respect the user's choice.
        if !UserDefaults.standard.bool(forKey: "didSetupLoginItem") {
            UserDefaults.standard.set(true, forKey: "didSetupLoginItem")
            try? SMAppService.mainApp.register()
        }
        refresh()
    }

    func setLaunchAtLogin(_ on: Bool) {
        message = nil
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            message = "ตั้งค่าเปิดตอน login ไม่สำเร็จ: \(error.localizedDescription)"
        }
        refresh()
    }

    func refresh() {
        let out = shell(Self.pmset, ["-g"]).out
        sleepDisabled = out.split(separator: "\n")
            .first { $0.contains("SleepDisabled") }?
            .trimmingCharacters(in: .whitespaces).hasSuffix("1") ?? false
        caffeinateOn = caffeinate?.isRunning == true
        // -n: never prompt. Succeeds only if our NOPASSWD rule is installed.
        permissionGranted = shell("/usr/bin/sudo", ["-n", "-l", Self.pmset, "-a", "disablesleep", "1"]).status == 0
        let loginStatus = SMAppService.mainApp.status
        launchAtLogin = loginStatus == .enabled || loginStatus == .requiresApproval
        loginNeedsApproval = loginStatus == .requiresApproval
    }

    // MARK: disablesleep

    func setSleepDisabled(_ on: Bool) {
        let v = on ? "1" : "0"
        message = nil
        if permissionGranted {
            let r = shell("/usr/bin/sudo", ["-n", Self.pmset, "-a", "disablesleep", v])
            if r.status != 0 { message = "pmset ล้มเหลว (status \(r.status))" }
        } else if let err = runAsAdmin("\(Self.pmset) -a disablesleep \(v)",
                                       prompt: "WakeWake ต้องการเปลี่ยนค่า disablesleep") {
            if err != "cancelled" { message = err }
        }
        refresh()
    }

    // MARK: caffeinate -d

    func setCaffeinate(_ on: Bool) {
        if on, caffeinate?.isRunning != true {
            let p = Process()
            p.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            // -w <pid>: caffeinate exits automatically if this app quits or crashes
            p.arguments = ["-d", "-w", String(ProcessInfo.processInfo.processIdentifier)]
            p.terminationHandler = { [weak self] _ in DispatchQueue.main.async { self?.refresh() } }
            try? p.run()
            caffeinate = p
        } else if !on {
            caffeinate?.terminate()
            caffeinate?.waitUntilExit()
            caffeinate = nil
        }
        refresh()
    }

    func stopCaffeinate() { caffeinate?.terminate() }

    // MARK: Permission (sudoers rule limited to exactly these two commands)

    func grantPermission() {
        message = nil
        let user = NSUserName()
        let rule = "\(user) ALL=(root) NOPASSWD: \(Self.pmset) -a disablesleep 0, \(Self.pmset) -a disablesleep 1\n"
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("wakewake.sudoers")
        do { try rule.write(to: tmp, atomically: true, encoding: .utf8) }
        catch { message = "เขียนไฟล์ชั่วคราวไม่ได้: \(error.localizedDescription)"; return }
        defer { try? FileManager.default.removeItem(at: tmp) }

        // visudo validates syntax first so a bad file can never break sudo
        let cmd = "/usr/sbin/visudo -cf '\(tmp.path)' && /usr/bin/install -m 0440 -o root -g wheel '\(tmp.path)' \(Self.sudoersPath)"
        if let err = runAsAdmin(cmd, prompt: "WakeWake ขอสิทธิ์เปลี่ยนค่า disablesleep ได้โดยไม่ต้องใส่รหัสผ่านอีก") {
            if err != "cancelled" { message = err }
        }
        refresh()
        if !permissionGranted && message == nil {
            message = "ติดตั้งแล้วแต่ sudo ยังไม่ยอมรับกฎ — ตรวจว่า /etc/sudoers มี #includedir /private/etc/sudoers.d"
        }
    }

    func revokePermission() {
        message = nil
        if let err = runAsAdmin("/bin/rm -f \(Self.sudoersPath)", prompt: "WakeWake ต้องการลบสิทธิ์ที่เคยให้ไว้") {
            if err != "cancelled" { message = err }
        }
        shell("/usr/bin/sudo", ["-K"]) // drop cached sudo credentials
        refresh()
    }
}
