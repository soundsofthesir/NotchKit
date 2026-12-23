import XCTest
@testable import NotchKit

/// Runs the hotspot daemon's password functions in bash, with the phone and
/// the keychain replaced by stubs. Each keychain read shows the user a prompt,
/// so the daemon must read it at most once per run, and never once it has a
/// password saved.
final class HotspotDaemonScriptTests: XCTestCase {

    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("HotspotDaemonScriptTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testReadsKeychainOnceWhenNoOtherPasswordIsKnown() throws {
        let output = try run("""
            pick_password; echo "$pw"
            KEYCHAIN=""; known_pw=""
            for i in 1 2 3 4 5; do pick_password; done
            echo "[$pw]"; keychain_reads
            """)
        XCTAssertEqual(output, ["kc-pass", "[]", "1"])
    }

    func testPhonePasswordComesFirstWithThreeJoinTries() throws {
        let output = try run("""
            PHONE=phone-pass; pick_password
            echo "$pw $tries"; keychain_reads
            """)
        XCTAssertEqual(output, ["phone-pass 3", "0"])
    }

    func testSavedPasswordSurvivesRestartWithoutKeychain() throws {
        let output = try run("""
            remember_password phone-pass
            keychain_read=0; known_pw=$(saved_password)
            pick_password; echo "$pw"; keychain_reads
            stat -f %Lp "$PWFILE"
            """)
        XCTAssertEqual(output, ["phone-pass", "0", "600"])
    }

    func testNewPasswordReplacesSavedOne() throws {
        let output = try run("""
            remember_password old-pass; remember_password new-pass
            saved_password; echo
            """)
        XCTAssertEqual(output, ["new-pass"])
    }

    func testOverrideBeatsSavedPassword() throws {
        let output = try run("""
            remember_password saved-pass
            PW_OVERRIDE=override; pick_password; echo "$pw"
            """)
        XCTAssertEqual(output, ["override"])
    }

    func testSavedPasswordIsIgnoredForAnotherSSID() throws {
        let output = try run("""
            remember_password saved-pass
            SSID="Other phone"; echo "[$(saved_password)]"
            """)
        XCTAssertEqual(output, ["[]"])
    }

    func testJoinWithoutPasswordReportsIt() throws {
        let output = try run(#"join en0 """#)
        XCTAssertEqual(output, ["No password for 'Max's iphone'"])
    }

    // MARK: - Helpers

    /// Loads the daemon's functions without starting its loop, stubs the
    /// phone and the keychain, runs `body`, and returns its output lines.
    private func run(_ body: String) throws -> [String] {
        let source = HotspotDaemonScript.source
        XCTAssertTrue(source.hasSuffix("\nmain"), "The script should end by calling main")
        let functions = String(source.dropLast("main".count))
        let library = directory.appendingPathComponent("auto-hotspot.sh")
        try functions.write(to: library, atomically: true, encoding: .utf8)

        let harness = """
            source "$1" "Max's iphone" /nonexistent
            TMP="$2"
            STATEDIR="$TMP/state"; PWFILE="$STATEDIR/hotspot-password"
            # The real check wants a root-owned directory.
            prepare_state() { mkdir -p "$STATEDIR" && chmod 700 "$STATEDIR"; }
            PHONE=""; KEYCHAIN="kc-pass"
            wake_hotspot() { [ -n "$PHONE" ] && printf '%s' "$PHONE"; }
            keychain_password() { echo read >> "$TMP/reads"; printf '%s' "$KEYCHAIN"; }
            keychain_reads() { if [ -f "$TMP/reads" ]; then wc -l < "$TMP/reads" | tr -d ' '; else echo 0; fi; }
            keychain_read=0; known_pw=$(saved_password)
            \(body)
            """

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/bash")
        process.arguments = ["-c", harness, "harness", library.path, directory.path]
        let stdout = Pipe()
        process.standardOutput = stdout
        try process.run()
        let data = stdout.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        XCTAssertEqual(process.terminationStatus, 0)
        // Every line ends in a newline, so the last piece is empty.
        let lines = String(decoding: data, as: UTF8.self)
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
        return Array(lines.dropLast())
    }
}
