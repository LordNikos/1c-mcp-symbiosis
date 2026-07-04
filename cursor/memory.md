# Memory

This file is the working project memory for AI agents.

Eligibility, routing between this file and `1c-templates-mcp` (`remember` / `recall`),
fallback when the MCP server is unavailable — see `AGENTS.md → Project memory`.
There are no permanent entries yet.

Entry format (one entry = one self-contained rule). Use English for narrative,
preserve original 1C identifiers (objects, modules, attributes) as-is:

<!--
## YYYY-MM-DD — <short rule title>

- **Scope:** module / subsystem / object where the rule applies (e.g. `Документ.РеализацияТоваровУслуг`).
- **Rule:** what must / must not be done.
- **Why:** consequence of violation (production breakage / data loss / regulatory / data leak).
- **Source:** user request, incident, or external document that established the rule.
-->

## Captured during work (no remember available)

<!-- Populated only when `1c-templates-mcp` is offline; migrate to `remember` once it is back. -->

## 2026-06-24 — Code modification markers (kosn style, project-wide)

- **Scope:** all BSL code edits in `Расширение/` and main configuration, **except** `Extensions/LN_MCP_1C/**` (see next entry).
- **Rule:** override the default comol markers `// +++ {COMPANY}; {DEVELOPER}; {DATE}; {TASK}`. Use **only** `//kosn` (single-line, at end of touched line), `//kosn++` (open multi-line block, on its own line), `//kosn--` (close multi-line block). No date, no task id, no company in the marker. Inside a `//kosn++ / //kosn--` block, do **not** add `//kosn` to every line. Do not mark untouched lines. XML metadata files and `Form.xml` are not marked.
- **Why:** user-defined visual convention for diff review; shorter and faster to scan than the default verbose marker.
- **Source:** user directive 2026-06-24.

## 2026-06-24 — LN_MCP_1C extension: markers, naming, container architecture

- **Scope:** `Extensions/LN_MCP_1C/**` only — does not affect other extensions.
- **Rule:** override `kosn` markers with `//LN++ / //LN-- / //LN` (and `//LN-TODO:`) for this extension. New objects use prefix `LN_` (e.g. `LN_МСРИнструментЗапросы`); vendor objects inherited from `vladimir-kharin/1c_mcp` keep the `mcp_` prefix and are **not** renamed. Tools are grouped by domain into 4 `DataProcessor` containers (Запросы, Метаданные, Ссылки, Админ), each containing 2–5 tools. Every tool returns a `Структура` or `Массив`; never a string — formatting (JSON / JSON-compact / TOON) happens in `LN_МСРОтветы`. Tools returning tabular data must accept `limit` (≤10000) and return `truncated`. Cache only metadata-derived tools (`get_metadata`, `get_configuration`, `describe_form`) via `LN_МСРКэш`. `execute_code` is allowed only with `БезопасныйРежим` + keyword blacklist scan; never weaken the blacklist without updating this memory file. Multi-base = multiple web publications, never base-specific BSL.
- **Why:** keeps upstream merge from `vladimir-kharin/1c_mcp` clean (no rename conflicts), and `LN` marker lets `git diff` separate our work from vendor; container grouping prevents the metadata tree from being polluted with 13 separate processors.
- **Source:** user directive 2026-06-24 + design `openspec/changes/add-ln-mcp-extension/design.md`.

## 2026-06-24 — LN_MCP_1C: 15 built-in tools + own-resources container (v1.0 scope)

- **Scope:** `Extensions/LN_MCP_1C/**`.
- **Rule:** v1.0 ships exactly **15 LN_-implemented tools** across 4 containers plus 2 vendor tools and 1 vendor resource inherited from `vladimir-kharin/1c_mcp`. New tools may only be added through a new container or via a new tool inside an existing container — never as a standalone DataProcessor outside the 4-container scheme. Containers and their tools:
  - `LN_МСРИнструментЗапросы` → `execute_query`, `execute_code`, `validate_query`
  - `LN_МСРИнструментМетаданные` → `get_metadata`, `get_configuration`, `describe_form`, `list_extensions`, `get_bsl_syntax_help`
  - `LN_МСРИнструментСсылки` → `get_object_by_link`, `get_link_of_object`, `find_references_to_object`
  - `LN_МСРИнструментАдмин` → `get_event_log`, `get_access_rights`, **`get_setting`**, **`set_setting`** (settings expose `execute_code_default_safe`, `audit_enabled`, `cache_ttl_seconds`, `max_response_chars`, `default_response_format` via the standard MCP transport — no infobase configuration access needed for typical operators).
