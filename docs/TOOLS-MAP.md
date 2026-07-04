# Tools Map — какой инструмент для какой задачи

Быстрый справочник: задача → инструмент MCP.

## Поиск

| Задача | Инструмент | Сервер |
|---|---|---|
| Найти процедуру/функцию по имени или смыслу | `codesearch` | 8000 codemeta |
| Найти объект метаданных по описанию | `search_metadata` или `search_metadata_by_description` | 8006 graph (structural) |
| Найти использование объекта | `find_usages_of_object` или `find_objects_using_object` | 8006 graph |
| Найти ссылки через граф вызовов | `trace_call_chain` или `get_method_call_hierarchy` | 8006 graph / 8000 codemeta |
| Найти форму по имени | `search_forms` | 8000 codemeta |
| Поиск по БСП | `ssl_search` | 8008 ssl |
| Справка по платформе 1С | `docsearch` (по смыслу) / `docinfo` (по точному имени) | 8003 help |
| Шаблон кода | `templatesearch` | 8004 templates |

## Анализ

| Задача | Инструмент | Сервер |
|---|---|---|
| Досье объекта (реквизиты, табличные части, связи) | `get_object_dossier` | 8006 graph |
| Структура модуля (процедуры, регионы) | `get_module_structure` | 8000 codemeta |
| Зависимости объекта | `graph_dependencies` | 8000 codemeta |
| Влияние изменения объекта | `trace_impact` | 8006 graph |
| Документы-регистраторы | `find_register_movement_docs` | 8006 graph |
| Сравнение базы и расширения | `compare_base_and_extension` | 8006 graph |
| Layout формы | `inspect_form_layout` | 8000 codemeta |
| XSD-схема объекта | `get_xsd_schema` | 8000 codemeta |

## Проверки

| Задача | Инструмент | Сервер |
|---|---|---|
| Syntax check BSL | `syntaxcheck` | 8002 syntax |
| Code review | `check_1c_code` / `review_1c_code` | 8007 codechecker |
| AI-помощь по коду | `ask_1c_ai` / `modify_1c_code` / `rewrite_1c_code` | 8007 codechecker |
| ITS-документы | `its_help` → `fetch_its` | 8007 codechecker |
| Поиск в документации 1С | `search_1c_documentation` / `onec_help` | 8007 codechecker |
| Сравнение версий документации | `diff_1c_documentation_versions` | 8007 codechecker |
| Помощь по конфигурации | `config_help` | 8007 codechecker |
| Валидация XML метаданных | `verify_xml` | 8000 codemeta |

## Live ИБ (LN_MCP)

| Задача | Инструмент | Когда |
|---|---|---|
| Реальные данные (значения) | `execute_query` | нужны значения справочников, регистров |
| Live-метаданные | `get_metadata` | после изменений в Конфигураторе, не выгруженных в XML |
| Список расширений ИБ | `list_extensions` | проверка установленных расширений |
| Выполнить код в ИБ | `execute_code` | **только с подтверждения пользователя** |
| Журнал регистрации | `get_event_log` | **только с подтверждения**, с узким фильтром |

## Project memory

| Задача | Инструмент | Сервер |
|---|---|---|
| Сохранить заметку / факт | `remember` | 8004 templates |
| Вспомнить заметку | `recall` | 8004 templates |
| Долгосрочные критические правила | `memory.md` (файл) | workspace |

## Запрещённые / бесполезные

| Инструмент | Почему | Альтернатива |
|---|---|---|
| LN `get_bsl_syntax_help` | vendor-шаблон не залит, всегда пусто | `1c-docs-mcp` `docsearch` / `docinfo` |
| Graph `search_metadata_by_description` (vector mode) | mismatch openai vs offline → skip | `1c-code-metadata-mcp` `codesearch` |

## Принцип маршрутизации

1. Статический поиск/анализ → MCP_Distr (дешевле, не трогает живую ИБ)
2. Реальные данные / live-структура → LN_MCP
3. `execute_code` → только с подтверждения пользователя
4. `Grep`/`Glob` по XML — крайний случай, когда MCP не дал результата
