{ pkgs, ... }:

# Resume Claude Code sessions in Herdr terminals after a reboot.
#
# Herdr's core keeps terminals running while the window is closed, but after a
# reboot (or core crash/logout) a kept terminal comes back as a plain shell at
# the same address (HC_TERMINAL_ID) and never re-runs its program. So:
#   - a Claude Code hook labels the terminal with the session running in it
#     (`claude.session`, `claude.cwd`) and drops the label on a deliberate exit;
#   - bash starting as the root program of a terminal that still carries the
#     label (i.e. a recovered one) runs `claude --resume <session>`.

let
  herdr-claude = pkgs.writeShellApplication {
    name = "herdr-claude";
    runtimeInputs = with pkgs; [ coreutils jq herdr-core ];
    text = ''
      usage() {
        echo "usage: herdr-claude hook              Claude Code hook (JSON on stdin)" >&2
        echo "       herdr-claude pending <pid>     print 'session<TAB>cwd' to resume in shell <pid>" >&2
        exit 2
      }

      hook() {
        local input event session cwd reason
        input=$(cat)
        [[ -n ''${HC_TERMINAL_ID:-} ]] || return 0
        # Only the interactive session that owns the terminal, not `claude -p` helpers.
        [[ $(readlink "/proc/''${CLAUDE_PID:-$PPID}/fd/0" 2>/dev/null) == /dev/pts/* ]] || return 0

        event=$(jq -r '.hook_event_name // ""' <<<"$input")
        case $event in
          SessionStart)
            # startup, resume, clear and compact all report the session now running.
            session=$(jq -r '.session_id // ""' <<<"$input")
            cwd=$(jq -r '.cwd // ""' <<<"$input")
            [[ -n $session ]] || return 0
            # Silent: SessionStart output would be added to Claude's context.
            hc label "$HC_TERMINAL_ID" "claude.session=$session" "claude.cwd=$cwd" >/dev/null 2>&1 || true
            ;;
          SessionEnd)
            # /exit, ctrl-d and /logout end it on purpose. Shutdown signals report
            # "other", and /clear and /resume start another session, so those keep it.
            reason=$(jq -r '.reason // ""' <<<"$input")
            case $reason in
              prompt_input_exit | logout)
                hc label "$HC_TERMINAL_ID" claude.session= claude.cwd= >/dev/null 2>&1 || true
                ;;
            esac
            ;;
        esac
      }

      pending() {
        local json
        [[ -n ''${HC_TERMINAL_ID:-} ]] || return 1
        json=$(timeout 5 hc get "$HC_TERMINAL_ID" --json 2>/dev/null) || return 1
        # Only the terminal's own root shell (a recovered terminal), not shells nested in it.
        jq -er --argjson pid "$1" '
          select(.pid == $pid and (.labels["claude.session"] // "") != "")
          | [.labels["claude.session"], .labels["claude.cwd"] // ""]
          | @tsv' <<<"$json"
      }

      case ''${1:-} in
        hook) hook ;;
        pending) [[ $# -eq 2 ]] || usage; pending "$2" ;;
        *) usage ;;
      esac
    '';
  };

  hook = [{
    hooks = [{
      type = "command";
      command = "${herdr-claude}/bin/herdr-claude hook";
      timeout = 10;
    }];
  }];
in
{
  environment.systemPackages = [ herdr-claude ];

  # A managed-settings drop-in, so ~/.claude/settings.json stays Claude's to edit.
  # Hooks from every settings source run together.
  environment.etc."claude-code/managed-settings.d/herdr-resume.json".text = builtins.toJSON {
    hooks = {
      SessionStart = hook;
      SessionEnd = hook;
    };
  };

  programs.bash.interactiveShellInit = ''
    # Herdr: a terminal recovered after a reboot resumes the Claude session it had.
    if [[ -n ''${HC_TERMINAL_ID-} && -z ''${CLAUDECODE-} ]] &&
      IFS=$'\t' read -r __herdr_claude_session __herdr_claude_cwd \
        < <(${herdr-claude}/bin/herdr-claude pending "$$"); then
      [[ -d $__herdr_claude_cwd ]] && cd -- "$__herdr_claude_cwd"
      # At the first prompt, once ~/.bashrc and direnv have set the shell up.
      __herdr_claude_resume() {
        [[ -n ''${__herdr_claude_session-} ]] || return 0
        local session=$__herdr_claude_session
        unset __herdr_claude_session __herdr_claude_cwd
        claude --resume "$session"
      }
      PROMPT_COMMAND="''${PROMPT_COMMAND:+$PROMPT_COMMAND;}__herdr_claude_resume"
    fi
  '';
}
