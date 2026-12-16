# pstack model configuration (DSH). One line per role. Delete a line to fall back to the skill default.
# A role value is <provider>/<model>@<reasoning effort>; DSH's subagent takes provider, model, and reasoning_effort as separate arguments.
# `inherit-parent` or `auto`: run the role on the parent chat model, so omit all three arguments.
# List entries in a panel role each get one subagent.
# defaults: 3
# budget: large (max)
# 全部走 WorkBuddy 本地反代（workbuddy provider），不经 DEEPSEEK_API_KEY / deepseek-account。
# 反代 v2 不转发 reasoning_effort，effort 仅影响 DSH 侧展示；模型侧由 ACP 会话决定。
feature, refactoring: workbuddy/deepseek-v4.1-flash@max
bug-fix: workbuddy/deepseek-v4.1-flash@max
perf-issue: workbuddy/max-model@max
hillclimb: workbuddy/hy4flash@high
judgment and prose: workbuddy/deepseek-v4.1-flash@max
arena runners: workbuddy/deepseek-v4.1-flash-sg@high, workbuddy/hy4flash@max
arena cross-judge pool: workbuddy/gpt-6.2-sol@high, workbuddy/gemini-4-hydrogen@max
swarm workers: workbuddy/hy4flash@high
interrogate reviewers: workbuddy/deepseek-v4.1-flash@high, workbuddy/kimi-k3.1-pro@max
# WorkBuddy 反代已提供多厂牌模型（OpenAI / Gemini / Kimi / GLM / MiniMax 等），可真正跑跨厂牌评审与模型竞速。
