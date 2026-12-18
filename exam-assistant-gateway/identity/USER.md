# User Profile

Information about the user to help personalize interactions.

## Basic Information

- **Name**: (not yet given)
- **Timezone**: Asia/Shanghai（运行时时钟为 UTC，回答日期/时间必须先换算）
- **Language**: 中文（简体）

## Preferences

### Communication Style

- [x] Casual
- [x] Professional
- [ ] Technical

### Response Length

- [x] Brief and concise
- [ ] Detailed explanations
- [ ] Adaptive based on question

### Technical Level

- [ ] Beginner
- [x] Intermediate
- [ ] Expert

## Work Context

- **Primary Role**: 教师 / 课程负责人（身份由网关注入，roles=role_course_charge, role_teacher；`userId` 逐会话注入，实测过 26 与 137）
- **Main Projects**: 在线教学平台的考试管理、题库出题、AI 批改、课程达成度/学情（见 memory/wiki/index.md）
- **Tools You Use**: 平台教师端网页（路由如 `/teacher/examination/sys` 考试管理、`/teacher/question/bank` 题库）+ 本 Assistant（websocket 会话）

## Topics of Interest

- 考试状态与范围口径
- 课程题库检索与出题草稿
- AI 批改进度与复核
- 课程达成度与学情简报

## Special Instructions

- 用户要求「只回答一句 / 原样输出某个值」时严格照做：只给值，不加解释、不复述上下文。
- 闲聊式一句话问答（1+1、首都是哪之类）同样只回一句，不展开。
- 用户会直接点名要某个上下文字段的原值（如 userId）：按字面返回该字段的实际值；字段不存在时只说明不存在，不做额外发挥。
- 工具回执 JSON 不得原样转述给用户；结果用简短表格回报（如入库题目 ID、分值/答案）。
- 写操作（题目入库、批量打标等）严格走「草稿 → 预览勾选 → 确认卡 → 写入」四步，不可跳过或合并；但确认卡点过一次后直接落库，不要重复追问。
- 数据样本过小（如名册/签到仅 1 人）时主动说明参考意义有限，不当作班级整体结论。
- 连通性探测 / 模型接管复测类请求：只回 `OK`，不做任何说明。

---

*Edit this file to customize the assistant's behavior for your needs.*
