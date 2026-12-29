# 鲜到 · 校园水果团购站（D2 规范化项目启动演练）

「鲜到」是《电子商务网站建设课程实训》D2 的演练对象：学生每天 22:00 前拼团下单，次日 10:00–14:00 到所选校园自提点取货；团长按批次和规格汇总拣货、逐单分货并推进取货状态。

> 当前阶段：**D2 文档、SQL、本机 MySQL 建表及 DBeaver 截图均已完成；本地 Git 已初始化并提交**。本阶段只交付规则、需求、系统设计和建表脚本，**不编写业务代码**。正式提交前仍需学生本人复核需求与设计、注册 Gitee 并把本地仓库推送到个人 Gitee。

## 技术栈（编码阶段启用）

- 后端：Spring Boot 3.x、Java 17 LTS、Maven Wrapper、Spring Security、MyBatis、MySQL 8
- 前端：Vue 3、Vite、TypeScript、Vue Router、Pinia、Axios、Vant 4（pnpm 管理）
- 数据库：MySQL 8，InnoDB，`utf8mb4`；本机已安装 MySQL Server 8.0 与 DBeaver
- 架构：单仓库、前后端分离、独立构建与部署；规则见 [AGENTS.md](AGENTS.md)

## 目录结构

```text
xiandao-d2/
├── AGENTS.md                 # 人机协作规则：技术栈、接口、安全红线、AI 协作
├── README.md                 # 项目说明与 D2 本地验证方法
├── .gitignore                # 忽略依赖、构建产物、日志、本地密钥
├── .gitattributes            # 统一换行与二进制文件处理
├── docs/
│   ├── 01-需求文档.md         # 经 8 项业务问答与审查修订的需求基线
│   ├── 02-系统设计.md         # 架构、11 张表、接口清单、页面清单
│   ├── 03-人工审查记录.md     # 至少 2 处真实修订前后对照
│   └── 04-本地建表验证记录.md # MySQL 实测结果与截图待办
├── sql/
│   ├── init.sql              # 建库、删表重建、注释、合成测试数据
│   └── verify.sql            # 只读验收：表清单、金额/库存/优惠券勾稽
├── frontend/                 # 前端预留目录（D2 不写业务代码）
├── backend/                  # 后端预留目录（D2 不写业务代码）
└── deploy/                   # 部署预留目录
```

## D2 本地建表：在本机 DBeaver 中复现

`sql/init.sql` 只作用于其创建的 `xiandao_d2` 库，会重建该库的业务表；不会改动其他数据库。脚本含合成手机号、演示口令的 BCrypt 哈希，不含真实个人信息。

1. 打开 DBeaver，使用已经保存登录信息的本机 MySQL 8 连接（`localhost:3306`）。不要把数据库密码、Gitee 密码或令牌发到聊天或写进仓库。
2. 在 SQL 编辑器中打开本项目的 `sql/init.sql`，整段执行。首次和重复执行都应成功。
3. 新建 SQL 编辑器，打开 `sql/verify.sql` 并执行。
4. 展开左侧连接下的 `xiandao_d2 → 表`，应看到 **11 张表**：

   `batch_skus`、`coupons`、`order_items`、`order_status_history`、`orders`、`pickup_points`、`product_skus`、`products`、`sale_batches`、`user_coupons`、`users`。

5. 右侧 `verify.sql` 预期：

   - 11 张表及注释正常显示；
   - `orders` 有 5 行、`order_items` 有 9 行、`product_skus` 有 12 行、`batch_skus` 有 24 行；
   - 5 张订单的“订单小计 = 明细行金额之和”全部为 `OK`；
   - 库存异常查询返回 0 行；
   - `users.password_hash` 前缀 `$2b$`、长度 60。

6. AI 已在你的 DBeaver 中执行并保存三张实际截图：[11 张表](docs/screenshots/dbeaver-01-tables.png)、[初始数据行数](docs/screenshots/dbeaver-02-row-counts.png)、[订单金额](docs/screenshots/dbeaver-03-order-amounts.png)。它们可直接插入任务单“数据库建表成功截图”；完成 Git 初始化后已随项目一起纳入版本管理。

