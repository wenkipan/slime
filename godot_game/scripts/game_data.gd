extends RefCounted

const MAX_ROUNDS := 5
const CARDS_PER_ROUND := 5
const DEFAULT_TARGET_SIZE := 25.0
const MAX_SLIMES := 32
const DOC_CORE_MD_PATHS := ["res://../core.md", "core.md"]
const DOC_CARD_CSV_PATHS := ["res://../card.csv", "card.csv"]
const DOC_DEBUFF_CSV_PATHS := ["res://../debuff.csv", "debuff.csv"]
const DOC_MAP_PATHS := ["res://../map.md", "map.md"]
const DOC_DROPRATE_PATHS := ["res://../droprate.md", "droprate.md"]
const DOC_START_SLIME_MD_PATHS := ["res://../start_slime.md", "start_slime.md"]

const OPENING_HAND := ["分裂", "甘露", "吞噬"]
const STARTING_DECK := [
	"分裂", "分裂",
	"吞噬", "吞噬",
	"甘露", "甘露",
	"喂食", "喂食",
]
const PLAYER_DECK := [
	"分裂", "甘露", "吞噬", "融合", "喂食", "王冠", "孤军", "揉捏", "砸砸",
	"浇水", "蜕皮", "紧急避险", "收割", "压榨培养", "置换反应", "超载", "削肉",
	"复仇", "萌芽", "空瓶", "燃烧", "感染", "诱饵", "临终膨胀", "遗嘱", "减肥",
	"引爆", "诀别礼", "全军赴死", "异常转移", "鲸落", "净化", "新生萌芽", "肥沃养分",
	"绿叶", "抢掠", "暴饮暴食", "空腹巨兽", "适者生存", "胃袋成长", "分裂触媒",
	"凝聚", "基因编程", "基因剥离", "基因重组", "镜像", "开窍", "传承", "哀鸣",
	"解刨", "同化大法", "急速", "基因链反应", "孢子爆发",
]
const NEGATIVE_DECK := [
	"裂变", "融合", "削弱2", "侵蚀1", "虚无", "粘滞3",
	"衰变", "溢出", "冬眠", "饥荒", "拍扁", "瘟疫", "坍缩",
	"死亡审判", "大浪淘沙", "过敏", "石化",
]
const HARMFUL_STATUSES := ["寄生", "饥饿", "传染", "腐蚀", "过敏"]
const PENDING_CARD_NAMES := [
	"精神分裂症",
	"光照", "掠夺", "胃胀气", "以毒为药", "反噬", "嫁接", "尸化", "催熟", "共振",
	"压缩", "萃取", "洗练", "优胜劣汰", "献祭", "排异反应", "欺凌", "残影",
]
const DEFAULT_HAZARD_VARIANTS := {
	"削弱x": ["削弱2"],
	"侵蚀x": ["侵蚀1"],
	"粘滞x": ["粘滞3"],
}
const START_SLIME_STATUS_ROWS := [
	["胃袋", "吞噬时，自身获得1层肥胖"],
	["援军", "第二回合开始时，创造1个携带牺牲2的size2个体"],
	["胃口", "冷却1，被吞噬时抽1张牌"],
	["细胞膜", "死亡时，随机1个个体增长1"],
	["灵感", "冷却1，增长时抽1张牌"],
	["回馈", "打出【消耗】卡时，随机1个个体增长1"],
	["肥沃核心", "冷却1，获得状态时，该个体增长2"],
	["不稳定增殖", "冷却1，创造个体时，额外创造1个同状态、size/2的个体"],
	["巨无霸", "size>30时，增长效果+50%"],
	["膨压", "第5回合开始时，所有个体增长自身状态数"],
	["消化液", "吞噬无状态个体时，额外增长2"],
	["胚胎池", "回合结束时，创造1个size1个体"],
	["独居优势", "回合开始时若场上仅有1个个体，抽1张牌"],
	["分泌物", "冷却1，抽牌时，随机1个个体获得牺牲1"],
	["迟缓代谢", "回合结束时若本回合无增长，所有个体增长1"],
	["连击触媒", "冷却1，连续打出两张同名牌时，创造1个携带牺牲1的size1个体"],
	["淬炼", "失去1层状态时，自身增长1"],
	["首餐", "冷却1，打出首张带【吞噬】标签牌时，吞噬者增长2"],
	["沉淀物", "回合结束时若本回合无新个体，随机1个个体获得光合作用1"],
	["低温储藏", "回合结束时若没有其他状态，自身增长6"],
	["代谢", "回合结束时若本回合打出≤3张牌，所有个体增长1"],
	["过量培养", "冷却1，单次增长≥6时，触发增长2"],
	["杂质培养", "回合结束时若此个体状态数≥3，增长3"],
	["整备", "第4回合开始时，所有size≥8的个体增长2"],
	["蜂群思维", "回合结束时场上每有1个size1个体，最大个体size+2"],
	["过度汲取", "回合开始抽牌数+2，无法触发任何状态"],
	["激素失调", "冷却1，首张【增长】牌效果翻倍"],
	["献祭召唤", "消灭个体时，创造1个size1个体"],
	["暴食奖励", "回合结束时,若回合内触发≥3次【吞噬】，创造1个size5个体"],
	["狂暴倒数", "战斗上限减少1回合，增长效果+50%"],
	["迟缓巨兽", "回合开始时若场上仅有1个个体，本回合受到的【增长】效果+4"],
	["克隆实验", "每场战斗限一次，首张【创造】牌效果触发两次"],
	["净化仪式", "史莱姆失去状态时，抽1张牌"],
	["弃牌爆破", "弃牌时，随机1个个体size+2"],
	["献祭图腾", "注入牺牲3，首回合抽牌数-2"],
]
const CARD_BEHAVIOR := {
	"分裂": ["single", "shape"],
	"甘露": ["none", "growth"],
	"吞噬": ["pair", "shape"],
	"喂食": ["single", "growth"],
	"王冠": ["single", "growth"],
	"孤军": ["single", "growth"],
	"揉捏": ["single", "growth"],
	"砸砸": ["single", "shape"],
	"浇水": ["single", "growth"],
	"融合": ["none", "shape"],
	"蜕皮": ["single", "status"],
	"紧急避险": ["single", "shape"],
	"收割": ["none", "growth"],
	"压榨培养": ["none", "growth"],
	"置换反应": ["pair", "growth"],
	"超载": ["single", "growth"],
	"削肉": ["single", "shape"],
	"复仇": ["single", "shape"],
	"萌芽": ["none", "shape"],
	"空瓶": ["none", "shape"],
	"燃烧": ["none", "growth"],
	"感染": ["state", "status"],
	"诱饵": ["none", "status"],
	"临终膨胀": ["single", "status"],
	"遗嘱": ["none", "status"],
	"减肥": ["single", "shape"],
	"引爆": ["single", "status"],
	"诀别礼": ["single", "status"],
	"全军赴死": ["none", "status"],
	"异常转移": ["single", "status"],
	"鲸落": ["none", "status"],
	"净化": ["none", "status"],
	"新生萌芽": ["none", "status"],
	"肥沃养分": ["none", "status"],
	"绿叶": ["single", "status"],
	"抢掠": ["pair", "status"],
	"暴饮暴食": ["single", "status"],
	"空腹巨兽": ["single", "status"],
	"适者生存": ["single", "status"],
	"胃袋成长": ["single", "status"],
	"分裂触媒": ["single", "status"],
	"凝聚": ["pair", "status"],
	"基因编程": ["single", "status"],
	"基因剥离": ["pair", "status"],
	"基因重组": ["single", "status"],
	"镜像": ["single", "shape"],
	"开窍": ["single", "status"],
	"传承": ["single", "status"],
	"哀鸣": ["none", "status"],
	"解刨": ["single", "shape"],
	"同化大法": ["none", "status"],
	"急速": ["none", "status"],
	"基因链反应": ["none", "status"],
	"孢子爆发": ["single", "status"],
}

