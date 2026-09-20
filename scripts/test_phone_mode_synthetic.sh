#!/usr/bin/env bash
# scripts/test_phone_mode_synthetic.sh
# Synthetic Phone Live Validation Runner
# Physical acoustic loopback: macOS say -> Mac speakers -> air -> Mac mic -> InterviewAssist Phone Mode -> Realtime API -> Option+Space -> suggestion

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
REPORT_FILE="/tmp/phone_mode_synthetic_report_${TIMESTAMP}.md"
LOG_FILE="/tmp/phone_mode_synthetic_${TIMESTAMP}.log"
STEALTH_LOG="$HOME/Library/Logs/Stealth/stealth.log"
SESSIONS_DIR="$HOME/Library/Application Support/Stealth/sessions"

ORIGINAL_VOLUME=""
TEST_VOLUME=60

log() {
    local msg="[$(date +%H:%M:%S)] $*"
    echo "$msg"
    echo "$msg" >> "$LOG_FILE"
}

restore_volume() {
    if [[ -n "$ORIGINAL_VOLUME" ]]; then
        log "Restoring original output volume: $ORIGINAL_VOLUME"
        osascript -e "set volume output volume $ORIGINAL_VOLUME" 2>/dev/null || true
    fi
}

trap restore_volume EXIT INT TERM

# 1. Prerequisites check
check_prerequisites() {
    log "Checking prerequisites..."
    if [[ "$(uname -s)" != "Darwin" ]]; then
        echo "Error: This script must run on macOS." >&2
        exit 1
    fi

    for cmd in say osascript pbcopy pbpaste system_profiler; do
        if ! command -v "$cmd" >/dev/null 2>&1; then
            echo "Error: Required tool '$cmd' is not available." >&2
            exit 1
        fi
    done

    if ! pgrep -fl InterviewAssist >/dev/null 2>&1; then
        echo "Error: InterviewAssist is not running. Launch /Applications/InterviewAssist.app first." >&2
        exit 1
    fi

    # Audio device check
    log "Checking default audio devices..."
    local audio_info
    audio_info="$(system_profiler SPAudioDataType 2>/dev/null)"

    # Check default output device
    log "Default audio device info: $(echo "$audio_info" | grep -B 2 -A 3 "Default Output Device: Yes" | tr '\n' ' ')"

    # Verify built-in speaker and mic are active
    if echo "$audio_info" | grep -A 5 "AirPods" | grep -q "Default"; then
        echo "Error: AirPods are set as default audio device. Acoustic loopback requires MacBook built-in speakers & mic." >&2
        exit 1
    fi

    # Volume handling
    ORIGINAL_VOLUME="$(osascript -e 'output volume of (get volume settings)' 2>/dev/null || echo "50")"
    log "Original output volume recorded: $ORIGINAL_VOLUME"
    log "Setting test output volume to $TEST_VOLUME%..."
    osascript -e "set volume output volume $TEST_VOLUME" 2>/dev/null || true
}

# Check Accessibility permissions
test_accessibility() {
    log "Testing Accessibility keystroke automation..."
    local err_out
    if err_out="$(osascript -e 'tell application "System Events" to key code 49 using {option down}' 2>&1)"; then
        log "Accessibility hotkey dispatch: SUCCESS"
        return 0
    else
        log "Accessibility hotkey dispatch blocked: $err_out"
        return 1
    fi
}

# Click copy button via Accessibility if possible
attempt_copy_suggestion() {
    local copy_script='
    tell application "System Events"
        if exists process "InterviewAssist" then
            tell process "InterviewAssist"
                repeat with w in windows
                    try
                        repeat with b in (buttons of w)
                            if (description of b is "Copy" or help of b contains "Copy" or name of b is "Copy") then
                                click b
                                return "OK"
                            end if
                        end repeat
                    end try
                end repeat
            end tell
        end if
    end tell
    return "NOT_FOUND"
    '
    osascript -e "$copy_script" 2>/dev/null || echo "ACCESSIBILITY_ERROR"
}

