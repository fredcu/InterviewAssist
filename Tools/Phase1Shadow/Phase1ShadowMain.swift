import Foundation

/// Entry point for the Phase 1 Shadow local-rule prototype.
///
/// Usage:
///   phase1-shadow --self-check             # in-memory samples only: writes nothing, creates nothing
///   phase1-shadow --verify-fixture-runner  # in-memory checks of the read-only fixture runner
///   phase1-shadow --verify-measure         # in-memory checks of the offline measurement entry
///   phase1-shadow --run-fixture <path> [--expect-units <n>]
///   phase1-shadow --measure-fixture <path> --labels <path> [--expect-units <n>]
///
/// `--self-check`, `--verify-fixture-runner` and `--verify-measure` write nothing and create no
/// directory. `--run-fixture` reads exactly the one path it is given, read-only, and prints one record
/// per unit on stdout. `--measure-fixture` reads exactly the two paths it is given — the strict fixture
/// and an independent label manifest — read-only, and prints one line per unit plus the M1–M9
/// descriptive summary. Neither mode writes a file, creates a directory or opens a socket. Creating a
/// fixture, freezing labels and running an evaluation are separate owner approvals, so no fixture and
/// no label file ship with this repository.
@main
struct Phase1ShadowMain {
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())

        if arguments == ["--self-check"] {

        let results = StyleShadowSelfCheck.all()
        for result in results {
            print("SELF_CHECK \(result.pass ? "PASS" : "FAIL") \(result.name)")
        }

        // Evidence for a reviewer: one line per synthetic sample. A rendering holds label names,
        // reason codes, cue codes and fixture-local line ids only, never input text.
        for sample in StyleShadowSelfCheck.renders() {
            print("SAMPLE \(sample.name) \(sample.render)")
        }

        let failed = results.filter { !$0.pass }.map(\.name)
        let countsMatch = results.count == StyleShadowSelfCheck.checkCount
            && StyleShadowSelfCheck.sampleTotalCount == StyleShadowSelfCheck.sampleCount
        print("PHASE1_SELF_CHECKS=\(results.count - failed.count)/\(results.count)")
        print("PHASE1_SELF_SAMPLE_WINDOWS=\(StyleShadowSelfCheck.allSamples.count)")
        print("PHASE1_SELF_SAMPLE_WINDOW_CASES=\(StyleShadowSelfCheck.windowCaseCount)")
        print("PHASE1_SELF_SAMPLES=\(StyleShadowSelfCheck.sampleTotalCount)")
        print("PHASE1_SELF_CHECK=\(failed.isEmpty && countsMatch ? "PASS" : "FAIL")")
        if !failed.isEmpty { print("PHASE1_SELF_CHECK_FAILED=\(failed.joined(separator: ","))") }
        if !countsMatch {
            print("PHASE1_SELF_CHECK_FAILED=declared-counts-mismatch")
        }
            print("PHASE1_SELF_CHECK_WROTE_NOTHING=true")
            exit(failed.isEmpty && countsMatch ? 0 : 1)
        }

        // In-memory checks of the fixture runner: no fixture file, no run, no record, no directory.
        if arguments == ["--verify-fixture-runner"] {
            let results = StyleFixtureRunSelfCheck.all()
            for result in results {
                print("FIXTURE_CHECK \(result.pass ? "PASS" : "FAIL") \(result.name)")
            }
            let failed = results.filter { !$0.pass }.map(\.name)
            let countsMatch = results.count == StyleFixtureRunSelfCheck.checkCount
            print("PHASE1_FIXTURE_CHECKS=\(results.count - failed.count)/\(results.count)")
            print("PHASE1_FIXTURE_CHECK=\(failed.isEmpty && countsMatch ? "PASS" : "FAIL")")
            if !failed.isEmpty {
                print("PHASE1_FIXTURE_CHECK_FAILED=\(failed.joined(separator: ","))")
            }
            if !countsMatch {
                print("PHASE1_FIXTURE_CHECK_FAILED=declared-counts-mismatch")
            }
            print("PHASE1_FIXTURE_CHECK_WROTE_NOTHING=true")
            exit(failed.isEmpty && countsMatch ? 0 : 1)
        }

        // In-memory checks of the measurement entry: no fixture file, no label file, no run.
        if arguments == ["--verify-measure"] {
            let results = StyleMeasureSelfCheck.all()
            for result in results {
                print("MEASURE_CHECK \(result.pass ? "PASS" : "FAIL") \(result.name)")
            }
            let failed = results.filter { !$0.pass }.map(\.name)
            let countsMatch = results.count == StyleMeasureSelfCheck.checkCount
            print("PHASE1_MEASURE_CHECKS=\(results.count - failed.count)/\(results.count)")
            print("PHASE1_MEASURE_CHECK=\(failed.isEmpty && countsMatch ? "PASS" : "FAIL")")
            if !failed.isEmpty {
                print("PHASE1_MEASURE_CHECK_FAILED=\(failed.joined(separator: ","))")
            }
            if !countsMatch {
                print("PHASE1_MEASURE_CHECK_FAILED=declared-counts-mismatch")
            }
            print("PHASE1_MEASURE_CHECK_WROTE_NOTHING=true")
            exit(failed.isEmpty && countsMatch ? 0 : 1)
        }

        // The measurement mode: two paths read-only, one line per unit, then the M1–M9 summary.
        if let measure = MeasureArguments(arguments: arguments) {
            guard !measure.malformed else {
                print(Phase1FixtureRun.Stop(code: .fixtureUnreadable, field: "arguments").render())
                exit(Phase1FixtureRun.StopCode.fixtureUnreadable.exitCode)
            }
            exit(executeMeasure(measure))
        }

        // The single-fixture mode. It reads one path, read-only, and writes only to stdout.
        if let run = RunFixtureArguments(arguments: arguments) {
            guard !run.malformed else {
                print(Phase1FixtureRun.Stop(code: .fixtureUnreadable, field: "arguments").render())
                exit(Phase1FixtureRun.StopCode.fixtureUnreadable.exitCode)
            }
            exit(execute(run))
        }

        FileHandle.standardError.write(Data("""
            usage: phase1-shadow --self-check
                   phase1-shadow --verify-fixture-runner
                   phase1-shadow --verify-measure
                   phase1-shadow --run-fixture <path> [--expect-units <n>]
                   phase1-shadow --measure-fixture <path> --labels <path> [--expect-units <n>]
            This prototype is offline only: no network, no API key, no profile, no history, no reply
            card, no credential and no model call. --run-fixture reads the one path it is given and
            --measure-fixture the two paths it is given, read-only, and both write nothing but stdout.
            Creating a fixture, freezing labels and running an evaluation require separate owner
            approval and are not authorized by this binary.

            """.utf8))
        exit(2)
    }

    /// The `--measure-fixture` options, or `nil` when the arguments are something else.
    ///
    /// Both paths are required. Each option may appear at most once, for the same reason as in the
    /// single-fixture mode: a repeated `--labels` must not silently swap the frozen label file, and a
    /// repeated `--expect-units` must not satisfy a count gate the fixture does not meet.
    struct MeasureArguments {
        let fixturePath: String
        let labelPath: String
        let expectUnits: Int?
        let malformed: Bool

        init?(arguments: [String]) {
            guard arguments.contains("--measure-fixture") else { return nil }
            var fixturePath: String?
            var labelPath: String?
            var expectUnits: Int?
            var malformed = false
            var index = 0
            while index < arguments.count {
                switch arguments[index] {
                case "--measure-fixture", "--labels":
                    let isFixture = arguments[index] == "--measure-fixture"
                    guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                        malformed = true
                        index += 1
                        continue
                    }
                    if isFixture {
                        if fixturePath == nil {
                            fixturePath = arguments[index + 1]
                        } else {
                            malformed = true
                        }
                    } else {
                        if labelPath == nil {
                            labelPath = arguments[index + 1]
                        } else {
                            malformed = true
                        }
                    }
                    index += 2
                case "--expect-units":
                    guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--"),
                        let value = Int(arguments[index + 1]), value > 0
                    else {
                        malformed = true
                        index += 1
                        continue
                    }
                    if expectUnits == nil {
                        expectUnits = value
                    } else {
                        malformed = true
                    }
                    index += 2
                default:
                    malformed = true
                    index += 1
                }
            }
            self.fixturePath = fixturePath ?? ""
            self.labelPath = labelPath ?? ""
            self.expectUnits = expectUnits
            self.malformed = malformed || fixturePath == nil || labelPath == nil
        }
    }

    /// Reads the fixture and the label manifest, reconciles them one-to-one, then prints one line per
    /// unit and the accounting. Metrics follow only for a complete batch.
    static func executeMeasure(_ run: MeasureArguments) -> Int32 {
        let fixture: Phase1FixtureRun.ShadowFixture
        let entries: [Phase1LabelManifest.Entry]
        do {
            fixture = try Phase1FixtureRun.load(fromFileAt: run.fixturePath)
            try Phase1FixtureRun.validate(fixture, expectUnits: run.expectUnits)
            let manifest = try Phase1LabelManifest.load(fromFileAt: run.labelPath)
            entries = try Phase1LabelManifest.reconcile(manifest, with: fixture)
        } catch let stop as Phase1FixtureRun.Stop {
            print(stop.render())
            return stop.code.exitCode
        } catch {
            print(Phase1FixtureRun.Stop(code: .fixtureUnreadable).render())
            return Phase1FixtureRun.StopCode.fixtureUnreadable.exitCode
        }

        let report = Phase1Measure.run(fixture: fixture, entries: entries) { line in
            print(line)
        }
        if let stop = report.stop { print(stop.render()) }
        for line in Phase1Measure.render(report) { print(line) }
        if let stop = report.stop { return stop.code.exitCode }
        return report.ledgerHolds ? 0 : 1
    }

    /// The `--run-fixture` options, or `nil` when the arguments are something else.
    ///
    /// Each option may appear at most once. A repeated `--run-fixture` or `--expect-units` is a
    /// malformed invocation, not a later value that wins: the first value stays and the run stops, so
    /// a duplicated count cannot pass a gate and a duplicated path cannot swap the approved file.
    struct RunFixtureArguments {
        let path: String
        let expectUnits: Int?
        let malformed: Bool

        init?(arguments: [String]) {
            guard arguments.contains("--run-fixture") else { return nil }
            var path: String?
            var expectUnits: Int?
            var malformed = false
            var index = 0
            while index < arguments.count {
                switch arguments[index] {
                case "--run-fixture":
                    guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--") else {
                        malformed = true
                        index += 1
                        continue
                    }
                    // A second path would silently replace the first, so repetition is refused rather
                    // than resolved: the run stops instead of reading a file nobody approved.
                    if path == nil {
                        path = arguments[index + 1]
                    } else {
                        malformed = true
                    }
                    index += 2
                case "--expect-units":
                    guard index + 1 < arguments.count, !arguments[index + 1].hasPrefix("--"),
                        let value = Int(arguments[index + 1]), value > 0
                    else {
                        malformed = true
                        index += 1
                        continue
                    }
                    // A second `--expect-units` would let the last value satisfy a count gate the
                    // fixture does not meet, so the first value is kept and the repetition stops the
                    // run. `--expect-units` is a gate, not a preference.
                    if expectUnits == nil {
                        expectUnits = value
                    } else {
                        malformed = true
                    }
                    index += 2
                default:
                    malformed = true
                    index += 1
                }
            }
            self.path = path ?? ""
            self.expectUnits = expectUnits
            self.malformed = malformed || path == nil
        }
    }

    /// Reads one fixture, validates it against the frozen rules, then emits one record per unit.
    /// Every path out of here prints a record, a stop line, or both: nothing else is written anywhere.
    static func execute(_ run: RunFixtureArguments) -> Int32 {
        let fixture: Phase1FixtureRun.ShadowFixture
        do {
            fixture = try Phase1FixtureRun.load(fromFileAt: run.path)
            try Phase1FixtureRun.validate(fixture, expectUnits: run.expectUnits)
        } catch let stop as Phase1FixtureRun.Stop {
            print(stop.render())
            return stop.code.exitCode
        } catch {
            print(Phase1FixtureRun.Stop(code: .fixtureUnreadable).render())
            return Phase1FixtureRun.StopCode.fixtureUnreadable.exitCode
        }

        do {
            let summary = try Phase1FixtureRun.run(fixture) { record in
                print(record)
            }
            for line in summary.render() { print(line) }
            return summary.ledgerHolds ? 0 : 1
        } catch let stop as Phase1FixtureRun.Stop {
            print(stop.render())
            return stop.code.exitCode
        } catch {
            print(Phase1FixtureRun.Stop(code: .recordNotWhitelisted).render())
            return Phase1FixtureRun.StopCode.recordNotWhitelisted.exitCode
        }
    }

}
