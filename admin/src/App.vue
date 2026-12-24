<script setup lang="ts">
import { ref, reactive, computed } from 'vue'
import { ElMessage, ElMessageBox } from 'element-plus'
import {
  DataAnalysis,
  Warning,
  Tickets,
  Goods,
  Menu,
  Box,
  Search,
  Plus,
  SwitchButton,
  Shop,
  Refresh,
} from '@element-plus/icons-vue'
interface Category {
  id: number
  name: string
}
interface Product {
  id?: number
  version?: number
  name: string
  price: number
  stock: number
  active: boolean
  categoryId?: number
  description: string
  tag: string
  spec: string
  image: string
}
interface Order {
  id: string
  recipient: string
  phone: string
  address: string
  status: string
  tracking: string
  total: number
  createdAt: string
  items: (Product & { qty: number })[]
}
type Result<T> = { items: T[]; total: number }
const sections = ['商品管理', '分类管理', '订单管理', '经营概览', '库存预警', '退款审核']
interface Summary {
  orderCount: number
  waiting: number
  reviewing: number
  sales: number
  low: number
  top: { id: number; name: string; units: number; amount: number }[]
}
const summary = ref<Summary>()
const threshold = ref(10)
const states: Record<string, string> = {
  PENDING: '待付款',
  PAID: '待发货',
  SHIPPED: '待收货',
  DONE: '已完成',
  REFUNDING: '退款中',
  REFUNDED: '已退款',
  CANCELLED: '已取消',
}
const menu = ref(3),
  token = ref(localStorage.getItem('merchant') || ''),
  busy = ref(false)
const loginForm = reactive({ username: 'admin', password: '' })
const page = ref(1),
  total = ref(0),
  keyword = ref(''),
  filter = ref(''),
  cat = ref<number>()
const cats = ref<Category[]>([]),
  products = ref<Product[]>([]),
  orders = ref<Order[]>([])
const editor = ref(false),
  draft = ref<Product>(blank()),
  price = ref(0)
