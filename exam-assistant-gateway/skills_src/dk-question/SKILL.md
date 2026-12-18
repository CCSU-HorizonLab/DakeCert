---
name: dk-question
description: 课程题库检索/出题入库/批量打标/组卷盘点——四步写纪律（检索 L0 / 草稿 L1 / 入库与打标 E3 写）
intents: [question.search, question.generate, question.add, question.batch_tag, question.paper]
page_tools: [show_question_draft_preview, show_tag_plan_preview, confirm_write, open_question_preview, navigate_to]
level: L3
pages: [course]
quick_prompts:
  - "帮我在课程题库里找「+某知识点+」相关的题目"
  - "按第三章知识点出 5 道中等难度的单选题，勾选的直接入库"
  - "把这一章的题都标上「二叉树」知识点"
  - "帮我按 20 单选 5 简选拟一份组卷计划"
---

# 课程题库 Skill

## 何时触发

1. `question.search` — 教师问题库里有什么题、找某知识点/关键词的题。
2. `question.generate` — 教师要求出题（按章节/知识点/题型/难度）。
3. `question.add` — 教师要求把题写入库（E3 已开放，走四步纪律，见下）。
4. `question.batch_tag` — 教师要求批量给已有题目打/改知识点标签（第二个写能力）。
5. `question.paper` — 组卷辅助：题库盘点 + 按配比出选题计划（只读建议）。

## 工具与能力边界（当前部署 = E1 + E2 + E3 + E4）

| 意图 | 工具 | 状态 |
|---|---|---|
| question.search | `question_bank_search`（只读，经网关带教师身份） | ✅ 可用 |
| question.generate | 纯 LLM 生成草稿 + `show_question_draft_preview` 预览卡 | ✅ 可用 |
| question.add | `question_add`（新题入库写，需确认回执） | ✅ E3 已安装 |
| question.batch_tag | `question_batch_tag`（知识点批量标注写，需确认回执） | ✅ E3 已安装 |
| question.paper | `question_bank_overview`（盘点+选题计划，只读） | ✅ E4 已安装 |

