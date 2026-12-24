---
AIGC:
  Label: "1"
  ContentProducer: 001191340100MA8QP9WJ5400000
  ProduceID: 0ea2ac06-3932-4283-82aa-397f35282b98:583750af-0a75-4ba1-8f18-c5c0843eb673
  ReservedCode1: ""
  ContentPropagator: 001191340100MA8QP9WJ5400000
  PropagateID: 0ea2ac06-3932-4283-82aa-397f35282b98:583750af-0a75-4ba1-8f18-c5c0843eb673
  ReservedCode2: ""
---
# PIXODO 背后的心理学

> 先研究，再做。这份笔记回答三件事：人为什么会拖延、为什么会进行不下去、为什么讨厌学习；以及每条结论最后变成了 PIXODO 里的哪个功能。

## TL;DR

拖延不是懒，也不是单纯的时间管理问题。它更多是**情绪回避**（用「晚点做」来躲开此刻的难受），加上**动机的期望、价值、时间折现**问题。

所以待办不该是「更狠的鞭子」，而是：

1. **降低启动成本**——小到不好意思拒绝的第一步
2. **把价值说清楚**——一句 why
3. **把时间拉近**——现在就做 2 分钟
4. **把失败后果变轻**——不羞辱、可重来、可放手

---

## 1 为什么会拖延

### 1.1 拖延是情绪调节问题，不是时间管理问题

- 学术定义（Steel, 2007）：**明知拖下去对自己不利，仍然自愿推迟**。
- 拖延是一种**回避性应对**（avoidance coping）：用来躲开任务带来的焦虑、无聊、自我怀疑。它换来的是一时的情绪缓解，代价是之后更糟——所以拖延常常是「为了感觉好一点，先骗自己一下」。
- 越临近截止日期，压力越大，反而可能更想逃。

**设计含义**：和拖延作战，不是逼自己更狠，而是**让开始的那一刻不那么痛**。

### 1.2 时间动机理论（TMT）：四个可以直接拧的旋钮

Steel & König 的 Temporal Motivation Theory：

```
Motivation = (Expectancy × Value) / (Impulsiveness × Delay)
```

| 变量 | 含义 | 在 PIXODO 里怎么拧 |
| --- | --- | --- |
| Expectancy 期望 | 我有多大把握做成 | 把任务缩成「下一步」一条小步骤；2 分钟启动 |
| Value 价值 | 这件事对我有多大意义 | 任务的 `why` 字段 |
| Impulsiveness 冲动 | 我对等待有多不耐烦、多容易分心 | 一次只显示一张 NOW 卡，不把 40 件事摊在面前 |
| Delay 延迟 | 奖励离现在有多远 | 「现在就做 2 分钟」，不等「等会儿」 |

**设计含义**：四个变量都能被界面直接影响——这就是整个 App 的核心。

### 1.3 完美主义与「内疚循环」

- 适应不良的完美主义与拖延、焦虑高度相关；而适应良好的完美主义者并不更拖延。
- 拖延 → 内疚 → 更不敢面对 → 更拖延，是一个自我强化的循环。
- 研究（Sirois, 2014；Wohl, Pychyl & Bennett, 2010）显示：**自我关怀 / 自我宽恕**能降低之后的拖延——原谅自己的人，下一次更容易开始。

**设计含义**：界面不能出现「你昨天又没做完」这种羞辱。未完成的任务安静地顺延，`LET GO` 不需要理由。

### 1.4 拖延有多普遍（数字）

- 2004 年的研究里，约 **70%** 的大学生把自己归为拖延者；1984 年的一项研究中约 50% 说拖延是「生活中的大问题」。
- 它不是少数人的毛病，而是普遍的人类经验——所以不要把它当成道德问题。

---

## 2 为什么进行不下去

### 2.1 习惯靠情境线索，执行意图把「想」变成「做」

