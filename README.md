# pstack for DeepSeek Harness (DSH)

把上游 [backnotprop/pstack](https://github.com/backnotprop/pstack)（为 Cursor 编写）的技能树适配到 DeepSeek Harness 的版本，基于上游提交 `2a5621683e2bbb274efea8b52dd69f5beef6c25f`（59 个技能）。

## 适配内容

- 子代理调用：`Task` / `subagent_type` → DSH 的 `subagent({ name, description, prompt })`；模型改用 `provider`、`model`、`reasoning_effort` 三个独立参数。
- 模型路由：探测改用 `list_subagent_models()` 三级查询；角色配置写入 `~/.dsh/pstack-models.md`，取值格式 `<provider>/<model>@<reasoning effort>`。
- 自动加载：`~/.dsh/AGENTS.md` 中加入带 `<!-- pstack:begin/end -->` 标记的指针，DSH 会在每个会话作为用户级工作区指令加载它。
- 会话记录：Cursor 的 `agent-transcripts/` 换成 `~/.dsh/sessions/--<slug>--/<session-dir>/session.v4.jsonl.zstd`，并注明文件是 zstd 流，需要先解压再解析。
- 技能目录：项目 `.dsh/skills/`、用户 `~/.dsh/skills/`。
- 结构化提问：`AskQuestion` / `allow_multiple` → `ask_user_question` / `multi_select: true`。
- Cursor 专有能力（`/loop`、Custom Modes、Bugbot、Automations、Routines webhook 等）逐项给出 DSH 去向或明确标为不可用。

完整改动说明与验收记录见 [docs/pstack-dsh-本地化报告.md](docs/pstack-dsh-本地化报告.md)。

## 目录结构

| 路径 | 说明 |
|---|---|
| `skills/` | 59 个适配后的 pstack 技能，每个目录含 `SKILL.md` 及该技能自带的参考文件 |
| `patch/rules.json` | 57 条字面替换规则，一次运行即得到最终状态 |
| `patch/apply.ps1` | 应用规则；替换结果已存在则跳过，可重复运行（幂等） |
| `patch/postcheck.ps1` | 校验每条规则都已反映在技能树中 |
| `verify.ps1` | 结构、frontmatter、Cursor 残留、逐文件 DSH 映射与配置记录验收 |
| `config/pstack-models.example.md` | 模型路由配置示例，复制为 `~/.dsh/pstack-models.md` 后按本机可用模型修改 |
| `config/AGENTS-snippet.md` | 追加到 `~/.dsh/AGENTS.md` 的自动加载指针 |
| `docs/` | 本地化报告 |

## 安装

```powershell
# 1. 克隆仓库
git clone https://github.com/xiaofang1998/pstack-dsh.git
cd pstack-dsh

# 2. 安装技能（复制到 DSH 用户级技能目录）
New-Item -ItemType Directory -Force "$HOME\.dsh\skills" | Out-Null
Copy-Item -Recurse -Force .\skills\* "$HOME\.dsh\skills\"

# 3. 写入模型路由配置（按本机可用 provider/model 修改）
Copy-Item .\config\pstack-models.example.md "$HOME\.dsh\pstack-models.md"

# 4. 追加自动加载指针到 ~/.dsh/AGENTS.md
Get-Content .\config\AGENTS-snippet.md -Raw | Add-Content "$HOME\.dsh\AGENTS.md" -Encoding UTF8
```

模型取值必须对应 `list_subagent_models()` 查到的 `provider`、`model` 和 `reasoning_effort`，否则 `subagent` 调用会失败。

## 验收

```powershell
# 检查技能树中的规则是否生效（默认检查 ~/.dsh/skills）
& .\patch\postcheck.ps1

# 完整验收；-SkillsRoot 可指向任意已安装或已克隆的技能树
& .\verify.ps1 -SkillsRoot .\skills
```

`verify.ps1` 的参数：

- `-SkillsRoot`：技能树路径，默认 `~/.dsh/skills`
- `-ModelsFile`：模型配置，默认 `~/.dsh/pstack-models.md`；文件不存在时跳过配置项检查
- `-AgentsFile`：自动加载指针文件，默认 `~/.dsh/AGENTS.md`；文件不存在时跳过该项检查

## 上游更新后重新打补丁

```powershell
# 1. 重新安装上游技能，会覆盖 ~/.dsh/skills 下的 pstack 文件
npx skills add backnotprop/pstack

# 2. 重新应用本地化补丁
& .\patch\apply.ps1

# 3. 验收
& .\patch\postcheck.ps1
& .\verify.ps1
```

`apply.ps1` 接受 `-SkillsRoot`，可先在一份干净检出上试跑：

```powershell
& .\patch\apply.ps1 -SkillsRoot 'C:\tmp\pstack\skills'
```

## 已知限制

- 可用模型取决于本机 provider 配置；只有一个模型时，`arena` 的跨厂牌评审、模型竞速和 `interrogate` 的多模型对抗会退化，配置记录中不应假装评审是独立的。
- Cursor 的 Routines webhook 在 DSH 没有对应入口，`make-bot-ui` 只剩 UI 部分可用。
- pstack 的 `disable-model-invocation`、`icon`、`color` 是 Cursor 插件前端提示字段，DSH 会忽略，未作改动。
- `patch/` 只覆盖已安装的 pstack 技能；上游更新后需重新执行补丁。

## 许可

上游 pstack 采用 MIT 许可，本仓库保留其 [LICENSE](LICENSE)。
