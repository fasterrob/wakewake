import AppKit

// MARK: - Shell helpers

@discardableResult
func shell(_ path: String, _ args: [String]) -> (status: Int32, out: String) {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: path)
    p.arguments = args
    let pipe = Pipe()
    p.standardOutput = pipe
    p.standardError = Pipe()
    guard (try? p.run()) != nil else { return (-1, "") }
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    p.waitUntilExit()
    return (p.terminationStatus, String(decoding: data, as: UTF8.self))
}

/// Runs a shell command as root via the standard macOS admin password dialog.
/// Returns nil on success, or an error message. Cancel returns "cancelled".
func runAsAdmin(_ command: String, prompt: String) -> String? {
    let escaped = command.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    let src = "do shell script \"\(escaped)\" with prompt \"\(prompt)\" with administrator privileges"
    var err: NSDictionary?
    NSAppleScript(source: src)?.executeAndReturnError(&err)
    guard let err else { return nil }
    if (err[NSAppleScript.errorNumber] as? Int) == -128 { return "cancelled" }
    return "\(err[NSAppleScript.errorMessage] ?? err)"
}