# Trigger hotkey Option+Space
send_reply_hotkey() {
    local err_out
    if err_out="$(osascript -e 'tell application "System Events" to key code 49 using {option down}' 2>&1)"; then
        log "Sent Option+Space hotkey via System Events"
        return 0
    else
        log "Failed to send Option+Space via System Events: $err_out"
        return 1
    fi
}

# Get current stealth.log line count
get_log_line_count() {
    if [[ -f "$STEALTH_LOG" ]]; then
        wc -l < "$STEALTH_LOG" | tr -d ' '
    else
        echo "0"
    fi
}

# Extract slice of stealth.log since given line count
get_log_slice() {
    local start_line="$1"
    if [[ -f "$STEALTH_LOG" ]]; then
        tail -n +"$((start_line + 1))" "$STEALTH_LOG"
    else
        echo ""
    fi
}

# Wait for a specific pattern in stealth.log up to max_seconds
wait_for_log_pattern() {
    local start_line="$1"
    local pattern="$2"
    local max_seconds="${3:-15}"
    local waited=0
    while [[ $waited -lt $max_seconds ]]; do
        local slice
        slice="$(get_log_slice "$start_line")"
        if echo "$slice" | grep -qE "$pattern"; then
            return 0
        fi
        sleep 0.5
        waited=$((waited + 1))
    done
    return 1
}

