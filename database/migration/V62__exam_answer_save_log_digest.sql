-- V62: 答题保存轨迹增记内容指纹（12-21 B20260304321 丢答案事故取证补强）
-- 背景：V58 轨迹只记「谁/何时/哪题/几行」，事故复盘仍分不清「客户端送的就是空」
--   与「根本没送」——本次事故两子题 NULL 只能靠服务端 save() 空值保护反推。
-- 内容：answer_digest 逐题记「长度+md5」（qid:A=<len>:<md5>，空答案记 A=-，
--   附带 F=文件名/X=extraFiles 指纹；上限 80 行/8000 字符），不落任何明文内容。
-- 通道：与 V58 同源，AnswerSaveLogService#buildAnswerDigest 在 9 个保存/提交
--   端点统一生成（ADD/UPDATE/SAVE/SAVE_AND_NEXT/AUTO_SAVE/SUBMIT/SUBMIT_ALL/
--   SUBMIT_ALL_FILE/DROP）。
ALTER TABLE exam_answer_save_log ADD COLUMN IF NOT EXISTS answer_digest TEXT;

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V62', '答题保存轨迹增记内容指纹 answer_digest（长度+md5，不落明文）', 'V62__exam_answer_save_log_digest.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