- **Own resources container** `LN_МСРРесурсыПроекта` (single MCP resources container, addresses below):
  - `file://ln/_index.json` — индекс всех собственных ресурсов проекта
  - `file://ln/common-module/<Имя>` — исходный код общего модуля основной конфигурации
  - `file://ln/role/<Имя>` — JSON-сериализация прав роли
  - `file://ln/dcs/<ИмяОтчёта>` — основная СКД отчёта (XML)
  - `file://ln/mxl/common/<ИмяМакета>` — общий MXL-макет (XML)
- **Why:** fixes the contract clients depend on; prevents accidental tool sprawl that would force MCP clients to refresh `tools/list` after every release. The single resources container keeps the metadata tree flat (1 DataProcessor вместо 4) and lets the same `ПрочитатьРесурс` маршрутизировать по префиксу адреса.
- **Source:** user directive 2026-06-24 «почему только 5 tools — должно быть больше» + «свои ресурсы: код общих модулей, тексты ролей, схемы СКД, шаблоны MXL».

## 2026-06-24 — LN_MCP_1C `execute_code`: full mode by default

- **Scope:** `Extensions/LN_MCP_1C/DataProcessors/LN_МСРИнструментЗапросы` — tool `execute_code`.
- **Rule:** `execute_code` runs in the **full (unsafe) mode by default**. The safe mode (`УстановитьБезопасныйРежим(Истина)` + keyword blacklist) is enabled only when the caller passes `safe_mode = true` explicitly, **or** when `РегистрСведений.LN_МСРНастройки` has a record `Ключ = "execute_code_default_safe"` with `Значение = "true"`. The tool description and `tools/list` schema both state this loudly. `safe_mode_used` is returned in the response so the caller can audit which mode actually ran.
- **Why:** the agent is run by the developer himself in a controlled multi-base setup; blanket safe mode breaks real refactoring tasks (file I/O for export, HTTP calls to external systems, COM-based legacy interop). Users who need a hardened endpoint flip one setting via `set_setting` instead of rebuilding the extension.
- **Source:** user directive 2026-06-24 «execute_code безопасный по умолчанию — сделай по умолчанию полноценным, и только при включении настройки безопасным».

## 2026-06-24 — LN_MCP_1C v1.1: tools-as-data, completion/complete, read_form_xml, execute_dcs, Batch JSON-RPC, sampling-queue, cursor pagination

- **Scope:** `Extensions/LN_MCP_1C/**`. Все шесть фич — реализованы как нативные расширения архитектуры vladimir-kharin (контейнеры через подсистему + общий модуль для protocol-level методов), без сторонней лицензии.
- **Что добавлено:**
  - **tools-as-data** — `Справочник.LN_МСРПользовательскиеИнструменты` + контейнер `LN_МСРИнструментПользовательские`. Каждый Активен=Истина элемент справочника публикуется в `tools/list` через `ДобавитьПользовательскиеТулы(...)`. При `tools/call` контейнер находит элемент по `ИмяТула`, выполняет его `КодBSL` через `Выполнить()`, предоставляя локальные переменные `Аргументы` (Структура) и `Результат` (Произвольный). Опц. `БезопасныйРежим=Истина` включает `УстановитьБезопасныйРежим(Истина)`. CRUD-tools — `register_tool / update_tool / delete_tool / list_custom_tools`. Проверка: имя только [A-Za-z0-9_], длина ≤100, конфликт с системными именами запрещён, конфликт с другими записями справочника запрещён. **Никакого кэша повторного использования в `mcp_КонтейнерыПовтИсп.Инструменты()` нет** — список tools пересчитывается на каждый `tools/list`, поэтому новые записи видны мгновенно.
  - **`completion/complete`** — общий модуль `LN_МСРАвтодополнение`. Источники по имени аргумента: `object_name` (все объекты МД), `form_name` (формы из `context.arguments.object_name`), `key`/`setting_key` (LN_МСРНастройки + 8 известных ключей), `topic` (12 базовых тем синтаксиса). Объявлен в `initialize.capabilities.completions`. По спецификации возвращает `{ completion: { values, total, hasMore } }`, при превышении 100 значений массив усекается.
  - **`read_form_xml` tool** — читает `Form.xml`/`Form.Module.bsl` напрямую с диска из дампа конфигурации (`ibcmd infobase config export` / Конфигуратор `DumpConfigToFiles`). Закрывает дыру `describe_form` про runtime-only состав элементов. Корень дампа — параметр `dump_path` или настройка `config_dump_path`. Поддерживает категории `Catalogs / Documents / Reports / DataProcessors / InformationRegisters / AccumulationRegisters / AccountingRegisters / CalculationRegisters / ChartsOf... / BusinessProcesses / Tasks / ExchangePlans / Enums` (русские → английские каталоги).
  - **`execute_dcs` tool** — выполнение СКД. Источник схемы: `xml` (строка XML), `template` (макет МД, например `Отчет.X.МакетСхема` — через `Менеджер.ПолучитьМакет`), `path` (XML-файл на диске). Опц. `settings_variant` (из `Схема.ВариантыНастроекПоУмолчанию`). Параметры компоновщика передаются через `Аргументы.parameters` (с авто-конвертацией ISO-8601 → Дата и `{type,uuid}` → ссылка, шарится с `execute_query` через `КонвертироватьЗначениеПараметра`). Вывод — таблица в `ПроцессорВыводаРезультатаКомпоновкиДанныхВКоллекциюЗначений`. Лимит строк — `limit` (max 10000).
  - **Batch JSON-RPC** — `mcp_APIBackend.Module.bsl` теперь различает: одиночный объект → один ответ; массив запросов → массив ответов; пустой массив → ошибка `-32600 Invalid Request`; notification внутри batch не возвращается. Параллельной обработки нет (последовательный обход внутри одного HTTP-запроса).
  - **sampling-очередь** — `РегистрСведений.LN_МСРОчередьСэмплинга` + общий модуль `LN_МСРСэмплинг`. Статусы: `pending → in_progress → completed | failed`. Tools: `request_sampling` (создаёт), `pull_pending_sampling` (FIFO, переводит в in_progress), `submit_sampling_result` (отдаёт content/error), `get_sampling_result` (опрос состояния). Протокольный метод `sampling/createMessage` обёрнут поверх `СоздатьЗапрос`, возвращает `{sample_id, status: 'pending', hint}` — расширение спецификации для синхронного HTTP-транспорта. Объявлен в `initialize.capabilities.sampling`. **Важно:** payload и content хранятся как `ХранилищеЗначения` — JSON клиент-агент видит только после `Получить()`.
  - **Курсорная пагинация `execute_query`** — `РегистрСведений.LN_МСРКэшВыборок` (Dimension `ИдентификаторВыборки`, Resource `Данные:ХранилищеЗначения, ВремяСоздания, СрокДействияСек`). При `page_size > 0` весь результат запроса материализуется в массив структур, кладётся в кэш, отдаётся первая страница + `next_cursor` (Base64-JSON `{id, offset}`). При передаче `cursor` отдаётся следующая страница, `query`/`parameters` игнорируются. TTL — настройка `query_cursor_ttl_seconds` (default 300 сек). При истечении курсор удаляется, клиент должен повторить запрос без cursor.
