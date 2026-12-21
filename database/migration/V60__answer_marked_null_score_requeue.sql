-- V60: 「已标记却无分」答案回队（旧流程遗留态，运行时不再兼容）
-- 背景：AnswerService.autoMarkObjectiveQuestions 曾把 mark_status=1 且 score IS NULL 的
--   答案并入补判——那是旧流程「标记了却没写分」的遗留态，现行判分链标记必写分。按
--   「legacy 只靠 SQL、运行时不兜底」口径，该兼容谓词已删（2026-12-20），遗留行在此
--   一次性回到未批队列：教师完成批改时按正常未批路径补判（客观/代码题自动，其余留人工）。
--   仅限题库仍存活的非复合父占位题目——题目已删的孤儿答案不动（回队会让记录永远「批改中」）。
--   审计（2026-12-20）：生产 7 行（简答 1 / 填空 1 / 代码 4 / 题目已删 1），本地 1 行。
-- 幂等：UPDATE 条件即幂等；可重跑。

UPDATE exam_answer a
SET mark_status = 0, update_time = now()
WHERE a.is_deleted = false
  AND a.mark_status = 1 AND a.score IS NULL
  AND a.answer IS NOT NULL AND a.answer <> ''
  AND EXISTS (SELECT 1 FROM questions q
              WHERE q.question_id = a.question_id AND q.is_deleted = false
                AND NOT (q.type = 5 AND q.parent_question_id IS NULL));

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V60', '已标记却无分答案回队（删运行时兼容谓词的前置）', 'V60__answer_marked_null_score_requeue.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