const BATTLES := [
	{"target": 25.0, "hazards": ["空", "削弱2", "空", "削弱2", "削弱4"]},
	{"target": 25.0, "hazards": ["空", "裂变", "侵蚀1", "侵蚀1", "侵蚀2"]},
	{"target": 30.0, "hazards": ["空", "融合", "冬眠", "冬眠", "融合"]},
	{"target": 35.0, "hazards": ["空", "削弱2", "削弱4", "削弱4", "削弱6"]},
	{"target": 40.0, "hazards": ["融合", "裂变", "融合", "裂变", "融合"]},
	{"target": 50.0, "hazards": ["虚无", "融合", "融合", "虚无", "虚无"]},
	{"target": 50.0, "hazards": ["空", "粘滞3", "粘滞3", "粘滞3", "粘滞3"]},
	{"target": 80.0, "hazards": ["削弱8", "侵蚀2", "空", "空", "削弱8"]},
	{"target": 80.0, "hazards": ["溢出", "衰变", "侵蚀3", "空", "溢出"]},
	{"target": 80.0, "hazards": ["冬眠", "冬眠", "冬眠", "冬眠", "冬眠"]},
	{"target": 100.0, "hazards": ["衰变", "大浪淘沙", "衰变", "大浪淘沙", "大浪淘沙"]},
	{"target": 100.0, "hazards": ["融合", "石化", "虚无", "虚无", "虚无"]},
	{"target": 120.0, "hazards": ["空", "饥荒", "空", "饥荒", "饥荒"]},
	{"target": 120.0, "hazards": ["拍扁", "溢出", "拍扁", "空", "溢出"]},
	{"target": 120.0, "hazards": ["过敏", "瘟疫", "空", "大浪淘沙", "衰变"]},
	{"target": 200.0, "hazards": ["粘滞3", "削弱8", "衰变", "粘滞3", "削弱8"]},
	{"target": 200.0, "hazards": ["虚无", "死亡审判", "裂变", "死亡审判", "虚无"]},
	{"target": 300.0, "hazards": ["过敏", "融合", "虚无", "虚无", "冬眠"]},
]

