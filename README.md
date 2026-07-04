# 1C MCP Symbiosis — LN_MCP + MCP_Distr

Готовая сборка для разработки в 1С через AI-агента (Cursor). Два слоя MCP, разделённые по ответственности:

- **LN_MCP** — живая ИБ 1С (web-publication, HTTP JSON-RPC). Источник правды для данных и live-метаданных.
- **MCP_Distr** — 7 Docker-контейнеров статического анализа/поиска/проверок (vibecoding1c.ru). Не подключается к живой ИБ.

```
┌─────────────────────────────────────────────────────────────────────┐
│                         Cursor Agent                                 │
└─────────────────────────────────────────────────────────────────────┘
         │                              │
         ▼                              ▼
┌─────────────────────┐    ┌────────────────────────────────────────┐
│  LN_MCP (live IB)   │    │  MCP_Distr (7 Docker containers)        │
│  http://localhost:81│    │  8000 codemeta  │ 8003 help            │
│  execute_query      │    │  8002 syntax    │ 8004 templates        │
│  get_metadata       │    │  8006 graph     │ 8007 codechecker      │
│  list_extensions    │    │  8008 ssl (БСП) │ + neo4j              │
│  execute_code       │    │  search/navigation/syntax/checks        │
└─────────────────────┘    └────────────────────────────────────────┘
         │                              │
         ▼                              ▼
   живая ИБ 1С                    XML-выгрузка на диске
   (web-published)               (Catalogs/, Documents/, ...)
```

## Что входит в сборку

| Компонент | Где | Назначение |
|---|---|---|
| `cursor/mcp.json` | конфиг 8 MCP-серверов для Cursor | подключение |
| `cursor/USER-RULES.md` | правила симбиоза для агента | поведение агента |
| `cursor/memory.md` | записанные фиксы/гетчи | чтобы не переоткрывать |
| `cursor/.dev.env.example` | шаблон параметров проекта | |
| `docker/config.env.example` | шаблон конфига MCP_Distr | |
| `docker/.wslconfig` | лимиты WSL2 VM (память, reclaim) | оптимизация |
| `docker/Graph_metadata_search/docker-compose.yml` | compose с фиксом healthcheck | |
| `docker/Graph_metadata_search/.env.example` | шаблон env графа | |
| `scripts/test_mcp.ps1` | HTTP MCP тест-харнесс | проверка всех серверов |
| `scripts/task-metrics.ps1` | метрики времени задач | |
| `docs/ARCHITECTURE.md` | детали архитектуры | |
| `docs/TROUBLESHOOTING.md` | известные проблемы и фиксы | |
| `docs/TOOLS-MAP.md` | какой инструмент для какой задачи | |

## Установка (для нового разработчика)

### Предусловия

1. **Windows 10/11 + WSL2** + Docker Desktop
2. **1С:Предприятие 8.3.x** (тестовая ИБ)
3. **Cursor IDE**
4. **MCP_Distr** — купить на https://vibecoding1c.ru/ (коммерческий, не входит в этот репо)
5. **LN_MCP_1C** — расширение 1С из https://github.com/LordNikos/LN_MCP_1C (бесплатное)

### Шаг 1. Развёртывание MCP_Distr

