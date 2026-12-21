-- V59: exam_question_relation.score 卷面分回填 + 复合题子行补登记/0 占位重拆（严格卷面分模式前置）
-- 背景：自本版起关系行分（卷面分快照）成为唯一权威——判分钳制、阅卷/导航满分、送 n8n 的
--   满分与 rubricKey 一律只读关系行，NULL/缺行直接报错，不再回落题库分（题库分改名「建议
--   分值」，只是组卷时的默认值；题库改分不得无声改卷面满分）。严格模式上线前把存量脏数据
--   一次清零（生产审计：NULL 行 565/48 场、复合子题未登记 66 族、Σ子行≠父分 76 族）：
--   0) 僵尸子题（影子行存活、对应题型内容行已软删/缺失——旧版删除只清内容行的遗留）→ 影子行
--      软删，补完那次未完成的删除；现行题库保存为同事务写入，不再产生此类半套子题
--   1) NULL 关系行 → 题库建议分值（按题型分表取，与旧回落口径同源：历史批改本就按此分判）
--   2) 复合题存活子题未登记（父行在、子题无存活关系行）→ 补登记（带题库建议分值；生产审计
--      156 子题/66 族建议分值均非空，若遇 NULL 由末尾校验 WARNING 列出）
--   3) 复合题父分 > 0 而子行分之和为 0（历史「0 分占位」行）→ 子行按父分均拆：整分总额
--      余数从末位起每份 +1（10/3 → 3、3、4），非整分以 0.01 为单位同法拆分——与运行时
--      ExaminationService.splitParentScore 同算法，份额非负且 Σ子行分=父分守恒
--   4) 题库题目已不存在且分值为 NULL 的孤儿行 → 软删（无法回填，严格模式下是地雷）
--   5) 被本脚本改动过题目分的未绑定考试：exam_part.score（派生值）= Σ 顶级存活行分重算
--      （与 recalcPartScores 同口径；已绑定达成度的考试大题分是大纲侧输入，不动）
--   不动：Σ子行分 ≠ 父分但子行分非 0 的家族（教师卷内调分/历史卷面口径，留观另行裁定）。
-- 幂等：全部语句可重跑；末尾校验块输出残留统计，残留 NULL 行（题库也无分）以 WARNING 列出。
-- 部署配套：执行后清 Redis examination:question:*（AI 批改题目 DTO 缓存，无 TTL，JDK 序列化）。

CREATE TEMP TABLE v59_touched_exam (exam_id BIGINT PRIMARY KEY);

-- 0) 僵尸子题影子行软删，连同指向它的关系行（内容行按题型分表判活，主键 id = questions.question_id）
WITH zombie AS (
    SELECT q.question_id
    FROM questions q
    WHERE q.parent_question_id IS NOT NULL AND q.is_deleted = false
      AND NOT ((q.type IN (0, 3) AND EXISTS (SELECT 1 FROM question_choices      x WHERE x.id = q.question_id AND x.is_deleted = false))
            OR (q.type = 1         AND EXISTS (SELECT 1 FROM question_short_answer x WHERE x.id = q.question_id AND x.is_deleted = false))
            OR (q.type = 2         AND EXISTS (SELECT 1 FROM question_judgement    x WHERE x.id = q.question_id AND x.is_deleted = false))
            OR (q.type = 4         AND EXISTS (SELECT 1 FROM question_fill_blank   x WHERE x.id = q.question_id AND x.is_deleted = false))
            OR (q.type IN (5, 6, 7, 8) AND EXISTS (SELECT 1 FROM question_material x WHERE x.id = q.question_id AND x.is_deleted = false)))
), rel AS (
    UPDATE exam_question_relation r
    SET is_deleted = true, update_time = now()
    FROM zombie z
    WHERE r.is_deleted = false AND r.question_id = z.question_id
    RETURNING r.question_id
)
UPDATE questions q
SET is_deleted = true, update_time = now(), operator = 'V59'
FROM zombie z
WHERE q.question_id = z.question_id AND q.is_deleted = false;

