# inspection-rep-new — Протокол теплового контроля (NEW)

Тот же протокол, что `inspection-rep` (HTML/PDF через WeasyPrint, вёрстка шаблона прежняя),
но категория дефекта считается **не в SQL**, а в Python по новой методике
(`l-report2/NEW_REPORT_AND_CATEGORY_LOGIC.md`).

- Формат: `weasyprint-category` (l-report2: `render/services/weasyprint_category_renderer.py`)
- Логика категорий: l-report2 `render/services/defect_category/`
  (`panel_04.py` — Щит 0,4 кВ; `panel_6_35.py` — Система возбуждения, Ячейка КРУ 6-10 кВ;
  `motor.py` — электродвигатели). Старые методы (`defect_summary`, SQL `inspection-rep`) не затронуты.

## Запросы

| Файл | Что отдаёт |
|---|---|
| `data.sql` | Дефекты за период — только сырые поля (+ `inspection_step_id`, `equipment_id`, `started_at`, `defect_type_short_name`, `is_attention_required`). Без расчётов, фильтра и сортировки |
| `history.sql` | Все шаги осмотра станции за 3 месяца до `period_start` и за период — для условия «рост на 20 °C за 3 месяца» |
| `access_check.sql`, `plant_list.sql`, `inspection_dates.sql`, `inspection_summary.sql` | Без изменений из `inspection-rep` |

Параметр `include_developing` в SQL больше не используется: 3-я группа отбрасывается в Python.

## Что считается в Python вместо SQL

| Старое поле (`inspection-rep/data.sql`) | Новое поле строки | Формула |
|---|---|---|
| `t_sticker_min` | `t_sticker_value` | первое число из `t_sticker` (`60-80` → 60, `> 120` → 120) |
| `load_factor` | `load_factor` | Iраб / Iном (`None`, если ток не известен или 0) |
| `load_factor_range` | `load_factor_range` | LOW < 0.3 ≤ MEDIUM < 0.6 ≤ HIGH ≤ 1 < OVERLOAD; `None` — токи не известны (раньше OVERLOAD) |
| `t_observed_excess` | `delta_t_ambient` | t_observed − t_environment, только при известной t_environment |
| `t_observed_excess_100` | `delta_t_with_nominal_current` | delta_t_ambient · (Iном/Iраб)² |
| `t_observed_excess_50` | `delta_t_reference_with_half_nominal_current` | (t_observed − t_similar_unit) · (0.5 · Iном/Iраб)² |
| `t_over_max_excess` | `t_over_max_excess` | max(0, max(t_observed, t_sticker) − t_max) |
| `criticality_numeric`, `criticality_sort` | `category` | 1, 2, 3 — группа по методике |
| `criticality` | `criticality` | CRITICAL / EMERGENCY / DEVELOPING по `category` |
| `is_panel` | `is_panel`, `equipment_group` | MOTOR / PANEL; набор правил PANEL_04 / PANEL_6_35 / MOTOR / OTHER |
| — | `group_label` | заголовок группы из методики (по типу оборудования) |
| — | `triggered_rules` | сработавшие пункты методики, например `["1.2", "1.6"]` (видно при `debug`) |
| — | `delta_t_reference`, `delta_t_ambient_indicator`, `growth_max_temp_3m`, `growth_delta_t_nominal_3m` | см. методику |

Если Iраб > Iном или токи не известны, при приведении к номинальному току считается Iном = Iраб.
У «Тепловой аномалии» `t_observed` — величина аномалии, поэтому она не участвует в правилах
по абсолютной температуре и в истории роста.

Сортировка: `category`, затем тип оборудования (двигатели, РУ 0,4 кВ, РУ 6-35 кВ, прочее),
затем `full_equipment_name`, `defect_type_name`, `unit_name`.
Тип оборудования без методики попадает в 3-ю группу (в логе предупреждение).

## TODO

- `is_visual_defect` (п. 1.1): добавить `s.is_visual_defect` в `data.sql`, когда поле появится в l-backend.
  Python уже читает его через `row.get`.