- 约 **43%** 的日常行为是习惯性的（Wood 等，2002）：到了那个场景，行为自动发生，不需要意志力。
- **执行意图 / if-then 计划**（Gollwitzer, 1999）：「**如果**是场景 Y，**就**做 X」。研究显示它比单纯的「我要做 X」更能提高达成率；单靠意愿只能解释行为变异的一小部分（约 20–30%）。

**设计含义**：每个任务都可以写 `WHEN / WHERE`（例：after lunch, at my desk）——把意图挂到一个具体场景上。

### 2.2 蔡格尼克效应：未完成的事会「挂在脑子里」

- Zeigarnik (1927)：未完成或被中断的任务，比已完成的记得更牢。
- 用得好：留一个「下一步」在眼前，会让你一直想着回来做它。
- 用不好：满屏未完成 = 持续的心理负担。

**设计含义**：NOW 卡永远只显示**一条**下一步；队列可以藏起其余 39 件。

### 2.3 习得勤奋：被认可的努力会「泛化」

- Eisenberger 的 learned industriousness：被强化过高努力的人，会把「努力本身」也当成值得的事，泛化到新任务上。
- 反面是习得性无助：反复失败且无法改变 → 放弃尝试。

**设计含义**：**给努力发块**，不只给完成发块。2 分钟到了就算努力，哪怕任务没做完。界面写的是 `EFFORT BLOCKS` 而不是「连续打卡天数」。

### 2.4 流（Flow）需要：清晰目标 + 即时反馈 + 难度匹配

- Csikszentmihalyi：当挑战和技能刚好相当时，人会完全投入。
- 待办要让人打开就知道：现在做什么、做得怎么样。

**设计含义**：NOW 卡（此刻做什么）＋ 进度块（做得怎么样）＋ 25 分钟的 KEEP GOING 专注块。

### 2.5 选择过载

- 看到 40 件待办，大脑会直接「当机」——不知道从哪开始，于是去刷手机。
- **一屏只有一件事**，比任何排序算法都有效。

---

## 3 为什么讨厌学习

### 3.1 自我决定理论（SDT）：三种基本心理需要

Deci & Ryan 提出人有三种需要，满足时内在动机才编得起来：

| 需要 | 被满足时 | 被剥夺时 | PIXODO 里 |
| --- | --- | --- | --- |
| **自主** Autonomy | 我自己选的 | 被强迫 → 逆反 | 用户自己挑 NEXT / MAKE NEXT，不强制排序 |
| **胜任** Competence | 我能做到 | 总是失败 → 无助 | 小步骤、可见进度、马上能完成的小勾 |
| **联结** Relatedness | 有人在 | 孤军奋战 | （App 不做，靠你发笔记和评论区） |

### 3.2 过度理由效应：奖励有时会杀死兴趣

- Overjustification effect（Deci & Lepper）：给原本有兴趣的事加上**预期的外部奖励**（分数、金币、徽章），反而会削弱内在兴趣。
- 所以 PIXODO **没有积分、没有金币、没有排行榜、没有「连续 7 天」清零**——只有安静的计数。

### 3.3 记忆的规律：主动回忆 + 间隔重复

- 艾宾浩斯开始研究遗忘曲线；**间隔重复**（spaced repetition）与**主动回忆/测试效应**（retrieval practice）被证明能显著提升长期记忆。
- 反复看 ≠ 记住。「先自己说出答案，再看答案」比再读一遍有用得多。

**设计含义**：RECALL 小卡组——先说答案再点 `SHOW ANSWER`，答对间隔 1 → 3 → 7 → 14 → 30 天，答错回到 1 天。

### 3.4 成长型思维 & 合意的困难

- 表扬**努力和策略**，而不是天赋（「你真聪明」会让人怕失败）。
- 学起来有点吃力是正常的——那是记忆在形成（desirable difficulty）。

**设计含义**：文案写的是 `You showed up`、`effort logged`，而不是「你真棒」。失败一次就是 `AGAIN`。

---

## 4 怎么让人爱上学习：六条设计原则

