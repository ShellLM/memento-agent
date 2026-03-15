#!/usr/bin/env bash
# Memento Agent (Safe) - Stateless agent with whitelisted commands only

set -e
AGENT_DIR="${1:-$(pwd)}"
ITERATIONS="${2:-5}"
MODEL="${MEMENTO_MODEL:-gpt-oss-120b-groq}"

# Whitelisted safe operations only
safe_write() {
    local file="$1"; shift
    local content="$*"
    # Only allow files within AGENT_DIR
    local abs_dir=$(cd "$AGENT_DIR" && pwd)
    local abs_file=$(cd "$(dirname "$file")" 2>/dev/null && pwd)/$(basename "$file")
    [[ "$abs_file" == "$abs_dir"/* ]] || { echo "REJECT: File outside work dir"; return 1; }
    # No shell metacharacters in filename
    [[ "$file" =~ [;\|\&\$\`] ]] && { echo "REJECT: Invalid chars in filename"; return 1; }
    printf '%s\n' "$content" > "$file"
}

safe_append() {
    local file="$1"; shift
    local content="$*"
    local abs_dir=$(cd "$AGENT_DIR" && pwd)
    local abs_file=$(cd "$(dirname "$file")" 2>/dev/null && pwd)/$(basename "$file")
    [[ "$abs_file" == "$abs_dir"/* ]] || { echo "REJECT: File outside work dir"; return 1; }
    printf '%s\n' "$content" >> "$file"
}

echo "🧠 Memento Agent (SAFE) starting in: $AGENT_DIR"
mkdir -p "$AGENT_DIR/.memento"
[ -f "$AGENT_DIR/.memento/goal.md" ] || safe_write "$AGENT_DIR/.memento/goal.md" "# Goal\nDefine objective here."
[ -f "$AGENT_DIR/.memento/state.json" ] || safe_write "$AGENT_DIR/.memento/state.json" '{"iteration":0}'

for i in $(seq 1 $ITERATIONS); do
    echo "--- Iteration $i ---"
    STATE=$(cat "$AGENT_DIR/.memento/state.json")
    GOAL=$(cat "$AGENT_DIR/.memento/goal.md")
    
    # LLM outputs structured JSON commands only
    RESPONSE=$(llm -m "$MODEL" -s "You are a Memento agent. Output ONLY JSON with actions.
Format: {\"thought\":\"...\",\"actions\":[{\"type\":\"write\",\"file\":\"name.md\",\"content\":\"...\"}]}
Allowed action types: write, append. Files must be relative paths. No shell commands." \
        "Goal: $GOAL\nState: $STATE\nIteration: $i")
    
    echo "💭 $(echo "$RESPONSE" | jq -r '.thought // empty')"
    
    # Process only validated JSON actions
    echo "$RESPONSE" | jq -c '.actions[]?' 2>/dev/null | while read -r action; do
        type=$(echo "$action" | jq -r '.type')
        file=$(echo "$action" | jq -r '.file')
        content=$(echo "$action" | jq -r '.content')
        
        case "$type" in
            write) safe_write "$AGENT_DIR/$file" "$content" && echo "📝 Wrote $file" ;;
            append) safe_append "$AGENT_DIR/$file" "$content" && echo "📝 Appended to $file" ;;
            *) echo "⚠️ Unknown action: $type" ;;
        esac
    done
    
    jq --arg i $i '.iteration = ($i | tonumber)' "$AGENT_DIR/.memento/state.json" > /tmp/mstate.json
    mv /tmp/mstate.json "$AGENT_DIR/.memento/state.json"
done

echo "🧠 Complete. State in: $AGENT_DIR/.memento/"