-- 1) NULL 关系行 → 题库建议分值（内容行按题型分表存放，id = questions.question_id）
WITH bank AS (
    SELECT q.question_id,
           CASE q.type
               WHEN 0 THEN (SELECT x.score FROM question_choices     x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 3 THEN (SELECT x.score FROM question_choices     x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 2 THEN (SELECT x.score FROM question_judgement   x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 1 THEN (SELECT x.score FROM question_short_answer x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 4 THEN (SELECT x.score FROM question_fill_blank  x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 5 THEN (SELECT x.score FROM question_material    x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 6 THEN (SELECT x.score FROM question_material    x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 7 THEN (SELECT x.score FROM question_material    x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
               WHEN 8 THEN (SELECT x.score FROM question_material    x WHERE x.id = q.question_id AND x.is_deleted = false LIMIT 1)
           END AS score
    FROM questions q
    WHERE q.is_deleted = false
), upd AS (
    UPDATE exam_question_relation r
    SET score = bank.score, update_time = now()
    FROM bank
    WHERE r.is_deleted = false AND r.score IS NULL
      AND bank.question_id = r.question_id AND bank.score IS NOT NULL
    RETURNING r.exam_id
)
INSERT INTO v59_touched_exam (exam_id)
SELECT DISTINCT exam_id FROM upd ON CONFLICT DO NOTHING;

-- 2) 复合题存活子题补登记（sort 与运行时登记一致取 0，part_id 随父行；分值带题库建议分值；
--    僵尸子题已在 0) 软删，不再按内容行存在性过滤）
INSERT INTO exam_question_relation (exam_id, question_id, sort, part_id, score, is_deleted, create_time, update_time)
SELECT p.exam_id, c.question_id, 0, p.part_id,
       CASE c.type
           WHEN 0 THEN (SELECT x.score FROM question_choices     x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
           WHEN 3 THEN (SELECT x.score FROM question_choices     x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
           WHEN 2 THEN (SELECT x.score FROM question_judgement   x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
           WHEN 1 THEN (SELECT x.score FROM question_short_answer x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
           WHEN 4 THEN (SELECT x.score FROM question_fill_blank  x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
           ELSE (SELECT x.score FROM question_material           x WHERE x.id = c.question_id AND x.is_deleted = false LIMIT 1)
       END,
       false, now(), now()
FROM exam_question_relation p
JOIN questions pq ON pq.question_id = p.question_id AND pq.type = 5 AND pq.is_deleted = false
JOIN questions c  ON c.parent_question_id = pq.question_id AND c.is_deleted = false
LEFT JOIN exam_question_relation cr ON cr.exam_id = p.exam_id AND cr.question_id = c.question_id AND cr.is_deleted = false
WHERE p.is_deleted = false AND p.score IS NOT NULL
  AND cr.exam_id IS NULL;

-- 3) 0 占位子行按父分均拆（仅子行分之和为 0 的全零家族；算法同 splitParentScore）
WITH fam AS (
    SELECT pr.exam_id, pr.question_id AS pid, pr.score::numeric AS ps, count(*) AS n
    FROM exam_question_relation pr
    JOIN questions p  ON p.question_id = pr.question_id AND p.type = 5 AND p.is_deleted = false
    JOIN questions c  ON c.parent_question_id = p.question_id AND c.is_deleted = false
    JOIN exam_question_relation cr ON cr.exam_id = pr.exam_id AND cr.question_id = c.question_id AND cr.is_deleted = false
    WHERE pr.is_deleted = false AND pr.score > 0
    GROUP BY pr.exam_id, pr.question_id, pr.score
    HAVING sum(cr.score) = 0
), ordered AS (
    SELECT f.exam_id, f.pid, f.ps, f.n, cr.id AS rel_id,
           (row_number() OVER (PARTITION BY f.exam_id, f.pid ORDER BY c.sort, c.question_id)) - 1 AS i
    FROM fam f
    JOIN questions c ON c.parent_question_id = f.pid AND c.is_deleted = false
    JOIN exam_question_relation cr ON cr.exam_id = f.exam_id AND cr.question_id = c.question_id AND cr.is_deleted = false
--   单位化拆分：整分总额以 1 为单位、非整分以 0.01 为单位，单位数整除取基份、余数从末位起
--   每份 +1 单位；份额恒非负且 Σ=父分（旧「前 n-1 份四舍五入、尾差归末位」在 0.15/6 这类
--   输入下会算出 0.00 份额）
), shares AS (
    SELECT rel_id,
           (units / n + CASE WHEN i >= n - (units % n) THEN 1 ELSE 0 END)::numeric / unit AS share
    FROM (SELECT rel_id, n, i,
                 floor(ps * CASE WHEN ps = floor(ps) THEN 1 ELSE 100 END)::bigint AS units,
                 CASE WHEN ps = floor(ps) THEN 1 ELSE 100 END AS unit
          FROM ordered) o
), upd AS (
    UPDATE exam_question_relation r
    SET score = s.share, update_time = now()
    FROM shares s
    WHERE r.id = s.rel_id
    RETURNING r.exam_id
)
INSERT INTO v59_touched_exam (exam_id)
SELECT DISTINCT exam_id FROM upd ON CONFLICT DO NOTHING;

-- 4) 题库题目已不存在且分值为 NULL 的孤儿行 → 软删
UPDATE exam_question_relation r
SET is_deleted = true, update_time = now()
WHERE r.is_deleted = false AND r.score IS NULL
  AND NOT EXISTS (SELECT 1 FROM questions q WHERE q.question_id = r.question_id AND q.is_deleted = false);

-- 5) 被改动考试的大题分重算（未绑定达成度者；默认大题 part_id=1 不是计分大题）
UPDATE exam_part ep
SET score = s.total
FROM (
    SELECT r.exam_id, r.part_id, round(sum(r.score), 2) AS total
    FROM exam_question_relation r
    JOIN v59_touched_exam t ON t.exam_id = r.exam_id
    WHERE r.is_deleted = false AND r.part_id IS NOT NULL AND r.part_id <> 1
      AND NOT EXISTS (SELECT 1 FROM questions q WHERE q.question_id = r.question_id AND q.parent_question_id IS NOT NULL)
    GROUP BY r.exam_id, r.part_id
) s
WHERE ep.exam_id = s.exam_id AND ep.part_id = s.part_id
  AND NOT EXISTS (SELECT 1 FROM em_course_examine_detail_relation_score ceds
                  WHERE ceds.exam_id = ep.exam_id AND ceds.sta_flag IN (1, 2))
  AND (ep.score IS NULL OR ep.score <> s.total);

-- 校验：残留统计（NULL 行且题库也无分者无法回填 → 列出考试，严格模式下这些考试取卷/批改会报错）
DO $$
DECLARE
    v_null  bigint;
    v_unreg bigint;
    v_zero  bigint;
    v_exams text;
BEGIN
    SELECT count(*) INTO v_null FROM exam_question_relation WHERE is_deleted = false AND score IS NULL;

    SELECT count(*) INTO v_unreg
    FROM exam_question_relation p
    JOIN questions pq ON pq.question_id = p.question_id AND pq.type = 5 AND pq.is_deleted = false
    JOIN questions c  ON c.parent_question_id = pq.question_id AND c.is_deleted = false
    LEFT JOIN exam_question_relation cr ON cr.exam_id = p.exam_id AND cr.question_id = c.question_id AND cr.is_deleted = false
    WHERE p.is_deleted = false AND p.score IS NOT NULL AND cr.exam_id IS NULL;

    SELECT count(*) INTO v_zero
    FROM (
        SELECT pr.exam_id
        FROM exam_question_relation pr
        JOIN questions p  ON p.question_id = pr.question_id AND p.type = 5 AND p.is_deleted = false
        JOIN questions c  ON c.parent_question_id = p.question_id AND c.is_deleted = false
        JOIN exam_question_relation cr ON cr.exam_id = pr.exam_id AND cr.question_id = c.question_id AND cr.is_deleted = false
        WHERE pr.is_deleted = false AND pr.score > 0
        GROUP BY pr.exam_id, pr.question_id, pr.score
        HAVING sum(cr.score) = 0
    ) t;

    RAISE NOTICE 'V59 校验: 残留 NULL 卷面行=%, 未登记存活子题=%, 0 占位家族=%, 改动考试=%',
        v_null, v_unreg, v_zero, (SELECT count(*) FROM v59_touched_exam);

    IF v_null > 0 THEN
        SELECT string_agg(DISTINCT r.exam_id::text, ',' ORDER BY r.exam_id::text) INTO v_exams
        FROM exam_question_relation r WHERE r.is_deleted = false AND r.score IS NULL;
        RAISE WARNING 'V59: 仍有 NULL 卷面行（题库建议分值也缺失，无法回填；严格模式下取卷/批改将报错）: exam_id in (%)', v_exams;
    END IF;
    IF v_unreg > 0 OR v_zero > 0 THEN
        RAISE WARNING 'V59: 仍存在有内容行却未登记的子题=% 或 0 占位家族=%，请人工核查', v_unreg, v_zero;
    END IF;
END $$;

INSERT INTO sys_schema_version (version, description, script, applied_by)
VALUES ('V59', 'exam_question_relation.score 卷面分回填 + 复合子行补登记/0 占位重拆（严格卷面分模式前置）', 'V59__relation_score_backfill.sql', 'migration')
ON CONFLICT (version) DO NOTHING;