const STATUS_HELP := {
	"光合作用": "增长时，额外增长 x。",
	"牺牲": "死亡时，所有存活史莱姆增长 x。",
	"肥胖": "被吞噬时，创造 1 个 size x 个体。",
	"胃袋": "吞噬时，自身获得 1 层肥胖。",
	"寄生": "冷却1，自身 size -x 并创造 1 个 size1 个体。",
	"饥饿": "冷却1，吞噬 x 个最小个体；若无可吞噬，自身 size -3x。",
	"成长": "增长时，随机一个状态层数 +1。",
	"基因克隆": "分裂时，子体完整继承所有状态。",
	"灵感": "冷却1，增长时抽 1 张牌。",
	"遗产": "死亡时，将全部状态复制给 1 个随机存活史莱姆。",
	"挽歌": "单位死亡时，自身增长 x。",
	"传染": "冷却1，随机将自身 1 个状态复制给其他个体。",
	"碎片": "分裂时，额外创造 x 个 size1 个体。",
	"腐蚀": "冷却1，自身 size -x。",
	"贪婪": "吞噬带状态个体时，自身增长 x。",
	"过敏": "获得新状态时，自身 size -x。",
	"洁净": "状态数 < 3 时，每次增长额外 +x。",
	"硬化": "无法被吞噬，且无法获得更多状态。",
	"蒲公英": "获得负面状态时，创造 1 个 size1 个体并把状态转移给它。",
	"同化": "创造个体时，自身增长 x。",
	"吞噬": "暂无效果，作为状态层参与结算。",
	"迅捷": "回合内通过出牌效果每抽 1 张牌，增长 x。",
	"援军": "第二回合开始时，创造 1 个 size2 / 牺牲2 个体。",
	"胃口": "被吞噬时抽 1 张牌。",
	"细胞膜": "死亡时，随机 1 个个体增长 1。",
	"回馈": "打出消耗牌时，随机 1 个个体增长 1。",
	"肥沃核心": "冷却1，获得状态时，该个体增长 2。",
	"不稳定增殖": "冷却1，创造个体时，额外创造 1 个同状态、size/2 的个体。",
	"巨无霸": "size>30 时，增长效果 +50%。",
	"膨压": "第5回合开始时，所有个体增长自身状态数。",
	"消化液": "吞噬无状态个体时，额外增长 2。",
	"胚胎池": "回合结束时，创造 1 个 size1 个体。",
	"独居优势": "回合开始时若场上仅有 1 个个体，抽 1 张牌。",
	"分泌物": "冷却1，抽牌时，随机 1 个个体获得牺牲1。",
	"迟缓代谢": "回合结束时若本回合无增长，所有个体增长 1。",
	"连击触媒": "冷却1，连续打出两张同名牌时，创造 1 个 size1 / 牺牲1 个体。",
	"淬炼": "失去 1 层状态时，自身增长 1。",
	"首餐": "冷却1，打出首张吞噬 tag 牌时，吞噬者增长 2。",
	"沉淀物": "回合结束时若本回合无新个体，随机 1 个个体获得光合作用1。",
	"低温储藏": "回合结束时若没有其他状态，自身增长 6。",
	"代谢": "回合结束时若本回合打出不超过 3 张牌，所有个体增长 1。",
	"过量培养": "冷却1，单次增长不低于 6 时，触发增长 2。",
	"杂质培养": "回合结束时若此个体状态数不少于 3，增长 3。",
	"整备": "第4回合开始时，所有 size>=8 的个体增长 2。",
	"蜂群思维": "回合结束时场上每有 1 个 size1 个体，最大个体 size +2。",
	"过度汲取": "回合开始抽牌数 +2，携带者无法触发其他状态。",
	"激素失调": "冷却1，首张增长 tag 牌效果翻倍。",
	"献祭召唤": "消灭个体时，创造 1 个 size1 个体。",
	"暴食奖励": "回合结束时若本回合触发至少 3 次吞噬，创造 1 个 size5 个体。",
	"狂暴倒数": "战斗上限减少 1 回合，增长效果 +50%。",
	"迟缓巨兽": "回合开始时若场上仅有 1 个个体，本回合受到的增长效果 +4。",
	"克隆实验": "每场战斗限一次，首张创造 tag 牌效果触发两次。",
	"净化仪式": "史莱姆失去状态时，抽 1 张牌。",
	"弃牌爆破": "弃牌时，随机 1 个个体 size +2。",
	"献祭图腾": "注入牺牲3，首回合抽牌数 -2。",
}

