<script setup lang="ts">
import { ref } from 'vue'
import { onLoad, onShow } from '@dcloudio/uni-app'
import { api, attempt, money, home, photo, useShop, type Product } from '../store'
const favorite = ref(false),
  saving = ref(false)
const p = ref<Product>(),
  qty = ref(1),
  shop = useShop(),
  failed = ref(false)
let id = 0
onLoad((opts) => {
  id = Number(opts?.id)
})
onShow(() =>
  attempt(async () => {
    try {
      p.value = await api<Product>('products/' + id)
      qty.value = Math.min(qty.value, p.value.stock || 1)
    } catch (e) {
      p.value = undefined
      failed.value = true
      throw e
    }
    if (shop.session) {
      favorite.value = (await api<{ favorite: boolean }>('saved/history/' + id, 'PUT')).favorite
      await shop.sync()
    }
  }),
)
async function toggle() {
  if (!shop.ensure() || saving.value) return
  saving.value = true
  await attempt(async () => {
    await api('saved/favorites/' + id, favorite.value ? 'DELETE' : 'PUT')
    favorite.value = !favorite.value
  })
  saving.value = false
}
</script>
<template>
  <view class="wrap narrow">
    <view class="box card detail" v-if="p">
      <image class="detail-photo" mode="aspectFill" :src="photo(p.image)" />
      <view class="grow">
        <view class="flex between"
          ><view class="title grow">{{ p.name }}</view
          ><text class="tap on" @click="toggle">{{ favorite ? '★ 已收藏' : '☆ 收藏' }}</text></view
        >
        <view class="muted">{{ p.spec }}</view>
        <view class="price">¥{{ money(p.price) }}</view>
        <view class="line">{{ p.description }}</view>
        <view class="line between flex">
          <text
            >数量　<text class="muted">剩余 {{ p.stock }}</text></text
          >
          <view class="step flex"
            ><text @click="qty > 1 && qty--">−</text>{{ qty
            }}<text @click="qty < Math.min(99, p.stock) && qty++">＋</text></view
          >
        </view>
        <view class="action flex">
          <view class="relative tap" aria-label="购物车" @click="shop.ensure() && home('cart')"
            ><image class="icon" src="/static/cart.svg" /><text v-if="shop.count" class="badge">{{
              shop.count
            }}</text></view
          >
          <button class="btn ghost" :disabled="shop.busy || !p.stock" @click="shop.edit(p, undefined, qty)">
            加入购物车
          </button>
          <button class="btn" :disabled="!p.stock" @click="shop.buy([{ ...p, qty }], false)">
            {{ p.stock ? '立即购买' : '已售罄' }}
          </button>
        </view>
      </view>
    </view>
    <view v-else-if="failed" class="empty tap" @click="home()">商品不可用，返回商城</view>
    <view v-else class="skeleton" />
  </view>
</template>
