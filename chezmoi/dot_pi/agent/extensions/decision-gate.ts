import { estimateTokens, type ExtensionAPI } from "@earendil-works/pi-coding-agent";

const COMMIT_TOOLS = new Set(["edit", "write", "investigation"]);
const DEFAULT_FIRST_TOKENS = 100_000;
const DEFAULT_REPEAT_TOKENS = 50_000;

function envInt(name: string, fallback: number): number {
  const raw = process.env[name];
  if (!raw) return fallback;
  const parsed = Number(raw);
  return Number.isFinite(parsed) && parsed >= 0 ? Math.floor(parsed) : fallback;
}

function isScratchPath(path: unknown): boolean {
  if (typeof path !== "string") return false;
  const norm = path.replace(/\\/g, "/").toLowerCase();
  return (
    norm.endsWith("/notes.md") ||
    norm === "notes.md" ||
    norm.endsWith("/.git/info/exclude") ||
    norm === ".git/info/exclude"
  );
}

export default function decisionGate(pi: ExtensionAPI) {
  const firstTokens = envInt("PI_DECISION_GATE_TOKENS", DEFAULT_FIRST_TOKENS);
  const repeatTokens = envInt("PI_DECISION_GATE_REPEAT_TOKENS", DEFAULT_REPEAT_TOKENS);
  if (firstTokens === 0) return;

  let exploreTokens = 0;
  let nextThreshold = firstTokens;
  let hasEdited = false;
  let investigationActive = false;
  let pendingPause = false;
  let pauseMessage = "";
  const callPaths = new Map<string, string>();

  function resetTurnCycle() {
    exploreTokens = 0;
    nextThreshold = firstTokens;
    hasEdited = false;
    pendingPause = false;
    pauseMessage = "";
    callPaths.clear();
  }

  function resetSession() {
    investigationActive = false;
    resetTurnCycle();
  }

  pi.on("session_start", resetSession);
  pi.on("session_tree", resetSession);
  pi.on("session_compact", () => {
    pendingPause = false;
    exploreTokens = 0;
    nextThreshold = firstTokens;
  });

  pi.on("message_end", ({ message }) => {
    if (message.role === "user") {
      resetTurnCycle();
      return;
    }
    if (investigationActive) return;
    if (message.role === "assistant") {
      if (!hasEdited) exploreTokens += estimateTokens(message);
      for (const c of message.content) {
        if (c.type === "toolCall" && (c.name === "edit" || c.name === "write") && typeof c.arguments?.path === "string") {
          callPaths.set(c.id, c.arguments.path);
        }
      }
      return;
    }
    if (message.role !== "toolResult") return;
    if (!message.isError && message.toolName === "investigation") {
      // pi-investigation owns decision gating once armed in this session.
      investigationActive = true;
      pendingPause = false;
      return;
    }
    if (!message.isError && (message.toolName === "edit" || message.toolName === "write")) {
      const targetPath = callPaths.get(message.toolCallId);
      callPaths.delete(message.toolCallId);
      if (!isScratchPath(targetPath)) {
        hasEdited = true;
        pendingPause = false;
        return;
      }
    }
    if (hasEdited) return;
    const text = message.content
      .filter((c): c is { type: "text"; text: string } => c.type === "text")
      .map(c => c.text)
      .join("\n");
    exploreTokens += Math.ceil(text.length / 4);
    if (!pendingPause && exploreTokens >= nextThreshold) {
      const k = Math.round(exploreTokens / 1000);
      pendingPause = true;
      pauseMessage =
        `Decision pause (~${k}k tokens of exploration without an edit or final answer): ` +
        "If your verified source evidence already explains the cause or answers the request, " +
        "stop exploring and act now (call edit/write or give your final answer). " +
        "If one specific missing fact still blocks the decision, state it and retry only that targeted lookup.";
      nextThreshold = exploreTokens + repeatTokens;
    }
  });

  pi.on("tool_call", event => {
    if (investigationActive || hasEdited || !pendingPause) return;
    if (COMMIT_TOOLS.has(event.toolName)) {
      const inputPath = (event.input as { path?: unknown } | undefined)?.path;
      if ((event.toolName === "edit" || event.toolName === "write") && !isScratchPath(inputPath)) {
        pendingPause = false;
      }
      return;
    }
    pendingPause = false;
    return { block: true, reason: pauseMessage };
  });
}
