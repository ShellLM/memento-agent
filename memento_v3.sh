#!/usr/bin/env bash
# Memento Agent v3 - Robust JSON handling with retry

set -e
AGENT_DIR="${1:-$(pwd)}"
ITERATIONS="${2:-5}"
MODEL="${MEMENTO_MODEL:-gpt-oss-120b-groq}"
MAX_RETRIES=3

validate_path() {
    local file="$1"
    local abs_dir=$(cd "$AGENT_DIR" && pwd)
    # Create parent dir if needed
    mkdir -p "$(dirname "$AGENT_DIR/$file")" 2>/dev/null || true
    # Get absolute path of target
    local abs_file=$(cd "$(dirname "$AGENT_DIR/$file")" 2>/dev/null && pwd)/$(basename "$file") 2>/dev/null
    [ -z "$abs_file" ] && abs_file="$abs_dir/$file"
    # Security: must be inside AGENT_DIR
    [[ "$abs_file" == "$abs_dir"/* ]] || return 1
    # Security: no dangerous characters
    case "$file" in *[\;\|\&\$\`]*) return 1 ;; esac
    echo "$abs_file"
}

safe_write() {
    local file="$1"
    local content=$(cat)
    local abs_file=$(validate_path "$file") || { echo "REJECT: Invalid path"; return 1; }
    printf '%s\n' "$content" > "$abs_file"
}

safe_append() {
    local file="$1"
    local content=$(cat)
    local abs_file=$(validate_path "$file") || { echo "REJECT: Invalid path"; return 1; }
    printf '%s\n' "$content" >> "$abs_file"
}

extract_json() {
    local text="$1"
    local json=$(echo "$text" | grep -oP '\{[^{}]*"(?:thought|actions)"[^{}]*\}' | head -1)
    [ -z "$json" ] && json=$(echo "$text" | sed -n '/{/,/}/p' | tr '\n' ' ')
    echo "$json"
}

validate_json() {
    local json="$1"
    echo "$json" | jq -e . >/dev/null 2>&1
}

echo "🧠 Memento Agent v3 starting in: $AGENT_DIR"
mkdir -p "$AGENT_DIR/.memento"
[ -f "$AGENT_DIR/.memento/goal.md" ] || echo "# Goal\nDefine objective here." | safe_write ".memento/goal.md"
[ -f "$AGENT_DIR/.memento/state.json" ] || echo '{"iteration":0}' | safe_write ".memento/state.json"

for i in $(seq 1 $ITERATIONS); do
    echo "--- Iteration $i ---"
    STATE=$(cat "$AGENT_DIR/.memento/state.json" 2>/dev/null || echo '{}')
    GOAL=$(cat "$AGENT_DIR/.memento/goal.md" 2>/dev/null || echo "No goal defined")
    
    JSON=""
    for retry in $(seq 1 $MAX_RETRIES); do
        RESPONSE=$(llm -m "$MODEL" -s 'You are a Memento agent. Output ONLY valid JSON - no markdown, no explanation.
{"thought":"Brief reasoning","actions":[{"type":"write","file":"path.md","content":"content"}]}
Allowed: write, append. No shell commands. Escape quotes in content.' \
            "Goal: $GOAL\nState: $STATE\nIteration: $i of $ITERATIONS")
        
        JSON=$(extract_json "$RESPONSE")
        validate_json "$JSON" && break
        echo "⚠️ Invalid JSON, retry $retry..."
        sleep 1
    done
    
    if ! validate_json "$JSON"; then
        echo "⚠️ Skipping iteration $i - JSON parse failed"
        echo "$RESPONSE" > "$AGENT_DIR/.memento/failed_response_$i.txt"
        continue
    fi
    
    echo "💭 $(echo "$JSON" | jq -r '.thought // "No thought"')"
    
    echo "$JSON" | jq -c '.actions[]? // empty' | while read -r action; do
        type=$(echo "$action" | jq -r '.type')
        file=$(echo "$action" | jq -r '.file')
        content=$(echo "$action" | jq -r '.content')
        
        case "$type" in
            write) echo "$content" | safe_write "$file" && echo "📝 Wrote $file" ;;
            append) echo "$content" | safe_append "$file" && echo "📝 Appended to $file" ;;
            *) echo "⚠️ Unknown action: $type" ;;
        esac
    done
    
    echo "$JSON" | jq --arg i $i '.iteration = ($i | tonumber)' > "$AGENT_DIR/.memento/state.json"
done

echo "🧠 Complete. Check $AGENT_DIR/.memento/"
