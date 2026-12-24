<script setup lang="ts">
import { ref, computed } from 'vue'
import { onLoad, onShow, onReachBottom, onPullDownRefresh } from '@dcloudio/uni-app'
import { api, attempt, go, money, photo, useShop, type Product, type Page } from '../store'
import Basket from '../components/Basket.vue'
import Orders from '../components/Orders.vue'

const shop = useShop()
const nav = [
  { id: 'home', title: '首页' },
  { id: 'cart', title: '购物车' },
  { id: 'orders', title: '我的订单' },
]
const tab = ref('home'),
  top = ref(0),
  refresh = ref(0)
const categoryIcons = new Map([
  ['时令鲜果', 'cat1'],
  ['面包烘焙', 'cat2'],
  ['乳品冲饮', 'cat3'],
  ['休闲零食', 'cat4'],
  ['方便速食', 'cat5'],
  ['新鲜蔬菜', 'vegetable'],
  ['肉禽蛋品', 'meat'],
  ['海鲜水产', 'fish'],
  ['米面粮油', 'rice'],
  ['果汁茶饮', 'juice'],
  ['冰品甜点', 'dessert'],
])
const categories = ref<{ id: number; name: string; icon: string }[]>([])
const products = ref<Product[]>([]),
  total = ref(0),
  page = ref(0)
const sort = ref(''),
  category = ref(0),
  draft = ref(''),
  q = ref(''),
  loading = ref(true)
