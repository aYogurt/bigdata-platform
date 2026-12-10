<script setup>
import { computed, onMounted, ref } from 'vue'

const KEY_LABELS = {
  list: '明细列表 (list)',
  by_year: '按年份聚合 (by_year)',
  by_court: '按法院聚合 (by_court)',
  by_reason: '按案由聚合 (by_reason)',
}

const queryKey = ref('list')
const keys = ref(Object.keys(KEY_LABELS))
const health = ref('unknown') // up | down | unknown
const loading = ref(false)
const error = ref('')
const result = ref(null)
const elapsedMs = ref(null)

const columns = computed(() => {
  const rows = result.value?.rows
  if (!rows?.length) return []
  return Object.keys(rows[0])
})

async function checkHealth() {
  try {
    const res = await fetch('/api/health')
    const data = await res.json()
    health.value = data.status === 'UP' ? 'up' : 'down'
  } catch {
    health.value = 'down'
  }
}

async function loadKeys() {
  try {
    const res = await fetch('/api/query/keys')
    if (!res.ok) return
    const data = await res.json()
    if (Array.isArray(data.allowedQueryKeys) && data.allowedQueryKeys.length) {
      keys.value = data.allowedQueryKeys
      if (!keys.value.includes(queryKey.value)) {
        queryKey.value = keys.value[0]
      }
    }
  } catch {
    /* keep defaults */
  }
}

async function runQuery() {
  error.value = ''
  result.value = null
  elapsedMs.value = null
  loading.value = true
  const t0 = performance.now()
  try {
    const res = await fetch(`/api/query?queryKey=${encodeURIComponent(queryKey.value)}`)
    const data = await res.json()
    if (!res.ok) {
      error.value = data.message || data.error || `HTTP ${res.status}`
      return
    }
    result.value = data
  } catch (e) {
    error.value = e.message || String(e)
    health.value = 'down'
  } finally {
    elapsedMs.value = Math.round(performance.now() - t0)
    loading.value = false
    checkHealth()
  }
}

onMounted(() => {
  checkHealth()
  loadKeys()
})
</script>

<template>
  <div class="page">
    <header class="hero">
      <div class="brand">
        <span class="brand-mark">JP</span>
        <div>
          <h1>裁判文书查询</h1>
          <p class="sub">Profile C · 白名单 queryKey → judgment.judgment_main</p>
        </div>
      </div>
      <div class="status" :class="health">
        <span class="dot" />
        <span v-if="health === 'up'">API 8088 · UP</span>
        <span v-else-if="health === 'down'">API 不可达 · 请先起 judgment-query-api</span>
        <span v-else>检测中…</span>
      </div>
    </header>

    <section class="panel controls">
      <label>
        查询键
        <select v-model="queryKey" :disabled="loading">
          <option v-for="k in keys" :key="k" :value="k">
            {{ KEY_LABELS[k] || k }}
          </option>
        </select>
      </label>
      <button class="primary" :disabled="loading || health === 'down'" @click="runQuery">
        {{ loading ? '查询中…（首次可能 20～40s）' : '查询' }}
      </button>
      <button class="ghost" :disabled="loading" @click="checkHealth">刷新状态</button>
    </section>

    <p v-if="error" class="banner bad">{{ error }}</p>
    <p v-if="loading" class="banner warn">
      正在经 docker exec 调 spark-sql，请稍候…
    </p>

    <section v-if="result" class="panel">
      <div class="meta">
        <span><strong>queryKey</strong> {{ result.queryKey }}</span>
        <span><strong>行数</strong> {{ result.rowCount }}</span>
        <span v-if="elapsedMs != null"><strong>耗时</strong> {{ elapsedMs }} ms</span>
      </div>
      <pre class="sql">{{ result.sql }}</pre>
      <div class="table-wrap">
        <table v-if="columns.length">
          <thead>
            <tr>
              <th v-for="c in columns" :key="c">{{ c }}</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="(row, i) in result.rows" :key="i">
              <td v-for="c in columns" :key="c">{{ row[c] }}</td>
            </tr>
          </tbody>
        </table>
        <p v-else class="muted">无数据行</p>
      </div>
    </section>

    <footer>
      开发：<code>npm run dev</code> → http://localhost:5173（代理 /api → :8088）
    </footer>
  </div>
</template>

<style scoped>
.page {
  max-width: 1100px;
  margin: 0 auto;
  padding: 2rem 1.25rem 3rem;
}

