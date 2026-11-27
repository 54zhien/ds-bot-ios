# WorkspaceSidebar 移植记录

侧栏画家（`SidebarDrawerContent`）接上 `TeamListViewController` 之后，旧抽屉里那些没有新入口的东西。
每一项都是「知道少了什么」，不是待办清单的占位符；等入口回来时改这里和对应 TODO。

## 缺入口的宿主回调

`TeamListViewController` 仍保留这些属性，`ChatViewController.mountSidebar` 也仍然接上，但新内容里没有触发它们的地方。
代码中的标记是 `// TODO: host hook`。

| 回调 | 旧入口 | 现状 |
|---|---|---|
| `onNeeds` | 列表首行「Needs you · N」 | 新内容没有这一行；待办入口还没定 |
| `onCreateBot` / `onCreateGroup` | 头部「New」玻璃控件 → `NewChatSheetController` | 抽屉里没有新建入口。建 Bot 仍可从聊天页空状态进（`ChatViewController` 的 onAction）；**建群目前没有入口**。选择卡 `NewChatSheetController` 随入口一起删除，git 历史可取回 |
| `onEditBot` / `onEditGroup` | 行左滑「Edit」 | 行是 `UIControl`，没有左滑。编辑仍可从聊天页的详情卡进（`ChatViewController` 的 details → editor） |
| `onSearch` | 头部「Search」→ 玻璃搜索条 + 过滤 | 新内容只有一个放大镜圆钮，没有输入框；按下去不关抽屉（`TeamListDrawerTests.testSearchHoldsTheDrawerOpenWhileNoHostAnswersIt` 钉住这条）。搜索页还没有 |

## 随旧结构一起消失的数据

旧行显示预览文本（`workPhrase`、等待/审批/工作状态、未读点）。新行只有名字与时间，
所以这些推导不再存在；需要时由 `SidebarConversation` 加字段，而不是把推导搬回来。

## 数字的去处

抽屉的尺寸全部在 `SidebarDrawerContent` 文件头列出（行高 52、mark 36、网格 4 列、
悬浮 56 圆钮、`Glass.margin` 16）。旧抽屉头与 tile 的 `TileMetrics`、`Metrics.gearFade`、
`Metrics.gearInset` 随旧结构删除。
