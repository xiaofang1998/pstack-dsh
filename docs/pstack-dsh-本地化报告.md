# pstack → DSH 本地化报告

结论：25 个文件改完，24 项自动验收全部通过，DSH 三层机制（技能加载、模型路由、全局规则自动加载）都做了实测。

## 一、改了什么

### 1. 子代理调用

Cursor 的 `Task` / `subagent_type` 在 DSH 没有对应参数。统一改为 `subagent`：

| Cursor | DSH |
|---|---|
| `Task({ subagent_type: "poteto-agent" })` | `subagent({ name, description, prompt })` |
| `model: "claude-opus-5-5-xhigh-fast"` | `provider` + `model` + `reasoning_effort` |
| `run_in_background: true` | 默认异步，完成时回报 |
| `readonly: true` | 无此参数，改为提示词里写只读、不给写任务 |
| `environment: "cloud"` | 本地子代理 + `create_worktree` |
| 无 | `list_agents` / `send_message` 协调、`team_task_*` 带 `blocked_by` 与 `write_scopes` 排序 |

### 2. 模型清单与配置

- 探测改用 `list_subagent_models()` → `({ provider })` → `({ provider, model })` 三级。
- 配置写入 `~/.dsh/pstack-models.md`，取值格式 `<provider>/<model>@<effort>`。
- `~/.dsh/AGENTS.md` 加一段带 `<!-- pstack:begin/end -->` 标记的指针；DSH 在每个会话把它当用户级工作区指令加载。

### 3. 会话记录

Cursor 的 `agent-transcripts/` 换成 DSH 的真实位置：`~/.dsh/sessions/--<slug>--/<session-dir>/session.v4.jsonl.zstd`。实测该文件是 zstd 流（魔数 `28 b5 2f fd`），已注明需先解压再解析，这条写进了 `recall`、`reflect`、`show-me-your-work`、`eval`、`session-pickup`。

### 4. 技能目录

项目 `.dsh/skills/`、用户 `~/.dsh/skills/`。依据是 DSH 技能提供方的扫描顺序：`project-dsh` rank 100 → `project-agents` 200 → `user-dsh` 400。

### 5. 结构化提问

`AskQuestion` / `allow_multiple` → `ask_user_question` / `multi_select: true`。

### 6. Cursor 专有能力的去向

| Cursor 专有 | DSH 处理 |
|---|---|
| `/loop` | `schedule_create` 定时任务 |
| `/deslop`（cursor-team-kit） | `unslop` 技能 |
| `control-ui` / `control-cli` | Playwright / CDP 浏览器、终端直接跑 |
| `/visualize` | Mermaid 或脚本出图 |
| Custom Modes | agent preset |
| Bugbot | 独立 reviewer 子代理 |
| Automations | 定时任务 / automation task |
| `/create-skill` | 手写 `<name>/SKILL.md` |
| Routines 与 `api2.cursor.sh` webhook | 不可用。`make-bot-ui` 顶部已声明，并把后续步骤标为 Cursor-only 参考 |

## 二、测试

### 静态验收（24 项，全通过）

- 配置记录：文件存在、`# defaults: 3`、`# budget` 唯一、9 个角色齐全、11 个取值都能在已安装的 provider/model/effort 里解析。
- 自动加载：`~/.dsh/AGENTS.md` 标记成对且指向配置文件。
- 技能树：62 个技能 frontmatter 完好、无 BOM 混入。
- 本地化覆盖：凡是提到 Cursor 的文件都同时提到 DSH；`cursor-agent`、`.cursorrules`、`Cmd+Shift+I`、`update_state`、`.mdc`、`alwaysApply` 只出现在已给出 DSH 答案的位置。
- 逐文件映射：8 个核心文件各有针对性的关键词断言。

### 一致性验收

- 57 条规则的事后条件全部成立。
- 对已安装树重复执行补丁：`applied=0 skipped=57`，幂等。
- 已安装树与「上游提交 + 补丁」逐字节一致，125 个 md 文件 0 差异。

### 功能实测

- `skill` 工具加载 `setup-pstack`，返回内容已含 DSH 路径与 DSH 模板，说明 DSH 解析修改后的 SKILL.md 正常。
- 按配置记录的三元组真起了一个子代理（`deepseek-account` / `deepseek-flash` / `low`），返回 `OK`，说明该格式可直接用作 pstack 的角色路由。
- 写入 `~/.dsh/AGENTS.md` 后，本会话立即收到了 pstack 指针作为工作区指令，说明「自动加载」这一环在 DSH 成立。

### 过程中的一次返工

第一版补丁脚本没有幂等保护，重复执行把 poteto-mode 的 DSH 段落插了两次。已改为「替换结果已存在则跳过」，并以 pstack 上游提交 `2a56216` 的干净检出重建这 25 个文件，再逐字节比对确认无残留重复、无上游内容被回退。

## 三、已知限制

1. 本机只有 `deepseek-account/deepseek-flash` 一个模型，`arena` 的跨厂牌评审、模型竞速、`interrogate` 的多模型对抗都退化。配置记录里写明「不能假装评审是独立的」。
2. Cursor 的 Routines webhook 在 DSH 完全没有入口，`make-bot-ui` 只剩 UI 那一半可用。
3. pstack 的 `disable-model-invocation`、`icon`、`color` 是 Cursor 插件的前端提示字段，DSH 会忽略，未作改动。
4. 补丁只覆盖已安装的 pstack；上游更新后需重跑 `~/.dsh/pstack-dsh/patch/apply.ps1`。
