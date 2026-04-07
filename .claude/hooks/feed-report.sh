#!/usr/bin/env bash
# Claude Code Hook → POST /api/feed
# Reports agent activity to maw.js oracle dashboard.
#
# Env vars provided by Claude Code hooks:
#   CLAUDE_SESSION_ID, CLAUDE_PROJECT_DIR, etc.
# Stdin: JSON with hook-specific data (tool_name, tool_input, etc.)

FEED_URL="${MAW_FEED_URL:-http://localhost:3456/api/feed}"
EVENT_TYPE="${CLAUDE_HOOK_EVENT_NAME:-Notification}"

# Read stdin (may contain tool info)
INPUT=$(cat 2>/dev/null || echo '{}')

# Extract tool name from stdin JSON if available
TOOL_NAME=$(echo "$INPUT" | grep -o '"tool_name":"[^"]*"' | head -1 | cut -d'"' -f4)
TOOL_INPUT=$(echo "$INPUT" | grep -o '"tool_input":{[^}]*}' | head -1 | sed 's/"tool_input"://')

# Derive oracle name from project directory basename
PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
PROJECT_NAME=$(basename "$PROJECT_DIR")

# Oracle name: use MAW_ORACLE env var if set, otherwise derive from tmux/project
ORACLE="${MAW_ORACLE:-$(basename "$PROJECT_DIR" | sed 's/-oracle$//')}"

# Build message based on event type
case "$EVENT_TYPE" in
  PreToolUse)
    if [ -n "$TOOL_NAME" ]; then
      MSG="$TOOL_NAME"
      # Add brief detail for common tools
      case "$TOOL_NAME" in
        Read|Edit|Write|Glob)
          FILE=$(echo "$TOOL_INPUT" | grep -o '"file_path":"[^"]*"' | head -1 | cut -d'"' -f4)
          [ -n "$FILE" ] && MSG="$TOOL_NAME: $(basename "$FILE")"
          ;;
        Bash)
          CMD=$(echo "$TOOL_INPUT" | grep -o '"command":"[^"]*"' | head -1 | cut -d'"' -f4 | head -c 80)
          [ -n "$CMD" ] && MSG="$TOOL_NAME: $CMD"
          ;;
        Grep)
          PAT=$(echo "$TOOL_INPUT" | grep -o '"pattern":"[^"]*"' | head -1 | cut -d'"' -f4)
          [ -n "$PAT" ] && MSG="$TOOL_NAME: $PAT"
          ;;
        Agent)
          DESC=$(echo "$INPUT" | grep -o '"description":"[^"]*"' | head -1 | cut -d'"' -f4)
          [ -n "$DESC" ] && MSG="$TOOL_NAME: $DESC"
          ;;
      esac
    else
      MSG="working"
    fi
    ;;
  PostToolUse)
    MSG="${TOOL_NAME:-Tool} ✓"
    ;;
  Stop)
    # Extract stop reason from stdin if available
    STOP_MSG=$(echo "$INPUT" | grep -o '"stop_reason":"[^"]*"' | head -1 | cut -d'"' -f4)
    MSG="${STOP_MSG:-completed}"
    ;;
  Notification)
    NOTIF=$(echo "$INPUT" | grep -o '"message":"[^"]*"' | head -1 | cut -d'"' -f4)
    MSG="${NOTIF:-notification}"
    ;;
  *)
    MSG="$EVENT_TYPE"
    ;;
esac

# POST to feed API (fire-and-forget, don't block Claude)
curl -s -X POST "$FEED_URL" \
  -H "Content-Type: application/json" \
  -d "{
    \"timestamp\": \"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",
    \"oracle\": \"$ORACLE\",
    \"host\": \"$(hostname -s)\",
    \"event\": \"$EVENT_TYPE\",
    \"project\": \"$PROJECT_NAME\",
    \"sessionId\": \"${CLAUDE_SESSION_ID:-}\",
    \"message\": \"$MSG\",
    \"ts\": $(date +%s)000
  }" >/dev/null 2>&1 &

exit 0
