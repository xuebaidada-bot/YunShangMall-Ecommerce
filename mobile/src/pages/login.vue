<script setup lang="ts">
import { ref } from 'vue'
import { useShop, attempt, home } from '../store'
const shop = useShop(),
  username = ref(''),
  password = ref(''),
  register = ref(false),
  busy = ref(false)
async function submit(demo = false) {
  if (busy.value) return
  busy.value = true
  await attempt(async () => {
    await shop.login(
      demo
        ? { username: 'buyer', password: 'buyer123' }
        : { username: username.value.trim(), password: password.value },
      !demo && register.value,
    )
    if (getCurrentPages().length > 1) uni.navigateBack()
    else home()
  })
  busy.value = false
}
</script>
<template>
  <view class="wrap">
    <view class="box card login">
      <view class="brand flex"><image src="/static/logo.svg" />云商优选</view>
      <view class="title">{{ register ? '创建账号' : '欢迎回来' }}</view>
      <input v-model="username" placeholder="用户名（3–24 位）" maxlength="24" />
      <input v-model="password" password placeholder="密码（至少 8 位）" @confirm="submit()" />
      <button class="btn" :disabled="busy" @click="submit()">{{ register ? '注册并登录' : '登录' }}</button>
      <button class="btn ghost" :disabled="busy" @click="submit(true)">使用演示买家登录</button>
      <view class="tap on" @click="register = !register">{{
        register ? '已有账号？返回登录' : '还没有账号？立即注册'
      }}</view>
    </view>
  </view>
</template>