.hero {
  display: flex;
  flex-wrap: wrap;
  align-items: flex-start;
  justify-content: space-between;
  gap: 1rem;
  margin-bottom: 1.5rem;
}

.brand {
  display: flex;
  gap: 0.9rem;
  align-items: center;
}

.brand-mark {
  width: 48px;
  height: 48px;
  border-radius: 12px;
  display: grid;
  place-items: center;
  font-weight: 700;
  letter-spacing: 0.02em;
  background: linear-gradient(145deg, var(--accent), #1a5c8a);
  box-shadow: 0 8px 24px #3d8bfd33;
}

h1 {
  margin: 0;
  font-size: 1.55rem;
  font-weight: 650;
}

.sub {
  margin: 0.25rem 0 0;
  color: var(--muted);
  font-size: 0.9rem;
}

.status {
  display: inline-flex;
  align-items: center;
  gap: 0.5rem;
  padding: 0.45rem 0.85rem;
  border-radius: 999px;
  background: var(--panel);
  border: 1px solid var(--border);
  font-size: 0.85rem;
  color: var(--muted);
}

.status .dot {
  width: 8px;
  height: 8px;
  border-radius: 50%;
  background: var(--muted);
}

.status.up .dot {
  background: var(--ok);
  box-shadow: 0 0 8px var(--ok);
}

.status.up {
  color: var(--ok);
}

.status.down .dot {
  background: var(--bad);
}

.status.down {
  color: var(--bad);
}

.panel {
  background: var(--panel);
  border: 1px solid var(--border);
  border-radius: 14px;
  padding: 1.1rem 1.25rem;
  margin-bottom: 1rem;
}

.controls {
  display: flex;
  flex-wrap: wrap;
  gap: 0.75rem;
  align-items: flex-end;
}

label {
  display: flex;
  flex-direction: column;
  gap: 0.35rem;
  font-size: 0.8rem;
  color: var(--muted);
  min-width: 220px;
  flex: 1;
}

select {
  padding: 0.55rem 0.75rem;
  border-radius: 8px;
  border: 1px solid var(--border);
  background: var(--bg);
  color: var(--text);
}

button {
  padding: 0.6rem 1.1rem;
  border-radius: 8px;
  border: 1px solid var(--border);
  cursor: pointer;
}

button:disabled {
  opacity: 0.55;
  cursor: not-allowed;
}

button.primary {
  background: var(--accent);
  border-color: var(--accent-dim);
  color: #fff;
  font-weight: 600;
}

button.ghost {
  background: transparent;
  color: var(--muted);
}

.banner {
  padding: 0.75rem 1rem;
  border-radius: 10px;
  margin: 0 0 1rem;
  font-size: 0.9rem;
}

.banner.bad {
  background: #f0717818;
  color: var(--bad);
  border: 1px solid #f0717844;
}

.banner.warn {
  background: #e6c07b18;
  color: var(--warn);
  border: 1px solid #e6c07b44;
}

.meta {
  display: flex;
  flex-wrap: wrap;
  gap: 1rem 1.5rem;
  margin-bottom: 0.75rem;
  font-size: 0.9rem;
  color: var(--muted);
}

.meta strong {
  color: var(--text);
  font-weight: 600;
  margin-right: 0.35rem;
}

.sql {
  margin: 0 0 1rem;
  padding: 0.75rem 0.9rem;
  background: var(--bg);
  border-radius: 8px;
  border: 1px solid var(--border);
  font-size: 0.78rem;
  overflow-x: auto;
  white-space: pre-wrap;
  color: #9ecbff;
}

.table-wrap {
  overflow-x: auto;
}

table {
  width: 100%;
  border-collapse: collapse;
  font-size: 0.85rem;
}

th,
td {
  text-align: left;
  padding: 0.55rem 0.65rem;
  border-bottom: 1px solid var(--border);
  vertical-align: top;
  max-width: 280px;
  word-break: break-word;
}

th {
  color: var(--muted);
  font-weight: 600;
  font-size: 0.75rem;
  text-transform: none;
  white-space: nowrap;
}

tbody tr:hover td {
  background: #ffffff06;
}

.muted {
  color: var(--muted);
}

footer {
  margin-top: 1.5rem;
  font-size: 0.8rem;
  color: var(--muted);
}

footer code {
  font-size: 0.85em;
  color: #9ecbff;
}
</style>