- **MCP capabilities в initialize:** добавлены `completions: {}` и `sampling: {}`. `serverInfo.version` поднят до `1.1.0`.
- **Регистрация в Configuration.xml:** новые `Catalog.LN_МСРПользовательскиеИнструменты`, `InformationRegister.LN_МСРКэшВыборок`, `InformationRegister.LN_МСРОчередьСэмплинга`, `CommonModule.LN_МСРАвтодополнение`, `CommonModule.LN_МСРСэмплинг`, `DataProcessor.LN_МСРИнструментПользовательские`. Все добавлены в `Rights.xml` с минимально-необходимыми правами (Catalog — полный CRUD для tools-as-data, регистры — Read/Update, модули — View). Новый контейнер записан в `mcp_КонтейнерыИнструментов.Содержимое`.
- **Источник:** user directive 2026-06-24 «делай tools-as-data, completion/complete, read_form_xml, execute_dcs, Batch JSON-RPC, sampling/createMessage, курсорная пагинация для execute_query».
- **Известное ограничение sampling:** при синхронном HTTP клиент-агент обязан опрашивать `pull_pending_sampling` (минимум каждые 1–2 секунды, иначе latency). Это компромисс — нативный двусторонний канал требует Streamable HTTP / SSE, что добавлено в roadmap v1.2.

## 2026-06-24 — LN_MCP_1C: features inspired by MCP_Distr `APA_Инструменты` (non-commercial branch)

