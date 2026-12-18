-- V57: 代码题文件「学生视图精简」三列（设计稿 docs/design/已完成-代码题学生视图精简方案.md §三）
-- 背景：学生端代码填空只能整份下发模板，锁区/驱动代码全渲染；多文件 tab 全可见。
--   hidden_lines      对学生隐藏的行区间 JSON [{"start":18,"end":73}]（1-based 含端点，与 editable_slots 同形同 rebase）；
--                     带槽文件藏锁区、readonly 可藏；服务端 forStudent 下发前把这些行置空（行数不变）。
--   hidden_from_student 整文件不对学生下发（仅 readonly / 无槽 entry；Java OOP 形态：Main.java 驱动隐藏、Solution.java 可编辑）。
--   slots_prefilled    「预填槽」：无槽文件启用隐藏行时自动转槽——可见连续段各成一槽且槽区不挖空，
--                     学生以预置内容起写（ref_slots 同值）。splitSlotReference 据此跳过挖空。
-- 存量行全部默认值＝现行为不变（无隐藏、槽挖空）。
ALTER TABLE question_code_file ADD COLUMN IF NOT EXISTS hidden_lines text;
ALTER TABLE question_code_file ADD COLUMN IF NOT EXISTS hidden_from_student boolean DEFAULT false;
ALTER TABLE question_code_file ADD COLUMN IF NOT EXISTS slots_prefilled boolean DEFAULT false;

COMMENT ON COLUMN question_code_file.hidden_lines IS '对学生隐藏的行区间 JSON [{"start":1,"end":3}]（1-based 含端点）；NULL=不隐藏';
COMMENT ON COLUMN question_code_file.hidden_from_student IS '整文件不对学生下发（仅 readonly / 无槽 entry）';
COMMENT ON COLUMN question_code_file.slots_prefilled IS '预填槽：槽区不挖空、学生以槽区现有内容起写（无槽文件启用隐藏行时自动转槽）';

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V57', '代码题文件学生视图精简：隐藏行/整文件隐藏/预填槽', 'V57__code_file_hidden_lines.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
