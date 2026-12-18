-- V58: 答题保存事件日志表（方案 A「答题暂存日志」——先有数据才谈查询）
-- 背景：自动保存此前是就地更新 exam_answer，历史只有最终态；丢答案/「保存了但
--   没了」类事故（exam379 / A卷F5）只能靠 nginx 访问日志 + sys_log 考古。本表
--   按请求粒度记录每次学生端保存/提交事件（谁/何时/哪题/几行/哪个设备/哪个 IP）。
-- 粒度：一次保存请求 = 一行（AUTO_SAVE/DROP 增量脏集一批也是一行，question_ids
--   记涉及题号列表，截断上限 40 题防长卷打爆列宽）。
-- 通道：A 卷逐题链走 /v1/answer/*（saveAnswer/saveAndNext/submit 族）；B 卷整卷
--   链的自动保存/退出保存/关页 keepalive 共用 /v1/examination/drop（action=DROP），
--   交卷走 submitAllAnswer——两条通道均已挂钩。
-- 写入：AnswerSaveLogService 异步 fire-and-forget，日志失败绝不影响保存主链路。
-- 保留：主应用每日滚动清理（AnswerSaveLogService#purgeExpired）：保留
--   answer-save-log.retention-days 天（默认 3，env=ANSWER_SAVE_LOG_RETENTION_DAYS，
--   0/负数=永久保留）；保留期同时封顶表规模（一场百人考试 2h ≈ 5 万行）。
CREATE TABLE IF NOT EXISTS exam_answer_save_log (
    id             BIGSERIAL PRIMARY KEY,
    exam_id        BIGINT        NOT NULL,
    exam_record_id BIGINT        NOT NULL,
    user_id        BIGINT,
    action         VARCHAR(32)   NOT NULL,
    question_ids   VARCHAR(1000),
    answer_count   INT,
    device_id      VARCHAR(64),
    client_ip      VARCHAR(64),
    user_agent     VARCHAR(255),
    create_time    TIMESTAMP     DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_easl_record ON exam_answer_save_log (exam_record_id, create_time DESC);
CREATE INDEX IF NOT EXISTS idx_easl_exam ON exam_answer_save_log (exam_id, create_time DESC);

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V58', '答题保存事件日志表 exam_answer_save_log（保存/提交轨迹，教师侧排查只读）', 'V58__exam_answer_save_log.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
