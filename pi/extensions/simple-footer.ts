import type { AssistantMessage } from "@earendil-works/pi-ai";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { truncateToWidth } from "@earendil-works/pi-tui";

function formatTokens(value: number): string {
  if (value < 1_000) return `${value}`;
  if (value < 1_000_000) return `${(value / 1_000).toFixed(value < 10_000 ? 1 : 0)}k`;
  return `${(value / 1_000_000).toFixed(value < 10_000_000 ? 1 : 0)}M`;
}

function shortenPath(path: string): string {
  const home = process.env.HOME;
  if (home && path === home) return "~";
  if (home && path.startsWith(`${home}/`)) return `~/${path.slice(home.length + 1)}`;
  return path;
}

function compactStatus(status: string): string {
  return status
    .replace(/\x1b\[[0-?]*[ -\/]*[@-~]/g, "")
    .replace(/^🔌\s*/, "")
    .replace(/^MCP:\s*/i, "MCP ")
    .replace(/\s*↻\s*/g, " ↻")
    .replace(/\s+/g, " ")
    .trim();
}

export default function (pi: ExtensionAPI) {
  pi.on("session_start", (_event, ctx) => {
    if (ctx.mode !== "tui") return;

    ctx.ui.setFooter((tui, theme, footerData) => {
      const unsubscribe = footerData.onBranchChange(() => tui.requestRender());

      return {
        dispose: unsubscribe,
        invalidate() {},
        render(width: number): string[] {
          let input = 0;
          let output = 0;
          let cost = 0;

          for (const entry of ctx.sessionManager.getBranch()) {
            if (entry.type !== "message" || entry.message.role !== "assistant") continue;
            const message = entry.message as AssistantMessage;
            input += message.usage.input;
            output += message.usage.output;
            cost += message.usage.cost.total;
          }

          const usage = ctx.getContextUsage();
          const branch = footerData.getGitBranch();
          const statuses = footerData.getExtensionStatuses();
          const mcp = statuses.get("mcp");
          const codex = statuses.get("usage");

          const location = [
            shortenPath(ctx.cwd),
            branch,
          ].filter(Boolean).join(" · ");

          const model = [
            ctx.model?.id ?? "no-model",
            ctx.thinkingLevel,
          ].filter(Boolean).join(" · ");

          const primary = truncateToWidth(
            theme.fg("muted", [location || "-", model].join(" · ")),
            width,
          );

          const context = usage?.percent == null
            ? "-"
            : `${usage.percent.toFixed(1)}%/${formatTokens(usage.contextWindow)}${usage.contextWindow ? " auto" : ""}`;
          const secondaryParts = [
            `↑${formatTokens(input)} ↓${formatTokens(output)}`,
            `$${cost.toFixed(3)}${ctx.model?.provider === "openai-codex" ? " sub" : ""}`,
            context,
            mcp ? compactStatus(mcp) : undefined,
            codex ? compactStatus(codex) : undefined,
          ].filter(Boolean);

          return [
            primary,
            truncateToWidth(theme.fg("dim", secondaryParts.join(" · ")), width),
          ];
        },
      };
    });
  });
}