const CARD_ROWS := [
	["分裂", "将所选史莱姆分裂为二等分", "single", "shape", "普通"],
	["甘露", "每个史莱姆增长 1", "none", "growth", "普通"],
	["吞噬", "指定 A 吞噬指定 B", "pair", "shape", "普通"],
	["融合", "消耗.全部可吞噬个体融合为一个", "none", "shape", "普通"],
	["喂食", "所选史莱姆体积 +4", "single", "growth", "普通"],
	["王冠", "所选史莱姆增长当前个体数", "single", "growth", "普通"],
	["孤军", "若场上只有 1 个史莱姆，体积 ×1.5", "single", "growth", "普通"],
	["揉捏", "目标增长 3；若其无状态，再次增长 4", "single", "growth", "普通"],
	["砸砸", "消耗.所选史莱姆分裂为4等分", "single", "shape", "普通"],
	["浇水", "消耗.目标增长2*3次", "single", "growth", "普通"],
	["蜕皮", "所选史莱姆移除 1 层状态并 +6", "single", "status", "普通"],
	["紧急避险", "消灭所选史莱姆，抽1张牌", "single", "shape", "普通"],
	["收割", "消灭所有 size1 个体；最大个体增长消灭数 ×2", "none", "growth", "稀有"],
	["压榨培养", "消耗.消灭最大个体，所有其他个体增长 2", "none", "growth", "普通"],
	["置换反应", "指定 A size -7，指定 B 增长 7", "pair", "growth", "稀有"],
	["超载", "所选史莱姆增长状态层数 ×3", "single", "growth", "稀有"],
	["削肉", "消耗.所选史莱姆 size -6，抽 2 张牌", "single", "shape", "稀有"],
	["复仇", "消灭 x 个个体，从抽牌堆打出 x 张牌", "single", "shape", "罕见"],
	["萌芽", "创造两个 size2 史莱姆", "none", "shape", "普通"],
	["空瓶", "抽 1 张牌；若场上只有 1 个体，额外抽 1 张", "none", "shape", "普通"],
	["燃烧", "弃置剩余手牌，所有史莱姆增长弃牌数", "none", "growth", "普通"],
	["感染", "消耗.复制所选史莱姆的一种状态给其他个体", "state", "status", "稀有"],
	["诱饵", "消耗.创造 size2 个体并注入牺牲2", "none", "status", "普通"],
	["临终膨胀", "消耗.全场每有 1 层牺牲，所选史莱姆增长 2", "single", "status", "稀有"],
	["遗嘱", "消耗.所有 size<=1 史莱姆获得牺牲1", "none", "status", "稀有"],
	["减肥", "从抽牌堆打出所有带吞噬 tag 的卡", "single", "shape", "普通"],
	["引爆", "消耗。触发所选史莱姆的所有状态效果 1 次", "single", "status", "罕见"],
	["诀别礼", "弃置剩余手牌，为所选个体注入等量牺牲", "single", "status", "稀有"],
	["全军赴死", "创造 1 个 size4 个体，消灭所有带牺牲个体", "none", "status", "稀有"],
	["异常转移", "将所选个体所有状态转换为牺牲层数", "single", "status", "罕见"],
	["鲸落", "消耗.消灭最大个体，令其他个体获得牺牲1", "none", "status", "罕见"],
	["净化", "清除全部状态；每清除 1 层创造 size1 个体", "none", "status", "罕见"],
	["新生萌芽", "消耗.创造 1 个 size1 携带光合作用2的个体", "none", "status", "普通"],
	["肥沃养分", "消耗.消灭最大史莱姆，所有幸存史莱姆获得光合作用1", "none", "status", "稀有"],
	["绿叶", "消耗.弃置 2 张手牌，为所选史莱姆注入光合作用3", "single", "status", "稀有"],
	["抢掠", "指定 A 吞噬指定 B，并额外复制 B 的状态1层", "pair", "status", "稀有"],
	["暴饮暴食", "消耗.所选史莱姆 +8，并注入寄生2", "single", "status", "稀有"],
	["空腹巨兽", "消耗.所选史莱姆 +10，并注入饥饿1", "single", "status", "罕见"],
	["适者生存", "消耗.所选史莱姆获得成长", "single", "status", "稀有"],
	["胃袋成长", "所选史莱姆获得胃袋", "single", "status", "稀有"],
	["分裂触媒", "消耗.所选史莱姆注入肥胖2", "single", "status", "稀有"],
	["凝聚", "消耗.指定 A 吞噬指定 B，并注入肥胖2", "pair", "status", "罕见"],
	["基因编程", "消耗.所选史莱姆获得基因克隆", "single", "status", "稀有"],
	["基因剥离", "将 A 的一种状态转移给 B", "pair", "status", "普通"],
	["基因重组", "消耗.消灭所选史莱姆，创造两个继承全部状态的 size1 个体", "single", "status", "稀有"],
	["镜像", "消耗。复制所选史莱姆的体积和状态", "single", "shape", "罕见"],
	["开窍", "消耗.所选史莱姆获得灵感", "single", "status", "稀有"],
	["传承", "消耗.所选史莱姆获得遗产", "single", "status", "罕见"],
	["哀鸣", "消耗.创造 size4，并注入挽歌1", "none", "status", "稀有"],
	["解刨", "消灭带状态个体，按状态种类数抽牌", "single", "shape", "稀有"],
	["同化大法", "消耗.创造 size3，并注入同化1", "none", "status", "普通"],
	["急速", "消耗.创造 size1，并注入迅捷2，抽一张卡", "none", "status", "稀有"],
	["基因链反应", "消耗。场上每有1层状态，创造1个size1的史莱姆", "none", "status", "稀有"],
	["孢子爆发", "消灭1个目标。将该目标身上的所有状态层数翻倍，并随机分配给场上其他史莱姆", "single", "status", "稀有"],
	["空", "没有负面效果", "none", "hazard", "负面"],
	["裂变", "全体史莱姆分裂", "none", "hazard", "负面"],
	["削弱2", "随机分配减少 size 2 点", "none", "hazard", "负面"],
	["削弱4", "随机分配减少 size 4 点", "none", "hazard", "负面"],
	["削弱6", "随机分配减少 size 6 点", "none", "hazard", "负面"],
	["削弱8", "随机分配减少 size 8 点", "none", "hazard", "负面"],
	["侵蚀1", "所有史莱姆 size -1", "none", "hazard", "负面"],
	["侵蚀2", "所有史莱姆 size -2", "none", "hazard", "负面"],
	["侵蚀3", "所有史莱姆 size -3", "none", "hazard", "负面"],
	["虚无", "消灭 size 最小的史莱姆", "none", "hazard", "负面"],
	["粘滞3", "本回合最多打出 3 张牌", "none", "hazard", "负面"],
	["衰变", "所有史莱姆体积减半，向下取整", "none", "hazard", "负面"],
	["溢出", "所有 size>=6 的史莱姆分裂为两个", "none", "hazard", "负面"],
	["大浪淘沙", "消灭所有 size<=2 的史莱姆", "none", "hazard", "负面"],
	["冬眠", "本回合所有状态效果不触发", "none", "hazard", "负面"],
	["饥荒", "所有史莱姆注入饥饿1", "none", "hazard", "负面"],
	["拍扁", "所有史莱姆平均重新分配体积", "none", "hazard", "负面"],
	["瘟疫", "所有史莱姆注入寄生2", "none", "hazard", "负面"],
	["坍缩", "最大和最小史莱姆互换状态", "none", "hazard", "负面"],
	["死亡审判", "若本回合有史莱姆死亡，所有存活个体 size -1", "none", "hazard", "负面"],
	["过敏", "所有史莱姆注入过敏2", "none", "hazard", "负面"],
	["石化", "为 size 最大的史莱姆注入硬化", "none", "hazard", "负面"],
]