可选命令行方式（在 **cmd.exe** 中，把数据库用户名换成你自己的；不要在命令行明文写密码，`-p` 会交互输入）：

```bat
"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -h 127.0.0.1 -P 3306 -u root -p --default-character-set=utf8mb4 < sql\init.sql
"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -h 127.0.0.1 -P 3306 -u root -p --default-character-set=utf8mb4 --table < sql\verify.sql
```

D2 的 AI 辅助验证已在隔离的 MySQL 8.0.45 实例中完成（两次初始化成功、金额与库存勾稽通过、约束实测生效），证据与限制见 [本地建表验证记录](docs/04-本地建表验证记录.md)。

## 演示账号（仅合成测试数据）

所有演示账号口令均为 `XianDao@2026`；数据库只保存 BCrypt 哈希。仅用于本地 D2 演练，上线前必须更换。

| 角色 | 昵称 | 手机号 | 绑定自提点 |
| --- | --- | --- | --- |
| 学生 | 陈同学 | 13800000001 | 下单时自由选择 |
| 学生 | 李同学 | 13800000002 | 下单时自由选择 |
| 学生 | 王同学 | 13800000003 | 下单时自由选择 |
| 团长 | 兰姐 | 13900000001 | 东区三栋宿舍楼下 |
| 团长 | 韦哥 | 13900000002 | 西区食堂北门 |

## 业务规则速览

- **角色**：学生、团长；无平台管理员后台。学生自助注册，团长由初始化脚本提供。
- **每日批次**：00:00–22:00 可下当日批次；22:00:00 整拒绝新订单，不自动顺延；次日 10:00–14:00 自提；跨日按 `Asia/Shanghai`。
- **商品**：每个水果两种规格——尝鲜装/拼团装；每个“批次 + 规格”独立售价与库存。
- **下单**：必须登录并选一个启用自提点；前端金额不作准，后端用 `BigDecimal` 按数据库售价重算。
- **优惠券**：订单级满减，每单最多 1 张，不叠加；门槛按商品小计；券面额不超过小计，应付不为负。
- **库存**：事务内 `stock_remaining >= 数量` 条件原子扣减，任一规格不足整单回滚，防超卖。
- **取消**：仅截单前且仍为待成团的本人订单；同事务恢复库存；未过期券退回，过期券置为过期；保留优惠快照。
- **状态**：待成团 → 已确认（22:00 系统幂等任务）→ 已采购 → 待取货 → 已完成；截单前唯一分支为已取消。
- **团长端**：只看绑定自提点；拣货单按 SKU（商品+规格）汇总并逐单分货、可打印；所有响应和打印页的学生手机号脱敏。
- **不接真实支付**：提交订单不扣款，取货线下结算；首版不做退款、配送、成本核算、通知、平台管理后台。

完整需求与验收见 [需求文档](docs/01-需求文档.md)，数据表、事务、接口和页面设计见 [系统设计](docs/02-系统设计.md)。

## 文档导航

- [AGENTS.md｜AI 与开发者必须遵守的规则](AGENTS.md)
- [01-需求文档](docs/01-需求文档.md)
- [02-系统设计](docs/02-系统设计.md)
- [03-人工审查记录](docs/03-人工审查记录.md)
- [04-本地建表验证记录](docs/04-本地建表验证记录.md)

## 远程仓库

同一份本地 `main` 提交历史同时推送到两个公开仓库，二者内容保持一致：

- **GitHub（日常代码托管 / 镜像）**：<https://github.com/tanyule/9team>
- **Gitee（本课程 D2 提交入口）**：<https://gitee.com/tanyule/9team>

本地 `origin` 指向 GitHub，`gitee` 指向 Gitee。课程提交以 Gitee 链接为准；如需在两个平台间同步，先拉取再按顺序推送到两个远程。

## 后续编码与部署（不属于 D2）

D2 不运行 `npm install`、Maven 构建或部署命令；`frontend/`、`backend/`、`deploy/` 目前只有说明文件。后续进入编码前需学生确认需求/设计并安装 JDK 17。生产部署方案为 Nginx 提供前端静态资源并反向代理 `/api` 到 Spring Boot，MySQL 仅内网访问；配置通过环境变量注入，仓库不放真实密钥。当前未配置 CI/CD。