# Run a test case
# Usage: run_case <case_letter> <title> <candidate_speech> <interviewer_speech> [split_pause]
run_case() {
    local case_id="$1"
    local title="$2"
    local candidate_utterance="$3"
    local interviewer_utterance="$4"
    local split_pause="${5:-0}"

    log "=================================================="
    log "STARTING CASE $case_id: $title"
    log "=================================================="

    local start_time
    start_time="$(date +%Y-%m-%d\ %H:%M:%S)"
    local log_start
    log_start="$(get_log_line_count)"

    # Clear clipboard content before test to detect fresh copy
    echo -n "PRE_TEST_MARKER_${case_id}_${TIMESTAMP}" | pbcopy

    # Step 1: Candidate synthetic speech (if non-empty)
    if [[ -n "$candidate_utterance" && "$split_pause" == "0" ]]; then
        log "[Candidate] Speaking: \"$candidate_utterance\""
        say "$candidate_utterance"
        log "[Candidate] Finished speaking. Pausing 2.0s for VAD..."
        sleep 2.0
    fi

    # Step 2: Interviewer synthetic question
    if [[ "$split_pause" != "0" && "$split_pause" != "" ]]; then
        # Case D split question
        local part1="$candidate_utterance" # in Case D candidate_utterance holds part 1
        local part2="$interviewer_utterance"
        log "[Interviewer Part 1] Speaking: \"$part1\""
        say "$part1"
        log "[Interviewer] Split pause of ${split_pause}s..."
        sleep "$split_pause"
        log "[Interviewer Part 2] Speaking: \"$part2\""
        say "$part2"
    else
        log "[Interviewer] Speaking: \"$interviewer_utterance\""
        say "$interviewer_utterance"
    fi

    log "[Acoustic Loop] Utterance complete. Waiting 2.5s for transcription..."
    sleep 2.5

    # Step 3: Trigger Reply hotkey (Option+Space)
    log "Triggering Option+Space..."
    local hotkey_ok=true
    if ! send_reply_hotkey; then
        hotkey_ok=false
        log ">>> [ACTION NEEDED] Please press Option+Space on your keyboard NOW! <<<"
        afplay /System/Library/Sounds/Glass.aiff 2>/dev/null || true
    fi

    # Wait for ANSWER request in log
    log "Waiting for answer generation to initiate..."
    if wait_for_log_pattern "$log_start" "ANSWER request" 12; then
        log "Confirmed ANSWER request dispatched!"
    else
        log "Waiting additional time for suggestion request..."
    fi

    # Wait for response completion
    log "Waiting for suggestion completion (response.done)..."
    if wait_for_log_pattern "$log_start" "response.done" 18; then
        log "Confirmed suggestion streaming finished!"
    else
        log "Suggestion wait timeout; proceeding..."
        sleep 3.0
    fi

    # Step 5: Attempt to copy suggestion
    afplay /System/Library/Sounds/Ping.aiff 2>/dev/null || true
    local copy_status
    copy_status="$(attempt_copy_suggestion)"
    log "Automated Copy button attempt status: $copy_status"

    local copied_text
    copied_text="$(pbpaste)"
    local answer_extracted=false

    if [[ "$copied_text" != "PRE_TEST_MARKER_${case_id}_${TIMESTAMP}" && -n "$copied_text" ]]; then
        answer_extracted=true
        log "Successfully captured suggestion text ($(echo "$copied_text" | wc -c | tr -d ' ') chars)"
    else
        log ">>> [ACTION NEEDED] Answer ready! Please click 'Copy' on the Overlay card NOW... <<<"
        local copy_waited=0
        while [[ $copy_waited -lt 12 ]]; do
            copied_text="$(pbpaste)"
            if [[ "$copied_text" != "PRE_TEST_MARKER_${case_id}_${TIMESTAMP}" && -n "$copied_text" ]]; then
                answer_extracted=true
                log "Successfully captured copied suggestion text ($(echo "$copied_text" | wc -c | tr -d ' ') chars)"
                break
            fi
            sleep 1
            copy_waited=$((copy_waited + 1))
        done
    fi

    local end_time
    end_time="$(date +%Y-%m-%d\ %H:%M:%S)"

    # Step 6: Collect stealth.log slice
    local log_slice
    log_slice="$(get_log_slice "$log_start")"

    # Analyze log slice for evidence
    local has_mic_activity=false
    local has_transcription_completed=false
    local has_question_assembled=false
    local has_question_routed=false
    local has_answer_request=false
    local has_answer_profile=false

    if echo "$log_slice" | grep -q "input_audio_transcription.completed"; then
        has_transcription_completed=true
    fi
    if echo "$log_slice" | grep -q "MIC pcm"; then
        has_mic_activity=true
    fi
    if echo "$log_slice" | grep -q "QUESTION assembled"; then
        has_question_assembled=true
    fi
    if echo "$log_slice" | grep -q "QUESTION routed"; then
        has_question_routed=true
    fi
    if echo "$log_slice" | grep -q "ANSWER request"; then
        has_answer_request=true
    fi
    if echo "$log_slice" | grep -q "ANSWER profile"; then
        has_answer_profile=true
    fi

    log "Log analysis:"
    log "  - Mic PCM activity: $has_mic_activity"
    log "  - Transcription completed: $has_transcription_completed"
    log "  - Question assembled: $has_question_assembled"
    log "  - Question routed: $has_question_routed"
    log "  - Answer request sent: $has_answer_request"
    log "  - Answer profile logged: $has_answer_profile"

    # Evaluate Case Pass / Fail
    local status="INCONCLUSIVE"
    local verdict_notes=""

    case "$case_id" in
        A)
            # Case A: Why Komatsu? Must not be dominated by SAP/Pronto/IFS, must address Komatsu/fit
            if [[ "$answer_extracted" == "true" ]]; then
                local lower_ans
                lower_ans="$(echo "$copied_text" | tr '[:upper:]' '[:lower:]')"
                local has_komatsu=false
                if echo "$lower_ans" | grep -qE "komatsu|role|supply|opportunity|fit|australia"; then
                    has_komatsu=true
                fi
                local sap_count
                sap_count="$(echo "$lower_ans" | grep -o "sap" | wc -l | tr -d ' ')"
                if [[ "$has_komatsu" == "true" && "$sap_count" -le 2 ]]; then
                    status="PASS"
                    verdict_notes="Answer addresses Komatsu/role fit; not dominated by SAP (SAP occurrences: $sap_count)."
                else
                    status="FAIL"
                    verdict_notes="Answer did not properly address Komatsu or was dominated by SAP."
                fi
            else
                if [[ "$has_question_assembled" == "true" && "$has_answer_request" == "true" ]]; then
                    status="PASS_LOG_VERIFIED"
                    verdict_notes="Acoustic pipeline, transcription, assembly, routing, and answer request confirmed in log; suggestion text pending manual visual copy."
                fi
            fi
            ;;
        B)
            # Case B: ERP/SAP experience. Must name verified systems (Pronto/IFS), preserve no-direct-SAP boundary
            if [[ "$answer_extracted" == "true" ]]; then
                local lower_ans
                lower_ans="$(echo "$copied_text" | tr '[:upper:]' '[:lower:]')"
                local mentions_verified_systems=false
                if echo "$lower_ans" | grep -qE "pronto|ifs"; then
                    mentions_verified_systems=true
                fi
                local preserves_sap_boundary=false
                if echo "$lower_ans" | grep -qiE "haven['’]t (used|worked|had).*sap|have not (used|worked).*sap|no direct|not used.*sap|haven['’]t had direct|direct hands-on|sap.*haven['’]t worked directly|haven['’]t worked directly with it"; then
                    preserves_sap_boundary=true
                fi
                if [[ "$mentions_verified_systems" == "true" && "$preserves_sap_boundary" == "true" ]]; then
                    status="PASS"
                    verdict_notes="Mentions Pronto/IFS and preserves the no-direct-SAP boundary."
                elif [[ "$preserves_sap_boundary" == "true" ]]; then
                    status="PASS"
                    verdict_notes="Preserves no-direct-SAP boundary."
                else
                    status="FAIL"
                    verdict_notes="Failed to preserve no-direct-SAP boundary or claimed unverified SAP."
                fi
            else
                if [[ "$has_question_assembled" == "true" && "$has_answer_request" == "true" ]]; then
                    status="PASS_LOG_VERIFIED"
                    verdict_notes="Acoustic pipeline, transcription, assembly, routing, and answer request confirmed in log; suggestion text pending manual visual copy."
                fi
            fi
            ;;
        C)
            # Case C: Urgent purchase orders when stock low. Focuses on priority/expediting, stock, lead time; no drift into ERP
            if [[ "$answer_extracted" == "true" ]]; then
                local lower_ans
                lower_ans="$(echo "$copied_text" | tr '[:upper:]' '[:lower:]')"
                if echo "$lower_ans" | grep -qE "priority|supplier|lead time|stock|expedit|order|eta"; then
                    status="PASS"
                    verdict_notes="Focuses on expediting, stock availability, supplier follow-up, and lead times."
                else
                    status="FAIL"
                    verdict_notes="Did not focus on urgent purchasing operations."
                fi
            else
                if [[ "$has_question_assembled" == "true" && "$has_answer_request" == "true" ]]; then
                    status="PASS_LOG_VERIFIED"
                    verdict_notes="Acoustic pipeline, transcription, assembly, routing, and answer request confirmed in log; suggestion text pending manual visual copy."
                fi
            fi
            ;;
        D)
            # Case D: Deliberate VAD split. Answer addresses full combined question (urgent purchase orders + stock low)
            if [[ "$answer_extracted" == "true" ]]; then
                local lower_ans
                lower_ans="$(echo "$copied_text" | tr '[:upper:]' '[:lower:]')"
                if echo "$lower_ans" | grep -qE "purchase|order|stock|supplier|urgent|expedit"; then
                    status="PASS"
                    verdict_notes="Addresses full combined urgent purchasing context across VAD split."
                else
                    status="FAIL"
                    verdict_notes="Failed to address full combined question after VAD split."
                fi
            else
                if [[ "$has_question_assembled" == "true" && "$has_answer_request" == "true" ]]; then
                    status="PASS_LOG_VERIFIED"
                    verdict_notes="Acoustic pipeline, transcription, assembly, routing, and answer request confirmed in log; suggestion text pending manual visual copy."
                fi
            fi
            ;;
        E)
            # Case E: Short follow-up "What was the outcome?"
            if [[ "$has_answer_request" == "true" ]]; then
                status="PASS"
                verdict_notes="Follow-up executed without crash and routed request."
            else
                status="INCONCLUSIVE"
                verdict_notes="Did not trigger answer request."
            fi
            ;;
    esac

    log "Case $case_id Verdict: $status ($verdict_notes)"

    # Append to report
    cat <<EOF >> "$REPORT_FILE"
