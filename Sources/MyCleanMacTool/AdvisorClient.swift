import Darwin
import Foundation

/// Uses an existing subscription login. Discovery never launches a process.
enum AdvisorClient: String, CaseIterable, Identifiable, Sendable {
  case codex

  var id: String { rawValue }
  var title: String { "Codex" }
  var available: Bool { executable != nil }

  private var executable: URL? {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let directories = [
      home.appendingPathComponent(".local/bin"),
      URL(fileURLWithPath: "/opt/homebrew/bin"), URL(fileURLWithPath: "/usr/local/bin"),
      URL(fileURLWithPath: "/Applications/Codex.app/Contents/Resources"),
    ]
    return findExecutable(in: directories)
  }

  func findExecutable(in directories: [URL]) -> URL? {
    AdvisorProcess.findExecutable(named: rawValue, in: directories)
  }

  func ask(_ prompt: String) async throws -> String {
    guard let executable else { throw Failure.missing(title) }
    return try await ask(prompt, executable: executable, timeout: .seconds(90))
  }

  func ask(_ prompt: String, executable: URL, timeout: Duration) async throws -> String {
    try await AdvisorProcess(
      title: title, loginArguments: loginArguments, requestArguments: requestArguments,
      loginOnStandardError: true, extraEnvironment: [:]
    ).ask(prompt, executable: executable, timeout: timeout, accepts: hasSubscriptionLogin)
  }

  private var loginArguments: [String] { ["login", "status"] }

  private func hasSubscriptionLogin(_ data: Data) -> Bool {
    String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
      == "Logged in using ChatGPT"
  }

  private var requestArguments: [String] {
    let disabled = [
      "shell_tool", "unified_exec", "shell_snapshot", "apps", "hooks", "plugins", "memories",
      "multi_agent", "multi_agent_v2", "browser_use", "computer_use", "image_generation",
      "view_image", "code_mode_host", "goals", "skill_mcp_dependency_install",
    ]
    return [
      "--no-daemon", "exec", "--ephemeral", "--ignore-user-config", "--skip-git-repo-check",
      "--strict-config", "-s", "read-only", "-c", "approval_policy=\"never\"",
      "-c", "web_search=\"disabled\"", "-c", "project_doc_max_bytes=0",
      "-c", "include_environment_context=false", "-c", "skills.include_instructions=false",
      "-c", "skills.bundled.enabled=false", "-c", "tools.update_plan.enabled=false",
      "--enable", "skip_host_skill_discovery", "--color", "never",
    ] + disabled.flatMap { ["--disable", $0] } + ["-"]
  }

  enum Failure: LocalizedError, Equatable {
    case missing(String)
    case login(String)
    case response(String)
    case size, timeout

    var errorDescription: String? {
      switch self {
      case .missing(let title): "Nie można uruchomić \(title). Sprawdź instalację."
      case .login(let title):
        "Nie udało się potwierdzić logowania w \(title). Zaloguj się na konto w tym narzędziu."
      case .response(let title):
        "Brak odpowiedzi z \(title). Sprawdź połączenie i wersję narzędzia."
      case .size: "Wiadomość przekracza limit rozmiaru."
      case .timeout: "Minął czas oczekiwania na odpowiedź. Spróbuj ponownie."
      }
    }
  }
}

/// Shared one-shot transport. No inherited keys, shell interpolation or working project.
struct AdvisorProcess: Sendable {
  private typealias Failure = AdvisorClient.Failure
  let title: String
  let loginArguments: [String]
  let requestArguments: [String]
  let loginOnStandardError: Bool
  let extraEnvironment: [String: String]

  static func findExecutable(named name: String, in directories: [URL]) -> URL? {
    directories.lazy.map { $0.appendingPathComponent(name).resolvingSymlinksInPath() }
      .first { url in
        FileManager.default.isExecutableFile(atPath: url.path)
          && (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
      }
  }

  func ask(_ prompt: String, executable: URL, timeout: Duration, accepts: (Data) -> Bool)
    async throws -> String
  {
    try Task.checkCancellation()
    guard !prompt.isEmpty, prompt.utf8.count <= 8192 else { throw Failure.size }
    let status = try await run(executable, input: nil, timeout: min(timeout, .seconds(10)))
    guard let status, accepts(status) else { throw Failure.login(title) }

    guard let output = try await run(executable, input: prompt, timeout: timeout),
      let text = String(data: output, encoding: .utf8)?.trimmingCharacters(
        in: .whitespacesAndNewlines),
      !text.isEmpty
    else { throw Failure.response(title) }
    return text
  }

  private func run(_ executable: URL, input: String?, timeout: Duration) async throws -> Data? {
    try Task.checkCancellation()
    let files = FileManager.default
    let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    do {
      try files.createDirectory(
        at: directory, withIntermediateDirectories: false,
        attributes: [.posixPermissions: 0o700])
    } catch { throw Failure.response(title) }
    defer { try? files.removeItem(at: directory) }

    let process = Process()
    process.executableURL = executable
    process.currentDirectoryURL = directory
    process.environment = [
      "PATH": "/usr/bin:/bin:/usr/sbin:/sbin:/opt/homebrew/bin:/usr/local/bin",
      "HOME": files.homeDirectoryForCurrentUser.path,
      "LANG": "en_US.UTF-8", "TMPDIR": files.temporaryDirectory.path,
    ]
    process.environment?.merge(extraEnvironment) { _, value in value }
    process.arguments = input == nil ? loginArguments : requestArguments

    // Prefill a bounded, nonblocking pipe before launch. The prompt never touches argv or a file.
    let stdin = Pipe()
    let stdout = Pipe()
    let writer = stdin.fileHandleForWriting.fileDescriptor
    let reader = stdout.fileHandleForReading.fileDescriptor
    guard fcntl(writer, F_SETFL, O_NONBLOCK) == 0, fcntl(reader, F_SETFL, O_NONBLOCK) == 0
    else { throw Failure.response(title) }
    if let input {
      let bytes = Data(input.utf8)
      guard bytes.withUnsafeBytes({ Darwin.write(writer, $0.baseAddress, $0.count) }) == bytes.count
      else { throw Failure.size }
    }
    stdin.fileHandleForWriting.closeFile()
    process.standardInput = stdin
    process.standardOutput = stdout
    // Codex writes its login confirmation to stderr. Never expose diagnostics as an answer.
    process.standardError = input == nil && loginOnStandardError ? stdout : FileHandle.nullDevice
    do { try process.run() } catch { throw Failure.missing(title) }
    defer {
      if process.isRunning { kill(process.processIdentifier, SIGKILL) }
    }

    let deadline = ContinuousClock.now.advanced(by: timeout)
    var output = Data()
    var buffer = [UInt8](repeating: 0, count: 4096)
    while true {
      try Task.checkCancellation()
      guard ContinuousClock.now < deadline else { throw Failure.timeout }
      let count = Darwin.read(reader, &buffer, buffer.count)
      if count > 0 {
        guard output.count + count <= 32_768 else { throw Failure.size }
        output.append(buffer, count: count)
      } else {
        if count == 0 && !process.isRunning {
          return process.terminationStatus == 0 ? output : nil
        }
        if count < 0 && errno != EAGAIN && errno != EINTR { throw Failure.response(title) }
        try await Task.sleep(for: .milliseconds(25))
      }
    }
  }
}