static func player_deck() -> Array:
	var rows := player_card_rows()
	var result: Array = []
	for row in rows:
		var card_name := str(row[0])
		if CARD_BEHAVIOR.has(card_name):
			result.append(card_name)
	return result if not result.is_empty() else PLAYER_DECK.duplicate()


static func starting_deck() -> Array:
	var text := _read_first_existing_text(DOC_CORE_MD_PATHS)
	if text != "":
		var lines := text.split("\n")
		for index in range(lines.size()):
			if not str(lines[index]).contains("初始卡组"):
				continue
			for offset in range(1, 8):
				var line_index := index + offset
				if line_index >= lines.size():
					break
				var line := str(lines[line_index]).strip_edges()
				if not line.contains("*"):
					continue
				var parsed := _parse_deck_count_line(line)
				if not parsed.is_empty():
					return parsed
	return STARTING_DECK.duplicate()


static func pending_card_names() -> Array:
	var pending_rows := _doc_card_rows(true)
	var result: Array = []
	for row in pending_rows:
		var card_name := str(row[0])
		if card_name == "" or result.has(card_name):
			continue
		if not CARD_BEHAVIOR.has(card_name):
			result.append(card_name)
	return result if not result.is_empty() else PENDING_CARD_NAMES.duplicate()


static func negative_deck() -> Array:
	var rows := debuff_rows()
	var result: Array = []
	for row in rows:
		var card_name := str(row[0])
		if DEFAULT_HAZARD_VARIANTS.has(card_name):
			result.append_array(DEFAULT_HAZARD_VARIANTS[card_name])
		elif card_name != "":
			result.append(card_name)
	return result if not result.is_empty() else NEGATIVE_DECK.duplicate()


