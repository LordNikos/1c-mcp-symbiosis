# Troubleshooting — 1C MCP Symbiosis

Известные проблемы и фиксы. Подробные записи — `cursor/memory.md`.

## 1. `1c_graph_metadata` restart loop / `openai.OpenAIError: Missing credentials`

**Симптом:** контейнер падает при старте с `openai.OpenAIError: Missing credentials`, restart-loop.

**Причина:** `mcp_server.py` графа конструирует OpenAI-клиент при импорте. Пустой `OPENAI_API_KEY` → краш. Даже если используешь offline-эмбеддинги, ключ должен быть **непустым**.

**Фикс:** в `Graph_metadata_search/.env` поставить `OPENAI_API_KEY=local-offline-noop` (dummy). Сервер инициализируется, потом переключается на offline `intfloat/multilingual-e5-small` (`EMBEDDING_ALLOW_OFFLINE_FALLBACK=true`). Остальные 6 серверов работают с пустым ключом.

## 2. `1c_graph_metadata` OOM during indexing

**Симптом:** контейнер падает с OutOfMemory при построении BSL code graph / routine embeddings.

**Причина:** лимит памяти контейнера 1 ГБ — мало для крупных конфигураций.

**Фикс:** в `Graph_metadata_search/docker-compose.yml`:
- `mcp-app` `deploy.resources.limits.memory: 8G`
- `neo4j` `NEO4J_server_memory_heap_max__size=2g`, `NEO4J_server_memory_pagecache_size=1g` (лимит 4G)
- `INDEX_BATCH_SIZE=128`, `ENABLE_ROUTINE_EMBEDDINGS=false` в `.env`

Этот фикс уже применён в `docker/Graph_metadata_search/docker-compose.yml` этого репо.

## 3. `1c_graph_metadata` unhealthy в `docker ps`

**Симптом:** статус `unhealthy`, хотя сервис отвечает на MCP-запросы.

**Причина:** healthcheck использует `curl`, которого нет в slim-образе.

**Фикс:** заменить healthcheck на `python` socket-check (python есть в образе). Уже применено в `docker/Graph_metadata_search/docker-compose.yml`:

```yaml
healthcheck:
  test: ["CMD-SHELL", "python -c \"import socket,sys; s=socket.socket(); s.settimeout(3); sys.exit(0 if s.connect_ex(('localhost',8006))==0 else 1)\""]
  interval: 60s
  timeout: 30s
  retries: 5
  start_period: 120s
```

## 4. Graph vector search disabled (mismatch)

**Симптом:** `search_metadata_by_description`, `business_search`, `answer_metadata_question` работают только в fulltext-режиме; в логе `Query embedding model mismatch: index built with 'openai:text-embedding-ada-002', fallback would use 'offline:intfloat/multilingual-e5-small'. Skipping vector search.`

**Причина:** индекс графа построен с openai-моделью (dummy `OPENAI_API_KEY=local-offline-noop` был принят как валидный провайдер), а query идёт через offline-модель → mismatch → skip.

**Влияние:** structural tools (`trace_impact`, `get_object_dossier`, `find_usages`, `trace_call_chain`, `execute_metadata_cypher`) — **не затронуты**, работают. Семантический поиск по коду покрыт `1c-code-metadata-mcp` `codesearch`.

**Фикс (не применён — не критично):** поставить `OPENAI_API_KEY=` пустым (или явно `EMBEDDING_PROVIDER=offline`), пересоздать граф, переиндексировать (~5-10 мин structural, без routine embeddings).

## 5. `1c_help_mcp` переиндексирует при каждом старте (~12 мин)

**Симптом:** каждый старт контейнера help → полная переиндексация 23957 доков, CPU 1500%, ~12-15 мин.

**Причина:** env `RESET_DATABASE` не задан → код по дефолту `True` → стирает ChromaDB при старте. Volume на диске есть, но его сносят.

**Фикс:** пересоздать контейнер с `-e RESET_DATABASE=false`. Каноническая команда:

```bash
docker run -d --name 1c_help_mcp \
  -p 8003:8003 \
  -e LICENSE_KEY=<your-help-license-key> \
  -e "1C_BIN_PATH=/1c_docs" \
  -e RESET_DATABASE=false \
  -v "<YOUR_VECTOR_DB_DIR>\mcp_docs:/app/chroma_db" \
  -v "<YOUR_1C_BIN_PATH>:/1c_docs" \
  --restart unless-stopped \
  comol/1c_help_mcp:latest
```

После фикса help стартует за **20 секунд** (грузит индекс с диска).

## 6. `1c_code_checker` возвращает 403 от 1c.ai

**Симптом:** `check_1c_code`, `its_help` → `Ошибка авторизации сервиса: 403`.

**Причина 1 (транзиент):** 1c.ai на холодном старте отбивает первый auth-запрос. Решение: повторить вызов через минуту.

**Причина 2 (реальная):** невалидный `ONEC_AI_TOKEN` в `config.env`. Получить токен на https://partner.1c.ru/.

## 7. LN_MCP `get_bsl_syntax_help` возвращает пусто

**Симптом:** `{"topic": "...", "matches": [], "matches_count": 0}` для любого запроса.

**Причина:** vendor-шаблон `syntax_1c` не загружен в ИБ.

**Решение:** **не использовать** этот tool. Платформенная справка покрыта `1c-docs-mcp` `docsearch` / `docinfo` (23957 доков, работает).

## 8. Vmmem жрёт 20+ ГБ

**Ожидаемое поведение:** 8 контейнеров с локальными эмбеддингами + WSL2 page cache = ~20 ГБ при работе.

**Оптимизация:** `.wslconfig` с `memory=32GB` (потолок), `autoMemoryReclaim=gradual` (idle-reclaim), `sparseVhd=true`. В простое Vmmem проседает до ~12-14 ГБ, под нагрузкой растёт до ~20 ГБ.

**Apply:** `wsl --shutdown` (рестарт WSL2 VM + Docker Desktop; контейнеры авто-стартуют через `--restart unless-stopped`).

## 9. Docker VM clock drift (хост уходил в сон)

**Симптом:** логи контейнеров отстают на часы от хоста; кажется, что индексация зависла.

**Причина:** хост ушёл в сон → WSL2 VM на паузу → часы контейнеров остановились. CPU% через `docker stats` показывает реальную активность.

**Решение:** проверить `docker stats` CPU — если >0%, контейнер жив. Не паниковать из-за отстающих логов.

## 10. Codemeta медленно индексирует (concurrency=1)

**Симптом:** `Phase 2/3 (code): forcing EMBEDDING_CONCURRENCY=1` — индексация 6720 .bsl идёт ~30-60 мин вместо ~10.

**Причина:** локальный embedding-провайдер (CPU) принудительно ставит concurrency=1, чтобы не перегрузить.

**Решение:** терпеть. Или подключить внешний embedding API (OpenRouter/OpenAI) и переключить `IMAGE_TAG=light` — будет concurrency=6.
