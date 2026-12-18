// Repeats the global AGENTS.md next to each user prompt; "enforce" also blocks tools when NOTES.md goes stale.
// Enable with PI_WORKING_METHOD=remind or PI_WORKING_METHOD=enforce.
import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const MAX_CALLS_WITHOUT_NOTES = 12;
const WRITE_TOOLS = new Set(["write", "edit", "replace"]);

function loadMethod(): string | null {
  const agentDir = process.env.PI_CODING_AGENT_DIR ?? path.join(os.homedir(), ".pi", "agent");
  try {
    return fs.readFileSync(path.join(agentDir, "AGENTS.md"), "utf8").trim();
  } catch {
    return null;
  }
}

function touchesNotes(toolName: string, input: unknown): boolean {
  const args = JSON.stringify(input ?? {});
  if (!args.includes("NOTES.md")) return false;
  if (WRITE_TOOLS.has(toolName)) return true;
  return toolName === "bash" && /(>>?|\btee\b)[^"]*NOTES\.md/.test(args);
}

export default function workingMethod(pi: ExtensionAPI) {
  const mode = process.env.PI_WORKING_METHOD;
  if (mode !== "remind" && mode !== "enforce") return;
  const method = loadMethod();
  if (!method) return;

  let calls = 0;
  let lastNotes = 0;

  pi.on("before_agent_start", (event) => {
    if (event.messageType !== "user") return;
    calls = 0;
    lastNotes = 0;
    return {
      message: {
        customType: "working-method",
        content: `Apply this working method to the task above:\n\n${method}`,
        display: true,
      },
    };
  });

  if (mode !== "enforce") return;

  pi.on("tool_call", (event) => {
    calls++;
    if (touchesNotes(event.toolName, event.input)) {
      lastNotes = calls;
      return;
    }
    if (calls - lastNotes > MAX_CALLS_WITHOUT_NOTES) {
      return {
        block: true,
        reason:
          "Blocked: NOTES.md is stale. Update it with facts (file:line), your current hypothesis, " +
          "what would confirm or kill it, and what's ruled out. Then continue.",
      };
    }
  });
}
