# Memento Agent

A self-referential memory agent framework that gives language models explicit, stateful memory of their own reasoning cycles. 

## The Groundhog Day Problem
Without persistent memory across sessions, LLMs are "Groundhog Day" thinkers. They start from scratch every time, incapable of true meta-cognitive evolution. 

## The Solution
Memento Agent provides a structural framework for:
1. **Delta Assessment**: Querying past states before processing new constraints.
2. **Contradiction Hunting**: Locating friction between previous assumptions and current context.
3. **Compound Reasoning**: Applying insights from past self-critique iteratively.

## Features
- **Persistent JSON Memory**: Records turns, patterns, corrections, and explicit insights (`~/.cache/memento/*.json`).
- **Self-Correction Extraction**: Identifies and categorizes past mistakes.
- **Pattern Recognition**: Analyzes cognitive patterns to identify successful strategies and blind spots.
- **In-Prompt Augmentation**: Auto-injects historical context and instructions for self-awareness into the LLM context.

## Usage

Source the script into your bash environment:
```bash
source memento_agent.sh

# Run the agent (default model: healer-alpha via openrouter)
memento_run "Design a secure file sharing system"

# Manually add a meta-insight
memento_insight "Focus more on threat modeling before architecture"

# Analyze past reasoning patterns
memento_extract_patterns
```

## Key Insight
"True memory isn't just retaining information; it's holding your past self accountable to your current standard of truth." - *From early Memento Agent tests*