const slide = ref(0)
const banners = [
  { id: 4, title: '赣南脐橙尝鲜季', sub: '枝头自然熟，酸甜刚刚好', tag: '当季限定', bg: '#e0ece6' },
  { id: 2, title: '高山蓝莓正当时', sub: '细嫩爆汁，尝一口云南的清甜', tag: '产地直采', bg: '#e7ebf9' },
  { id: 7, title: '全麦香气唤醒清晨', sub: '谷物慢烘焙，越嚼越香', tag: '每日烘焙', bg: '#f7ebd6' },
]
const promos = computed(() =>
  banners.flatMap((b) => {
    const p = products.value.find((p) => p.id === b.id)
    return p && p.stock && !category.value && !q.value && !sort.value ? [{ ...b, image: p.image }] : []
  }),
)
let ticket = 0
async function load(reset = true) {
  if (!reset && (loading.value || products.value.length >= total.value)) return
  const id = ++ticket
  loading.value = true
  const next = reset ? 1 : page.value + 1
  if (reset) {
    products.value = []
    page.value = 0
    total.value = 0
    slide.value = 0
  }
  await attempt(async () => {
    const res = await api<Page<Product>>(
      'products?page=' +
        next +
        '&size=10&category=' +
        category.value +
        '&sort=' +
        sort.value +
        '&q=' +
        encodeURIComponent(q.value),
    )
    if (ticket !== id) return
    products.value = reset ? res.items : products.value.concat(res.items)
    page.value = next
    total.value = res.total
  })
  if (ticket === id) loading.value = false
}
async function reload() {
  refresh.value++
  await Promise.all([
    attempt(() => shop.sync()),
    attempt(async () => {
      const items = await api<{ id: number; name: string }[]>('categories')
      categories.value = [{ id: 0, name: '全部好物' }, ...items].map((c) => ({
        ...c,
        icon: '/static/' + (categoryIcons.get(c.name) || 'cat0') + '.svg',
      }))
    }),
    tab.value === 'home' ? load() : null,
  ])
  uni.stopPullDownRefresh()
}
function switchTab(t: string) {
  if (t !== 'home' && !shop.ensure()) return
  tab.value = t
  uni.pageScrollTo({ scrollTop: 0, duration: 0 })
  if (t === 'home') {
    category.value = 0
    sort.value = ''
    draft.value = ''
    q.value = ''
    load()
  } else if (t === 'cart') attempt(() => shop.sync())
  else refresh.value++
}
function search(clear = false) {
  if (clear) draft.value = ''
  tab.value = 'home'
  q.value = draft.value.trim()
  category.value = 0
  sort.value = ''
  uni.pageScrollTo({ scrollTop: 0, duration: 0 })
  load()
}
function orderBy(value: string) {
  sort.value = value
  load()
}
function choose(id: number) {
  category.value = id
  draft.value = ''
  q.value = ''
  load()
}
function account() {
  go(shop.session ? 'center' : 'login')
}
onLoad((opts) => {
  // #ifdef MP-WEIXIN
  top.value = uni.getMenuButtonBoundingClientRect().bottom + 6
  // #endif
  if (nav.some((n) => n.id === opts?.tab)) tab.value = opts!.tab
})
onShow(() => {
  if (tab.value === 'home' && products.value.length) {
    attempt(() => shop.sync())
  } else reload()
})
onPullDownRefresh(() => reload())
onReachBottom(() => {
  if (tab.value === 'home') load(false)
})
</script>
<template>
  <view class="bar" :style="{ paddingTop: top + 'px' }">
    <view class="wrap header flex">
      <view class="brand flex tap" @click="switchTab('home')"><image src="/static/logo.svg" />云商优选</view>
      <view class="search flex">
        <image class="icon tap" src="/static/search.svg" @click="search()" />
        <input v-model="draft" placeholder="搜索新鲜好物" confirm-type="search" @confirm="search()" />
        <text v-if="draft || q" class="tap" @click="search(true)">×</text>
        <view class="search-go tap" @click="search()">搜索</view>
      </view>
      <view class="nav flex">
        <view
          v-for="n in nav"
          :key="n.id"
          class="navitem flex tap"
          :class="{ on: tab === n.id }"
          @click="switchTab(n.id)"
        >
          <view class="relative"
            ><image class="icon" :src="'/static/' + n.id + (tab === n.id ? '-on' : '') + '.svg'" /><text
              v-if="shop.count && n.id === 'cart'"
              class="badge"
              >{{ shop.count }}</text
            ></view
          >{{ n.title }}
        </view>
      </view>
      <view class="account flex tap" @click="account"
        ><image class="icon" src="/static/user.svg" /><text>{{
          shop.session ? '个人中心' : '登录'
        }}</text></view
      >
    </view>
  </view>
  <view class="wrap main">
    <template v-if="tab === 'home'">
      <view v-if="promos.length" class="hero relative">
        <swiper class="slides" circular :current="slide" @change="slide = $event.detail.current">
          <swiper-item v-for="b in promos" :key="b.id">
            <view class="banner tap" :style="{ background: b.bg }" @click="go('detail?id=' + b.id)">
              <image class="hero-img" :src="photo(b.image)" mode="widthFix" />
              <view
                class="wash"
                :style="{ background: 'linear-gradient(90deg,' + b.bg + ' 44%, transparent 66%)' }"
              />
              <view class="copy">
                <view class="eyebrow flex"><view class="sprout" />{{ b.tag }}</view>
                <view class="headline">{{ b.title }}</view>
                <view class="subtitle">{{ b.sub }}</view>
                <view class="cta flex">立即选购 <image class="icon" src="/static/arrow.svg" /></view>
              </view>
            </view>
          </swiper-item>
        </swiper>
        <view class="dots flex"
          ><view
            v-for="(b, i) in promos"
            :key="b.id"
            :class="{ current: i === slide }"
            class="tap"
            @click="slide = i"
        /></view>
        <view v-if="promos.length > 1" class="arrows flex">
          <view
            v-for="d in [-1, 1]"
            :key="d"
            class="round tap"
            @click="slide = (slide + d + promos.length) % promos.length"
            ><image class="icon" :class="{ reverse: d === 1 }" src="/static/back.svg"
          /></view>
        </view>
      </view>
      <view class="categories">
        <view
          v-for="c in categories"
          :key="c.id"
          class="cat flex tap"
          :class="{ selected: category === c.id }"
          @click="choose(c.id)"
        >
          <image :src="c.icon" /><text>{{ c.name }}</text>
        </view>
      </view>
      <view class="between flex section">
        <view class="title flex"
          ><view class="sprout" />{{
            q ? '搜索结果' : category ? categories.find((c) => c.id === category)?.name : '今日精选'
          }}</view
        >
        <view class="sort flex">
          <text class="tap" :class="{ on: !sort }" @click="orderBy('')">综合推荐</text>
          <text class="tap" :class="{ on: sort }" @click="orderBy(sort === 'asc' ? 'desc' : 'asc')"
            >价格 {{ sort === 'asc' ? '↑' : sort === 'desc' ? '↓' : '↕' }}</text
          >
        </view>
      </view>
      <view class="grid">
        <view v-for="p in products" :key="p.id" class="card item tap" @click="go('detail?id=' + p.id)">
          <view class="cover relative">
            <image mode="aspectFill" lazy-load :src="photo(p.image)" />
            <text v-if="p.tag" class="tag">{{ p.tag }}</text>
          </view>
          <view class="info">
            <view class="name">{{ p.name }}</view>
            <view class="muted">{{ p.spec }}</view>
            <view class="flex between cost">
              <view class="price"><text>¥</text>{{ money(p.price) }}</view>
              <view v-if="p.stock" class="plus round" aria-label="加入购物车" @click.stop="shop.edit(p)"
                ><image class="icon" src="/static/plus.svg"
              /></view>
              <text v-else class="muted">售罄</text>
            </view>
          </view>
        </view>
        <template v-if="loading"><view class="card skeleton" v-for="i in 5" :key="'s' + i" /></template>
      </view>
      <view v-if="!loading" class="foot">
        <text v-if="!products.length" class="tap" @click="switchTab('home')">{{
          page ? '没有找到商品，查看全部' : '加载失败，点击重试'
        }}</text>
        <text v-else-if="products.length < total" class="tap" @click="load(false)">加载更多 ↓</text>
        <text v-else>已经到底了</text>
      </view>
    </template>
    <view v-else-if="!shop.session" class="empty tap" @click="go('login')">请点击登录</view>
    <Basket v-else-if="tab === 'cart'" @browse="switchTab('home')" />
    <Orders v-else :key="refresh" @browse="switchTab('home')" />
  </view>
</template>
