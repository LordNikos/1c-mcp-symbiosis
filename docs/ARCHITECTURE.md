# Architecture — 1C MCP Symbiosis

## Слои

### LN_MCP (live infobase)

- **Транспорт:** HTTP JSON-RPC через web-publication 1С (`http://localhost:81/<BASE>/hs/mcp/rpc`)
- **Реализация:** расширение конфигурации 1С `LN_MCP_1C` ([github.com/LordNikos/LN_MCP_1C](https://github.com/LordNikos/LN_MCP_1C))
- **Данные:** живая ИБ 1С — реальные значения справочников, регистров, live-метаданные
- **Когда использовать:** нужны реальные данные, live-структура после изменений в Конфигураторе, выполнение кода в ИБ

### MCP_Distr (static analysis)

- **Транспорт:** streamable-http MCP (`http://localhost:800X/mcp`)
- **Реализация:** 7 Docker-контейнеров от vibecoding1c.ru
- **Данные:** XML-выгрузка конфигурации на диске + векторные индексы + граф в Neo4j
- **Когда использовать:** поиск по коду/метаданным, справка платформы/БСП, syntax check, code review, шаблоны

## 7 серверов MCP_Distr

| Порт | Сервер | Инструменты | Источник данных |
|---|---|---|---|
| 8000 | `1c-code-metadata-mcp` | 15 (codesearch, search_function, get_module_structure, verify_xml, ...) | XML-выгрузка + векторный индекс (offline `intfloat/multilingual-e5-small`) |
| 8002 | `1c-syntax-checker-mcp` | 1 (syntaxcheck) | BSL-analyzer |
| 8003 | `1c-docs-mcp` | 2 (docsearch, docinfo) | 23957 доков платформы 1С (chroma_db + BM25) |
| 8004 | `1c-templates-mcp` | 6 (templatesearch, list_templates, get_template, add_template, remember, recall) | Шаблоны кода + project memory |
| 8006 | `1c-graph-metadata-mcp` | 17 (search_metadata, get_object_dossier, trace_impact, find_usages, execute_metadata_cypher, ...) | Граф метаданных в Neo4j + BSL code graph |
| 8007 | `1c-code-checker-mcp` | 11 (check_1c_code, review_1c_code, its_help, fetch_its, ...) | 1С:Напарник API + ITS docs |
| 8008 | `1c-ssl-mcp` | 1 (ssl_search) | БСП 3.1.11 (векторный индекс) |

## Маршрутизация запросов

| Задача | Куда |
|---|---|
| Реальные данные (значения справочников, регистров) | LN `execute_query` |
| Live-метаданные после изменений в Конфигураторе | LN `get_metadata` |
| Поиск процедур/функций по смыслу или имени | `1c-code-metadata-mcp` `codesearch` |
| Досье объекта, зависимости, trace_impact | `1c-graph-metadata-mcp` structural tools |
| Справка по платформе 1С | `1c-docs-mcp` `docsearch` / `docinfo` |
| Справка по БСП | `1c-ssl-mcp` `ssl_search` |
| Шаблон кода | `1c-templates-mcp` `templatesearch` |
| Syntax check BSL | `1c-syntax-checker-mcp` `syntaxcheck` |
| Code review / ITS-доки | `1c-code-checker-mcp` `check_1c_code` / `its_help` |
| Project memory (заметки) | `1c-templates-mcp` `remember` / `recall` |

## Ресурсы

- **Vmmem (WSL2 VM):** ~20 ГБ при работе 8 контейнеров (ограничено 32 ГБ через `.wslconfig`)
- **Disk:** ~5 ГБ Docker-образы + ~2 ГБ векторные БД (persistent volumes в `<YOUR_VECTOR_DB_DIR>`)
- **CPU:** пиковая индексация ~10 ядер, idle <1%