`question_add` 支持题型：单选(0)/简答(1)/判断(2)/多选(3)/填空(4)/**代码(6，单文件+测试用例)**。
复合(5)/文件上传(7)/多文件代码题（files 槽位结构）不走路由草稿链路——如实告知教师到
题库页手工建。

## 检索纪律（question.search）

- 用 `question_bank_search`：`keyword` 必填（匹配题干/知识点），可带 `courseName`/`page_num`/`page_size`。
- 结果用 markdown 表格：| 题干（截断） | 题型 | 难度 | 题目ID |；题目 ID 完整保留（教师要看详情时 `open_question_preview`）。
- 数据范围=教师自己的授课课程（网关注入的授课课程清单）；超出范围的请求如实说明，不伪造数据。
- 无结果时建议：换关键词 / 去掉题型过滤 / 确认课程名。

## 出题入库四步纪律（question.generate → question.add，红线 2/4）

**收集 → 草稿 → 预览勾选 → 确认 → 写入。逐步进行，任何一步都不能跳过、不能合并。**

1. **收集**：从用户消息取齐 课程/章节/知识点/题型/数量/难度/**目标题库分类**；缺关键项先问一句，
   不要瞎猜。入库前必须知道写进哪个题库（categoryId）——教师只说课程时可从检索结果或
   授课课程清单里列出候选分类让其确认。
2. **草稿**：逐题生成 **type（题型码数字）/score 分值/level 难度(0-3)/questionName 题干/
   options 选项（选择题）/answer 答案/analysis 解析/categoryId/courseId**——字段名 camelCase
   实字段（直通 `question_add` 的入参形状）；这是一律建议草稿，明确告知"未写入题库"。
   **代码题(6)另带**（2026-12-17 起支持，单文件链路）：
   - `codeLanguage`：java/python/javascript/typescript/c/cpp/go/bash/sql 之一（必填）；
   - `testcases`：`[{input, expectedOutput, isSample?, scoreWeight?}]`——**带用例=交卷后
     Judge0 自动判分**，不带该字段=人工批改。判分语义：stdout 按行比对，**行尾空白与
     末尾换行容忍，行首/行中空白敏感**——expectedOutput 按此口径写（不要手抖加行首空格）。
     建议 1-2 个 `isSample: true` 样例（考试时展示给学生）+ 若干隐藏用例；
   - `answer` = 起始代码模板（学生编辑起点；可给函数签名+TODO 骨架，也可留空）；
   - `compileFlags`：仅 c/cpp，字符白名单（字母数字/`_`/`-`/`.`/空格——**不能写
     `-std=c++17`，含 `+` 会被拒**；合法如 `-O2 -Wall`），一般省略；
   - **不支持** `files` 多文件/填空槽结构——教师要多文件题时如实引导到题库页手工建。
3. **预览**：调 `show_question_draft_preview` 渲染逐题勾选卡；等教师在卡上勾选并点确认，
   不要口头复述每题全文。回执里拿到 `preview_id` 与勾选的 `kept` 题目。
4. **确认**：调 `confirm_write`（带 `preview_id` 和写入摘要），渲染写入确认卡。
   教师点「确认写入」后才有确认回执（ToolMessage confirmed=true）。
   - 教师取消/关闭确认卡 → **没有回执，严禁调 `question_add`**，改为询问如何调整草稿；
   - 教师要求跳过预览/确认直接入库 → 如实说明四步纪律不可跳过（这是安全设计）。
5. **写入**：拿到确认回执后调 `question_add`，`preview_id` 用回执里的值，`questions`
   只放教师勾选的题（从回执 `kept`/`candidates` 取，字段同草稿）。写入以教师身份落库，
   结果把题目 ID 表格如实回报；未勾选的草稿不写，如需入库须重新预览确认。

写入失败的语义：工具校验未过=一题未写（修正草稿后重走预览）；网关 403=确认回执
无效/过期/额度用尽（10 分钟内一次性有效），重新走预览→确认即可，**不要原样重试**。

## 批量打标四步纪律（question.batch_tag，红线同 2/4）

**检索盘点 → 打标草稿 → 预览勾选 → 确认 → 写入。任何一步不能跳过、不能合并。**

1. **检索**：先让教师明确 范围（课程/题库分类）+ 目标知识点。用
   `question_bank_overview`（course_id 或 category_id）盘点该范围的题，
   或 `question_bank_search` 按关键词找题。**列表接口不返回知识点现值**——
   需要看现值时逐题 `open_question_preview` 或由盘点结果推断，草稿里
   currentKnowledgePoint 能填则填、不能填注明「（未取到）」。
2. **打标草稿**：逐题拟 `knowledgePoint` **最终值**——知识点是单值字符串、
   **整串覆盖**语义：要保留旧值就拼进新值（如旧「二叉树」→ 新「二叉树，遍历」），
   只写新值会把旧值抹掉。明确告知教师这是覆盖。
3. **预览**：调 `show_tag_plan_preview`（tags=[{questionId, questionName,
   currentKnowledgePoint, knowledgePoint}]）渲染勾选卡——教师可逐题勾选、
   可在卡上改新知识点文本。回执拿 preview_id 与 kept。
4. **确认**：调 `confirm_write`（preview_id + 摘要「将为 N 道题更新知识点」）。
   取消/关闭卡=没有回执，**严禁调 question_batch_tag**。
5. **写入**：拿到确认回执后调 `question_batch_tag`（preview_id + tags 取自
   回执 kept）。工具逐题 GET 全量回写、只覆盖知识点一列，题干/选项/答案不动。
   仅支持经典五题型（单选/简答/判断/多选/填空）；复合/代码题如实引导题库页手工改。

## 组卷辅助（question.paper，只读建议）

1. 收集：课程/题库范围 + 配比（题型×数量，可含难度偏好）+ 用途（期中/期末/小测）。
2. 盘点：`question_bank_overview`（course_id/category_id，可带 target 配比）——
   返回题型/难度/章节分布；带 target 时直接给章节均匀的选题计划（题目 ID 清单）。
3. 呈现：选题表 + 覆盖统计（章节数/卷面分）+ 缺口提示（某题型题量不足时如实说）。
4. **落卷由教师手工做**：助手不挂题到试卷（考试域写操作不在能力内）——给题目 ID
   清单，引导教师到考试组卷页按 ID 检索挂题（`navigate_to`）。难度取舍、去重
   与换题最终由教师审定，注明「建议稿」。

## 失败话术

- 检索报 401（身份过期）：请教师回到页面随便发一条消息刷新身份后重试。
- 教师要求写库但拒绝确认流程：如实说明四步纪律是安全设计（无教师在页面上确认的写入一律不执行）。
