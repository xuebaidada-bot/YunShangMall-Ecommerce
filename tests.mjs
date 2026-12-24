import assert from 'node:assert/strict'
import { randomUUID } from 'node:crypto'

// Only the local demo, never a configurable production host.
const base = 'http://127.0.0.1:8088/api/'
async function call(path, token = '', data, expected = 200, method = data ? 'POST' : 'GET') {
  const r = await fetch(base + path, {
    method,
    headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + token },
    body: JSON.stringify(data),
  })
  const text = await r.text()
  assert.equal(r.status, expected, path + ' -> ' + r.status + ' ' + text.slice(0, 130))
  return text ? JSON.parse(text) : null
}
const ok = (what) => console.log('PASS  ' + what)
const login = async (username) => (await call('login', '', { username, password: username + '123' })).token
const admin = await login('admin')
const a = (await call('register', '', { username: 'test_' + Date.now(), password: randomUUID() })).token
const b = await login('buyer')
await call('orders?all=true', a, undefined, 403)
await call('cart', '', undefined, 401)
await call('admin/categories', a, { name: '测试' }, 403)
ok('login, registration and role checks')
const cat = await call('admin/categories', admin, { name: '测试' + randomUUID().slice(0, 6) })
await call('admin/categories', admin, { id: cat.id, name: '验收' + cat.id })
await call('admin/categories/' + cat.id, admin, undefined, 200, 'DELETE')
ok('category maintenance')
const products = (await call('products?size=60')).items
const p = products.find((x) => x.stock > 2 && x.stock <= 99)
const q = products.find((x) => x.id > p.id && x.stock > 2)
assert(p && q, 'Test needs two stocked demo products')
const product = () => call('products/' + p.id)
const last = products.at(-1)
const hidden = await call('admin/products', admin, { ...last, active: false })
try {
  await call('products/' + last.id, '', undefined, 400)
  await call('cart/' + last.id, a, { qty: 1 }, 400, 'PUT')
} finally {
  await call('admin/products', admin, { ...hidden, active: true })
}
assert.equal((await call('products/' + last.id)).active, true)
ok('product publishing, unpublishing and cart validation')
const change = (user, id, action, code = 200) =>
  call('orders/' + id + '/' + action, user, action === 'ship' ? { tracking: '演示物流 YS1000' } : {}, code)
const items = [p, q].map((x) => ({ productId: x.id, qty: 1, price: x.price }))
function order(lines = items, fromCart = false) {
  return {
    requestId: randomUUID(),
    recipient: '自动测试',
    phone: '13800000000',
    address: '示例街道 1 号',
    items: lines,
    fromCart,
  }
}
await call('cart/' + p.id, a, { qty: 1 }, 200, 'PUT')
await call('cart/' + q.id, a, { qty: 1 }, 200, 'PUT')
await call('orders', a, order([items[0], { ...items[1], price: 1 }], true), 400)
assert.equal((await product()).stock, p.stock)
assert.equal((await call('cart', a)).length, 2)
await call('orders', a, order([items[0], items[0]]), 400)
await call('orders', a, order([{ ...items[0], qty: 0 }]), 400)
ok('price verification, invalid quantities, duplicate lines and cart rollback')
const payload = order(items, true)
const [one, two] = await Promise.all([call('orders', a, payload), call('orders', a, payload)])
assert.equal(one.id, two.id)
assert.equal(one.total, p.price + q.price)
assert.equal((await product()).stock, p.stock - 1)
assert.equal((await call('cart', a)).length, 0)
await call('admin/products', admin, p, 400)
ok('duplicate checkout, totals, cart removal and stale inventory write')
await change(b, one.id, 'pay', 400)
await change(a, one.id, 'receive', 400)
await change(a, one.id, 'ship', 403)
await change(admin, one.id, 'ship', 400)
await change(a, one.id, 'cancel')
await change(a, one.id, 'cancel', 400)
assert.equal((await product()).stock, p.stock)
ok('ownership, state transitions and exactly-once cancellation')
const compete = (user) => call('orders', user, order([{ ...items[0], qty: p.stock }]))
const race = await Promise.allSettled([compete(a), compete(b)])
const winner = race.findIndex((r) => r.status === 'fulfilled')
assert(winner >= 0)
assert.equal(race[1 - winner].status, 'rejected')
assert.match(race[1 - winner].reason.message, /400.*库存不足/)
assert.equal((await product()).stock, 0)
await change([a, b][winner], race[winner].value.id, 'cancel')
assert.equal((await product()).stock, p.stock)
ok('concurrent last-stock checkout')
const completed = await call('orders', a, order([items[1]]))
await change(a, completed.id, 'pay')
await change(a, completed.id, 'cancel', 400)
const paid = await call('orders?all=true&status=PAID&q=' + completed.id, admin)
assert.equal(paid.total, 1)
assert.equal(paid.items[0].items[0].price, q.price)
await change(admin, completed.id, 'ship')
await change(a, completed.id, 'receive')
const done = await call('orders?status=DONE&q=' + completed.id, a)
assert.equal(done.items[0].tracking, '演示物流 YS1000')
assert.equal((await call('orders?q=' + completed.id, b)).total, 0)
ok('payment, merchant search, shipping, receipt and order isolation')
await call('admin/summary', a, undefined, 403)
await call('products?low=10', a, undefined, 403)
const low = await call('products?low=10&all=true', admin)
assert(low.items.every((item) => item.active && item.stock <= 10))
const summary = await call('admin/summary', admin)
assert.equal(summary.low, low.total)
assert(summary.sales >= q.price && summary.top.length > 0)
ok('merchant summary and stock alerts')
const mark = (kind, method = 'PUT') => call('saved/' + kind + '/' + p.id, a, undefined, 200, method)
await mark('favorites')
assert.equal((await mark('history')).favorite, true)
await mark('history')
assert.equal((await call('saved/history', a)).length, 1)
await call('saved/history', a, undefined, 200, 'DELETE')
assert.equal((await call('saved/history', a)).length, 0)
assert.equal((await call('saved/favorites', a))[0].id, p.id)
await mark('favorites', 'DELETE')
assert.equal((await call('saved/favorites', a)).length, 0)
ok('favorites, unique visits and clearing history')
const refund = (await call('orders', a, order([items[0]]))).id
const apply = (user, code = 200) => call('orders/' + refund + '/refund', user, { reason: '地址填错' }, code)
await apply(a, 400)
await change(a, refund, 'pay')
await apply(b, 400)
await apply(a)
await change(admin, refund, 'ship', 400)
await change(a, refund, 'approve', 403)
await call('orders/' + refund + '/reject', admin, { reason: '请核实' })
const rejected = (await call('orders?q=' + refund, a)).items[0]
assert.equal(rejected.status, 'PAID')
assert.equal(rejected.reply, '请核实')
await apply(a)
assert.equal((await call('orders?q=' + refund, a)).items[0].reply, '')
await change(admin, refund, 'approve')
await change(admin, refund, 'approve', 400)
assert.equal((await product()).stock, p.stock)
assert.equal((await call('orders?q=' + refund, a)).items[0].status, 'REFUNDED')
ok('refund ownership, shipping lock, rejection, resubmission and single stock restoration')
await call('logout', a, {})
await call('me', a, undefined, 401)
ok('session revocation')
