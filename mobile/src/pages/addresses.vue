<script setup lang="ts">
import { ref } from 'vue'
import { onLoad } from '@dcloudio/uni-app'
import { addresses, useShop, toast, go, type Address } from '../store'
const shop = useShop(),
  uid = shop.session?.user.id
const rows = ref(uid ? addresses(uid) : []),
  pick = ref(false),
  draft = ref<Address>(),
  index = ref(-1)
onLoad((o) => {
  pick.value = !!o?.pick
})
function edit(i = -1) {
  index.value = i
  draft.value = i < 0 ? { recipient: '', phone: '', address: '' } : { ...rows.value[i] }
  uni.pageScrollTo({ scrollTop: 0 })
}
function persist(list: Address[]) {
  uni.setStorageSync('addresses-' + uid, list)
  uni.removeStorageSync('address-' + uid)
  rows.value = list
}
function save() {
  if (!draft.value) return
  const { recipient, phone, address } = draft.value
  if (!recipient.trim() || !address.trim() || !/^1[0-9]{10}$/.test(phone))
    return toast('请填写收件人、11 位手机号和地址')
  const list = rows.value.slice()
  list[index.value < 0 ? list.length : index.value] = {
    recipient: recipient.trim(),
    phone,
    address: address.trim(),
  }
  persist(list)
  draft.value = undefined
  toast('已保存')
}
function makeDefault(i: number) {
  persist([rows.value[i], ...rows.value.filter((_, n) => n !== i)])
}
function remove(i: number) {
  uni.showModal({
    title: '删除地址',
    content: '确认删除该地址？',
    success: (r) => {
      if (r.confirm) persist(rows.value.filter((_, n) => i !== n))
    },
  })
}
function choose(a: Address) {
  shop.selectedAddress = { ...a }
  uni.navigateBack()
}
</script>
<template>
  <view v-if="uid && uid === shop.session?.user.id" class="wrap narrow">
    <view class="box card" v-if="draft">
      <view class="name">{{ index < 0 ? '新增' : '编辑' }}地址</view>
      <input v-model="draft.recipient" maxlength="24" placeholder="收件人" />
      <input v-model="draft.phone" type="number" maxlength="11" placeholder="手机号码" />
      <input v-model="draft.address" maxlength="160" placeholder="省市区、街道及门牌号" />
      <view class="action flex"
        ><button class="btn ghost" @click="draft = undefined">取消</button
        ><button class="btn" @click="save">保存地址</button></view
      >
    </view>
    <template v-else>
      <view class="box card"
        ><view class="flex between"
          ><view class="title">{{ pick ? '选择' : '管理' }}收货地址</view
          ><text class="tap on" @click="edit()">＋ 新增地址</text></view
        >
        <view class="muted">地址簿仅保存在本机，结算时自动填入默认地址。</view></view
      >
      <view v-if="!rows.length" class="empty tap" @click="edit()">暂无地址，点击新增</view>
      <view v-for="(a, i) in rows" :key="i" class="box card">
        <view class="name">{{ a.recipient }}　{{ a.phone }}</view
        ><view class="muted">{{ a.address }}</view>
        <view class="line flex"
          ><text v-if="!i" class="on grow">默认地址</text
          ><text v-else class="tap grow" @click="makeDefault(i)">设为默认</text>
          <text class="tap" @click="edit(i)">编辑</text><text class="tap" @click="remove(i)">删除</text
          ><button v-if="pick" class="btn" @click="choose(a)">选用</button></view
        >
      </view>
    </template>
  </view>
  <view v-else class="empty tap" @click="go('login')">请登录</view>
</template>