static func start_slime_status_rows() -> Array:
	var rows := _parse_start_slime_status_rows()
	return rows if not rows.is_empty() else START_SLIME_STATUS_ROWS.duplicate(true)


static func player_card_rows() -> Array:
	var rows := _doc_card_rows(false)
	return rows if not rows.is_empty() else _fallback_player_rows()


static func debuff_rows() -> Array:
	var rows := []
	var text := _read_first_existing_text(DOC_DEBUFF_CSV_PATHS)
	if text != "":
		for raw_line in text.split("\n"):
			var line := str(raw_line).strip_edges()
			if line == "" or line.begins_with("#"):
				continue
			var fields := _parse_csv_line(line)
			if fields.size() >= 2 and str(fields[0]) != "":
				rows.append(fields)
	return rows if not rows.is_empty() else _fallback_hazard_rows()


static func battles() -> Array:
	var parsed := _parse_map_battles()
	return parsed if not parsed.is_empty() else BATTLES.duplicate(true)


static func drop_rates() -> Array:
	var parsed := []
	var text := _read_first_existing_text(DOC_DROPRATE_PATHS)
	var active_range := ""
	for raw_line in text.split("\n"):
		var line := str(raw_line).strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.contains("关") or line.contains("-"):
			active_range = line
			continue
		var rates := {}
		for part in line.split(","):
			var piece := str(part).strip_edges().replace("%", "")
			if piece == "":
				continue
			var name := ""
			var amount := ""
			for index in range(piece.length()):
				var ch := piece.substr(index, 1)
				if ch >= "0" and ch <= "9":
					amount += ch
				else:
					name += ch
			if name != "" and amount != "":
				rates[name] = int(amount)
		if not rates.is_empty():
			parsed.append({"range": active_range, "rates": rates})
	return parsed


static func drop_rates_for_battle(battle_number: int) -> Dictionary:
	for entry in drop_rates():
		var range_text := str(entry.get("range", ""))
		if _drop_range_contains(range_text, battle_number):
			return entry.get("rates", {})
	return {"普通": 100}