```powershell
# 1. Скачать MCP_Distr с vibecoding1c.ru, распаковать в <MCP_DISTR_PATH>
# 2. Скопировать шаблоны конфигов и заполнить своими значениями
Copy-Item .\docker\config.env.example <MCP_DISTR_PATH>\config.env
# редактировать <MCP_DISTR_PATH>\config.env: подставить LICENSE_KEY_*, ONEC_AI_TOKEN, PATH_*

Copy-Item .\docker\Graph_metadata_search\.env.example <MCP_DISTR_PATH>\Graph_metadata_search\.env
# редактировать .env: подставить METADATA_HOST_PATH, METADATA_FILES_HOST_PATH, LICENSE_KEY

# 3. Применить фиксы из этого репо
Copy-Item .\docker\Graph_metadata_search\docker-compose.yml <MCP_DISTR_PATH>\Graph_metadata_search\docker-compose.yml -Force
Copy-Item .\docker\.wslconfig $env:USERPROFILE\.wslconfig -Force

# 4. Сгенерировать Отчет по конфигурации (для graph + codemeta):
#    в 1С Конфигуратор: Конфигурация → Отчет по конфигурации → сохранить как .txt
#    положить в <YOUR_METADATA_REPORT_DIR>

# 5. Запустить 7 контейнеров (пошагово — см. INSTALL.md от MCP_Distr)
#    Graph — через docker compose:
Push-Location <MCP_DISTR_PATH>\Graph_metadata_search
docker compose up -d
Pop-Location
#    Остальные 6 — через docker run или их compose-файлы (см. INSTALL.md MCP_Distr)

# 6. WSL restart чтобы применился .wslconfig
wsl --shutdown
# Docker Desktop поднимет контейнеры обратно автоматически
```

### Шаг 2. Установка LN_MCP

1. В 1С:Предприятие открыть тестовую ИБ
2. Файл → Открыть → `LN_MCP_1C.epf` (из https://github.com/LordNikos/LN_MCP_1C)
3. Опубликовать как HTTP-сервис на порт 81 (web-publication)
4. Проверить: `curl http://localhost:81/<BASE>/hs/mcp/rpc` должен отвечать

### Шаг 3. Настройка Cursor

```powershell
# 1. Скопировать конфиг MCP в workspace
New-Item -ItemType Directory -Force -Path <YOUR_WORKSPACE>\.cursor
Copy-Item .\cursor\mcp.json <YOUR_WORKSPACE>\.cursor\mcp.json
# редактировать mcp.json: подставить Authorization header (Base64 user:password для LN_MCP)

# 2. Скопировать правила
Copy-Item .\cursor\USER-RULES.md <YOUR_WORKSPACE>\USER-RULES.md
Copy-Item .\cursor\memory.md <YOUR_WORKSPACE>\memory.md
Copy-Item .\cursor\.dev.env.example <YOUR_WORKSPACE>\.dev.env
# редактировать .dev.env: подставить PATH_*, INFOBASE_PATH, IB_USER, IB_PASSWORD

# 3. В Cursor: Settings → MCP → Reload
#    Должны появиться 8 серверов: ln-mcp-csp-test + 7 MCP_Distr
```

### Шаг 4. Проверка

```powershell
# Прогнать тест-харнесс по всем 7 MCP_Distr
.\scripts\test_mcp.ps1 -BaseUrl http://localhost:8002/mcp
.\scripts\test_mcp.ps1 -BaseUrl http://localhost:8003/mcp
# ... и т.д. для всех 8000-8008
```

Все 7 должны отвечать `TOOLS (N): ...`. LN_MCP проверяется через Cursor (вызвать `get_metadata`).

## Известные ограничения

Подробно — `docs/TROUBLESHOOTING.md`. Кратко:

- **Graph vector search отключён** (mismatch openai vs offline модель). Structural tools работают, семантику закрывает `codemeta codesearch`.
- **`1c_help_mcp` требует `RESET_DATABASE=false`** при запуске — иначе переиндексирует 23957 доков при каждом рестарте (~12 мин). Каноническая `docker run` команда — `memory.md`.
- **LN_MCP `get_bsl_syntax_help` — НЕ использовать** (vendor-шаблон не залит). Замена: `1c-docs-mcp` `docsearch` / `docinfo`.

## Лицензия

MIT — см. `LICENSE`. MCP_Distr — отдельный коммерческий продукт (vibecoding1c.ru), не входит в этот репо.

## Связанные репозитории

- [LordNikos/LN_MCP_1C](https://github.com/LordNikos/LN_MCP_1C) — MCP-сервер для 1С как расширение конфигурации
- [vibecoding1c.ru](https://vibecoding1c.ru/) — MCP_Distr (коммерческий)
