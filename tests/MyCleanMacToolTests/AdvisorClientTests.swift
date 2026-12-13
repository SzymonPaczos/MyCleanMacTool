import XCTest

@testable import MyCleanMacTool

final class AdvisorClientTests: XCTestCase {
  private let client = AdvisorClient.codex

  // All process tests use a throwaway stand-in. Never look up or launch an installed CLI.
  private func fixture(
    login: String = "echo 'Logged in using ChatGPT' >&2",
    request: String = "cat"
  ) throws -> URL {
    let files = FileManager.default
    let folder = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try files.createDirectory(at: folder, withIntermediateDirectories: false)
    addTeardownBlock { try? files.removeItem(at: folder) }
    let file = folder.appendingPathComponent("fake")
    let script = """
      #!/bin/sh
      set -eu
      if [ "$*" = "login status" ]; then
        [ -z "$(cat)" ] || exit 1
        \(login)
        exit 0
      fi
      pwd -P > "$0.start"
      mv "$0.start" "$0.cwd"
      \(request)
      """
    try script.write(to: file, atomically: true, encoding: .utf8)
    try files.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
    return file
  }

  func testDiscoveryAcceptsExecutableSymlinkAndRejectsDirectoryOrBrokenLink() throws {
    let binary = try fixture()
    let folder = binary.deletingLastPathComponent()
    let link = folder.appendingPathComponent("codex")
    let files = FileManager.default
    try files.createSymbolicLink(at: link, withDestinationURL: binary)
    XCTAssertEqual(client.findExecutable(in: [folder])?.path, binary.resolvingSymlinksInPath().path)
    try files.removeItem(at: binary)
    XCTAssertNil(client.findExecutable(in: [folder]))
    try files.createDirectory(at: binary, withIntermediateDirectories: false)
    XCTAssertNil(client.findExecutable(in: [folder]))
  }

  func testReportOnlyOverStdinInPrivateDirectoryWithRestrictedFlags() async throws {
    let binary = try fixture(
      request: """
        [ -z "$(ls -A)" ]
        [ -z "${OPENAI_API_KEY-}${CODEX_HOME-}${ANTHROPIC_API_KEY-}${SSH_AUTH_SOCK-}" ]
        printf '%s\\n' "$@" > "$0.flags"
        echo 'private diagnostics' >&2
        cat
        """)
    let message = "Dysk 79%\n$HOME $(echo hidden) --dangerous"
    let answer = try await client.ask(message, executable: binary, timeout: .seconds(5))
    XCTAssertEqual(answer, message)
    let flags = try String(contentsOf: binary.appendingPathExtension("flags"), encoding: .utf8)
      .components(separatedBy: "\n").joined(separator: " ")
    XCTAssertFalse(flags.contains("hidden"))
    for flag in [
      "--no-daemon exec", "--ephemeral", "--ignore-user-config", "--skip-git-repo-check",
      "--strict-config", "-s read-only", "approval_policy=\"never\"", "web_search=\"disabled\"",
      "--disable shell_tool", "--disable unified_exec", "--disable apps", "--disable hooks",
      "--disable plugins", "--disable multi_agent", "--disable computer_use",
      "--enable skip_host_skill_discovery", "include_environment_context=false",
      "skills.include_instructions=false", "tools.update_plan.enabled=false",
    ] {
      XCTAssertTrue(flags.contains(flag), flag)
    }
    try assertDirectoryRemoved(binary)
  }

  func testUnavailableExecutableFailsBeforeSending() async throws {
    let binary = try fixture()
    try FileManager.default.removeItem(at: binary)
    await assertFailure(.missing(client.title), binary)
  }

  func testWrongAccountOrFailedStatusDoesNotStartRequest() async throws {
    for login in [
      "echo 'Logged in using an API key'", "echo 'Logged in using ChatGPT' >&2; exit 1",
      "echo 'unknown'",
    ] {
      let binary = try fixture(login: login)
      await assertFailure(.login(client.title), binary)
      XCTAssertFalse(FileManager.default.fileExists(atPath: binary.path + ".cwd"))
    }
  }

  func testFailureDoesNotReturnDiagnosticsOrPartialOutput() async throws {
    for request in ["echo 'secret'; exit 1", "echo 'secret' >&2"] {
      let binary = try fixture(request: request)
      await assertFailure(.response(client.title), binary)
      try assertDirectoryRemoved(binary)
    }
  }

  func testSizeLimitsBeforeLaunchAndWhileReading() async throws {
    let binary = try fixture(request: "head -c 65536 /dev/zero")
    await assertFailure(.size, binary, prompt: String(repeating: "ą", count: 5000))
    XCTAssertFalse(FileManager.default.fileExists(atPath: binary.path + ".cwd"))
    await assertFailure(.size, binary)
    try assertDirectoryRemoved(binary)
  }

  func testTimeoutAndCleanup() async throws {
    let binary = try fixture(request: "exec sleep 20")
    await assertFailure(.timeout, binary, timeout: .seconds(1))
    try assertDirectoryRemoved(binary)
  }

  func testCancellationAndCleanup() async throws {
    let binary = try fixture(request: "exec sleep 20")
    let task = Task { try await client.ask("test", executable: binary, timeout: .seconds(10)) }
    for _ in 0..<200 {
      if FileManager.default.fileExists(atPath: binary.path + ".cwd") { break }
      try await Task.sleep(for: .milliseconds(10))
    }
    task.cancel()
    do {
      _ = try await task.value
      XCTFail("Unexpected reply")
    } catch is CancellationError {}
    try assertDirectoryRemoved(binary)
  }

  private func assertFailure(
    _ expected: AdvisorClient.Failure, _ binary: URL, prompt: String = "test",
    timeout: Duration = .seconds(5), file: StaticString = #filePath, line: UInt = #line
  ) async {
    do {
      _ = try await client.ask(prompt, executable: binary, timeout: timeout)
      XCTFail("Unexpected reply", file: file, line: line)
    } catch {
      XCTAssertEqual(error as? AdvisorClient.Failure, expected, file: file, line: line)
    }
  }

  private func assertDirectoryRemoved(_ binary: URL) throws {
    let directory = try String(contentsOf: binary.appendingPathExtension("cwd"), encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    XCTAssertFalse(directory.isEmpty)
    XCTAssertFalse(FileManager.default.fileExists(atPath: directory))
  }
}