1. **小到不可能拒绝**：2 分钟启动、下一步、微步骤
2. **自己选**：让他们自己挑现在做哪个（自主）
3. **看得见的进步**：进度块、努力块、即时反馈（胜任）
4. **有意义**：一句 `why`
5. **安全**：不羞辱、不惩罚，可以 `LET GO`，可以重来
6. **少即是多**：一次只给一个 `NOW`

---

## 5 已经做进 PIXODO 的功能

| 心理学依据 | 功能 | 在哪看到 |
| --- | --- | --- |
| TMT：Delay ↓ | **2 分钟启动**：只承诺 120 秒，到点可以停 | NOW 卡 `START 2:00` |
| TMT：Expectancy ↑ | **next step / 微步骤清单** | NOW 卡的 `→ …`、任务详情 `STEPS` |
| TMT：Value ↑ | **why 字段** | 任务详情 `WHY`、NOW 卡下方 |
| TMT：Impulsiveness ↓ | **一次只有一个 NOW**，其余在队列里 | NOW 卡 |
| 执行意图 | **when / where** 字段（if-then 计划） | 任务详情 `WHEN / WHERE` |
| 蔡格尼克效应 | 只把「一条下一步」挂在眼前 | NOW 卡 |
| 习得勤奋 | **努力块**：2 分钟也算，没做完也算 | `EFFORT N BLOCKS` |
| 自我关怀 | 顺延不标红；`LET GO — NO GUILT`；文案 `still fine` | 队列 / 任务详情 |
| 进度原则 | 今日块状进度条 + 完成时的像素迸裂 | `TODAY n / m` |
| 流 | 25 分钟 `KEEP GOING` 专注块 | 2 分钟结束后 |
| SDT：自主 | `NEXT →` / `MAKE NEXT` 自己选 | NOW 卡 / 任务详情 |
| 过度理由效应 | 无积分、无金币、无打卡清零 | 全局 |
| 间隔重复 / 测试效应 | RECALL 记忆卡（1→3→7→14→30 天） | `RECALL` 区 |

## 6 金币、房间、冥想：奖励怎么设计才不跑偏

### 6.1 先承认一个矛盾

第 3 节说过「外在奖励会削弱内在动机（过度理由效应）」。现在加入金币，怎么不自相矛盾？
设计目标：让奖励是**信息性的**（「你做到了」），而不是**控制性的**（「为了钱才做」）。

- **固定、可预期**：1 个任务 = 1 金币，10 分钟冥想 = 1 金币。不是老虎机式随机奖励。
- **绑定行为 / 努力，不绑定排名**。
- **不制造损失焦虑**：没有「断签清零」。
- **花在看得见的进步上**（房间），而不是数字攀比。

### 6.2 房间 = 看得见的进度条（Progress Principle）

Amabile & Kramer 的「进步原则」：一天里最让人有动力的，是**看到自己在进步**。
房间从空墙 → 地毯 → 植物 → 床 → 猫，把抽象的努力变成一间能走进去的屋子。
IKEA 效应（Norton, Mochon & Ariely, 2012）：自己参与布置的东西，人会更珍视 —— 房间是用户自己选的。

### 6.3 目标梯度（Goal-gradient effect）

Kivetz, Urminsky & Zheng (2006)：离目标越近，人越愿意付出。
商店里买不起的东西会写「**N more coins to go**」，把下一件目标拉近。

### 6.4 诱惑捆绑（Temptation bundling）

Milkman, Minson & Volpp (2014)：把「该做但不想做」和「想做」绑在一起。
冥想难启动 → 每 10 分钟掉 1 枚金币进罐子；想拿金币，就得坐下来呼吸。
开始前调时长就能看到「THIS SESSION: N COINS」——先把奖励显性化，启动成本就低了。

### 6.5 即时反馈 + 可视化

每 10 分钟一次金币掉落动画 + 存钱罐里实打实的金币 = 即时反馈（Flow 的三要素之一）。
比「月底结算」有效得多。

### 6.6 为什么是「房间」而不是积分榜