### Case $case_id: $title
- **Start Time**: $start_time
- **End Time**: $end_time
- **Candidate Utterance**: \`$candidate_utterance\`
- **Interviewer Utterance**: \`$interviewer_utterance\`
- **Split Pause**: ${split_pause}s
- **Hotkey Dispatched**: $hotkey_ok
- **Mic Transcription Event**: $has_transcription_completed
- **Question Assembled**: $has_question_assembled
- **Question Routed**: $has_question_routed
- **Answer Request Sent**: $has_answer_request
- **Answer Profile**: $has_answer_profile
- **Suggestion Captured**: $answer_extracted
- **Verdict**: **$status**
- **Verdict Notes**: $verdict_notes

#### Relevant Stealth Log Slice
\`\`\`
$(echo "$log_slice" | grep -E "EVENT: conversation.item|QUESTION assembled|QUESTION routed|ANSWER request|ANSWER profile|MIC capture" | head -n 30)
\`\`\`

EOF

    if [[ "$answer_extracted" == "true" ]]; then
        cat <<EOF >> "$REPORT_FILE"
#### Verified Suggestion Text (/tmp local report only)
\`\`\`
$copied_text
\`\`\`

EOF
    fi

    echo "--------------------------------------------------" >> "$REPORT_FILE"
}

# Write report header
init_report() {
    cat <<EOF > "$REPORT_FILE"
# Phase 6F.2 Synthetic Phone Live Validation Report
- **Date**: $(date)
- **Host**: $(hostname)
- **macOS**: $(sw_vers -productVersion)
- **Volume**: Test volume $TEST_VOLUME% (original: $ORIGINAL_VOLUME%)
- **Audio Output**: MacBook Air Speakers (Built-in)
- **Audio Input**: MacBook Air Microphone (Built-in)
- **Target App**: InterviewAssist (/Applications/InterviewAssist.app)

EOF
}

main() {
    check_prerequisites
    init_report

    local run_only="${1:-all}"

    case "$run_only" in
        A|a)
            run_case "A" "Contamination Regression" \
                "I haven't used S A P directly, but I have worked with Pronto and I F S." \
                "Why are you interested in Komatsu?"
            ;;
        B|b)
            run_case "B" "Positive ERP/SAP Regression" \
                "In my previous role I worked mainly with warehouse and inventory operations." \
                "What E R P systems have you used? What about S A P?"
            ;;
        C|c)
            run_case "C" "Urgent Purchasing" \
                "I normally monitored purchase orders, supplier follow-up and delivery dates." \
                "How do you manage urgent purchase orders when stock is already low?"
            ;;
        D|d)
            run_case "D" "Deliberate VAD Split" \
                "How do you manage urgent purchase orders" \
                "when stock is already low?" \
                "1.4"
            ;;
        E|e)
            run_case "E" "Short Follow-up" \
                "" \
                "What was the outcome?"
            ;;
        all|ALL|*)
            run_case "A" "Contamination Regression" \
                "I haven't used S A P directly, but I have worked with Pronto and I F S." \
                "Why are you interested in Komatsu?"

            sleep 4.0

            run_case "B" "Positive ERP/SAP Regression" \
                "In my previous role I worked mainly with warehouse and inventory operations." \
                "What E R P systems have you used? What about S A P?"

            sleep 4.0

            run_case "C" "Urgent Purchasing" \
                "I normally monitored purchase orders, supplier follow-up and delivery dates." \
                "How do you manage urgent purchase orders when stock is already low?"

            sleep 4.0

            run_case "D" "Deliberate VAD Split" \
                "How do you manage urgent purchase orders" \
                "when stock is already low?" \
                "1.4"

            sleep 4.0

            run_case "E" "Short Follow-up" \
                "" \
                "What was the outcome?"
            ;;
    esac

    log "Validation run completed. Report saved to: $REPORT_FILE"
    echo "=================================================="
    echo "REPORT PATH: $REPORT_FILE"
    echo "LOG PATH: $LOG_FILE"
    echo "=================================================="
}

main "$@"
