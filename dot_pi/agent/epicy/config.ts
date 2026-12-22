// ~/.pi/agent/epicy/config.ts (managed by chezmoi: dotfiles/dot_pi/agent/epicy/config.ts)
// Type autocomplete: cd ~/.pi/agent/epicy && npm i -D @epicy/config
import { defineConfig } from "@epicy/config"

const READ_TOOLS = ["read", "grep", "find", "ls"] as const
const WORK_TOOLS = [...READ_TOOLS, "edit", "write", "bash"] as const

export default defineConfig({
  version: 1,

  subagents: {
    enabled: true,
    providerPolicy: "allowlist",
    allowedModels: [
      "opencode-go/deepseek-v4.1-flash",
      "anthropic/claude-opus-5-5",
      "openai-codex/gpt-6.3-astra",
    ],
    personas: {
      explorer: {
        description: "Explore local code and report files and symbols",
        tools: READ_TOOLS,
        model: "opencode-go/deepseek-v4.1-flash",
        thinking: "high",
        instructions:
          "Read the code and report what you found; never change a file. Answer with: status, summary, evidence (file and symbol), open questions.",
      },
      worker: {
        description: "Implement scoped changes and run verification commands",
        tools: WORK_TOOLS,
        model: "opencode-go/deepseek-v4.1-flash",
        thinking: "high",
        instructions:
          "Implement only the requested scope cleanly and verify your changes. Report touched files and test output.",
      },
      reviewer: {
        description: "Review a change independently: file, line, severity",
        tools: READ_TOOLS,
        model: "anthropic/claude-opus-5-5",
        thinking: "medium",
        instructions:
          "Judge the change and the files it touches on your own; never run project code or change a file. Evidence is a file, a line and a severity.",
      },
      planner: {
        description: "Compare designs and outline implementation plans",
        tools: READ_TOOLS,
        model: "openai-codex/gpt-6.3-astra",
        thinking: "medium",
        instructions:
          "Inspect the codebase and propose concrete options, constraints and steps without modifying files.",
      },
    },
  },

  defaultMode: "none",

  modes: {
    chat: {
      description: "Chat with read-only tools",
      aliases: ["c"],
      tools: { allow: READ_TOOLS },
    },
    orchestrate: {
      description: "Coordinate work and delegate edits to subagents",
      aliases: ["o"],
      tools: { deny: ["edit", "write"] },
      personas: ["explorer", "planner", "worker", "reviewer"],
      instructions:
        "Coordinate work without editing files directly. Delegate code exploration, scoped edits, and independent review to subagents.",
    },
  },
})