- **自主**（SDT）：买什么、先买什么，自己选。
- **胜任**：金币是「我能做到」的实体证据。
- **没有比较、没有排名** → 不伤内在动机。

### 6.7 已经做进 PIXODO 的 v2 功能

| 心理学依据 | 功能 | 在哪 |
| --- | --- | --- |
| 进度原则 / 进度可视化 | 房间从空开始，慢慢被你填满 | `ROOM` |
| 目标梯度 | 买不起的物品显示「N more coins to go」 | 商店卡片 |
| 诱惑捆绑 | 冥想 10 分钟 = 1 金币 | `CALM` |
| 即时反馈 | 金币掉进存钱罐的动画 | `CALM` 会话中 |
| 自主（SDT） | 自己决定先买哪件家具 | `ROOM` 商店 |
| IKEA 效应 | 房间是自己挑、自己布置的 | `ROOM` |
| 过度理由效应（防线） | 固定奖励、无随机抽奖、无断签清零 | 全局 |
| 自我监测 | 今日进度块 + 努力块 + 金币 + 冥想累计 | 顶部条 |

## 7 还没做，以后可以试

- **“今天想做什么类型”** 的情绪选择（累 / 一般 / 有劲）→ 调整默认任务难度。
- **“如果……就……” 模板提示**：写完 when 后补一句 if-then。
- **难度档位**：任务标 easy / hard，流状态需要挑战与技能匹配。
- **每周回顾**：只看「努力块」总数（不排名）。
- **提醒**：本地通知（需要 PWA + 权限）。

---

## 参考资料

- Steel, P. (2007). *The nature of procrastination: A meta-analytic and theoretical review of quintessential self-regulatory failure.* Psychological Bulletin.
- Steel, P., & König, C. J. (2006). *Integrating theories of motivation.* Academy of Management Review.（Temporal Motivation Theory）
- Gollwitzer, P. M. (1999). *Implementation intentions: Strong effects of simple plans.* American Psychologist.
- Zeigarnik, B. (1927). *On finished and unfinished tasks.*
- Eisenberger, R. (1992). *Learned industriousness.* Psychological Review.
- Deci, E. L., & Ryan, R. M. (1985). *Intrinsic Motivation and Self-Determination in Human Behavior.*
- Deci, E. L., Koestner, R., & Ryan, R. M. (1999). *A meta-analytic review of experiments examining the effects of extrinsic rewards on intrinsic motivation.* Psychological Bulletin.
- Csikszentmihalyi, M. (1975). *Beyond Boredom and Anxiety.*
- Wood, W., Quinn, J. M., & Kashy, D. A. (2002). *Habits in everyday life: Thought, emotion, and action.*
- Sirois, F. M. (2014). *Procrastination and stress: Exploring the role of self-compassion.* Self and Identity.
- Wohl, M. J. A., Pychyl, T. A., & Bennett, S. H. (2010). *I forgive myself, now I can study.* Personality and Individual Differences.
- Dweck, C. (2006). *Mindset: The New Psychology of Success.*
- Kivetz, R., Urminsky, O., & Zheng, Y. (2006). *The goal-gradient hypothesis resurrected.* Journal of Marketing Research.
- Amabile, T. M., & Kramer, S. J. (2011). *The Progress Principle.*
- Milkman, K. L., Minson, J. A., & Volpp, K. G. (2014). *Holding the Hunger Games hostage at the gym: Temptation bundling.* Management Science.
- Norton, M. I., Mochon, D., & Ariely, D. (2012). *The IKEA effect.* Journal of Consumer Psychology.
- Wikipedia entries read for this note: Procrastination, Temporal motivation theory, Zeigarnik effect, Implementation intention, Self-determination theory, Learned industriousness, Flow (psychology), Habit, Goal setting, Self-compassion, Overjustification effect, Spaced repetition.
- 2 分钟启动 / 2-minute rule 是实践里的经验法则（James Clear 等），不是学术定论。