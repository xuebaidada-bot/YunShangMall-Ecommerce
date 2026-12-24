<script setup lang="ts">
defineOptions({ options: { styleIsolation: 'apply-shared' } })
import { computed, ref } from 'vue'
import { go, money, photo, useShop, type Row } from '../store'
defineEmits(['browse'])
const shop = useShop()
const excluded = ref<number[]>([])
const available = (p: Row) => p.active && p.qty <= p.stock
const selected = computed(() => shop.cart.filter((p) => available(p) && !excluded.value.includes(p.id)))
const total = computed(() => selected.value.reduce((sum, p) => sum + p.price * p.qty, 0))
const all = computed(
  () => selected.value.length > 0 && selected.value.length === shop.cart.filter(available).length,
)
function toggle(id: number) {
  const index = excluded.value.indexOf(id)
  if (index >= 0) excluded.value.splice(index, 1)
  else excluded.value.push(id)
}
</script>
<template>
  <view class="narrow">
    <view class="title">购物车（{{ shop.count }}）</view>
    <view class="empty" v-if="!shop.cart.length"
      >购物车还是空的<view class="btn" @click="$emit('browse')">去选购</view></view
    >
    <template v-else>
      <view class="card box">
        <view class="line flex" v-for="p in shop.cart" :key="p.id">
          <view
            class="tick tap"
            :class="{ checked: available(p) && !excluded.includes(p.id) }"
            @click="toggle(p.id)"
          />
          <image class="thumb tap" :src="photo(p.image)" mode="aspectFill" @click="go('detail?id=' + p.id)" />
          <view class="grow">
            <view class="flex between"
              ><text class="name">{{ p.name }}</text
              ><image class="icon tap" src="/static/trash.svg" @click="shop.edit(p, 0)"
            /></view>
            <view class="muted">{{
              !p.active ? '已下架' : p.stock < p.qty ? '库存不足，剩余 ' + p.stock : p.spec
            }}</view>
            <view class="flex between">
              <text class="price">¥{{ money(p.price) }}</text>
              <view class="step flex"
                ><text @click="p.qty > 1 && shop.edit(p, Math.min(p.qty - 1, p.stock))">−</text>{{ p.qty
                }}<text @click="shop.edit(p, p.qty + 1)">＋</text></view
              >
            </view>
          </view>
        </view>
      </view>
      <view class="action flex">
        <view class="tap flex grow" @click="excluded = all ? shop.cart.map((p) => p.id) : []"
          ><view class="tick" :class="{ checked: all }" />全选</view
        >
        <view
          >合计 <text class="price">¥{{ money(total) }}</text></view
        >
        <button class="btn" :disabled="shop.busy || !selected.length" @click="shop.buy(selected, true)">
          去结算 ({{ selected.length }})
        </button>
      </view>
    </template>
  </view>
</template>
