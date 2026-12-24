<script setup lang="ts">
import { ref } from 'vue'
import { onLoad, onShow } from '@dcloudio/uni-app'
import { api, attempt, go, home, photo, money, useShop, type Product } from '../store'
const shop = useShop(),
  rows = ref<Product[]>([]),
  history = ref(false),
  loading = ref(true),
  failed = ref(false)
let path = 'saved/favorites'
onLoad((o) => {
  history.value = !!o?.history
  if (history.value) path = 'saved/history'
  uni.setNavigationBarTitle({ title: history.value ? '浏览足迹' : '我的收藏' })
})
async function load() {
  loading.value = true
  failed.value = true
  await attempt(async () => {
    rows.value = await api<Product[]>(path)
    failed.value = false
  })
  loading.value = false
}
onShow(load)
function remove(id?: number) {
  uni.showModal({
    title: id ? '移除商品' : '清空浏览足迹',
    content: id ? '确认从清单移除这件商品？' : '确认删除所有浏览记录？',
    success: (r) => {
      if (r.confirm)
        attempt(async () => {
          await api(path + (id ? '/' + id : ''), 'DELETE')
          await load()
        })
    },
  })
}
</script>
<template>
  <view class="wrap narrow">
    <view class="box card">
      <view class="flex between"
        ><view class="title">{{ history ? '浏览足迹' : '我的收藏' }} · {{ rows.length }}</view
        ><text v-if="history && rows.length" class="tap on" @click="remove()">清空足迹</text></view
      >
      <view v-if="loading" class="foot">加载中…</view>
      <view v-else-if="failed" class="foot tap" @click="shop.ensure() && load()">加载失败，点击重试</view>
      <view v-else-if="!rows.length" class="empty"
        >还没有{{ history ? '浏览记录' : '收藏商品' }}<view class="btn" @click="home()">去逛逛</view></view
      >
      <template v-else
        ><view v-for="p in rows" :key="p.id" class="line flex">
          <image
            class="thumb tap"
            mode="aspectFill"
            :src="photo(p.image)"
            @click="p.active && go('detail?id=' + p.id)"
          />
          <view class="grow tap" @click="p.active && go('detail?id=' + p.id)"
            ><view class="name">{{ p.name }}</view
            ><view class="muted">{{ p.spec }}</view
            ><view class="price">¥{{ money(p.price) }}</view></view
          >
          <view
            ><view v-if="p.active && p.stock" class="round plus" @click="shop.edit(p)"
              ><image class="icon" src="/static/plus.svg" /></view
            ><text v-else>{{ p.active ? '售罄' : '已下架' }}</text
            ><view class="muted tap" @click="remove(p.id)">移除</view></view
          >
        </view></template
      >
    </view>
  </view>
</template>