- **Scope:** `Extensions/LN_MCP_1C/**` only — non-commercial / personal-use feature additions inspired by `<MCP_DISTR_PATH>\MCP_1C_Distr\ИнструментыДляРазработки.xml`.
- **Origin:** the MCP_Distr distribution contains 4 ready BSL tools as catalog records (`APA_Инструменты`: `vcloggetlasterror`, `vcexecutequery`, `vcvalidatequery`, `vcexecutecode`) — they were missed in the first audit because they live inside an XML data-exchange dump, not in module files. The file ships without any explicit license. The original BSL was **not** copied; only the **semantic ideas** were ported as clean-room. The commercial branch must still avoid even semantic borrowing without explicit permission from `vibecoding1c.ru` / `onerpa.ru`.
- **What was added (all in v1.0 contract):**
  - **`text-pipe` response format** in `LN_МСРКодирование`: tabular output joined by `" | "` — the simplest possible token-saving format for any tool returning rows. Triggered by `?format=text-pipe` / `Accept: text/plain` / `default_response_format=text-pipe`. Inspired by `vcexecutequery` showing the entire result as one pipe-delimited text block.
  - **`fast=true` mode for `validate_query`**: uses `Запрос.НайтиПараметры()` instead of `Новый СхемаЗапроса` — order of magnitude cheaper, returns `parameters[]` instead of `packets_count`. Useful when the caller only needs «есть/нет ошибки в синтаксисе параметров». Full mode remains default.
  - **`get_last_error` tool** (in `LN_МСРИнструментАдмин`): shortcut over `get_event_log` returning a single compact structure `{found, date, event, event_presentation, metadata, data, comment}` for the typical agent question «что у меня сломалось» without forcing the agent to construct a full filter.
  - **`default.vrd` hardening**: `enable="false"` on `<point>` + `publishByDefault="false"` + `publishExtensionsByDefault="false"` + only `mcp_APIBackend` explicitly enabled. Locks the publication so that **only** the MCP HTTP service is exposed even if someone adds new services to the configuration later.
- **What was deliberately NOT taken:**
  - **`tools-as-data` через справочник** (хранение кода tool в реквизите `ЗапросКод` справочника, `Выполнить(ЗапросКод)` при вызове) — мощная идея, но в полноценный продукт её надо проектировать вместе с безопасностью (нельзя дать кому угодно создавать tools с произвольным BSL). Отложено в v2.0 как `LN_МСРTool_Custom` контейнер с правом-фильтром.
- **Why non-commercial only:** the MCP_Distr distribution is a commercial product (`vibecoding1c.ru` license keys, `INSTALL.md` step «купи на vibecoding1c.ru»). Even idea-level borrowing is fine for personal/internal use, but for resale we need either explicit written permission or a clean spec derived from public sources only (1С platform documentation, the MCP-RFC).
- **Source:** user directive 2026-06-24 «возьми полезный код фичи или вещь для некоммерческой основы».

## 2026-06-24 — LN_MCP_1C v1.0+ additions (cursor-paged event log, prompts, MXL of objects, form note)

- **Scope:** `Extensions/LN_MCP_1C/**` only.
- **Rule:** the v1.0 release also ships the following capabilities (these are **not** v1.1 — they are inside v1.0 contract):
  - **Cursor pagination for `get_event_log`.** Tool returns `entries`, `count`, `has_more`, `next_cursor`. Cursor is `Base64(JSON({last_date, offset_in_second}))`. Implementation follows the ROCTUP pattern: pull `page_size + offset + 1` records, sort by `Дата, Сеанс, Событие, Пользователь, ПредставлениеМетаданных, ПредставлениеДанных` (tie-breakers), skip `offset` records that share `last_date`, then take `page_size`. `max_items` is kept for backward compatibility and overrides `page_size` when present.
  - **MXL of concrete metadata objects.** Address format `file://ln/mxl/<Тип>.<Имя>/<Макет>` (`Документ.РеализацияТоваровУслуг/ПФ_MXL_Накладная`). Server routes by full name through the matching root collection (`Документы`, `Справочники`, `Отчеты`, …) and calls `<Менеджер>.ПолучитьМакет(<ИмяМакета>)`. Full list of all object MXL templates is in `file://ln/_index.json` under `mxl_object_templates`. To avoid `resources/list` explosion, the listing exposes only one routing descriptor `file://ln/mxl/` + всё на маршруте.
  - **`LN_МСРПромпты` (5 prompts).** Container in `Subsystem.mcp_МСРСервер.Subsystem.mcp_КонтейнерыПромптов`. Tools (returned via `prompts/list` + `prompts/get`): `refactor_bsl`, `code_review_bsl`, `query_generator`, `error_explainer`, `schema_to_form`. Each prompt returns `{description, messages: [{role:"user", content:{type:"text", text:"..."} }]}`. The text in each prompt explicitly instructs the agent to call relevant tools first (`get_metadata`, `validate_query`, `get_event_log`) — promotes safe, grounded answers.
  - **`describe_form` extended.** Returns object's `object_attributes`, `standard_attributes`, `object_tabular_sections` (with column types), `object_commands`, `all_forms` list (each with `full_name`), plus `note` clarifying that **runtime composition of the managed form itself (Реквизиты/Элементы/Команды формы) is platform-accessible only when the form is opened on a managed client** — HTTP-service has no client session and cannot call `ПолучитьФорму()`. To get the actual form layout, agents have to read `Form.xml` from a config dump (planned in v1.1 through a `read_form_xml` tool that parses the extension's own XML or invokes 1c-graph-metadata-mcp).
