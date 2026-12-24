<script setup lang="ts">
import { ref } from 'vue'
import { onLoad, onShow } from '@dcloudio/uni-app'
import {
  api,
  attempt,
  go,
  home,
  money,
  photo,
  states,
  toast,
  useShop,
  type Order,
  type Page,
  type Product,
} from '../store'
const shop = useShop(),
  order = ref<Order>(),
  busy = ref(false),
  reason = ref(''),
  loading = ref(true)
const copy = () => uni.setClipboardData({ data: id })
let id = ''
onLoad((o) => {
  id = o?.id || ''
})
async function load() {
  loading.value = true
  await attempt(async () => {
    const result = await api<Page<Order>>('orders?q=' + encodeURIComponent(id))
    order.value = result.items.find((o) => o.id === id)
  })
  loading.value = false
}
onShow(load)
function act(action: string, title: string) {
  if (action === 'refund' && !reason.value.trim()) return toast('请填写退款原因')
  uni.showModal({
    title,
    content:
      action === 'pay'
        ? '模拟支付不会实际扣款'
        : action === 'refund'
          ? '提交后暂停发货，等待商家审核。'
          : '确认执行该操作？',
    success: async (r) => {
      if (!r.confirm || busy.value) return
      busy.value = true
      await attempt(async () => {
        await api('orders/' + id + '/' + action, 'POST', { reason: reason.value.trim() })
        toast('操作成功')
      })
      await load()
      busy.value = false
    },
  })
}
async function again() {
  if (!order.value || busy.value) return
  busy.value = true
  await attempt(async () => {
    const rows = await Promise.all(
      order.value!.items.map(async (item) => {
        const p = await api<Product>('products/' + item.productId)
        if (p.stock < item.qty) throw Error(p.name + '库存不足')
        return { ...p, qty: item.qty }
      }),
    )
    shop.buy(rows, false)
  })
  busy.value = false
}
</script>
<template>
  <view class="wrap narrow" v-if="order">
    <view class="box card profile"
      ><view class="title">{{ states[order.status] }}</view
      ><view>{{ order.createdAt }}</view>
      <view class="flex between tap" @click="copy">{{ order.id }} <text>复制单号</text></view></view
    >
    <view class="box card"
      ><view class="name">{{ order.recipient }}　{{ order.phone }}</view
      ><view class="muted">{{ order.address }}</view
      ><view v-if="order.tracking" class="line on">物流信息　{{ order.tracking }}</view></view
    >
    <view class="box card">
      <view
        v-for="p in order.items"
        :key="p.productId"
        class="line flex tap"
        @click="go('detail?id=' + p.productId)"
        ><image class="thumb" mode="aspectFill" :src="photo(p.image)" /><view class="grow"
          >{{ p.name }}<view class="muted">{{ p.spec }} × {{ p.qty }}</view></view
        >¥{{ money(p.price * p.qty) }}</view
      >
      <view class="line flex between"
        >订单合计<text class="price">¥{{ money(order.total) }}</text></view
      >
      <view v-if="order.reason" class="line"
        >退款原因　{{ order.reason
        }}<view class="muted">{{ order.reply ? '商家回复　' + order.reply : '等待商家审核' }}</view></view
      >
      <template v-if="order.status === 'PAID'"
        ><input v-model="reason" maxlength="120" placeholder="发货前可申请全额退款，请填写原因" /><button
          class="btn ghost action"
          :disabled="busy"
          @click="act('refund', '申请全额退款')"
        >
          申请退款
        </button></template
      >
      <view class="flex action" v-else-if="order.status === 'PENDING'"
        ><button class="btn ghost" :disabled="busy" @click="act('cancel', '取消订单')">取消订单</button
        ><button class="btn" :disabled="busy" @click="act('pay', '模拟支付')">模拟支付</button></view
      >
      <button
        v-else-if="order.status === 'SHIPPED'"
        class="btn action"
        :disabled="busy"
        @click="act('receive', '确认收货')"
      >
        确认收货
      </button>
      <button v-else-if="order.status !== 'REFUNDING'" class="btn action" :disabled="busy" @click="again">
        按当前价格再买一次
      </button>
    </view>
  </view>
  <view v-else class="empty tap" @click="home('orders')">{{
    loading ? '加载中…' : '订单不可用，返回订单列表'
  }}</view>
</template>
