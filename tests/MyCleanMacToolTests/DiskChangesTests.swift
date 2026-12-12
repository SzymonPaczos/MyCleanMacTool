import XCTest

@testable import MyCleanMacTool

final class DiskChangesTests: XCTestCase {
  func sample(
    _ time: Double, _ used: Int64, _ disk: String = "volume", total: Int64 = 1000,
    important: Int64? = nil
  ) -> Sample {
    Sample(time: time, disk: disk, total: total, free: total - used, important: important)
  }
  func scan(
    _ point: Sample, _ size: Int64, skipped: Int = 0, excluded: [String]? = nil, scope: String = "A"
  ) -> Snapshot {
    Snapshot(
      sample: point,
      reports: [
        Report(
          path: "/work", volume: point.disk, bytes: size, skipped: skipped, scopeKey: scope,
          excluded: excluded)
      ])
  }
  func testLongHistoryPreservesSpikesGapsAndRawReadout() {
    let points = (0..<30000).map { i in
      let time = Double(i * 60 + (i >= 20000 ? 120 : 0))
      return sample(time, i == 7321 ? 890 : 700)
    }
    let plot = PlotSeries(points, columns: 800)
    XCTAssertTrue(plot.positions.contains(7321))
    XCTAssertTrue(plot.breaks.contains(20000))
    XCTAssertTrue(plot.positions.contains(19999))
    XCTAssertLessThan(plot.positions.count, 2000)
    XCTAssertEqual(plot.nearest(points[7321].time + 10)?.used, 890)
    XCTAssertEqual(DiskSwing.largest(in: points, scans: []).count, 2)
  }
  func testImportantSpaceIsNotAddedToFreeSpaceTwice() {
    let metric = CapacityEstimate(sample: sample(0, 800, important: 230))
    XCTAssertEqual(metric.remainingUsed, 770)
    XCTAssertEqual(metric.additional, 30)
    XCTAssertEqual(
      metric.remainingUsed + metric.additional + metric.sample.free, metric.sample.total)
    XCTAssertEqual(CapacityEstimate(sample: sample(0, 800, important: 190)).additional, 0)
    XCTAssertNil(CapacityEstimate(sample: sample(0, 800)).difference)
    XCTAssertNil(CapacityEstimate(sample: sample(0, 800, important: 1200)).difference)
  }
  func testSpreadUsesPointsAndDoesNotCompareVolumes() throws {
    let a = sample(0, 794)
    let b = sample(60, 788)
    let range = try XCTUnwrap(DiskRange([a, b]))
    XCTAssertEqual(range.spread, 0.6, accuracy: 0.00001)
    XCTAssertNil(DiskRange([a]))
    XCTAssertNil(DiskRange([a, sample(60, 798, "other")]))
    XCTAssertNil(DiskRange([a, sample(60, 798, total: 2000)]))
  }
  func testRankingAndNoGaps() {
    let points = [
      sample(0, 1), sample(60, 11), sample(120, 51), sample(180, 11), sample(240, 36),
      sample(500, 890), sample(560, 1, "other"), sample(620, 850, "other", total: 2000),
    ]
    let swings = DiskSwing.largest(in: points, scans: [])
    XCTAssertEqual(swings.map(\.change), [-40, 40, 25])
    XCTAssertEqual(swings.map(\.percentagePoints), [-4, 4, 2.5])
    XCTAssertTrue(swings.allSatisfy { $0.folderChange == nil && $0.residual == nil })
    XCTAssertTrue(DiskSwing.largest(in: [sample(0, 5), sample(1, 5)], scans: []).isEmpty)
  }
  func testOnlyExactScanBoundariesContributeToBalance() throws {
    let a = sample(0, 750)
    let b = sample(60, 780)
    let c = sample(120, 790)
    let d = sample(180, 800)
    let swings = DiskSwing.largest(in: [a, b, c, d], scans: [scan(a, 100), scan(c, 130)])
    XCTAssertEqual(swings.map(\.change), [40, 10])
    XCTAssertEqual(swings[0].folderChange, 30)
    XCTAssertEqual(swings[0].residual, 10)
    XCTAssertNil(swings[1].folderChange)
    XCTAssertNil(swings[1].residual)
    let gap = DiskSwing.largest(in: [a, c, d], scans: [scan(a, 100), scan(c, 130)])
    XCTAssertEqual(gap.map(\.change), [10])
    let mismatch = DiskSwing.largest(
      in: [a, b], scans: [scan(a, 100), scan(sample(60, 789), 130)])
    XCTAssertNil(mismatch.first?.folderChange)
    let spike = DiskSwing.largest(
      in: [a, b, sample(120, 750)], scans: [scan(a, 100), scan(sample(120, 750), 100)])
    XCTAssertEqual(spike.map(\.change), [-30, 30])
  }
  func testSpikeLargerThanFolderWindowRetainsBothShortIntervals() {
    let start = sample(0, 750)
    let peak = sample(60, 780)
    let end = sample(120, 751)
    let swings = DiskSwing.largest(
      in: [start, peak, end], scans: [scan(start, 100), scan(end, 101)])
    XCTAssertEqual(swings.map(\.change), [30, -29, 1])
    XCTAssertEqual(Set(swings.map(\.id)).count, 3)
    XCTAssertTrue(swings.prefix(2).allSatisfy { $0.folderChange == nil && $0.residual == nil })
    XCTAssertEqual(swings.last?.folderChange, 1)
    XCTAssertEqual(swings.last?.residual, 0)
  }
  func testIncompleteScopesAndOverlappingRootsDoNotProduceResidual() throws {
    let a = sample(0, 780)
    let b = sample(60, 800)
    let start = scan(a, 100, skipped: 1, excluded: ["Library"])
    let same = scan(b, 110, skipped: 1, excluded: ["Library"])
    let partial = try XCTUnwrap(DiskSwing.largest(in: [a, b], scans: [start, same]).first)
    XCTAssertEqual(partial.folderChange, 10)
    XCTAssertNil(partial.residual)
    XCTAssertNotNil(partial.limitation)
    for changed in [
      scan(b, 110, skipped: 1, excluded: ["Downloads"]),
      scan(b, 110, skipped: 2, excluded: ["Library"]),
      scan(b, 110, skipped: 1, excluded: ["Library"], scope: "other"),
    ] {
      let unsupported = try XCTUnwrap(
        DiskSwing.largest(in: [a, b], scans: [start, changed]).first)
      XCTAssertNil(unsupported.folderChange)
      XCTAssertNil(unsupported.residual)
    }
    let child = Report(path: "/work/sub", volume: a.disk, bytes: 40, scopeKey: "A")
    let overlap = DiskSwing.largest(
      in: [a, b],
      scans: [
        Snapshot(sample: a, reports: scan(a, 100).reports + [child]),
        Snapshot(sample: b, reports: scan(b, 140).reports + [child]),
      ])
    XCTAssertNil(overlap.first?.folderChange)
    XCTAssertNil(overlap.first?.residual)
  }
}