- **Why:** these were originally scheduled for v1.1/v1.2 in the README roadmap. User asked to ship them now — the v1.0 contract widened to **15 LN tools + 2 vendor + 5 prompts + 5 resource categories**.
- **Source:** user directive 2026-06-24 (4 запроса: cursor pagination, MXL объектов, prompts, describe_form через КонструкторФормы).

## 2026-06-24 — LN_MCP_1C parameter conversion (clean-room from ROCTUP)

- **Scope:** `Extensions/LN_MCP_1C/CommonModules/LN_МСРКодирование`, `LN_МСРИнструментЗапросы.execute_query/execute_code`.
- **Rule:** value serialization for MCP responses lives in **one** place — `LN_МСРКодирование.БезопасноеЗначение(...)`. It handles primitives, `Массив`/`ФиксированныйМассив`, `Структура`/`ФиксированнаяСтруктура`, `Соответствие` (returns array of `{key,value}`), `ТаблицаЗначений` (array of structures), references (return `{type, presentation, uuid, link}`), `ХранилищеЗначения` (string stub), with depth limit 6 (returns `<max_depth>`). Query parameters in `execute_query` are auto-converted: ISO-8601 strings → `Дата` (via `LN_МСРКодирование.СтрокаISO8601` + `XMLЗначение`); structures `{type, uuid}` → references (via `ПолучитьСсылкуИзНавигационнойСсылки`). **Never** duplicate this logic inside individual DataProcessor managers (was a bug in earlier v1.0 drafts where `LN_МСРИнструментСсылки` called a manager-level helper that does not exist in BSL). Implementation is a clean-room rewrite of ROCTUP `БезопасноеЗначениеДляПередачи` semantics — no copy-paste — to keep the MIT-compatible licensing posture.
- **Why:** prevents BSL `ManagerModule.<Имя>` mis-calls (only common modules are callable that way) and stops the JSON serializer from receiving raw reference / collection types that the platform won't auto-translate.
- **Source:** ROCTUP cross-check 2026-06-24.

## 2026-06-24 — `execute_code` is allowed with mandatory confirmation

- **Scope:** ROCTUP `execute_code` tool calls on `onec-roctup`.
- **Rule:** `execute_code` may be used when the agent judges it useful. **Before** calling it, the agent MUST post a chat message containing (a) why this needs `execute_code` and not `get_metadata` / `execute_query` / XML read, (b) the full 1C code about to be executed, (c) potential side effects. Wait for explicit user approval ("да", "выполняй", "ок", etc.) before invoking the tool. Silent invocation is forbidden.
- **Why:** user wants control over what runs in the live base but does not consider the tool dangerous per se; transparency replaces blanket prohibition.
- **Source:** user directive 2026-06-24.

## 2026-06-24 — Infobase parameters: MCP takes precedence over `.dev.env`

- **Scope:** `INFOBASE_PATH`, `PLATFORM_VERSION`, and any other base-dependent parameter.
- **Rule:** `.dev.env` holds the **last known** values. The live base is the one currently open in 1C with `MCP_Toolkit.epf` running. When a base parameter is needed and there is any doubt about freshness — read it from ROCTUP via `execute_code` (`СтрокаСоединенияИнформационнойБазы()`, `СтрокаСистемнойИнформации()`) or `get_metadata` for compatibility mode. Do not silently update `.dev.env`; ask the user first.
- **Why:** the user works with multiple bases that may move on disk; the .dev.env-cached path can drift.
- **Source:** user directive 2026-06-24.

## 2026-06-24 — Project workspace layout (CSP)

- **Scope:** whole project `<YOUR_WORKSPACE>/`.
- **Rule:** root XML dump (Catalogs/, Documents/, CommonModules/, InformationRegisters/, …) is **READ-ONLY** reference for the main configuration. All modifications go into `Расширение/` (the extension XML). Per-base workspace model — switching base = opening a different root folder in Cursor.
- **Why:** main configuration is owned upstream; touching it breaks the support contract. Mixing extension and main config edits in one place corrupts the dump.
- **Source:** user setup directive 2026-06-24.

## 2026-06-24 — Active MCP stack: ROCTUP only

- **Scope:** all 1C tooling calls.
- **Rule:** the only MCP currently configured is `onec-roctup` (ROCTUP `1c-mcp-toolkit`, embedded server inside `.tools/1c-mcp-toolkit/MCP_Toolkit.epf`, URL `http://localhost:6003/mcp?channel=csp-test`). Calls to `1c-graph-metadata-mcp`, `1c-code-metadata-mcp`, `1c-syntax-checker-mcp`, `1c-ssl-mcp`, `1c-templates-mcp`, `1c-docs-mcp`, `1c-code-check-mcp` (all referenced by 1c-rules playbooks) are **unavailable**. Fall back to Grep over XML dump + `onec-roctup` tools.
- **Why:** MCP_Distr (vibecoding1c.ru) needs Docker + multi-hour indexing; we postponed it. ROCTUP runs without Docker / Python in 5 minutes.
- **Source:** user decision 2026-06-24 «сейчас по максимуму ROCTUP, MCP_Distr — потом».

