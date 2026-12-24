<script setup lang="ts">
defineOptions({ options: { styleIsolation: 'apply-shared' } })
import { ref } from 'vue'
import { go, api, attempt, states, photo, money, toast, type Order, type Page } from '../store'
defineEmits(['browse'])
const tabs = [{ id: '', name: '全部' }, ...Object.keys(states).map((id) => ({ id, name: states[id] }))]
const keyword = ref(''),
  query = ref('')
const status = ref(''),
  page = ref(0),
  rows = ref<Order[]>([]),
  total = ref(0),
  loading = ref(false)
function search() {
  query.value = keyword.value.trim()
  load(status.value)
}
let ticket = 0
async function load(filter: string, more = false) {
  const current = ++ticket
  status.value = filter
  loading.value = true
  const next = more ? page.value + 1 : 1
  await attempt(async () => {
    const data = await api<Page<Order>>(
      'orders?status=' + filter + '&page=' + next + '&q=' + encodeURIComponent(query.value),
    )
    if (ticket !== current) return
    rows.value = more ? rows.value.concat(data.items) : data.items
    page.value = next
    total.value = data.total
  })
  if (ticket === current) loading.value = false
}
function act(o: Order, action: string) {
  const title =
    action === 'pay' ? '模拟支付 ¥' + money(o.total) : action === 'receive' ? '确认收货' : '取消订单'
  uni.showModal({
    title,
    content:
      action === 'pay'
        ? '本次为演示支付，不会产生真实扣款。'
        : action === 'receive'
          ? '已收到商品并确认无误？'
          : '确认取消并释放库存？',
    success: async (result) => {
      if (!result.confirm) return
      await attempt(async () => {
        await api('orders/' + o.id + '/' + action, 'POST')
        toast('操作成功')
      })
      load(status.value)
    },
  })
}
load('')
</script>
<template>
  <view class="narrow">
    <view class="title">我的订单</view>
    <view class="flex box card order-search"
      ><input
        class="grow"
        v-model="keyword"
        placeholder="订单号、收件人或手机号"
        confirm-type="search"
        @confirm="search()"
      /><text class="tap on" @click="search()">查询</text></view
    >
    <view class="tabs flex between"
      ><text class="tap" v-for="t in tabs" :class="{ on: t.id === status }" :key="t.id" @click="load(t.id)">{{
        t.name
      }}</text></view
    >
    <view class="empty" v-if="!loading && !rows.length"
      >暂无订单<view class="btn" @click="$emit('browse')">去逛逛</view></view
    >
    <view class="box card" v-for="o in rows" :key="o.id">
      <view class="between flex"
        ><text class="muted">订单号 {{ o.id }}</text
        ><text class="on">{{ states[o.status] }}</text></view
      >
      <view class="line flex tap" v-for="p in o.items" :key="p.productId" @click="go('order?id=' + o.id)">
        <image class="thumb" mode="aspectFill" :src="photo(p.image)" />
        <view class="grow"
          ><view class="name">{{ p.name }}</view
          ><view class="muted">{{ p.spec }}</view></view
        >
        <view>¥{{ money(p.price) }} × {{ p.qty }}</view>
      </view>
      <view class="muted">{{ o.createdAt }} · {{ o.recipient }} {{ o.phone }} · {{ o.address }}</view>
      <view v-if="o.tracking" class="on">物流信息　{{ o.tracking }}</view>
      <view class="line flex between tap on" @click="go('order?id=' + o.id)"
        ><text>订单详情</text
        ><text>{{
          o.status === 'PAID' ? '申请退款 ›' : o.reason ? '查看退款记录 ›' : '查看详情 ›'
        }}</text></view
      >
      <view class="flex action">
        <text class="grow">合计 ¥{{ money(o.total) }}</text>
        <template v-if="o.status === 'PENDING'">
          <view class="tap" @click="act(o, 'cancel')">取消订单</view>
          <view class="btn" @click="act(o, 'pay')">模拟支付</view>
        </template>
        <view v-if="o.status === 'SHIPPED'" class="btn" @click="act(o, 'receive')">确认收货</view>
      </view>
    </view>
    <view class="foot tap" v-if="rows.length < total" @click="!loading && load(status, true)">加载更多</view>
  </view>
</template>
