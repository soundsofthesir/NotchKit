import Foundation
import os

/// Shared helper for synchronous shell commands with a deadline.
///
/// Why this exists: many widget managers run shell commands like `networksetup`,
/// `git`, `docker ps`, `kubectl get` on repeating timers, so this runs thousands
/// of times over a long session. Two properties therefore matter:
///
/// 1. **No hang.** Without a timeout, a stuck child pins the caller's thread
///    forever — `waitUntilExit()` never returns. We enforce a hard deadline and
///    escalate SIGTERM → SIGKILL.
/// 2. **No leaks, no races.** stdout/stderr are drained to EOF on dedicated
///    background threads. Reading on separate threads avoids the classic 64KB
///    pipe-buffer deadlock, and using a plain blocking read instead of a
///    `readabilityHandler` means (a) no dispatch source is left installed on the
///    pipe's file descriptor to leak it, and (b) the collected bytes are read
///    only *after* the reader threads join, so no `Data` buffer is ever mutated
///    on one thread while being read on another.
enum Shell {

    struct Result {
        let output: String
        let exit: Int32
        let timedOut: Bool
    }

    /// Run `/bin/sh -c <command>` with a deadline.
    /// - Parameter command: Shell-escaped command string.
    /// - Parameter timeout: Seconds before the process is force-killed. Default 10s.
    static func run(_ command: String, timeout: TimeInterval = 10) -> Result {
        run(executable: "/bin/sh", args: ["-c", command], timeout: timeout)
    }

    /// Run an executable directly. Prefer this when you can avoid invoking a shell.
    static func run(executable: String, args: [String], timeout: TimeInterval = 10) -> Result {
        let task = Process()
        task.executableURL = URL(fileURLWithPath: executable)
        task.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        task.standardOutput = outPipe
        task.standardError = errPipe

        do {
            try task.run()
        } catch {
            Logger.app.error("Shell.run failed to spawn \(executable): \(error.localizedDescription)")
            return Result(output: "", exit: -1, timedOut: false)
        }

        // Drain both pipes concurrently, each on its own thread. `readDataToEndOfFile`
        // blocks until the write end closes (which happens when the child exits or is
        // killed), so these reads always terminate — they can never hang the caller.
        // No readabilityHandler is installed, so there is no dispatch source to strand
        // the pipe's file descriptor after the call returns.
        let readers = DispatchGroup()
        let stdout = OutputBox()

        readers.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stdout.data = outPipe.fileHandleForReading.readDataToEndOfFile()
            readers.leave()
        }

        readers.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            _ = errPipe.fileHandleForReading.readDataToEndOfFile()  // drained to avoid blocking, then discarded
            readers.leave()
        }

        // Kill the child if it outlives the deadline. `timedOut` is read back on the
        // calling thread after `cancel()`, which does not guarantee the work item is
        // not mid-flight — so guard the flag with a lock.
        let timedOut = AtomicFlag()
        let deadlineWork = DispatchWorkItem {
            guard task.isRunning else { return }
            timedOut.value = true
            task.terminate()  // SIGTERM
            // SIGTERM may be ignored; follow up with SIGKILL after a grace period.
            DispatchQueue.global().asyncAfter(deadline: .now() + 1) {
                if task.isRunning { kill(task.processIdentifier, SIGKILL) }
            }
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: deadlineWork)

        task.waitUntilExit()
        deadlineWork.cancel()

        // Wait for the drain threads to consume anything still buffered after the
        // child exited. The DispatchGroup barrier also makes each reader's write to
        // `stdout.data` visible here without further synchronization.
        readers.wait()

        let output = String(data: stdout.data, encoding: .utf8) ?? ""
        return Result(output: output, exit: task.terminationStatus, timedOut: timedOut.value)
    }
}

/// One-shot carrier for a reader thread's output. Written by exactly one thread
/// before it leaves the `DispatchGroup`, and read only after `wait()` returns.
private final class OutputBox {
    var data = Data()
}

/// Minimal thread-safe boolean for the deadline flag, which is written from the
/// deadline queue and read from the calling thread.
private final class AtomicFlag {
    private let lock = NSLock()
    private var storage = false
    var value: Bool {
        get { lock.lock(); defer { lock.unlock() }; return storage }
        set { lock.lock(); defer { lock.unlock() }; storage = newValue }
    }
}