## Migration to MCP_Distr (planned, NOT yet active)

When ready, switch from ROCTUP-only to **ROCTUP + MCP_Distr** (both side by side). Steps:

1. **Docker Desktop:** install (`winget install Docker.DockerDesktop`), start, verify `docker info`.
2. **Get embedding API key:** OpenRouter (recommended) — register at https://openrouter.ai/, paste into `EMBEDDING_API_KEY` of `<MCP_DISTR_PATH>\config.env`. Alternative: LM Studio locally if NVIDIA GPU available.
3. **Generate configuration text report:** Конфигуратор → Конфигурация → Отчёт по конфигурации → save to e.g. `E:\reports\CSP-config.txt`. Set `PATH_METADATA=E:\reports\CSP-config.txt` in `config.env`.
4. **Export configuration to files:** Конфигуратор → Конфигурация → Выгрузить конфигурацию в файлы → e.g. `E:\dumps\CSP-files`. Set `PATH_CODE=E:\dumps\CSP-files`.
5. **Set base dir for MCP indexes:** `PATH_BASES=E:\bases\mcp\csp` (per-base; for RentNet use `E:\bases\mcp\rentnet` etc.).
6. **Set platform bin path:** `PATH_1C_BIN=<YOUR_1C_BIN_PATH>`.
7. **Start 5 lightweight servers first** (no per-base indexing — instant value):
   - HelpSearch (8003), SSL (8008), Templates (8004), SyntaxCheck (8002), 1CCodeChecker (8007)
   - Follow `servers/01_*.md`, `04_*.md`, `05_*.md`, `06_*.md`, `07_*.md` respectively
8. **Then start the heavy two** (multi-hour indexing of THIS base, do it overnight):
   - GraphMetadataSearch (8006) via `Graph_metadata_search/docker-compose.yml`
   - CodeMetadataSearch (8000) via `servers/03_*.md`
9. **Update `.cursor/mcp.json`** to add 7 new servers alongside `onec-roctup` (keep ROCTUP for live data / execute_query). Reference URLs are listed in `<MCP_DISTR_PATH>\INSTALL.md` step 4.
10. **Per-base isolation:** for multi-base setup, run separate container instances per base on shifted port ranges (e.g. CSP on 8000–8008, RentNet on 8100–8108) and mount per-base volumes for Graph/CodeMetadata indexes. Each workspace's `.cursor/mcp.json` points at its own port range.
11. **Re-run `install.ps1 update -Source <ai_rules_1c-clone>`** in this project — it will silently keep working with ROCTUP additions because MCP config has `mcp.merge: true`.
12. **Once stable, lower `autoApprove`** in ROCTUP config (most reads go to MCP_Distr — ROCTUP becomes specialized for live `execute_query`).

License keys for all 7 MCP_Distr servers are already stored in `<MCP_DISTR_PATH>\config.env` (LICENSE_KEY_*).

## 2026-07-04 — MCP_Distr DEPLOYED (symbiosis with LN_MCP_1C), embeddings offline

