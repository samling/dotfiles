# Pi Permissions

For a new Pi agent, use **Auto-approve Pi and subagent requests** in the composer. The switch selects the host’s `pi-auto` provider (Pi with `--auto-approve`) or ordinary `pi`. To save this behavior in a Paseo agent profile, choose **Pi Auto-Approve** as the provider. It starts each Pi process with automatic approval for ordinary prompts, including forwarded subagent requests. Explicit denials remain in effect. A session override can reset when Pi restarts.

Open **Permissions** in an idle Pi agent’s composer to check or change auto-approval for that session. Pi reports the resulting scopes in the conversation. The menu does not track a persistent mode.

- **Turn off auto-approval** clears all scopes and restores the usual permission rules.
- **Auto-approve this agent’s requests** adds approval for the agent’s own requests.
- **Auto-approve subagent requests** adds approval for requests forwarded by subagents.
- **Auto-approve both** enables both scopes.

To switch from one scope to the other, turn off auto-approval first. Explicit denials still apply. Settings last only for the current Pi session. The session menu appears after agent creation and is disabled while the agent is busy.

Requires Paseo 0.19.2 or later and Pi with the auto-approve command from `@gotgenes/pi-permission-system`. The client reads agent snapshots and command names through Paseo, then sends the selected extension command to the corresponding Pi agent. It has no backend or external network service. Changing the draft toggle switches its provider and preserves the prompt, model and thinking level.

For local development use Node 22.23 or newer, run `npm ci`, then `npm run typecheck` and `npm test`.
