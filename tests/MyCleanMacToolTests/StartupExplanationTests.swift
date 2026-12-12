import XCTest

@testable import MyCleanMacTool

final class StartupExplanationTests: XCTestCase {
  private let endpoint = URL(string: "https://api.openai.com/v1/responses")!
  private let model = "gpt-5-mini"

  private func http(_ status: Int = 200) -> HTTPURLResponse {
    HTTPURLResponse(url: endpoint, statusCode: status, httpVersion: nil, headerFields: nil)!
  }

  func testPreviewReducesOneEntryToIdentifierProgramAndTypesOfTrigger() {
    let preview = StartupExplanation.prompt(
      label: "org.example.sync", executable: "/private/example/bin/helper",
      trigger: "Po załadowaniu · Co 15 min · Codziennie 07:30 · Zmiana plików")
    XCTAssertEqual(
      preview,
      """
      Label: org.example.sync
      Program: helper
      Trigger: RunAtLoad, StartInterval, StartCalendarInterval, WatchPaths
      """)
    for day in ["Poniedziałek", "Wtorek", "Środa", "Czwartek", "Piątek", "Sobota", "Niedziela"] {
      let weekly = StartupExplanation.prompt(
        label: "org.example", executable: nil, trigger: day + " 16:00")
      XCTAssertEqual(weekly, "Label: org.example\nProgram: ?\nTrigger: StartCalendarInterval")
    }
    for value in [nil, "/bin/tool --secret=example", "/bin/sh /private/script", "a\nnext"] {
      let text = StartupExplanation.prompt(
        label: "org.example\nother-entry", executable: value, trigger: "/private/tree")
      XCTAssertEqual(text, "Label: ?\nProgram: ?\nTrigger: ?")
    }
  }

  func testSinglePreviewOnlyRequestAndAssistantTextOnlyReply() async throws {
    let preview = StartupExplanation.prompt(
      label: "org.example.agent", executable: "helper", trigger: "Warunkowe wznawianie")
    var count = 0
    let answer = try await StartupExplanation.askOpenAI(
      prompt: preview, apiKey: "test-credential", model: model
    ) { request in
      count += 1
      XCTAssertEqual(request.url, self.endpoint)
      XCTAssertEqual(request.httpMethod, "POST")
      XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer test-credential")
      let data = try XCTUnwrap(request.httpBody)
      XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("test-credential"))
      let body = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
      XCTAssertEqual(body["model"] as? String, self.model)
      XCTAssertEqual(body["input"] as? String, preview)
      XCTAssertEqual(body["store"] as? Bool, false)
      XCTAssertEqual(body["tool_choice"] as? String, "none")
      XCTAssertEqual((body["tools"] as? [Any])?.count, 0)
      XCTAssertEqual((body["reasoning"] as? [String: String])?["effort"], "low")
      XCTAssertEqual(body["max_output_tokens"] as? Int, 2048)
      XCTAssertNil(body["previous_response_id"])
      XCTAssertNil(body["conversation"])
      let json = """
        {"status":"completed","output":[
          {"type":"reasoning","summary":[]},
          {"type":"function_call","arguments":"ignored"},
          {"type":"message","role":"assistant","content":[
            {"type":"output_text","text":"Przykładowy agent."},
            {"type":"output_text","text":"Jego pochodzenie jest niepewne."}
          ]}
        ]}
        """
      return (Data(json.utf8), self.http())
    }
    XCTAssertEqual(count, 1)
    XCTAssertEqual(answer, "Przykładowy agent.\nJego pochodzenie jest niepewne.")
  }

  func testInvalidCredentialsOrModelNeverReachTransport() async {
    for (key, name) in [
      ("", model), ("key\r\nInjected: value", model), ("key", ""),
      ("key", "https://example.invalid"),
    ] {
      do {
        _ = try await StartupExplanation.askOpenAI(prompt: "entry", apiKey: key, model: name) { _ in
          XCTFail("Invalid request reached the transport")
          throw URLError(.badURL)
        }
        XCTFail("Accepted invalid request")
      } catch {
        XCTAssertTrue(error is Problem)
      }
    }
  }

  func testNoRetriesOrLeakingResponseBodiesOnErrorsRefusalsAndTruncation() async {
    let incomplete = """
      {"status":"incomplete","output":[{"type":"message","role":"assistant",
      "content":[{"type":"output_text","text":"private"}]}]}
      """
    let refusal = """
      {"status":"completed","output":[{"type":"message","role":"assistant",
      "content":[{"type":"refusal","refusal":"private"}]}]}
      """
    for (code, body) in [
      (0, "private"), (302, "private"), (401, "private"), (429, "private"),
      (200, "private"), (200, incomplete), (200, refusal),
    ] {
      var calls = 0
      do {
        _ = try await StartupExplanation.askOpenAI(prompt: "entry", apiKey: "test", model: model) {
          _ in
          calls += 1
          if code == 0 { throw Problem(body) }
          return (Data(body.utf8), self.http(code))
        }
        XCTFail("Unexpected success")
      } catch {
        XCTAssertTrue(error is Problem)
        XCTAssertFalse(error.localizedDescription.contains("private"))
      }
      XCTAssertEqual(calls, 1)
    }
  }

  func testRedirectDelegateRejectsNewRequestWithoutStartingATask() async {
    let session = URLSession(configuration: .ephemeral)
    defer { session.invalidateAndCancel() }
    let task = session.dataTask(with: endpoint)
    defer { task.cancel() }
    let redirect = URLRequest(url: URL(string: "https://example.invalid/")!)
    let target = await StartupExplanation.NoRedirect().urlSession(
      session, task: task, willPerformHTTPRedirection: http(307), newRequest: redirect)
    XCTAssertNil(target)
    XCTAssertEqual(task.state, .suspended)
  }
}
