# 云商优选

用同一个 Spring Boot 服务提供 H5、商家后台、商品图片和交易接口。微信小程序共用 H5 的 UniApp 源码和后端。首次启动会建立 11 个分类、60 款示例商品和两个演示账号。

## 项目预览

[▶ 查看演示视频（MP4，约 18 秒）](docs/preview/mall.mp4) · [下载视频](https://raw.githubusercontent.com/xuebaidada-bot/YunShangMall-Ecommerce/main/docs/preview/mall.mp4) · [手机端首页](docs/preview/mobile.png)

演示使用项目内的商品图片和模拟接口数据，按页面顺序展示买家选购和商家管理。点击下方图片可查看原图。

[![云商优选商城首页，含活动轮播、分类与今日精选](docs/preview/home.png)](docs/preview/home.png)

| 商品列表 | 商品详情 |
| --- | --- |
| [![商品列表](docs/preview/catalog.png)](docs/preview/catalog.png) | [![商品详情与购买选项](docs/preview/detail.png)](docs/preview/detail.png) |
| **商家经营概览** | **商品管理** |
| [![经营指标和热销排行](docs/preview/dashboard.png)](docs/preview/dashboard.png) | [![商家商品管理](docs/preview/products.png)](docs/preview/products.png) |

旧版商城运行 ` .\start.ps1 -Offline -Rebuild ` 后会自动补充新鲜蔬菜、肉禽蛋品、海鲜水产、米面粮油、果汁茶饮和冰品甜点，并扩充原有分类。升级只执行一次，复用同名分类，跳过已有的同名商品，保留原商品的价格、库存与上下架状态。

## 本机使用

在项目根目录打开 PowerShell 7。当前电脑已安装必要工具并完成构建，可直接启动。

```powershell
.\start.ps1 -Offline
```

| 入口 | 用户名 | 密码 |
| --- | --- | --- |
| [买家商城](http://127.0.0.1:8088/) | buyer | buyer123 |
| [商家工作台](http://127.0.0.1:8088/admin/) | admin | admin123 |

1. 打开商城，点右上角头像，使用演示买家登录。也可以注册独立账号。
2. 搜索或按分类挑选商品，加入购物车，勾选商品，调整数量，点击「去结算」。
3. 点「填入示例地址」再提交订单。在「我的订单」中模拟支付，或取消待付款订单。
4. 另开商家工作台，在「订单管理」中按订单号查询，点「发货」并输入示例物流公司及单号。
5. 买家重新进入「我的订单」或刷新，检查物流信息并确认收货。可在商家端刷新后复核。

请使用虚构收件信息。地址会保存在该浏览器或小程序的本地缓存和 MySQL 订单中，演示买家账号由所有体验者共用。

## 新增页面

- 登录后点击右上角头像进入个人中心。商品详情可收藏，登录后浏览的商品自动进入足迹。收藏与足迹按账号保存到数据库，可单独移除或清空足迹。演示买家共享这些记录。
- 地址簿支持新增、编辑、删除和设置默认地址，按账号保存在当前设备，兼容旧版缓存。结算可选用其他地址。地址簿为空时首次成功下单会保存收件信息。
- 我的订单支持搜索订单号、收件人或手机号。进入详情可复制单号、查看物流、模拟支付、确认收货，已完成、已取消和已退款订单可按当前售价重新结算。
- 商家登录后进入经营概览，可查看累计业绩、热销排行和待办。库存预警默认筛选库存不超过 10 的在售商品，可调整阈值、按分类搜索并编辑库存。
- 待发货订单可在详情申请全额模拟退款。商家在退款审核页同意后库存自动回补，拒绝需填写原因，订单回到待发货。再次申请会覆盖上次审核信息。

## 常用命令

| PowerShell 命令 | 用途 |
| --- | --- |
| ` .\start.ps1 ` | 缺少产物时安装依赖并构建，启动本地服务 |
| ` .\start.ps1 -Rebuild ` | 修改代码后重新构建 H5、小程序、商家端和后端，重启 Java 服务 |
| ` .\stop.ps1 ` | 关闭项目的 Java、MySQL、Redis，保留数据 |
| ` .\stop.ps1 -ApiOnly ` | 仅关闭 Java 服务 |
| ` .\test.ps1 ` | 对正在运行的本地服务执行交易集成测试 |
| `npm run --prefix mobile typecheck` | 检查移动端 TypeScript |
| `npm run --prefix mobile dev:h5` | 启动 H5 热更新开发服务器，默认端口 5173 |
| `npm run --prefix admin dev` | 启动后台热更新开发服务器，默认路径 /admin/，端口 5174 |
| `npm run --prefix mobile dev:mp-weixin` | 微信开发模式，输出 mobile/dist/dev/mp-weixin |

开发服务器把接口和图片代理到本机 8088。启动脚本默认复用已有构建，改过源码请加 `-Rebuild`。依赖齐全时可叠加 `-Offline`。新环境首次运行需要联网安装依赖。

## 微信小程序

用微信开发者工具导入 [mobile/dist/build/mp-weixin](mobile/dist/build/mp-weixin)。当前为游客配置，供本机模拟器联调。若工具要求 AppID，请在 [manifest.json](mobile/src/manifest.json) 中填入自己的测试号或小程序 AppID，重新运行 `npm run --prefix mobile build:mp-weixin`。

- 本机模拟器默认为 http://127.0.0.1:8088，开发设置中关闭了域名校验。H5 使用相对路径。
- 真机上的 127.0.0.1 指向手机自身。真机联调需准备可从设备访问的 HTTPS 测试环境，配置请求及图片合法域名。在 `mobile/.env.local` 写入 `VITE_API_BASE=https://你的测试域名`，地址末尾不加斜线或 /api，再重新构建。
- 代码中使用条件编译设置小程序请求基址和胶囊按钮安全区。账号密码登录和 Redis 会话由商城提供，未接入微信身份授权。已完成小程序编译，尚未在微信开发者工具或真机验收。

## 环境与目录

本机验证环境为 Windows、PowerShell 7、Node.js 24、npm 11、JDK 21、Maven 3.9、MySQL 8.4、Redis 5。后端按 Java 17 编译。需要在 PATH 中能找到 java、mvn、node、npm、redis-server 和 redis-cli。MySQL 工具默认目录为 `C:\Program Files\MySQL\MySQL Server 8.4\bin`，可通过环境变量 `MYSQL_BIN` 改写。

- [mobile/src](mobile/src) 存放 UniApp、Vue 3、TypeScript 和 Pinia 买家端。
- [admin/src](admin/src) 存放 Vue 3、TypeScript 和 Element Plus 管理端。
- [server/src/main/java/cn/yunshang](server/src/main/java/cn/yunshang) 包含 Spring Boot、MyBatis-Plus 和 Spring JDBC 代码。表定义和初始商品见 [schema.sql](server/src/main/resources/schema.sql)。
- [services.ps1](services.ps1) 在 127.0.0.1 上启动专用 MySQL（23176）和 Redis（16389）。数据、随机密码、进程号、日志在 `.local/`，已加入忽略列表。请勿发布该目录或删除其中的密钥。若端口冲突，先检查占用者。
- 服务从 `server` 工作目录运行，加载相邻的前端构建目录。商品示例图片在 jar 中，[照片来源](PHOTOS.md) 附于项目。启动问题可检查 `.local/api.log`、`.local/api.err`、`.local/db.err` 和 `.local/redis.log`。

## 交易约定

货币单位为分。登录成功后用 `Authorization: Bearer <token>` 访问个人接口。Redis 会话有效期为 7 天，注销即时失效。购物车按账号持久化，在进入页面和操作后同步。

| 接口 | 用途 |
| --- | --- |
| POST /api/register、/api/login、/api/logout，GET /api/me | 账户和会话 |
| GET /api/categories、/api/products、/api/products/{id} | 分类、分页搜索、详情 |
| GET /api/cart，PUT /api/cart/{id} | 查询购物车，设置数量，0 表示移除 |
| POST /api/orders，GET /api/orders | 提交订单、按状态分页查询 |
| POST /api/orders/{id}/pay、cancel、receive | 买家模拟支付、取消、收货 |
| POST /api/orders/{id}/ship | 商家发货，请求体携带 tracking |
| GET /api/saved/{kind}，PUT、DELETE /api/saved/{kind}/{id} | favorites 收藏或 history 足迹 |
| DELETE /api/saved/history | 清空当前账号的足迹 |
| POST /api/orders/{id}/refund、approve、reject | 买家申请退款、商家同意或拒绝，申请及拒绝传 reason |
| GET /api/admin/summary、/api/products?all=true&low=10 | 商家经营概览与在售低库存商品 |
| POST /api/admin/products、/api/admin/categories | 商家新建或编辑商品、分类 |
| DELETE /api/admin/categories/{id} | 删除无商品引用的分类 |

商家查询商品和订单时附带 `all=true`，服务端校验商家身份。下单会在同一事务内锁定买家和商品行，复核价格、上下架和库存，保存商品快照，扣减库存，移除选中的购物车行。重复请求按账号和 requestId 返回原订单。商品版本号可防止商家以过时库存覆盖交易结果。

待付款 → 待发货 → 待收货 → 已完成。待付款也可取消并回补库存。暂未提供超时自动关单、发货后退换货或真实物流查询。支付为本地模拟，发货手工录入物流信息。默认演示凭据和支付接口仅适合本机开发，请勿直接对公网开放。

## 测试

[tests.mjs](tests.mjs) 使用 Node 原生 fetch 调用本地服务。覆盖注册和权限、分类、商品上下架、价格变动与事务回滚、重复下单、取消回补、并发抢库存、支付发货收货、退款审核与回补、经营统计、库存预警、收藏与足迹及会话失效。运行期间请避免同时修改示例商品。测试会暂时上下架一款商品，并保留测试账户、订单和已完成订单产生的库存变化。
