import Foundation

/// Entry point for the Phase 1 Shadow local-rule prototype.
///
/// Usage:
///   phase1-shadow --self-check     # in-memory samples only: writes nothing, creates no directory
///
/// There is no other mode by design. The prototype has no evaluation runner, no fixture storage, no
/// report file and no call path: this binary exists to hold the rules and to demonstrate them on
/// synthetic material in memory.
@main
struct Phase1ShadowMain {
    static func main() {
        let arguments = Array(CommandLine.arguments.dropFirst())

        guard arguments == ["--self-check"] else {
            FileHandle.standardError.write(Data("""
                usage: phase1-shadow --self-check
                This prototype has no other mode. It is offline only: no network, no API key, no
                profile, no history, no reply card, no credential and no file.

                """.utf8))
            exit(2)
        }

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
}
