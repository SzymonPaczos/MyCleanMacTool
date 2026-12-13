import XCTest

@testable import MyCleanMacTool

final class ClaudeReviewClientTests: XCTestCase {
  private let accepted =
    #"{"loggedIn":true,"authMethod":"claude.ai","apiProvider":"firstParty","forcedLoginMethod":"claudeai","subscriptionType":"pro"}"#

  private func fixture(status: String, request: String = "cat", exit: Int = 0) throws -> URL {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: false)
    addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
    let file = dir.appendingPathComponent("fake")
    let script = """
      #!/bin/sh
      set -eu
      [ -z "$(ls -A)" ]
      [ -z "${ANTHROPIC_API_KEY-}${ANTHROPIC_AUTH_TOKEN-}${CLAUDE_CODE_OAUTH_TOKEN-}${OPENAI_API_KEY-}${SSH_AUTH_SOCK-}" ]
      [ "$CLAUDE_CODE_SAFE_MODE" = "1" ]
      [ "$CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC" = "1" ]
      [ -n "$USER" ] && [ -n "$LOGNAME" ]
      echo 'private diagnostics' >&2
      case "$*" in
        *'auth status --json')
          [ -z "$(cat)" ] || exit 1
          printf '%s\\n' "$@" > "$0.login"
          echo '\(status)'
          exit \(exit)
          ;;
      esac
      printf '%s\\n' "$@" > "$0.request"
      pwd -P > "$0.cwd"
      \(request)
      """
    try script.write(to: file, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: file.path)
    return file
  }

  private func ask(_ file: URL, prompt: String = "test", policies: [String] = []) async throws
    -> String
  {
    try await ClaudeReviewClient.ask(
      prompt, executable: file, timeout: .seconds(5), policies: policies)
  }

  func testIsolatedOneShotWithToolsDisabledAndNoScanProviderChange() async throws {
    XCTAssertEqual(AdvisorClient.allCases, [.codex])
    let file = try fixture(status: accepted)
    let message = "test-review\n$HOME $(echo hidden)"
    let value = try await ask(file, prompt: message)
    XCTAssertEqual(value, message)
    for name in ["login", "request"] {
      let flags = try String(contentsOf: file.appendingPathExtension(name), encoding: .utf8)
      for flag in [
        "--safe-mode", "--restricted", "--setting-sources\n\n", "--strict-mcp-config",
        "--no-chrome", "--disable-slash-commands", #""disableAllHooks":true"#,
        #""autoMemoryEnabled":false"#, #""forceLoginMethod":"claudeai""#,
      ] {
        XCTAssertTrue(flags.contains(flag), flag)
      }
      XCTAssertFalse(flags.contains("hidden"))
      if name == "request" {
        for flag in [
          "--print", "--tools\n\n", "--permission-mode\ndontAsk", "--permission-prompts\nnone",
          "--no-session-persistence", "--system-prompt\n", "--system-prompt-snapshot\noff",
        ] {
          XCTAssertTrue(flags.contains(flag), flag)
        }
      }
    }
    let cwd = try String(contentsOf: file.appendingPathExtension("cwd"), encoding: .utf8)
      .trimmingCharacters(in: .whitespacesAndNewlines)
    XCTAssertFalse(cwd.isEmpty)
    XCTAssertFalse(FileManager.default.fileExists(atPath: cwd))
  }

  func testRequiresPersonalSubscriptionAndExplicitClaudeLogin() async throws {
    for invalid in [
      "{}", "bad", accepted.replacingOccurrences(of: "true", with: "false"),
      accepted.replacingOccurrences(of: "claude.ai", with: "apiKey"),
      accepted.replacingOccurrences(of: "claudeai", with: "console"),
      accepted.replacingOccurrences(of: "firstParty", with: "bedrock"),
      accepted.replacingOccurrences(of: "pro", with: "team"),
      accepted.replacingOccurrences(of: "pro", with: "free"),
    ] {
      let file = try fixture(status: invalid)
      do {
        _ = try await ask(file)
        XCTFail("Unexpected request")
      } catch {
        XCTAssertEqual(error as? AdvisorClient.Failure, .login("Claude Code"))
      }
      XCTAssertFalse(FileManager.default.fileExists(atPath: file.path + ".request"))
    }
  }

  func testManagedPolicyBlocksEvenTheStatusCheck() async throws {
    let binary = try fixture(status: accepted)
    let link = binary.appendingPathExtension("policy")
    try FileManager.default.createSymbolicLink(atPath: link.path, withDestinationPath: "missing")
    for policy in [binary.path, link.path] {
      do {
        _ = try await ask(binary, policies: [policy])
        XCTFail("Unexpected request")
      } catch {
        XCTAssertFalse(FileManager.default.fileExists(atPath: binary.path + ".login"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: binary.path + ".request"))
      }
    }
  }

  func testFailedCommandsNeverYieldPartialDecisions() async throws {
    for code in [0, 1] {
      let binary = try fixture(
        status: accepted.replacingOccurrences(of: "pro", with: "max"),
        request: "echo ACCEPT; exit 1", exit: code)
      do {
        _ = try await ask(binary)
        XCTFail("Unexpected answer")
      } catch {
        XCTAssertEqual(
          error as? AdvisorClient.Failure,
          code == 0 ? .response("Claude Code") : .login("Claude Code"))
      }
      XCTAssertEqual(FileManager.default.fileExists(atPath: binary.path + ".request"), code == 0)
    }
  }
}
