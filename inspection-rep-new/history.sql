-- Замеры узлов за 3 месяца до начала периода и за сам период — для условия
-- «рост температуры на 20 °C и более за 3 месяца».
-- Только сырые данные: окно по каждому осмотру и прирост считаются в Python
-- (l-report2: render/services/defect_category/history.py).
-- Шаги без дефекта тоже нужны: рост может быть от нормального замера.
SELECT
    s.id AS inspection_step_id,
    i.equipment_id,
    s.unit_name,
    i.started_at,
    dt.short_name AS defect_type_short_name,
    s.t_sticker,
    s.t_observed,
    s.t_environment,
    s.measured_current,
    s.nominal_current
FROM
    lesiv.inspection AS i
    INNER JOIN lesiv.inspection_step AS s
        ON s.inspection_id = i.id
        AND s.is_deleted IS FALSE
    INNER JOIN lesiv.equipment_detailed_view AS edv
        ON i.equipment_id = edv.id
    LEFT OUTER JOIN lesiv.defect_type AS dt
        ON s.defect_type_id = dt.id
WHERE
    i.is_deleted IS FALSE
    AND i.started_at >= cast(:period_start as timestamp) - interval '3 months'
    AND i.started_at < cast(:period_end as timestamp) + interval '1 day'
    AND edv.plant_id = ANY(:plant_ids)