const catNames = computed(() => new Map(cats.value.map((c) => [c.id, c.name])))
const yuan = (n: number) => (n / 100).toFixed(2)
function blank(): Product {
  return { name: '', spec: '', price: 0, stock: 0, active: true, description: '', tag: '', image: '' }
}
function logout() {
  summary.value = undefined
  token.value = ''
  localStorage.removeItem('merchant')
  editor.value = false
  products.value = []
  orders.value = []
  loginForm.password = ''
}
async function request<T = unknown>(path: string, data?: object, method = data ? 'POST' : 'GET'): Promise<T> {
  const res = await fetch('/api/' + path, {
    method,
    headers: { Authorization: 'Bearer ' + token.value, 'Content-Type': 'application/json' },
    body: JSON.stringify(data),
  })
  const body = await res.text()
  const obj = body ? JSON.parse(body) : null
  if (!res.ok) {
    if ([401, 403].includes(res.status)) logout()
    throw new Error(obj?.message || '请求失败')
  }
  return obj
}
async function run(fn: () => Promise<void>) {
  if (busy.value) return
  busy.value = true
  try {
    await fn()
  } catch (e) {
    if (e instanceof Error) ElMessage.error(e.message)
  } finally {
    busy.value = false
  }
}
function login() {
  run(async () => {
    const result = await request<{ token: string; user: { admin: boolean } }>('login', loginForm)
    if (!result.user.admin) throw new Error('需要商家账号')
    token.value = result.token
    localStorage.setItem('merchant', token.value)
    await load()
  })
}
async function load() {
  cats.value = await request<Category[]>('categories')
  const query = '?all=true&page=' + page.value + '&q=' + encodeURIComponent(keyword.value)
  if (menu.value === 3) {
    summary.value = await request<Summary>('admin/summary')
  } else if (menu.value === 0 || menu.value === 4) {
    const data = await request<Result<Product>>(
      'products' +
        query +
        '&category=' +
        (cat.value || 0) +
        (menu.value === 4 ? '&low=' + (threshold.value ?? 10) : ''),
    )
    products.value = data.items
    total.value = data.total
  } else if (menu.value === 2 || menu.value === 5) {
    const data = await request<Result<Order>>('orders' + query + '&status=' + filter.value)
    orders.value = data.items
    total.value = data.total
  }
}
function reload(n = 1) {
  if (!busy.value) {
    page.value = n
    run(load)
  }
}
function select(idx: number, status = '') {
  if (busy.value) return
  menu.value = idx
  filter.value = idx === 5 ? 'REFUNDING' : status
  threshold.value = 10
  total.value = 0
  products.value = []
  orders.value = []
  cat.value = undefined
  keyword.value = ''
  reload()
}
function edit(p?: Product) {
  draft.value = p ? { ...p } : blank()
  price.value = draft.value.price / 100
  editor.value = true
}
function save(p: Product) {
  run(async () => {
    await request('admin/products', p)
    editor.value = false
    ElMessage.success('商品已更新')
    if (!p.id) {
      page.value = 1
      cat.value = undefined
      keyword.value = ''
    }
    await load()
  })
}
function category(c?: Category) {
  run(async () => {
    const answer = await ElMessageBox.prompt('分类名称', c ? '编辑分类' : '新增分类', {
      inputValue: c?.name,
      inputPattern: /^.{1,12}$/,
      inputErrorMessage: '请输入 1–12 个字',
    })
    await request('admin/categories', { id: c?.id, name: answer.value })
    await load()
  })
}
function remove(c: Category) {
  run(async () => {
    await ElMessageBox.confirm('确认删除分类「' + c.name + '」？', '删除分类', { type: 'warning' })
    await request('admin/categories/' + c.id, undefined, 'DELETE')
    await load()
  })
}
function ship(o: Order) {
  run(async () => {
    const answer = await ElMessageBox.prompt('请填写物流公司和单号', '发货 · ' + o.id, {
      inputPlaceholder: '示例物流 YS123456',
      inputPattern: /^.{1,80}$/,
      inputErrorMessage: '请输入物流信息',
    })
    await request('orders/' + o.id + '/ship', { tracking: answer.value })
    ElMessage.success('发货成功')
    await load()
  })
}
function review(id: string, approve: boolean) {
  run(async () => {
    let reason = ''
    if (approve) await ElMessageBox.confirm('确认全额模拟退款并回补库存？', '订单 ' + id)
    else
      reason = (
        await ElMessageBox.prompt('请说明拒绝原因，订单将恢复为待发货', '拒绝退款', {
          inputPattern: /^.{1,120}$/,
          inputErrorMessage: '请输入 1–120 个字',
        })
      ).value
    await request('orders/' + id + (approve ? '/approve' : '/reject'), { reason })
    ElMessage.success('审核完成')
    if (orders.value.length === 1 && page.value > 1) page.value--
    await load()
  })
}
if (token.value) run(load)
</script>
<template>
  <main class="gate" v-if="!token">
    <el-form class="login" @submit.prevent="login" size="large">
      <div class="brand"><img :src="'/static/logo.svg'" />云商优选</div>
      <h2>商家工作台</h2>
      <el-form-item><el-input v-model="loginForm.username" placeholder="商家账号" /></el-form-item>
      <el-form-item
        ><el-input v-model="loginForm.password" placeholder="密码" type="password" show-password
      /></el-form-item>
      <el-button native-type="submit" type="primary" :loading="busy">登录</el-button>
      <p>演示账号 admin　密码 admin123</p>
    </el-form>
  </main>
  <main v-else class="shell">
    <aside>
      <div class="brand"><img :src="'/static/logo.svg'" />云商优选</div>
      <small>商家工作台</small>
      <button v-for="i in [3, 0, 1, 4, 2, 5]" :key="i" :class="{ active: i === menu }" @click="select(i)">
        <el-icon><component :is="[Goods, Menu, Box, DataAnalysis, Warning, Tickets][i]" /></el-icon
        >{{ sections[i] }}
      </button>
    </aside>
    <section>
      <header>
        <div>
          商家工作台　/　<b>{{ sections[menu] }}</b>
        </div>
        <span class="space" />
        <el-button :icon="Shop" text tag="a" href="http://127.0.0.1:8088/" target="_blank"
          >访问商城</el-button
        >
        <el-button
          :icon="SwitchButton"
          text
          @click="
            run(async () => {
              await request('logout', {})
              logout()
            })
          "
          >退出</el-button
        >
      </header>
      <article>
        <div class="row">
          <h2>{{ sections[menu] }}</h2>
          <span class="space" />
          <el-button :icon="Refresh" @click="reload(page)">刷新</el-button>
          <el-button v-if="menu < 2" :icon="Plus" type="primary" @click="menu === 0 ? edit() : category()"
            >新增{{ menu === 0 ? '商品' : '分类' }}</el-button
          >
        </div>
        <div class="panel" v-loading="busy">
          <template v-if="menu === 3">
            <template v-if="summary">
              <div class="metrics">
                <button @click="select(2)">
                  累计订单<strong>{{ summary.orderCount }}</strong
                  >查看全部 ›
                </button>
                <button @click="select(2, 'PAID')">
                  待发货<strong>{{ summary.waiting }}</strong
                  >处理发货 ›
                </button>
                <button @click="select(5)">
                  退款中<strong>{{ summary.reviewing }}</strong
                  >前往审核 ›
                </button>
                <button @click="select(4)">
                  库存 ≤ 10<strong>{{ summary.low }}</strong
                  >查看在售商品 ›
                </button>
              </div>
              <h3>累计销售额　¥{{ yuan(summary.sales) }}</h3>
              <small>销售额与销量仅统计待发货、待收货和已完成订单，含演示交易。</small>
              <h3>热销商品 · 前 8 名</h3>
              <el-table :data="summary.top" empty-text="暂无销售记录">
                <el-table-column type="index" label="排名" width="80" />
                <el-table-column prop="name" label="商品名称" />
                <el-table-column label="销量"
                  ><template #default="{ row }"
                    ><div class="row">
                      {{ row.units
                      }}<el-progress
                        style="width: 60%"
                        :show-text="false"
                        color="#28956d"
                        :percentage="(row.units / summary.top[0].units) * 100"
                      /></div></template
                ></el-table-column>
                <el-table-column label="销售额"
                  ><template #default="{ row }">¥{{ yuan(row.amount) }}</template></el-table-column
                >
              </el-table>
            </template>
            <el-empty v-else description="暂无数据，请刷新" />
          </template>
          <template v-else>
            <div v-if="menu !== 1" class="row toolbar">
              <el-input
                v-model="keyword"
                :prefix-icon="Search"
                :placeholder="menu === 2 || menu === 5 ? '订单号、收件人或手机号' : '搜索商品名称'"
                clearable
                @clear="reload()"
                @keyup.enter="reload()"
              />
              <template v-if="menu === 4"
                >在售库存 ≤
                <el-input-number
                  v-model="threshold"
                  :min="0"
                  :max="10000000"
                  :precision="0"
                  @change="reload()"
              /></template>
              <el-select
                v-if="menu === 0 || menu === 4"
                v-model="cat"
                placeholder="全部分类"
                clearable
                @change="reload()"
              >
                <el-option v-for="c in cats" :key="c.id" :value="c.id" :label="c.name" />
              </el-select>
              <el-select
                v-else-if="menu === 2"
                v-model="filter"
                placeholder="全部状态"
                clearable
                value-on-clear=""
                @change="reload()"
              >
                <el-option v-for="(name, id) in states" :key="id" :value="id" :label="name" />
              </el-select>
              <el-button type="primary" @click="reload()">查询</el-button>
            </div>
            <el-table v-if="menu === 0 || menu === 4" :data="products">
              <el-table-column label="商品信息" min-width="225"
                ><template #default="{ row }">
                  <div class="row">
                    <img :src="row.image" />
                    <div>
                      <b>{{ row.name }}</b
                      ><small>{{ row.spec }}</small>
                    </div>
                  </div>
                </template></el-table-column
              >
              <el-table-column label="分类" min-width="110"
                ><template #default="{ row }">{{ catNames.get(row.categoryId) }}</template></el-table-column
              >
              <el-table-column label="售价" min-width="100"
                ><template #default="{ row }">¥{{ yuan(row.price) }}</template></el-table-column
              >
              <el-table-column prop="stock" label="可售库存" width="95" />
              <el-table-column label="状态" width="98"
                ><template #default="{ row }"
                  ><el-tag :type="row.active ? 'success' : 'info'">{{
                    row.active ? '已上架' : '已下架'
                  }}</el-tag></template
                ></el-table-column
              >
              <el-table-column label="操作" width="116" fixed="right"
                ><template #default="{ row }">
                  <el-button link type="primary" @click="edit(row)">编辑</el-button>
                  <el-button
                    link
                    :type="row.active ? 'warning' : 'primary'"
                    @click="save({ ...row, active: !row.active })"
                    >{{ row.active ? '下架' : '上架' }}</el-button
                  >
                </template></el-table-column
              >
            </el-table>
            <el-table v-else-if="menu === 1" :data="cats">
              <el-table-column prop="id" label="分类 ID" /><el-table-column prop="name" label="分类名称" />
              <el-table-column label="操作"
                ><template #default="{ row }">
                  <el-button link type="primary" @click="category(row)">编辑</el-button>
                  <el-button link type="danger" @click="remove(row)">删除</el-button>
                </template></el-table-column
              >
            </el-table>
            <el-table v-else :data="orders">
              <el-table-column label="订单号 / 下单时间" min-width="206"
                ><template #default="{ row }"
                  >{{ row.id }}<small>{{ row.createdAt }}</small></template
                ></el-table-column
              >
              <el-table-column label="商品明细" min-width="175"
                ><template #default="{ row }"
                  ><div v-for="p in row.items" :key="p.productId">
                    {{ p.name }} × {{ p.qty }}<small>{{ p.spec }}</small>
                  </div></template
                ></el-table-column
              >
              <el-table-column label="收件信息" min-width="180"
                ><template #default="{ row }"
                  >{{ row.recipient }} {{ row.phone }}<small>{{ row.address }}</small></template
                ></el-table-column
              >
              <el-table-column label="合计" width="95"
                ><template #default="{ row }">¥{{ yuan(row.total) }}</template></el-table-column
              >
              <el-table-column label="订单状态" min-width="140"
                ><template #default="{ row }"
                  ><el-tag :type="row.status === 'PAID' ? 'warning' : 'info'">{{ states[row.status] }}</el-tag
                  ><small>{{ row.tracking }}</small>
                  <div v-if="row.reason">
                    退款原因 · {{ row.reason }}<small>{{ row.reply }}</small>
                  </div></template
                ></el-table-column
              >
              <el-table-column label="操作" width="110" fixed="right"
                ><template #default="{ row }"
                  ><template v-if="row.status === 'REFUNDING'"
                    ><el-button link type="primary" @click="review(row.id, true)">同意</el-button
                    ><el-button link type="danger" @click="review(row.id, false)">拒绝</el-button></template
                  ><el-button v-if="row.status === 'PAID'" link type="primary" @click="ship(row)"
                    >发货</el-button
                  ></template
                ></el-table-column
              >
            </el-table>
            <el-pagination
              v-if="menu !== 1"
              :current-page="page"
              layout="total, prev, pager, next"
              :total="total"
              @current-change="reload"
            />
          </template>
        </div>
      </article>
    </section>
    <el-dialog v-model="editor" :title="draft.id ? '编辑商品' : '新增商品'" width="540">
      <el-form label-width="88">
        <el-form-item label="商品名称"><el-input v-model="draft.name" maxlength="64" /></el-form-item>
        <el-form-item label="分类"
          ><el-select v-model="draft.categoryId"
            ><el-option v-for="c in cats" :key="c.id" :value="c.id" :label="c.name" /></el-select
        ></el-form-item>
        <el-form-item label="规格"
          ><el-input v-model="draft.spec" placeholder="如 500g / 盒" maxlength="64"
        /></el-form-item>
        <el-form-item label="售价（元）"
          ><el-input-number v-model="price" :precision="2" :min="0.01" :max="1000000"
        /></el-form-item>
        <el-form-item label="库存"
          ><el-input-number v-model="draft.stock" :min="0" :precision="0" :max="10000000"
        /></el-form-item>
        <el-form-item label="图片地址"
          ><el-input v-model="draft.image" placeholder="https://… 或 /images/orange.jpg"
        /></el-form-item>
        <el-form-item label="商品标签"><el-input v-model="draft.tag" maxlength="16" /></el-form-item>
        <el-form-item label="商品描述"
          ><el-input v-model="draft.description" type="textarea" maxlength="500"
        /></el-form-item>
        <el-form-item label="立即上架"><el-switch v-model="draft.active" /></el-form-item>
      </el-form>
      <template #footer
        ><el-button @click="editor = false">取消</el-button
        ><el-button type="primary" :loading="busy" @click="save({ ...draft, price: Math.round(price * 100) })"
          >保存</el-button
        ></template
      >
    </el-dialog>
  </main>
</template>
