---
name: game-design
description: 游戏设计全流程助手，用于从零设计或评审游戏概念、核心循环、机制与数值平衡、难度曲线、关卡与谜题、奖励反馈、玩家心理、UI/UX、原型测试、项目规划和团队协作。当用户讨论游戏设计、关卡设计、机制设计、游戏平衡、玩家体验、游戏测试或要求诊断并改进现有方案时使用。
---

# Game Design

围绕玩家目标、核心体验和可验证假设设计游戏。根据问题只加载必要的专题参考，不要一次读取全部资料。

## 选择工作模式

- **从零设计**：定义目标玩家、核心幻想、设计支柱、核心循环、风险与验证计划。
- **专项设计**：聚焦机制、关卡、难度、奖励、UI、叙事或团队流程中的一个问题。
- **诊断修复**：从玩家行为和数据出发定位问题，区分症状、原因与设计假设。
- **评审优化**：检查目标一致性、可理解性、可玩性、平衡、生产成本和测试覆盖。

## 执行流程

1. 建立设计简报：确认平台、类型、目标玩家、核心体验、项目阶段、范围约束和成功指标。信息不足时明确假设；只有关键选择会显著改变方案时才请求补充。
2. 用一句话表述设计问题，并说明玩家当前行为、期望行为及两者差距。
3. 从下方路由表选择最少的相关参考文件。复杂问题可以组合多个专题，但避免无差别加载。
4. 提出 2–3 个可行方案，说明每个方案的玩家影响、开发成本、风险及适用条件。
5. 给出明确推荐，并把方案落实为规则、参数、内容结构、交互流程或团队行动。
6. 设计验证方法：列出原型范围、测试对象、观察指标、失败判据和下一轮迭代条件。

## 参考资料路由

### 概念、方法与生产

- 目标玩家和用户任务：读取 [user-centered-design.md](references/user-centered-design.md)。
- 核心循环、迭代方法：读取 [game-design-methodology.md](references/game-design-methodology.md)。需要更多细节时再读 [game-design-methodology--methodology-details.md](references/game-design-methodology--methodology-details.md)。
- 设计支柱、范围和资源：读取 [game-development-planning.md](references/game-development-planning.md)。需要案例时再读 [game-development-planning--planning-examples.md](references/game-development-planning--planning-examples.md)。
- 原型和测试方法：读取 [game-prototyping-testing.md](references/game-prototyping-testing.md)。
- 团队愿景、沟通与流程：读取 [game-team-management.md](references/game-team-management.md)。
- 按主题检索设计原理：读取 [game-design-principles-reference.md](references/game-design-principles-reference.md)；需要完整索引时再读 [game-design-principles-reference--principles-full-index.md](references/game-design-principles-reference--principles-full-index.md)。

### 机制、难度与经济

- 挑战—技能匹配和难度曲线：读取 [flow-state-design-framework.md](references/flow-state-design-framework.md)。
- 自适应难度：读取 [dynamic-difficulty-adjustment.md](references/dynamic-difficulty-adjustment.md)；需要案例时再读 [dynamic-difficulty-adjustment--adjustment-examples.md](references/dynamic-difficulty-adjustment--adjustment-examples.md)。
- 奖励、惩罚和反馈循环：读取 [reinforcement-feedback-systems.md](references/reinforcement-feedback-systems.md)；需要奖励案例时再读 [reinforcement-feedback-systems--reward-systems.md](references/reinforcement-feedback-systems--reward-systems.md)。
- 属性、成长和防止单一最优解：读取 [character-optimization-design.md](references/character-optimization-design.md)；需要案例时再读 [character-optimization-design--optimization-examples.md](references/character-optimization-design--optimization-examples.md)。
- 原型期快速调参：读取 [doubling-halving-balance.md](references/doubling-halving-balance.md)。

### 关卡、节奏与叙事

- 记忆型/技能型挑战和公平谜题：读取 [game-competency-puzzle-design.md](references/game-competency-puzzle-design.md)；需要案例时再读 [game-competency-puzzle-design--competency-examples.md](references/game-competency-puzzle-design--competency-examples.md)。
- 内容节奏和注意力管理：读取 [experience-pacing-structure.md](references/experience-pacing-structure.md)；需要细节时再读 [experience-pacing-structure--attention-management.md](references/experience-pacing-structure--attention-management.md)。
- 环境叙事：读取 [environmental-storytelling-technique.md](references/environmental-storytelling-technique.md)。
- 主题、机制与叙事一致性：读取 [synergy-thematic-design.md](references/synergy-thematic-design.md)；需要案例时再读 [synergy-thematic-design--theme-examples.md](references/synergy-thematic-design--theme-examples.md)。

### UI、视觉与玩家心理

- 视觉引导、可供性和寻路：读取 [visual-player-guidance.md](references/visual-player-guidance.md)；需要案例时再读 [visual-player-guidance--affordance-examples.md](references/visual-player-guidance--affordance-examples.md)。
- 点击、瞄准和目标尺寸：读取 [fitts-law-ui-aiming.md](references/fitts-law-ui-aiming.md)。
- 选项数量和决策负担：读取 [hicks-law-decision-optimization.md](references/hicks-law-decision-optimization.md)。
- 比例与构图探索：读取 [golden-ratio-design.md](references/golden-ratio-design.md)。
- 认知偏差、风险与决策：读取 [player-psychology-decisions.md](references/player-psychology-decisions.md)；需要偏差案例时再读 [player-psychology-decisions--bias-examples.md](references/player-psychology-decisions--bias-examples.md)。
- 玩家错误分类和容错：读取 [player-error-handling.md](references/player-error-handling.md)。
- 分析测试反馈中的归因偏差：读取 [fundamental-attribution-error-testing.md](references/fundamental-attribution-error-testing.md)。

## 输出要求

- 先给结论或推荐，再给支撑理由。
- 把事实、经验法则和当前假设分开表述。
- 将资料中的固定阈值、比例和“最佳数量”视为原型起点，不视为普适定律；要求通过目标玩家测试验证。
- 引用具体设计原理时，解释它如何影响当前玩家行为，不要只罗列术语。
- 至少包含一个可执行的下一步；复杂方案应包含优先级、依赖关系、指标和失败条件。
- 评审现有设计时保留原方案的目标，除非证据表明目标本身有问题。
