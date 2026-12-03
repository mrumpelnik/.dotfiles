Use `gh` cli tool for GitHub operations. Clone only when broad source inspection is useful; use `gh api` for targeted files or metadata.

When a subagent is assigned the user's primary task, do not independently plan, investigate, implement, or answer that same task. If a task is big and/or complex split it into work packages and hand to different subagents. Limit parent work to clearly independent work or validation. Wait for the subagent(s) to return before presenting a plan or conclusion, then synthesize their results and avoid repeating their work.

When agents work in parallel, account for shared worktree state: builds/tests run before all delegated work finishes are not final verification. After all agents return, run the final build/tests and route failures to the agent responsible for the relevant implementation to fix, then rerun verification.

Treat sandbox permission errors as a hard boundary, not a problem to work around. Do not infer permission to redirect paths or alter execution context. Do not retry using `/tmp`, an altered `HOME`, redirected caches, or other environment workarounds unless the user explicitly asks for that workaround. Explain the failure and provide the command for the user to run outside the sandbox.
