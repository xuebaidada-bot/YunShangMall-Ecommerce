import { defineStore } from 'pinia'
import { computed, ref } from 'vue'

let base = ''
// #ifdef MP-WEIXIN
base = import.meta.env.VITE_API_BASE || 'http://127.0.0.1:8088'
// #endif
export const photo = (url: string) => (url?.startsWith('/') ? base + url : url)
export const money = (price: number) => (price / 100).toFixed(2)
export const toast = (title: string) => uni.showToast({ title, icon: 'none' })
export const go = (page: string) => uni.navigateTo({ url: '/pages/' + page })
export const home = (tab = 'home') => uni.reLaunch({ url: '/pages/index?tab=' + tab })
export interface Product {
  id: number
  image: string
  price: number
  name: string
  description: string
  stock: number
  tag: string
  spec: string
  active: boolean
}
export type Row = Product & { qty: number }
export interface Order {
  id: string
  status: string
  total: number
  items: (Row & { productId: number })[]
  reason?: string
  reply?: string
  createdAt: string
  address: string
  phone: string
  recipient: string
  tracking: string
}
export type Page<T> = { items: T[]; total: number }
export const states: Record<string, string> = {
  PENDING: '待付款',
  PAID: '待发货',
  SHIPPED: '待收货',
  DONE: '已完成',
  REFUNDING: '退款中',
  REFUNDED: '已退款',
  CANCELLED: '已取消',
}
interface Session {
  token: string
  user: { id: number; username: string }
}
export function api<T = unknown>(
  path: string,
  method: 'GET' | 'POST' | 'PUT' | 'DELETE' = 'GET',
  data?: object,
): Promise<T> {
  const token = uni.getStorageSync('session')?.token
  return new Promise((resolve, reject) =>
    uni.request({
      url: base + '/api/' + path,
      method,
      data,
      timeout: 12000,
      header: token ? { Authorization: 'Bearer ' + token } : {},
      success(r) {
        if (r.statusCode >= 200 && r.statusCode < 300) return resolve(r.data as T)
        if (r.statusCode === 401 && token && uni.getStorageSync('session')?.token === token) useShop().clear()
        reject(new Error((r.data as any)?.message || '请求未成功，请稍后再试'))
      },
      fail() {
        reject(new Error('网络连接失败，请重试'))
      },
    }),
  )
}
export async function attempt(work: () => Promise<void>) {
  try {
    await work()
  } catch (e) {
    toast((e as Error).message)
  }
}
export interface Address {
  recipient: string
  phone: string
  address: string
}
export function addresses(uid: number): Address[] {
  const saved = uni.getStorageSync('addresses-' + uid)
  const old = uni.getStorageSync('address-' + uid)
  return saved || (old ? [old] : [])
}
export const useShop = defineStore('shop', () => {
  const session = ref<Session | null>(uni.getStorageSync('session') || null)
  const cart = ref<Row[]>([]),
    checkout = ref<Row[]>([]),
    fromCart = ref(false),
    busy = ref(false)
  const selectedAddress = ref<Address>()
  const count = computed(() => cart.value.reduce((sum, p) => sum + p.qty, 0))
  let revision = 0
  function clear() {
    selectedAddress.value = undefined
    revision++
    session.value = null
    uni.removeStorageSync('session')
    cart.value = []
    checkout.value = []
  }
  function ensure() {
    if (!session.value) {
      go('login')
      return false
    }
    return true
  }
  async function sync() {
    if (!session.value) return
    const ticket = ++revision
    const rows = await api<Row[]>('cart')
    if (ticket === revision) cart.value = rows
  }
  async function login(form: object, register: boolean) {
    session.value = await api<Session>(register ? 'register' : 'login', 'POST', form)
    uni.setStorageSync('session', session.value)
    await sync()
  }
  async function edit(p: Product, qty?: number, increment = 1) {
    if (!ensure() || busy.value) return
    busy.value = true
    const amount = qty ?? (cart.value.find((x) => x.id === p.id)?.qty || 0) + increment
    const token = session.value?.token
    await attempt(async () => {
      const updated = await api<Row[]>('cart/' + p.id, 'PUT', { qty: amount })
      if (session.value?.token !== token) return
      revision++
      cart.value = updated
      if (qty === undefined) toast('已加入购物车')
    })
    busy.value = false
  }
  function buy(items: Row[], cartMode: boolean) {
    if (!ensure() || !items.length) return
    selectedAddress.value = undefined
    fromCart.value = cartMode
    checkout.value = items.map((p) => ({ ...p }))
    go('checkout')
  }
  return {
    selectedAddress,
    session,
    cart,
    count,
    checkout,
    fromCart,
    busy,
    edit,
    buy,
    sync,
    clear,
    ensure,
    login,
  }
})
