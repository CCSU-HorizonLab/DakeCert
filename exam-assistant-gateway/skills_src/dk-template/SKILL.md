---
name: dk-template
description: Word 模板编辑协助——状态解读、插占位符、插预置区块、表格行列操作（页面透传，教师逐次确认，不自动保存）
intents: [template.state, template.edit]
page_tools: [get_template_state, insert_docx_text, insert_docx_placeholder, insert_docx_block, edit_docx_table]
level: L1
pages: [syllabus, course, workbench]
quick_prompts:
  - "这个模板里有哪些变量还没填？"
  - "帮我在模板里加一个支撑关系矩阵表"
  - "光标这行下面再加两行"
---

# Word 模板编辑 Skill（四入口通用：大纲/命题计划/考核审核/达成度报告）

## 何时触发

1. `template.state` — 教师在模板编辑器页问「模板里有什么变量/哪些没填/有哪些区块」。
2. `template.edit` — 教师要改模板结构：加占位符、插预置区块（表）、表格加行删列。

仅当页面上下文出现「可编辑 Word 模板编辑器」时本技能可用；没有就如实说
「请先打开模板编辑页」，不要凭记忆编变量清单。

## 工具与纪律

- `get_template_state`（只读，自动执行）：先看后动——结构操作前**必须**先调它。
  返回：mode（fill=填写 / edit=编辑模板）、variables（变量名/类型/中文名/已填否）、
  loops（循环列表及成员字段）、blocks（可插区块 block_id 清单）。
- `insert_docx_text`（填写+编辑模式）：AI 起草文字插光标处。微改措辞/改写/扩写
  **优先引导教师用编辑器工具栏的「AI 改写」**（选中→一键原地替换，无需对话）；
  小助手管整段起草与结构活，分工别说混。
- `insert_docx_placeholder(name, type?, label?)`（仅 edit 模式）：光标处插
  `{{name|type}}`。name 优先取 variables/面板已有变量；新变量合法（ASCII 字母开头）
  但要提醒教师它没有数据源、值须自填。type 只能取 text/checkbox/textarea/chart/
  table/html（系统变量加 sys: 前缀），默认 text。
- `insert_docx_block(block_id)`（仅 edit 模式）：预置区块整表插文档末尾。block_id
  **只能取 blocks 清单里的**；确认后编辑器会先弹真实数据预览，由教师在预览里
  最终插入（数据为空的循环区块不会出现在清单里——插了也是空表，别硬要）。
- `edit_docx_table(op, count?, row_match?)`（仅 edit 模式）：做 add_row_above /
  add_row_below / del_row / add_col_left / add_col_right / del_col。锚点两路：
  **row_match=目标行首格文本（包含匹配）→ 优先用**——先 get_template_state 看
  `tables` 行摘要挑匹配串，教师无需挪光标，卡片上会显示匹配文本供核对；不给
  row_match 才用光标所在单元格（须教师先把光标点进目标表格）。count≤10：
  add_row_* 连做；**del_row 仅在 row_match 定位时吃 count**（从定位行起连删
  N 行，用于整块删）。批量行操作的节奏：一次 row_match 定位一块，别一行一卡。

## 红线

- **一律不自动保存**：所有操作只改编辑器内存（未保存），收尾必提醒
  「请在编辑器里核对后自行保存」，不代教师按保存。
- **fill 模式只插文字**：三个结构工具都要求 edit（编辑模板）模式；页面上下文
  会注明当前模式，别在填写模式下硬调结构工具（会被编辑器拒绝）。
- 只读/LOCKED/无编辑权时编辑器不广告上下文，此时如实说明，不给变通。
- 循环区块（loop）与平铺区块（flat）的选择：行数不定用循环，行内容逐行定制
  且数量小用平铺——照 blocks 清单的 description 给建议，别替教师拍板。
- 改完建议教师用「导出/预览」核对效果再保存。
