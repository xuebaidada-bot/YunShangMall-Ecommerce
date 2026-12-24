<script setup lang="ts">
import { ref, computed } from 'vue'
import { onShow } from '@dcloudio/uni-app'
import { addresses, go, useShop, api, money, attempt, photo, home, toast } from '../store'
const shop = useShop(),
  busy = ref(false)
const uid = shop.session?.user.id
const book = uid ? addresses(uid) : []
const form = ref({ ...(book[0] || { recipient: '', phone: '', address: '' }) })
onShow(() => {
  if (shop.selectedAddress) {
    form.value = { ...shop.selectedAddress }
    shop.selectedAddress = undefined
  }
})
const total = computed(() => shop.checkout.reduce((n, p) => n + p.qty * p.price, 0))
const requestId = Date.now() + '-' + Math.random().toString(36).slice(2)
async function submit() {
  if (busy.value || !shop.ensure()) return
  busy.value = true
  await attempt(async () => {
    await api('orders', 'POST', {
      ...form.value,
      requestId,
      fromCart: shop.fromCart,
      items: shop.checkout.map((p) => ({ productId: p.id, price: p.price, qty: p.qty })),
    })
    if (uid && !addresses(uid).length) uni.setStorageSync('addresses-' + uid, [form.value])
    shop.checkout = []
    home('orders')
  })
  busy.value = false
}
function fill() {
  form.value = { recipient: '演示买家', phone: '13800000000', address: '上海市示例路 88 号 101 室' }
}
</script>
<template>
  <view class="wrap narrow" v-if="shop.checkout.length">
    <view class="box card">
      <view class="flex between"
        ><view class="name">收货信息</view><text class="tap on" @click="fill">填入示例地址</text></view
      >
      <view class="line flex between tap on" @click="go('addresses?pick=1')">从地址簿选择 ›</view>
      <input placeholder="收件人" v-model="form.recipient" maxlength="24" />
      <input placeholder="手机号码" v-model="form.phone" type="number" maxlength="11" />
      <input placeholder="省市区、街道及门牌号" v-model="form.address" maxlength="160" />
    </view>
    <view class="card box">
      <view class="name">商品明细</view>
      <view class="line flex" v-for="p in shop.checkout" :key="p.id">
        <image class="thumb" mode="aspectFill" :src="photo(p.image)" />
        <view class="grow"
          >{{ p.name }}<view class="muted">{{ p.spec }} × {{ p.qty }}</view></view
        >
        <text>¥{{ money(p.price * p.qty) }}</text>
      </view>
      <view class="muted">免运费 · 提交后可在我的订单中模拟支付</view>
    </view>
    <view class="action flex"
      ><view class="grow"
        >合计 <text class="price">¥{{ money(total) }}</text></view
      ><button class="btn" :disabled="busy" @click="submit">提交订单</button></view
    >
  </view>
  <view v-else class="empty tap" @click="home()">返回商城</view>
</template>
