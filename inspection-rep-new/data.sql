-- Дефекты за период: только сырые поля.
-- Категория, коэффициент нагрузки, превышения, фильтр include_developing и сортировка
-- считаются в Python (l-report2: render/services/defect_category, format weasyprint-category).
WITH grouped_images AS (
	SELECT
	 	il.inspection_step_id,
	 	i."image_type",
	 	array_agg(cast(image_id as TEXT) || '.jpg') as image_ids
	FROM
		lesiv.inspection_image_link AS il
		INNER JOIN lesiv.image AS i
	 		ON il.image_id = i.id
            AND i.is_deleted IS FALSE
    WHERE i.original_file_name NOT LIKE '%CCD%'
	GROUP BY il.inspection_step_id, i."image_type"
)
SELECT
    s.id AS inspection_step_id,   -- Шаг осмотра (исключается из своей истории)
    i.equipment_id,               -- Узел для истории = equipment_id + unit_name
    i.started_at,                 -- Дата осмотра (окно истории — 3 месяца до неё)
    -- Столбец "Диспетчерское наименование электрооборудования; узел"
    edv.facility_name || ' > ' || edv.equipment_path AS full_equipment_name,
    -- "Узел"
    dt.name AS defect_type_name,
    dt.short_name AS defect_type_short_name,  -- "Тепловая аномалия", "Качение", ...
    s.unit_name,
    -- Столбец "Фотография термоиндикатора и термограмма"
    vil.image_ids AS visual_image_ids,
    til.image_ids AS thermal_image_ids,
    -- Столбец "Выявленный дефект"
    s.is_sticker_present,         -- Есть ли ТИН (термоиндикаторная наклейка)
    st.name AS sticker_name,      -- Тип наклейки
    s.t_sticker,                  -- Показания наклейки ('60-80', '> 120'), разбирается в Python
    s.is_test_ready,              -- Контролепригодно или нет
    s.t_environment,              -- Температура окружающей среды (NULL = не измерена)
    s.t_similar_unit,             -- Температура аналогичного узла (NULL = не измерена)
    s.t_observed,                 -- Температура тепловизора (у "Тепловой аномалии" — величина аномалии)
    s.is_attention_required,      -- Отметка "требует внимания"
    -- s.is_visual_defect,        -- TODO: добавить, когда поле появится в l-backend
    dt.t_max,                     -- Наибольшая допустимая температура узла
    dt.t_excess,                  -- Допустимое превышение над окружающей средой
    s.measured_current,           -- Рабочий ток
    s.nominal_current,            -- Номинальный ток
    edv.equipment_type_name,      -- Тип оборудования: выбирает набор правил категории
    ins.full_name                 -- Кто проводил осмотр
FROM
    lesiv.inspection AS i
    INNER JOIN lesiv.inspection_step AS s
        ON s.inspection_id = i.id
        AND s.is_deleted IS FALSE
    INNER JOIN lesiv.equipment_defect AS d
        ON d.id = s.defect_id
        AND d.is_deleted IS FALSE
    INNER JOIN lesiv.equipment_detailed_view AS edv
        ON i.equipment_id = edv.id
        AND edv.is_deleted IS FALSE  -- вью отдаёт и удалённое оборудование (с equipment_path)
    -- Удаление энергообъекта не каскадируется на его оборудование, а вью не отдаёт f.is_deleted
    INNER JOIN lesiv.facility AS f
        ON f.id = edv.facility_id
        AND f.is_deleted IS FALSE
    INNER JOIN lesiv.defect_type AS dt
        ON s.defect_type_id = dt.id
    LEFT OUTER JOIN lesiv.sticker_type AS st
        ON s.sticker_type_id = st.id
    LEFT OUTER JOIN grouped_images AS vil
        ON s.id = vil.inspection_step_id AND vil.image_type = 'VISUAL'
    LEFT OUTER JOIN grouped_images AS til
        ON s.id = til.inspection_step_id AND til.image_type = 'THERMAL'
    LEFT OUTER JOIN lesiv.inspector AS ins
        ON i.inspector_id = ins.id
WHERE
    i.is_deleted IS FALSE
    AND i.started_at BETWEEN :period_start AND cast(:period_end as timestamp) + interval '1 day'
    AND edv.plant_id = ANY(:plant_ids)
