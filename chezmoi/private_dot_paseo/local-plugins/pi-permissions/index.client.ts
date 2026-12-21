import { createElement } from "react";
import { useComposer, type PluginClientContext } from "@getpaseo/plugin/client";
import { Toggle } from "@getpaseo/plugin/client/ui";
import { launchControl, registerMenus } from "./client/permissions";

function LaunchToggle() {
  const control = launchControl(useComposer());
  return control ? createElement(Toggle, control) : null;
}

export default function contribute(client: PluginClientContext) {
  const removeToggle = client.addComposerItem({ id: "pi-auto-approve", Component: LaunchToggle });
  const removeMenus = registerMenus(client);
  return () => {
    removeToggle();
    removeMenus();
  };
}
