#!/bin/bash
# Memento Agent - Self-Referential Memory Agent
# Can recall and reason about its own conversation history

MEMENTO_ROOT="${HOME}/.cache/memento"
mkdir -p "$MEMENTO_ROOT"

# Get or create session memory file
memento_session() {
    local session_id="${MEMENTO_SESSION:-default}"
    echo "$MEMENTO_ROOT/${session_id}.json"
}

# Initialize memory structure
memento_init() {
    local mem_file=$(memento_session)
    if [[ ! -f "$mem_file" ]]; then
        echo '{"turns": [], "patterns": [], "corrections": [], "insights": []}' > "$mem_file"
    fi
}

# Record a turn with reasoning
memento_record() {
    local role="$1"
    local content="$2"
    local reasoning="${3:-}"
    
    local mem_file=$(memento_session)
    memento_init
    
    local timestamp=$(date -Iseconds)
    local content_escaped=$(echo "$content" | jq -Rs .)
    local reasoning_escaped=$(echo "$reasoning" | jq -Rs .)
    
    local turn="{\"timestamp\": \"$timestamp\", \"role\": \"$role\", \"content\": $content_escaped, \"reasoning\": $reasoning_escaped}"
    
    jq ".turns += [$turn]" "$mem_file" > "${mem_file}.tmp" && mv "${mem_file}.tmp" "$mem_file"
}

# Extract patterns from history
memento_extract_patterns() {
    local mem_file=$(memento_session)
    
    if [[ ! -f "$mem_file" ]]; then
        echo "No memory file found"
        return 1
    fi
    
    local history=$(jq -r '.turns[] | select(.role == "assistant") | .content' "$mem_file" 2>/dev/null | head -50)
    
    if [[ -z "$history" ]]; then
        echo "No assistant turns to analyze"
        return 0
    fi
    
    llm -m gpt-oss-120b-groq -s "Analyze an AI agent's past reasoning patterns. Identify successful patterns, failed patterns, recurring mistakes, and patterns to reinforce. Format as JSON array: [{pattern, frequency, success_rate, recommendation}]" <<< "$history"
}

# Self-correction analysis
memento_self_correct() {
    local mem_file=$(memento_session)
    
    local corrections=$(jq '[.turns[] | select(.role == "assistant") | select(.content | contains("error") or contains("failed") or contains("mistake"))]' "$mem_file" 2>/dev/null)
    
    if [[ "$corrections" != "[]" ]]; then
        echo "### Self-Correction Analysis ###"
        echo "$corrections" | jq -r '.[] | "Turn: \(.timestamp)\nContent: \(.content[:200])...\n"'
    else
        echo "No errors to correct"
    fi
}

# Summarize session
memento_summarize() {
    local mem_file=$(memento_session)
    
    if [[ ! -f "$mem_file" ]]; then
        echo "No memory to summarize"
        return 0
    fi
    
    local total_turns=$(jq '.turns | length' "$mem_file")
    local patterns=$(jq '.patterns | length' "$mem_file")
    
    echo "### Session Memory Summary ###"
    echo "Total turns: $total_turns"
    echo "Identified patterns: $patterns"
    echo ""
    echo "Recent insights:"
    jq -r '.insights[-3:][] | "- \(.)"' "$mem_file" 2>/dev/null || echo "None yet"
}

# Add an insight
memento_insight() {
    local insight="$1"
    local mem_file=$(memento_session)
    memento_init
    
    local timestamp=$(date -Iseconds)
    local entry="{\"insight\": \"$insight\", \"timestamp\": \"$timestamp\"}"
    
    jq ".insights += [$entry]" "$mem_file" > "${mem_file}.tmp" && mv "${mem_file}.tmp" "$mem_file"
    echo "Recorded insight: $insight"
}

# Main: Run agent with self-awareness
memento_run() {
    local prompt="$1"
    local model="${MEMENTO_MODEL:-openrouter/openrouter/healer-alpha}"
    
    echo "=== MEMENTO AGENT (model: $model) ==="
    memento_summarize
    echo ""
    
    # Get recent context
    local context=$(jq -r '.turns[-5:] | .[] | "\(.role): \(.content[:500])"' "$(memento_session)" 2>/dev/null)
    
    # Build augmented prompt
    local augmented_prompt="## Self-Awareness Context
You are a Memento Agent - an AI that can reason about its own past reasoning.

### Recent History (last 5 turns):
${context:-None yet - this is your first turn}

### Current Task:
$prompt

### Instructions:
1. Consider how past reasoning patterns apply to this task
2. Avoid repeating past mistakes  
3. Record any insights about your reasoning process
4. Be explicit about your reasoning strategy"

    # Call LLM
    local response=$(llm -m "$model" "$augmented_prompt")
    
    # Record this turn
    memento_record "user" "$prompt"
    memento_record "assistant" "$response" "Standard reasoning"
    
    echo "$response"
}

echo "Memento Agent loaded. Commands: memento_run <prompt>, memento_extract_patterns, memento_self_correct, memento_insight <insight>"
