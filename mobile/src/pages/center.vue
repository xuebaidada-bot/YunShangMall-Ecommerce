<script setup lang="ts">
import { useShop, api, attempt, go, home } from '../store'
const shop = useShop()
const links = [
  { title: '我的收藏', page: 'saved', hint: '查看收藏商品，快速加购', icon: '★' },
  { title: '浏览足迹', page: 'saved?history=1', hint: '最近看过的商品', icon: '◷' },
  { title: '收货地址', page: 'addresses', hint: '管理地址和默认收件人', icon: '⌂' },
]
function logout() {
  uni.showModal({
    title: '退出登录',
    content: '确认退出当前账号？',
    success: async (r) => {
      if (!r.confirm) return
      await attempt(async () => {
        await api('logout', 'POST')
      })
      shop.clear()
      home()
    },
  })
}
</script>
<template>
  <view class="wrap narrow" v-if="shop.session">
    <view class="box card profile flex"
      ><image src="/static/user-on.svg" /><view class="grow"
        ><view class="title">{{ shop.session.user.username }}</view
        >云商优选 · 个人中心</view
      ></view
    >
    <view class="box card">
      <view class="flex between tap" @click="home('orders')"
        ><view class="name">我的订单</view><text class="on">全部订单 ›</text></view
      >
      <view class="line flex between tap" @click="home('cart')"
        >购物车<text class="on">{{ shop.count }} 件商品 ›</text></view
      >
    </view>
    <view class="box card">
      <view v-for="link in links" :key="link.page" class="line flex tap" @click="go(link.page)">
        <view class="round symbol">{{ link.icon }}</view
        ><view class="grow"
          ><view class="name">{{ link.title }}</view
          ><view class="muted">{{ link.hint }}</view></view
        ><text class="on">›</text></view
      >
    </view>
    <button class="btn ghost" @click="logout">退出登录</button>
  </view>
  <view v-else class="empty tap" @click="go('login')">点击登录</view>
</template>