- **Scope:** MCP stack for the CSP (<YOUR_BASE_NAME>) workspace. Supersedes the "future plan" above — the migration is now executed.
- **What runs:** 7 MCP_Distr containers + Neo4j, deployed from `<MCP_DISTR_PATH>` via Docker Desktop. Ports: syntaxcheck 8002, codemetadata 8000, templates 8004, ssl 8008 (SSL_VERSION=3.1.11), help 8003, graph 8006 (+ neo4j 7474/7687), codechecker 8007. All wired into `.cursor/mcp.json` alongside `ln-mcp-csp-test` (live base).
- **Symbiosis contract:** MCP_Distr = static search/navigation/syntax on indexes (cheap tokens, no live base). LN_MCP_1C (`ln-mcp-csp-test`, web-publication `http://localhost:81/CSP_TEST/hs/mcp/rpc`) = live infobase only — `execute_query`, `execute_code`, `get_metadata` on real data. MCP_Distr has NO live connection by design.
- **Embeddings = OFFLINE, no external key.** `IMAGE_TAG=latest` (built-in local model, CPU). `config.env` keeps `EMBEDDING_API_KEY` / `CHAT_API_KEY` empty on purpose. To speed up later: set an OpenRouter/OpenAI key and switch `IMAGE_TAG=light`.
- **GOTCHA — Graph needs a non-empty OPENAI_API_KEY even offline.** `1c_graph_metadata` (`mcp_server.py`) constructs an OpenAI client at import → crashes with `openai.OpenAIError: Missing credentials` on empty key → `restart: unless-stopped` = infinite restart loop. Fix: put a dummy value `OPENAI_API_KEY=local-offline-noop` in `Graph_metadata_search/.env` (the `.env` comment itself says "для локальных моделей укажите любое непустое значение"); business info stays off, embeddings use local fallback (`EMBEDDING_ALLOW_OFFLINE_FALLBACK=true`, `intfloat/multilingual-e5-small`). The other 6 servers start fine on an empty key.
- **Paths:** `PATH_METADATA=<YOUR_METADATA_REPORT_DIR>` (dir holding `ОтчетПоКонфигурации.txt`, 34 MB), `PATH_CODE=<YOUR_WORKSPACE>` (workspace root), `PATH_BASES=<YOUR_VECTOR_DB_DIR>` (vector DB volumes — mandatory to avoid re-indexing), `PATH_1C_BIN=<YOUR_1C_BIN_PATH>`. Graph also mounts `METADATA_FILES_HOST_PATH=<YOUR_WORKSPACE>` for the BSL call graph.
- **CAVEAT — PATH_CODE noise.** The workspace root also contains `Extensions/`, `Расширение*/`, and `tests/vanessa-automation/.../CF/*` (foreign config dumps). CodeMetadata/Graph will index those too → possible noise in results. Clean fix (future): produce a dump of ONLY the main config and re-point the `/app/code` volume.
- **1С:Напарник token** for `1c_code_checker` stored in `config.env` `ONEC_AI_TOKEN`.
- **glm-worker temporarily OFF.** Global `~/.cursor/mcp.json` emptied (backup: `mcp.json.glm-backup`) at user request while testing MCP_Distr. Restore from backup to re-enable.
- **Source:** user directive 2026-07-04 «разверни MCP_Distr со всей историей, симбиоз с LN_MCP_1C, glm-worker пока выключить».

## 2026-07-04 — MCP_Distr TEST RESULTS (final, post-indexing)

