import Darwin
import Foundation

/// Deliberately separate from the provider for ongoing scan analysis.
enum ClaudeReviewClient {
  private static let title = "Claude Code"
  private typealias Failure = AdvisorClient.Failure

  static func ask(_ prompt: String) async throws -> String {
    let home = FileManager.default.homeDirectoryForCurrentUser
    let directories = [
      home.appendingPathComponent(".local/bin"),
      URL(fileURLWithPath: "/opt/homebrew/bin"), URL(fileURLWithPath: "/usr/local/bin"),
    ]
    guard let executable = AdvisorProcess.findExecutable(named: "claude", in: directories) else {
      throw Failure.missing(title)
    }
    return try await ask(
      prompt, executable: executable, timeout: .seconds(90), policies: managedPolicies)
  }

  // Safe mode still honors administrator hooks and managed plugins. Refuse installations
  // with local policy files, and accept only personal subscription accounts below.
  private static var managedPolicies: [String] {
    [
      "/Library/Application Support/ClaudeCode/managed-settings.json",
      "/Library/Application Support/ClaudeCode/managed-settings.d",
      "/Library/Application Support/ClaudeCode/managed-mcp.json",
      "/Library/Managed Preferences/com.anthropic.claudecode.plist",
      "/Library/Managed Preferences/\(NSUserName())/com.anthropic.claudecode.plist",
    ]
  }

  static func ask(_ prompt: String, executable: URL, timeout: Duration, policies: [String])
    async throws -> String
  {
    guard
      policies.allSatisfy({ path in
        var info = stat()
        return lstat(path, &info) == -1 && errno == ENOENT
      })
    else { throw PolicyFailure() }

    // --bare does not support a subscription login. Require safe mode and the explicit
    // Claude.ai login restriction in both invocations, including the status probe.
    let common = [
      "--safe-mode", "--restricted", "--strict-mcp-config", "--setting-sources", "",
      "--settings",
      #"{"disableAllHooks":true,"autoMemoryEnabled":false,"forceLoginMethod":"claudeai"}"#,
      "--no-chrome", "--disable-slash-commands",
    ]
    let request =
      common + [
        "--print", "--output-format", "text", "--tools", "", "--permission-mode", "dontAsk",
        "--permission-prompts", "none", "--no-session-persistence", "--system-prompt-snapshot",
        "off",
        "--system-prompt",
        "Oceniaj wyłącznie przekazane podsumowanie operacji. Przestrzegaj wymaganego formatu odpowiedzi.",
      ]
    let transport = AdvisorProcess(
      title: title, loginArguments: common + ["auth", "status", "--json"],
      requestArguments: request,
      loginOnStandardError: false,
      extraEnvironment: [
        "USER": NSUserName(), "LOGNAME": NSUserName(), "CLAUDE_CODE_SAFE_MODE": "1",
        "CLAUDE_CODE_DISABLE_NONESSENTIAL_TRAFFIC": "1",
      ])
    return try await transport.ask(
      prompt, executable: executable, timeout: timeout, accepts: acceptsLogin)
  }

  private struct Login: Decodable {
    let loggedIn: Bool
    let authMethod: String
    let apiProvider: String
    let forcedLoginMethod: String
    let subscriptionType: String
  }

  private static func acceptsLogin(_ data: Data) -> Bool {
    guard let login = try? JSONDecoder().decode(Login.self, from: data) else { return false }
    return login.loggedIn && login.authMethod == "claude.ai" && login.apiProvider == "firstParty"
      && login.forcedLoginMethod == "claudeai" && ["pro", "max"].contains(login.subscriptionType)
  }

  private struct PolicyFailure: LocalizedError {
    var errorDescription: String? {
      "Nie można wykluczyć zarządzanych rozszerzeń Claude Code. Wybierz innego recenzenta."
    }
  }
}