static func roll_reward_rarity(battle_number: int, rng: RandomNumberGenerator) -> String:
	var rates := drop_rates_for_battle(battle_number)
	var total := 0
	for value in rates.values():
		total += int(value)
	if total <= 0:
		return "普通"
	var roll := rng.randi_range(1, total)
	var running := 0
	for rarity in rates.keys():
		running += int(rates[rarity])
		if roll <= running:
			return str(rarity)
	return "普通"


static func build_card_defs() -> Dictionary:
	var defs := {}
	for row in player_card_rows():
		var card_name := str(row[0])
		if not CARD_BEHAVIOR.has(card_name):
			continue
		var behavior: Array = CARD_BEHAVIOR[card_name]
		var description := str(row[1])
		defs[card_name] = {
			"name": card_name,
			"description": description,
			"target_mode": str(behavior[0]),
			"family": str(behavior[1]),
			"rarity": _normalize_rarity(str(row[2])) if row.size() > 2 else "",
			"tags": _parse_card_tags(str(row[3])) if row.size() > 3 else [str(behavior[1])],
			"exhaust": _description_has_exhaust(description),
		}
	for row in hazard_card_rows():
		if defs.has(str(row[0])):
			continue
		defs[str(row[0])] = {
			"name": str(row[0]),
			"description": str(row[1]),
			"target_mode": str(row[2]),
			"family": str(row[3]),
			"rarity": str(row[4]) if row.size() > 4 else "",
			"tags": [str(row[3])],
			"exhaust": false,
		}
	return defs


static func hazard_card_rows() -> Array:
	var descriptions := {}
	for row in debuff_rows():
		descriptions[str(row[0])] = str(row[1])
	var names: Array = ["空"]
	for card_name in negative_deck():
		if not names.has(card_name):
			names.append(card_name)
	for battle in battles():
		for hazard in battle.get("hazards", []):
			var card_name := str(hazard)
			if card_name != "" and not names.has(card_name):
				names.append(card_name)
	var result: Array = []
	for card_name in names:
		var generic_name := _generic_hazard_name(card_name)
		var description := str(descriptions.get(card_name, descriptions.get(generic_name, "")))
		if card_name == "空":
			description = "没有负面效果"
		if description == "":
			description = str(_fallback_hazard_description(card_name))
		result.append([card_name, _format_hazard_description(description, card_name), "none", "hazard", "负面"])
	return result


static func battle_count() -> int:
	return battles().size()


static func battle_at(index: int) -> Dictionary:
	var all_battles := battles()
	if all_battles.is_empty():
		return {"target": DEFAULT_TARGET_SIZE, "hazards": []}
	return all_battles[clampi(index, 0, all_battles.size() - 1)].duplicate(true)


static func _doc_card_rows(pending: bool) -> Array:
	var result := []
	var text := _read_first_existing_text(DOC_CARD_CSV_PATHS)
	if text == "":
		return result
	var in_pending := false
	for raw_line in text.split("\n"):
		var line := str(raw_line).strip_edges()
		if line == "":
			continue
		if line.begins_with("####"):
			in_pending = true
			continue
		if in_pending != pending:
			continue
		var fields := _parse_csv_line(line)
		if fields.size() >= 2 and str(fields[0]) != "":
			result.append(fields)
	return result


static func _parse_map_battles() -> Array:
	var result := []
	var text := _read_first_existing_text(DOC_MAP_PATHS)
	if text == "":
		return result
	var current_target := -1.0
	var current_hazards: Array = []
	for raw_line in text.split("\n"):
		var line := str(raw_line).strip_edges()
		if line == "":
			continue
		if line.begins_with("#"):
			var target_text := _first_number_in_text(line)
			if target_text == "":
				continue
			if current_target > 0.0 and not current_hazards.is_empty():
				result.append({"target": current_target, "hazards": current_hazards.duplicate()})
			current_target = float(target_text)
			current_hazards.clear()
			continue
		var dot_index := line.find(".")
		if dot_index > 0 and current_target > 0.0:
			var hazard := line.substr(dot_index + 1).strip_edges()
			if hazard != "":
				current_hazards.append(hazard)
	if current_target > 0.0 and not current_hazards.is_empty():
		result.append({"target": current_target, "hazards": current_hazards.duplicate()})
	return result