- **Scope:** verification of all 7 MCP_Distr servers + LN_MCP after indexing completed.
- **All 7 MCP_Distr servers pass real tool calls** (not just tools/list): syntaxcheck caught `ParseError`; templates returned POST HTTP-request template; ssl returned 5 BSP 3.1.11 hits for `ЗначениеЗаполнено`; help `docsearch` returned platform docs for `ТаблицаЗначений` (23957 docs indexed, BM25 ready); codechecker `check_1c_code` returned review remarks, `its_help` found ITS article with 10 docs — **token valid, the earlier 403 was a transient 1c.ai cold-start warmup, not auth failure**; codemeta `codesearch` returned a Procedure with line range (6704 code files, 67k chunks, vector index built with offline `intfloat/multilingual-e5-small`); graph `get_object_dossier` on `Справочник.Пользователи` returned 16 attributes (structural tools OK).
- **KNOWN ISSUE — graph vector search disabled.** Graph index was built with `openai:text-embedding-ada-002` (the dummy `OPENAI_API_KEY=local-offline-noop` was accepted as a valid OpenAI provider at indexing time, before the offline fallback kicked in for actual embedding work). At query time the server tries offline `intfloat/multilingual-e5-small`, detects mismatch, and **skips vector search** — `search_metadata_by_description` / `business_search` / `answer_metadata_question` degrade to fulltext mode. **Structural tools are unaffected** (trace_impact, get_object_dossier, find_usages, trace_call_chain, execute_metadata_cypher — they don't need embeddings). Semantic code search is covered by `1c-code-metadata-mcp` `codesearch` which correctly used the offline model. **Fix (not applied, not critical for symbiosis):** set `OPENAI_API_KEY=` empty (or force `EMBEDDING_PROVIDER=offline`) in `Graph_metadata_search/.env`, recreate the graph stack, re-index (~5-10 min structural, no routine embeddings).
- **Graph `unhealthy` in `docker ps` is cosmetic.** Healthcheck uses `curl` which is absent from the image; the service itself responds normally.
- **LN_MCP `get_bsl_syntax_help` returns empty** — vendor template `syntax_1c` is not loaded into the infobase. Platform syntax help is covered by `1c-docs-mcp` `docsearch` instead. Other LN tools (`execute_query`, `get_metadata`, `list_extensions`) work.
- **Docker VM clock drift when host sleeps.** Logs inside containers can lag hours behind host time when the host went to sleep (codemeta log showed 00:25 while host was at 03:31). Containers are NOT frozen at the indexing level — CPU% confirms live activity. Don't panic on stale log timestamps; check `docker stats` CPU to confirm liveness.
- **Test harness:** `scripts/test_mcp.ps1` — streamable-http MCP harness (initialize → notifications/initialized → tools/list → tools/call). For cyrillic args use `-CallArgsFile` with a UTF-8 file or inline `\u`-escapes; PS 5.1 console codepage mangles cyrillic passed via `-CallArgs` string.
- **Source:** autonomous overnight monitoring + test run, user directive 2026-07-04 «когда всё догрузится, попробуй сделать тесты что всё работает — и MCP_Distr, и LN_MCP».

## 2026-07-04 — FIX: 1c_help_mcp reindexes on every restart unless RESET_DATABASE=false

- **Scope:** `1c_help_mcp` container only (port 8003, `comol/1c_help_mcp:latest`).
- **Problem:** On every container start, help wiped `chroma_db` and re-indexed all 23957 platform docs from scratch (~12-15 min, CPU 1500%, Vmmem spike). Volume `<YOUR_VECTOR_DB_DIR>\mcp_docs -> /app/chroma_db` exists and persists, but the server's default `RESET_DATABASE=True` (Cython-compiled `main.cpython-*.so` reads env, defaults to True when unset) cleared it on each boot.
- **Root cause:** container was launched via `docker run` without `-e RESET_DATABASE=false`; the example `start-docker.sh` in the image sets it to false but the actual deploy command omitted it.
- **Fix applied:** recreated container with `-e RESET_DATABASE=false` (plus the original params: LICENSE_KEY, 1C_BIN_PATH=/1c_docs, both volume bind-mounts, `--restart unless-stopped`). Startup now loads existing ChromaDB collection + BM25 stats pickle from disk → **20 seconds to ready, no reindexing**.
- **Recreate command (canonical, use on any future redeploy):**
  ```bash
  docker run -d --name 1c_help_mcp \
    -p 8003:8003 \
    -e LICENSE_KEY=<YOUR_MCP_DISTR_LICENSE_KEY> \
    -e "1C_BIN_PATH=/1c_docs" \
    -e RESET_DATABASE=false \
    -v "<YOUR_VECTOR_DB_DIR>\mcp_docs:/app/chroma_db" \
    -v "<YOUR_1C_BIN_PATH>:/1c_docs" \
    --restart unless-stopped \
    comol/1c_help_mcp:latest
  ```
- **If a full reindex is ever needed** (1C platform updated, docs changed): temporarily set `RESET_DATABASE=true` once, let it index, then flip back to `false`.
- **Source:** user report «1c_help_mcp каждый раз при запуске будет индексироваться» → investigation found `RESET_DATABASE is True` in container logs despite `start-docker.sh` showing `false` (the deploy `docker run` omitted the env).

## 2026-07-04 — WSL2 memory config (`.wslconfig`)

- **Scope:** Docker Desktop WSL2 VM running MCP_Distr.
- **Config:** `~/.wslconfig` — `memory=32GB`, `swap=0`, `autoMemoryReclaim=gradual`, `sparseVhd=true`. Total host RAM 64 GB.
- **Effect:** WSL2 VM capped at 32 GB (was 50% default = 32 GB, but now explicit); idle memory reclaimed back to Windows gradually when containers are quiet. Vmmem under load = ~20-22 GB (8 containers, ~11.6 GB container RSS + WSL2 page cache); in idle should drop toward ~12-14 GB.
- **Apply:** `wsl --shutdown` (restarts WSL2 VM + Docker Desktop). Note: `wsl --shutdown` kills all containers; they auto-start via `--restart unless-stopped`, but `1c_help_mcp` will need its `RESET_DATABASE=false` env (already baked into the recreated container).
- **Source:** user directive 2026-07-04 «сделай 32 чтобы в потолок не упирался но оптимально».

## 2026-07-04 — FIX: 1c_graph_metadata healthcheck (curl → python socket)

- **Scope:** `1c_graph_metadata` container (port 8006, `comol/1c_graph_metadata:latest`).
- **Problem:** original `docker-compose.yml` healthcheck used `curl -f http://localhost:8006/search`, but `curl` is not installed in the slim Python image → Docker marked container `unhealthy` even though the MCP service itself was running fine. Cosmetic but misleading.
- **Fix applied:** replaced healthcheck in `<MCP_DISTR_PATH>\Graph_metadata_search\docker-compose.yml` with a `python` socket check (python IS in the image):
  ```yaml
  healthcheck:
    test: ["CMD-SHELL", "python -c \"import socket,sys; s=socket.socket(); s.settimeout(3); sys.exit(0 if s.connect_ex(('localhost',8006))==0 else 1)\""]
    interval: 60s
    timeout: 30s
    retries: 5
    start_period: 120s
  ```
- **Apply:** `docker compose up -d` in `Graph_metadata_search/` (recreates only `mcp-app`, neo4j untouched). Result: `1c_graph_metadata Up (healthy)`.
- **Source:** user directive 2026-07-04 «Graph unhealthy — что это значит, не понимаю» → fix approved.

