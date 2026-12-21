import type { PluginClientContext } from "@getpaseo/plugin/client";

type Agent = {
  id: string;
  workspaceId?: string;
  provider: string;
  status: string;
  archivedAt?: unknown;
};
type Pill = ReturnType<PluginClientContext["addComposerPill"]>;
const command = "permission-system:auto-approve";
const actions = [
  ["status", "Check auto-approval status", "Info"],
  ["off", "Turn off auto-approval", "ShieldCheck"],
  ["on own", "Auto-approve this agent’s requests", "User"],
  ["on forwarded", "Auto-approve subagent requests", "Users"],
  ["on", "Auto-approve both", "ShieldAlert"],
] as const;

export function registerMenus(client: PluginClientContext) {
  const agents = client.paseo.agents;
  const pills = new Map<string, { pill: Pill; workspace: string; provider: string; busy: boolean; idle: boolean }>();
  let disposed = false;

  function remove(id: string) {
    pills.get(id)?.pill.remove();
    pills.delete(id);
  }

  function sync({ id, workspaceId, status, provider, archivedAt }: Agent) {
    if (disposed) return;
    if (!isPi(provider) || !workspaceId || archivedAt || status === "closed") {
      return remove(id);
    }
    const existing = pills.get(id);
    if (existing?.workspace === workspaceId && existing.provider === provider) {
      existing.idle = status === "idle";
      existing.pill.update({ disabled: existing.busy || status !== "idle" });
      return;
    }
    remove(id);

    async function invoke(args: string) {
      const entry = pills.get(id);
      if (!entry || entry.busy || !entry.idle || entry.pill !== pill) return;
      entry.busy = true;
      pill.update({ disabled: true });
      const agent = agents.ref(id);
      try {
        const { commands, error } = await agent.commands();
        if (error) throw new Error(error);
        if (!commands.some(c => c.name.replace(/^\//, "") === command)) {
          throw new Error("Pi did not load @gotgenes/pi-permission-system in this session.");
        }
        await agent.refresh();
        const current = agent.current();
        if (pills.get(id) !== entry || current?.provider !== provider ||
            current.workspaceId !== workspaceId || current.archivedAt || current.status !== "idle") {
          throw new Error("Wait for this Pi session to be idle and try again.");
        }
        await agent.send("/" + command + " " + args, { activeTurnBehavior: "queue" });
      } finally {
        entry.busy = false;
        if (pills.get(id) === entry) pill.update({ disabled: !entry.idle });
      }
    }

    const pill: Pill = client.addComposerPill({
      id: "permissions-" + id, agentId: id, workspaceId,
      button: {
        title: "Pi permissions", label: "Permissions", icon: "Shield",
        disabled: status !== "idle",
        behavior: {
          kind: "menu",
          items: actions.map(([args, title, icon]) => ({
            kind: "item", id: args.replace(" ", "-"), title, icon,
            behavior: { kind: "action", onPress: () => invoke(args) }
          }))
        }
      }
    });
    pills.set(id, { pill, provider, workspace: workspaceId, busy: false, idle: status === "idle" });
  }

  // Do not let a slow initial snapshot overwrite newer live updates.
  let changed: Set<string> | undefined = new Set();
  const unsubscribe = agents.subscribe(update => {
    const id = update.kind === "upsert" ? update.agent.id : update.agentId;
    changed?.add(id);
    if (update.kind === "upsert") sync(update.agent);
    else remove(id);
  });
  async function load() {
    let cursor: string | undefined;
    do {
      const page = await agents.list({ page: { limit: 100, cursor } });
      for (const { agent } of page.entries) if (!changed?.has(agent.id)) sync(agent);
      cursor = page.pageInfo.nextCursor ?? undefined;
    } while (cursor && !disposed);
  }
  void load().catch(error => console.error("Cannot load Pi sessions", error))
    .finally(() => { changed = undefined; });

  return () => {
    disposed = true;
    unsubscribe();
    for (const id of pills.keys()) remove(id);
  };
}


type Composer = ReturnType<typeof import("@getpaseo/plugin/client").useComposer>;

function isPi(provider: string | null) {
  return provider === "pi" || provider === "pi-auto";
}

export function launchControl(composer: Composer) {
  const { provider, model, thinking } = composer.agent;
  if (composer.context === "agent" || !isPi(provider)) return null;
  return {
    title: "Auto-approve Pi and subagent requests",
    icon: "ShieldAlert",
    value: provider === "pi-auto",
    async onValueChange({ value }: { value: boolean }) {
      const target = value ? "pi-auto" : "pi";
      if (target === provider) return;
      // Paseo resets model selection when changing providers.
      await composer.setProvider(target);
      try {
        if (model) await composer.setModel(model);
        if (thinking) await composer.setThinking(thinking);
      } catch (error) {
        if (value) await composer.setProvider("pi");
        throw error;
      }
    }
  };
}