static func _parse_start_slime_status_rows() -> Array:
	var result := []
	var text := _read_first_existing_text(DOC_START_SLIME_MD_PATHS)
	if text == "":
		return result
	var in_status_design := false
	for raw_line in text.split("\n"):
		var line := str(raw_line).strip_edges()
		if line == "":
			continue
		if line.begins_with("##"):
			if line.contains("状态设计"):
				in_status_design = true
				continue
			if in_status_design:
				break
		if not in_status_design:
			continue
		var colon_index := line.find(":")
		if colon_index < 0:
			colon_index = line.find("：")
		if colon_index <= 0:
			continue
		var status := line.substr(0, colon_index).strip_edges()
		var description := line.substr(colon_index + 1).strip_edges()
		if status != "" and description != "":
			result.append([status, description])
	return result


static func _read_first_existing_text(paths: Array) -> String:
	for raw_path in paths:
		var path := str(raw_path)
		var candidates := [path]
		if path.begins_with("res://"):
			candidates.append(ProjectSettings.globalize_path(path))
		for candidate in candidates:
			if FileAccess.file_exists(candidate):
				return FileAccess.get_file_as_string(candidate)
	return ""


static func _parse_csv_line(line: String) -> Array:
	var result := []
	var current := ""
	var in_quotes := false
	var index := 0
	while index < line.length():
		var ch := line.substr(index, 1)
		if ch == "\"":
			if in_quotes and index + 1 < line.length() and line.substr(index + 1, 1) == "\"":
				current += "\""
				index += 1
			else:
				in_quotes = not in_quotes
		elif ch == "," and not in_quotes:
			result.append(current.strip_edges())
			current = ""
		else:
			current += ch
		index += 1
	result.append(current.strip_edges())
	return result


static func _parse_deck_count_line(line: String) -> Array:
	var result: Array = []
	for raw_part in line.replace("`", "").split(","):
		var part := str(raw_part).strip_edges()
		if not part.contains("*"):
			continue
		var pieces := part.split("*")
		if pieces.size() != 2:
			continue
		var card_name := str(pieces[0]).strip_edges()
		var count := int(str(pieces[1]).strip_edges())
		for index in range(maxi(count, 0)):
			result.append(card_name)
	return result


static func _first_number_in_text(text: String) -> String:
	var number := ""
	for index in range(text.length()):
		var ch := text.substr(index, 1)
		if ch >= "0" and ch <= "9":
			number += ch
		elif number != "":
			break
	return number


static func _drop_range_contains(range_text: String, battle_number: int) -> bool:
	if range_text.contains("前"):
		var end_number := int(_first_number_in_text(range_text))
		return end_number > 0 and battle_number <= end_number
	if range_text.contains("-"):
		var pieces := range_text.split("-")
		if pieces.size() < 2:
			return false
		var start_number := int(_first_number_in_text(str(pieces[0])))
		var end_text := str(pieces[1]).strip_edges()
		if end_text == "N":
			return battle_number >= start_number
		var end_number := int(_first_number_in_text(end_text))
		return battle_number >= start_number and battle_number <= end_number
	return false


static func _generic_hazard_name(card_name: String) -> String:
	if card_name.begins_with("削弱"):
		return "削弱x"
	if card_name.begins_with("侵蚀"):
		return "侵蚀x"
	if card_name.begins_with("粘滞"):
		return "粘滞x"
	return card_name


static func _format_hazard_description(description: String, card_name: String) -> String:
	var amount := _first_number_in_text(card_name)
	if amount == "":
		return description
	return description.replace("x", amount)


static func _description_has_exhaust(description: String) -> bool:
	var normalized := description.strip_edges()
	return normalized.begins_with("消耗.") or normalized.begins_with("消耗。")


static func _normalize_rarity(raw_rarity: String) -> String:
	return raw_rarity.strip_edges().replace(".", "").replace("。", "").strip_edges()


static func _parse_card_tags(raw_tags: String) -> Array:
	var result: Array = []
	for raw_tag in raw_tags.split(","):
		var tag := str(raw_tag).strip_edges()
		if tag != "" and not result.has(tag):
			result.append(tag)
	return result


static func _fallback_player_rows() -> Array:
	var rows := []
	for row in CARD_ROWS:
		if str(row[4]) == "负面":
			continue
		rows.append([row[0], row[1], row[4]])
	return rows


static func _fallback_hazard_rows() -> Array:
	var rows := []
	for row in CARD_ROWS:
		if str(row[4]) == "负面":
			rows.append([row[0], row[1]])
	return rows


static func _fallback_hazard_description(card_name: String) -> String:
	for row in CARD_ROWS:
		if str(row[0]) == card_name:
			return str(row[1])
	return "没有文档描述"
